'use strict';

const genres=['0','1489','1321','1318','1324','1533','1304','1303','1512','1487','1545','1306','1320','1499','1517','1301','1310','1305','1309'];
let genre='0', query='', lastList=[];
const guide = {guide:true,title:'Reverb',media:'guide',show:'Reverb'};
const fetchText = async url => decode(await call('feed',url)).text;
const fetchData = async url => JSON.parse(await fetchText(url));
const getFeed = async url => readFeed(url,await call('feed',url));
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
function searchHistory() {
  if ($('#query').value || !state.searches.length || view!=='discover') return;
  const list = node('div','','history');
  list.append(row(node('h2',t('searchHistory')),command('erase',()=>{
    state.searches=[];save();discover('');
  })));
  state.searches.forEach(text=>list.append(button(text,()=>discover(text))));
  content.replaceChildren(list);
  generation++;
}
function discover(term=query) {
  query=term;
  $('#query').value=query;
  navigate('discover',t('discover'),[action('refresh','refresh',()=>discover()),action('mix','shuffle',mix)]);
  const request=generation;
  const region=catalogRegion();
  if (!term) {
    const pending=state.history.filter(e=>e.position>=10 && e.total && e.position<=e.total*.95 && !state.played.includes(e.media)).slice(0,15);
    if (pending.length) {
      const strip=node('div','','strip');
      for (const e of pending) {
        const item=button('',()=>select(e),'resume');
        item.append(artwork(e),group(node('strong',e.title),node('small',e.show+' · '+time(e.position))));
        strip.append(item);
      }
      content.append(node('h2',t('continue')),strip);
    } else if (!state.feeds.length && !state.history.length) {
      const intro=button('',()=>select({...guide,title:t('guide')}),'guide');
      intro.append(glyph('play'),group(node('strong',t('guide')),node('small',t('guideLength'))));
      content.append(intro);
    }
  }
  const title=node('h2',t(term?'showResults':'catalog'));
  const header=row(title);
  if (!term) header.append(
    keys(state.prefs.onlineCatalog?genres:genres.slice(0,6),genre,v=>{genre=v;discover();},'category'));
  const results=node('div');
  content.append(header,results);
  const localShows=term ? unique([...state.feeds,...Object.values(catalog.seeds).flat()].filter(s=>matches(term,s.title,s.author)),'source')
    : catalog.seeds[seedRegion()+':'+genre] || [];
  const localEpisodes=term?allEpisodes().filter(e=>matches(term,e.title,e.show)):[];
  function render(shows,items) {
    results.replaceChildren();
    if (shows.length) results.append(grid(shows));
    if (items.length) {
      results.append(node('h2',t('episodeResults')));
      episodes(items,results);
    }
    if (!shows.length && !items.length) results.append(node('p',t(term?'noMatch':'emptyList')));
  }
  render(localShows,localEpisodes);
  if (!state.prefs.onlineCatalog) return;
  title.classList.add('loading');
  onlineResults(term,region,genre).then(([shows,items])=>{
    if (generation!==request) return;
    if (!term && !shows.length) throw Error();
    if (!term) title.textContent=t('charts');
    render(term?unique([...localShows,...shows],'source'):shows,unique([...localEpisodes,...items],'media'));
  }).catch(()=>{if (generation===request) notice('network');}).finally(()=>title.classList.remove('loading'));
}
async function mix() {
  const items=allEpisodes().filter(e=>!state.played.includes(e.media));
  if (items.length) return select(items[Math.floor(Math.random()*items.length)],items);
  const shows=catalog.seeds[seedRegion()+':0'];
  await openFeed(shows[Math.floor(Math.random()*shows.length)]);
}
async function openFeed(show,add=false,refresh=false) {
  const source=webUrl(show.source);
  if (!source || !state.consent) return notice('invalid');
  const existing=state.feeds.find(f=>f.source===source);
  if (existing && existing.episodes.length && !refresh) return showFeed(existing);
  const request=++generation;
  notice('loading');
  try {
    const feed=await getFeed(source);
    if (request!==generation) return;
    feed.art ||= show.art;
    if (existing) {
      const index=state.feeds.findIndex(f=>f.source===source);
      if (index!==-1) {feed.navId=state.feeds[index].navId;feed.playMode=state.feeds[index].playMode;state.feeds[index]=feed;}
    }
    else if (add) state.feeds.unshift(feed);
    if (existing || add) save();
    showFeed(feed);
  } catch { if (request===generation) notice('network'); }
}
function subscribe(address,refresh=false) {
  return openFeed({source:address},true,refresh);
}
function removeChannelRoute(id,scenes) {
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
function channelPin(feed) {
  const {scene,layouts,homes}=state.prefs;
  const items=layout(),id=feed.navId;
  const pinned=!!id && items.includes(id);
  const commit=(old,start=false)=>{
    const live=state.feeds.find(f=>f.source===feed.source);
    if (!live || navEditor || state.prefs.scene!==scene || layout().join()!==items.join()) return refreshView();
    if (start) homes[scene]=id;
    else if (pinned) removeChannelRoute(id,[scene]);
    else {
      live.navId||='channel-'+crypto.randomUUID();
      if (old) {
        layouts[scene]=items.map(route=>route===old?live.navId:route);
        if (homes[scene]===old) homes[scene]=live.navId;
        if (tab===old) tab=live.navId;
      } else layouts[scene]=[...items,live.navId];
    }
    save();
    refreshView();
  };
  const b=action(pinned?'removeRoute':'pin','pin',()=>{
    if (pinned || items.length<5) return commit();
    modal('replaceRoute',...items.map(old=>button((old===home()?t('home')+' · ':'')+
      routeTitle(old),()=>{sheet.close();commit(old);})));
  },pinned);
  b.disabled=pinned && items.length===1;
  b.setAttribute('aria-pressed',String(pinned));
  if (pinned && home()!==id) b.oncontextmenu=event=>itemMenu(event,[
    command('routeHome',()=>commit(null,true))]);
  return b;
}
function showFeed(feed) {
  detail=feed;
  const subscribed=state.feeds.find(f=>f.source===feed.source);
  const entries=feedEntries(feed);
  const filter=node('input');
  filter.type='search';
  filter.placeholder=t('episodeResults');
  filter.hidden=true;
  const list=node('div');
  const visible=()=>{
    const items=entries.filter(e=>matches(filter.value,e.title));
    // Non-indexed metadata is local to this list, never to a favorite or a queue entry.
    items.channel=feed;
    return items;
  };
  filter.oninput=()=>{list.replaceChildren();episodes(visible(),list);};
  const tools=[action('refresh','refresh',()=>openFeed(feed,false,true)),action('shareImage','share',()=>sharePoster(feed))];
  if(entries.length)tools.push(action('multi','check',()=>batchQueue(visible())),action('episodeResults','search',()=>{
    filter.hidden=!filter.hidden;
    if(filter.hidden){filter.value='';filter.oninput();}
    else filter.focus();
  }));
  navigate('detail',feed.title,tools);
  const summary=node('div','','summary');
  const meta=node('div');
  const follow=command(subscribed?'subscribed':'subscribe',()=>{
    if (subscribed) {
      removeChannelRoute(subscribed.navId,Object.keys(state.prefs.layouts));
      state.feeds=state.feeds.filter(f=>f.source!==feed.source);
    }
    else state.feeds.unshift(feed);
    save();
    showFeed(feed);
  },subscribed?'primary':'soft');
  if (subscribed) label(follow,'remove');
  meta.append(node('h1',feed.title),node('small',feed.author||new URL(feed.source).hostname),
    subscribed?row(follow,channelPin(subscribed)):row(follow));
  follow.prepend(glyph(subscribed?'check':'plus'));
  const ms=listenedMs(state.listenStats.find(c=>c.key===feed.source));
  if (ms>=1000) meta.append(node('small',t('listenedTime').replace('%@',episodeDuration(ms/1000))));
  if (feed.summary) meta.append(node('p',feed.summary));
  summary.append(artwork(feed),meta);
  content.append(summary);
  if(!entries.length){
    content.append(node('p',t('emptyList')),command('refresh',()=>openFeed(feed,false,true)));
    return;
  }
  const heading=row(node('h2',t('episodeResults'),'episodeHeading'),filter);
  const mode=action(channelMode(feed),'queue',()=>{
    const next=playModes[(playModes.indexOf(channelMode(feed))+1)%playModes.length];
    setChannelMode(feed,next);
    updateMode();
  });
  function updateMode(){
    const value=channelMode(feed);
    mode.dataset.action=value;
    label(mode,value);
    mode.replaceChildren(glyph(value==='order'?'queue':value==='loop'?'repeatOne':'shuffle'));
  }
  mode.classList.add('channelMode');
  mode.updateMode=updateMode;
  updateMode();
  heading.append(mode);
  content.append(heading,list);
  filter.oninput();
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
    state.searches=[term,...state.searches.filter(x=>x!==term)].slice(0,20);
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
  label($('#add'),'add');
  $('#add').replaceChildren(glyph('right'));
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
  localize();
  $('form').onsubmit=submit;
  $('#query').onfocus=searchHistory;
  $('#query').oninput=e=>{if (!e.target.value) discover('');};
  for (const key of ['onlineCatalog','art']) {
    const el=node('input');
    el.type='checkbox';
    el.onchange=()=>state.prefs[key]=el.checked;
    const line=node('label');
    line.append(el,t(key));
    $('#permission').append(line);
  }
  privacy.oncancel=e=>e.preventDefault();
  $('#decline').onclick=()=>call('quit');
  $('#agree').onclick=async()=>{
    if (await save()) await start();
    else $('#storageError').hidden=false;
  };
  document.onkeydown=e=>{
    if (sheet.open || privacy.open || !state.consent) return;
    if ((e.ctrlKey || e.metaKey) && e.key===',') {e.preventDefault();return settings();}
    if (/INPUT|SELECT|TEXTAREA/.test(e.target.tagName)) return;
    if (e.key==='Escape' && view!=='player') {
      if (view==='detail' || (view==='library' && ['stats','footprints'].includes(section) && tab==='library')) goBack();
      else if (view==='library') $('.siteHeading [data-action=goBack]')?.click();
    }
    if (e.code==='Space' && current && e.target.tagName!=='BUTTON') {e.preventDefault();select(current);}
    if (view!=='player' && (e.ctrlKey || e.metaKey)) {
      const route=layout()[+e.key-1];
      if (route) {e.preventDefault();go(route);}
      if (e.key==='f') {e.preventDefault();go('discover');$('#query').focus();}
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
