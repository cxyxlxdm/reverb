'use strict';

let sourceList=[], sleepUntil=0, night=false, playerTab='details', lastTick=0;
const transcriptCache=new Map();
function localUri(entry) {
  if (entry.media==='guide') return 'guide.m4a';
  const file=findEntry(state.downloads,entry) || findEntry(state.tracks,entry);
  return file && files[file.id];
}
function setupPlayer() {
  for (const [id,key,path,fn] of [
    ['artwork','expand',null,()=>current.source?openFeed({source:current.source}):playerPage()],
    ['back','prevEp','prev',()=>advance(-1)],['next','nextEp','skip',()=>advance(1)],
    ['dismiss','close', 'close',()=>{remember();stop();if(view==='player')goBack();}],
    ['lineup','queue','queue',()=>{tab='library';library('queue');}],
    ['play','play','play',()=>select(current)]
  ]) {
    const b=$('#'+id);
    label(b,key);
    if (path) b.replaceChildren(glyph(path));
    b.onclick=fn;
  }
  $('.track').onclick=()=>view==='player'?goBack():playerPage();
  label($('.track'),'openPlayer');
  label($('#seek'),'seek');
  $('#seek').onchange=e=>seek(+e.target.value);
  const speed=$('#speed');
  speed.replaceChildren(...speedOptions.map(text=>new Option(text,text)));
  speed.value=state.prefs.speed;
  speed.onchange=()=>{
    state.prefs.speed=speed.value;
    if (audio) audio.playbackRate=parseFloat(speed.value);
    save();
  };
  label(speed,'speed');
  if (navigator.mediaSession) {
    for (const [name,fn] of Object.entries({play:()=>{if (current && (!audio || audio.paused)) select(current);},
      pause:()=>audio?.pause(),nexttrack:()=>advance(1),previoustrack:()=>advance(-1),
      seekto:d=>seek(d.seekTime),seekbackward:()=>seek(audio.currentTime-state.prefs.skipBack),
      seekforward:()=>seek(audio.currentTime+state.prefs.skipAhead)})) {
      try {navigator.mediaSession.setActionHandler(name,fn);} catch {}
    }
  }
  updateControls();
}
function updateControls() {
  const playing=audio && !audio.paused;
  $('footer').hidden=!current;
  const play=$('#play');
  play.replaceChildren(glyph(playing?'pause':'play'));
  label(play,playing?'pause':'play');
  $('#lineup').replaceChildren(glyph('queue'),String(state.queue.length));
  if (current) {
    $('#track').textContent=current.title;
    $('#show').textContent=current.show||'';
    if ($('#artwork').dataset.media!==current.media) {
      $('#artwork').dataset.media=current.media;
      $('#artwork').replaceChildren(artwork(current));
    }
    $('#speed').disabled=!!current.live;
  }
  for (const item of document.querySelectorAll('.episode')) {
    const active=current?.media===item.dataset.media;
    item.classList.toggle('current',active);
    item.firstChild.replaceWith(glyph(active && playing?'pause':'play'));
  }
  timeline();
}
function timeline() {
  const total=Number.isFinite(audio?.duration)?audio.duration:current?.total||0;
  const position=audio?.currentTime??current?.position??0;
  $('#elapsed').textContent=time(position);
  $('#duration').textContent=current?.live?t('live'):time(total);
  const slider=$('#seek');
  slider.disabled=!total || !!current?.live;
  if (!slider.matches(':active')) {
    slider.max=Math.floor(total);
    slider.value=Math.floor(position);
  }
  if (view==='player') {
    const lines=content.querySelectorAll('[data-cue]');
    let active;
    for (const el of lines) if (+el.dataset.cue<=position) active=el;
    for (const el of lines) el.classList.toggle('current',el===active);
  }
}
function remember(ended=false) {
  if (!audio || !current || audio.readyState<1) return;
  current.position=ended || audio.ended || current.live?0:Math.floor(audio.currentTime);
  current.total=Number.isFinite(audio.duration)?Math.floor(audio.duration):0;
  current.updated=Date.now();
  checkpoint=current.position;
  if (ended && !state.played.includes(current.media)) state.played.push(current.media);
  state.history=[current,...state.history.filter(e=>e.media!==current.media)].slice(0,500);
  save();
}
function stop() {
  const old=audio;
  current=audio=null;
  sourceList=[];
  sleepUntil=0;
  if (old) {old.pause();old.removeAttribute('src');old.load();}
  if (navigator.mediaSession) navigator.mediaSession.metadata=null;
  updateControls();
}
function advance(direction,ended=false) {
  if (!current) return;
  if (ended && sleepUntil===-1) {sleepUntil=0;return;}
  let entry;
  if (direction>0 && state.queue.length) entry=state.queue[0];
  else if (ended && state.prefs.mode==='loop') entry=current;
  else if (state.prefs.mode==='shuffle' && sourceList.length>1) {
    const other=sourceList.filter(e=>e.media!==current.media);
    entry=other[Math.floor(Math.random()*other.length)];
  } else {
    const i=sourceList.findIndex(e=>e.media===current.media);
    if (i>=0) entry=sourceList[i+direction];
  }
  if (!entry && direction<0) entry=state.history.find(e=>e.media!==current.media);
  if (entry) select(entry,sourceList);
  else if (direction<0) seek(0);
  else if (!ended) notice('emptyQueue');
}
function select(entry,list) {
  if (!state.consent || !entry) return;
  const uri=localUri(entry)||webUrl(entry.media);
  if (!uri) return notice('playback');
  notice();
  if (audio && current.media===entry.media && !audio.error) {
    if (audio.paused) audio.play().catch(()=>notice('playback'));
    else audio.pause();
    return;
  }
  remember();
  const timer=sleepUntil;
  const context=list||sourceList;
  stop();
  sleepUntil=timer;
  sourceList=context.length?context:[entry];
  const saved=findEntry(state.history,entry);
  current={...entry,position:saved?.position||0};
  checkpoint=current.position;
  const player=audio=new Audio();
  // 旧播放器的 pause / ended 可能在换集后才到达。
  const on=(event,fn)=>player.addEventListener(event,()=>{if (audio===player) fn();});
  on('loadedmetadata',()=>{
    if (current.position && current.position<player.duration) player.currentTime=current.position;
    timeline();
  });
  on('playing',()=>{
    lastTick=performance.now();
    state.queue=state.queue.filter(e=>e.media!==entry.media);
    state.played=state.played.filter(id=>id!==entry.media);
    remember();
    if (view==='library' && section==='queue') library('queue');
    updateControls();
  });
  on('pause',()=>{remember();updateControls();});
  on('ended',()=>{remember(true);updateControls();advance(1,true);});
  on('error',()=>{notice('playback');updateControls();});
  on('seeked',()=>{remember();timeline();});
  on('timeupdate',()=>{
    const now=performance.now();
    if (!player.paused && !player.seeking && player.readyState>=3) {
      const date=day();
      if (state.stats[0]?.date!==date) state.stats.unshift({date,seconds:0});
      state.stats[0].seconds+=Math.min(2,(now-lastTick)/1000);
    }
    lastTick=now;
    timeline();
    if (Math.abs(player.currentTime-checkpoint)>=5) remember();
  });
  player.defaultPlaybackRate=entry.live?1:parseFloat(state.prefs.speed);
  player.volume=state.prefs.volume;
  player.src=uri;
  player.playbackRate=player.defaultPlaybackRate;
  player.play().catch(()=>{if (player===audio) notice('playback');});
  if ('MediaMetadata' in window && navigator.mediaSession) {
    navigator.mediaSession.metadata=new MediaMetadata({title:entry.title,artist:entry.show||''});
  }
  updateControls();
  if (view==='player') playerPage('details');
}
function seek(seconds) {
  if (!current || current.live || !Number.isFinite(seconds)) return;
  if (!audio) {
    current.position=Math.max(0,seconds);
    updateControls();
    save();
  } else if (Number.isFinite(audio.duration)) audio.currentTime=Math.max(0,Math.min(seconds,audio.duration));
}
function replay(e,at) {
  if (!audio || current.media!==e.media) select(e,[e]);
  else if (audio.paused) select(current);
  const target=audio;
  if (!target || current?.media!==e.media) return;
  if (target.readyState) seek(at);
  else target.addEventListener('loadedmetadata',()=>{if (audio===target) seek(at);},{once:true});
}
function annotate(stamp=false) {
  if (!current) return;
  const record={entry:{...current},at:Math.floor(audio?.currentTime??current.position??0),date:Date.now()};
  const add=text=>{
    (stamp?state.stamps:state.notes).unshift({...record,text});
    save();
    sheet.close();
    if (view==='player') playerPage(stamp?'footprints':'notes');
  };
  if (!stamp) return ask('note',add);
  const choices=node('div','','moods');
  for (const key of ['happy','healed','thought','sad','excited','surprised','insight','angry','tired'])
    choices.append(command(key,()=>add(key),'soft'));
  modal('stamp',choices);
}
function sleepTimer() {
  const set=value=>{sleepUntil=value;sheet.close();updateSleep();};
  modal('timer',...[15,30,45,60].map(n=>button(n+' '+t('minutes'),()=>set(Date.now()+n*60000))),
    command('end',()=>set(-1)),command('addTime',()=>set(Math.max(Date.now(),sleepUntil)+300000)),command('close',()=>set(0)));
}
function updateSleep() {
  if (sleepUntil>0 && Date.now()>=sleepUntil) {audio?.pause();sleepUntil=0;}
  const timer=$('#timer');
  if (timer) timer.textContent=sleepUntil===-1?t('end'):sleepUntil?time((sleepUntil-Date.now())/1000):t('timer');
}
setInterval(updateSleep,1000);
function parseCues(text) {
  const seconds=value=>String(value).replace(',','.').split(':').reduce((n,p)=>n*60+Number(p),0);
  if (/^[\s]*[\[{]/.test(text)) {
    const doc=JSON.parse(text);
    return (doc.chapters||doc.segments||doc).map(c=>({at:seconds(c.startTime??c.start??0),text:c.title||c.body||c.text}));
  }
  if (!text.includes('-->')) return [{at:0,text}];
  return text.replace(/\r/g,'').split(/\n\s*\n/).flatMap(block=>{
    const match=block.match(/([\d:.,]+)\s*-->[^\n]*\n([\s\S]+)/);
    return match?[{at:seconds(match[1]),text:match[2].replace(/<[^>]+>/g,'')}]:[];
  });
}
async function cues(container,key) {
  const url=webUrl(current[key]);
  if (!url) {
    const times=(current.summary||'').split('\n').filter(s=>/^(\d+:){1,2}\d{2}/.test(s));
    if (key==='chapters' && times.length) {
      for (const s of times) container.append(button(s,()=>seek(s.match(/^[\d:]+/)[0].split(':').reduce((n,p)=>n*60+Number(p),0))));
    } else container.append(node('p',t(key==='chapters'?'noChapters':'emptyList')));
    return;
  }
  container.append(node('p',t('loading')));
  try {
    const records=transcriptCache.get(url)||parseCues(await fetchText(url)).filter(c=>c.text && Number.isFinite(c.at)).sort((a,b)=>a.at-b.at);
    if (!container.isConnected) return;
    if (transcriptCache.size>=8) transcriptCache.delete(transcriptCache.keys().next().value);
    transcriptCache.set(url,records);
    const filter=node('input');
    filter.type='search';
    filter.placeholder=t('findText');
    const lines=node('div');
    container.replaceChildren(filter,lines);
    filter.oninput=()=>{
      lines.replaceChildren();
      for (const c of records.filter(c=>matches(filter.value,c.text))) {
        const el=button(time(c.at)+'   '+c.text,()=>replay(current,c.at),'cue');
        el.dataset.cue=c.at;
        lines.append(el);
      }
      timeline();
    };
    filter.oninput();
  } catch {container.replaceChildren(node('p',t('network')));}
}
function playerPage(key='details') {
  if (!current) return;
  if (view!=='player') previous=view;
  playerTab=key;
  navigate('player',t('titlePlayback'),[action(night?'stopNight':'night','moon',()=>{night=!night;playerPage(key);},night)]);
  const pane=node('div','','player'+(night?' night':''));
  const left=node('div','','album');
  const volume=node('input');
  volume.type='range';volume.min=0;volume.max=1;volume.step=.01;volume.value=state.prefs.volume;
  label(volume,'volume');
  volume.oninput=()=>{state.prefs.volume=+volume.value;if(audio) audio.volume=+volume.value;};
  volume.onchange=save;
  const timer=command('timer',sleepTimer);
  timer.id='timer';
  const modes=keys(['order','loop','shuffle'],state.prefs.mode,value=>{state.prefs.mode=value;save();},'order');
  const controls=group(action('favorites','heart',()=>toggleFavorite(current),!!findEntry(state.favorites,current)),
    action('note','note',()=>annotate()),action('stamp','stamp',()=>annotate(true)),action('moreActions','moreActions',()=>options(current)));
  left.append(artwork(current),node('h2',current.title),node('small',current.show),controls);
  if (!current.live) left.append(group(button('−'+state.prefs.skipBack,()=>seek((audio?.currentTime||0)-state.prefs.skipBack)),
    modes,button('+'+state.prefs.skipAhead,()=>seek((audio?.currentTime||0)+state.prefs.skipAhead))));
  left.append(group(timer,volume));
  const info=node('div','','info');
  const tabs=group(...['details','chapters','transcript','notes','footprints'].map(k=>command(k,()=>playerPage(k),k===key?'active':'')));
  const box=node('section','','reading');
  info.append(tabs,box);
  pane.append(left,info);
  content.append(pane);
  updateSleep();
  if (key==='details') box.append(node('p',current.summary||t('noDetails')));
  else if (key==='notes' || key==='footprints') showNotes(key,box,current.media);
  else cues(box,key);
}
