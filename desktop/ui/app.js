'use strict';

const genres=['0','1489','1321','1318','1324','1533','1304','1303','1512','1487','1545','1306','1320','1499','1517','1301','1310','1305','1309'];
let genre='0', query='', lastList=[];
const guide = {guide:true,title:'Reverb',media:'guide',show:'Reverb'};
const fetchText = async url => decode(await call('feed',url)).text;
const fetchData = async url => JSON.parse(await fetchText(url));
const getFeed = async (url,allowEmpty=false) => readFeed(url,await call('feed',url),allowEmpty);
function unique(list,field) {
  return Array.from(new Map(list.filter(e=>e[field]).map(e=>[e[field],e])).values());
}
function matches(term,...values) {
  return values.join(' ').toLowerCase().includes(term.toLowerCase());
}
function grid(shows) {
  const el=node('div','','grid');
  for (const show of shows) {
    const tile=button('',()=>openFeed(show),'tile');
    if(section==='subscriptions')readingRow(tile,'subscriptions',show.source);
    tile.title=show.title;
    tile.append(artwork(show),node('strong',show.title),node('small',show.author));
    el.append(tile);
  }
  return el;
}
function appleShows(results) {
  return results.filter(p=>webUrl(p.feedUrl)).map(p=>({source:webUrl(p.feedUrl),title:p.collectionName||p.trackName,
    author:p.artistName,art:p.artworkUrl600||p.artworkUrl100}));
}
async function onlineResults(term,region,category) {
  const base='https://itunes.apple.com/';
  if (term) {
    const search=entity=>fetchData(base+'search?media=podcast&entity='+entity+'&country='+region+
      '&limit=30&term='+encodeURIComponent(term)).then(res=>res.results);
    const [shows,items]=await Promise.allSettled([search('podcast'),search('podcastEpisode')]);
    if (shows.status==='rejected' && items.status==='rejected') throw Error();
    return [appleShows(shows.value||[]),(items.value||[]).filter(e=>webUrl(e.episodeUrl)).map(e=>({
      media:webUrl(e.episodeUrl),source:webUrl(e.feedUrl),show:e.collectionName,title:e.trackName,
      art:e.artworkUrl600,summary:e.description?.slice(0,5000),date:Date.parse(e.releaseDate)||0,
      duration:String(Math.floor(e.trackTimeMillis/1000)||'')}))];
  }
  const ids = category==='0'
    ? (await fetchData('https://rss.marketingtools.apple.com/api/v2/'+region+'/podcasts/top/30/podcasts.json')).feed.results.map(i=>i.id)
    : (await fetchData(base+region+'/rss/toppodcasts/limit=30/genre='+category+'/json')).feed.entry.map(i=>i.id.attributes['im:id']);
  const results=(await fetchData(base+'lookup?entity=podcast&country='+region+'&id='+ids.filter(id=>/^\d+$/.test(id)).join(','))).results;
  return [appleShows(results),[]];
}
function discover(term=query) {
  query=term;
  $('#query').value=query;
  navigate('discover',t('discover'),[action('refresh','refresh',()=>discover()),action('mix','shuffle',mix)]);
  updateMixButton();
  const request=generation;
  const region=catalogRegion();
  if(!term)continueListening();
  const title=node('h2',t(term?'showResults':'catalog'),term?'episodeHeading':'');
  const header=row(title);
  if(!term){
    const choices=discoverGenres();
    if(!choices.includes(genre))genre='0';
    header.append(categoryButton(choices));
  }
  const results=node('div');
  content.append(header,results);
  const localShows=term ? unique([...state.feeds,...Object.values(catalog.seeds).flat()].filter(s=>matches(term,s.title,s.author)),'source')
    : catalog.seeds[seedRegion()+':'+genre] || [];
  const localEpisodes=term?allEpisodes().filter(e=>matches(term,e.title,e.show)):[];
  let podcasts=localShows,episodesFound=localEpisodes;
  const videos=[];
  const more=term && state.prefs.onlineCatalog && siteEnabled('bilibili') && term.length<=250 && !term.includes('://') ?
    discoveryVideos(term,items=>{videos.push(...items);render(podcasts,episodesFound);}) : null;
  function render(shows,found) {
    podcasts=shows;
    episodesFound=found;
    const items=unique([...found,...videos],'media');
    results.replaceChildren();
    header.hidden=!!term&&!shows.length;
    if (shows.length) results.append(grid(shows));
    if (items.length) {
      results.append(node('h2',t('episodeResults'),'episodeHeading'));
      episodes(Object.assign(items,{roomy:true,discovery:true}),results);
    }
    if (!shows.length && !items.length) results.append(node('p',t(term?'noMatch':'emptyList')));
    if(more)results.append(more);
  }
  render(localShows,localEpisodes);
  if (!state.prefs.onlineCatalog) return;
  title.classList.add('loading');
  onlineResults(term,region,genre).then(([shows,items])=>{
    if (generation!==request) return;
    if (!term && !shows.length) throw Error();
    if (!term) {
      mixCharts.set(region+':'+genre,shows);
      title.textContent=t('charts');
    }
    render(term?unique([...localShows,...shows],'source'):shows,unique([...localEpisodes,...items],'media'));
  }).catch(()=>{if (generation===request) notice('network');}).finally(()=>title.classList.remove('loading'));
}
// A failed refresh leaves the last playable list intact. Only its timestamp
// belongs to the saved feed. A transient fetch failure is local to this view.
const staleFeeds=new WeakSet();
async function openFeed(show,add=false,refresh=false) {
  const source=webUrl(show.source);
  if (!source || !state.consent) return notice('invalid');
  const existing=state.feeds.find(f=>f.source===source);
  if (existing && existing.episodes.length && !refresh) return showFeed(existing);
  const request=++generation;
  notice('loading');
  const cached=existing?.episodes.length?existing:show.episodes?.length?show:null;
  let feed;
  try {feed=await getFeed(source,true);} catch { /* Render a retryable failure below. */ }
  if(request!==generation || !state.consent)return;
  const index=state.feeds.findIndex(f=>f.source===source);
  const saved=state.feeds[index];
  if(!feed?.episodes.length && cached){
    const last=saved?.episodes.length?saved:cached;
    staleFeeds.add(last);
    return showFeed(last);
  }
  if(!feed){
    // Never subscribe to a malformed feed. Retry should repeat the original action.
    return showFeed({source,title:show.title||new URL(source).hostname,author:show.author||'',
      art:show.art||'',episodes:[],unavailable:true,subscribeOnRetry:add});
  }
  feed.art ||= show.art;
  if(saved){
    feed.navId=saved.navId;
    feed.playMode=saved.playMode;
    state.feeds[index]=feed;
  }else if(add)state.feeds.unshift(feed);
  if(saved || add)save();
  showFeed(feed);
}
function subscribe(address,refresh=false) {
  return openFeed({source:address},true,refresh);
}
function removePinnedRoute(id,scenes) {
  if (!id) return;
  const {layouts,homes}=state.prefs;
  for (const scene of scenes) {
    if (!layouts[scene]?.includes(id)) continue;
    const rest=layouts[scene].filter(route=>route!==id);
    layouts[scene]=rest.length?rest:['library'];
    if (homes[scene]===id) homes[scene]=layouts[scene][0];
  }
  columnDetails.delete(id);
  detailScroll.delete(id);
  columnScroll.delete(id);
  if (tab===id && !layout().includes(id)) tab=home();
}
// Pin changes can outlive a native menu or confirmation. Check the scene again
// before saving and avoid restoring an old layout over a newer edit on failure.
function navigationPin(item,kind) {
  const prefs=state.prefs,{scene,layouts,homes}=prefs;
  let items=layout(),start=home();
  const pinned=items.includes(item.navId);
  const list=kind==='playlist';
  const live=()=>!navEditor && prefs===state.prefs && scene===prefs.scene &&
    (list?enabled('music') && state.lists.includes(item):state.feeds.includes(item)) &&
    layout().join()===items.join() && home()===start;
  function askHome() {
    confirmAction('routeHome',()=>commit(null,true),routeTitle(item.navId));
    sheet.prompt.confirm.classList.remove('danger');
  }
  async function commit(old,makeHome=false) {
    if (!live()) return notice('layoutNotSaved');
    const before=layouts[scene],previous=homes[scene],source=tab;
    item.navId||=kind+'-'+crypto.randomUUID();
    const id=item.navId;
    if (makeHome) homes[scene]=id;
    else if (pinned) {
      if (items.length===1) return;
      removePinnedRoute(id,[scene]);
    } else {
      layouts[scene]=old?items.map(route=>route===old?id:route):[...items,id];
      if (old===start) homes[scene]=id;
      if (tab===old) tab=id;
    }
    if (!list) {save();refreshView();return;}
    items=layout();
    start=home();
    const target=tab,saved=await save();
    if (!live()) return;
    if (saved===false) {
      if (before) layouts[scene]=before; else delete layouts[scene];
      if (previous) homes[scene]=previous; else delete homes[scene];
      if (tab===target) tab=source;
      refreshView();
      return notice('layoutNotSaved');
    }
    if (tab!==target && tab!==source) return;
    if (tab!==source) go(tab);
    else refreshView();
    if (saved!==false && !pinned && !makeHome && start!==id && !sheet.open) askHome();
  }
  function toggle() {
    if (pinned && list) return confirmAction('removeRoute',()=>commit(),item.name);
    if (pinned || items.length<5) return commit();
    modal('replaceRoute',...items.map(old=>button((old===start?t('home')+' · ':'')+
      routeTitle(old),()=>{sheet.close();commit(old);})));
  }
  return {pinned,toggle,askHome,only:pinned && items.length===1,
    canStart:pinned && start!==item.navId,setHome:()=>commit(null,true)};
}
function channelPin(feed) {
  const {pinned,toggle,only,canStart,setHome}=navigationPin(feed,'channel');
  const b=action(pinned?'removeRoute':'pin','pin',toggle,pinned);
  b.disabled=only;
  b.setAttribute('aria-pressed',String(pinned));
  if (canStart) b.oncontextmenu=event=>itemMenu(event,[
    command('routeHome',setHome)]);
  return b;
}
function showFeed(feed) {
  detail=feed;
  const subscribed=state.feeds.find(f=>f.source===feed.source);
  const entries=feedEntries(feed);
  const filter=node('input');
  filter.type='search';
  filter.placeholder=t('episodeFilter');
  filter.hidden=true;
  const list=node('div');
  entries.channel=feed;
  const retry=()=>openFeed(feed,!!feed.subscribeOnRetry,true);
  const tools=[action('refresh','refresh',retry),action('shareImage','share',()=>sharePoster(feed))];
  if(entries.length)tools.push(action('episodeResults','search',()=>{
    filter.hidden=!filter.hidden;
    if(filter.hidden){filter.value='';filter.oninput();}
    else filter.focus();
  }));
  navigate('detail',feed.title,tools);
  const summary=node('div','','summary');
  const meta=node('div');
  const follow=command(subscribed?'subscribed':'subscribe',()=>{
    if(feed.unavailable && !subscribed)return openFeed(feed,true,true);
    if (subscribed) {
      removePinnedRoute(subscribed.navId,Object.keys(state.prefs.layouts));
      state.feeds=state.feeds.filter(f=>f.source!==feed.source);
    }
    else state.feeds.unshift(feed);
    save();
    showFeed(feed);
  },'primary');
  if (subscribed) label(follow,'remove');
  meta.append(node('h1',feed.title),node('small',feed.author||'', 'channelAuthor'),
    subscribed?row(follow,channelPin(subscribed)):row(follow));
  follow.prepend(glyph(subscribed?'check':'plus'));
  const ms=listenedMs(state.listenStats.find(c=>c.key===feed.source));
  if (ms>=1000){
    const mark=node('span','','listeningIcon');
    mark.append(glyph('headphones'));
    meta.append(mark,node('small',t('listenedTime').replace('%@',episodeDuration(ms/1000)),'channelTime'));
  }
  if (feed.summary) meta.append(node('p',feed.summary,'channelDescription'));
  summary.append(artwork(feed),meta);
  content.append(summary);
  if(staleFeeds.has(feed)){
    const timestamp=new Date(feed.fetchedAt);
    const caption=Number.isFinite(timestamp.getTime())?
      t('feedCached').replace('%@',timestamp.toLocaleString(locales[locale],{dateStyle:'short',timeStyle:'short'})):t('feedOffline');
    content.append(node('small',caption,'channelOffline'));
  }
  if(!entries.length){
    libraryBlank(feed.unavailable?null:'waveSlash',feed.unavailable?'feedUnavailable':'feedEmpty',
      command('retryLyrics',retry,'soft'));
    return;
  }
  const heading=row(node('h2',t('episodeResults'),'episodeHeading'),filter);
  heading.append(modeButton(()=>channelMode(feed),mode=>setChannelMode(feed,mode),'channelMode'));
  content.append(heading,list);
  selectableEpisodes(entries,list,filter);
}
function submit(event) {
  event.preventDefault();
  const term=$('#query').value.trim();
  if (videoLink(term)) {
    if (!state.prefs.bilibili) return notice('disabledSite');
    tab='library';library('bilibili');
    return searchVideos(term);
  }
  if (cloudLinks(term).length) {
    if (!state.prefs.music) return notice('disabledSite');
    musicSource='netease';musicTab='online';tab='library';library('music');
    return searchCloud(term);
  }
  if (/^https?:\/\/(?:[^/]+\.)?(?:bilibili\.com|b23\.tv|music\.163\.com|163cn\.tv)\//i.test(term))
    return notice('invalid');
  if (/^[\w+.-]+:/.test(term)) {
    const address=webUrl(term);
    if (!address) return notice('invalid');
    if (/\.(mp3|ogg|wav|m4a|aac|flac|m3u8)$/i.test(new URL(address).pathname)) {
      return select({media:address,title:new URL(address).hostname,show:t('stream'),live:address.includes('.m3u8')});
    }
    return subscribe(address);
  }
  if (term) {
    state.searches=normalizedSearches([term,...state.searches]);
    save();
  }
  discover(term);
}
function localize() {
  const index=locales.indexOf(state.prefs.language);
  locale=index<0?systemLocale:index;
  document.documentElement.lang=locales[locale];
  document.title=t('brand');
  document.querySelectorAll('[data-i]').forEach(el=>el.textContent=t(el.dataset.i));
  $('#query').placeholder=t('input');
  label($('#query'),'input');
  label($('#add'),'input');
  label($('#clearDiscover'),'erase');
  $('#add').replaceChildren(glyph('search'));
  $('#searchIcon').replaceChildren(glyph('search'));
  applyTheme();
}
async function start() {
  tracked=syncIndex(state);
  const owner=state;
  try { files=JSON.parse(await call('files')); }
  catch { return notice('storage'); }
  if (owner!==state) return;
  if (privacy.open) privacy.close();
  localize();
  restorePlayback();
  setupPlayer();
  go(home());
  periodic();
  setInterval(periodic,60000);
}
async function init() {
  if(typeof nativeModel!=="undefined") desktopControls.start();
  matchMedia('(prefers-color-scheme:dark)').addEventListener('change',()=>settings(false));
  state=defaults();
  $('form').onsubmit=submit;
  const clear=action('erase','close',()=>discover(''));
  clear.id='clearDiscover';
  $('form').append(clear);
  localize();
  $('#query').onfocus=searchHistory;
  $('#query').oninput=e=>{
    if(!e.target.value)discover('');
    else if(content.querySelector('.history')) {
      const draft=e.target.value;
      discover('');
      e.target.value=draft;
    }
  };
  for (const key of ['onlineCatalog','art']) {
    const el=node('input');
    el.type='checkbox';
    el.onchange=()=>state.prefs[key]=el.checked;
    const line=node('label');
    const caption=node('span',t(key));
    caption.dataset.i=key;
    line.append(el,caption);
    $('#permission').append(line);
  }
  if($('#readPolicy')){
    $('#readPolicy').onclick=readPolicy;
    // Keep language and optional network permissions in memory until acceptance.
    const language=picker(languageOptions(),state.prefs.language,id=>{
      state.prefs.language=id;
      localize();
      language.children[0].textContent=t('system');
      label(language,'language');
      privacy.scrollTop=0;
    },'language');
    privacy.append(language);
  }
  privacy.oncancel=e=>e.preventDefault();
  $('#decline').onclick=()=>call('quit');
  $('#agree').onclick=async()=>{
    if($('#agree').disabled)return;
    const inputs=privacy.querySelectorAll('select,input,#agree,#decline');
    for(const control of inputs)control.disabled=true;
    try {
      if(await save())await start();
      if(privacy.open){
        $('#storageError').hidden=false;
        privacy.scrollTop=0;
      }
    } finally {
      for(const control of inputs)control.disabled=false;
    }
  };
  document.onkeydown=e=>{
    if (sheet.open || privacy.open || !state.consent) return;
    if ((e.ctrlKey || e.metaKey) && e.key===',') {e.preventDefault();return settings();}
    if (/INPUT|SELECT|TEXTAREA/.test(e.target.tagName)) return;
    if (e.key==='Escape' && view!=='player') {
      const radioSearch=$('#radioSearch');
      if(radioSearch?.value){
        radioSearch.value='';
        radioSearch.oninput();
        return;
      }
      if (view==='detail' || (view==='library' && ['stats','footprints'].includes(section) && tab==='library')) goBack();
      else if (view==='library') ($('#heading [data-action=goBack]')||$('#tools [data-action=goBack]')||$('.siteHeading [data-action=goBack]'))?.click();
    }
    if (e.code==='Space' && current && e.target.tagName!=='BUTTON') {e.preventDefault();select(current);}
    if (view!=='player' && (e.ctrlKey || e.metaKey)) {
      const route=layout()[+e.key-1];
      if (route) {e.preventDefault();go(route);}
      if (e.key==='f') {
        e.preventDefault();
        const radioSearch=$('#radioSearch');
        if(radioSearch)radioSearch.focus();
        else {go('discover');$('#query').focus();}
      }
    }
  };
  try {
    const saved=JSON.parse(await call('load'));
    if (saved.consent===1) {
      state=normalize(saved);
      await start();
    } else privacy.showModal();
  } catch {
    privacy.showModal();
    $('#agree').disabled=true;
    $('#storageError').hidden=false;
  }
}
init();
