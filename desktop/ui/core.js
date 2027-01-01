'use strict';

const $ = sel => document.querySelector(sel);
const content = $('#content');
const privacy = $('#privacy');
const bridge = window.chrome?.webview || window.webkit.messageHandlers.reverb;
const pending = new Map();
let sequence = 0;
window.receive = ({id, value}) => {
  const request = pending.get(id);
  if (!request) return;
  pending.delete(id);
  value === null ? request.reject(Error('network')) : request.resolve(value);
};
window.chrome?.webview?.addEventListener('message', e => window.receive(e.data));
function call(op, data = '') {
  return new Promise((resolve, reject) => {
    const id = ++sequence;
    pending.set(id, {resolve, reject});
    bridge.postMessage(JSON.stringify({id, op, data}));
  });
}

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
  sheet.className = '';
  sheet.replaceChildren(row(node('h2',t(key)),action('close','close',() => sheet.close())),...children);
  if (!sheet.open) sheet.showModal();
  sheet.scrollTop = 0;
}
function confirmAction(key,fn,text=t('irreversible')) {
  modal(key,node('p',text),row(node('span'),command('cancel',()=>sheet.close()),
    command(key,()=>{ sheet.close(); fn(); },'danger')));
}
function ask(key,fn,value='') {
  const field = node('input');
  field.maxLength=500;
  field.value=value;
  field.placeholder=t(key);
  const submit=()=>{
    if (!field.value.trim()) return;
    sheet.close();
    fn(field.value.trim());
  };
  field.onkeydown=e=>{if (!e.isComposing && e.key==='Enter') submit();};
  modal(key,field,row(node('span'),command('save',submit,'primary')));
  field.focus();
}
let toast;
function notice(key,suffix='') {
  clearTimeout(toast);
  $('#notice').textContent = key ? t(key) + suffix : '';
  $('#notice').hidden = !key;
  if (key && key !== 'loading') toast=setTimeout(()=>notice(),4800);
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
  recent:'clock',notes:'note',bilibili:'play',music:'music',radio:'radio',footprints:'stamp',stats:'stats'};
const routes = ['discover','inbox','library',...Object.keys(sections)];
const speedOptions = ['0.5×','0.75×','1×','1.25×','1.5×','1.75×','2×','2.5×','3×'];
const findEntry = (list,e) => list.find(item=>item.media===e.media);
function defaults() {
  return {schemaVersion:3,consent:1,feeds:[],history:[],favorites:[],queue:[],notes:[],stamps:[],played:[],
    downloads:[],tracks:[],lists:[],lyrics:[],stations:[],videos:[],searches:[],stats:[],listenStats:[],
    deviceId:Array.from(crypto.getRandomValues(new Uint8Array(16)),x=>x.toString(16).padStart(2,'0')).join(''),prefs:{
      theme:'system',accent:'celadon',size:'14',region:systemLocale<2?'cn':'us',language:'system',
      onlineCatalog:false,art:false,scene:'daily',layouts:{},homes:{},skipBack:15,skipAhead:15,
      speed:'1×',volume:1,mode:'order',collapsed:false,bilibili:true,radio:true,music:true
    }};
}
function normalize(value) {
  if (value.schemaVersion > 3 || !Array.isArray(value.feeds) || !Array.isArray(value.history)) throw Error();
  const result = defaults();
  for (const key of Object.keys(result)) {
    if (Array.isArray(result[key]) && key in value) {
      if (!Array.isArray(value[key])) throw Error();
      result[key] = value[key];
    }
  }
  if (/^[a-f0-9]{32}$/.test(value.deviceId)) result.deviceId=value.deviceId;
  result.prefs = {...result.prefs,...value.prefs};
  return result;
}
function save() {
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
function enabled(route) {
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
function navigate(page, title, actions=[]) {
  generation++;
  if (sheet.open) sheet.close();
  view=page;
  notice();
  $('main').scrollTop=0;
  $('form').hidden = page!=='discover';
  $('#add').disabled=false;
  content.replaceChildren();
  const heading = $('#heading');
  heading.replaceChildren();
  if (page==='detail' || page==='player' || page==='settings') {
    heading.append(action('goBack','left',goBack));
  }
  heading.append(node('strong',title));
  const compact=layout().length>3 && (innerWidth<960 || layout().some(id=>t(id).length>13));
  $('nav').replaceChildren(...layout().map(id=>{
    const b=command(id,()=>go(id),tab===id?'active':'');
    b.id=id;
    return b;
  }));
  if (compact) $('nav').replaceChildren(keys(layout(),layout().includes(tab)?tab:home(),go,'custom'));
  if (!layout().includes('library')) actions.push(action('library','shelf',()=>go('library')));
  actions.push(action('settings','gear',()=>go('settings'),page==='settings'));
  $('#tools').replaceChildren(...actions);
  $('aside').hidden=page!=='library' || state.prefs.collapsed;
}
function goBack() {
  night=false;
  if (view==='player' && previous==='detail' && detail) showFeed(detail);
  else go(tab);
}
function go(id) {
  if (id==='settings') return settings();
  tab=enabled(id)?id:'library';
  if (tab==='discover') discover();
  else if (tab==='inbox') inbox();
  else library(tab==='library'?section:tab);
}
