'use strict';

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
// 保留 Mac 端公开曲目判据。不能把需要额外授权的结果放进可播列表。
function publicTracks(data) {
  return unique(data.filter(x=>x.is_available===true && x.is_unlisted===false && x.is_streamable===true &&
    x.is_stream_gated===false && x.access?.stream===true && !x.access_authorities?.length &&
    !x.allowed_api_keys?.length && typeof x.id==='string' && /^[A-Za-z0-9]{1,32}$/.test(x.id) && x.title?.trim())
    .map(x=>({title:x.title,show:x.user?.name||'Audius',media:'https://api.audius.co/v1/tracks/'+x.id+'/stream',
      duration:x.duration,online:true,art:x.artwork?.['480x480']})),'media');
}
