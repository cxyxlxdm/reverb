'use strict';

let radioTab='station';
const isAudius = url => /^https:\/\/api\.audius\.co\/v1\/tracks\/[A-Za-z0-9]{1,32}\/stream$/.test(url);
function browser(url) {
  call('browser',url).catch(()=>notice('network'));
}
function searchInput(key,submit) {
  const field=node('input');
  field.type='search';
  field.placeholder=t(key);
  field.maxLength=250;
  field.onkeydown=e=>{if (e.key==='Enter' && !e.isComposing) submit(field.value.trim());};
  return field;
}
function apiResults() {
  const box=node('div');
  let serial=0;
  const load=async task=>{
    const request=++serial;
    box.replaceChildren(node('p',t('loading')));
    try {
      const result=await task();
      if (!box.isConnected || request!==serial) return;
      box.replaceChildren();
      episodes(result,box);
    } catch {if(request===serial) box.replaceChildren(node('p',t('network')));}
  };
  return {box,load};
}
function directory() {
  const {box,load}=apiResults();
  const search=term=>load(async()=>{
    const query=new URLSearchParams({limit:'25',order:'clickcount',reverse:'true',hidebroken:'true'});
    if (term) query.set('name',term);
    else query.set('countrycode',state.prefs.region.toUpperCase());
    for (const host of ['de1','de2']) {
      try {
        const data=await fetchData('https://'+host+'.api.radio-browser.info/json/stations/search?'+query);
        return unique(data.map(s=>({media:webUrl(s.url_resolved||s.url),title:s.name,show:s.country,art:s.favicon,live:true})),'media');
      } catch {}
    }
    throw Error();
  });
  const field=searchInput('searchRadio',search);
  content.append(row(field,action('searchRadio','search',()=>search(field.value.trim())),command('popular',()=>search(''))),box);
}
// 保留 Mac 端公开曲目判据。不能把需要额外授权的结果放进可播列表。
function publicTracks(data) {
  return unique(data.filter(x=>x.is_available===true && x.is_unlisted===false && x.is_streamable===true &&
    x.is_stream_gated===false && x.access?.stream===true && !x.access_authorities?.length &&
    !x.allowed_api_keys?.length && typeof x.id==='string' && /^[A-Za-z0-9]{1,32}$/.test(x.id) && x.title?.trim())
    .map(x=>({title:x.title,show:x.user?.name||'Audius',media:'https://api.audius.co/v1/tracks/'+x.id+'/stream',
      duration:x.duration,online:true,art:x.artwork?.['480x480']})),'media');
}
