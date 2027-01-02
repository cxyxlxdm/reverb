'use strict';

// Per-window row identities live only in the model. The hosts see transient control IDs.
const libraryReading=new Map();
let localMusicQuery='';
function readingRow(widget,list,key){
  if(view==='library' && list && key)widget.reading={list,key};
}
function forgetVideoReading(){
  libraryReading.delete('activity');
  libraryReading.delete('followingUsers');
}
function episodeList(){
  if(view!=='library')return '';
  if(pinnedPlaylist(tab))return tab;
  if(section==='recent')return 'recent-'+range;
  if(section==='music')return musicTab==='local'?'local':musicTab==='mine'?'mine':'';
  return ['favorites','downloads'].includes(section)?section:'';
}
let mineSource='favorites';
let hideFinished=false, range='all', onlyOffline=false, musicTab='online', playlist='', busy=false;
const jobs=new Map();
const allEpisodes=()=>unique(state.feeds.flatMap(feedEntries),'media').sort((a,b)=>b.date-a.date);
const duration=e=>String(e.total||e.duration||0).split(':').reduce((n,p)=>n*60+Number(p),0);
function refreshView() {
  const top=$('main').scrollTop;
  if (view==='library') library(section);
  else if (view==='inbox') inbox();
  else if (view==='detail') showFeed(detail);
  else if (view==='player') playerPage(playerTab);
  else discover();
  $('main').scrollTop=top;
  updateControls();
}
function changed() {sheet.close();save();refreshView();}
function flipFavorite(e) {
  const existing=findEntry(state.favorites,e);
  if (existing) state.favorites.splice(state.favorites.indexOf(existing),1);
  else state.favorites.unshift(e);
  return !existing;
}
function toggleFavorite(e) {
  flipFavorite(e);
  changed();
}
function enqueue(entry,first=false) {
  state.queue=state.queue.filter(e=>e.media!==entry.media);
  if (first) state.queue.unshift(entry);
  else state.queue.push(entry);
  changed();
}
// File state follows the media, even if the row was recreated by a filter
// or navigation while the native host was writing the temporary file.
function updateEpisodeFile(button){
  const media=button.dataset.media;
  const job=jobs.get(media);
  const file=state.downloads.find(e=>e.media===media);
  const key=file?'eraseFile':'download';
  button.disabled=!!job || !file && button.unavailable;
  if(button.dataset.action!==key){
    button.dataset.action=key;
    button.replaceChildren(glyph(file?'check':'download'));
  }
  const caption=job?t('downloading')+(job.percent<0?'':' '+job.percent+'%'):
    t(file?'fileSaved':button.unavailable?'fileUnavailable':'downloads');
  button.title=caption;
  button.setAttribute('aria-label',caption);
}
function updateTransfer(media){
  if(view!=='detail')return;
  for(const button of content.querySelectorAll('.episodeFile')){
    if(button.dataset.media===media)updateEpisodeFile(button);
  }
}
async function download(entry) {
  sheet.close();
  if (entry.online || isAudius(entry.media) || busy || jobs.has(entry.media) || localUri(entry) || !webUrl(entry.media) || entry.live) return;
  const owner=state;
  const job={percent:-1};
  jobs.set(entry.media,job);
  updateTransfer(entry.media);
  if(view!=='detail')notice('downloading');
  try {
    const result=JSON.parse(await call('download',entry.media,percent=>{
      // The final file is available only after length validation and rename.
      if(jobs.get(entry.media)!==job || !Number.isInteger(percent) || percent<=job.percent || percent>=100)return;
      job.percent=percent;
      updateTransfer(entry.media);
    }));
    if (owner!==state || !state.consent) return await call('delete',result.id);
    files[result.id]=result.uri;
    state.downloads.unshift({...entry,id:result.id,size:result.size});
    await save();
    if (!sheet.open && view==='library' && section==='downloads') refreshView();
    if(view!=='detail')notice('saved');
  } catch {notice('network');}
  finally {jobs.delete(entry.media);updateTransfer(entry.media);}
}
async function eraseFile(entry) {
  if (current?.media===entry.media) {remember();stop();}
  if(sourceList.some(e=>e.media===entry.media)){
    const remaining=sourceList.filter(e=>e.media!==entry.media);
    if(sourceList.channel)remaining.channel=sourceList.channel;
    if(sourceList.shelf)remaining.shelf=sourceList.shelf;
    if(sourceList.inboxFilters)remaining.inboxFilters=sourceList.inboxFilters;
    sourceList=remaining;
  }
  await call('delete',entry.id);
  delete files[entry.id];
  state.downloads=state.downloads.filter(e=>e.id!==entry.id);
  if (entry.local) {
    for (const key of ['tracks','favorites','queue','history']) state[key]=state[key].filter(e=>e.media!==entry.media);
    state.lyrics=state.lyrics.filter(item=>item.media!==entry.media);
    for (const list of state.lists) list.items=list.items.filter(id=>id!==entry.media);
    state.notes=state.notes.filter(n=>n.entry.media!==entry.media);
    state.stamps=state.stamps.filter(n=>n.entry.media!==entry.media);
  }
}
function removeFile(e) {
  confirmAction('delete',async()=>{
    try {await eraseFile(e);if(!current && view==='player') goBack();changed();}
    catch {notice('storage');}
  });
}
function queueCommands(e,edits) {
  const next=command('nextPlay',()=>enqueue(e,true));
  if(edits)return [next,...edits];
  const toggle=command(findEntry(state.queue,e)?'removeEntry':'queueAdd',()=>{
    if(findEntry(state.queue,e)){
      state.queue=state.queue.filter(item=>item.media!==e.media);
      changed();
    }else enqueue(e);
  });
  return [next,toggle];
}
function options(e,event,queueActions,extra=[]) {
  if (siteTrack(e)) return siteOptions(e,event,undefined,queueActions,extra);
  const done=state.played.includes(e.media);
  const actions=[
    command(findEntry(state.favorites,e)?'favoriteOff':'favorites',()=>toggleFavorite(e)),
    ...queueCommands(e,queueActions)];
  if (!e.live) actions.push(command(done?'unplayed':'played',()=>{
    if (done) state.played=state.played.filter(id=>id!==e.media);
    else state.played.push(e.media);
    changed();
  }));
  if (e.source) actions.push(command('expand',()=>{sheet.close();openFeed({source:e.source});}));
  if (e.local || isAudius(e.media)) {
    actions.push(command('addList',()=>choosePlaylist([e])));
    actions.push(...playlistCommands(e));
    if (e.local) actions.push(command('delete',()=>removeFile(e),'danger'));
  } else if (!e.live && !e.guide && !e.online && !isAudius(e.media)) {
    const file=findEntry(state.downloads,e);
    actions.push(file?command('eraseFile',()=>removeFile(file),'danger'):
      command(jobs.has(e.media)?'downloading':'download',()=>download(e)));
  } else if (e.live && !findEntry(state.stations,e)) {
    actions.push(command('stationAdd',()=>addStation(e)));
  } else if (e.live) {
    actions.push(...stationActions(findEntry(state.stations,e)));
  }
  actions.push(command('shareImage',()=>sharePoster(e)));
  if (event && typeof bridge!=='undefined') return itemMenu(event,[...extra,...actions]);
  modal('moreActions',node('strong',e.title),...extra,...actions);
}
// Each page owns its selection. Filtering and loading another page must not
// change the order in which the chosen episodes will be enqueued.
function selectableEpisodes(entries,parent=content,search=null) {
  const tools=$('#tools'),box=node('div'),picked=new Set();
  const filter=search||node('input','','episodeFilter');
  if(!search){
    filter.hidden=true;
    filter.type='search';
    filter.placeholder=t('episodeFilter');
    parent.append(filter);
  }
  parent.append(box);
  let selecting=false,previousTools,visible=[],drawn=60,wasHidden;
  const enter=action('multi','checklist',()=>{
    previousTools=Array.from(tools.children);
    selecting=true;
    wasHidden=filter.hidden;
    // Channel search is optional. Entering selection must not open a blank
    // editor or clear a query the user already typed.
    if(!search)filter.hidden=false;
    const toggle=previousTools.find(item=>item.dataset.action==='episodeResults');
    tools.replaceChildren(...(toggle?[toggle]:[]),count,...(compact?[]:[all,submit]),done);
    render();
  });
  // Long translations and larger type use the Mac compact count menu.
  const compact=innerWidth<960 || state.prefs.fontScale>110 || !locales[locale].startsWith('zh');
  const count=compact?button('',event=>itemMenu(event,[all,submit])):node('small');
  count.classList.add('pickCount');
  const done=command('done',finish);
  const all=command('allSelected',()=>{
    for(const e of visible)picked.add(e.media);
    update();
  });
  const submit=command('queueAdd',()=>{
    const seen=new Set(state.queue.map(e=>e.media));
    let added=0;
    for(const e of entries){
      if(!picked.has(e.media)||seen.has(e.media))continue;
      seen.add(e.media);
      state.queue.push(e);
      added++;
    }
    if(added)save();
    finish();
    notice(added?'episodesAdded':'episodesQueued','',added);
  });
  function finish(){
    selecting=false;
    picked.clear();
    tools.replaceChildren(...previousTools);
    if(wasHidden){filter.hidden=true;filter.value='';}
    render();
  }
  function update(){
    all.disabled=visible.every(e=>picked.has(e.media));
    submit.disabled=!picked.size;
    count.textContent=t('episodeCount').replace('%lld',picked.size)+(compact?' ▾':'');
    for(const input of box.querySelectorAll('.episodeCheck')){
      input.checked=picked.has(input.dataset.media);
      input.parentNode.querySelector('.episode').setAttribute('aria-pressed',String(input.checked));
    }
  }
  const selection={picked,toggle(e){
    if(picked.has(e.media))picked.delete(e.media);else picked.add(e.media);
    update();
  }};
  function render(){
    drawn=Math.max(drawn,box.querySelectorAll('.episode').length);
    visible=entries.filter(e=>(!selecting||!e.live)&&matches(filter.value,e.title,search?'':e.show));
    visible.roomy=true;
    if(view==='inbox'){
      visible.shelf='inbox';
      visible.inboxFilters={onlyOffline,hideFinished};
      const filters=content.querySelector('.inboxFilters');
      if(filters)filters.hidden=selecting;
    }
    if(entries.channel)visible.channel=entries.channel;
    if(entries.shelf)visible.shelf=entries.shelf;
    box.replaceChildren();
    episodes(visible,box,false,selecting?selection:null,drawn);
    if(selecting)update();
  }
  if(entries.some(e=>!e.live))tools.append(enter);
  filter.oninput=render;
  render();
}
function numberTrack(item,entry,index,showSource=false) {
  item.dataset.trackNumber=String(index+1).padStart(2,'0');
  item.dataset.duration=duration(entry)?time(duration(entry)):'';
  const source=cloudSong(entry)?t('netease'):isAudius(entry.media)?'Audius':t('local');
  item.dataset.artist=[showSource?source:'',entry.show].filter(Boolean).join(' · ');
}
function episodeDuration(seconds){
  const mins=Math.floor(seconds/60);
  return mins>=60?t('episodeHours').replace('%lld',Math.floor(mins/60)).replace('%lld',mins%60):
    t('episodeMinutes').replace('%lld',mins);
}
function episodes(entries,parent=content,byDate=false,selection=null,initial=60) {
  const list=node('div','','episodes');
  if (!entries.length) {parent.append(node('p',t('emptyList')));return;}
  const history=new Map(state.history.map(e=>[e.media,e]));
  const dates=new Intl.DateTimeFormat(locales[locale],{year:'numeric',month:entries.roomy?'short':'long',day:'numeric'});
  const reading=episodeList(),anchor=libraryReading.get(reading);
  if(anchor){
    const i=entries.findIndex(e=>e.media===anchor);
    if(i>=initial)initial=60*Math.ceil((i+1)/60);
  }
  let count=0,date='';
  function more() {
    const end=count+(count?60:initial);
    for (const [offset,e] of entries.slice(count,end).entries()) {
      if (byDate) {
        const next=e.date?dates.format(new Date(e.date)):t('episodeResults');
        if (next!==date) list.append(node('h3',date=next));
      }
      const item=button('',()=>selection?selection.toggle(e):select(e,entries),'episode');
      if(entries.roomy)item.classList.add('channelEpisode');
      item.dataset.media=e.media;
      if(!selection)readingRow(item,reading,e.media);
      const progress=(history.get(e.media)||savedProgress(e))?.position;
      const done=state.played.includes(e.media);
      if(entries.roomy)item.classList.toggle('finishedEpisode',done);
      const showDate=!byDate && (!entries.roomy || entries.channel || view==='inbox' || view==='discover');
      const meta=[
        entries.roomy&&done?t('episodePlayed'):'',
        entries.discovery&&videoTrack(e)?t('videoSource'):'',
        view!=='detail'?e.show:'',
        showDate && e.date?dates.format(new Date(e.date)):'',
        e.live?t('live'):duration(e)?(entries.roomy?episodeDuration(duration(e)):time(duration(e))):'',
        entries.roomy?'':done?t('finished'):progress?'▶ '+time(progress):'',
        !entries.roomy&&findEntry(state.downloads,e)?t('downloads'):''
      ].filter(Boolean);
      const details=node('div');
      details.append(node('strong',e.title),node('small',meta.join('  ·  ')));
      item.append(glyph('play'));
      let channelLink;
      const channel=view!=='detail' && webUrl(e.source);
      if (channel && !selection) {
        const link=button('',()=>openFeed({source:e.source}),'channelLink');
        link.title=e.show||e.title;
        link.setAttribute('aria-label',link.title);
        link.append(artwork(e));
        channelLink=link;
      } else item.append(artwork(e));
      item.append(details);
      if (view==='library' && section==='music') numberTrack(item,e,count+offset,!!pinnedPlaylist(tab) || musicTab==='mine');
      const line=row(item);
      if (channelLink) {
        line.prepend(channelLink);
        line.classList.add('hasChannel');
      }
      line.classList.add('line');
      if(selection){
        const input=node('input','','episodeCheck');
        input.type='checkbox';
        input.dataset.media=e.media;
        input.checked=selection.picked.has(e.media);
        input.setAttribute('aria-label',e.title);
        input.onchange=()=>selection.toggle(e);
        item.setAttribute('aria-pressed',String(input.checked));
        line.prepend(input);
        list.append(line);
        continue;
      }
      if(entries.roomy){
        const icon=current?.media===e.media && audio && !audio.paused?'pause':'play';
        const play=action(icon,icon,()=>select(e,entries));
        play.classList.add('episodePlay');
        play.dataset.media=e.media;
        line.append(play);
        if(entries.shelf==='favorites')line.append(action('favoriteOff','heart',()=>toggleFavorite(e),true));
        if(entries.shelf==='downloads')line.append(action('eraseFile','trash',()=>removeFile(e)));
      }
      if (entries.channel) {
        const saveEpisode=action('download','download',()=>{
          const file=findEntry(state.downloads,e);
          return file?removeFile(file):download(e);
        });
        saveEpisode.dataset.media=e.media;
        saveEpisode.unavailable=!!(e.online||e.live||!webUrl(e.media)||siteTrack(e)||isAudius(e.media));
        updateEpisodeFile(saveEpisode);
        saveEpisode.classList.add('episodeFile');
        line.append(saveEpisode);
      }else if(!entries.roomy) line.append(action('favorites','heart',()=>toggleFavorite(e),!!findEntry(state.favorites,e)),
        action('moreActions','moreActions',event=>view==='library' && section==='music' && (e.local || cloudSong(e) || isAudius(e.media))?
          trackLists(e,entries):options(e,event)));
      line.oncontextmenu=event=>options(e,event);
      list.append(line);
    }
    count=end;
    if (count<entries.length) {
      const next=command('more',()=>{next.remove();more();});
      list.append(next);
    }
    updateControls();
  }
  parent.append(list);
  more();
}
async function refreshFeeds(addresses,automatic=false) {
  if (busy || !state.consent) return;
  busy=true;
  const owner=state;
  const urls=[...new Set(addresses.map(url=>webUrl(url)).filter(Boolean))];
  let failed=0;
  if (!automatic) notice('loading');
  async function worker() {
    while (urls.length && owner===state && state.consent && (!automatic || state.prefs.autoRefresh)) {
      const source=urls.shift();
      const before=state.feeds.find(f=>f.source===source);
      if (automatic && !before) continue;
      try {
        const feed=await getFeed(source);
        if (owner!==state || !state.consent) return;
        if (before) {
          const i=state.feeds.indexOf(before);
          if (i!==-1) state.feeds[i]={...feed,navId:before.navId,playMode:before.playMode};
        } else if (!state.feeds.some(f=>f.source===source)) state.feeds.push(feed);
      } catch {failed++;}
    }
  }
  try {
    await Promise.all([worker(),worker(),worker()]);
    if (owner!==state) return;
    const showingFeed=view==='inbox' || (view==='library' && section==='subscriptions');
    if (!sheet.open && (automatic?showingFeed && !$('main').scrollTop:view==='inbox' || view==='library')) refreshView();
    if (await save() && !automatic) notice(failed?'failCount':'done',failed?' · '+failed:'');
  } finally {busy=false;}
}
function libraryBlank(icon,key,action,hint){
  const box=node('div','','localEmpty libraryBlank');
  if(icon){
    const mark=node('span','','blankSymbol');
    if(icon==='stats')mark.classList.add('statsEmpty');
    mark.append(glyph(icon));
    box.append(mark);
  }
  box.append(node(action?'strong':'p',t(key)));
  if(hint)box.append(node('p',t(hint)));
  if(action)box.append(action);
  content.append(box);
}
function inboxEntries(all,filters,currentMedia){
  const finished=filters.hideFinished?new Set(state.played):null;
  return all.filter(e=>(!finished?.has(e.media) || e.media===currentMedia) &&
    (!filters.onlyOffline || localUri(e)));
}
function inbox() {
  const all=allEpisodes();
  const refresh=()=>refreshFeeds(state.feeds.map(f=>f.source));
  navigate('inbox',t('inbox'),all.length?[action('refresh','refresh',refresh)]:[]);
  if(!state.feeds.length){
    return libraryBlank('tray','emptyFeeds',command('goDiscover',()=>{
      columnDetails.delete('discover');go('discover');
    },'primary'),'inboxHint');
  }
  if(!all.length)return libraryBlank('tray','noSubs',command('refresh',refresh,'primary'));
  const entries=inboxEntries(all,{onlyOffline,hideFinished});
  const fit=command('fitTime',timeBudgetSheet,'record fitEntry');
  fit.oncontextmenu=event=>{
    const toggle=(key,on,change)=>button((on?'✓  ':'')+t(key),()=>{change();inbox();});
    return itemMenu(event,[
      toggle('unplayedOnly',hideFinished,()=>hideFinished=!hideFinished),
      toggle('offline',onlyOffline,()=>onlyOffline=!onlyOffline)
    ]);
  };
  if(hideFinished || onlyOffline)fit.classList.add('active');
  const filters=group(fit);
  filters.classList.add('inboxFilters');
  content.append(filters);
  if(entries.length)selectableEpisodes(entries);
  else libraryBlank('tray','noSubs',command('fitClear',()=>{hideFinished=onlyOffline=false;inbox();},'primary'));
}
function showNotes(key,box,media) {
  const records=key==='notes'?state.notes:state.stamps;
  const rows=records.filter(n=>!media || n.entry.media===media);
  if(!media && !rows.length)return key==='notes'?libraryBlank('note','noNotes'):libraryBlank('seal','noStamps');
  if (!media && key==='footprints')return stampGallery(rows,box);
  if (!rows.length) box.append(node('p',t(key==='notes'?'noNotes':'noStamps')));
  if (key==='notes' && rows.length) {
    const exportNotes=async()=>{
      const text=rows.map(n=>[n.entry.show,n.entry.title,time(n.at)+'  '+n.text].filter(Boolean).join('\n')).join('\n\n');
      try {if (await call('export',JSON.stringify({type:'txt',text}))) notice('saved');}
      catch {notice('storage');}
    };
    if(media)box.append(command('notesText',exportNotes,'soft'));
    else $('#tools').append(action('notesText','download',exportNotes));
  }
  if(!media && key==='notes' && rows.length)return noteRows(rows,box);
  for (const item of rows) {
    const jump=button('',()=>replay(item.entry,item.at),'record');
    jump.disabled=!item.entry.media;
    jump.append(node('strong',(item.entry.media?time(item.at)+'   ':'')+(key==='notes'?item.text:t(item.text))),
      node('small',new Date(item.date).toLocaleDateString()+' · '+item.entry.title));
    const line=row(jump);
    if (key==='notes') line.append(action('edit','note',()=>ask('edit',text=>{
      item.text=text;
      changed();
    },item.text)));
    line.append(action('shareImage','share',()=>sharePoster(item.entry,key==='notes'?item.text:t(item.text),item.at)));
    line.append(action('delete','close',()=>confirmAction('delete',()=>{
      const i=records.indexOf(item);if(i>=0){records.splice(i,1);changed();}
    },key==='notes'?t('deleteNoteHint').replace('%@',()=>item.text):t('irreversible'),t(key==='notes'?'deleteNote':'delete'))));
    box.append(line);
  }
}
function period(which) {
  if (which==='all') return 0;
  const date=new Date();
  date.setHours(0,0,0,0);
  let region;
  try{region=new Intl.Locale(navigator.language.replace('_','-'));}
  catch{region=new Intl.Locale(locales[locale]);}
  const first=region.getWeekInfo?.().firstDay??region.weekInfo?.firstDay??1;
  date.setDate(which==='month'?1:date.getDate()-(date.getDay()-first+7)%7);
  return date.getTime();
}
function library(key) {
  const fixed=pinnedPlaylist(tab);
  if (fixed && enabled('music')) {
    section='music';
    navigate('library',fixed.name,[playlistPin(fixed)]);
    content.dataset.page='pinnedPlaylist';
    $('aside').hidden=true;
    const entries=playlistTracks(fixed);
    if (entries.length!==fixed.items.length)
      content.append(row(node('p',t('routeUnavailable')),command('retryLyrics',refreshView)));
    episodes(entries);
    return;
  }
  section=enabled(key)?key:'subscriptions';
  const videoPage=sitePages.bilibili;
  if(typeof nativeModel!=='undefined' && section==='bilibili' && videoPage.destination){
    navigate('library',videoPage.destination);
    $('aside').hidden=true;
    content.dataset.page='creatorDestination';
    siteResults('bilibili',()=>openSite('bilibili',videoPage.link,t('bilibili')));
    return;
  }
  // MusicDiscovery 在音阁导航栈中独占一页，返回时再恢复目录、标签与滚动位置。
  const page=sitePages[musicSource];
  if(typeof nativeModel!=='undefined' && section==='music' && musicTab==='online' && page?.destination){
    navigate('library',page.title||page.destination);
    $('aside').hidden=true;
    content.dataset.page='musicDestination';
    siteResults(musicSource,musicSource==='netease'?()=>openSite('netease',page.link||cloudHome,t('netease')):undefined);
    return;
  }
  const list=Object.keys(sections).filter(k=>enabled(k) && !['footprints','stats'].includes(k));
  const directory=tab==='library' && list.includes(section);
  if (directory) libraryRoot=section;
  const actions=directory?[
    action('shelf','shelf',()=>{state.prefs.collapsed=!state.prefs.collapsed;changed();}),
    action('stats','stats',()=>library('stats'))
  ]:[];
  navigate('library',t(directory?tab:section),actions);
  if (!directory) {
    $('aside').hidden=true;
    if (tab==='library') $('#heading').prepend(action('goBack','left',goBack));
  }
  const change=k=>{tab='library';library(k);};
  $('aside').replaceChildren(...list.map(k=>{
    const b=command(k,()=>change(k),k===section?'active':'');
    b.prepend(glyph(sections[k]));
    b.setAttribute('aria-pressed',String(section===k));
    return b;
  }));
  if (directory) {
    const menu=keys(list,section,change,'shelf');
    menu.className=state.prefs.collapsed?'dropdown always':'dropdown';
    content.append(menu);
  }
  const heading=row();
  heading.classList.add('sectionTools');
  content.append(heading);
  if (section==='subscriptions') {
    if (state.feeds.length) {
      heading.append(action('refresh','refresh',()=>refreshFeeds(state.feeds.map(f=>f.source))));
      content.append(grid(state.feeds));
    } else libraryBlank('books','emptyFeeds');
  } else if (section==='notes' || section==='footprints') {
    showNotes(section,content);
  }
  else if (section==='bilibili') videos();
  else if (section==='music') music(heading);
  else if (section==='radio') radio();
  else if (section==='stats') listeningPage(heading);
  else {
    const id=section==='recent'?'history':section;
    let entries=state[id];
    const history=id==='history';
    if (history && entries.length) {
      const ranges=keys(['all','week','month'],range,v=>{range=v;refreshView();},'filter');
      ranges.dataset.action='historyRange';
      $('#tools').append(ranges);
      if(range!=='all'){
        const start=period(range),end=new Date(start);
        if(range==='week')end.setDate(end.getDate()+7);
        else end.setMonth(end.getMonth()+1);
        entries=entries.filter(e=>e.updated>=start && e.updated<end.getTime());
      }
    }
    if (history && range==='all' && (entries.length || state.resumePoints)) {
      $('#tools').append(action('clearMusicHistory','trash',()=>confirmAction('erase',()=>{
        stop();
        state.resumeList=[];
        delete state.prefs.resumeShelf;
        delete state.prefs.resumeInboxFilters;
        state.history=[];
        delete state.resumePoints;
        changed();
      },t('clearHistoryNote'),t('clearHistoryPrompt'))));
    }
    if (id==='queue') {
      const rows=node('div','','manualRows');
      content.append(rows);
      renderManualQueue(rows,$('#tools'));
    }else{
      if(id==='favorites'||id==='downloads'){
        entries=Object.assign(entries.slice(),{shelf:id});
        $('#tools').append(modeButton(()=>shelfMode(id),mode=>setShelfMode(id,mode),'shelfMode'));
      }
      if(!entries.length){
        if(history)return state.history.length?libraryBlank('plainClock','emptyRange'):libraryBlank('clock','emptyHistory');
        if(id==='favorites')return libraryBlank('heart','emptyFavorites');
        if(id==='downloads')return libraryBlank('download','emptyDownloads');
      }
      selectableEpisodes(entries);
    }
  }
}
function addToList(list,entries) {
  // 在线歌单只保存公开曲目的元信息。取消收藏不会影响歌单。
  list.online=unique([...(list.online||[]),...entries.filter(e=>isAudius(e.media)||cloudSong(e))],'media');
  list.items=[...new Set([...list.items,...entries.map(e=>e.media)])];
}
function playlistTracks(list) {
  const tracks=new Map([...state.tracks,...(list.online||[])].map(e=>[e.media,e]));
  return list.items.map(media=>tracks.get(media)).filter(Boolean);
}
function playlistPin(list,rename,remove) {
  const {pinned,only,toggle,canStart,askHome}=navigationPin(list,'playlist');
  const key=pinned?'pinnedRoute':'pin';
  const pin=action('moreActions',pinned?'pin':'moreActions',event=>{
    const entry=command(key,toggle);
    entry.disabled=only;
    const actions=[entry];
    if (canStart) actions.push(command('routeHome',askHome));
    if (rename) actions.push(command('rename',rename),command('delete',remove,'danger'));
    return itemMenu(event,actions);
  },pinned);
  label(pin,key);
  pin.setAttribute('aria-pressed',String(pinned));
  return pin;
}
function playlistCommands(e) {
  if (view!=='library' || section!=='music' || sheet.open) return [];
  const list=pinnedPlaylist(tab) || (musicTab==='mine' && state.lists.find(l=>l.name===playlist));
  if (!list || !list.items.includes(e.media)) return [];
  const commands=[];
  for (const [key,delta] of [['moveUp',-1],['moveDown',1]]) {
    const valid=()=>list.items.indexOf(e.media)>=0 && list.items.indexOf(e.media)+delta>=0 &&
      list.items.indexOf(e.media)+delta<list.items.length;
    if (valid()) commands.push(command(key,()=>{
      if (!valid()) return;
      const i=list.items.indexOf(e.media);
      list.items.splice(i+delta,0,...list.items.splice(i,1));
      changed();
    }));
  }
  commands.push(command('removeEntry',()=>{
    list.items=list.items.filter(id=>id!==e.media);
    list.online=list.online?.filter(item=>item.media!==e.media);
    changed();
  }));
  return commands;
}
function playlistInput(draft,except) {
  const name=draft.trim();
  const count=Array.from(new Intl.Segmenter().segment(draft)).length;
  const duplicate=state.lists.find(l=>l!==except && l.name.normalize()===name.normalize());
  return {name,count,duplicate,valid:!!name && name!=='*' && count<=80 && !duplicate};
}
// Stage membership locally. No changes to the library until the sheet is confirmed.
function trackLists(e,source,returnToQueue) {
  const artists=e.credits||[],checks=new Map(),box=node('div'),field=node('input');
  const count=node('small'),feedback=node('small');
  const create=command('newList',()=>{editing(true);field.focus();});
  const use=command('useExisting',()=>{
    const {duplicate}=playlistInput(field.value);
    if (duplicate) checks.get(duplicate).checked=true;
    editing(false);
  },'soft');
  const cancel=action('cancel','close',()=>editing(false));
  cancel.hidden=!state.lists.length && !artists.length;
  const editor=row(field,cancel);
  field.placeholder=t('newList');
  field.maxLength=1024;
  function editing(on) {
    create.hidden=on;
    editor.hidden=!on;
    field.value='';
    update();
  }
  function update() {
    const input=playlistInput(field.value);
    const pending=!editor.hidden;
    count.hidden=!pending;
    count.textContent=input.count+' / 80';
    use.hidden=!pending || !input.duplicate || input.count>80;
    feedback.hidden=!pending || input.valid || !use.hidden;
    feedback.textContent=t(input.name?'badName':'listName');
    submit.disabled=pending?!input.valid:!artists.length && ![...checks].some(([l,c])=>c.checked!==l.items.includes(e.media));
  }
  const submit=command('done',()=>{
    if (submit.disabled) return;
    const input=playlistInput(field.value);
    if (!editor.hidden) {
      if (!input.valid) return;
      const list={name:input.name,items:[]};
      addToList(list,[e]);
      state.lists.push(list);
    }
    for (const [list,check] of checks) {
      if (check.checked===list.items.includes(e.media)) continue;
      if (check.checked) addToList(list,[e]);
      else {
        list.items=list.items.filter(id=>id!==e.media);
        list.online=list.online?.filter(song=>song.media!==e.media);
      }
    }
    if (returnToQueue) {
      save();
      sheet.close();
    } else changed();
  },'primary');
  field.oninput=update;
  field.onkeydown=ev=>{if (ev.key==='Enter' && !ev.isComposing) submit.click();};
  for (const artist of artists) {
    const link=button('',()=>{sheet.close();openArtist(artist);},'episode');
    link.dataset.destination='artist';
    link.append(node('strong',artist.name));
    const entry=siteItem('artist',artist.id,artist.name);
    const follow=button('',()=>{
      state.sitePins=siteFavorite(entry)?state.sitePins.filter(p=>p.media!==entry.media):[entry,...state.sitePins];
      updateFollow();
      save();
    },'soft');
    function updateFollow() {
      const following=siteFavorite(entry);
      follow.dataset.action=following?'unfollowArtist':'followArtist';
      follow.textContent=(following?'✓  ':'+  ')+t(follow.dataset.action);
      follow.classList.toggle('active',following);
    }
    updateFollow();
    box.append(row(link,follow));
  }
  if (artists.length) box.append(node('small',t('artistPrivacy')));
  box.append(create,editor,count,feedback,use);
  for (const list of state.lists) {
    const check=node('input'),line=node('label');
    check.type='checkbox';
    check.checked=list.items.includes(e.media);
    checks.set(list,check);
    check.onchange=()=>{
      if (check.checked && playlistInput(field.value).duplicate===list) editing(false);
      else update();
    };
    line.append(check,node('span',list.name+' · '+trackCountText(list.items.length)));
    box.append(line);
  }
  const more=action('moreActions','moreActions',()=>cloudSong(e)?siteOptions(e,null,source):options(e));
  modal(artists.length?'artistLists':'addList',row(node('small',e.title),more),box,submit);
  sheet.classList.add('trackLists');
  if (returnToQueue) {
    // A link to an artist or another dialog takes precedence over the queue.
    const origin=generation;
    sheet.addEventListener('close',()=>{
      if (!sheet.classList.contains('trackLists')) return;
      queueMicrotask(()=>{
        if (!sheet.open && origin===generation && musicPlaying()) returnToQueue();
      });
    },{once:true});
  }
  editing(cancel.hidden);
  if (cancel.hidden) field.focus();
}
function choosePlaylist(entries) {
  const add=list=>{addToList(list,entries);changed();};
  modal('addList',...state.lists.map(list=>button(list.name,()=>add(list))),
    command('newList',()=>ask('listName',name=>{
      if (!playlistInput(name).valid) return notice('badName');
      const list={name,items:[]};
      state.lists.push(list);
      add(list);
    }),'primary'));
}
async function importMusic() {
  const owner=state;
  try {
    const tracks=JSON.parse(await call('music'));
    if (owner!==state) {
      for (const item of tracks) await call('delete',item.id);
      return;
    }
    for (const {title,id,uri,size} of tracks) {
      files[id]=uri;
      state.tracks.push({title,id,size,media:'local:'+id,local:true,show:t('music')});
    }
    if (tracks.length) {musicTab='local';playlist='';changed();}
  } catch {notice('storage');}
}
const musicOffsets=new Map();
function music(heading) {
  const pages=['online','local','mine'];
  function switchPage(key) {
    if (key===musicTab || !tabs.isConnected || view!=='library') return;
    const delta=pages.indexOf(key)-pages.indexOf(musicTab);
    const origin=indicator.getBoundingClientRect().left;
    musicOffsets.set(musicTab,$('main').scrollTop);
    musicTab=key;
    library(section);
    $('main').scrollTop=musicOffsets.get(key)||0;
    if (Math.abs(delta)===1) {
      const next=$('.musicIndicator');
      slideIn(next,origin-next.getBoundingClientRect().left);
      slideIn($('.musicBody'),delta*90);
    }
    updateControls();
  }
  const tabs=group(...pages.map(key=>command(key,()=>switchPage(key),musicTab===key?'active':'')));
  tabs.classList.add('musicTabs');
  for (const button of tabs.children) button.setAttribute('aria-pressed',String(button.classList.contains('active')));
  const indicator=node('i','','musicIndicator');
  indicator.setAttribute('aria-hidden','true');
  tabs.querySelector('.active').append(indicator);
  content.insertBefore(tabs,heading);
  tabs.onkeydown=e=>{
    if (e.target.tagName!=='BUTTON' || !['ArrowLeft','ArrowRight'].includes(e.key)) return;
    e.preventDefault();
    const next=pages[pages.indexOf(musicTab)+(e.key==='ArrowLeft'?-1:1)];
    if (next) switchPage(next);
    $('.musicTabs .active').focus({preventScroll:true});
  };
  musicPage(heading);
  const body=node('div','','musicBody');
  while (tabs.nextSibling) body.append(tabs.nextSibling);
  content.append(body);
  pager(content,body,pages,musicTab,switchPage,indicator);
}
function musicPage(heading) {
  if (musicTab==='local' && state.tracks.length) heading.append(command('addMusic',importMusic,'primary'));
  if (musicTab==='online') return onlineMusic();
  if (musicTab==='local' && !state.tracks.length) {
    const empty=node('div','','emptyLibrary localEmpty');
    const disc=node('div','','vinyl');
    disc.append(node('span','','recordArt'));
    empty.append(disc,node('h2',t('localEmpty')),node('p',t('localHelp')),
      command('addMusic',importMusic,'primary'),node('small','MP3  ·  M4A  ·  AAC  ·  FLAC  ·  WAV'));
    content.append(empty);
    return;
  }
  const list=state.lists.find(l=>l.name===playlist);
  let entries=state.tracks;
  if (musicTab==='mine') {
    const filters=node('div','','categoryTabs');
    function show(source,name='') {
      mineSource=source;
      playlist=name;
      refreshView();
      $('main').scrollTop=0;
      $('.categoryTabs .active')?.focus();
    }
    for (const key of ['favorites','musicQueue','recent']) {
      filters.append(command(key,()=>show(key),!list && mineSource===key?'active':''));
    }
    for (const item of [...state.lists].sort((a,b)=>a.name<b.name?-1:a.name>b.name?1:0)) {
      filters.append(button(item.name,()=>show('favorites',item.name),item===list?'active':''));
    }
    const native=typeof nativeModel!=='undefined';
    const openCloud=()=>{
      musicOffsets.set('mine',$('main').scrollTop);
      privateList('cloudPlaylists','mine');
    };
    const create=()=>ask('listName',name=>{
      if (!playlistInput(name).valid) return notice('badName');
      state.lists.push({name,items:[]});
      playlist=name;changed();
    });
    if(native)$('#tools').append(action('cloudPlaylists','playlistNote',openCloud),action('newList','plus',create));
    else content.append(row(command('cloudPlaylists',openCloud,'soft'),command('newList',create)));
    content.append(filters);
    if (list) {
      const rename=()=>ask('rename',name=>{
        if (!playlistInput(name,list).valid) return notice('badName');
        playlist=list.name=name;
        changed();
      },list.name);
      const remove=()=>confirmAction('delete',()=>{
        if (!state.lists.includes(list)) return;
        removePinnedRoute(list.navId,Object.keys(state.prefs.layouts));
        libraryReading.delete(list.navId);
        state.lists.splice(state.lists.indexOf(list),1);playlist='';changed();
      });
      const actions=row(node('h3',list.name));
      if(native)actions.append(playlistPin(list,rename,remove));
      else actions.append(action('rename','note',rename),action('delete','close',remove));
      actions.classList.add('musicActions');
      content.append(actions);
      entries=playlistTracks(list);
    } else if (mineSource==='musicQueue') {
      entries=musicPlaying()?musicQueue().filter(isMusicItem):[];
    } else if (mineSource==='recent') {
      entries=state.history.filter(isMusicItem);
      if (entries.length) content.append(command('clearMusicHistory',()=>confirmAction('clearMusicHistory',()=>{
        state.history=state.history.filter(e=>!isMusicItem(e));
        state.siteRecent=state.siteRecent.filter(e=>!isMusicItem(e));
        if (state.resumeList?.some(isMusicItem)) state.resumeList=[];
        changed();
      }),'soft musicActions'));
    } else entries=state.favorites.filter(isMusicItem);
    if (!entries.length) {
      const message=list?'noTracks':{favorites:'emptyMusicFavorites',musicQueue:'emptyMusicQueue',recent:'emptyMusicHistory'}[mineSource];
      content.append(node('p',t(message),'emptyState'));
      return;
    }
  } else content.append(node('small',t('copied')));
  const box=node('div'),field=node('input');
  field.type='search';
  field.placeholder=t('songFilter');
  const local=musicTab==='local';
  if(local)field.value=localMusicQuery;
  field.oninput=()=>{
    if(local && field.value!==localMusicQuery){
      localMusicQuery=field.value;
      libraryReading.delete('local');
      $('main').scrollTop=0;
    }
    box.replaceChildren();
    episodes(entries.filter(e=>matches(field.value,e.title,e.show)),box);
  };
  const selectTracks=()=>{
    const chosen=new Set();
    const submit=command('addList',()=>choosePlaylist([...chosen]),'primary');
    submit.disabled=true;
    box.replaceChildren(command('allSelected',()=>{
      for (const input of box.querySelectorAll('input')) {input.checked=true;input.onchange();}
    }),submit,command('cancel',refreshView));
    for (const e of entries.filter(e=>matches(field.value,e.title,e.show))) {
      const check=node('input');check.type='checkbox';
      check.onchange=()=>{if(check.checked) chosen.add(e);else chosen.delete(e);submit.disabled=!chosen.size;};
      const label=node('label');
      label.append(check,e.title);
      box.append(label);
    }
  };
  if(!local && typeof nativeModel!=='undefined'){
    const filter=row(field);
    filter.hidden=true;
    $('#tools').append(action('songFilter','search',()=>{
      filter.hidden=!filter.hidden;
      if(filter.hidden){field.value='';field.oninput();}
      else field.focus();
    }),action('selected','check',selectTracks));
    content.append(filter,box);
  }else content.append(row(field,command('selected',selectTracks)),box);
  field.oninput();
}
