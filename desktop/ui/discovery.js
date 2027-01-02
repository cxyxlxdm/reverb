'use strict';

function normalizedSearches(list){
  const terms=new Set();
  for(const raw of list){
    if(typeof raw!=='string')continue;
    const term=Array.from(raw.trim()).slice(0,100).join('');
    if(term)terms.add(term);
    if(terms.size===20)break;
  }
  return [...terms];
}
function searchHistory() {
  const field=$('#query');
  if (field.value || !state.searches.length || view!=='discover') return;
  generation++;
  const list=node('div','','history');
  const clear=command('erase',()=>confirmAction('clearSearch',()=>{
    state.searches=[];
    save();
    discover('');
  },t('irreversible'),t('clearSearchPrompt')));
  list.append(row(node('h2',t('searchHistory'),'episodeHeading'),clear));
  for(const text of state.searches){
    const again=button('',()=>{field.value=text;$('form').requestSubmit();},'episode searchAgain');
    again.append(glyph('clock'),node('strong',text));
    const remove=action('delete','close',()=>{
      state.searches=state.searches.filter(s=>s!==text);
      save();
      if(state.searches.length)searchHistory();
      else discover('');
    });
    const line=row(again,remove);
    line.classList.add('line');
    list.append(line);
  }
  content.replaceChildren(list);
  $('main').scrollTop=0;
}
// The desktop consent screen names Apple for catalog searches. Ask before sending a query to another provider.
function discoveryVideos(term,append){
  let page=1;
  const button=command('includeVideos',async()=>{
    if(button.disabled || !state.prefs.onlineCatalog || !siteEnabled('bilibili'))return;
    button.disabled=true;
    button.textContent=t('loading');
    const valid=()=>button.isConnected&&query===term&&state.prefs.onlineCatalog&&siteEnabled('bilibili');
    try{
      const {data}=await platformRequest('videos',{keyword:term,search_type:'video',page:String(page),page_size:'20'});
      if(!valid())return;
      if(!data || data.v_voucher || !Array.isArray(data.result))throw Error();
      const items=parseVideos(data.result);
      button.hidden=!items.length || page>=Number(data.numPages);
      if(page===1&&!items.length)notice('noMatch');
      page++;
      button.textContent=t('moreVideos');
      append(items);
    }catch{
      if(valid())button.textContent=t(page>1?'retryLyrics':'includeVideos');
      if(valid())notice('network');
    }finally{button.disabled=false;}
  });
  return group(button);
}
function discoverGenres() {
  const saved=state.prefs.categoryOrder;
  const ordered=[...new Set([...(Array.isArray(saved)?saved:[]),...genres])];
  return ordered.filter(id=>genres.includes(id)&&(state.prefs.onlineCatalog||genres.indexOf(id)<6));
}
function categoryButton(choices) {
  const menu=button(t(genre),event=>itemMenu(event,[
    ...choices.map(id=>button((id===genre?'✓  ':'')+t(id),()=>{
      if(genre===id)return;
      genre=id;
      discover('');
    })),
    command('categorySort',()=>sortCategories(choices))
  ]),'categoryMenu');
  menu.dataset.action='category';
  menu.setAttribute('aria-label',t('category')+' · '+t(genre));
  return menu;
}
function sortCategories(choices){
  const order=choices.slice(),rows=node('div');
  function draw(){
    rows.replaceChildren();
    const controls=[];
    function move(from,to){
      if(from<0 || to<0 || to>=order.length || from===to)return;
      order.splice(to,0,order.splice(from,1)[0]);
      draw();
      rows.querySelectorAll('.categoryItem')[to].focus();
    }
    order.forEach((id,index)=>{
      const name=button(t(id),()=>{},'categoryItem');
      name.queueDrop=key=>move(controls.findIndex(c=>c.key===key),index);
      controls.push(name);
      const up=action('moveUp','up',()=>move(index,index-1));
      const down=action('moveDown','down',()=>move(index,index+1));
      up.disabled=!index;
      down.disabled=index===order.length-1;
      const line=row(name,up,down);
      line.classList.add('line');
      rows.append(line);
    });
  }
  draw();
  const done=command('done',()=>{
    // Reorder visible slots only. Keep online-only categories in their saved positions.
    let next=0;
    const previous=Array.isArray(state.prefs.categoryOrder)?state.prefs.categoryOrder:[];
    state.prefs.categoryOrder=[...new Set([...previous,...genres])].filter(id=>genres.includes(id))
      .map(id=>choices.includes(id)?order[next++]:id);
    changed();
  },'primary');
  modal('categoryOrder',node('small',t('categoryHint')),rows,row(node('span'),command('cancel',()=>sheet.close()),done));
  sheet.classList.add('categoryEditor');
  sheet.firstChild.lastChild.hidden=true;
}

// Read only already-saved, time-aligned material. Never request a feed, image or transcript for a preview.
function permitsResumeHint(entry) {
  if(!entry.source || !entry.media || entry.live || entry.local || entry.online || entry.guide || siteTrack(entry))return false;
  return [entry.source,entry.media,entry.transcript,entry.chapters].filter(Boolean).every(raw=>{
    const url=webUrl(raw);
    return url && !/private/i.test(url) &&
      ![...new URL(url).searchParams.keys()].some(k=>/key|auth|token|signature|password|secret/i.test(k));
  });
}
function previousSentence(raw,at){
  let buffer='',previous=0,last='';
  for(const cue of parseCues(raw)){
    if(!(cue.at>=previous && cue.end>cue.at) || typeof cue.text!=='string')return '';
    previous=cue.at;
    if(cue.end>at)break;
    if(cue.end<at-60)continue;
    const text=cue.text.trim();
    buffer+=(buffer&&/^[\x00-\x7f]/.test(text)?' ':'')+text;
    const parts=buffer.split(/(?<=[。！？.!?])/u);
    buffer=/[。！？.!?]$/u.test(buffer)?'':parts.pop();
    for(const part of parts){
      const s=part.trim();
      if(s.length>1)last=s.length<=160?s:'';
    }
    if(buffer.length>160)buffer='';
  }
  return last;
}
async function resumeHint(entry,card) {
  const valid=()=>card.isConnected && state.consent && state.prefs.resumePreview!==false &&
    !(current?.media===entry.media && audio?.playing);
  if(!valid() || !permitsResumeHint(entry))return;
  const latest=state.feeds.find(f=>f.source===entry.source)?.episodes?.find(e=>e.media===entry.media);
  if(latest && ['guid','date','duration'].some(key=>latest[key]&&entry[key]&&latest[key]!==entry[key]))return;
  for(const kind of ['transcript','chapters']){
    try{
      const raw=await readingFile('load',readingKey(entry,kind));
      if(!valid())return;
      if(!raw)continue;
      const line=kind==='transcript'?previousSentence(raw,entry.position):
        cueRecords(raw).filter(c=>c.at<=entry.position).at(-1)?.text;
      if(!line)continue;
      card.append(node('small',kind==='transcript'?'“'+line+'”':line,'previewLine'));
      return;
    }catch{}
  }
}
function continueListening(){
  const pending=state.history.filter(e=>!e.live&&e.position>=10&&e.total>0&&e.position<=e.total*.95&&!state.played.includes(e.media))
    .sort((a,b)=>b.updated-a.updated).slice(0,15);
  if(!pending.length){
    if(!state.feeds.length&&!state.history.length){
      const intro=button('',()=>select({...guide,title:t('guide')}),'guide');
      intro.append(glyph('play'),node('strong',t('guide')),node('small',t('guideLength')));
      content.append(intro);
    }
    return;
  }
  const strip=node('div','','resumeStrip'),header=row(node('h2',t('continue'),'episodeHeading'));
  const preview=state.prefs.resumePreview!==false;
  const toggle=action(preview?'resumeHintOff':'resumeHintOn',preview?'quote':'eyeOff',()=>{
    state.prefs.resumePreview=!preview;
    save();
    discover('');
  });
  toggle.classList.add('previewToggle');
  header.append(toggle);
  content.append(header,strip);
  function show(start){
    const count=Math.max(1,Math.floor((Math.min(innerWidth-64,1080)-56+18)/288));
    const end=Math.max(0,pending.length-count);
    start=Math.max(0,Math.min(end,start));
    const left=action('resumePrev','left',()=>show(start-1));
    const right=action('resumeNext','right',()=>show(start+1));
    left.disabled=start===0;right.disabled=start===end;
    strip.replaceChildren();
    if(end)strip.append(left);
    for(const entry of pending.slice(start,start+count)){
      const play=skip=>select(entry,[entry],null,Math.max(0,entry.position-skip));
      const card=button('',()=>play(0),'resume');
      card.dataset.media=entry.media;
      card.ratio=entry.position/entry.total;
      card.append(artwork(entry),node('strong',entry.title),node('small',entry.show||''));
      card.oncontextmenu=event=>options(entry,event);
      if(preview)card.onappear=()=>resumeHint(entry,card);
      const clock=time(entry.position);
      const resume=button(clock,()=>play(0),'resumeTime');
      resume.setAttribute('aria-label',t('resumeAt').replace('%@',clock));
      const rewind=command('rewindTen',()=>play(10),'resumeRewind');
      strip.append(card,resume,rewind);
    }
    if(end)strip.append(right);
    const pages=Array.from({length:end+1},(_,i)=>String(i));
    if(end)pager(content,strip,pages,String(start),id=>show(Number(id)));
    else content.pages=null;
    strip.resize=()=>show(start);
  }
  show(0);
}
