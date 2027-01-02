'use strict';

const siteCall=(cmd,provider,url='')=>call('website',JSON.stringify({cmd,provider,url}));
function siteEnabled(provider) {
  return !!state.consent && !!state.prefs[provider==='bilibili'?'bilibili':'music'];
}
const forgetAccount=name=>confirmAction('forgetLogin',async()=>{
    try {
      if (current?.provider===name) stop();
      await siteCall('forget',name);
      if(name==='bilibili')forgetVideoReading();
      sitePages[name]={};
      refreshView();
    } catch {notice('storage');}
  });
function accountStatus(name,onStatus) {
  const status=node('small'),forget=command('forgetLogin',()=>forgetAccount(name),'danger');
  const bili=name==='bilibili';
  const login=action(bili?'biliLink':'scanCode',bili?'person':'qr',()=>signIn(name));
  if (!bili) login.append(node('span',t('scanCode')));
  const manage=action('loginSaved','person',event=>{
    const actions=[];
    const nickname=sitePages[name]?.nickname;
    if (nickname || bili) {
      const identity=button(nickname || t('loginSaved'),()=>{});
      identity.disabled=true;
      actions.push(identity);
    }
    if (!bili) actions.push(command('cloudPlaylists',()=>{if(sheet.open)sheet.close();privateList('cloudPlaylists');}));
    itemMenu(event,[...actions,forget]);
  });
  const line=group(status,manage,login);
  line.classList.add('siteIdentity');
  manage.hidden=true;
  siteCall('saved',name).then(result=>{
    if (!line.isConnected) return;
    const saved=result==='yes';
    login.hidden=saved;
    manage.hidden=!saved;
    onStatus?.(saved);
  }).catch(()=>{status.textContent=t('loginError');manage.hidden=false;});
  return line;
}
async function openSite(provider,url,title,item) {
  if (!siteEnabled(provider)) return;
  try {
    await siteCall('open',provider,url);
    if (item && siteEnabled(provider)) {
      state.siteRecent=[item,...state.siteRecent.filter(x=>x.media!==item.media)].slice(0,60);
      save();
    }
  } catch {notice('siteError');}
}
async function platformRequest(op,fields={}) {
  const provider=['ranking','video','videos','videoStream','captions','following','biliProfile','creators','uploads'].includes(op)?'bilibili':'netease';
  if (!siteEnabled(provider)) throw Error();
  const page=sitePages[provider];
  const request=JSON.stringify({op,fields});
  for (let attempt=0;;attempt++) {
    const data=JSON.parse(await call('catalog',request));
    if (!siteEnabled(provider)) throw Error();
    if (op==='uploads' && data.httpStatus===412) {
      // Each attempt obtains fresh navigation metadata in the host. Never
      // retry an API refusal, a throttled response, or a page we left.
      if (attempt>=2 || data.retryAfter) throw Error('uploadsUnavailable');
      await new Promise(resolve=>setTimeout(resolve,1100*(attempt+1)));
      if (sitePages[provider]!==page || !sitePageActive(provider) || !siteEnabled(provider))
        throw Error();
      continue;
    }
    if (op==='uploads' && data.code===-352) throw Error('uploadsDenied');
    if (data.code!==(provider==='bilibili'?0:200)) throw Error();
    return data;
  }
}
const validNumber=n=>/^[1-9][0-9]{0,18}$/.test(String(n)) && (typeof n==='string'||Number.isSafeInteger(n));
const cleanName=s=>typeof s==='string'?s.slice(0,600).replace(/<[^>]*>/g,'')
  .replace(/&amp;/g,'&').replace(/&quot;/g,'"').replace(/&#39;/g,"'").trim():'';
function siteArt(raw) {
  const url=webUrl(raw,'https://invalid.local/');
  if (!url || !/\.(?:hdslb\.com|music\.126\.net|bilivideo\.com)$/.test(new URL(url).hostname)) return '';
  return url.replace(/^http:/,'https:');
}
function videoLink(text) {
  const id='(?:BV[A-Za-z0-9]{10}|av[1-9][0-9]{0,18})';
  if (new RegExp('^'+id+'$').test(text)) return {id:text,part:1};
  const match=text.match(/(?:^|[\s：])https?:\/\/(?:www\.|m\.)?bilibili\.com\/video\/(BV[A-Za-z0-9]{10}|av[1-9][0-9]{0,18})(?=\/|[?#\s]|$)(\S*)/);
  if (!match) return;
  const page=new URL('https://www.bilibili.com/video/'+match[1]+match[2]).searchParams.get('p');
  return {id:match[1],part:/^[1-9]\d{0,3}$/.test(page)?+page:1};
}
function videoId(text) {return videoLink(text)?.id;}
function cloudLinks(input) {
  if (input.length>8192) return [];
  const result=new Map();
  let start=0;
  for (const m of input.matchAll(/(?:^|[\s：])(https?:\/\/(?:y\.)?music\.163\.com\/(?:#\/|m\/)?(song|playlist|artist)\?([^\s#]+))(?=\s|$)/g)) {
    const ids=new URLSearchParams(m[3]).getAll('id');
    const title=Array.from(input.slice(start,m.index).matchAll(/《([^《》\r\n]{1,96})》/g)).pop()?.[1];
    start=m.index+m[0].length;
    if (ids.length!==1 || !validNumber(ids[0])) continue;
    const kind=m[2],id=ids[0],key=kind+':'+id;
    if (!result.has(key)) result.set(key,{kind,id,title:title||id});
  }
  return [...result.values()];
}
function siteAddress(entry) {
  if (entry.kind==='video' && entry.id && videoId(entry.id)===entry.id)
    return 'https://www.bilibili.com/video/'+entry.id+(entry.part>1?'?p='+Number(entry.part):'');
  if (!validNumber(entry.id)) return '';
  if (entry.kind==='creator') return 'https://space.bilibili.com/'+entry.id+'/video';
  if (['song','playlist','artist'].includes(entry.kind)) return 'https://music.163.com/#/'+entry.kind+'?id='+entry.id;
  return '';
}
function siteItem(kind,id,title,extra={}) {
  const provider=kind==='video'||kind==='creator'?'bilibili':'netease';
  return {...extra,provider,kind,id:String(id),title:cleanName(title)||String(id),
    media:provider+':'+kind+':'+id+(extra.part>1?':'+extra.part:''),online:true};
}
const cloudSong=e=>e.kind==='song' && e.provider==='netease' && validNumber(e.id);
function visitItem(e,list) {
  if (siteTrack(e)) {
    sheet.close();
    return select(e,list?.filter(siteTrack) || [e]);
  }
  if (e.kind==='creator' && validNumber(e.id)) {
    sheet.close();openCreator(e);return;
  }
  const url=siteAddress(e);
  if (url) return openSite(e.provider,url,e.title,e);
}
function parseVideos(rows) {
  return unique(rows.filter(r=>r && r.bvid && videoId(r.bvid)===r.bvid).map(r=>
    siteItem('video',r.bvid,r.title,{art:siteArt(r.pic),show:cleanName(r.author||r.owner?.name),
      creator:String(r.mid||r.owner?.mid||''),duration:r.duration||0})),'media');
}
function trackCountText(count) {
  return Number.isInteger(count) && count>=0?t('trackCount').replace('%d',count):'';
}
function parseCollections(rows) {
  return unique(rows.filter(p=>validNumber(p.id)&&cleanName(p.name)).map(p=>
    siteItem('playlist',p.id,p.name,{art:siteArt(p.coverImgUrl||p.picUrl),show:cleanName(p.creator?.nickname),
      count:p.trackCount??p.trackIds?.length,subscribed:!!p.subscribed,liked:p.specialType===5||p.name.endsWith('喜欢的音乐')})),'media');
}
function parseCloud(rows) {
  return unique(rows.filter(r=>r && validNumber(r.id) && cleanName(r.name)).map(r=>{
    const credits=(r.ar||r.artists||[]).filter(a=>validNumber(a.id)&&cleanName(a.name))
      .map(a=>({id:String(a.id),name:cleanName(a.name)}));
    return siteItem('song',r.id,r.name,{show:(r.ar||r.artists||[]).map(a=>cleanName(a.name)).filter(Boolean).join(' / '),
      credits,art:siteArt((r.al||r.album)?.picUrl),duration:Math.max(0,Math.round((r.dt||r.duration||0)/1000))});
  }),'media');
}
async function songDetails(ids,page=sitePages.netease) {
  const result=new Map();
  const valid=ids.filter(validNumber).slice(0,500).map(String);
  for (let i=0;i<valid.length && page===sitePages.netease;i+=100) {
    const c=JSON.stringify(valid.slice(i,i+100).map(id=>({id})));
    for (const song of parseCloud((await platformRequest('details',{c})).songs)) result.set(song.id,song);
  }
  return valid.map(id=>result.get(id)).filter(Boolean);
}
async function collectionSongs(id,personal=false) {
  const page=sitePages.netease;
  const data=await platformRequest(personal?'myCollection':'collection',{id,n:'0'});
  const list=data.playlist;
  if (!list || String(list.id)!==id) throw Error();
  const songs=list.trackIds?.length?await songDetails(list.trackIds.map(row=>row.id),page):parseCloud((list.tracks||[]).slice(0,500));
  return {songs,entry:siteItem('playlist',id,list.name,{count:list.trackCount??list.trackIds?.length??list.tracks?.length,art:siteArt(list.coverImgUrl),show:cleanName(list.creator?.nickname)})};
}
function siteFavorite(e) {
  if (cloudSong(e)) return !!findEntry(state.favorites,e);
  if (e.kind==='video') return state.videos.some(v=>v.id===e.id && (v.part||1)===(e.part||1));
  return !!findEntry(state.sitePins,e);
}
function pinItem(e) {
  if (cloudSong(e)) return toggleFavorite(e);
  if (e.kind==='video') {
    state.videos=siteFavorite(e)?state.videos.filter(v=>v.id!==e.id || (v.part||1)!==(e.part||1)):
      [{...e,name:e.title},...state.videos];
  } else state.sitePins=siteFavorite(e)?state.sitePins.filter(p=>p.media!==e.media):[e,...state.sitePins];
  changed();
}
function siteRow(e,open=()=>visitItem(e),index=0,list,headline=false) {
  const main=button('',open,'episode'),text=node('div');
  if (siteTrack(e)) {
    main.dataset.media=e.media;
    main.classList.toggle('current',current?.media===e.media);
  }
  if (list && ['creator','playlist','artist'].includes(e.kind)) {
    main.dataset.destination=e.personal?'personal':e.kind;
    if (e.kind==='playlist' && !e.personal) main.append(artwork(e));
    if (e.personal) main.append(glyph(e.liked?'heart':'playlistNote'));
    text.append(node('strong',e.personal && e.liked?t('tracks'):e.title));
    if (e.kind==='playlist' && e.personal) text.append(node('small',t(e.subscribed?'subscribedList':'createdList')));
    if (e.kind==='playlist' && !e.personal && e.count>0) text.append(node('small',String(e.count)));
    main.append(text);
    main.oncontextmenu=event=>siteOptions(e,event);
    return main;
  }
  const meta=[e.show,duration(e)?time(duration(e)):''].filter(Boolean).join('  ·  ');
  text.append(node('strong',e.title),node('small',meta));
  const playing=siteTrack(e) && current?.media===e.media && audio && !audio.paused;
  main.append(glyph(playing?'pause':e.kind==='playlist'?'queue':'play'),artwork(e),text);
  // Mac 的视频列表整行可播放，作者贴右。次要操作保留在系统菜单和详情页。
  if (e.kind==='video' && !headline && typeof bridge!=='undefined') {
    main.dataset.author=e.show||'';
    const line=row(main);
    line.classList.add('line');
    line.oncontextmenu=event=>siteOptions(e,event,list);
    return line;
  }
  const line=row(main,action(siteFavorite(e)?'favoriteOff':'favorites','heart',()=>pinItem(e),siteFavorite(e)));
  if (e.kind==='video' && !e.part) line.append(action('parts','info',()=>showVideo({id:e.id,part:e.part||1})));
  if (cloudSong(e)) numberTrack(main,e,index,content.dataset.page==='musicDestination');
  line.append(action('moreActions','moreActions',event=>cloudSong(e)?trackLists(e,list):siteOptions(e,event,list)));
  line.oncontextmenu=event=>siteOptions(e,event,list);
  line.classList.add('line');
  return line;
}
function siteOptions(e,event,list,queueActions,extra=[]) {
  const items=[node('strong',e.title),...extra];
  if (siteTrack(e)) items.push(command('play',()=>visitItem(e,list),'primary'));
  else items.push(command('openSite',()=>openSite(e.provider,siteAddress(e),e.title),'primary'));
  if (siteTrack(e)) items.push(...queueCommands(e,queueActions));
  if (siteTrack(e)) items.push(command(cloudSong(e)?'shareSong':'shareImage',()=>sharePoster(e)));
  if (e.kind==='video') {
    items.push(command('parts',()=>{sheet.close();showVideo({id:e.id,part:e.part||1});}));
    if (validNumber(e.creator)) {
      const author=siteItem('creator',e.creator,e.show);
      items.push(button(e.show||t('creator'),()=>visitItem(author)),
        command(siteFavorite(author)?'unpinCreator':'pinCreator',()=>pinItem(author)));
    }
  }
  if (cloudSong(e)) {
    items.push(command('addList',()=>choosePlaylist([e])));
    items.push(...playlistCommands(e));
    for (const a of e.credits||[]) items.push(button(a.name,()=>{sheet.close();openArtist(a);}));
  }
  items.push(command(siteFavorite(e)?'favoriteOff':'favorites',()=>pinItem(e)));
  if (event && typeof bridge!=='undefined') return itemMenu(event,items.slice(1));
  modal('moreActions',...items);
}
const sitePages={bilibili:{},netease:{},audius:{}};
let musicSource='netease';
function sitePageActive(name) {
  return view==='library' && (name==='bilibili'?section==='bilibili':
    !pinnedPlaylist(tab) && section==='music' && musicTab==='online' && musicSource===name);
}
function redrawSite(name) {
  if (sitePageActive(name)) {
    library(section);
    $('main').scrollTop=0;
  }
}
function resetSite(name) {
  if(name==='bilibili')forgetVideoReading();
  sitePages[name]={};
  redrawSite(name);
}
async function loadPage(name,query,task,more=false,destination='',returnTab='') {
  const old=sitePages[name],top=more?$('main').scrollTop:0;
  const page=sitePages[name]={query,busy:true,task,destination:more?old.destination:destination,returnTab:more?old.returnTab:returnTab,prev:more?old.prev:null,mode:old.mode,tabs:old.tabs};
  if (more) Object.assign(page,{returnSource:old.returnSource,items:old.items,more:old.more,scope:old.scope,entry:old.entry,title:old.title,followed:old.followed,filter:old.filter,link:old.link,draft:old.draft});
  redrawSite(name);
  if (top) $('main').scrollTop=top;
  try {
    const result=await task();
    if (sitePages[name]!==page) return;
    Object.assign(page,result);
    if (more) {
      page.items=unique([...old.items,...result.items],'media');
      if (page.items.length===old.items.length) page.more=null;
    }
  } catch (error) {
    page.failed=['uploadsUnavailable','uploadsDenied'].includes(error?.message)?error.message:'catalogError';
  } finally {
    page.busy=false;
    if (sitePages[name]===page && sitePageActive(name)) {
      redrawSite(name);
      if (top) $('main').scrollTop=top;
    }
  }
}
function pageRows(box,items,open,reading) {
  let count=0;
  function more() {
    const anchor=!count&&libraryReading.get(reading);
    const end=anchor?Math.max(50,Math.ceil((items.findIndex(e=>e.media===anchor)+1)/50)*50):count+50;
    for (const [offset,e] of items.slice(count,end).entries()){
      const line=siteRow(e,open?()=>open(e):()=>visitItem(e,items),count+offset,items);
      if(reading)readingRow(line.querySelector('.episode')||line,reading,e.media);
      box.append(line);
    }
    count=end;
    if (count<items.length) {
      const next=command('more',()=>{next.remove();more();},'soft');
      next.onappear=next.onclick;
      box.append(next);
    }
  }
  more();
}
function recentSection(name) {
  const items=state.siteRecent.filter(e=>e.provider===name && (name!=='netease'||cloudSong(e)));
  if (!items.length) return;
  if (name==='netease') content.append(node('h3',t('recentTracks'),'recentHeading'));
  else content.append(row(node('h3',t('siteRecent')),action('erase','close',()=>confirmAction('erase',()=>{
    state.siteRecent=state.siteRecent.filter(e=>e.provider!==name);changed();
  }))));
  pageRows(content,name==='netease'?items.slice(0,3):items);
}
async function followingPage(uid,pn) {
  const {data}=await platformRequest('creators',{vmid:uid,pn:String(pn),ps:'50',order:'desc'});
  const items=data.list.filter(r=>validNumber(r.mid)).map(r=>siteItem('creator',r.mid,r.uname,
    {art:siteArt(r.face),show:cleanName(r.sign)}));
  return {items,followNext:items.length && +data.total>pn*50?()=>followingPage(uid,pn+1):null};
}
// Keep the native field mounted while additional pages arrive. The search is
// local, including UID matches. Never send the search term to the platform.
function followingRows(page) {
  const field=node('input'),rows=node('div'),status=node('div');
  field.type='search';field.placeholder=t('searchFollowing');field.value=page.filter||'';
  field.id='followingFilter';
  const search=action('searchFollowing','search',()=>field.focus());
  search.classList.add('submitQuery');
  const clear=action('erase','close',()=>{field.value='';field.oninput();field.focus();});
  const box=row(search,field,clear);
  box.classList.add('siteSearch');
  content.append(box,rows,status);
  let timer,busy=false,failed=false;
  const active=()=>field.isConnected && sitePages.bilibili===page && sitePageActive('bilibili') && siteEnabled('bilibili');
  async function more() {
    if (!active() || busy || !page.followNext) return;
    busy=true;failed=false;
    render();
    try {
      const next=await page.followNext();
      if (!active()) return;
      const combined=unique([...page.items,...next.items],'media');
      page.followNext=combined.length>page.items.length?next.followNext:null;
      page.items=combined;
    } catch {failed=true;}
    finally {busy=false;if(active())render();}
  }
  function render() {
    clearTimeout(timer);
    const term=field.value.trim();
    page.filter=field.value;
    clear.hidden=!field.value;
    const results=page.items.filter(e=>matches(term,e.title,e.id,e.show));
    rows.replaceChildren();
    pageRows(rows,results,null,term?'':'followingUsers');
    status.replaceChildren();
    if (failed) status.append(node('p',t('catalogError')),command('refresh',more));
    else if (busy || term && page.followNext) {
      status.append(node('p',t('finding')));
      if (!busy) timer=setTimeout(more,300);
    } else if (page.followNext) {
      const next=command('more',more,'soft');
      if (page.items.length>=50) next.onappear=more;
      status.append(next);
    }
    else if (!results.length) status.append(node('p',t('noCreator')));
  }
  field.oninput=()=>{render();$('main').scrollTop=0;};
  render();
}
function siteResults(name,official) {
  const page=sitePages[name];
  if (!page.task) return false;
  const native=typeof nativeModel!=='undefined';
  const full=['musicDestination','creatorDestination'].includes(content.dataset.page);
  const discovery=full && name==='netease';
  const backToParent=()=>{
    sitePages[name]=page.prev||{};
    if(page.returnTab){
      musicSource=page.returnSource;
      musicTab=page.returnTab;
      library('music');
    }else redrawSite(name);
    $('main').scrollTop=page.returnTab?musicOffsets.get(musicTab)||0:sitePages[name].scroll||0;
  };
  const back=command('goBack',backToParent,'soft');
  if(full)$('#heading').prepend(action('goBack','left',backToParent));
  if (page.scope) {
    const scopes=name==='bilibili'?['videoSearch','creatorSearch']:['songSearch','artistSearch','playlist'];
    const choose=k=>{
      if (k===page.scope) return;
      if (name==='bilibili') searchVideos(page.query,1,k);else searchCloud(page.query,0,k);
    };
    if(native){
      const icons={creatorSearch:'person',videoSearch:'video',songSearch:'music',artistSearch:'person',playlist:'playlistNote'};
      for(const k of scopes)if(k!==page.scope)$('#tools').append(action(k,icons[k],()=>choose(k)));
      if(name==='netease')$('#tools').append(action('goBack','left',backToParent));
    }else{
      const filters=group(...scopes.map(k=>command(k,()=>choose(k),k===page.scope?'active':'')));
      filters.classList.add('searchScopes');
      content.append(filters);
    }
  }
  const caption=page.scope && name==='netease'?t('queryResults').replace('%s',()=>page.query):
    page.entry?.kind==='video'?page.title:page.entry?.kind==='creator'?page.entry.title:
    page.entry?.kind==='playlist'?t('playlist'):page.entry?.kind==='artist'?t('artistSearch'):
    page.title||page.destination||page.query||(name==='audius'?'Audius':t(name));
  const heading=row(node('strong',caption),back);
  heading.classList.add('siteHeading');
  if(native && page.scope && name==='netease'){
    back.remove();
    heading.classList.add('musicResults');
  }
  if (!full && (name!=='bilibili' || page.entry || page.prev || page.failed)) content.append(heading);
  if (page.entry?.kind==='creator') {
    const creator=page.entry;
    const pin=action(siteFavorite(creator)?'unpinCreator':'pinCreator','pin',()=>pinItem(creator),siteFavorite(creator));
    const menu=action('moreActions','moreActions',event=>siteOptions(creator,event));
    if(full)$('#tools').append(pin,menu);
    else{
      heading.insertBefore(pin,back);
      heading.insertBefore(menu,back);
    }
  } else if(full && page.entry){
    const entry=page.entry;
    $('#tools').append(action(siteFavorite(entry)?'favoriteOff':'favorites','heart',()=>pinItem(entry),siteFavorite(entry)),
      action('moreActions','moreActions',event=>siteOptions(entry,event)));
    if(entry.count>500 || page.items?.length===500)content.append(node('p',t('trackLimit'),'discoveryLimit'));
  } else if (page.entry) {
    const header=siteRow(page.entry,()=>{
      if (['playlist','artist'].includes(page.entry.kind) && page.items?.length) return select(page.items[0],page.items);
      visitItem(page.entry,page.parts);
    },0,page.parts,true);
    header.classList.add('siteHeadline');
    content.append(header);
    if (page.entry.kind==='playlist' && page.entry.count>500) content.append(node('p',t('trackLimit')));
  }
  if (page.summary) content.append(node('p',page.summary,'siteSummary'));
  if (page.parts) pageRows(content,page.parts.filter(part=>part.part!==(page.entry.part||1)),part=>visitItem(part,page.parts));
  if (page.tags?.length) content.append(tagPicker(page.tags));
  if (page.followed) {
    followingRows(page);
    return true;
  }
  if (page.items?.length) {
    if (name==='audius') episodes(page.items);
    else {
      if (page.items.every(cloudSong)){
        if(full || (native && page.scope))$('#tools').append(action('selected','check',()=>pickSongs(page.items)));
        else heading.insertBefore(command('selected',()=>pickSongs(page.items),'soft'),back);
      }
      pageRows(content,page.items,e=>{
        if (e.kind==='playlist') openCollection(e);
        else if (e.kind==='artist' && e.title!==e.id) openArtist({id:e.id,name:e.title});
        else visitItem(e,page.items);
      },name==='bilibili'&&page.mode==='activity'&&!page.entry?'activity':'');
    }
  }
  if (!page.busy && !page.failed && page.entry?.kind==='creator' && !page.items?.length)
    content.append(node('p',t('emptyList'),'emptyState'));
  if (page.busy) content.append(node('p',t('finding'),discovery?'discoveryStatus':''));
  else if (page.failed || !(page.items?.length || page.tags?.length || (page.entry && !discovery))) {
    let message=page.failed||'emptyList';
    if(discovery){
      const library=page.accountKind==='cloudPlaylists';
      const tracks=page.entry?.kind==='playlist' || page.accountKind==='dailyMusic';
      if(page.failed)message=library?'cloudLibraryError':'cloudListError';
      else message=library?'emptyCloudLibrary':tracks?'noTracks':'emptyCloudLists';
    }
    content.append(node('p',t(message),discovery?'discoveryStatus':''));
    if (official && !discovery) content.append(command('openSite',official,'primary'));
    if (page.failed) content.append(command(discovery || (name==='bilibili' && page.destination)?'retryLyrics':'refresh',()=>{
      if (page.more) return page.more();
      loadPage(name,page.query,page.task,false,page.destination,page.returnTab);
      Object.assign(sitePages[name],{accountKind:page.accountKind,returnSource:page.returnSource,link:page.link,prev:page.prev});
    },discovery?'discoveryRetry':''));
  } else if (page.more) {
    const next=command('more',page.more,'soft');
    if (page.entry?.kind==='creator' || page.mode==='activity') next.onappear=page.more;
    content.append(next);
  }
  return true;
}
function pickSongs(items) {
  const chosen=new Set(),list=node('div','','batch'),field=node('input');
  const visible=()=>items.filter(e=>matches(field.value,e.title,e.show));
  const submit=command('addList',()=>choosePlaylist(items.filter(e=>chosen.has(e))),'primary');
  const all=command('allSelected',()=>{
    const rows=visible(),remove=rows.every(e=>chosen.has(e));
    for (const e of rows) if (remove) chosen.delete(e);else chosen.add(e);
    render();
  });
  field.type='search';field.placeholder=t('searchSong');
  function update() {
    submit.disabled=!chosen.size;
    submit.textContent=t('addList')+' · '+chosen.size;
  }
  function render() {
    list.replaceChildren();
    const rows=visible();
    all.disabled=!rows.length;
    for (const e of rows) {
      const check=node('input'),line=node('label');
      check.type='checkbox';check.checked=chosen.has(e);
      check.onchange=()=>{if(check.checked) chosen.add(e);else chosen.delete(e);update();};
      line.append(check,node('span',[e.title,e.show].filter(Boolean).join(' · ')));
      list.append(line);
    }
    update();
  }
  field.oninput=render;
  modal('selected',row(field,all),list,row(node('span'),command('cancel',()=>sheet.close()),submit));
  render();
}
function groupBox(buttons) {
  const box=node('div','','siteChoices');
  box.append(...buttons);
  return box;
}

function siteSearch(name,key,submit,onStatus) {
  const page=sitePages[name],field=searchInput(key,submit);
  field.id=name==='bilibili'?'videoId':'songQuery';
  field.maxLength=8192;
  field.value=page.draft??page.query??'';
  const clear=action('erase','close',()=>{
    field.value='';
    field.oninput();
    $('#'+field.id)?.focus();
  });
  clear.hidden=!field.value;
  field.oninput=()=>{
    clear.hidden=!field.value;
    page.draft=field.value;
    if (!field.value && page.task) {submit('');$('#'+field.id)?.focus();}
  };
  const search=action(key,'search',()=>submit(field.value.trim()));
  const box=row(search,field);
  if (typeof nativeModel!=='undefined') box.append(clear);
  search.classList.add('submitQuery');
  if (name==='netease') box.append(accountStatus(name,onStatus));

  box.classList.add('siteSearch');
  content.append(box);
}
function exploreCard(key,iconName,fn) {
  const b=command(key,fn,'exploreCard');
  b.dataset.tone=key==='dailyMusic'?0:key==='recommendedLists'?1:2;
  b.append(glyph(iconName));
  return b;
}
function nested(name,query,task,destination='') {
  const prev=sitePages[name];
  prev.scroll=$('main').scrollTop;
  loadPage(name,query,task,false,destination);
  if ((prev.task || prev.mode || prev.draft || prev.expanded!==undefined || prev.scroll) && !prev.busy) {
    // A result may link back to itself. Retain only a short navigation trail.
    sitePages[name].prev={...prev,prev:prev.prev?{...prev.prev,prev:null}:null};
  }
}
const biliHome='https://www.bilibili.com/';
const cloudHome='https://music.163.com/#/';
function showVideo({id,part}) {
  nested('bilibili',id,async()=>{
    const {data}=await platformRequest('video',id.startsWith('av')?{aid:id.slice(2)}:{bvid:id});
    const [video]=parseVideos([data]);
    if (!video) throw Error();
    const parts=(data.pages||[]).filter(p=>validNumber(p.page)).map(p=>
      ({...video,part:+p.page,title:'P'+p.page+' · '+cleanName(p.part),duration:p.duration,
        media:'bilibili:video:'+video.id+(+p.page>1?':'+p.page:'')}));
    const entry=parts.length>1?parts.find(p=>p.part===(part||1)):video;
    return {entry:entry||video,title:video.title,parts:parts.length>1?parts:null,summary:cleanName(data.desc)};
  });
  sitePages.bilibili.link=siteAddress({kind:'video',id,part});
}
function searchVideos(term,page=1,scope='videoSearch') {
  if (!videoLink(term)) sitePages.bilibili.mode=term?'biliSearch':'hotVideos';
  const link=videoLink(term);
  if (link) return showVideo(link);
  if (term.includes('://') || term.length>250) return notice('videoHint');
  loadPage('bilibili',term,async()=>{
    const authors=scope==='creatorSearch' && !!term;
    const {data}=term?await platformRequest('videos',{keyword:term,search_type:authors?'bili_user':'video',page:String(page),page_size:'20'}):
      await platformRequest('ranking',{rid:'0',type:'all'});
    if (!data || data.v_voucher) throw Error();
    const items=authors?unique((data.result||[]).filter(r=>validNumber(r.mid)).map(r=>
      siteItem('creator',r.mid,r.uname,{art:siteArt(r.upic),show:cleanName(r.usign)})),'media'):
      parseVideos(term?(data.result||[]):data.list);
    return {items,scope:term?scope:null,title:term||t('hotVideos'),more:term && items.length && +data.numPages>page?
      ()=>searchVideos(term,page+1,scope):null};
  },page>1);
}
// Read account pages on demand. Keep the results in the active view only.
function accountPage(kind,offset='',returnTab='') {
  const bili=['following','followingUsers'].includes(kind),name=bili?'bilibili':'netease';
  if (bili) sitePages.bilibili.mode=kind==='following'?'activity':kind;
  loadPage(name,'',async()=>{
    if (await siteCall('saved',name)!=='yes') throw Error();
    if (kind==='followingUsers') {
      const {data:profile}=await platformRequest('biliProfile');
      if (!profile.isLogin || !validNumber(profile.mid)) throw Error();
      return {title:t(kind),nickname:cleanName(profile.uname||''),followed:true,...await followingPage(String(profile.mid),1)};
    }
    if (bili) {
      const {data}=await platformRequest('following',{type:'video',page:'1',offset});
      const items=parseVideos(data.items.map(({modules})=>{
        const a=modules?.module_dynamic?.major?.archive;
        return a && {...a,pic:a.cover,duration:a.duration_text,owner:modules.module_author};
      }));
      const next=String(data.offset||'');
      return {items,title:t(kind),more:data.has_more && next && next!==offset?()=>accountPage(kind,next):null};
    }
    if (kind==='dailyMusic') {
      const {data}=await platformRequest('daily');
      return {items:parseCloud(data.dailySongs),title:t(kind)};
    }
    const profile=await platformRequest('profile');
    const uid=profile.account?.id||profile.profile?.userId;
    if (!validNumber(uid)) throw Error();
    const result=await platformRequest('mine',{uid:String(uid),limit:'200',offset:offset||'0'});
    const items=parseCollections(result.playlist).map(e=>({...e,personal:true}));
    return {items,title:t(kind),nickname:cleanName(profile.profile?.nickname||''),more:items.length && result.more && +offset<9800?
      ()=>accountPage(kind,String(+offset+result.playlist.length)):null};
  },!!offset,bili?'':t(kind),returnTab);
  sitePages[name].accountKind=kind;
  sitePages[name].link=bili?biliHome:cloudHome;
}
async function privateList(kind,returnTab='') {
  const name=['following','followingUsers'].includes(kind)?'bilibili':'netease';
  try {
    const saved=await siteCall('saved',name);
    // 在登录完成前保持原标签，用户取消或切换页面时不丢失歌单和搜索状态。
    const active=()=>returnTab?view==='library' && section==='music' && musicTab===returnTab:sitePageActive(name);
    const open=()=>{
      if(!active())return;
      const source=musicSource,prev=sitePages[name];
      if(returnTab){musicTab='online';musicSource=name;}
      accountPage(kind,'',returnTab);
      if(returnTab)Object.assign(sitePages[name],{prev,returnSource:source});
    };
    if (!active()) return;
    if (saved==='yes') return open();
    signIn(name,open);
  } catch {notice('loginError');}
}
// Keep only recent, successful public pages. A failed result must remain retryable.
const uploadPages=new Map();
function openCreator(e,pn=1) {
  if (!sitePageActive('bilibili')) {tab='library';library('bilibili');}
  const task=async()=>{
    const key=e.id+':'+pn;
    let hit=uploadPages.get(key);
    if (!hit || Date.now()>=hit.expires) {
      const {data}=await platformRequest('uploads',{mid:e.id,pn:String(pn),ps:'30',order:'pubdate',platform:'web',web_location:'1550101'});
      if (!Array.isArray(data?.list?.vlist)) throw Error();
      const items=parseVideos(data.list.vlist.map(v=>({...v,duration:v.length,mid:e.id,author:e.title})));
      hit={items,more:items.length && data.page?.count>pn*30,expires:Date.now()+300000};
      uploadPages.delete(key);
      if (items.length) uploadPages.set(key,hit);
      if (uploadPages.size>12) uploadPages.delete(uploadPages.keys().next().value);
    }
    return {entry:e,items:hit.items,more:hit.more?()=>openCreator(e,pn+1):null};
  };
  if (pn===1) nested('bilibili','',task,e.title);
  else loadPage('bilibili','',task,true);
  sitePages.bilibili.link=siteAddress(e);
}
function tagPicker(tags,page) {
  const box=node('section'),tabs=node('div','','categoryTabs'),items=node('div','','genreGrid');
  function show(group) {
    if(page)page.genreGroup=group.title;
    tabs.replaceChildren(...tags.map(g=>button(g.title,()=>show(g),g===group?'active':'soft')));
    items.replaceChildren(...group.items.map((tag,i)=>genreCard(tag,()=>cloudLists(tag),i)));
  }
  box.append(tabs,items);
  show(tags.find(g=>g.title===(page?.genreGroup||'风格'))||tags[0]);
  return box;
}
function genreCard(title,fn,index=0) {
  const card=button(title,fn,'exploreCard');
  card.dataset.tone=index%8;
  card.append(glyph(['mic','leaf','wave','headphones','stats','bolt','keys','music'][index%8]));
  return card;
}
function videos() {
  const name='bilibili',page=sitePages[name];
  const tools=$('#tools'),tabs=node('div','','segments biliTabs');
  const savedVideos=state.videos.length || state.sitePins.some(e=>e.kind==='creator') ||
    state.siteRecent.some(e=>e.provider===name);
  // Keep a bounded session history per tab. Clearing the provider drops it all.
  const choose=(mode,clear=false)=>{
    if (page!==sitePages[name] || mode===page.mode && !clear) return;
    const tabs=page.tabs||{};
    if (page.mode && !page.busy && !page.failed && !clear) {
      tabs[page.mode]={...page,tabs:undefined,scroll:$('main').scrollTop};
    }
    const cached=clear?null:tabs[mode];
    delete tabs[mode];
    sitePages[name]={...cached,mode,tabs};
    if (!cached && mode==='hotVideos') searchVideos('');
    else if (!cached && (mode==='activity' || mode==='followingUsers')) accountPage(mode==='activity'?'following':mode);
    else {
      redrawSite(name);
      if (cached?.scroll) $('main').scrollTop=cached.scroll;
      if (mode==='biliSearch' && !cached?.task) $('#videoId')?.focus();
    }
  };
  function segments(saved) {
    const keys=saved?['activity','followingUsers','biliSearch']:['hotVideos','biliSearch'];
    tabs.replaceChildren(...keys.map(k=>{
      const selected=(page.mode||keys[0])===k;
      const btn=command(k,()=>choose(k),selected?'active':'');
      btn.setAttribute('aria-pressed',String(selected));
      return btn;
    }));
    return keys;
  }
  segments(false);
  tools.prepend(accountStatus(name,saved=>{
    if (!sitePageActive(name) || page!==sitePages[name]) return;
    const keys=segments(saved);
    if (!page.task && !page.mode) choose(keys[0]);
  }));
  if (savedVideos) tools.prepend(action('favorites','heart',()=>choose('favorites'),page.mode==='favorites'));
  if (!page.entry) content.append(tabs);
  if (page.mode==='biliSearch' && !page.entry)
    siteSearch(name,'videoHint',term=>term?searchVideos(term,1,page.scope||'videoSearch'):choose('biliSearch',true));
  const official=()=>openSite(name,page.link||(page.query?'https://search.bilibili.com/all?keyword='+encodeURIComponent(page.query):
    biliHome+'v/popular/all/'),t(name));
  if (siteResults(name,official)) return;
  if (page.mode!=='favorites') {
    content.append(node('p',t(page.mode==='biliSearch'?'biliPrompt':'finding'),'emptyState'));
    return;
  }
  const creators=state.sitePins.filter(e=>e.kind==='creator');
  if (creators.length) content.append(node('h3',t('creators')),
    groupBox(creators.map(e=>button(e.title,()=>openCreator(e),'soft'))));
  const saved=state.videos.filter(v=>v.id && videoId(v.id)===v.id).map(v=>
    v.kind==='video'?v:siteItem('video',v.id,v.name));
  if (saved.length) {content.append(node('h3',t('favorites')));pageRows(content,saved);}
  recentSection(name);

}
function recommendedLists() {
  nested('netease','',async()=>{
    const {result}=await platformRequest('recommendedLists',{limit:'30',total:'true',n:'1000'});
    if (!Array.isArray(result)) throw Error();
    return {items:parseCollections(result),title:t('recommendedLists')};
  },t('recommendedLists'));
  sitePages.netease.link=cloudHome+'discover/playlist/';
}
function cloudLists(tag) {
  nested('netease','',async()=>{
    const data=await platformRequest('selections',{cat:tag,limit:'30',order:'hot',offset:'0',total:'true'});
    if (!Array.isArray(data.playlists)) throw Error();
    const items=parseCollections(data.playlists);
    return {items,title:tag};
  },tag);
  sitePages.netease.link=cloudHome+'discover/playlist/?cat='+encodeURIComponent(tag);
}
async function cloudTags() {
  const {categories,sub}=await platformRequest('tags');
  const groups=Object.entries(categories).map(([key,title])=>({title:cleanName(title),
    items:[...new Set(sub.filter(s=>String(s.category)===key).map(s=>cleanName(s.name)).filter(Boolean))]}))
    .filter(g=>g.items.length);
  if (!groups.length) throw Error();
  return groups;
}
function openCollection(e) {
  nested('netease','',async()=>{
    const {entry,songs}=await collectionSongs(e.id,e.personal);
    return {entry:e.personal?{...entry,personal:true}:entry,title:entry.title,items:songs};
  },e.title);
  sitePages.netease.link=siteAddress(e);
}
function openArtist(a) {
  const entry=siteItem('artist',a.id,a.name);
  if (!sitePageActive('netease')) {
    musicTab='online';musicSource='netease';tab='library';library('music');
  }
  nested('netease',a.name,async()=>{
    const {result}=await platformRequest('songs',{s:a.name,type:'1',limit:'50',offset:'0'});
    return {entry,items:parseCloud(result.songs).filter(song=>song.credits.some(c=>c.id===a.id))};
  });
  sitePages.netease.link=siteAddress(entry);
}
function searchCloud(term,page=0,scope='songSearch') {
  const links=cloudLinks(term);
  if (term.includes('://') && (!links.length || links.length>12)) return notice('cloudHint');
  if (links.length===1 && links[0].kind==='playlist') return openCollection(links[0]);
  if (links.length) {
    loadPage('netease',term,async()=>{
      const requestPage=sitePages.netease;
      const songs=await songDetails(links.filter(x=>x.kind==='song').map(x=>x.id));
      // Match OnlineMusicView's pasted order. Batch individual song lookups,
      // expand each playlist in place and keep the first occurrence of a song.
      const found=new Map(songs.map(song=>[song.id,song]));
      const items=[];
      for(const link of links){
        if(sitePages.netease!==requestPage)return;
        if(link.kind==='playlist'){
          const collection=await collectionSongs(link.id);
          items.push(...collection.songs);
        }else if(link.kind==='song'){
          if(found.has(link.id))items.push(found.get(link.id));
        }else items.push(siteItem(link.kind,link.id,link.title));
      }
      return {items:unique(items,'media'),title:t('cloudLinks')};
    });
    sitePages.netease.link=siteAddress(links[0]);
    return;
  }
  if (!term || term.length>250) return notice('cloudHint');
  loadPage('netease',term,async()=>{
    const [type,key,total]={songSearch:['1','songs','songCount'],artistSearch:['100','artists','artistCount'],
      playlist:['1000','playlists','playlistCount']}[scope];
    const {result}=await platformRequest('songs',{s:term,type,limit:'30',offset:String(page*30)});
    const rows=result[key]||[];
    const items=scope==='playlist'?parseCollections(rows):scope==='artistSearch'?
      unique(rows.filter(r=>validNumber(r.id)&&cleanName(r.name)).map(r=>
        siteItem('artist',r.id,r.name,{art:siteArt(r.picUrl)})),'media'):parseCloud(rows);
    return {items,scope,more:items.length && +result[total]>(page+1)*30?()=>searchCloud(term,page+1,scope):null};
  },page>0);
}
function searchAudio(term,genre) {
  const title=term||genre||t('trending');
  const task=async()=>{
    const query=new URLSearchParams({limit:'20'});
    if (term) query.set('query',term);else query.set('time','week');
    if (genre) query.set('genre',genre);
    const data=await fetchData('https://api.audius.co/v1/tracks/'+(term?'search':'trending')+'?'+query);
    return {items:publicTracks(genre?data.data.filter(row=>row.genre===genre):data.data),title};
  };
  if(term)loadPage('audius',term,task);
  else nested('audius',term,task,title);
}
function genreDisclosure(page,key,container,initial,load){
  const expand=command(key,()=>{
    page.expanded=container.hidden;
    container.hidden=!page.expanded;
    expand.setAttribute('aria-expanded',String(page.expanded));
    if(page.expanded && !container.childElementCount)load(expand);
  },'genreToggle');
  expand.append(glyph('down'));
  expand.setAttribute('aria-expanded','false');
  container.hidden=true;
  content.append(expand,container);
  if(page.expanded ?? initial)expand.click();
}
function onlineMusic() {
  const name=musicSource,page=sitePages[name];
  const website=(url,key)=>openSite('netease',url,t(key));
  const source=picker([['netease',t('netease')],['audius','Audius']],name,id=>{
    musicSource=id;redrawSite(id);
  },'musicSource');
  source.id='musicSource';
  const tip=node('small',t('cloudTip'),'cloudTip');
  tip.hidden=true;
  siteSearch(name,name==='netease'?'cloudHint':'songFilter',term=>{
    if (!term) return resetSite(name);
    if (term.includes('://') && name==='audius') {
      if (!cloudLinks(term).length) return notice('cloudHint');
      musicSource='netease';
    }
    if (musicSource==='netease') searchCloud(term,0,page.scope||'songSearch');else searchAudio(term);
  },saved=>{tip.hidden=saved;});
  $('.musicTabs').append(source,glyph('down'));
  if (name==='audius') {
    if (siteResults(name)) return;
    const tags=['Electronic','Hip-Hop/Rap','Jazz','Pop','R&B/Soul','Rock','Classical','Lo-Fi','Ambient','Folk','Reggae','Alternative','Latin','Blues','World','Country','Metal','Punk','Soundtrack','House','Techno','Deep House','Trap','Dubstep'];
    const recent=state.history.filter(e=>isAudius(e.media)).slice(0,3);
    const grid=node('div','','genreGrid');
    content.append(groupBox([exploreCard('trending','stats',()=>searchAudio(''))]));
    genreDisclosure(page,'genre',grid,!recent.length,()=>{
      grid.append(...tags.map((g,i)=>genreCard(g,()=>searchAudio('',g),i)));
    });
    if(recent.length){
      content.append(node('h3',t('recentTracks'),'recentHeading'));
      episodes(recent);
    }
    return;
  }
  if (siteResults(name,()=>website(page.link||cloudHome+'search/m/?s='+encodeURIComponent(page.query),'netease'))) return;
  content.append(groupBox([exploreCard('dailyMusic','calendar',()=>privateList('dailyMusic')),
    exploreCard('recommendedLists','queue',recommendedLists)]));
  const tags=node('div');
  const initial=!state.siteRecent.some(cloudSong) &&
    !state.sitePins.some(e=>e.provider===name && e.kind==='artist');
  genreDisclosure(page,'listGenres',tags,initial,async expand=>{
    tags.textContent=t('finding');
    try {
      const groups=page.genreGroups||await cloudTags();
      if (tags.isConnected){page.genreGroups=groups;tags.replaceChildren(tagPicker(groups,page));}
    } catch {
      tags.replaceChildren(node('p',t('catalogError')),command('refresh',()=>{
        tags.replaceChildren();tags.hidden=true;expand.click();
      }));
    }
  });
  recentSection(name);
  for (const [kind,key] of [['artist','followedArtists'],['playlist','playlist']]) {
    const saved=state.sitePins.filter(e=>e.provider===name && e.kind===kind);
    if (!saved.length) continue;
    content.append(node('h3',t(key)));
    pageRows(content,saved,e=>e.kind==='playlist'?openCollection(e):openArtist({id:e.id,name:e.title}));
  }
  content.append(tip);
}
