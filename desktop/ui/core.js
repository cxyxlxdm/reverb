'use strict';

const $ = sel => document.querySelector(sel);
const content = $('#content');
const privacy = $('#privacy');
const paths = {
  compass:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0ZM16 8l-3 6-5 2 2-5Z',
  clock:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0ZM12 6v6l4 2',
  info:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0ZM12 11v6M12 7v.2',
  play:'M7 4l13 8-13 8Z', pause:'M8 5v14M16 5v14',
  back:'M4 10a8 8 0 1 0 3-5L4 8m0-5v5h5',
  next:'M20 10a8 8 0 1 1-3-5l3 3m0-5v5h-5'
};
function icon(name) {
  const svg = document.createElementNS('http://www.w3.org/2000/svg','svg');
  svg.setAttribute('viewBox','0 0 24 24');
  svg.setAttribute('aria-hidden','true');
  const path = document.createElementNS(svg.namespaceURI,'path');
  path.setAttribute('d',paths[name]);
  svg.append(path);
  if (name === 'back' || name === 'next') {
    const text = document.createElementNS(svg.namespaceURI,'text');
    text.setAttribute('x','12'); text.setAttribute('y','16');
    text.textContent = '15';
    svg.append(text);
  }
  return svg;
}
function node(tag, text = '', className = '') {
  const el = document.createElement(tag);
  el.textContent = text;
  el.className = className;
  return el;
}
function button(text, action, cls) {
  const el = node('button', text, cls);
  el.onclick = action;
  return el;
}
function label(el, key) {
  el.title = t(key);
  el.setAttribute('aria-label', t(key));
}
Object.assign(paths,{
  trash:'M3 6h18M9 6V3h6v3M5 6l1 15h12l1-15M10 10v7M14 10v7',
  checklist:'M9 5h12M9 12h12M9 19h12M2 4l2 2 3-4M2 11l2 2 3-4M2 18l2 2 3-4',
  repeatOne:'M3 11V8q0-3 3-3h14m-3-3 3 3-3 3M21 13v3q0 3-3 3H4m3 3-3-3 3-3M10 11l2-2v6',
  pin:'M6 3h12v2l-2 2v5l3 3v1H5v-1l3-3V7L6 5ZM12 16v6',
  mic:'M9 6a3 3 0 1 1 6 0v5a3 3 0 1 1-6 0ZM5 11a7 7 0 0 0 14 0M12 18v4M9 22h6',
  leaf:'M5 18Q-2 7 20 3Q22 24 5 18ZM3 22 16 8',
  wave:'M2 11v2m4-6v10m4-14v18m4-14v10m4-12v14m4-8v2',
  headphones:'M3 15v-3a9 9 0 1 1 18 0v3M3 14h5v7H5a2 2 0 0 1-2-2ZM21 14h-5v7h3a2 2 0 0 0 2-2Z',
  bolt:'M14 2 4 14h7l-1 8 10-12h-7Z',keys:'M2 5h20v14H2ZM7 5v14m5-14v14m5-14v14M6 5v8h2V5m8 0v8h2V5',
  person:'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM15.5 9.5a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0ZM5 19q7-9 14 0',
  video:'M4 4h16q2 0 2 2v12q0 2-2 2H4q-2 0-2-2V6q0-2 2-2ZM10 8l6 4-6 4Z',
  qr:'M3 3h7v7H3ZM14 3h7v7h-7ZM3 14h7v7H3ZM14 14h3v3h-3ZM21 14v3m-7 4h3m4-1v1',
  calendar:'M3 5h18v16H3ZM3 10h18M7 3v4m10-4v4M8 14h2m4 0h2m-8 3h2',
  cast:'M3 16a5 5 0 0 1 5 5M3 11a10 10 0 0 1 10 10M3 6V4h18v15h-4M3 21v-1',
  share:'M12 15V3m-5 5 5-5 5 5M5 11H3v10h18V11h-2',
  gear:'M10 2h4l.7 2.5 2.5 1.4 2.5-.7 2 3.5-1.8 2v2.6l1.8 2-2 3.5-2.5-.7-2.5 1.4L14 22h-4l-.7-2.5-2.5-1.4-2.5.7-2-3.5 1.8-2v-2.6l-1.8-2 2-3.5 2.5.7 2.5-1.4ZM16 12a4 4 0 1 0-8 0 4 4 0 1 0 8 0',
  left:'M15 5l-7 7 7 7',right:'M9 5l7 7-7 7', close:'M5 5l14 14M19 5L5 19',
  search:'M16 16l5 5M18 10a8 8 0 1 1-16 0 8 8 0 1 1 16 0',
  heart:'M12 21 3.7 13A6 6 0 0 1 12 4.7 6 6 0 0 1 20.3 13Z',
  queue:'M4 6h1m4 0h12M4 12h1m4 0h12M4 18h1m4 0h12',
  subscriptions:'M6 3h12M4 6h16M2 10h20v11H2Z', download:'M12 3v13m-5-5 5 5 5-5M4 17v4h16v-4',
  check:'M4 12l5 5L20 6',plus:'M12 4v16M4 12h16',moreActions:'M5 12h.3m6.5 0h.3m6.5 0h.3',
  note:'M11 4H4v16h16v-7M10 14l1-4 9-8 2 2-9 9Z',
  music:'M9 17V5l12-2v13M9 17a3.5 3 0 1 1-7 1 3.5 3 0 1 1 7-1M21 16a3.5 3 0 1 1-7 1 3.5 3 0 1 1 7-1',
  radio:'M5 5Q-1 12 5 19m14-14q6 7 0 14M8 8q-3 4 0 8m8-8q3 4 0 8M12 12v9M14 12a2 2 0 1 0-4 0 2 2 0 1 0 4 0',
  stats:'M4 20v-7h3v7Zm7 0V4h3v16Zm7 0V9h3v11Z',
  refresh:'M20 10a8.5 8.5 0 1 0 0 5M20 4v6h-6',shuffle:'M3 6h3c6 0 6 12 12 12h3m-3-3 3 3-3 3M3 18h3q2 0 4-3m4-6q2-3 4-3h3m-3-3 3 3-3 3',
  prev:'M4 5v14l9-7-9-7m9 7 8-7v14Z',skip:'M20 5v14l-9-7 9-7m-9 7-8-7v14Z',
  shelf:'M2 4h20v16H2ZM9 4v16', stamp:'M4 21h16M3 17v-3l6-2-1-7q4-5 8 0l-1 7 6 2v3Z',
  sun:'M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1',
  sunrise:'M2 18h20M6 18a6 6 0 0 1 12 0M12 9V2m-3 3 3-3 3 3M3 10l2 2m14 0 2-2',
  sunset:'M2 18h20M6 18a6 6 0 0 1 12 0M12 2v7m-3-3 3 3 3-3M3 10l2 2m14 0 2-2',
  moon:'M21 14A10 10 0 0 1 10 3a9 9 0 1 0 11 11Z', up:'M5 15l7-7 7 7', down:'M5 9l7 7 7-7'
});
function glyph(name) {
  const el = icon(name);
  el.classList.add('glyph-' + name);
  return el;
}
function action(key,name,fn,active=false) {
  const el = button('',fn,'icon' + (active ? ' active' : ''));
  el.dataset.action = key;
  el.append(glyph(name));
  label(el,key);
  return el;
}
function command(key,fn,cls='') {
  const el = button(t(key),fn,cls);
  el.dataset.action = key;
  return el;
}
function picker(options, selected, change, key) {
  const el = node('select');
  for (const [id,text] of options) el.add(new Option(text,id));
  el.value = selected;
  el.onchange = () => change(el.value);
  label(el,key);
  return el;
}
function keys(ids,selected,fn,key) {
  return picker(ids.map(id => [id,t(id)]),selected,fn,key);
}
function row(...children) {
  const container = node('div','','row');
  container.append(...children);
  return container;
}
function group(...children) {
  const container = row(...children);
  container.classList.add('group');
  return container;
}
const sheet = $('#sheet');
function modal(key,...children) {
  if(sheet.open && sheet.classList.contains('replaySheet'))sheet.close();
  if (!children.some(c=>c?.classList?.contains('qrLogin'))) activeLogin?.cancel();
  sheet.className = '';
  sheet.prompt=null;
  const dismiss=key==='cloudLogin'?command('cancel',()=>sheet.close(),'soft'):action('close','close',()=>sheet.close());
  sheet.replaceChildren(row(node('h2',t(key)),dismiss),...children);
  if (!sheet.open) sheet.showModal();
  sheet.scrollTop = 0;
}
function confirmAction(key,fn,text=t('irreversible'),title=t(key==='clearMusicHistory'?'clearMusicHistoryPrompt':key)) {
  const confirm=command(key,()=>{sheet.close();fn();},'danger');
  modal(key,node('p',text),row(node('span'),command('cancel',()=>sheet.close()),confirm));
  sheet.prompt={confirm,title,message:text};
}
function ask(key,fn,value='') {
  const field = node(key==='edit'?'textarea':'input');
  field.maxLength=key==='edit'?8000:500;
  field.value=value;
  field.placeholder=t(key);
  const submit=()=>{
    if (!field.value.trim()) return;
    sheet.close();
    fn(field.value.trim());
  };
  field.onkeydown=e=>{if (!e.isComposing && e.key==='Enter' && (key!=='edit'||e.ctrlKey||e.metaKey)) submit();};
  const confirm=command('save',submit,'primary');
  if (key==='rename') confirm.textContent=t('rename');
  modal(key,field,row(node('span'),confirm));
  if (key!=='edit') sheet.prompt={confirm,title:t(key),field};
  field.focus();
}
let toast;
function notice(key,suffix='',count) {
  clearTimeout(toast);
  $('#notice').textContent = key ? (count===undefined?t(key):t(key).replace('%lld',count)) + suffix : '';
  $('#notice').hidden = !key;
  if (key && key !== 'loading') toast=setTimeout(()=>notice(),key==='episodesAdded'||key==='episodesQueued'||key==='stationAdded'?2200:4800);
}

let state, files = {}, generation = 0;
let view = 'discover', tab = 'discover', section = 'subscriptions', detail, previous;
let audio, current, checkpoint = 0;
let compactWindow=innerWidth<960;
addEventListener('resize',()=>{
  if ((innerWidth<960)===compactWindow) return;
  compactWindow=innerWidth<960;
  if (view && state?.consent && !privacy.open && !sheet.open) refreshView();
});
const time = seconds => {
  const s = Math.floor(seconds || 0);
  return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0');
};
const scenes = {
  daily:['discover','inbox','library'], commute:['discover','inbox','music','library'], sleep:['downloads','music']
};
const sections = {subscriptions:'subscriptions',favorites:'heart',downloads:'download',queue:'queue',
  recent:'clock',notes:'note',bilibili:'video',music:'music',radio:'radio',footprints:'stamp',stats:'stats'};
const routes = ['discover','inbox','library',...Object.keys(sections)];
const speedOptions = ['0.5×','0.75×','1×','1.25×','1.5×','1.75×','2×','2.5×','3×'];
const findEntry = (list,e) => list.find(item=>item.media===e.media);
function defaults() {
  return {schemaVersion:6,resumeList:[],siteRecent:[],sitePins:[],tombstones:[],consent:1,feeds:[],history:[],favorites:[],queue:[],notes:[],stamps:[],played:[],
    downloads:[],tracks:[],lists:[],lyrics:[],stations:[],videos:[],searches:[],stats:[],listenStats:[],
    deviceId:Array.from(crypto.getRandomValues(new Uint8Array(16)),x=>x.toString(16).padStart(2,'0')).join(''),prefs:{
      desktopWidget:'off',theme:'system',accent:'celadon',fontScale:100,region:'auto',language:'system',
      contextualRadio:false,chapterArc:true,autoRefresh:false,autoCheck:false,onlineCatalog:false,art:false,scene:'daily',layouts:{},homes:{},musicLanding:{},skipBack:15,skipAhead:15,
      speed:'1×',volume:1,mode:'order',collapsed:false,bilibili:true,radio:true,music:true
    }};
}
// The shared backup stores unfinished playback separately from visible history.
// Match ResumePoint.key on Apple platforms, without retaining a second copy of a URL.
function resumeKey(entry){
  if(typeof nativeModel==='undefined')return '';
  const id=entry.guid || (entry.guide?'reverb://guide-intro':entry.media);
  return typeof id==='string' && id ?
    require('node:crypto').createHash('sha256').update(id).digest('hex').slice(0,16):'';
}
function resumePoints(raw){
  if(!raw || typeof raw!=='object' || Array.isArray(raw))return;
  const points={};
  for(const [key,value] of Object.entries(raw)){
    if(!/^[a-f0-9]{16}$/i.test(key) || !value)continue;
    const {positionMs,durationMs,updatedAtMs}=value;
    if(![positionMs,durationMs,updatedAtMs].every(Number.isSafeInteger) ||
        positionMs<=0 || durationMs<0 || (durationMs && positionMs>=durationMs) || updatedAtMs<=0)continue;
    points[key.toLowerCase()]={positionMs,durationMs,updatedAtMs};
  }
  return Object.keys(points).length?points:undefined;
}
function savedProgress(entry){
  const point=state.resumePoints?.[resumeKey(entry)];
  if(point)return {position:point.positionMs/1000,total:point.durationMs/1000};
}
function normalize(value) {
  if (value.schemaVersion > 6 || !Array.isArray(value.feeds) || !Array.isArray(value.history)) throw Error();
  const result = defaults();
  for (const key of Object.keys(result)) {
    if (Array.isArray(result[key]) && key in value) {
      if (!Array.isArray(value[key])) throw Error();
      result[key] = value[key];
    }
  }
  if (/^[a-f0-9]{32}$/.test(value.deviceId)) result.deviceId=value.deviceId;
  result.prefs = {...result.prefs,...value.prefs};
  if (value.prefs?.size && !value.prefs.fontScale)
    result.prefs.fontScale=({12:90,14:100,16:115,18:130})[value.prefs.size]||100;
  result.prefs.contextualRadio=value.prefs?.contextualRadio===true;
  result.searches=normalizedSearches(result.searches);
  result.resumePoints=resumePoints(value.resumePoints);
  if(result.resumePoints){
    for(const row of result.history)delete result.resumePoints[resumeKey(row)];
    if(!Object.keys(result.resumePoints).length)delete result.resumePoints;
  }
  delete result.prefs.size;
  return result;
}
function save() {
  if (preferencesOpen) settings(false);
  trackChanges();
  return call('save', JSON.stringify(state)).catch(() => {
    notice('storage');
    return false;
  });
}
function artwork(entry) {
  const el=node('span','','cover');
  const title = entry.show || entry.title || t('brand');
  el.classList.add('tone'+(Array.from(title).reduce((n,c)=>n+c.charCodeAt(0),0)%6));
  el.append(node('b',Array.from(title)[0]));
  if (typeof bridge!=='undefined') {
    el.dataset.art=entry.guide?'guide':'fallback';
    if (!entry.guide && state.consent && state.prefs.art) {
      const channel=entry.source && state.feeds.find(f=>f.source===entry.source)?.art;
      el.sources=[...new Set([entry.art,channel].map(x=>webUrl(x||'')).filter(x=>x.startsWith('https:')))];
      if (el.sources.length) visibleArt.observe(el);
    }
    return el;
  }
  const remote = webUrl(entry.art);
  if (state.prefs.art && remote.startsWith('https:') || entry.guide) {
    const img=node('img');
    img.alt='';
    img.loading='lazy';
    img.onerror=()=>img.remove();
    img.src=entry.guide?'reverb.svg':remote;
    el.append(img);
  }
  return el;
}
function feedEntries(feed) {
  return feed.episodes.map(e=>({...e,art:e.art||feed.art,show:feed.title,source:feed.source}));
}
function day(date=new Date()) {
  return new Date(date.getTime()-date.getTimezoneOffset()*60000).toISOString().slice(0,10);
}
// Keep private RSS addresses out of button IDs, settings and navigation data.
function pinnedFeed(route) {
  if (typeof route==='string' && /^channel-[a-f0-9-]{36}$/.test(route))
    return state.feeds.find(f=>f.navId===route);
}
function pinnedPlaylist(route) {
  if (typeof route==='string' && /^playlist-[a-f0-9-]{36}$/.test(route))
    return state.lists.find(list=>list.navId===route);
}
function routeTitle(id) {
  const list=pinnedPlaylist(id);
  if (list) return list.name;
  const feed=pinnedFeed(id);
  return feed?feed.title||t('subscriptions'):messages[id]?t(id):t('subscriptions');
}
function enabled(route) {
  if (pinnedPlaylist(route)) return state.prefs.music!==false;
  if (pinnedFeed(route)) return true;
  return routes.includes(route) && state.prefs[route]!==false;
}
function layout() {
  const {scene,layouts}=state.prefs;
  const items=(layouts[scene] || scenes[scene]).filter(enabled);
  return items.length?items:['library'];
}
function home() {
  const start=state.prefs.homes[state.prefs.scene];
  return layout().includes(start)?start:layout()[0];
}
function windowLabels() {
  return ['close','minimizeWindow','maximizeWindow','restoreWindow'].map(key=>t(key));
}
function navigate(page, title, actions=[]) {
  if (view==='player') closePlayer(false);
  if (page==='detail' && view!=='detail') columnScroll.set(tab,$('main').scrollTop);
  if (page==='detail') columnDetails.set(tab,detail);
  else columnDetails.delete(tab);
  generation++;
  if (sheet.open) sheet.close();
  view=page;
  content.dataset.page=page==='library'?section:page;
  content.ontouchstart=content.ontouchmove=content.ontouchcancel=content.ontouchend=content.onwheel=null;
  notice();
  $('main').scrollTop=0;
  $('form').hidden = page!=='discover';
  $('#add').disabled=false;
  content.replaceChildren();
  const heading = $('#heading');
  heading.replaceChildren();
  if ((page==='detail' && pinnedFeed(tab)?.source!==detail.source) || page==='player') {
    heading.append(action('goBack','left',goBack));
  }
  heading.append(node('strong',title));
  const compact=!layout().includes(tab) || (layout().length>3 && innerWidth<960) || layout().some(id=>routeTitle(id).length>13);
  $('nav').replaceChildren(...layout().map(id=>{
    const b=button(routeTitle(id),()=>go(id),tab===id?'active':'');
    b.dataset.action=id;
    b.id=id;
    b.setAttribute('aria-pressed',String(id===tab));
    return b;
  }));
  if (compact) {
    const routes=layout();
    const list=routes.includes(tab)?routes:[tab,...routes];
    $('nav').replaceChildren(picker(list.map(id=>[id,routeTitle(id)]),tab,go,'custom'));
  }
  if (!layout().includes('library')) actions.push(action('library','shelf',()=>go('library')));
  actions.push(action('settings','gear',()=>go('settings')));
  $('#tools').replaceChildren(...actions);
  $('aside').hidden=page!=='library' || tab!=='library' || state.prefs.collapsed;
}
// Top-level columns keep independent detail paths and reading positions.
const columnDetails=new Map(),columnScroll=new Map(),detailScroll=new Map();
let libraryRoot='subscriptions';
function goBack() {
  if(view==='library' && content.dataset.page==='stampMonth')return library('footprints');
  if (view==='player') return closePlayer();
  if (view==='library' && ['stats','footprints'].includes(section)) library(libraryRoot);
  else go(tab);
  $('main').scrollTop=columnScroll.get(tab)||0;
}
function go(id) {
  if (id==='settings') return settings();
  if (view==='player') closePlayer(false);
  const target=enabled(id)?id:'library';
  const switching=tab!==target;
  if (switching)
    (view==='detail'?detailScroll:columnScroll).set(tab,$('main').scrollTop);
  tab=target;
  if (switching && tab==='music') {
    const landing=state.prefs.musicLanding[state.prefs.scene];
    if (['online','local','mine'].includes(landing)) musicTab=landing;
  }
  const channel=pinnedFeed(tab);
  if (channel) {
    showFeed(channel);
    if (switching) $('main').scrollTop=detailScroll.get(tab)||0;
    return;
  }
  if (switching && columnDetails.has(tab)) {
    showFeed(columnDetails.get(tab));
    $('main').scrollTop=detailScroll.get(tab)||0;
    return;
  }
  if (tab==='discover') discover();
  else if (tab==='inbox') inbox();
  else library(tab==='library'?libraryRoot:tab);
  if (switching) $('main').scrollTop=columnScroll.get(tab)||0;
}

// Native menus receive only labels. Keep item data and callbacks in the invoking page.
async function itemMenu(event,actions) {
  const anchor=event.currentTarget;
  event.preventDefault();
  const items=actions.map(b=>({
    text:b.textContent,enabled:!b.disabled,danger:b.classList.contains('danger'),
    divider:['played','unplayed','favorites','favoriteOff','shareImage','delete','eraseFile'].includes(b.dataset.action)
  }));
  try {
    const choice=await call('contextMenu',JSON.stringify({anchor:event.nativeKey||anchor.key,point:event.point,items}));
    if (anchor.isConnected && state.consent && choice!=='') actions[Number(choice)]?.click();
  } catch {
    if (anchor.isConnected && state.consent) modal('moreActions',...actions);
  }
}
