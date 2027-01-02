// The protocol describes rows and commands, never screen coordinates.
// Layout, measurement, clipping, scroll adjustments and animation live in the two hosts.
const genreColors=[
  ['#983551','#D36951'],['#125E54','#469267'],['#314484','#527CB6'],['#67417B','#B36992'],
  ['#663367','#9160AE'],['#973927','#CD7130'],['#235366','#438D99'],['#98386D','#E0738A']
];
// Sidebar symbols stay independent from playback and download actions.
function circlePath(x,y,r){
  return Array.from({length:33},(_,i)=>[x+r*Math.cos(i*Math.PI/16),y+r*Math.sin(i*Math.PI/16)]).flat();
}
const emptySymbols={
  waveSlash:[[2,10,2,14],[6,10,6,17],[10,14,10,20],[14,18,14,19],[10,3,10,5],[14,5,14,9],[18,7,18,13],[22,10,22,14],[2,2,22,22]],
  books:[[2,3,5,3,5,21,2,21,2,3],[8,3,11,3,11,21,8,21,8,3],[14,4,17,3,22,20,19,21,14,4]],
  tray:[[2,12,6,5,18,5,22,12,22,19,2,19,2,12,8,12,10,15,14,15,16,12,22,12]],
  plainClock:[circlePath(12,12,10),[12,5,12,12,17,15]],
  seal:[Array.from({length:49},(_,i)=>{const r=i%4<2?10:9;return [12+r*Math.cos(i*Math.PI/24),12+r*Math.sin(i*Math.PI/24)];}).flat()],
  stats:[4,12,20].map((x,i)=>[x-2,21,x-2,[12,3,8][i],x+2,[12,3,8][i],x+2,21,x-2,21])
};
const sidebarSymbols={
  subscriptions:[[4,10,5,9,19,9,20,10,20,21,19,22,5,22,4,21,4,10],[5,6,19,6],[7,3,17,3]],
  download:[circlePath(12,12,10),[12,6,12,17],[7,12,12,17,17,12]],
  queue:[circlePath(6,6,4),[4,6,8,6],[6,4,6,8],[13,5,22,5],[13,9,22,9],[2,14,22,14],[2,19,22,19]],
  radio:[[2,7,22,7,22,21,2,21,2,7],[4,3,20,6],circlePath(16,14,3.5),
    ...[10,13,16,19].flatMap((y,i)=>[4,7,10].map(x=>[x+i%2,y,x+i%2+.1,y]))],
  music:[[8,18,8,5,16,2,16,7,8,10,8,5],[8,16,4,17,3,20,5,22,8,21,9,19,9,16,8,16]]
};
const symbols={
  subscriptions:[[2,11,3,9,21,9,22,11,22,20,21,21,3,21,2,20,2,11],[4,6,20,6],[7,3,17,3]],
  quote:[[3,5,21,5],[3,10,21,10],[3,15,11,15],[16,14,15,16,15,18,17,18,17,16,15,16],[21,14,20,16,20,18,22,18,22,16,20,16]],
  eyeOff:[[3,3,21,21],[2,12,6,8,8,7],[11,6,15,6,19,9,22,12,19,15],[16,17,12,18,8,17,4,14,2,12],[9,10,9,13,12,15,14,15]],
  clock:[[2,10,4,6,8,3,13,2,18,4,21,8,22,13,20,18,16,21,10,22,5,19],[2,5,2,10,7,10],[12,6,12,12,16,15]],
  video:[[2,5,22,5,22,19,2,19,2,5],[10,9,15,12,10,15,10,9]],
  music:[[8,17,8,6,19,3,19,15],[8,16,5,16,3,18,3,20,5,21,8,19,8,16],[19,14,16,14,14,16,14,18,16,19,19,17,19,14],[8,9,19,6]],
  radio:[[4,4,1,9,1,15,4,20],[7,7,5,10,5,14,7,17],[20,4,23,9,23,15,20,20],[17,7,19,10,19,14,17,17],[9,20,12,11,15,20],[10,12,12,10,14,12,12,14,10,12]],
  calendar:[[2,5,21,5,21,21,2,21,2,5],[2,9,21,9],[7,3,7,6],[16,3,16,6],...[7,12,17].flatMap(x=>[[x,13,x+.1,13],[x,17,x+.1,17]])],
  playlistNote:[[2,5,12,5],[2,10,12,10],[2,15,10,15],[16,17,16,4,22,2,22,6,16,8],[16,15,12,16,10,19,12,21,15,20,16,18,16,15]],
  mic:[[9,11,9,5,11,3,13,3,15,5,15,11,13,13,11,13,9,11],[5,10,6,14,9,17,15,17,18,14,19,10],[12,17,12,21],[8,21,16,21]],
  leaf:[[4,18,3,12,6,7,20,3,19,13,14,19,8,20,4,18],[2,22,15,10]],
  wave:[4,8,12,16,20].map((x,i)=>[x,3+Math.abs(i-2)*3,x,21-Math.abs(i-2)*3]),
  headphones:[[3,17,3,10,5,6,9,3,15,3,19,6,21,10,21,17],[3,13,8,13,8,20,3,20,3,13],[21,13,16,13,16,20,21,20,21,13]],
  bolt:[[14,2,4,14,11,14,10,22,21,9,14,9,14,2]],
  keys:[[2,4,22,4,22,20,2,20,2,4],[7,4,7,20],[12,4,12,20],[17,4,17,20]],
  vertical:[5,12,19].map(y=>[12,y,12,y+.2]),
  repeatOne:[[3,11,3,8,4,6,6,5,20,5],[17,2,20,5,17,8],[21,13,21,16,20,18,18,19,4,19],[7,22,4,19,7,16],[10,11,12,9,12,15]],
  pin:[[6,3,18,3,18,5,16,7,16,12,19,15,19,16,5,16,5,15,8,12,8,7,6,5,6,3],[12,16,12,22,11.7,16]],
  search:[Array.from({length:21},(_,i)=>[10+7*Math.cos(i*Math.PI/10),10+7*Math.sin(i*Math.PI/10)]).flat(),[15,15,21,21]],
  qr:[[3,3,10,3,10,10,3,10,3,3],[14,3,21,3,21,10,14,10,14,3],[3,14,10,14,10,21,3,21,3,14],[15,14,15,17,21,17,21,21]],
  play:[[6,3,21,12,6,21,6,3]],pause:[[7,4,7,20],[17,4,17,20]],
  prev:[[12,4,2,12,12,20,12,4],[22,4,12,12,22,20,22,4]],
  skip:[[2,4,12,12,2,20,2,4],[12,4,22,12,12,20,12,4]],
  refresh:[[20,10,18,6,14,4,9,4,5,7,4,12,6,17,10,20,15,20,19,17],[20,4,20,10,14,10]],
  close:[[5,5,19,19],[19,5,5,19]],plus:[[5,12,19,12],[12,5,12,19]],
  up:[[5,15,12,8,19,15]],down:[[5,9,12,16,19,9]],left:[[15,5,8,12,15,19]],right:[[9,5,16,12,9,19]],
  queue:[5,12,19].flatMap(y=>[[3,y,4,y],[8,y,21,y]]),
  moreActions:[5,12,19].map(x=>[x,12,x+.2,12]),
  heart:[[12,21,3,12,2,9,2.5,6,5,4,8,3.5,10,4.5,12,6.5,14,4.5,16,3.5,19,4,21.5,6,22,9,21,12,12,21]],
  info:[Array.from({length:25},(_,i)=>[12+9*Math.cos(i*Math.PI/12),12+9*Math.sin(i*Math.PI/12)]).flat(),[12,11,12,16],[12,7,12,7.3]],
  shuffle:[[3,5,7,5,17,19,21,19],[18,16,21,19,18,22],[3,19,7,19,10,15],[14,9,17,5,21,5],[18,2,21,5,18,8]],
  gear:[Array.from({length:33},(_,i)=>{const r=i%4<2?10:8;return [12+r*Math.cos(i*Math.PI/16),12+r*Math.sin(i*Math.PI/16)];}).flat(),
    Array.from({length:17},(_,i)=>[12+3*Math.cos(i*Math.PI/8),12+3*Math.sin(i*Math.PI/8)]).flat()],
  sun:[circlePath(12,12,5),...Array.from({length:8},(_,i)=>{
    const x=Math.cos(i*Math.PI/4),y=Math.sin(i*Math.PI/4);
    return [12+8*x,12+8*y,12+10*x,12+10*y];
  })],
  sunrise:[[2,18,22,18],[6,18,7,15,9,13,12,12,15,13,17,15,18,18],[12,9,12,2],[9,5,12,2,15,5],[3,10,5,12],[19,12,21,10]],
  sunset:[[2,18,22,18],[6,18,7,15,9,13,12,12,15,13,17,15,18,18],[12,2,12,9],[9,6,12,9,15,6],[3,10,5,12],[19,12,21,10]],
  moon:[[12,3,7,5,4,9,4,15,8,20,14,21,19,18,21,14,17,15,13,13,11,9,12,3]],
  note:[[12,5,4,5,4,20,20,20,20,12],[10,15,11,11,19,3,22,6,14,14,10,15]],
  share:[[5,10,5,21,19,21,19,10],[12,15,12,3],[7,8,12,3,17,8]],
  trash:[[3,6,21,6],[9,6,9,3,15,3,15,6],[5,6,6,21,18,21,19,6],[10,10,10,17],[14,10,14,17]],
  checklist:[2,9,16].flatMap(y=>[[2,y+2,4,y+4,7,y],[10,y+2,21,y+2]]),
  check:[[4,12,9,17,20,6]],stats:[[5,20,5,14],[12,20,12,4],[19,20,19,10]],
  stamp:[[4,21,20,21],[5,17,5,14,10,11,9,6,12,3,15,6,14,11,19,14,19,17,5,17]],
  shelf:[[3,4,21,4,21,20,3,20,3,4],[9,4,9,20]],
  person:[circlePath(12,12,10),circlePath(12,9,3.5),[5,19,7,16,10,15,14,15,17,16,19,19]],
  download:[[12,3,12,15],[7,10,12,15,17,10],[4,16,4,21,20,21,20,16]],
  cast:[[3,10,3,4,21,4,21,20,15,20],[3,13,8,15,11,20],[3,18,5,20]]
};
// Both hosts consume the same playback snapshot. Do not start a second
// player or fetch covers from a widget, even when the main window is hidden.
function widgetSnapshot(){
  const size=state.prefs?.desktopWidget;
  if(!state.consent||privacy.open||typeof size!=='string'||!Object.hasOwn(widgetOptions,size)||size==='off')return null;
  const total=current&&!current.live?(Number.isFinite(audio?.duration)?audio.duration:current.total||0):0;
  const at=Math.floor(audio?.currentTime??current?.position??0);
  const cover=$('#artwork').querySelector('.cover');
  return {size,title:current?.title||t('widgetEmpty'),show:current?.show||t('brand'),
    art:current?.guide?'guide':current&&state.prefs.art&&$('#artwork').dataset.media===current.media&&cover?.dataset.art||'fallback',
    progress:total>0?Math.min(1000,Math.max(0,Math.round(at*1000/total))):-1,
    time:current?.live?t('live'):total>0?time(at)+' / '+time(total):at>0?time(at):'',
    playing:!!audio&&!audio.paused,open:t('widgetOpen'),quit:t('widgetQuit'),top:t('widgetTop'),
    sizes:Object.fromEntries(Object.entries(widgetOptions).map(([key,label])=>[key,t(label)])),
    ...Object.fromEntries(['back','play','next'].map(id=>{
      const button=$('#'+id);
      return [id,current&&!button.disabled?button.title:''];
    }))};
}
function widgetAction(key){
  if(!widgetSnapshot())return;
  if(Object.hasOwn(widgetOptions,key))return pref('desktopWidget',key);
  if(key==='open'&&current&&view!=='player'&&!sheet.open)return playerPage();
  if(current&&['back','play','next'].includes(key)&&!$('#'+key).disabled)$('#'+key).click();
}
function palette(){
  const {theme,accent,fontScale}=state.prefs;
  const dark=theme==='dark'||night||theme==='system'&&systemDark;
  // Theme.swift uses a separate button fill for celadon, with a lighter
  // foreground in dark mode. Preserve contrast on solid primary actions.
  const tint=({blue:'#2e6e99',red:'#b0524f',green:'#4f8f42'})[accent];
  const fill=tint||'#29776a';
  return {...(dark?{paper:'#1d1e20',panel:'#2d2f31',toolbar:'#28292b',ink:'#f6f6f4',muted:'#b1b4b4'}:
    {paper:theme==='white'?'#ffffff':'#ececec',panel:'#ffffff',toolbar:'#f5f4f4',ink:'#292929',muted:'#797979'}),
    tertiary:dark?'#636568':theme==='white'?'#bdbdbd':'#aeaeae',
    sidebar:dark?'#272727':'#d5d5d5',searchFill:dark?'#343434':'#e1e1e1',selection:dark?'#185bb5':'#086bce',
    latin:locale>=2,traditional:locales[locale]==='zh-Hant',art:!!state.prefs.art,scale:Math.min(1.3,Math.max(.85,+fontScale/100||1)),fill,
    accent:tint||(dark?'#7fd1c0':'#24695e')};
}
let activeReading='';
let lyricToken='',bound=new Map(), activePager, lastFrame='';
const activeMedia=()=>current?.media;
// Keep timestamps local to the current episode. Native controls need only
// the positions and short hints, never the full notebook or stream address.
let markSource,markSerial=0;
let scrubSource,scrubSerial=0;
function scrubToken(duration){
  if(scrubSource?.entry!==current || scrubSource.duration!==duration)
    scrubSource={entry:current,duration,token:++scrubSerial};
  return scrubSource.token;
}
function scrubSeek(value){
  const source=scrubSource;
  if(!source || source.entry!==current || !Array.isArray(value) || value[0]!==source.token)return;
  const fraction=value[1];
  if(!Number.isFinite(fraction) || fraction<0 || fraction>1)return;
  seek(Math.floor(fraction*source.duration*1000)/1000);
}
function chapterMarks(entry,rows){
  if(markSource?.entry!==entry)return;
  markSource.chapters=rows.map((r,i)=>({at:r.at,id:'c'+i,text:r.text,note:false}));
  markSource.version=++markSerial;
  invalidate();
}
function trackMarks(duration){
  const entry=current;
  if(!entry || entry.live || !Number.isFinite(duration) || duration<=0 || musicPlaying())return;
  if(markSource?.entry!==entry){
    const source=markSource={entry,chapters:[],version:++markSerial};
    if(entry.chapters){
      // Never fetch on playback. The reader can supply new data later.
      readingFile('load',readingKey(entry,'chapters')).then(raw=>{
        if(markSource!==source || source.chapters.length || entry!==current)return;
        raw=raw||transcriptCache.get(webUrl(entry.chapters));
        if(raw)chapterMarks(entry,cueRecords(raw));
      }).catch(()=>{});
    }else if(entry.summary)chapterMarks(entry,summaryChapters(entry));
  }
  const key=readingKey(entry,'notes');
  const notes=state.notes.filter(n=>readingKey(n.entry,'notes')===key);
  if(markSource.duration!==duration || markSource.notes?.length!==notes.length ||
      notes.some((n,i)=>n!==markSource.notes[i] || n.text!==markSource.texts[i]) || markSource.built!==markSource.version){
    const rows=notes.map((n,i)=>({at:n.at,id:'n'+(n.id||i),text:n.text,note:true}));
    const marks=rows.concat(markSource.chapters).filter(m=>m.at>=0&&m.at<=duration)
      .sort((a,b)=>a.at-b.at||a.id.localeCompare(b.id));
    Object.assign(markSource,{notes,texts:notes.map(n=>n.text),duration,marks,built:markSource.version,token:++markSerial});
  }
  return markSource.marks.length?markSource:undefined;
}
function markGroups(marks,span,width){
  const result=[];
  for(const mark of marks){
    const group=result.at(-1);
    if(group && (mark.at-group[0].at)*width<14*span)group.push(mark);
    else result.push([mark]);
  }
  return result;
}
function markChoices(source,marks){
  const list=node('div');
  let i=0;
  function append(){
    const end=Math.min(i+60,marks.length);
    for(;i<end;i++){
      const m=marks[i];
      const title=time(m.at)+'   '+m.text.replace(/\s+/g,' ');
      const choice=button((m.note?'◆':'▏')+'   '+title,()=>{
        sheet.close();
        if(current===source.entry && markSource===source)seek(m.at);
      },'markChoice');
      choice.title=(m.note?t('notebook'):t('chapters'))+' '+title;
      list.append(choice);
    }
    if(i<marks.length){
      const more=command('more',()=>{more.remove();append();});
      list.append(more);
    }
  }
  append();
  modal('audioMarks',list);
  sheet.classList.add('marksSheet');
  sheet.firstChild.lastChild.replaceWith(command('done',()=>sheet.close(),'soft'));
}
function markedSeek([token,width,start,end,fine,dragged]){
  const source=markSource;
  if(!source || source.token!==token || current!==source.entry || sheet.open)return;
  const {duration,marks}=source;
  if(width===0)return markChoices(source,marks);
  if(![width,start,end].every(Number.isFinite) || width<1)return;
  function nearby(at,span,w){
    let closest,dist=10*span/w;
    for(const group of markGroups(marks,span,w)){
      const d=Math.abs(group[0].at-at);
      if(d<dist || (!closest&&d===dist)){dist=d;closest=group;}
    }
    return closest;
  }
  const anchor=fine?(nearby(start*duration,duration,width)?.[0].at??start*duration):0;
  const target=fine?anchor+(end-start)*60:end*duration;
  const at=Math.max(0,Math.min(duration,target));
  const hit=fine?nearby(at,60,width*2):dragged?undefined:nearby(at,duration,width);
  if(hit?.length>1)markChoices(source,hit);
  else seek(hit?.[0].at??at);
}
function describe(el,kind){
  const has=k=>el.classList.contains(k),tag=el.tagName,id=el.key;
  let icon=el.children.find(c=>c.tagName==='SVG')?.className?.match(/glyph-(\w+)/)?.[1];
  const text=el.textContent;
  const label=el.getAttribute('aria-label')||el.placeholder||el.title||text;
  const selected=has('active'),current=has('current');
  // Logical sizes follow the Mac title, headline, body, subheadline and caption styles.
  const scale=palette().scale;
  const inMusic=!!el.closest('.musicBody');
  const login=!!el.closest('.loginSheet');
  const points=el.closest('#heading')?15:el.closest('.posterSheet')?13:
    login && (tag==='H2'||tag==='H3')?13:el.closest('.siteHeading') && tag==='STRONG'?12:
    {H1:22,H2:17,H3:inMusic?13:15,SMALL:login?10:11}[tag]||
    (el.closest('.pages')?12:13);
  const size=Math.round(scale*points);
  const item={id,label,size,selected,current,wrap:tag==='P',header:!!el.closest('header'),disabled:!!el.disabled,focus:focusId===id,
    primary:has('primary'),text,action:el.dataset.action||el.id||'',strong:/^(H\d|STRONG)$/.test(tag)||!!el.closest('.musicTabs button'),muted:tag==='SMALL'||tag==='P'};
  bound.set(id,el);
  if(el.reading)item.readingRow=true;
  if (el.onappear) item.onAppear=true;
  if(el.closest('.localEmpty') || el.closest('.qrLogin')){
    item.centered=true;
    if(has('scanHint')){
      item.scanHint=true;
      item.size=Math.round((el.closest('.qrLogin').dataset.provider==='netease'?13:12)*scale);
      item.muted=el.closest('.qrLogin').dataset.provider!=='netease';
    }
    if(tag==='SMALL')item.wrap=true;
    if(tag==='P')item.size=Math.round((login?10:12)*scale);
  }
  if(has('discoveryStatus') || has('discoveryLimit') || has('discoveryRetry')){
    item.centered=true;
    if(has('discoveryLimit'))item.size=Math.round(10*scale);
    if(has('discoveryRetry'))item.queueButton=true;
    if(has('discoveryStatus') && sitePages.netease.failed)item.muted=false;
  }
  if(login && tag==='BUTTON')item.loginButton=true;
  if(login && tag==='INPUT'){
    item.sms=true;
    item.secret=el.maxLength===6;
  }
  if(has('recentHeading'))item.recentHeading=true;
  if(has('cloudTip')){item.cloudTip=true;item.wrap=true;item.size=Math.round(10*scale);}
  const numbered=el.dataset.trackNumber;
  const video=el.dataset.author!==undefined;
  if(has('episodeHeading'))item.size=Math.round(15*scale);
  if(tag==='H2'&&el.closest('.stationEditor')){item.centered=true;item.size=Math.round(13*scale);}
  if(has('previewToggle')){item.previewToggle=true;item.muted=true;}
  if(has('searchAgain'))item.searchAgain=true;
  if(has('categoryItem'))item.categoryItem=true;
  if(has('categoryMenu')){icon='down';item.categoryMenu=true;item.size=Math.round(12*scale);}
  if(has('guide'))item.guideCard=true;
  if(has('stationEpisode')){
    item.stationEpisode=true;
    item.stationLive=current && has('myStation');
    item.current=false;
    icon=null;
  }
  if(has('queueEpisode')){item.queueEpisode=true;icon=null;}
  if(has('queueCover'))item.queueCover=true;
  if(has('queueHeading')){
    if(el.closest('.manualRows'))item.manualHeading=true;
    else if(content.dataset.page==='radio' && !el.closest('dialog'))item.sectionHeading=true;
    item.muted=true;item.size=Math.round(11*scale);
  }
  if(has('queueStop'))item.queueStop=true;
  if(has('queueTitle')){item.wrap=true;item.queueLines=has('queueNext')?3:2;}
  if(has('channelEpisode')){
    item.channelEpisode=true;
    if(view==='detail')item.detailEpisode=true;
    if(el.parentNode.querySelector('.episodeCheck'))item.episodePick=true;
    icon=null;
  }
  if(has('channelDescription')){item.channelDescription=true;item.selectable=true;item.size=Math.round(13*scale);item.muted=true;}
  if(has('listeningIcon')){item.listeningIcon=true;item.muted=true;}
  if(has('channelTime')){item.size=Math.round(12*scale);item.muted=true;}
  if(has('episodePlay')||has('noteJump'))item.episodePlay=true;
  if(has('episodePlay') && view==='detail')item.channelPlay=true;
  if(has('noteJump'))item.noteJump=true;
  if(el.closest('.clipBody')){item.centered=true;item.wrap=true;}
  if(el.closest('.replaySheet')&&tag==='H2'&&!el.closest('.clipBody'))item.size=Math.round(13*scale);
  if(has('fitChoice')||has('statLine'))icon=null;
  if(has('blankSymbol')){
    item.blankSymbol=true;
    item.blankIcon=icon;
    if(icon!=='tray')item.symbolColor=palette().tertiary;
    item.muted=true;
  }
  if(has('fitEntry'))item.fitEntry=true;
  if(el.dataset.action==='fitMore'||el.dataset.action==='fitLess'){
    item.fitStep=el.dataset.action==='fitMore'?'up':'down';
    icon=item.fitStep;
  }
  if(el.closest('.fitSheet')&&tag==='H2')item.size=Math.round(13*scale);
  if(has('replayEntry')){item.replayEntry=true;item.current=true;}
  if(has('stampChip')||has('stampDay'))icon=null;
  if(has('channelLink')&&el.parentNode.querySelector('.channelEpisode'))item.roomyCover=true;
  if(has('channelMode')||has('shelfMode'))item.muted=true;
  if(has('pickCount'))item.pickCount=true;
  if(has('episodeCheck'))item.episodeCheck=true;
  if(video)icon=null;
  if(numbered)icon=current?(audio && !audio.paused?'wave':'pause'):null;
  if((icon==='moreActions'||icon==='heart') && el.parentNode?.querySelector('.episode')?.dataset.trackNumber){
    item.trackAction=true;
    if(icon==='moreActions')icon='vertical';
  }
  if(el.dataset.action==='recommendedLists')icon='playlistNote';
  const expanded=el.getAttribute('aria-expanded')==='true';
  if(has('genreToggle'))icon=expanded?'up':'down';
  if(el.id==='musicSource')icon='down';
  const marks=(el.id==='seek'||el.id==='expandedSeek')&&trackMarks(+el.max);
  if(has('markChoice'))item.markChoice=true;
  const role=item.blankSymbol?'symbol':icon==='qr' && el.closest('.siteSearch')?'scan':el.id==='musicSource'?'source':kind==='side'?'sidebar':has('exploreCard')?'genre':has('genreToggle')||has('categoryMenu')?'disclosure':
    el.closest('.categoryTabs')?'chip':(el.id==='seek'||el.id==='expandedSeek' && (marks || el.closest('.album') && musicPlaying()))?'timeline':has('cue')?'lyric':has('tile')?'tile':
    el.matches('.episode,.resume,.record,.track,.guide,.categoryItem,.resumeTime,.resumeRewind')?'row':el.matches('.cover,.vinyl,.stampCover,.channelLink,#artwork')?'art':
    !kind&&icon&&symbols[icon]&&(!text||el.id==='lineup'||item.fitStep)?'symbol':null;
  if(role){
    const art=has('cover')?el:el.querySelector('.cover,.recordArt');
    const badge=el.querySelector('.chapterBadge');
    const picking=!!el.parentNode?.classList.contains('picking');
    Object.assign(item,{kind:'media',role,picking,picked:el.getAttribute('aria-pressed')==='true',passive:tag!=='BUTTON'&&role!=='timeline',
      bar:!!el.closest('footer'),context:icon==='pin'||!!el.closest('.line')&&!el.parentNode?.querySelector('.episodeCheck'),resume:!!el.closest('.queueSheet'),
      lines:el.querySelectorAll('strong,small').map(c=>({text:c.textContent,sub:c.tagName==='SMALL',size:Math.round(scale*(c.tagName==='SMALL'?(role==='tile'?11:11.5):13))}))});
    if(role==='row'&&!item.lines.length)item.lines.push({text,sub:false,size});
    if(role==='timeline')Object.assign(item,{max:+el.max||0,value:+el.value||0});
    if(el.id==='seek' && !marks && !item.disabled && item.max>0){
      item.scrubToken=scrubToken(item.max);
      item.scrubCancel=t('scrubCancel');
    }else if(el.id==='seek')scrubSource=undefined;
    if(marks){
      const compact=el.id==='seek';
      const width=Math.max(1,compact?innerWidth-30:Math.min(440,innerWidth-32)-36-48);
      item.markToken=marks.token;
      item.markButton=compact?26:44;
      item.label+=' · '+t('audioMarks');
      if(marks.width!==width || marks.layoutToken!==marks.token){
        marks.ticks=markGroups(marks.marks,marks.duration,width).map(group=>[
          group[0].at/marks.duration,group.some(m=>m.note),group.length>1,
          time(group[0].at)+' '+group[0].text.slice(0,90)]);
        marks.width=width;
        marks.layoutToken=marks.token;
      }
      item.marks=marks.ticks;
    }
    if(role==='sidebar')item.kind='side';
    if(role==='source'){
      item.passive=false;
      item.text=el.children[el.selectedIndex].textContent;
      item.label=label+' · '+item.text;
    }
    if(role==='scan')item.size=Math.round(12*scale);
    if(role==='genre')item.gradient=genreColors[Number(el.dataset.tone)];
    if(role==='disclosure')item.label=text;
    if(el.dataset.destination){
      item.destination=el.dataset.destination;
      item.discovery=content.dataset.page==='musicDestination';
      item.context=true;
    }
    if((item.bar || item.queueEpisode) && role==='row'){
      for(const line of item.lines)line.size=Math.round((line.sub?10:12)*scale);
    }
    if(item.channelEpisode&&!has('noteRow')){
      if(item.lines[1])item.lines[1].size=Math.round(10*scale);
      if(has('finishedEpisode')&&!current)item.lines[0].muted=true;
      if(current)icon=audio && !audio.paused?'wave':'pause';
    }
    if(item.fitEntry){
      item.context=true;
      item.strokes=emptySymbols.plainClock;
      item.weight=1.8;
      item.filled=false;
    }
    if(has('statLine')){
      item.listenRatio=el.ratio;
      item.lines[1].size=Math.round(12*scale);
    }
    if(has('fitChoice')){
      item.fitChoice=true;
      item.lines[1].size=Math.round(10*scale);
      item.lines[2].size=Math.round(12*scale);
      item.lines[2].accent=true;
    }
    if(has('noteRow')||has('noteChoice')){
      item.note=true;
      item.context=has('noteRow');
      item.lines.forEach((line,i)=>line.size=Math.round(scale*(i?10:13)));
      const title=item.lines[0].size*2+10,small=item.lines[1].size+5;
      item.noteHeight=Math.max(has('noteRow')?82:64,title+(item.lines.length-1)*small+14);
      if(has('noteChoice'))item.order=Number(el.dataset.order);
    }
    if(has('stampChip')||has('stampDay')){
      item.stamp=has('stampChip')?'seal':'day';
      item.seal=el.dataset.seal;
      item.day=el.dataset.day||'';
      item.weekday=has('weekday');
      item.context=has('stampChip');
      item.lines.forEach((line,i)=>line.size=Math.round((i?10:11)*scale));
    }
    if(has('resume')){
      item.cardSection='cover';
      item.context=true;
      item.ratio=el.ratio;
      if(el.dataset.media===activeMedia() && audio?.playing)item.lines.length=2;
      item.lines.forEach((line,i)=>line.size=Math.round(scale*[12,10,11][i]));
      const titleHeight=item.lines[0].size*2+10;
      item.image=[14,14,52,52];
      item.lines[0].rect=[78,14,178,titleHeight];
      item.lines[1].rect=[78,16+titleHeight,178,item.lines[1].size+5];
      if(item.lines[2])item.lines[2].rect=[14,Math.max(74,29+titleHeight+item.lines[1].size),242,item.lines[2].size*2+9];
    }else if(has('resumeTime')||has('resumeRewind')){
      item.cardSection=has('resumeTime')?'time':'rewind';
      item.lines[0].size=Math.round(10*scale);
      item.lines[0].rect=has('resumeTime')?[30,12,76,20]:[26,12,126,20];
      item.symbol=has('resumeTime')?[13,15,14,14]:[5,14,16,16];
      item.strokes=has('resumeTime')?symbols.play:symbols.clock;
      item.filled=has('resumeTime');item.weight=1.8;
    }
    if(item.guideCard){
      item.lines[1].size=Math.round(10*scale);
      item.strokes=[circlePath(12,12,10),[10,8,16,12,10,16,10,8]];
      item.weight=1.8;item.filled=false;icon=null;
    }
    if(item.stationEpisode){
      item.context=has('myStation');
      item.lines[1].size=Math.round(10*scale);
    }
    if(item.destination==='creator')item.lines[0].size=Math.round(12*scale);
    if((item.destination || numbered || video) && item.lines[1])item.lines[1].size=Math.round(10*scale);
    if(numbered){
      item.captionSize=Math.round(10*scale);
      item.number=numbered;
      if(!el.closest('.queueRows') && content.dataset.page==='musicDestination')item.discovery=true;
      item.duration=el.dataset.duration;
      item.lines[1].text=el.dataset.artist;
    }
    if(video){
      item.video=true;
      item.lines[0].size=Math.round(11*scale);
      item.lines[1].size=Math.round(10*scale);
      item.lines[1].text=el.dataset.author;
    }
    if(art&&!numbered&&!video){
      item.art=art.classList.contains('recordArt')?'record':art.dataset.art||'fallback';
      item.radius=has('resume')?10:item.destination==='playlist'||item.channelEpisode||item.roomyCover?10:role==='tile'?14:has('stampCover')?22:8;
      if(art.pendingArtwork)item.needsArt=true;
    }
    if(badge&&!badge.hidden){item.badge=badge.children.filter(c=>!c.hidden).map(c=>c.textContent);item.ratio=el.chapterProgress||0;}
    if(icon==='person' && item.action==='loginSaved')item.signedIn=true;
    const sidebarIcon=role==='sidebar' && sidebarSymbols[icon];
    if(item.blankSymbol){
      item.strokes=emptySymbols[icon]||sidebarSymbols[icon]||symbols[icon];
      item.filled=false;
      // 40 点图标的字面边界与行框分开。末两项是 46 点画布上的视觉中心补偿，
      // 保持文字基线不动。两端都以像素边缘为原点，允许半点偏移。
      const [sx,sy,height,dx=0,dy=0]=({
        waveSlash:[.93,1.01,46,0,-.5],books:[1.18,1.18,52,.5],tray:[1.12,1.16,46,0,1],heart:[.95,1,44,.5,-.5],
        download:[.96,.96,48,1],clock:[1.05,.96,48,-1],plainClock:[.96,.96,48],
        note:[1.04,1.07,50,.25,3],seal:[1.06,1.06,54],stats:[1.22,.99,44,0,-.5]
      })[icon]||[1,1,46];
      item.symbolHeight=height;
      const cx=12+dx*24/46,cy=12+dy*24/46;
      item.strokes=item.strokes.map(path=>path.map((v,i)=>i%2?cy+(v-12)*sy:cx+(v-12)*sx));
      item.weight=1.45;
    }else if(symbols[icon]){
      Object.assign(item,{strokes:sidebarIcon||symbols[icon],filled:!!sidebarIcon&&icon==='music'||item.destination==='personal'&&icon==='heart'||['play','prev','skip'].includes(icon)||['heart','pin'].includes(icon)&&selected,
        weight:icon==='pause'?4:icon==='vertical'?4.5:icon==='moreActions'?3.8:1.8});
      if(item.bar && (icon==='prev' || icon==='skip'))
        item.strokes=item.strokes.map(path=>path.map((v,i)=>i%2?v:12+(v-12)*1.18));
      if(item.replayEntry){
        item.filled=false;
        item.symbolColor=palette().paper==='#1d1e20'?'#0a84ff':'#007aff';
        item.strokes=[[7,1,17,1],[5,4,19,4],[4,7,20,7,20,22,4,22,4,7],[10,11,15,14.5,10,18,10,11]];
      }
      if(item.fitStep){
        item.weight=3;
        item.strokes=[item.fitStep==='up'?[3,16,12,7,21,16]:[3,8,12,17,21,8]];
      }
      if(el.closest('.musicActions') && ['moreActions','pin'].includes(icon)){
        item.playlistMenu=true;
        item.weight=1.9;
        if(icon==='moreActions')item.strokes=[circlePath(12,12,10),...[7,12,17].map(x=>[x,12,x+.4,12])];
      }
      if(has('stationCopy')){
        item.savedStation=icon==='check';
        item.strokes=item.savedStation?[[7,12,11,16,17,8]]:[circlePath(12,12,9),...symbols.plus];
        item.weight=1.6;
      }
      if(has('episodeFile')){
        const job=jobs.get(el.dataset.media);
        if(job){
          item.transfer=job.percent;
          item.spinning=job.percent<0 && !reducedMotion.matches;
        }
        item.episodeFile=true;
        item.savedEpisode=icon==='check';
        item.strokes=item.savedEpisode?[symbols.check[0]]:[circlePath(12,12,11),[12,6,12,18],[7,13,12,18,17,13]];
      }
      if(el.id==='lineup')item.count=text;
    }
  }else if(tag==='SELECT')Object.assign(item,{kind:'choice',text:el.children[el.selectedIndex]?.textContent||'',value:el.selectedIndex,options:el.children.map(c=>c.textContent)});
  else if(el.type==='range')Object.assign(item,{kind:'range',value:Math.round(+el.value/(+el.step||1)),max:Math.round(+el.max/(+el.step||1))||1});
  else if(el.type==='checkbox')Object.assign(item,{kind:'check',checked:!!el.checked,text:el.parentNode.tagName==='LABEL'?el.parentNode.textContent:text});
  else if(tag==='INPUT'||tag==='TEXTAREA')Object.assign(item,{kind:'search',multi:tag==='TEXTAREA',placeholder:el.placeholder||'',value:el.value,
    revision:el.revision||0,limit:el.maxLength>0?el.maxLength:8192});
  else if(el.qr||el.poster)Object.assign(item,{kind:'picture',qr:el.qr,poster:el.poster});
  else item.kind=kind||(tag==='BUTTON'?(el.closest('.musicTabs')?'music':el.closest('.segments,.musicPages,.pages')?'segment':'button'):'label');
  if(el.closest('.posterSheet')){
    item.sharing=true;
  }
  if(item.kind==='check' && (item.sharing || has('queueStop'))){
    item.toggleSwitch=true;
    item.label=item.text;
  }
  if(!item.text&&!item.episodeCheck)item.text=label;
  if(el.matches('.stampCover'))item.large=true;
  if(el.matches('.episode')&&el.closest('.line')&&!current&&!item.resume&&item.art)delete item.strokes;
  if(el.id==='query'||el.id==='add'||el.id==='clearDiscover')item.inSearch=true;
  if(el.closest('.siteSearch') && (tag==='INPUT'||has('submitQuery')||item.action==='erase'))item.inSearch=true;
  if(el.id==='mainPlay')item.big=true;
  if(el.id==='bigTotal')item.end=true;
  if(el.matches('.musicTabs button'))item.kind='music';
  return item;
}
function fields(el,kind){
  if(!el||el.hidden||el.tagName==='SVG'||el.matches('.dropdown')&&!el.matches('.always')&&innerWidth>=960||el.tagName==='DIALOG'||el.id==='notice'||el.classList.contains('musicIndicator'))return [];
  if(!el.textContent&&!el.children.length&&!el.matches('.channelAuthor')&&['DIV','SMALL','I'].includes(el.tagName))return [];
  if(el.tagName==='LABEL'&&el.querySelector('input'))return [describe(el.querySelector('input'))];
  if(el.matches('button,input,select,textarea,canvas,.cover,.listeningIcon')||!el.children.length)return [describe(el,kind)];
  return el.children.flatMap(c=>fields(c,kind));
}
function rows(el,out=[]){
  if(el.matches('.dropdown')&&!el.matches('.always')&&innerWidth>=960)return out;
  if(el.hidden||el.tagName==='DIALOG'||el.id==='notice')return out;
  const add=(type,cells)=>{if(cells.length)out.push({type,cells});};
  if(el.matches('.libraryBlank')){
    const cells=el.children.map(child=>describe(child));
    if(view==='detail'){
      Object.assign(cells.at(-2),{strong:false,muted:true,size:Math.round(12*palette().scale)});
      Object.assign(cells.at(-1),{queueButton:true,channelButton:true});
      add('channelBlank',cells);
    }else add('libraryBlank',cells);
  }
  else if(el.matches('.musicResults'))add('musicResults',fields(el));
  else if(el.matches('.musicQueueHeader')){
    const cells=fields(el);
    cells[0].size=Math.round(13*palette().scale);
    for(const item of cells.slice(1))item.queueButton=true;
    add('musicQueueHeader',cells);
  }
  else if(el.matches('.musicActions'))add('musicActions',fields(el));
  else if(el.matches('.fitControls')){
    // 原生复选框和摘要的点击区自带上下留白。统一扣除后，首条结果不会被下推，见 G21。
    const cells=fields(el);
    if(!cells.length)return out;
    const group=el.matches('.fitStepper')?'stepper':el.matches('.fitSummary')?'summary':cells[0].kind;
    if(group==='summary')for(const cell of cells)cell.muted=true;
    if(group==='range')cells[0].liveRange=true;
    if(cells.at(-1).action==='fitClear')cells.at(-1).queueButton=true;
    // At 100%: header y20, stepper y56, slider centre y102, toggle y130,
    // summary y158. Keep the scrolling results below all five controls.
    const gap={stepper:8,range:4,check:4,summary:6}[group]??12;
    out.push({type:'fitControls',cells,group,gap});
  }
  else if(el.matches('.statLine'))add('single',[describe(el)]);
  else if(el.matches('.resumeStrip')){
    const cells=fields(el);
    const arrows=cells[0].action==='resumePrev';
    const hint=cells.some(c=>c.cardSection==='cover'&&c.lines.length>2);
    const height=Math.max(79,...cells.filter(c=>c.cardSection==='cover').map(c=>c.lines[1].rect[1]+c.lines[1].rect[3]+13))+(hint?Math.round(palette().scale*32)+10:0);
    const cards=(cells.length-(arrows?2:0))/3;
    // Identical logical rectangles keep native buttons independently focusable.
    const width=cards*288-18;
    const start=arrows?32:0;
    cells.forEach((cell,i)=>{
      const k=i-(arrows?1:0),x=start+Math.floor(k/3)*288;
      cell.deckRect=cell.cardSection==='cover'?[x,0,270,height]:
        cell.cardSection==='time'?[x,height,108,44]:cell.cardSection==='rewind'?[x+108,height,162,44]:
        [i===0?0:width+36,Math.floor((height+16)/2),28,28];
    });
    out.push({type:'resumeDeck',cells,height:height+44});
  }else if(el.matches('.emptyLibrary.localEmpty')){
    const cells=el.children.map(child=>describe(child));
    const [,title,help,button,formats]=cells;
    button.text='+  '+button.text;
    formats.size=Math.round(10*palette().scale);
    // MusicLibraryView 的唱片下方和导入按钮上方各有一层额外留白。
    out.push({type:'vinyl',cells,heights:[150,title.size+5,help.size+4,button.size+23,formats.size+2],gaps:[24,12,24,12,0]});
  }
  else if(el.matches('.genreGrid,.categoryTabs,.siteSearch') || el.matches('.siteChoices') && el.querySelector('.exploreCard')){
    add(el.matches('.categoryTabs')?'chips':el.matches('.siteSearch')?'siteSearch':el.matches('.genreGrid')?'genreGrid':'genres',fields(el));
  }else if(el.matches('.summary') && el.parentNode===content && view==='detail'){
    const cells=fields(el);
    cells[0].radius=18;
    cells[0].channelCover=true;
    // The channel pin shows selection in the glyph. Reserve the full
    // pressed background for rows selected in batch mode.
    if(cells[4]?.action==='removeRoute')cells[4].picked=false;
    cells[1].selectable=true;
    cells[3].queueButton=cells[3].channelButton=true;
    cells[3].text=(cells[3].action==='subscribed'?'✓  ':'+  ')+cells[3].text;
    cells[1].wrap=cells[2].wrap=true;
    cells[1].size=Math.round(26*palette().scale);
    cells[2].size=Math.round(15*palette().scale);
    add('channel',cells);
  }else if(el.matches('.lyricLines')&&el.children.length){
    // Send immutable cue text once, then send just the active line. Only
    // native scrolling knows which buttons are in the viewport.
    const cues=el.children, active=cues.findIndex(c=>c.classList.contains('current'));
    const token=[el.key,state.prefs.fontScale,el.className].join('/');
    const picking=el.classList.contains('picking');
    const cells=!picking && lyricToken===token?null:cues.map(c=>describe(c));
    // Sheet replacement discards the native lyric viewport. The playback
    // clock may stay paused, so there may be no next tick to center the line.
    if(!lyricToken && !picking && active>=0)centerId=cues[active].key;
    if(!cells)for(const c of cues)bound.set(c.key,c);
    lyricToken=token;
    out.push({type:'lyrics',cells,active,token});
  }else if(el.matches('.stampGrid,.stampWeek'))add(el.matches('.stampWeek')?'stampWeek':'stampGrid',fields(el));
  else if(el.matches('.grid'))add('grid',fields(el));
  else if(el.matches('.biliTabs'))add('videoTabs',fields(el));
  else if(el.matches('.dropdown'))add('sectionMenu',fields(el));
  else if(el.matches('.row') && el.querySelector('.episodeHeading')){
    const cells=fields(el);
    add(cells.length===2?'channelHeading':'row',cells);
  }
  else if(el.matches('.row,.line,.group,.strip,.segments,.musicTabs,.actions,.pages'))add(
    el.matches('.line')?'line':el.matches('.musicTabs')?'tabs':el.matches('.group,.segments,.pages')?'center':'row',fields(el));
  else if(el.matches('button,select,label,input,textarea,canvas,.cover,h1,h2,h3,p,small,strong,span,summary')||!el.children.length){
    if(el.textContent||el.matches('button,input,textarea,select,.cover,canvas,label')){
      const cells=fields(el);
      // 连续曲目之间不留空，切换到访客提示时需恢复分组间距。
      if(el.matches('.cloudTip') && out.at(-1)?.cells?.[0]?.number)cells[0].topInset=6;
      add('single',cells);
    }
  }else for(const child of el.children)rows(child,out);
  return out;
}
// PlayerView uses a 440 pt sheet. The cover and lyrics occupy the same
// viewport. Both hosts measure wrapped text with their own native fonts.
function musicPlayerRows({toolbar,cover,tabs,title,transport,controls,box}){
  const out=[],scale=palette().scale;
  const height=Math.min(700,innerHeight-24),compact=height-38<610;
  // The regular stack needs 680 pt including both outer insets. SwiftUI
  // reserves a scroller on short sheets, while the header stays full width.
  const gutter=!compact && height<680?17:0;
  const side=compact?208:300,pad=compact?12:32,gap=compact?12:16;
  const bodyWidth=368-gutter,points=n=>Math.round(scale*n);
  function band(name,cells,height,after,slots){
    for(const [i,c] of cells.entries()){
      const [center,width]=slots[i];
      c.playerX=Math.round(220+center-width/2-(name==='header'?0:gutter/2));
      c.playerWidth=width;
    }
    out.push({type:'playerBand',name,cells,height,after});
  }
  const header=fields(toolbar);
  band('header',header,26,pad,[[-193,34],[0,244],...header.slice(2).map((_,i)=>[191-34*(header.length-3-i),34])]);
  const lyrics=box.querySelector('.lyricsPane');
  if(lyrics){
    const list=lyrics.querySelector('.lyricLines');
    const tools=lyrics.children.filter(e=>e.matches('.group')&&!e.hidden).flatMap(e=>fields(e));
    const picking=list?.classList.contains('picking');
    const buttons=list&&!picking?tools.filter(c=>c.action!=='importLrc'):tools;
    for(const c of buttons)c.size=points(12);
    if(buttons.length===1 && list)buttons[0].text='❝  '+buttons[0].text;
    const actionWidth=list && locale<2?64:156;
    const slots=buttons.length===3?[[-119,130],[0,90],[119,130]]:
      buttons.length===2?[[-74,148],[74,148]]:[[bodyWidth/2-actionWidth/2,actionWidth]];
    band('lyricTools',buttons,40,0,slots);
    if(list){
      rows(list,out);
      Object.assign(out.at(-1),{height:side-40,after:10,playerWidth:bodyWidth,playerX:36});
    }else{
      const empty=lyrics.children.filter(el=>!el.matches('.group')).flatMap(el=>fields(el));
      band('lyricPlaceholder',empty,side-40,10,[[0,bodyWidth]]);
    }
  }else{
    const art=describe(cover),size=Math.round(side*.8);
    art.radius=18;art.waveWidth=bodyWidth;art.waveHeight=side;
    band('art',[art],side,10,[[0,size]]);
  }
  const pages=fields(tabs);
  const tabWidth=Math.min(Math.floor(bodyWidth/2),points(locale<2?47:90));
  band('musicTabs',pages,24,gap,[[-tabWidth/2,tabWidth],[tabWidth/2,tabWidth]]);
  const song=describe(title.firstChild),artist=describe(title.lastChild);
  song.size=points(15);
  song.centered=song.wrap=true;
  artist.size=points(12);
  band('song',[song],song.size+3,6,[[0,bodyWidth]]);
  band('artist',[artist],artist.size+4,gap-2,[[0,bodyWidth]]);
  const seek=describe($('#expandedSeek'));
  seek.expanded=true;
  band('seek',[seek],20,2,[[0,bodyWidth]]);
  const time=[describe($('#bigTime')),describe($('#bigTotal'))];
  for(const c of time)c.size=points(10);
  time[0].align='left';time[1].align='right';
  band('time',time,time[0].size+3,gap+3,[[40-bodyWidth/2,80],[bodyWidth/2-40,80]]);
  const transportItems=fields(transport);
  for(const item of transportItems)if(!item.big)item.strokes=item.strokes.map(path=>path.map((v,i)=>i%2?v:12+(v-12)*1.54));
  band('transport',transportItems,60,gap+4,[[-76,44],[0,60],[76,44]]);
  const actions=fields(controls);
  actions[3].strokes=[[3,7,12,7],[3,11,12,11],[3,15,10,15],[16,18,16,5,21,4,21,7,16,8],circlePath(13,18,2.5)];
  actions[1].size=points(12);
  actions[1].transportMode=true;
  // Reserve the longest mode in each translation so the surrounding buttons
  // remain stationary when cycling order, loop and shuffle.
  const modeWidth=Math.min(bodyWidth-146,points(locale<2?48:locales[locale]==='en'?128:160));
  band('actions',actions,44,0,[[-modeWidth/2-62,38],[-31,modeWidth],[modeWidth/2+3,44],[modeWidth/2+59,44]]);
  return out;
}
function renderNative(){
  if(!state)return;
  if(activeLogin?.provider && (!state.consent || !siteEnabled(activeLogin.provider))){
    activeLogin.cancel();
    if(sheet.open)sheet.close();
  }
  if(markSource?.entry!==current)markSource=undefined;
  if(scrubSource?.entry!==current || sheet.open || $('#playerWindow'))scrubSource=undefined;
  bound=new Map();
  const panel=privacy.open?privacy:sheet.open?sheet:$('#playerWindow');
  const p=panel?.id||'';
  const main=$('main'),aside=$('aside'),foot=$('footer');
  const page=panel||content;
  activePager=panel?.querySelector('.player')?.pages||(!panel&&content.pages);
  if(!activePager?.body?.isConnected)activePager=null;
  const gate=panel===privacy;
  const body=gate?rows($('#consentCopy')):panel?.musicLayout?musicPlayerRows(panel.musicLayout):panel?panel.children.flatMap(c=>rows(c)):rows(content);
  if(gate){
    for(const row of body)row.cells[0].selectable=true;
    for(const cell of fields($('#permission')))body.push({type:'single',cells:[cell]});
  }
  if(!body.some(row=>row.type==='lyrics'))lyricToken='';
  const notice=$('#notice');
  if(!gate && !notice.hidden)body.unshift({type:'single',cells:[describe(notice)]});
  const frame={...palette(),windowLabels:windowLabels(),
    fitSheet:!!panel?.classList.contains('fitSheet'),
    pinnedPlaylist:!panel&&content.dataset.page==='pinnedPlaylist',
    creatorDestination:!panel&&content.dataset.page==='creatorDestination',
    musicDestination:!panel&&content.dataset.page==='musicDestination',
    videoResults:!panel&&content.dataset.page==='bilibili'&&!!sitePages.bilibili.scope,
    musicHome:!panel&&!!content.querySelector('.genreToggle'),
    musicMine:!panel&&content.dataset.page==='music'&&musicTab==='mine',
    musicResults:!panel&&!!content.querySelector('.musicResults'),
    stats:!panel&&content.dataset.page==='stats',
    manualQueue:!!(panel||content).querySelector('.manualRows'),
    notePicker:!!panel?.querySelector('.noteChoice'),
    roomyList:!panel&&['inbox','favorites','downloads','recent','notes'].includes(content.dataset.page),
    volumeSheet:!!panel?.classList.contains('volumeSheet'),
    replaySheet:!!panel?.classList.contains('replaySheet'),
    categoryEditor:!!panel?.classList.contains('categoryEditor'),
    marksSheet:!!panel?.classList.contains('marksSheet'),
    stationEditor:!!panel?.classList.contains("stationEditor"),
    trackLists:!!panel?.classList.contains('trackLists'),posterSheet:!!panel?.classList.contains('posterSheet'),widget:widgetSnapshot(),music:!panel&&content.dataset.page==='music',video:!panel&&content.dataset.page==='bilibili',title:document.title||'Reverb',modal:p,queue:!!panel?.classList.contains('queueSheet'),
    page:[tab,view,content.dataset.page,section,section==='music'?musicTab:'',panel?.id,view==='player'?playerTab:''].join('/'),
    pager:activePager?activePager.pages.indexOf(activePager.selected):-1,playing:!!audio&&!audio.paused,
    header:panel?[]:[fields($('#heading')),fields($('nav'),'segment'),
      fields($('#tools')).filter(c=>innerWidth>=960||c.action!=='shelf').sort((a,b)=>Number(b.action==='settings')-Number(a.action==='settings'))],
    side:panel||innerWidth<960?[]:fields(aside,'side'),search:panel||$('form').hidden?[]:[$('#query'),$('#add'),...($('#query').value||content.querySelector('.history')?[$('#clearDiscover')]:[])].map(c=>describe(c)),
    footer:panel||foot.hidden?[]:['#seek','#artwork','.track','#back','#play','#next','#lineup','#dismiss'].map(q=>describe($(q))),
    body,center:centerId,restore:page.restore??(!panel?main.restore:undefined)};
  if(frame.manualQueue && panel){
    const header=body.find(row=>row.cells.some(c=>c.action==='done'));
    if(header)header.type='manualHeader';
  }
  if(frame.replaySheet){
    for(const {cells} of body){
      const c=cells[0];
      if(cells.at(-1).action==='close'){
        c.size=Math.round(13*frame.scale);
        cells.at(-1).queueButton=true;
      }else if(c.action==='startNotes'){
        c.queueButton=true;
        c.primary=false;
      }else if(frame.notePicker && c.kind==='label'){
        c.centered=true;
        c.size=Math.round(12*frame.scale);
      }
    }
  }
  if(gate){
    // A first-run page has no underlying navigation or dismissible sheet.
    frame.modal='';
    frame.paper=frame.panel;
    frame.link=frame.paper==='#ffffff'?'#0066cc':'#64b5ff';
    frame.header=[[],[],[]];
    const error=$('#storageError').hidden?notice:$('#storageError');
    const decline=describe($('#decline')),agree=describe($('#agree'));
    decline.queueButton=agree.queueButton=true;
    frame.consentGate={title:describe(privacy.querySelector('h2')),language:describe(privacy.querySelector('select')),
      policy:describe($('#readPolicy')),decline,agree,error:error.hidden?null:describe(error)};
  }
  if(!panel){
    let list='';
    for(const [id,el] of bound){
      if(!el.reading)continue;
      list=el.reading.list;
      if(list===activeReading || !libraryReading.has(list))break;
      if(el.reading.key===libraryReading.get(list)){
        frame.readingTarget=id;
        break;
      }
    }
    if(list && list!==activeReading && !frame.readingTarget && libraryReading.has(list)){
      // The old item may have been removed or the account may have changed.
      libraryReading.delete(list);
      frame.restore=0;
    }
    activeReading=list;
  }
  // Hosts paint one continuous segmented control. Only its ends are rounded.
  function segment(cell,index,group){
    if(cell.kind!=='segment')return;
    if(!cell.header)cell.panelTab=true;
    cell.firstTab=index===0;
    cell.lastTab=index===group.length-1;
    cell.tabDivider=!!group[index+1] && !cell.selected && !group[index+1].selected;
  }
  frame.header[1]?.forEach(segment);
  for(const row of body)if(row.type==='videoTabs'||row.name==='musicTabs')row.cells.forEach(segment);
  // Native modal windows own typing until submission. Keep the command's
  // unique key so a late reply cannot accept a replacement dialog.
  if(panel===sheet && sheet.prompt){
    const {confirm,title,message,field}=sheet.prompt;
    frame.prompt={id:confirm.key,title,ok:confirm.textContent,cancel:t('cancel'),message,
      value:field?.value,limit:field?.maxLength};
  }
  if(panel===sheet && panel.classList.contains('loginSheet')){
    const sms=!!panel.querySelector('.smsLogin');
    frame.login=sms?'sms':panel.querySelector('.qrLogin').dataset.provider;
    const cloud=frame.login==='netease';
    const hasQR=body.some(row=>row.cells[0].qr);
    const codeEntry=sms && body.some(row=>row.cells[0].secret);
    // BilibiliFollowSheet uses one stable frame for both modes. NetEase has no picker.
    frame.loginHeight=cloud?400:440;
    frame.codeEntry=codeEntry;
    frame.biliQR=hasQR && !cloud;
    frame.phoneEntry=sms && body.some(row=>row.cells[0].action==='smsNext');
    frame.loginInset=cloud?20:16;
    let contentStart=body.length;
    for(const [i,row] of body.entries()){
      const c=row.cells[0],picker=c.kind==='segment';
      if(picker)row.cells.forEach(segment);
      const heading=row.cells.some(v=>v.action==='close'||v.action==='cancel');
      if(heading && cloud){
        c.cloudTitle=c.wrap=true;
        row.cells.at(-1).queueButton=true;
      }
      // On a white sheet the surrounding whitespace is also part of the
      // quiet zone. On dark sheets keep all four modules inside the image.
      if(c.qr && frame.panel==='#ffffff')c.qrInset=cloud?1:11;
      if(heading && !cloud){
        c.loginTitle=true;
        const close=row.cells.find(v=>v.action==='close'||v.action==='cancel');
        if(close.role==='symbol'){
          close.loginClose=true;
          close.strokes=[[8,8,16,16],[16,8,8,16]];
        }
      }
      if(heading||picker)contentStart=i+1;
      row.loginContent=i>=contentStart;
      if(sms && row.cells.some(v=>v.sms && !v.secret))row.phone=true;
      row.loginHeight=c.qr?240:heading&&!cloud?20:picker?24:heading?24:row.type==='single'&&c.kind==='label'?16:28;
      row.loginGap=i===body.length-1?0:heading&&!cloud?6:heading||picker?12:cloud?16:sms?14:10;
      // Match the visible spacing of the segmented picker, mixed-size labels
      // and native controls. The SMS phone-entry view has a separate layout.
      if(picker && codeEntry)row.loginGap=9;
      if(picker && hasQR)row.loginGap=11;
      if(frame.biliQR && row.loginContent){
        if(row.loginGap)row.loginGap=c.qr?13:11;
        if(c.action==='qrRefresh'){
          c.queueButton=true;
          c.primary=false;
          row.loginHeight=24;
        }
      }
      if(hasQR && cloud){
        if(heading)row.loginGap=15;
        if(c.qr)row.loginGap=13;
        if(c.scanHint && row.loginGap)row.loginGap=14;
      }
      if(codeEntry && row.loginContent){
        if(row.loginGap)row.loginGap=c.kind==='label' && !c.strong?11:12;
        if(c.secret)row.loginHeight=26;
        if(c.action==='smsResend'){
          c.queueButton=true;
          row.loginHeight=24;
        }
      }
      if(frame.phoneEntry && row.loginContent){
        if(i===contentStart)row.loginGap=12;
        if(row.phone){row.loginHeight=26;row.loginGap=13;}
        if(c.action==='smsNext')row.loginHeight=24;
      }
    }
  }
  frame.pagerCount=activePager?.pages.length||0;
  if(!panel && content.dataset.page==='radio'){
    const search=body.findIndex(row=>row.type==='siteSearch');
    if(search>=0){
      frame.radioSearch=body.splice(search,1)[0].cells;
      frame.searchFill=frame.panel;
      // Inset List keeps one 52-point slot per station. The first section
      // starts flush with the toolbar and has extra space below its header.
      frame.paper=frame.panel;
      for(const [i,row] of body.entries()){
        const [first,action]=row.cells;
        if(first?.stationEpisode){
          row.type='station';
          row.height=Math.max(52,first.size*2+24);
          action.stationAction=true;
        }else if(first?.sectionHeading){
          row.type='stationHeading';
          row.height=i?48:38;
          row.headingOffset=i?20:0;
        }
      }
    }
  }
  if(frame.stationEditor){
    for(const row of body){
      const cells=row.cells;
      if(cells.at(-1)?.action==='save'){
        row.type='stationButtons';
        row.cells=cells.slice(-2);
        for(const button of row.cells){button.queueButton=true;button.primary=false;}
      }else if(cells[0]?.centered)row.type='stationTitle';
      else if(cells.length===2){
        row.type='stationField';
        for(const field of cells)field.stationField=true;
      }else if(cells[0]){
        cells[0].stationError=cells[0].text!==t('stationChecking');
        cells[0].wrap=true;
      }
    }
  }
  if(frame.video)frame.searchFill=frame.paper;
  if(frame.search.length)frame.searchFill=frame.panel;
  centerId=focusId=0;
  delete page.restore;if(!panel)delete main.restore;
  const text=JSON.stringify(frame);
  if(text!==lastFrame){lastFrame=text;send({op:'frame',id:0,data:text});}
}
async function fetchCover(el){
  const art=el.matches('.cover')?el:el.querySelector('.cover');
  if(!art?.pendingArtwork)return;
  art.pendingArtwork=false;
  for(const url of art.sources){
    if(!el.isConnected||!state.consent||!state.prefs.art)return;
    try{if(await call('cover',url)){art.dataset.art=url;invalidate();return;}}catch{}
  }
}
function receive({id,value,progress,control,preference,viewport,mounted}){
  if(mounted){
    for(const [key,kind] of mounted){const el=bound.get(key);if(el)el.dataset.native=kind;}
    return;
  }
  if(viewport){
    const resizeDeck=innerWidth!==viewport.width;
    innerWidth=viewport.width;innerHeight=viewport.height;systemDark=viewport.dark;
    reducedMotion.matches=viewport.reduced;listeners.get('resize')?.();if(resizeDeck)content.querySelector('.resumeStrip')?.resize();invalidate();return;
  }
  if(preference)return preferenceEvent(preference);
  if(!control){
    const req=pending.get(id);
    if(progress!==undefined){req?.onProgress?.(progress);return;}
    if(req){pending.delete(id);value===null?req.reject(Error('network')):req.resolve(value);}
    return;
  }
  const {event,value:v,revision}=control,el=bound.get(control.id);
  if(document.body.inert)return;
  if(event==='prompt'){
    if(!sheet.open || !sheet.prompt || control.id!==sheet.prompt.confirm.key)return;
    if(typeof v!=='string'){
      const cancel=sheet.prompt.onCancel;
      sheet.close();
      return cancel?.();
    }
    const {field,confirm}=sheet.prompt;
    if(field){
      if(!v.trim() || v.length>field.maxLength)return sheet.close();
      field.value=v;
    }
    return confirm.click();
  }
  if(event==='widget')return widgetAction(v);
  if(event==='scroll'){
    const target=privacy.open?privacy:sheet.open?sheet:$('#playerWindow')||$('main');
    if(control.id && !el)return; // delayed scroll from a previous page
    if(target===$('main') && activeReading){
      if(v===0)libraryReading.delete(activeReading);
      else if(el?.reading?.list===activeReading)libraryReading.set(activeReading,el.reading.key);
    }
    target.top=v;
    if(sheet.open && $('.queueRows'))$('.queueRows').top=v;
    return;
  }
  if(event==='escape'){
    if(sheet.open)sheet.close();else if(view==='player')closePlayer();else document.onkeydown({key:'Escape',target:document.body});return;
  }
  if(event==='shortcut')return document.onkeydown({key:v,code:v===' '?'Space':'',ctrlKey:v!==' ',target:document.body,preventDefault(){}});
  if(event==='page'&&activePager?.body.isConnected){
    const {pages,selected,move}=activePager;
    const next=pages[pages.indexOf(selected)+v];
    if(next){activePager=null;move(next);}
    return;
  }
  if(!el?.isConnected||el.disabled)return;
  if(event==='scrubSeek' && el.id==='seek')return scrubSeek(v);
  if(event==='markedSeek')return markedSeek(v);
  if(event==='queueDrop')return el.queueDrop?.(v);
  if(event==='queueRemove')return el.queueRemove?.();
  if(event==='appeared')return el.onappear?.();
  if(event==='art')return fetchCover(el);
  if((event==='click'||event==='context') && el.id==='musicSource'){
    return itemMenu({currentTarget:el,preventDefault(){}},el.children.map((option,i)=>
      button((i===el.selectedIndex?'✓  ':'')+option.textContent,()=>{
        if(i===el.selectedIndex)return;
        el.selectedIndex=i;
        el.emit('change');
        $('#musicSource')?.focus();
      })));
  }
  if(event==='click'){
    if(el.type==='checkbox'){el.checked=!el.checked;el.emit('change');}
    else el.click();
  }
  if(event==='focus')el.emit('focus');
  if(event==='context'){
    for(let c=el;c;c=c.parentNode)if(c.oncontextmenu){c.emit('contextmenu',{nativeKey:el.key,point:v});break;}
  }
  if(event==='arrow'){
    const siblings=el.parentNode.children;
    const next=siblings[siblings.indexOf(el)+v];if(next?.tagName==='BUTTON'&&!next.disabled&&!next.hidden){
      const chip=next.closest('.categoryTabs');
      const action=next.dataset.action;
      next.click();
      const target=next.isConnected?next:chip?$('.categoryTabs .active'):$('.musicTabs .active')||$('aside .active');
      if(target&&target.dataset.action===action)target.focus();
    }
  }
  if(event==='input'||event==='enter'){
    el.revision=revision;
    if(el.value!==v){el.value=v;el.emit('input');}
    if(event==='enter'){const form=el.closest('form');if(form)form.emit('submit');else el.emit('keydown',{key:'Enter',ctrlKey:el.tagName==='TEXTAREA'});}
  }
  if(event==='choose'){
    if(el.tagName==='SELECT')el.selectedIndex=v;else el.value=v*(+el.step||1);
    el.emit('input');el.emit('change');
  }
}
require('node:readline').createInterface({input:process.stdin}).on('line',line=>receive(JSON.parse(line))).on('close',()=>process.exit(0));
