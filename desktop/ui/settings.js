'use strict';

const themes=['system','light','dark','white'], accents=['celadon','blue','red','green'];
const regions=['auto','cn','hk','tw','us','jp','kr','gb','sg','au','ca','de'];
function languageOptions() {
  return [['system',t('system')],...locales.map((id,i)=>[id,['简体中文','繁體中文','English','Français','Español'][i]])];
}
async function readPolicy() {
  try {await call('privacyPolicy');}
  catch {
    notice('siteError');
    if(privacy.open)privacy.scrollTop=0;
  }
}
function catalogRegion() {
  if (state.prefs.region!=='auto' && regions.includes(state.prefs.region)) return state.prefs.region;
  let country;
  // The system may report C or POSIX when no desktop locale has been set.
  try {country=new Intl.Locale(navigator.language).maximize().region?.toLowerCase();} catch {}
  return regions.includes(country)?country:systemLocale<2?'cn':'us';
}
// Only the bundled fallback is split into Chinese / English collections.
function seedRegion() {return ['cn','hk','tw'].includes(catalogRegion())?'cn':'us';}
const fontScales=Array.from({length:10},(_,i)=>85+i*5);
function applyTheme() {
  const {theme,accent,fontScale}=state.prefs;
  document.documentElement.className=theme+' '+accent;
  document.documentElement.style.fontSize=(13*(fontScales.includes(fontScale)?fontScale:100)/100)+'px';
  $('#artwork').dataset.media='';
}
const widgetOptions={off:'close',small:'widgetSmall',medium:'widgetMedium',large:'widgetLarge',strip:'widgetStrip'};
function pref(key,value) {
  const p=state.prefs;
  p[key]=value;
  if (key==='desktopWidget') {save();invalidate();return;}
  if (key==='language') {localize();}
  if (key==='contextualRadio') {save();updateMixButton();return;}
  if (!value && (key==='bilibili'||key==='music')) {
    const name=key==='music'?'netease':'bilibili';
    sitePages[name]={};
    if (key==='music') sitePages.audius={};
    else {uploadPages.clear();forgetVideoReading();}
    if (current?.provider===name) stop();
  }
  if (key==='speed') {
    $('#speed').value=value;
    if (audio && !current.live && !musicPlaying()) audio.playbackRate=parseFloat(value);
  }
  if (key==='onlineCatalog' && !value) genre='0';
  if (!value && ((key==='music' && (current?.local || (current?.online && !videoTrack(current)) || isAudius(current?.media))) || (key==='radio' && current?.live))) stop();
  if (!enabled(tab)) tab='library';
  applyTheme();
  if (key==='scene' || !layout().includes(tab)) {save();go(home());}
  else if (sheet.open || ['theme','accent','fontScale','speed','autoRefresh','autoCheck'].includes(key)) save();
  else changed();
}
// Keep the editor draft local until Save. Page changes reuse the native settings window.
let navEditor=null, layoutRevision=0;
function layoutEditor() {
  const {scene,musicLanding}=state.prefs;
  navEditor={revision:++layoutRevision,scene,undo:[],draft:{items:layout().slice(),home:home(),landing:musicLanding[scene]||'last'}};
  return settings(false);
}
function editorModel() {
  const {scene,undo,draft}=navEditor;
  const {items}=draft;
  const handlers=new Map(),groups=[];
  function action(key,fn) {
    handlers.set(key,fn);
    return {key,kind:'action',label:t(key)};
  }
  function menu(key,label,ids,fn,selected) {
    handlers.set(key,i=>{if (Number.isInteger(i) && ids[i]) fn(ids[i]);});
    return {key,label,options:ids.map(routeTitle),kind:selected?'choice':'routes',value:ids.indexOf(selected)};
  }
  function change(update) {
    const next={...draft,items:items.slice()};
    update(next);
    if (!next.items.includes(next.home)) next.home=next.items[0];
    if (JSON.stringify(next)===JSON.stringify(draft)) return;
    undo.push(draft);
    navEditor.revision=++layoutRevision;
    navEditor.draft=next;
    settings(false);
  }
  const back=()=>{navEditor=null;settings(false);};
  function commit(reset) {
    const p=state.prefs;
    if (reset) {
      p.layouts={};p.homes={};p.musicLanding={};
    } else {
      const live=items.filter(enabled);
      p.layouts[scene]=live.length?live:['library'];
      p.homes[scene]=live.includes(draft.home)?draft.home:p.layouts[scene][0];p.musicLanding[scene]=draft.landing;
    }
    navEditor=null;
    save();
    if (!layout().includes(tab)) go(home());
    else refreshView();
  }
  const presets={musicFirst:['music','inbox','discover','library'],podcastsFirst:['inbox','discover','library'],
    minimal:['inbox','music'],classic:scenes.daily};
  const tools=[menu('templates',t('templates'),Object.keys(presets).filter(k=>k!=='musicFirst'||enabled('music')),key=>{
    change(d=>{d.items=presets[key].filter(enabled);d.home=d.items[0];d.landing=key==='musicFirst'?'mine':'last';});
  }),menu('home',t('home'),items,id=>change(d=>{d.home=id;}),draft.home)];
  if (items.includes('music')) tools.push(menu('musicLanding',t('musicLanding'),['last','online','local','mine'],
    id=>change(d=>{d.landing=id;}),draft.landing));
  groups.push({label:t(scene)+'  ·  '+items.length+' / 5',rows:tools,help:''});
  // A drag belongs to one draft revision. Ignore external and stale drops.
  handlers.set('moveRoute',payload=>{
    if (payload?.revision!==navEditor.revision) return;
    const from=items.indexOf(payload.from),to=items.indexOf(payload.to);
    if (from<0 || to<0 || from===to) return;
    change(d=>d.items.splice(to,0,...d.items.splice(from,1)));
  });
  const order=items.map((id,i)=>{
    const actions=[];
    if (i) actions.push('moveUp');
    if (i<items.length-1) actions.push('moveDown');
    if (items.length===1) return {key:'only',kind:'text',label:routeTitle(id),value:t('home')};
    actions.push('removeRoute');
    const item=menu('route.'+id,routeTitle(id),actions,key=>change(d=>{
      d.items.splice(i,1);
      if (key!=='removeRoute') d.items.splice(key==='moveUp'?i-1:i+1,0,id);
    }));
    item.route={id,revision:navEditor.revision,home:draft.home===id,dragLabel:t('dragRoute'),homeLabel:t('routeHome')};
    handlers.set('home.'+id,()=>change(d=>{d.home=id;}));
    return item;
  });
  if (items.length<5) order.push(menu('addRoute',t('addRoute'),routes.filter(id=>enabled(id)&&!items.includes(id)),
    id=>change(d=>d.items.push(id))));
  groups.push({label:t('pin'),rows:order,help:''});
  const buttons=[action('saveLayout',()=>commit(false)),action('cancel',back)];
  if (undo.length) buttons.push(action('undo',()=>{navEditor.revision=++layoutRevision;navEditor.draft=undo.pop();settings(false);}));
  buttons.push(menu('reset',t('reset'),['cancel','reset'],id=>{if (id==='reset') commit(true);}));
  groups.push({label:t('custom'),rows:buttons,help:''});
  return {handlers,groups};
}
function opml() {
  const attr=s=>String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/"/g,'&quot;');
  return '<opml version="2.0"><body>'+state.feeds.map(f=>
    '<outline type="rss" text="'+attr(f.title)+'" xmlUrl="'+attr(f.source)+'"/>').join('')+'</body></opml>';
}
async function parseOPML(text) {
  if (/<!DOCTYPE/i.test(text)) throw Error();
  const doc=await readXML(text);
  if (doc.documentElement.localName!=='opml'||doc.querySelector('parsererror')) throw Error();
  return unique(Array.from(doc.querySelectorAll('outline')).map(el=>({
    source:webUrl(el.getAttribute('xmlUrl')||el.getAttribute('xmlurl')),
    title:el.getAttribute('text')||el.getAttribute('title'),episodes:[]
  })),'source');
}
// Mac 的播放历史按秒记更新时间，批注时间以毫秒表示。媒体和文件路径不跨设备。
const toEpisode=e=>({id:e.guid||e.media,audioUrl:e.media,title:e.title,description:e.summary||'',artworkUrl:e.art||'',
    podcastTitle:e.show||'',feedUrl:e.source||'',durationSec:Math.round(duration(e))||0,isLive:!!e.live,
    pubDate:e.date?new Date(e.date).toISOString():'',transcriptUrl:e.transcript||'',chaptersUrl:e.chapters||''});
const fromEpisode=e=>({media:webUrl(e.audioUrl),guid:String(e.id||e.audioUrl||''),title:String(e.title||''),source:webUrl(e.feedUrl),show:String(e.podcastTitle||''),
    art:webUrl(e.artworkUrl),date:Date.parse(e.pubDate)||0,summary:String(e.description||'').slice(0,5000),
    transcript:webUrl(e.transcriptUrl),chapters:webUrl(e.chaptersUrl),duration:Number(e.durationSec)||0,live:e.isLive===true});
function backup() {
  const publicEntry=e=>!!webUrl(e.media);
  const episode=toEpisode;
  return {version:1,subscriptions:state.feeds.map(f=>({id:f.source,title:f.title,feedUrl:f.source,
    author:f.author||'',artworkUrl:f.art||''})),
    favorites:state.favorites.filter(publicEntry).map(episode),
    resumePoints:state.resumePoints,
    history:state.history.filter(publicEntry).map(e=>({episode:episode(e),positionMs:Math.round((e.position||0)*1000),
      updatedAt:(e.updated||0)/1000,durationMs:Math.round(duration(e)*1000)||0,played:state.played.includes(e.media)})),
    notes:state.notes.filter(n=>publicEntry(n.entry)).map(n=>({noteId:n.id||'desktop-'+n.date,createdAt:n.date,
      text:n.text,positionMs:Math.round(n.at*1000),episode:episode(n.entry)})),
    stations:state.stations.map(e=>({id:e.stationId||e.media,name:e.title,url:e.media,logo:e.art||'',
      group:e.group||'',country:e.show||'',source:e.stationSource||'manual'})),
    stamps:state.stamps.filter(n=>n.entry.guid || publicEntry(n.entry)).map(n=>({episodeId:n.entry.guid||n.entry.media,
      seal:seals[n.text],title:n.entry.title,podcastTitle:n.entry.show||'',createdAt:n.date/1000})),
    listenStats:state.listenStats.map(item=>({...item,listenedMs:listenedMs(item)})),
    desktop:{queue:state.queue.filter(publicEntry).map(episode),stats:state.stats,
      stamps:state.stamps.filter(n=>publicEntry(n.entry)).map(n=>({...n,entry:episode(n.entry)}))}};
}
function mergeBackup(payload) {
  if (payload.version!==1) throw Error();
  const valid=raw=>typeof raw==='string'?webUrl(raw):'';
  const read=fromEpisode;
  const feeds=(payload.subscriptions||[]).map(f=>({title:String(f.title||''),source:valid(f.feedUrl),author:String(f.author||''),
    art:valid(f.artworkUrl),episodes:[]}));
  const history=(payload.history||[]).map(h=>({...read(h.episode),updated:h.updatedAt>1e11?+h.updatedAt:+h.updatedAt*1000||0,
    position:Math.max(0,+h.positionMs/1000||0),total:+h.durationMs/1000||0,played:h.played===true}));
  const notes=(payload.notes||[]).map(n=>({id:String(n.noteId),date:+n.createdAt||0,text:String(n.text),
    entry:read(n.episode),at:Math.max(0,+n.positionMs/1000||0)})).filter(n=>n.entry.media);
  const stamps=(payload.desktop?.stamps||[]).filter(n=>Object.hasOwn(seals,n.text)).map(n=>({
    entry:read(n.entry),text:n.text,at:+n.at||0,date:+n.date||0})).filter(n=>n.entry.media);
  const stations=(payload.stations?.items||payload.stations||[]).map(s=>stationEntry(s,s.source));
  const merged={...state};
  merged.feeds=unique([...feeds,...state.feeds],'source');
  const points={...state.resumePoints};
  const incoming=history.filter(row=>{
    if(!state.resumePoints)return true;
    const key=resumeKey(row);
    if(state.resumePoints[key]?.updatedAtMs>=row.updated)return false;
    delete points[key];
    return true;
  });
  const sorted=[...incoming,...state.history].sort((a,b)=>(a.updated||0)-(b.updated||0));
  const visible=unique(sorted,'media');
  const played=new Set(state.played);
  const imported=resumePoints(payload.resumePoints);
  if(imported){
    const ids=new Map(visible.map((row,i)=>[resumeKey(row),i]));
    for(const [key,point] of Object.entries(imported)){
      const i=ids.get(key);
      if(i===undefined){
        if(point.updatedAtMs>(points[key]?.updatedAtMs||0))points[key]=point;
      }else if(point.updatedAtMs>(visible[i].updated||0)){
        // A newer independent position updates a visible record in place.
        // Do not mutate the live library before the whole restore succeeds.
        played.delete(visible[i].media);
        visible[i]={...visible[i],updated:point.updatedAtMs,played:false,
          position:point.positionMs/1000,total:point.durationMs/1000};
      }
    }
  }
  merged.resumePoints=Object.keys(points).length?points:undefined;
  merged.history=visible.sort((a,b)=>(b.updated||0)-(a.updated||0)).slice(0,500);
  merged.played=[...new Set([...played,...merged.history.filter(e=>e.played).map(e=>e.media)])];
  merged.notes=unique([...notes,...state.notes].map(n=>({...n,id:n.id||'desktop-'+n.date})),'id');
  merged.stations=unique([...stations,...state.stations],'media');
  merged.favorites=unique([...(payload.favorites||[]).map(read),...state.favorites],'media');
  // Mac 印记只带 GUID。先匹配随备份传入的单集，找不到时保留只读印记。
  const byGuid=new Map([...merged.history,...merged.favorites,...merged.notes.map(n=>n.entry),...allEpisodes()]
    .map(e=>[e.guid||e.media,e]));
  const moods=Object.fromEntries(Object.entries(seals).map(([key,glyph])=>[glyph,key]));
  const snapshots=new Set(stamps.map(n=>n.entry.guid||n.entry.media));
  for (const s of payload.stamps||[]) {
    const guid=String(s.episodeId||'');
    if (!guid || snapshots.has(guid) || !Object.hasOwn(moods,s.seal)) continue;
    const entry=byGuid.get(guid)||{guid,media:'',title:String(s.title||''),show:String(s.podcastTitle||'')};
    stamps.push({entry,text:moods[s.seal],at:0,date:s.createdAt>1e11?+s.createdAt:+s.createdAt*1000||0});
  }
  const ordered=[...state.stamps,...stamps].sort((a,b)=>b.date-a.date);
  const seen=new Set();
  merged.stamps=ordered.filter(n=>{
    const id=n.entry.guid||n.entry.media;
    if (seen.has(id)) return false;
    seen.add(id);
    return true;
  });
  merged.queue=unique([...state.queue,...(payload.desktop?.queue||[]).map(read)],'media');
  merged.listenStats=mergeListening(state.listenStats,payload.listenStats||[]);
  const days=new Map(state.stats.map(s=>[s.date,s.seconds]));
  for (const s of payload.desktop?.stats||[]) {
    if (/^\d{4}-\d\d-\d\d$/.test(s.date) && Number.isFinite(s.seconds))
      days.set(s.date,Math.max(days.get(s.date)||0,s.seconds));
  }
  merged.stats=Array.from(days,([date,seconds])=>({date,seconds})).sort((a,b)=>b.date.localeCompare(a.date));
  return merged;
}
// 四端公共字段与桌面扩展随同一分区读写，避免只选择订阅时带出收听记录。
const backupSections={subscriptions:'subscriptions',favorites:'favorites',recent:'history',notes:'notes',
  stations:'stations',footprints:'stamps',queue:'queue',stats:'listenStats'};
function subset(payload,keys) {
  const out={version:payload.version,desktop:{}};
  for (const k of keys) {
    const field=backupSections[k];
    if (payload[field]) out[field]=payload[field];
    if (k==='recent' && payload.resumePoints) out.resumePoints=payload.resumePoints;
    const extra={queue:'queue',footprints:'stamps',stats:'stats'}[k];
    if (extra && payload.desktop?.[extra]) out.desktop[extra]=payload.desktop[extra];
  }
  return out;
}
function pickSections(payload,restore) {
  const chosen=new Set();
  const lines=[];
  const title=restore?'restore':'exportBackup';
  const apply=command(title,()=>{
    const selection=subset(payload,chosen);
    if (!restore) {
      sheet.close();
      return exportText('json',JSON.stringify(selection));
    }
    try {
      if (busy || jobs.size) {sheet.close();return notice('downloading');}
      const next=mergeBackup(selection);
      state=next;
      if (!audio) restorePlayback();
      tab='library';
      section='subscriptions';
      save();
      library(section);
      updateControls();
    } catch {sheet.close();notice('restoreError');}
  },'primary');
  for (const [k,field] of Object.entries(backupSections)) {
    const part=subset(payload,[k]);
    const count=Math.max(part[field]?.items?.length||part[field]?.length||0,...Object.values(part.desktop).map(a=>a.length))+
      Object.keys(resumePoints(part.resumePoints)||{}).length;
    if (!count) continue;
    chosen.add(k);
    const input=node('input');
    input.type='checkbox';
    input.checked=true;
    label(input,k);
    input.onchange=()=>{
      if (input.checked) chosen.add(k);else chosen.delete(k);
      apply.disabled=!chosen.size;
    };
    lines.push(row(node('span',t(k)),input));
  }
  if (!lines.length) return notice('emptyList');
  modal(restore?'mergeParts':'backupParts',...lines,node('p',t('restoreHelp')),node('small',t('readingPrivacy')),row(node('span'),command('cancel',()=>sheet.close()),apply));
}
async function exportFile(type) {
  try {
    if (type==='json') return pickSections(backup(),false);
    const text=opml();
    if (await call('export',JSON.stringify({type,text}))) notice('saved');
  } catch {notice('storage');}
}
async function importFile(type) {
  async function parse(text) {
    const payload=type==='opml'?{version:1,subscriptions:(await parseOPML(text)).map(f=>({feedUrl:f.source,title:f.title,episodes:[]}))}:JSON.parse(text);
    if (payload?.version!==1) throw Error();
    pickSections(payload,true);
  }
  if (typeof bridge!=='undefined') {
    try {
      const text=await call('importBackup',type);
      if (text) await parse(text);
    } catch {notice('restoreError');}
    return;
  }
  const input=node('input');
  input.type='file';
  input.accept=type==='opml'?'.opml,.xml':'.json';
  input.onchange=async()=>{
    try {
      const file=input.files[0];
      if (!file || file.size>32*1024**2) throw Error();
      await parse(await file.text());
    } catch {notice('restoreError');}
  };
  input.click();
}
async function clearData(all) {
  if (busy || jobs.size) return notice('downloading');
  if (all) {stop();}
  try {
    if (all) {
      generation++;
      document.body.inert=true;
      try {
        for (const id of Object.keys(files)) {
          await call('delete',id);
          delete files[id];
        }
        await readingFile('clear');
        const empty={consent:0,feeds:[],history:[]};
        await call('save',JSON.stringify(empty));
        libraryReading.clear();
        localMusicQuery='';
        onlyOffline=hideFinished=false;
        state=empty;
        location.reload();
      } finally {document.body.inert=false;}
    } else {
      for (const item of [...state.downloads]) await eraseFile(item);
      changed();
    }
  } catch {notice('storage');}
}
// One writable library in the main window. The OS form receives labels and preference
// values only. Its events are resolved against the current control definitions.
let preferencesOpen=false, lastPreferences='', settingsPage='', preferencesClosing;
function desktopVersion(){return desktopTag.replace(/^desktop-v/,'');}

function settingsArticle(page){
  const lines=[];
  const add=(style,text,gap=6,detail)=>lines.push({style,text,gap,detail});
  const heading=key=>add('heading',t(key),20);
  if(page==='aboutApp'){
    add('title',locale<2?t('brand')+' · Reverb':t('brand'),0);
    add('body',t('slogan'),2);
    add('caption',t('releaseVersion').replace('%@',desktopVersion()),4);
    add('caption','浙ICP备2026068045号-1A',2);
    heading('whatIs');
    add('body',t('aboutDesktop'));
    heading('mainFeatures');
    // AboutView.features, in the same reading order. Describe desktop
    // storage and playback capabilities in the platform-specific entries.
    for(const key of [
      'aboutDiscover','aboutSearch','aboutVideo','aboutShare','aboutMix',
      'aboutRadio','aboutInbox','aboutShelf','aboutMusic','aboutBatch',
      'aboutOffline','aboutStorage','aboutPlay','aboutTranscript','aboutNotes',
      'aboutSummary','aboutChapter','aboutBackup','aboutLAN','aboutLook'
    ])add('body',t(key));
    heading('design');
    add('body',t('aboutIcon'));
    add('body',t('sourceNote'));
    add('body',t('aboutPrivacy'));
  }else{
    add('body',t('componentNote'),0);
    heading('capabilities');
    const native=typeof nativeModel!=='undefined';
    if(native){
      const components=process.platform==='win32'
        ?[['.NET','MIT'],['Windows Forms','MIT'],['Windows Media Foundation',t('systemFramework')]]
        :[['Python','PSF'],['GTK 3 / PyGObject','LGPL'],['GStreamer','LGPL']];
      components.push(['Node.js','MIT']);
      components.forEach(([name,license],i)=>add('entry',name,i===0?9:12,license));
    }
    add('heading',t('contentSources'),25);
    add('caption',t('sourceNote'),6);
    const sources=['Apple iTunes Search / Marketing RSS',t('publisherRSS'),'Radio Browser','Audius',t('bilibili'),t('netease')];
    sources.forEach((name,i)=>add('entry',name,i===0?6:12));
  }
  return {key:'action.'+page,back:t('goBack'),lines};
}
function preferenceModel() {
  const p=state.prefs, groups=[], handlers=new Map();
  const group=(key,rows,help='')=>groups.push({label:t(key),rows,help});
  function choice(key,options,title=key) {
    const pairs=options.map(o=>Array.isArray(o)?o:[o,t(o)]);
    handlers.set(key,index=>{
      if (Number.isInteger(index) && pairs[index])
        pref(key,pairs[index][0]);
    });
    return {key,label:t(title),kind:'choice',options:pairs.map(o=>o[1]),value:Math.max(0,pairs.findIndex(([value])=>String(value)===String(p[key])))};
  }
  function toggle(key) {
    handlers.set(key,value=>{if (typeof value==='boolean') pref(key,value);});
    return {key,label:t(key),kind:'toggle',value:!!p[key]};
  }
  function link(title,action) {
    const key='action.'+title;
    handlers.set(key,()=>{if (action!==layoutEditor) closePreferences();action();});
    return {key,label:t(title),kind:'action'};
  }
  const info=(key,value)=>({key,label:t(key),kind:'text',value});
  const skips=(key,options)=>choice(key,[...new Set([...options,p[key]])].map(n=>[n,n+' '+t('seconds')]));
  const available=routes.filter(enabled);
  handlers.set('quickAccess',index=>{
    const route=available[index];
    if (route) {closePreferences();go(route);}
  });
  group('scene',[{...choice('scene',Object.keys(scenes)),kind:'segments',confirm:t('switchScene'),
    accept:t('switchNow'),cancel:t('cancel')},link('custom',layoutEditor),
    {key:'quickAccess',label:t('quickAccess'),hint:t('quickHint'),kind:'routes',options:available.map(t)}]);
  const appearance=[choice('theme',themes),choice('accent',accents),
    choice('language',languageOptions()),
    {...choice('fontScale',fontScales.map(n=>[n,n+'%']),'size'),kind:'slider'}];
  if (typeof nativeModel!=='undefined')
    appearance.push(choice('desktopWidget',Object.entries(widgetOptions).map(([key,label])=>[key,t(label)])));
  group('appearance',appearance);
  const mixMode=choice('contextualRadio',[[false,t('randomMix')],[true,t('contextMix')]],'mix');
  group('content',[choice('region',regions.map(key=>[key,t('country_'+key)])),mixMode]);
  const accounts=[];
  if (p.bilibili) accounts.push(link('bilibili',()=>accountPanel('bilibili')));
  if (p.music) accounts.push(link('netease',()=>accountPanel('netease')));
  if (accounts.length) group('accounts',accounts);
  group('play',[choice('speed',speedOptions.map(s=>[s,s]),'defaultSpeed'),skips('skipBack',[5,10,15,30]),skips('skipAhead',[15,30,45,60]),toggle('chapterArc'),
    ...(casting?[link('cast',()=>castPanel())]:[])]);
  group('footprints',[link('footprints',()=>{tab='library';library('footprints');})]);
  group('backup',[link('exportBackup',()=>exportFile('json')),link('importBackup',()=>importFile('json')),
    link('exportOPML',()=>exportFile('opml')),link('importOPML',()=>importFile('opml'))],t('restoreHelp'));
  group('localNetwork',[link('pairing',pairing)]);
  group('storageGroup',[info('downloads',(state.downloads.reduce((n,e)=>n+e.size,0)/1048576).toFixed(1)+' MiB'),
    link('clearReadings',()=>confirmAction('clearReadings',async()=>{
      try {await readingFile('clear');transcriptCache.clear();notice('done');} catch {notice('storage');}
    })),link('clearDownloads',()=>confirmAction('clearDownloads',()=>clearData(false))),
    link('consentTitle',()=>{
      const copy=Array.from($('#consentCopy').querySelectorAll('p[data-i]'))
        .filter(el=>el.dataset.i!=='consentNote').map(el=>node('p',t(el.dataset.i)));
      modal('consentTitle',...copy,command('readPolicy',readPolicy),
        command('clear',()=>confirmAction('clear',()=>clearData(true),t('closeHelp')),'danger'));
    })]);
  group('features',[toggle('onlineCatalog'),toggle('autoRefresh'),toggle('art'),toggle('radio'),toggle('music'),toggle('bilibili')]);
  group('updates',[toggle('autoCheck'),link('checkDesktop',()=>checkDesktop(true))]);
  function article(key){
    const action='action.'+key;
    handlers.set(action,()=>{settingsPage=key;return settings(false);});
    return {key:action,label:t(key),kind:'action'};
  }
  // Opening the public policy leaves the independent settings window in place.
  handlers.set('action.privacyTitle',readPolicy);
  group('aboutSection',[article('aboutApp'),
    {key:'action.privacyTitle',label:t('privacyTitle'),hint:t('policyHint'),kind:'action'},
    article('licenseTitle'),info('versionLabel',desktopVersion())]);
  const model=settingsPage?{handlers:new Map([['cancel',()=>{settingsPage='';return settings(false);}]]),groups:[]}:
    navEditor?editorModel():{handlers,groups};
  return {handlers:model.handlers,form:{windowLabels:windowLabels(),title:t(settingsPage||(navEditor?'custom':'settings')),
    article:settingsPage?settingsArticle(settingsPage):undefined,editing:!!(navEditor||settingsPage),groups:model.groups, dark:p.theme==='dark'||(p.theme==='system'&&matchMedia('(prefers-color-scheme:dark)').matches),
    accent:getComputedStyle(document.documentElement).getPropertyValue('--fill').trim()}};
}
async function accountPanel(name) {
  try {
    if (await siteCall('saved',name)!=='yes') return signIn(name);
    modal(name,node('p',t('loginSaved')),command('forgetLogin',()=>forgetAccount(name),'danger'));
  } catch {notice('loginError');}
}
function preferenceEvent({key,value}) {
  if (key==='closed') {settingsPage='';navEditor=null;preferencesOpen=false;lastPreferences='';return;}
  if (!state.consent || !preferencesOpen) return;
  preferenceModel().handlers.get(key)?.(value);
}
function closePreferences() {
  settingsPage='';
  navEditor=null;
  preferencesOpen=false;
  lastPreferences='';
  if (typeof bridge==='undefined') return $('#previewSettings')?.close();
  if (!preferencesClosing) {
    preferencesClosing=call('preferences','close').catch(()=>notice('storage'))
      .finally(()=>{preferencesClosing=undefined;});
  }
  return preferencesClosing;
}
async function settings(raise=true) {
  // Native close animations can outlive a quick dismissal of the next sheet.
  // Wait for the old window's closed event before creating a new one.
  if(raise && preferencesClosing)await preferencesClosing;
  if (!state.consent || !raise && !preferencesOpen) return;
  const {form}=preferenceModel(),payload=JSON.stringify(form);
  if (!raise && payload===lastPreferences) return;
  preferencesOpen=true;
  lastPreferences=payload;
  if (typeof bridge==='undefined') return previewPreferences(form);
  try {
    return await call('preferences',JSON.stringify({raise,...form}));
  } catch {
    preferenceEvent({key:'closed'});
    notice('storage');
  }
}
