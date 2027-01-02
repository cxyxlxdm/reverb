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
    let collections=0;
    call=(op,data)=>{
      if (op==='website' && JSON.parse(data).cmd==='saved') return Promise.resolve('no');
      if (op==='catalog' && JSON.parse(data).op==='collection')collections++;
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
      check($('.biliTabs')?.children.length===2 && !$('#videoId') && $('#tools [data-action=biliLink]'),'public-segments');
      $('[data-action=biliSearch]').click();
      check($('#videoId') && !$('.episode'),'separate-search');
      $('[data-action=hotVideos]').click();
      await results();
    } else {
      check(state.videos[0]?.part===2,'part-restart');
      submit('分享： https://music.163.com/#/song?id=100');
      await results();
      check(sitePages[name].items[0].title==='天亮前的车站','song-from-link');
      submit('https://music.163.com/song?id=102 https://music.163.com/playlist?id=600 https://music.163.com/song?id=101');
      await results();
      check(sitePages[name].items.map(x=>x.id).join()==='102,100,101,103,104,105,106','mixed-link-order');
      const before=collections;
      searchCloud('https://music.163.com/song?id=100 https://music.163.com/playlist?id=600');
      const obsolete=sitePages[name];
      searchCloud('云');
      await ready(()=>!obsolete.busy,'stale-page');
      check(collections===before && before===1,'skip-stale-playlist');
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
      const resultsPage=sitePages[name];
      $('.episode').click();
      await results();
      check(sitePages[name].items.length===7 && $('aside').hidden && !$('.musicTabs') &&
        !$('.siteHeadline') && $('#heading strong').textContent===sitePages[name].entry.title,'playlist');
      check($('.episode').dataset.artist===t('netease')+' · 星野来信' && $('#tools [data-action=selected]'),'source');
      $('#tools [data-action=favorites]').click();
      check(state.sitePins[0].id==='600','playlist-pinned');
      receive({control:{event:'escape'}});
      check(sitePages[name].items===resultsPage.items,'return-results');
      check($('#songQuery').value==='通勤' && !$('aside').hidden,'return-query');
      check($('.musicTabs #musicSource') && $('.siteSearch [data-action=scanCode]'),'music-account');
      check(document.querySelectorAll('aside button').length===9 && !$('#content>h2'),'library-layout');
      check($('.musicTabs').children.length>=3,'music-tabs');
      $('.musicTabs [data-action=local]').click();
      check($('.vinyl') && !$('#musicSource'),'music-local');
      $('.musicTabs [data-action=online]').click();
      check($('#songQuery').value==='通勤' && $('.episode'),'music-return');
    }
    await ready(()=>$('.episode[data-native=media]') && (name==='bilibili'?$('.line').children.length===1:$('.episode').dataset.destination==='playlist'),'native-list');
    // Inspect the native viewport, not stale bindings from the first frame.
    const tabs=$(name==='bilibili'?'.biliTabs':'.musicTabs');
    const extra=Array.from({length:70},(_,i)=>node('p',String(i)));
    const forward=receive;
    let bottom;
    receive=message=>{
      if (message.mounted) {
        const ids=new Map(message.mounted);
        if (ids.has(extra.at(-1).key)) bottom=ids;
      }
      forward(message);
    };
    content.append(...extra);
    $('main').scrollTop=50000;
    await ready(()=>bottom,'scroll-to-end');
    check(bottom.has(tabs.children[0].key) && !bottom.has(extra[0].key),'fixed-tabs');
    if(name==='netease')check(bottom.has($('#songQuery').key),'fixed-search');
    receive=forward;
    extra.forEach(el=>el.remove());
    $('main').scrollTop=0;
    if(name==='netease'){
      $('.episode').click();
      await results();
      await ready(()=>$('.episode[data-native=media]') && $('.line .icon[data-native=media]') && $('#tools [data-action=favoriteOff]'),'return-detail');
      check(document.querySelectorAll('.episode').length===7 && !$('.siteSearch'),'track-count');
    }
    check(!audio,'unexpected-playback');
    await save();
    document.title='TEST-PASS-'+name;
  } catch (error) {
    console.error(error.stack);document.title='TEST-FAIL '+name+' '+error.message;
  }
})();
