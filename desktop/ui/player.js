'use strict';

let swipeLock=0, sourceList=[], sleepUntil=0, night=false, playerTab='titlePlayback', lastTick=0;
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
    ['dismiss','close', 'close',dismissBar],
    ['lineup','queue','queue',showQueue],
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
    if (audio && !current.live && !musicPlaying()) audio.playbackRate=parseFloat(speed.value);
    save();
  };
  label(speed,'speed');
  if (navigator.mediaSession) {
    for (const [name,fn] of Object.entries({play:()=>{if (current && (!audio || audio.paused)) select(current);},
      pause:()=>audio?.pause(),nexttrack:()=>advance(1),previoustrack:()=>advance(-1),
      seekto:d=>seek(d.seekTime),seekbackward:()=>seek((audio?.currentTime??current?.position??0)-state.prefs.skipBack),
      seekforward:()=>seek((audio?.currentTime??current?.position??0)+state.prefs.skipAhead)})) {
      try {navigator.mediaSession.setActionHandler(name,fn);} catch {}
    }
  }
  updateControls();
}
function isMusicItem(e) {
  return !!e && (e.local || cloudSong(e) || isAudius(e.media));
}
function musicPlaying() {
  return isMusicItem(current);
}
// Keep the visible list in album order. The shuffled traversal is stable
// across redraws, pauses and manual back/forward, and ends after one pass.
const playModes=['order','loop','shuffle'];
let shuffledSource,shuffledOrder=[];
function modeButton(read,write,cls) {
  const button=action(read(),'queue',()=>{
    write(playModes[(playModes.indexOf(read())+1)%playModes.length]);
    button.updateMode();
  });
  button.classList.add(cls);
  button.updateMode=()=>{
    const value=read();
    button.dataset.action=value;
    label(button,value);
    button.replaceChildren(glyph(value==='order'?'queue':value==='loop'?'repeatOne':'shuffle'));
  };
  button.updateMode();
  return button;
}
function shelfMode(id) {
  const mode=state.prefs[id+'Mode']??state.prefs.mode;
  return playModes.includes(mode)?mode:'order';
}
function setShelfMode(id,mode) {
  state.prefs[id+'Mode']=mode;
  if(view==='library'&&section===id)$('.shelfMode')?.updateMode();
  if(sourceList.shelf===id){shuffledSource=null;updateControls();}
  save();
}
function channelMode(feed) {
  const mode=(state.feeds.find(f=>f.source===feed.source)||feed).playMode??state.prefs.mode;
  return playModes.includes(mode)?mode:'order';
}
function setChannelMode(feed,mode) {
  const saved=state.feeds.find(f=>f.source===feed.source);
  feed.playMode=mode;
  if(saved){saved.playMode=mode;save();}
  if(detail?.source===feed.source)$('.channelMode')?.updateMode();
  if(sourceList.channel?.source===feed.source){
    sourceList.channel.playMode=mode;
    shuffledSource=null;
    updateControls();
  }
}
function playbackMode() {
  if (sourceList.shelf) return shelfMode(sourceList.shelf);
  if (sourceList.channel) return channelMode(sourceList.channel);
  const mode=musicPlaying()?state.prefs.musicMode??state.prefs.mode:state.prefs.mode;
  return playModes.includes(mode)?mode:'order';
}
function setPlaybackMode(mode) {
  if (!playModes.includes(mode)) return;
  if (sourceList.shelf) return setShelfMode(sourceList.shelf,mode);
  if (sourceList.channel) return setChannelMode(sourceList.channel,mode);
  const prefs=state.prefs;
  prefs.musicMode??=prefs.mode;
  prefs[musicPlaying()?'musicMode':'mode']=mode;
  shuffledSource=null;
  updateControls();
  save();
}
function playbackOrder() {
  let order=sourceList;
  if (playbackMode()==='shuffle') {
    if (shuffledSource!==sourceList) {
      const rest=unique(sourceList.filter(e=>e.media!==current.media),'media');
      for(let i=rest.length-1;i>0;i--){
        const j=Math.floor(Math.random()*(i+1));
        [rest[i],rest[j]]=[rest[j],rest[i]];
      }
      shuffledOrder=[current,...rest];
      shuffledSource=sourceList;
    }
    order=shuffledOrder;
  }
  return order;
}
function adjacent(step) {
  if (!current || !sourceList.length) return;
  const order=playbackOrder();
  const at=order.findIndex(e=>e.media===current.media);
  if (at>=0) return order[at+step];
}
function restorePlayback() {
  current=state.history[0];
  sourceList=[];
  shuffledSource=null;
  if (!current) return;
  // Restore only a matching local queue, never resolve a stream at startup.
  const shelf=state.prefs.resumeShelf;
  if(shelf==='inbox'){
    // Restore from local subscriptions. A filtered list must not silently
    // become the full channel when the download or subscription is gone.
    const inboxFilters=state.prefs.resumeInboxFilters||{};
    const entries=inboxEntries(allEpisodes(),inboxFilters,current.media);
    if(findEntry(entries,current))sourceList=Object.assign(entries,{shelf,inboxFilters});
    return;
  }
  if((shelf==='favorites'||shelf==='downloads') && findEntry(state[shelf],current)){
    sourceList=Object.assign(state[shelf].slice(),{shelf});
    return;
  }
  if (state.resumeList?.some(e=>e.media===current.media)) {
    const local=new Map(state.tracks.map(e=>[e.media,e]));
    sourceList=state.resumeList.map(e=>e.local?local.get(e.media):e).filter(e=>e && (e.local ||
      siteTrack(e) && siteEnabled(e.provider) || isAudius(e.media)));
  }
  if (!sourceList.length && current.source) {
    const feed=state.feeds.find(f=>f.source===current.source);
    if (feed?.episodes?.some(e=>e.media===current.media)) sourceList=Object.assign(feedEntries(feed),{channel:feed});
  }
}
function musicQueue() {
  return sourceList.some(e=>e.media===current.media)?sourceList:[current];
}
function canContinue() {
  return current && !current.live && !musicPlaying();
}
function continuationLabel() {
  if(podcastMix?.index>=0)return t(podcastMix.contextual?'contextMixAction':'randomMixAction');
  if(playbackMode()==='loop')return t('loop')+' · '+(state.queue.at(-1)||current).title;
  const order=playbackOrder(),at=order.findIndex(e=>e.media===current.media);
  const reserved=new Set(state.queue.map(e=>e.media));
  const next=at>=0 && order.slice(at+1).find(e=>!reserved.has(e.media));
  if(!next)return t('stopAfterQueue');
  return t(sourceList.shelf||'sourceList')+' · '+
    (playbackMode()==='shuffle'?t('unknownNext'):next.title);
}
// Insert once at the cursor of each traversal. The original shelf and its
// shuffle order survive a detour through episodes from another channel.
function queueContext(entry) {
  const insert=order=>{
    const at=order.findIndex(e=>e.media===current.media);
    if(at<0)return [entry];
    const keep=e=>e.media!==entry.media;
    return [...order.slice(0,at+1).filter(keep),entry,...order.slice(at+1).filter(keep)];
  };
  if(!canContinue())return [entry];
  const list=insert(sourceList);
  for(const key of ['shelf','channel','inboxFilters'])if(sourceList[key])list[key]=sourceList[key];
  if(playbackMode()==='shuffle'){
    shuffledOrder=insert(playbackOrder());
    shuffledSource=list;
  }
  return list;
}
function playQueued(entry) {
  select(entry,null,'queued');
}
function showManualQueue() {
  const rows=node('div','','manualRows');
  modal('queue',rows);
  sheet.classList.add('queueSheet');
  sheet.firstChild.replaceChildren(node('h2',t('queue')),command('done',()=>sheet.close(),'soft'));
  renderManualQueue(rows,sheet.firstChild);
}
function refreshManualQueue() {
  const rows=content.querySelector('.manualRows');
  if(rows)renderManualQueue(rows,$('#tools'));
  const panel=sheet.open && sheet.querySelector('.manualRows');
  if(panel)renderManualQueue(panel,sheet.firstChild);
}
function renderManualQueue(rows,tools) {
  const panel=tools===sheet.firstChild;
  tools.querySelector('[data-action=clearQueue]')?.remove();
  if(state.queue.length){
    const clear=action('clearQueue','trash',()=>{
      confirmAction('erase',()=>{
        state.queue=[];
        save();
        refreshManualQueue();
        updateControls();
        if(panel)showManualQueue();
      },t('clearQueueNote'),t('clearQueuePrompt'));
      if(panel)sheet.prompt.onCancel=showManualQueue;
    });
    if(panel)tools.lastChild.before(clear);else tools.append(clear);
  }
  rows.replaceChildren();
  const heading=text=>node('h3',text,'queueHeading');
  if(current){
    rows.append(heading(t('titlePlayback')),node('strong',current.title,'queueTitle'));
    if(canContinue()){
      const stop=node('input','','queueStop'),label=node('label');
      stop.type='checkbox';
      stop.checked=sleepUntil===-1;
      stop.onchange=()=>{
        sleepUntil=stop.checked?-1:0;
        updateSleep();
        refreshManualQueue();
      };
      label.append(stop,t('stopAfterEpisode'));
      rows.append(label);
    }
  }
  rows.append(heading(t('manualQueue')+' · '+state.queue.length));
  if(!state.queue.length)rows.append(node('p',t('emptyManual')));
  const buttons=[];
  for(const [i,entry] of state.queue.entries()){
    const play=command('play',()=>{
      if(panel)sheet.close();
      playQueued(entry);
    },'episode queueEpisode');
    if(!panel)readingRow(play,'queue',entry.media);
    play.dataset.media=entry.media;
    play.replaceChildren(glyph('play'));
    const line=row(play);
    line.classList.add('line');
    if(webUrl(entry.source)){
      const cover=button('',()=>{
        if(panel)sheet.close();
        openFeed({source:entry.source});
      },'channelLink queueCover');
      cover.title=t('expand');
      cover.append(artwork(entry));
      line.prepend(cover);
    }else play.append(artwork(entry));
    play.append(node('strong',entry.title));
    if(entry.show)play.append(node('small',entry.show));
    function edit(from,to){
      if(!play.isConnected||from<0||from===to||to>=buttons.length)return;
      const [moved]=state.queue.splice(from,1);
      if(to>=0)state.queue.splice(to,0,moved);
      save();
      refreshManualQueue();
      updateControls();
      rows.querySelectorAll('.queueEpisode')[Math.min(to<0?from:to,state.queue.length-1)]?.focus();
    }
    play.queueDrop=id=>edit(buttons.findIndex(b=>b.key===id),i);
    play.queueRemove=()=>edit(i,-1);
    line.oncontextmenu=event=>{
      const up=command('moveUp',()=>edit(i,i-1)),down=command('moveDown',()=>edit(i,i+1));
      up.disabled=i===0;
      down.disabled=i===buttons.length-1;
      options(entry,event,[up,down,command('removeEntry',play.queueRemove)]);
    };
    buttons.push(play);
    rows.append(line);
  }
  if(canContinue() && sleepUntil!==-1)rows.append(heading(t('continuation')),node('span',continuationLabel(),'queueTitle queueNext'));
}
function showQueue(restoreTop) {
  if (!current) return;
  if(!musicPlaying())return showManualQueue();
  const items=musicQueue();
  const rows=node('div','','queueRows');
  modal('musicQueue',rows);
  sheet.classList.add('queueSheet');
  sheet.firstChild.classList.add('musicQueueHeader');
  sheet.firstChild.replaceChildren(node('h3',t('musicQueue')),command('done',()=>sheet.close(),'soft'));
  sheet.addEventListener('close',()=>{if (!sheet.open) rows.remove();},{once:true});
  const locate=command('titlePlayback',()=>jump('smooth'),'soft');
  locate.hidden=typeof nativeModel==='undefined';
  sheet.firstChild.lastChild.before(locate);
  const playing=()=>rows.querySelector('.current');
  function jump(behavior) {
    playing()?.scrollIntoView({block:'center',behavior:reducedMotion.matches?'instant':behavior});
  }
  function updateLocator() {
    // Desktop hosts know the clipped viewport and update this on every scroll.
    if (typeof nativeModel!=='undefined') return;
    const active=playing()?.getBoundingClientRect(),bounds=rows.getBoundingClientRect();
    locate.hidden=!active || active.top<bounds.bottom && active.bottom>bounds.top;
  }
  rows.onscroll=updateLocator;
  rows.updateLocator=updateLocator;
  if (!items.length) rows.append(node('p',t('emptyQueue')));
  for (const [index,entry] of items.entries()) {
    // MusicQueueSheet keeps the list and its scroll position while switching tracks.
    const button=command('play',()=>select(entry,items),'episode');
    button.dataset.media=entry.media;
    const info=node('div');
    info.append(node('strong',entry.title),node('small',[entry.show,duration(entry)?time(duration(entry)):''].filter(Boolean).join('  ·  ')));
    button.replaceChildren(glyph('play'),info);
    numberTrack(button,entry,index,true);
    const line=row(button);
    line.classList.add('line');
    line.oncontextmenu=event=>options(entry,event);
    const heart=action('favorites','heart',()=>{
      const liked=flipFavorite(entry);
      heart.classList.toggle('active',liked);
      if (!rows.favoriteChanged) {
        rows.favoriteChanged=true;
        const origin=generation;
        sheet.addEventListener('close',()=>queueMicrotask(()=>{
          if (!sheet.open && sheet.classList.contains('queueSheet') && generation===origin && view==='library' && section==='music') refreshView();
        }),{once:true});
      }
      label(heart,liked?'favoriteOff':'favorites');
      save();
    },!!findEntry(state.favorites,entry));
    line.append(heart,action('moreActions','moreActions',()=>{
      const top=sheet.scrollTop;
      trackLists(entry,items,()=>{
        if (view==='library' && section==='music') refreshView();
        showQueue(top);
      });
    }));
    rows.append(line);
  }
  updateControls();
  if (Number.isFinite(restoreTop)) sheet.scrollTop=restoreTop;
  else jump('instant');
  updateLocator();
}
function updateControls() {
  syncWave();
  const playing=audio && !audio.paused;
  if (current) cancelDissolve?.();
  $('footer').hidden=!current;
  const play=$('#play');
  const music=musicPlaying(),failed=!!audio?.error;
  play.replaceChildren(glyph(failed?'refresh':playing?'pause':'play'));
  label(play,failed?'retryPlayback':playing?'pause':'play');
  label($('#back'),music?'prevTrack':'prevEp');
  label($('#next'),music?'nextTrack':'nextEp');
  const count=String(music?musicQueue().length:state.queue.length);
  const queue=$('#lineup');
  queue.replaceChildren(glyph('queue'),count);
  queue.title=t(music?'musicCount':'manualCount').replace('%lld',count);
  queue.setAttribute('aria-label',queue.title);
  if (current) {
    $('#track').textContent=current.title;
    $('#show').textContent=current.show||'';
    if ($('#artwork').dataset.media!==current.media) {
      $('#artwork').dataset.media=current.media;
      $('#artwork').replaceChildren(artwork(current));
    }
    $('#speed').disabled=!!current.live || music;
    const mixing=podcastMix?.index>=0;
    const prev=mixing?podcastMix.index>0:!current.live && !!adjacent(-1);
    const next=mixing || !current.live && (!!adjacent(1) || (!music && state.queue.length>0));
    for (const control of [$('#back'),$('#expandedBack')]) if (control) control.disabled=!prev;
    for (const control of [$('#next'),$('#expandedNext')]) if (control) control.disabled=!next;
    const big=$('#mainPlay');
    if (big) {
      big.replaceChildren(glyph(playing?'pause':'play'));
      label(big,playing?'pause':'play');
    }
  }
  for (const item of document.querySelectorAll('.episode')) {
    const active=current?.media===item.dataset.media;
    if (!item.dataset.media) continue;
    item.classList.toggle('current',active);
    item.firstChild.replaceWith(glyph(active && playing?'pause':'play'));
  }
  for(const control of document.querySelectorAll('.noteRow,.noteJump')){
    control.classList.toggle('current',current?.media===control.dataset.media);
  }
  for(const control of document.querySelectorAll('.episodePlay')){
    const icon=playing && current?.media===control.dataset.media?'pause':'play';
    control.replaceChildren(glyph(icon));
    label(control,icon);
  }
  if (sheet.open) sheet.querySelector('.queueRows')?.updateLocator?.();
  timeline();
}
function timeline() {
  const total=Number.isFinite(audio?.duration)?audio.duration:current?.total||0;
  const position=audio?.currentTime??current?.position??0;
  $('.stampCover')?.progress?.(position,total);
  $('#elapsed').textContent=time(position);
  $('#duration').textContent=current?.live?t('live'):time(total);
  const slider=$('#seek');
  $('#progress').value=total?Math.min(1,position/total):0;
  slider.disabled=!total || !!current?.live;
  if (!slider.matches(':active')) {
    slider.max=Math.floor(total);
    slider.value=Math.floor(position);
  }
  if (view==='player') {
    const expanded=$('#expandedSeek');
    if (expanded && !expanded.matches(':active')) {
      expanded.max=slider.max;
      expanded.value=slider.value;
      expanded.disabled=slider.disabled;
      $('#bigTime').textContent=time(position);
      $('#bigTotal').textContent=time(total);
    }
    content.querySelector('.split')?.followAt?.(position);
    const lines=content.querySelectorAll('[data-cue]');
    let active;
    for (const el of lines) if (+el.dataset.cue<=position) active=el;
    const old=content.querySelector('[data-cue].current');
    if (active!==old) {
      old?.classList.remove('current');
      active?.classList.add('current');
      if (active && playerTab==='lyrics') {
        const list=active.parentElement;
        if (!list.classList.contains('picking') && !(list.manualUntil>Date.now()))
          if (typeof nativeModel!=='undefined') active.scrollIntoView(); else list.scrollTo({top:active.offsetTop-(list.clientHeight-active.offsetHeight)/2,behavior:old && !reducedMotion.matches?'smooth':'auto'});
      }
    }
  }
}
function remember(ended=false) {
  if (!audio || !current || current.live || audio.readyState<1) return;
  current.position=ended || audio.ended || current.live?0:Math.floor(audio.currentTime);
  current.total=Number.isFinite(audio.duration)?Math.floor(audio.duration):0;
  current.updated=Date.now();
  checkpoint=current.position;
  if (ended && !state.played.includes(current.media)) state.played.push(current.media);
  state.prefs.resumeShelf=sourceList.shelf;
  state.prefs.resumeInboxFilters=sourceList.inboxFilters;
  if (current.media!==state.history[0]?.media || !state.resumeList?.length) {
    // Only display metadata and stable IDs. Do not persist signed stream URLs.
    state.resumeList=sourceList.length>1 && sourceList.length<=500 && (musicPlaying() || videoTrack(current))?
      sourceList.flatMap(e=>{
        if(e.local)return [{local:true,media:e.media}];
        if(siteTrack(e))return [siteItem(e.kind,e.id,e.title,{part:e.part,creator:e.creator,show:e.show,
          art:e.art,duration:e.duration,credits:e.credits})];
        if(isAudius(e.media))return [{media:e.media,online:true,title:e.title,show:e.show,art:e.art,duration:e.duration}];
        return [];
      }):[];
  }
  if(state.resumePoints){
    const key=resumeKey(current);
    if(state.resumePoints[key]){
      delete state.resumePoints[key];
      if(!Object.keys(state.resumePoints).length)delete state.resumePoints;
    }
  }
  state.history=[current,...state.history.filter(e=>e.media!==current.media)].slice(0,500);
  save();
}
function stop({switching=false}={}) {
  const old=audio;
  current=audio=null;
  if (!switching) {stopMix();sourceList=[];shuffledSource=null;shuffledOrder=[];}
  sleepUntil=0;
  if (old instanceof ProviderAudio) old.dispose();
  else if (old) {old.pause();old.removeAttribute('src');old.load();}
  if (navigator.mediaSession) navigator.mediaSession.metadata=null;
  if (!switching && view==='player') closePlayer();
  if (!switching) refreshManualQueue();
  updateControls();
}
function advance(direction,ended=false) {
  if (!current || current.live) return;
  if (ended && sleepUntil===-1) {sleepUntil=0;updateSleep();refreshManualQueue();return;}
  if (podcastMix?.index>=0 && (ended || direction<0 || !state.queue.length)) {
    const session=podcastMix;
    const target=session.index+direction;
    if(target<0)return;
    if(ended || target>=session.history.length)return nextMix(session);
    session.pending=null;
    session.index=target;
    const episode=session.history[target];
    return select(episode,[episode],'mix');
  }
  let entry;
  if (direction>0 && !musicPlaying() && state.queue.length) return playQueued(state.queue[0]);
  else if (ended && playbackMode()==='loop') entry=current;
  else entry=adjacent(direction);
  if (entry) select(entry,sourceList,'adjacent');
  else if (direction<0) seek(0);
  else if (!ended) notice('emptyQueue');
}
function select(entry,list,traversing=null,startAt=null) {
  if (!state.consent || !entry) return;
  const native=siteTrack(entry);
  if (native && !siteEnabled(entry.provider)) return notice('disabledSite');
  if ((!native && !state.prefs.music && (entry.local || entry.online || isAudius(entry.media))) ||
    (!state.prefs.radio && entry.live)) return notice('playback');
  const uri=native?'':localUri(entry)||webUrl(entry.media);
  if (!native && !uri) return notice('playback');
  notice();
  if (!traversing && audio && current.media===entry.media && !audio.error) {
    if (list && list!==sourceList) { sourceList=list; state.resumeList=[]; }
    if (startAt!==null) {
      current.position=startAt;
      if(audio.readyState>=1)audio.currentTime=startAt;
      if(audio.paused || audio.ended)audio.play().catch(()=>notice('playback'));
      return;
    }
    if (audio.ended) audio.currentTime=0;
    if (audio.paused) audio.play().catch(()=>notice('playback'));
    else audio.pause();
    return;
  }
  if(traversing!=='mix')stopMix();
  remember();
  const timer=sleepUntil;
  if(traversing==='queued')list=queueContext(entry);
  const context=list||(sourceList.some(e=>e.media===entry.media)?sourceList:[entry]);
  if (!traversing && list) shuffledSource=null;
  stop({switching:true});
  sleepUntil=timer;
  sourceList=context.length?context:[entry];
  const saved=findEntry(state.history,entry)||savedProgress(entry);
  current={...entry,position:startAt??saved?.position??0};
  if(saved?.total>0)current.total=saved.total;
  checkpoint=current.position;
  const player=audio=native||typeof nativeModel!=='undefined'?new ProviderAudio(entry):new Audio();
  // 旧播放器的 pause / ended 可能在换集后才到达。
  const on=(event,fn)=>player.addEventListener(event,()=>{if (audio===player) fn();});
  on('loadedmetadata',()=>{
    if (current.position && current.position<player.duration) player.currentTime=current.position;
    timeline();
  });
  let lastPosition=0;
  const anchor=()=>{lastPosition=player.currentTime;lastTick=performance.now();};
  on('seeking',anchor);
  on('seeked',anchor);
  on('playing',()=>{
    anchor();
    if (native) state.siteRecent=[entry,...state.siteRecent.filter(x=>x.media!==entry.media)].slice(0,60);
    state.queue=state.queue.filter(e=>e.media!==entry.media);
    state.played=state.played.filter(id=>id!==entry.media);
    remember();
    refreshManualQueue();
    updateControls();
  });
  on('pause',()=>{remember();updateControls();});
  on('ended',()=>{remember(true);updateControls();advance(1,true);});
  on('error',()=>{notice(native?'siteUnavailable':'playback');updateControls();});
  on('seeked',()=>{remember();timeline();});
  on('timeupdate',()=>{
    const now=performance.now();
    if (!current.live && !player.paused && !player.seeking && player.readyState>=3) {
      const date=day();
      if (state.stats[0]?.date!==date) state.stats.unshift({date,seconds:0});
      const wall=Math.min(2,(now-lastTick)/1000);
      const elapsed=player.currentTime-lastPosition;
      if (elapsed>0 && elapsed<=wall*player.playbackRate+.25) {
        state.stats[0].seconds+=wall;
        countListening(current,Math.round(elapsed*1000));
      }
    }
    lastTick=now;
    lastPosition=player.currentTime;
    timeline();
    if (!current.live && Math.abs(player.currentTime-checkpoint)>=5) remember();
  });
  player.defaultPlaybackRate=entry.live || musicPlaying()?1:parseFloat(state.prefs.speed);
  player.volume=state.prefs.volume;
  if (!native) player.src=uri;
  player.playbackRate=player.defaultPlaybackRate;
  player.play().catch(()=>{if (player===audio) notice('playback');});
  if ('MediaMetadata' in window && navigator.mediaSession) {
    navigator.mediaSession.metadata=new MediaMetadata({title:entry.title,artist:entry.show||''});
  }
  updateControls();
  if (view==='player') playerPage(playerTab==='lyrics' && (native || entry.local)?'lyrics':'titlePlayback');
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
  const keepReading=view==='player' && !audio && current?.media===e.media && ['transcript','chapters','lyrics'].includes(playerTab);
  const page=playerTab;
  if (!audio || current.media!==e.media) select(e,[e]);
  else if (audio.paused) select(current);
  if (keepReading && audio) playerPage(page);
  const target=audio;
  if (!target || current?.media!==e.media) return;
  if (target.readyState) seek(at);
  else target.addEventListener('loadedmetadata',()=>{if (audio===target) seek(at);},{once:true});
}
const seals={happy:'喜',healed:'暖',excited:'燃',surprised:'惊',thought:'思',insight:'悟',sad:'悲',angry:'怒',tired:'疲'};
function annotate(stamp=false) {
  if (!current) return;
  const record={entry:{...current},at:Math.floor(audio?.currentTime??current.position??0),date:Date.now()};
  const add=text=>{
    if (stamp) state.stamps=state.stamps.filter(n=>n.entry.media!==record.entry.media);
    (stamp?state.stamps:state.notes).unshift({...record,text});
    save();
    sheet.close();
    if (view==='player') playerPage(stamp?'footprints':'notes');
  };
  if (!stamp) return ask('note',add);
  const choices=node('div','','moods');
  for (const key of Object.keys(seals))
    choices.append(command(key,()=>add(key),'soft'));
  modal('stamp',choices);
}
function sleepTimer() {
  const set=value=>{sleepUntil=value;sheet.close();updateSleep();};
  modal('timer',...[15,30,45,60].map(n=>button(n+' '+t('minutes'),()=>set(Date.now()+n*60000))),
    command('end',()=>set(-1)),command('addTime',()=>set(Math.max(Date.now(),sleepUntil)+300000)),command('close',()=>set(0)));
}
function updateSleep() {
  if (sleepUntil>0 && Date.now()>=sleepUntil) {
    if(podcastMix?.index<0)stopMix();
    else if(podcastMix)podcastMix.pending=null;
    audio?.pause();
    sleepUntil=0;
  }
  const timer=$('#timer');
  if (timer) timer.textContent=sleepUntil===-1?t('end'):sleepUntil?time((sleepUntil-Date.now())/1000):t('timer');
}
setInterval(updateSleep,1000);
function parseCues(text) {
  const seconds=value=>String(value).replace(',','.').split(':').reduce((n,p)=>n*60+Number(p),0);
  if (/^[\s]*[\[{]/.test(text)) {
    let doc;
    try {doc=JSON.parse(text);} catch {if (!text.includes('-->')) return [{at:0,text}];}
    if (doc) return (doc.chapters||doc.segments||doc).map(c=>({at:seconds(c.startTime??c.start??0),end:seconds(c.endTime??c.end),text:c.title||c.body||c.text}));
  }
  if (!text.includes('-->')) return [{at:0,text}];
  return text.replace(/\r/g,'').split(/\n\s*\n/).flatMap(block=>{
    const match=block.match(/([\d:.,]+)\s*-->\s*([\d:.,]+)[^\n]*\n([\s\S]+)/);
    return match?[{at:seconds(match[1]),end:seconds(match[2]),text:match[3].replace(/<[^>]+>/g,'')}]:[];
  });
}
function parseLrc(text) {
  const offset=Number(text.match(/\[offset:([+-]?\d+)\]/i)?.[1]||0)/1000;
  const result=[];
  for (const line of text.split(/\r?\n/)) {
    const words=line.replace(/^(\[\d+:\d+(?:\.\d+)?\])+/,'').trim();
    if (!words) continue;
    for (const match of line.matchAll(/\[(\d{1,3}):(\d{2}(?:\.\d{1,3})?)\]/g)) {
      if (result.length>=5000) throw Error();
      result.push({at:Math.max(0,+match[1]*60+Number(match[2])+offset),text:words});
    }
  }
  return result.sort((a,b)=>a.at-b.at);
}
async function lyricsPage(box) {
  const entry=current;
  const record=findEntry(state.lyrics,entry);
  const controls=group(command('importLrc',()=>{
    const input=node('input');
    input.type='file';
    input.accept='.lrc';
    input.onchange=async()=>{
      const file=input.files[0];
      if (!file) return;
      try {
        if (file.size>512*1024) throw Error();
        const text=await file.text();
        if (!parseLrc(text).length) throw Error();
        if (!box.isConnected || current!==entry) return;
        state.lyrics=[{media:entry.media,text},...state.lyrics.filter(n=>n.media!==entry.media)];
        changed();
      } catch {notice('noLyrics');}
    };
    input.click();
  },'soft'));
  box.append(controls);
  let cues=[],failed=false;
  if (record) cues=parseLrc(record.text);
  else if (videoTrack(entry)) {
    const loading=node('p',t('loading'));
    box.append(loading);
    try {
      const ref=await videoPart(entry);
      const {data}=await platformRequest('captions',ref);
      const subs=data?.subtitle?.subtitles||[];
      const preferred=subs.find(s=>s.lan?.startsWith(document.documentElement.lang.split('-')[0]))||subs[0];
      if (!preferred?.subtitle_url) return box.append(node('p',t('noLyrics')));
      const url=new URL(preferred.subtitle_url,'https://www.bilibili.com');
      if (!box.isConnected || current!==entry || url.protocol!=='https:' || url.username || url.password ||
          url.port || !url.hostname.endsWith('.hdslb.com')) throw Error();
      const text=await fetchText(url.href);
      if (!box.isConnected || current!==entry) return;
      if (text.length<=1048576) cues=JSON.parse(text).body.slice(0,5000)
        .filter(c=>Number.isFinite(c.from) && c.from>=0 && typeof c.content==='string')
        .map(c=>({at:c.from,text:c.content})).sort((a,b)=>a.at-b.at);
    } catch {failed=true;} finally {loading.remove();}
  } else if (cloudSong(entry)) {
    const loading=node('p',t('loading'));
    box.append(loading);
    try {
      const data=await platformRequest('lyrics',{id:entry.id,lv:'-1',tv:'-1',kv:'-1'});
      if (!box.isConnected || current!==entry) return;
      const text=data.lrc?.lyric;
      if (!data.nolyric && !data.uncollected && typeof text==='string' && text.length<=524288)
        cues=parseLrc(text);
    } catch {failed=true;} finally {loading.remove();}
  }
  if (failed) return box.append(command('retryLyrics',()=>playerPage('lyrics'),'soft'));
  if (!cues.length) return box.append(node('p',t('noLyrics')));
  if (record) controls.append(action('delete','close',()=>confirmAction('delete',()=>{
    state.lyrics=state.lyrics.filter(n=>n!==record);
    changed();
  })));
  const lines=node('div','','lyricLines'),selected=new Set();
  let picking=false;
  const selectLines=command('selected',()=>setPicking(true),'soft');
  selectLines.textContent=t('excerptLyrics');
  const excerpt=command('shareLyrics',()=>{
    const rows=cues.filter(cue=>selected.has(cue));
    sharePoster(entry,rows.map(c=>c.text).join('\n'),rows[0].at,true);
  },'primary');
  const count=node('small'),cancel=command('cancel',()=>setPicking(false));
  const selectBar=group(cancel,count,excerpt);
  function setPicking(value) {
    picking=value;
    lines.classList.toggle("picking",value);
    selected.clear();
    lines.querySelectorAll('[aria-pressed]').forEach(b=>b.removeAttribute('aria-pressed'));
    controls.hidden=value;
    selectBar.hidden=!value;
    excerpt.disabled=true;
    count.textContent='0 / 6';
  }
  controls.prepend(selectLines);
  setPicking(false);
  lines.addEventListener('wheel',()=>{lines.manualUntil=Date.now()+3500;},{passive:true});
  for (const cue of cues) {
    const item=button(cue.text,()=>{
      if (!picking) {lines.manualUntil=0;return replay(entry,cue.at);}
      if (!selected.delete(cue)) {
        const length=[...selected,cue].reduce((n,c)=>n+Array.from(c.text).length,0);
        if (selected.size>=6 || length>180) return notice('lyricsLimit');
        selected.add(cue);
      }
      item.setAttribute('aria-pressed',String(selected.has(cue)));
      excerpt.disabled=!selected.size;
      count.textContent=selected.size+' / 6';
    },'cue');
    item.oncontextmenu=event=>{
      event.preventDefault();
      if (!picking) setPicking(true);
      item.click();
    };
    item.dataset.cue=cue.at;
    lines.append(item);
  }
  box.append(selectBar,lines);
  if (typeof nativeModel!=='undefined') { timeline(); return; }
  const observer=new ResizeObserver(()=>{
    if (!lines.isConnected) return observer.disconnect();
    lines.style.paddingBlock=Math.max(0,(lines.clientHeight-48)/2)+'px';
    const active=lines.querySelector('.current');
    if (active && !picking) lines.scrollTop=active.offsetTop-(lines.clientHeight-active.offsetHeight)/2;
  });
  observer.observe(lines);
  timeline();
}
// Keep the original column mounted beneath the modal, including scroll and search state.
function closePlayer(restore=true) {
  const panel=$('#playerWindow');
  if (!panel) return;
  view=previous;
  night=false;
  document.body.insertBefore($('#notice'),$('footer'));
  panel.close();
  panel.remove();
  updateControls();
  if (restore && view==='library' && ['bilibili','music'].includes(section)) refreshView();
}
function playerPage(key='titlePlayback') {
  if (!current) return;
  if (view!=='player') previous=view;
  const oldPage=view==='player'?playerTab:null;
  playerTab=key;
  // Rebuild the underlying cover or lyrics on an advance without dismissing
  // the music queue. The queue owns its viewport until the user leaves it.
  if (sheet.open && !(musicPlaying() && sheet.querySelector('.queueRows'))) sheet.close();
  view='player';
  let panel=$('#playerWindow');
  if (!panel) {
    panel=node('dialog');
    panel.id='playerWindow';
    label(panel,'titlePlayback');
    panel.oncancel=e=>{e.preventDefault();closePlayer();};
    panel.onclick=e=>{
      if (e.target!==panel) return;
      const r=panel.getBoundingClientRect();
      if (e.clientX<r.left || e.clientX>r.right || e.clientY<r.top || e.clientY>r.bottom) closePlayer();
    };
    content.append(panel);
  }
  const toolbar=row(action('goBack','down',goBack),node('strong',t('titlePlayback')),group(
    ...(casting || (!current.online && !isAudius(current.media) && webUrl(current.media))?[action('cast','cast',()=>castPanel(),!!casting)]:[]),
    ...(!musicPlaying()?[action('shareMoment','share',()=>sharePoster(current,'',current.live?undefined:audio?.currentTime??current.position??0))]:[]),
    action(night?'stopNight':'night','moon',()=>{night=!night;playerPage(key);},night)));
  toolbar.classList.add('playerToolbar');
  const musicPages=musicPlaying() || siteTrack(current);
  // The dialog survives page changes. Drop detached controls on every rebuild.
  panel.musicLayout=null;
  const pages=musicPages?['titlePlayback','lyrics']:['titlePlayback','details'];
  if (!current.live && !current.local && !current.guide && !current.online && !isAudius(current.media)) pages.push('transcript');

  const pane=node('div','','player'+(night?' night':''));
  panel.onwheel=e=>e.stopPropagation();
  const box=node('section','','reading');
  const tabs=group(...pages.map(k=>command(musicPages && k==='titlePlayback'?'cover':k,()=>playerPage(k),k===key?'active':'')));
  tabs.classList.add('pages');
  if (!musicPages) {
    tabs.classList.add('pageDots');
    for (const b of tabs.children) {
      label(b,b.dataset.action);
      b.setAttribute('aria-pressed',String(b.dataset.action===key));
    }
  }
  if (!pages.includes(key)) tabs.append(command(key,()=>playerPage(),'active'));
  pane.append(box,tabs);
  panel.replaceChildren(toolbar,pane,$('#notice'));
  if (!panel.open) {panel.showModal();panel.focus({preventScroll:true});}
  panel.scrollTop=0;
  pager(pane,box,pages,key,playerPage);
  for (const type of ['touchstart','touchmove','touchend','touchcancel'])
    panel['on'+type]=event=>event.stopPropagation();
  const delta=pages.indexOf(key)-pages.indexOf(oldPage);
  if (pages.includes(oldPage) && pages.includes(key) && Math.abs(delta)===1) slideIn(box,delta*72);
  if (key==='details') {
    box.append(node('h2',t('details')),node('p',current.summary||t('noDetails')));
  } else if (key==='notes' || key==='footprints') showNotes(key,box,current.media);
  else if (key!=='titlePlayback' && key!=='lyrics') {
    cues(box,key);
    const mini=action('play','play',()=>select(current));
    mini.id='mainPlay';
    mini.classList.add('mini');
    tabs.prepend(mini);
    updateControls();
  }
  else {
    box.classList.add('album');
    const cover=button('',()=>annotate(true),'stampCover');
    const musicArt=musicPlaying();
    cover.append(inkWave(),musicArt && !current.art?node('span','','recordArt'):artwork(current));
    label(cover,'stamp');
    const title=node('div');
    const entry=current;
    const channel=entry.source && !entry.online && !entry.local && !entry.live?
      button(entry.show,()=>{closePlayer(false);openFeed({source:entry.source});},'showLink'):
      node('small',[entry.show,cloudSong(entry)?t('netease'):isAudius(entry.media)?'Audius':''].filter(Boolean).join(' · '));
    title.append(node('h2',entry.title),channel);
    const play=action('play','play',()=>select(current));
    play.id='mainPlay';
    const transport=group(play);
    transport.classList.add('transport');
    if (key==='lyrics') {
      const page=node('div','','lyricsPane');
      box.append(page,title);
      lyricsPage(page);
    } else box.append(cover,title);
    if (musicPages) {
      toolbar.lastChild.prepend(action('details','info',()=>playerPage('details')));
      tabs.classList.add('musicPages');
      box.insertBefore(tabs,title);
    }
    const volume=node('input');
    volume.type='range';volume.min=0;volume.max=1;volume.step=.01;volume.value=state.prefs.volume;
    label(volume,'volume');
    const volumeLabel=()=>t('volume')+' · '+Math.round(+volume.value*100)+'%';
    volume.oninput=()=>{
      state.prefs.volume=+volume.value;
      if(audio)audio.volume=+volume.value;
      if(sheet.open && sheet.classList.contains('volumeSheet'))sheet.querySelector('h2').textContent=volumeLabel();
    };
    volume.onchange=save;
    const timer=command('timer',sleepTimer);
    timer.id='timer';
    const favorite=action('favorites','heart',()=>videoTrack(current)?pinItem(current):toggleFavorite(current),
      videoTrack(current)?siteFavorite(current):!!findEntry(state.favorites,current));
    const nativeMusic=musicPlaying() && typeof nativeModel!=='undefined';
    const more=action('moreActions','moreActions',event=>{
      if(!nativeMusic)return options(current,event);
      // Keep desktop-only actions reachable without adding a second control
      // row below MusicActions or reducing the lyrics viewport.
      const extra=[command('details',()=>playerPage('details')),
        command(night?'stopNight':'night',()=>{night=!night;playerPage(key);}),
        button(sleepUntil?t('timer')+' · '+timer.textContent:t('timer'),sleepTimer),
        command('volume',()=>{
          modal('volume',volume);
          sheet.classList.add('volumeSheet');
          sheet.querySelector('h2').textContent=volumeLabel();
        })];
      const lrc=box.querySelector('[data-action=importLrc]');
      if(lrc && box.querySelector('.lyricLines'))extra.push(command('importLrc',()=>lrc.click()));
      return options(current,event,undefined,extra);
    });
    const controls=group(favorite,timer,action('queue','queue',showQueue),more);
    if (musicPlaying()) {
      const mode=command('order',()=>{
        setPlaybackMode(playModes[(playModes.indexOf(playbackMode())+1)%playModes.length]);
        updateMode();
      });
      mode.id='musicMode';
      function updateMode() {
        const value=playbackMode();
        mode.textContent=t(value==='loop'?'repeatSong':value);
        mode.dataset.action=value;
      }
      updateMode();
      controls.replaceChildren(favorite,mode,action('shareSong','share',()=>sharePoster(current)),
        action('musicQueue','queue',showQueue));
      if(nativeMusic){
        const route=toolbar.querySelector('[data-action=cast]');
        toolbar.lastChild.replaceChildren(...(route?[route]:[]),more);
      }else toolbar.lastChild.append(more);
    }
    if (!current.live) {
      const seekbar=node('input'),position=node('small'),total=node('small');
      seekbar.type='range';seekbar.id='expandedSeek';seekbar.value=0;
      label(seekbar,'seek');
      seekbar.onchange=()=>seek(+seekbar.value);
      position.id='bigTime';total.id='bigTotal';
      const track=node('div','','largeTrack');
      track.append(seekbar,row(position,total));
      if (current.chapters || /(^|\n)\d+:\d\d/.test(current.summary||''))
        box.append(chapterEntry(cover,entry));
      box.append(track);
      const music=musicPlaying();
      const previous=action(music?'prevTrack':'prevEp','prev',()=>advance(-1));
      const next=action(music?'nextTrack':'nextEp','skip',()=>advance(1));
      previous.id='expandedBack';next.id='expandedNext';
      transport.prepend(previous);
      transport.append(next);
      if (!music) {
        for (const [key,dir] of [['skipBack',-1],['skipAhead',1]]) {
          const b=button((dir<0?'−':'+')+state.prefs[key],()=>seek((audio?.currentTime??current.position??0)+dir*state.prefs[key]));
          label(b,key);
          if (dir<0) transport.prepend(b);else transport.append(b);
        }
      }
      if (!music) controls.prepend(picker(speedOptions.map(v=>[v,v]),state.prefs.speed,v=>{
        $('#speed').value=v;$('#speed').onchange();
      },'speed'));
      if (!music) controls.append(action('note','note',()=>annotate()),action('notes','queue',()=>playerPage('notes')),
        action('stamp','stamp',()=>annotate(true)));
    }
    box.append(transport,controls);
    if(nativeMusic){
      // The sleep timer still updates while its menu is closed.
      timer.hidden=true;
      box.append(timer);
      panel.musicLayout={toolbar,cover,tabs,title,transport,controls,box};
    }else box.append(group(musicPlaying()?timer:keys(playModes,playbackMode(),setPlaybackMode,'order'),volume));
    updateControls();
    updateSleep();
  }
}
