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
function notice(key) {
  $('#notice').textContent = key ? t(key) : '';
  $('#notice').hidden = !key;
}
function save() {
  return call('save', JSON.stringify(state)).catch(() => {
    notice('storage');
    return false;
  });
}

let state, screen, region = locale < 2 ? 'cn' : 'us', generation = 0;
let audio, current, checkpoint = 0;
const time = seconds => {
  const s = Math.floor(seconds || 0);
  return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0');
};
function navigate(page, title) {
  generation++;
  screen = page;
  notice();
  $('#add').disabled = false;
  $('main').scrollTop = 0;
  content.replaceChildren(node('h1', title));
  for (const id of ['discover','recent','about']) $('#' + id).classList.toggle('active', id === page);
  $('#subscriptions').replaceChildren(...state.feeds.map(feed => {
    const item = button('', () => showFeed(feed), feed.source === page ? 'active' : '');
    item.append(node('span',feed.title));
    item.title = feed.title;
    return item;
  }));
}

function discover(term = '') {
  navigate('discover', t('discover'));
  const heading = node('div', '', 'row');
  heading.append(node('h2',t('catalog')));
  if (!term) for (const key of ['cn','us']) {
    heading.append(button(t(key), () => { region = key; discover(); }, key === region ? 'active' : ''));
  }
  const grid = node('div','','grid');
  content.append(heading, grid);
  const list = term ? [...seeds.cn, ...seeds.us].filter(([title, author]) =>
    (title + ' ' + author).toLowerCase().includes(term.toLowerCase())) : seeds[region];
  for (const [title,author,url] of list) {
    const feed = state.feeds.find(f => f.source === url);
    const tile = button('', () => feed ? showFeed(feed) : subscribe(url), 'tile');
    const details = node('div');
    details.append(node('strong',title),node('small',author));
    tile.append(node('b',Array.from(title)[0], 'cover'),details,node('span',feed ? '›' : '+'));
    tile.title = feed ? title : t('subscribe') + ' · ' + title;
    grid.append(tile);
  }
  if (!list.length) content.append(node('p',t('noMatch')));
}
async function subscribe(address, refresh = false) {
  if (!state.consent) return;
  const url = webUrl(address);
  if (!url) return notice('invalid');
  const existing = state.feeds.find(f => f.source === url);
  if (existing && !refresh) return showFeed(existing);
  const request = ++generation;
  notice('loading');
  $('#add').disabled = true;
  try {
    const response = await call('feed', url);
    // 离开节目页或撤回授权后，迟到的结果不能把旧订阅写回来。
    if (request !== generation) return;
    const feed = readFeed(url,response);
    if (existing) state.feeds[state.feeds.indexOf(existing)] = feed;
    else state.feeds.unshift(feed);
    $('#query').value = '';
    showFeed(feed);
    save();
  } catch (error) {
    if (request === generation) notice(['invalid','empty'].includes(error.message) ? error.message : 'network');
  } finally {
    if (request === generation) $('#add').disabled = false;
  }
}
function episodes(entries) {
  const list = node('div','','episodes');
  for (const entry of entries) {
    const {title, media, date, duration, show} = entry;
    const item = button('', () => select(entry),'episode');
    item.dataset.media = media;
    const progress = state.history.find(e => e.media === media)?.position;
    const meta = [screen === 'recent' ? show : '', date ? new Date(date).toLocaleDateString() : '',
      duration && /^\d+$/.test(duration) ? time(+duration) : duration,
      progress ? '▶ ' + time(progress) : ''].filter(Boolean);
    const details = node('div');
    details.append(node('strong',title),node('small',meta.join('  ·  ')));
    item.append(icon('play'),details);
    list.append(item);
  }
  content.append(list);
  updateControls();
}
function showFeed(feed) {
  navigate(feed.source,feed.title);
  const row = node('div','','row');
  row.append(node('small',feed.author || new URL(feed.source).hostname),
    button(t('refresh'), () => subscribe(feed.source,true),'active'),
    button(t('remove'), () => {
      state.feeds = state.feeds.filter(f => f !== feed);
      discover();
      save();
    }));
  content.append(row);
  episodes(feed.episodes.map(e => ({...e, show:feed.title})));
}
function recent() {
  navigate('recent',t('recent'));
  if (!state.history.length) content.append(node('p',t('noHistory')));
  episodes(state.history);
}
function about() {
  navigate('about',t('about'));
  content.append(node('h2','Reverb · Desktop Preview 0.1'), node('p',t('privacy')));
  const clear = button(t('clear'), () => {
    clear.replaceWith(button(t('cancel'), about),button(t('clear'), async () => {
      generation++;
      stop();
      state = {consent:0, feeds:[], history:[]};
      if (await save()) location.reload();
    },'danger'));
  },'danger');
  content.append(clear);
}

function updateControls() {
  const playing = audio && !audio.paused;
  $('#play').replaceChildren(icon(playing ? 'pause' : 'play'));
  label($('#play'),playing ? 'pause' : 'play');
  $('#play').disabled = !current;
  $('#track').textContent = current?.title || t('idle');
  $('#show').textContent = current?.show || '';
  document.querySelectorAll('.episode').forEach(el => {
    const active = el.dataset.media === current?.media;
    el.classList.toggle('current',active);
    el.firstChild.replaceWith(icon(active && playing ? 'pause' : 'play'));
  });
  timeline();
}
function timeline() {
  const total = Number.isFinite(audio?.duration) ? audio.duration : 0;
  const position = audio?.currentTime ?? current?.position ?? 0;
  $('#elapsed').textContent = time(position);
  $('#duration').textContent = time(total);
  for (const id of ['back','next','seek']) $('#' + id).disabled = !total;
  $('#seek').max = Math.floor(total);
  $('#seek').value = Math.floor(position);
}
function remember(ended = false) {
  if (!audio || !current || audio.readyState < 1) return;
  current.position = ended || audio.ended ? 0 : Math.floor(audio.currentTime);
  checkpoint = current.position;
  state.history = [current, ...state.history.filter(e => e.media !== current.media)].slice(0,100);
  save();
}
function stop() {
  const old = audio;
  audio = current = null;
  if (old) {
    old.pause();
    old.removeAttribute('src');
    old.load();
  }
  updateControls();
}
function select(entry) {
  if (!state.consent || !entry || !webUrl(entry.media)) return;
  notice();
  if (audio && current.media === entry.media && !audio.error) {
    if (audio.paused) audio.play().catch(() => notice('playback'));
    else audio.pause();
    return;
  }
  remember();
  stop();
  const saved = state.history.find(e => e.media === entry.media);
  current = {...entry, position:saved?.position || 0};
  checkpoint = current.position;
  // 每次换集独立绑定，上一集迟到的 ended / pause 不得污染新进度。
  const player = audio = new Audio();
  const on = (event, handler) => player.addEventListener(event, () => {
    if (player === audio) handler();
  });
  on('loadedmetadata', () => {
    if (current.position && current.position < player.duration) player.currentTime = current.position;
    timeline();
  });
  on('playing', () => { remember(); updateControls(); });
  on('pause', () => { remember(); updateControls(); });
  on('ended', () => { remember(true); updateControls(); });
  on('error', () => { notice('playback'); updateControls(); });
  on('seeked', () => { remember(); timeline(); });
  on('timeupdate', () => {
    timeline();
    if (Math.abs(player.currentTime - checkpoint) >= 5) remember();
  });
  player.defaultPlaybackRate = parseFloat($('#speed').value);
  player.src = entry.media;
  player.playbackRate = player.defaultPlaybackRate;
  player.play().catch(() => { if (player === audio) notice('playback'); });
  updateControls();
}
function seek(seconds) {
  if (audio && Number.isFinite(audio.duration)) audio.currentTime = Math.max(0,Math.min(seconds,audio.duration));
}

function start() {
  if (privacy.open) privacy.close();
  current = state.history[0];
  updateControls();
  if (current) recent();
  else discover();
}
async function init() {
  document.documentElement.lang = locales[locale];
  document.title = t('brand');
  document.querySelectorAll('[data-i]').forEach(el => el.textContent = t(el.dataset.i));
  document.querySelectorAll('[data-icon]').forEach(el => el.prepend(icon(el.dataset.icon)));
  for (const id of ['back','next','seek','speed']) label($('#' + id),id);
  $('#query').placeholder = t('input');
  label($('#query'),'input');
  $('#discover').onclick = () => { $('#query').value = ''; discover(); };
  $('#recent').onclick = recent;
  $('#about').onclick = about;
  $('form').onsubmit = e => {
    e.preventDefault();
    const text = $('#query').value.trim();
    if (/^[\w+.-]+:/.test(text)) subscribe(text);
    else discover(text);
  };
  $('#play').onclick = () => select(current);
  $('#back').onclick = () => seek(audio.currentTime - 15);
  $('#next').onclick = () => seek(audio.currentTime + 15);
  $('#seek').onchange = e => seek(+e.target.value);
  $('#speed').onchange = e => { if (audio) audio.playbackRate = parseFloat(e.target.value); };
  privacy.oncancel = e => e.preventDefault();
  $('#decline').onclick = () => call('quit');
  $('#agree').onclick = async () => {
    state = {consent:1, feeds:[], history:[]};
    if (await save()) start();
    else $('#storageError').hidden = false;
  };
  try {
    state = JSON.parse(await call('load'));
    if (state.consent === 1 && Array.isArray(state.feeds) && Array.isArray(state.history)) start();
    else privacy.showModal();
  } catch {
    privacy.showModal();
    $('#agree').disabled = true;
    $('#storageError').hidden = false;
  }
}
init();
