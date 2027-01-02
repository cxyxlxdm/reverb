'use strict';

// Provider IDs are stable. Playback URLs are short-lived and never become
// episode fields (history, backups, system media metadata, etc.).
const videoTrack=e=>e?.provider==='bilibili' && e.kind==='video' && !!e.id && videoId(e.id)===e.id;
const siteTrack=e=>!!e && (cloudSong(e)||videoTrack(e));
function streamAddress(provider,raw) {
  if (typeof raw!=='string') return '';
  try {
    const url=new URL(raw);
    if (!['https:','http:'].includes(url.protocol) || url.username || url.password || url.port) return '';
    const allowed=provider==='bilibili'?/\.bilivideo\.(com|cn)$/:/\.music\.(126\.net|163\.com)$/;
    if (!allowed.test(url.hostname)) return '';
    url.protocol='https:';
    return url.href;
  } catch {return '';}
}
async function videoPart(e) {
  const {data}=await platformRequest('video',e.id.startsWith('av')?{aid:e.id.slice(2)}:{bvid:e.id});
  const cid=data?.pages?.find(p=>+p.page===(e.part||1))?.cid;
  if (!validNumber(cid) || !data.bvid || videoId(data.bvid)!==data.bvid) throw Error();
  return {bvid:data.bvid,cid:String(cid)};
}
async function streamCandidates(e) {
  let urls=[];
  if (cloudSong(e)) {
    const result=await platformRequest('songStream',{ids:'['+e.id+']',br:'320000'});
    const item=result.data?.find(x=>String(x.id)===e.id);
    if (item?.code===200 && !item.freeTrialInfo && !item.freeTrialPrivilege?.trial && !item.drm)
      urls=[item.url];
  } else if (videoTrack(e)) {
    const ref=await videoPart(e);
    const result=await platformRequest('videoStream',{...ref,fnval:'16',fnver:'0',fourk:'0'});
    const tracks=result.data?.dash?.audio||[];
    urls=tracks.filter(t=>!t.drm && !t.contentProtection).sort((a,b)=>b.bandwidth-a.bandwidth)
      .flatMap(t=>[t.baseUrl||t.base_url,...(t.backupUrl||t.backup_url||[])]);
  }
  return [...new Set(urls.map(u=>streamAddress(e.provider,u)).filter(Boolean))].slice(0,4);
}

// Match the event contract used by player.js. Only the native host decodes
// provider streams. A delayed open, poll or EOS cannot affect a newer player.
let nativeSequence=0;
class ProviderAudio extends EventTarget {
  constructor(entry,channel="playback") {
    super();
    this.entry=entry;
    this.channel=channel;
    this.paused=true;
    this.readyState=0;
    this.duration=NaN;
    this.position=0;
    this.transportRevision=0;
    this.rate=1;
    this.level=1;
  }
  emit(type) {this.dispatchEvent(new Event(type));}
  command(cmd,value,more) {return call(this.channel,JSON.stringify({id:this.id,cmd,value,...more}));}
  change(cmd,value) {
    if (this.readyState && !this.closed) this.command(cmd,value).catch(()=>{if (this.channel==='notePlayback') this.fail();else if (!this.closed) notice('playback');});
  }
  get playbackRate() {return this.rate;}
  set playbackRate(value) {this.rate=value;this.change('rate',value);}
  get volume() {return this.level;}
  set volume(value) {this.level=value;this.change('volume',value);}
  get currentTime() {return this.position;}
  set currentTime(at) {
    this.transportRevision++;
    this.seeking=true;
    this.position=at;
    this.emit('seeking');
    this.ended=false;
    this.change('seek',at);
    if (this.readyState) this.schedule();
  }
  pause() {
    if (this.paused) return;
    this.paused=true;
    this.playing=false;
    this.transportRevision++;
    if(this.readyState && !this.seeking)clearTimeout(this.timer);
    this.change('pause');
    this.emit('pause');
  }
  async play() {
    this.paused=false;
    this.ended=false;
    if (this.readyState) {
      this.transportRevision++;
      this.change('play');
      this.schedule();
    } else if (!this.started) {
      this.started=true;
      try {
        if (siteTrack(this.entry)) {
          this.provider=this.entry.provider;
          this.sources=await streamCandidates(this.entry);
        } else {
          const local=Object.keys(files).find(id=>files[id]===this.src);
          this.provider=this.entry.media==='guide'?'guide':local?'local':'podcast';
          this.sources=[this.provider==='guide'?'guide':local||this.src];
        }
        if (!this.closed) await this.openNext();
      } catch {this.fail();}
    }
  }
  async openNext() {
    if (!this.sources.length || siteTrack(this.entry) && !siteEnabled(this.entry.provider)) return this.fail();
    this.id=++nativeSequence;
    this.start=performance.now();
    try {
      await this.command('open',null,{provider:this.provider,source:this.sources.shift(),volume:this.level});
    } catch {
      if (!this.closed && this.sources.length) return this.openNext();
      return this.fail();
    }
    this.schedule();
  }
  schedule() {
    clearTimeout(this.timer);
    if (!this.closed && !this.ended)
      this.timer=setTimeout(()=>this.poll(),this.readyState && this.channel==='playback'?200:80);
  }
  async poll() {
    if (this.busy || this.closed) return;
    this.busy=true;
    const revision=this.transportRevision;
    try {
      const s=JSON.parse(await this.command('status'));
      if (this.closed) return;
      // An older position or end event must not overwrite a user seek or
      // advance the main queue while another transport plays a note.
      if (this.readyState && revision!==this.transportRevision) {
        if(!this.paused || this.seeking)this.schedule();
        return;
      }
      if (s.phase==='error' || (s.phase==='loading' && performance.now()-this.start>20000)) {
        if (!this.readyState && this.sources.length) return await this.openNext();
        return this.fail();
      }
      if (s.duration>0) this.duration=s.duration;
      if (s.phase==='loading') return this.schedule();
      if (!this.readyState) {
        this.readyState=4;
        this.emit('loadedmetadata');
        if(this.closed)return;
        if (this.rate!==1) this.change('rate',this.rate);
        this.change('volume',this.level);
        if (!this.paused) this.change('play');
      } else {
        if (s.phase==='paused' && this.playing && !this.seeking && !this.paused) {
          this.paused=true;
          this.playing=false;
          this.emit('pause');
        }
        this.position=s.position;
        if (this.seeking) {this.seeking=false;this.emit('seeked');}
        if (s.phase==='ended') {
          this.ended=this.paused=true;
          this.playing=false;
          this.emit('ended');
          return;
        }
        if (!this.paused && !this.playing && s.phase==='playing') {
          this.playing=true;
          this.emit('playing');
        }
        this.emit('timeupdate');
      }
      if (!this.paused || this.seeking) this.schedule();
    } catch {this.fail();}
    finally {this.busy=false;}
  }
  fail() {
    if (this.closed) return;
    this.error=this.paused=true;
    this.dispose();
    this.emit('error');
  }
  dispose() {
    if (this.closed) return;
    this.closed=true;
    clearTimeout(this.timer);
    if (this.id) this.command('stop').catch(()=>{});
    this.sources=[];
  }
}
