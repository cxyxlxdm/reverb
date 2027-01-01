'use strict';

const themes=['system','light','dark','white'], accents=['celadon','blue','red','green'];
function applyTheme() {
  const {theme,accent,size}=state.prefs;
  document.documentElement.className=theme+' '+accent+' size'+size;
  $('#artwork').dataset.media='';
}
function pref(key,value) {
  const p=state.prefs;
  p[key]=value;
  if (key==='language') {localize();if(activeSite) siteEvent('hide');}
  if (!value && (key==='bilibili'||key==='music')) {
    const name=key==='music'?'netease':'bilibili';
    sitePages[name]={};
    if (key==='music') sitePages.audius={};
    else uploadPages.clear();
    if (activeSite?.provider===name) endSite();
    if (current?.provider===name) stop();
  }
  if (key==='speed') {
    $('#speed').value=value;
    if (audio && !current.live) audio.playbackRate=parseFloat(value);
  }
  if (key==='onlineCatalog' && !value) genre='0';
  if (!value && ((key==='music' && (current?.local || (current?.online && !videoTrack(current)) || isAudius(current?.media))) || (key==='radio' && current?.live))) stop();
  if (!enabled(tab)) tab='library';
  applyTheme();
  changed();
}
function flag(key) {
  const input=node('input');
  input.type='checkbox';
  input.checked=state.prefs[key];
  input.onchange=()=>pref(key,input.checked);
  label(input,key);
  return input;
}
function layoutEditor() {
  const {scene,layouts,homes}=state.prefs;
  const items=layout().slice();
  const update=()=>{
    layouts[scene]=items;
    if (!items.includes(homes[scene])) homes[scene]=items[0];
    save();
    settings();
    layoutEditor();
  };
  const lines=[row(node('span',t('home')),keys(items,home(),v=>{homes[scene]=v;update();},'home'))];
  for (const [i,key] of items.entries()) {
    const line=row(node('strong',t(key)));
    if (i>0) line.append(action('moveUp','up',()=>{items.splice(i-1,0,...items.splice(i,1));update();}));
    if (items.length>1) line.append(action('removeRoute','close',()=>{items.splice(i,1);update();}));
    lines.push(line);
  }
  if (items.length<5) {
    const add=group(...routes.filter(key=>enabled(key)&&!items.includes(key)).map(key=>command(key,()=>{items.push(key);update();},'soft')));
    lines.push(node('h3',t('pin')),add);
  }
  modal('custom',...lines,command('reset',()=>{state.prefs.layouts={};state.prefs.homes={};changed();}));
}
function opml() {
  const doc=document.implementation.createDocument(null,'opml');
  doc.documentElement.setAttribute('version','2.0');
  const body=doc.createElement('body');
  for (const feed of state.feeds) {
    const el=doc.createElement('outline');
    el.setAttribute('type','rss');
    el.setAttribute('text',feed.title);
    el.setAttribute('xmlUrl',feed.source);
    body.append(el);
  }
  doc.documentElement.append(body);
  return new XMLSerializer().serializeToString(doc);
}
function parseOPML(text) {
  if (/<!DOCTYPE/i.test(text)) throw Error();
  const doc=new DOMParser().parseFromString(text,'application/xml');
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
    history:state.history.filter(publicEntry).map(e=>({episode:episode(e),positionMs:Math.round((e.position||0)*1000),
      updatedAt:(e.updated||0)/1000,durationMs:Math.round(duration(e)*1000)||0,played:state.played.includes(e.media)})),
    notes:state.notes.filter(n=>publicEntry(n.entry)).map(n=>({noteId:n.id||'desktop-'+n.date,createdAt:n.date,
      text:n.text,positionMs:Math.round(n.at*1000),episode:episode(n.entry)})),
    stations:state.stations.map(e=>({id:e.media,name:e.title,url:e.media,logo:e.art||'',group:'',country:'',source:'manual'})),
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
  const stations=(payload.stations?.items||payload.stations||[]).map(s=>({media:valid(s.url),title:String(s.name),art:valid(s.logo),live:true}));
  const merged={...state};
  merged.feeds=unique([...feeds,...state.feeds],'source');
  const sorted=[...history,...state.history].sort((a,b)=>(a.updated||0)-(b.updated||0));
  merged.history=unique(sorted,'media').sort((a,b)=>(b.updated||0)-(a.updated||0)).slice(0,500);
  merged.played=[...new Set([...state.played,...merged.history.filter(e=>e.played).map(e=>e.media)])];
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
      if (!audio) current=state.history[0];
      tab='library';
      section='subscriptions';
      save();
      library(section);
      updateControls();
    } catch {sheet.close();notice('restoreError');}
  },'primary');
  for (const [k,field] of Object.entries(backupSections)) {
    const part=subset(payload,[k]);
    const count=Math.max(part[field]?.items?.length||part[field]?.length||0,...Object.values(part.desktop).map(a=>a.length));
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
function importFile(type) {
  const input=node('input');
  input.type='file';
  input.accept=type==='opml'?'.opml,.xml':'.json';
  input.onchange=async()=>{
    try {
      const file=input.files[0];
      if (!file || file.size>32*1024**2) throw Error();
      const text=await file.text();
      const payload=type==='opml'?{version:1,subscriptions:parseOPML(text).map(f=>({feedUrl:f.source,title:f.title||f.source}))}:JSON.parse(text);
      if (payload?.version!==1) throw Error();
      pickSections(payload,true);
    } catch {notice('restoreError');}
  };
  input.click();
}
async function clearData(all) {
  if (busy || jobs.size) return notice('downloading');
  if (all) {stop();await endSite();}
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
        state=empty;
        location.reload();
      } finally {document.body.inert=false;}
    } else {
      for (const item of [...state.downloads]) await eraseFile(item);
      changed();
    }
  } catch {notice('storage');}
}
function settings() {
  navigate('settings',t('settings'));
  const p=state.prefs;
  const panel=node('div','','settings');
  content.append(panel);
  function block(key,entries) {
    const box=node('div','','settingsBox');
    for (const [k,control] of entries) box.append(row(node('span',t(k)),control));
    panel.append(node('h3',t(key)),box);
  }
  const choose=(k,items)=>[k,keys(items,p[k],v=>pref(k,v),k)];
  const pick=(k,items)=>[k,picker(items,p[k],v=>pref(k,v),k)];
  const toggle=k=>[k,flag(k)];
  const link=(k,fn)=>[k,action(k,'right',fn)];
  block('appearance',[choose('theme',themes),choose('accent',accents),pick('size',[12,14,16,18].map(n=>[n,n+' px'])),
    pick('language',[['system',t('system')],...locales.map((id,i)=>[id,['简体中文','繁體中文','English','Français','Español'][i]])]),
    choose('scene',Object.keys(scenes)),link('custom',layoutEditor)]);
  block('content',[choose('region',['cn','us']),toggle('onlineCatalog'),toggle('autoRefresh'),toggle('art'),toggle('radio'),toggle('music'),toggle('bilibili')]);
  const skips=[5,10,15,20,30,45,60].map(n=>[n,n+' '+t('seconds')]);
  block('play',[...(casting?[link('cast',()=>castPanel())]:[]),['defaultSpeed',picker(speedOptions.map(s=>[s,s]),p.speed,v=>pref('speed',v),'defaultSpeed')],
    ...['skipBack','skipAhead'].map(k=>[k,picker(skips,p[k],v=>pref(k,+v),k)])]);
  block('backup',[link('pairing',pairing),link('exportBackup',()=>exportFile('json')),link('importBackup',()=>importFile('json')),
    link('exportOPML',()=>exportFile('opml')),link('importOPML',()=>importFile('opml'))]);
  panel.append(node('small',t('restoreHelp')));
  block('downloads',[['downloads',node('small',(state.downloads.reduce((n,e)=>n+e.size,0)/1048576).toFixed(1)+' MiB')],
    link('clearReadings',()=>confirmAction('clearReadings',async()=>{
      try {await readingFile('clear');transcriptCache.clear();notice('done');} catch {notice('storage');}
    })),
    link('clearDownloads',()=>confirmAction('clearDownloads',()=>clearData(false)))]);
  block('aboutApp',[link('footprints',()=>{tab='library';library('footprints');}),['brand',node('small','Desktop Preview 0.7 · 2')],toggle('autoCheck'),link('checkDesktop',()=>checkDesktop(true)),link('privacyTitle',()=>{
    modal('privacyTitle',node('p',t('privacy')),node('p',t('onlineHelp')),node('p',t('providerHelp')),node('p',t('readingPrivacy')),node('p',t('pairPrivacy')),node('p',t('devicesPrivacy')),node('p',t('localTools')),
      command('clear',()=>confirmAction('clear',()=>clearData(true),t('closeHelp')),'danger'));
  })]);
}
