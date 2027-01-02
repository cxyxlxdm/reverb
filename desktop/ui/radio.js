'use strict';

const stationGroups={'':'stationNone',news:'stationNews',music:'music',talk:'stationTalk',retro:'stationRetro'};
function stationEntry(s,source) {
  const media=webUrl(s.url);
  return {media,live:true,title:String(s.name||'').trim()||(media?new URL(media).hostname:''),
    art:webUrl(s.logo),show:String(s.country||''),stationId:String(s.id||(source==='seed'?'seed:'+media:media)),
    group:Object.hasOwn(stationGroups,s.group)?s.group:'',
    stationSource:['seed','directory'].includes(source)?source:'manual'};
}
function addStation(entry) {
  if (findEntry(state.stations,entry)) return notice('stationExists');
  state.stations.unshift(entry);
  changed();
  notice('stationAdded');
}
function stationActions(entry) {
  return [command('edit',()=>stationEditor(entry)),command('delete',()=>confirmAction('stationRemove',()=>{
    state.stations=state.stations.filter(item=>item.media!==entry.media);
    changed();
  },t('stationConfirm').replace('%@',()=>entry.title)),'danger')];
}
function stationEditor(existing) {
  const name=node('input'),url=node('input'),logo=node('input'),status=node('p');
  name.value=existing?.title||'';
  name.placeholder=t('stationHint');
  url.value=existing?.media||'';
  logo.value=existing?.art||'';
  const group=picker(Object.entries(stationGroups).map(([k,v])=>[k,t(v)]),existing?.group||'',()=>{},'stationGroup');
  let revision=0;
  const saveButton=command('save',async()=>{
    if(saveButton.disabled || !state.consent || !state.prefs.radio)return;
    const media=webUrl(url.value),art=webUrl(logo.value);
    if(!media || (logo.value.trim()&&!art))return status.textContent=t('stationUrl');
    if(state.stations.some(s=>s!==existing&&s.media===media))return status.textContent=t('stationDuplicate');
    let fallback='';
    if(media!==existing?.media){
      const token=++revision;
      saveButton.disabled=true;
      status.textContent=t('stationChecking');
      let head;
      try {head=JSON.parse(await call('stationHead',media));} catch {}
      if(token!==revision || !sheet.open || !url.isConnected || !state.prefs.radio)return;
      saveButton.disabled=false;
      const type=head?.type?.toLowerCase()||'';
      if(!head || !(head.icy || type.startsWith('audio/') || ['application/ogg','application/vnd.apple.mpegurl','application/x-mpegurl'].includes(type) ||
        new URL(media).pathname.toLowerCase().endsWith('.m3u8')))return status.textContent=t('stationFailed');
      fallback=head.name?.trim();
    }
    const edited=stationEntry({url:media,name:name.value.trim()||fallback,logo:art,group:group.value,
      id:existing?.stationId||'local:'+crypto.randomUUID(),country:existing?.show},existing?.stationSource);
    if(!existing)return addStation(edited);
    state.stations=state.stations.map(s=>s===existing?edited:s);
    changed();
  },'primary');
  const update=()=>{revision++;status.textContent='';saveButton.disabled=!url.value.trim();};
  const fields=[[name,'name'],[url,'stream'],[logo,'stationLogo'],[group,'stationGroup']];
  for(const [field,key] of fields){
    label(field,key);
    if(field!==group){
      field.oninput=update;
      field.onkeydown=e=>{if(e.key==='Enter'&&!e.isComposing)saveButton.click();};
    }
  }
  update();
  modal(existing?'stationEdit':'stationAdd',...fields.map(([field,key])=>row(node('span',t(key)),field)),
    status,row(node('span'),command('cancel',()=>sheet.close()),saveButton));
  sheet.classList.add('stationEditor');
  sheet.firstChild.lastChild.hidden=true;
  name.focus();
}

// Only keep reading state in this process. A late reply must not replace a new query.
const radioPage={term:'',region:'',hot:null,results:null};
async function stationDirectory(term,region) {
  const query=new URLSearchParams({limit:term?'20':'30',order:'clickcount',reverse:'true',hidebroken:'true'});
  if(term)query.set('name',term);
  else query.set('countrycode',region.toUpperCase());
  for(const host of ['de1','de2']){
    if(!state.consent||!state.prefs.radio)break;
    try{
      const data=await fetchData('https://'+host+'.api.radio-browser.info/json/stations/search?'+query);
      return unique(data.filter(s=>s?.name?.trim() && s.lastcheckok!==0).map(s=>stationEntry({
        url:webUrl(s.url_resolved)||s.url,name:s.name,country:s.countrycode||s.country,logo:s.favicon,
        id:s.stationuuid?'rb:'+s.stationuuid:''},'directory')),'media');
    }catch{}
  }
  throw Error();
}
function stationRow(entry,mine) {
  const play=()=>{
    const live={...entry,show:t('live')};
    select(live,[live]);
  };
  const item=button('',play,'episode stationEpisode');
  readingRow(item,'radio',(mine?'mine:':entry.stationSource+':')+entry.media);
  item.dataset.media=entry.media;
  item.classList.toggle('current',current?.media===entry.media);
  const source=entry.stationSource==='seed'?'stationSeed':entry.stationSource==='directory'?'directory':'manual';
  const subtitle=[entry.group&&t(stationGroups[entry.group]),t(source),entry.show].filter(Boolean).join(' · ');
  item.append(glyph('play'),artwork(entry),node('strong',entry.title),node('small',subtitle));
  const line=row(item);
  line.classList.add('line');
  if(mine){
    item.classList.add('myStation');
    line.oncontextmenu=event=>itemMenu(event,stationActions(entry));
    line.append(action('play','play',play));
  }else{
    const saved=!!findEntry(state.stations,entry);
    const button=action(saved?'stationExists':'stationAdd',saved?'check':'plus',()=>addStation(entry),!saved);
    button.classList.add('stationCopy');
    button.disabled=saved;
    line.append(button);
  }
  return line;
}
function radio() {
  const page=radioPage,region=catalogRegion();
  if(page.region!==region){page.region=region;page.hot=null;}
  $('#tools').append(action('cast','cast',()=>castPanel()),action('stationAdd','plus',()=>stationEditor()));
  const box=node('div');
  const submit=term=>{if(term)load('results',term);};
  const search=searchInput('searchRadio',submit);
  search.id='radioSearch';
  label(search,'searchRadio');
  search.value=page.term;
  const find=action('searchRadio','search',()=>submit(search.value.trim()));
  find.classList.add('submitQuery');
  const clear=action('erase','close',()=>{search.value='';search.oninput();search.focus();});
  clear.hidden=!page.term;
  const bar=row(find,search,clear);
  bar.classList.add('siteSearch');
  search.oninput=()=>{
    page.term=search.value;
    clear.hidden=!page.term;
    // A submitted result remains visible while the next name is being typed.
    // Clearing the field, or abandoning a pending request, restores the directory.
    const draft=page.term.trim();
    if(page.results && (!draft || page.results.pending && page.results.term!==draft)){
      page.results=null;
      render();
    }
  };
  function load(key,term='') {
    const request=page[key]={term,pending:true};
    render();
    stationDirectory(term,region).then(items=>{request.items=items;},()=>{request.error=true;}).finally(()=>{
      request.pending=false;
      if(page[key]===request)page.render?.();
    });
  }
  function render() {
    if(!box.isConnected)return;
    const results=page.results,part=results||page.hot;
    box.replaceChildren();
    if(part)box.append(node('h3',t(results?'stationResults':'popular'),'queueHeading'));
    if(!part)box.append(row(node('p',t('onlineCatalog')),command('popular',()=>load('hot'))));
    else if(part.pending)box.append(node('p',t(results?'stationSearching':'stationLoading')));
    else if(part.error)box.append(row(node('p',t('stationOffline')),command('retryLyrics',()=>load(results?'results':'hot',part.term))));
    else if(!part.items.length)box.append(node('p',t(results?'stationMissing':'stationNoHot')));
    else box.append(...part.items.map(e=>stationRow(e,false)));
    if(!results && catalog.stations.length)box.append(node('h3',t('station'),'queueHeading'),
      ...catalog.stations.map(s=>stationRow(stationEntry(s,'seed'),false)));
  }
  content.append(bar,node('h3',t('stations'),'queueHeading'));
  if(state.stations.length)content.append(...state.stations.map(e=>stationRow(e,true)));
  else content.append(node('p',t('stationEmpty')));
  content.append(box);
  page.render=render;
  if(!page.hot && state.prefs.onlineCatalog)load('hot');
  else render();
}
