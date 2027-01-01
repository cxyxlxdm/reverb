'use strict';
(async()=>{
  const name='PROVIDER_NAME';
  function check(ok,message) {if (!ok) throw Error(message);}
  async function ready(condition,message) {
    for (let i=0;i<100;i++) {
      if (condition()) return;
      await new Promise(r=>setTimeout(r,50));
    }
    throw Error(message);
  }
  try {
    await ready(()=>$('.tile'),'provider-load');
    state.prefs.language='zh-Hans';
    localize();
    const oldCall=call;
    call=(op,data)=>{
      if (op==='website' && JSON.parse(data).cmd==='saved') return Promise.resolve('no');
      if (op==='catalog') return Promise.resolve(JSON.stringify(sampleCatalog(JSON.parse(data))));
      if (['website','feed','browser','download'].includes(op)) throw Error('offline-only');
      return oldCall(op,data);
    };
    const results=()=>ready(()=>sitePages[name].task && !sitePages[name].busy,'provider-results');
    const submit=q=>{$('#query').value=q;$('form').requestSubmit();};
    if (name==='bilibili') {
      submit('https://www.bilibili.com/video/BV1000000001/?p=2');
      await results();
      check($('.siteHeadline strong').textContent.startsWith('P2'),'part-from-link');
      $('.siteHeadline [data-action=favorites]').click();
      check(state.videos[0].part===2,'part-save');
      searchVideos('城市');
      await results();
      $('[data-action=creatorSearch]').click();
      await results();
      check($('.episode') && sitePages[name].items.every(x=>x.kind==='creator'),'creator-search');
      $('.episode').click();
      await results();
      check(sitePages[name].entry.kind==='creator' && sitePages[name].items[0].creator===sitePages[name].entry.id,'creator-page');
      resetSite(name);
      $('[data-action=hotVideos]').click();
      await results();
      check(document.querySelectorAll('.episode').length===5,'popular');
    } else {
      check(state.videos[0]?.part===2,'part-restart');
      submit('分享： https://music.163.com/#/song?id=100');
      await results();
      check(sitePages[name].items[0].title==='天亮前的车站','song-from-link');
      searchCloud('云');
      await results();
      $('[data-action=artistSearch]').click();
      await results();
      check(sitePages[name].items[0]?.kind==='artist','artist-search');
      $('.episode').click();
      await results();
      check(sitePages[name].entry.id==='301' && sitePages[name].items.length===2,'credit-filter');
      searchCloud('通勤');
      await results();
      $('[data-action=playlist]').click();
      await results();
      check(sitePages[name].items.length===1 && sitePages[name].items[0].kind==='playlist','list-search');
      $('.episode').click();
      await results();
      check(sitePages[name].items.length===7,'playlist');
      $('.siteHeadline [data-action=favorites]').click();
      check(state.sitePins[0].id==='600','playlist-pinned');
    }
    check(!audio && !activeSite,'unexpected-playback');
    await save();
    document.title='TEST-PASS-'+name;
  } catch (error) {
    console.error(error.stack);document.title='TEST-FAIL '+name+' '+error.message;
  }
})();
