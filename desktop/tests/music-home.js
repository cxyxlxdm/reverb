// Injected into a temporary model. Exercise the native music home without an account or media requests.
(async()=>{
  const expanded=SHOW_GENRES,compact=SMALL_WINDOW;
  const wait=async(fn,error)=>{
    for(let i=0;i<120;i++){
      if(fn())return;
      await new Promise(done=>setTimeout(done,50));
    }
    throw Error(error);
  };
  try {
    await wait(()=>$('.tile'),'start');
    if(compact){
      document.title='TEST-COMPACT';
      await wait(()=>innerWidth<960 && innerHeight<640,'compact-bounds');
    }
    const host=call;
    let signedIn=false,accountMenu=false;
    const samples=Array.from({length:4},(_,i)=>({id:'Sample'+i,title:'Guide '+i,duration:20+i,
      genre:i===0?'Electronic':'Jazz',is_available:true,is_unlisted:false,
      is_streamable:true,is_stream_gated:false,access:{stream:true}}));
    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return signedIn?'yes':'no';
      if(op==='contextMenu'){
        const {anchor,items}=JSON.parse(data);
        if(anchor===$('[data-action=loginSaved]')?.key){
          accountMenu=items.length===2 && items[0].text===t('cloudPlaylists') && items[1].danger;
          return '';
        }
        if(anchor!==$('#musicSource').key || items.length!==2)throw Error('menu');
        return musicSource==='netease'?'1':'0';
      }
      if(op==='catalog')return JSON.stringify(sampleCatalog(JSON.parse(data)));
      if(op==='feed' && data.startsWith('https://api.audius.co/v1/tracks/trending?'))
        return JSON.stringify({url:data,body:Buffer.from(JSON.stringify({data:samples})).toString('base64')});
      if(['website','feed','browser','download','playback','login','cover'].includes(op))throw Error('offline-only');
      return host(op,data);
    };
    state.prefs.language='zh-Hans';
    state.prefs.collapsed=false;
    state.prefs.art=false;
    localize();
    state.siteRecent=parseCloud(sampleCatalog({op:'songs',fields:{s:''}}).result.songs);
    if(state.siteRecent.length<=3 || current || !$('footer').hidden)throw Error('initial-history');
    state.sitePins=[];
    tab='library';musicTab='online';musicSource='netease';
    library('music');
    const toggle=()=>$('[data-action=listGenres]');
    await wait(()=>$('[data-action=recommendedLists][data-native=media]'),'native-recommendations');
    await wait(()=>$('.siteSearch [data-action=scanCode]')?.dataset.native==='media','native-music-account');
    if($('.siteSearch [data-action=scanCode]').textContent!==t('scanCode') || $('.cloudTip').hidden ||
       !$('.recentHeading') || $('.recentHeading button'))throw Error('guest-home');
    const field=$('#songQuery');
    if(field.placeholder!==t('cloudHint'))throw Error('hint');
    receive({control:{id:field.key,event:'input',value:'清晨',revision:1}});
    const clear=()=>$('.siteSearch [data-action=erase]');
    await wait(()=>clear()?.dataset.native==='media','clear-visible');
    receive({control:{id:clear().key,event:'click'}});
    if(field.value || !clear().hidden || focusId!==field.key)throw Error('clear-search');
    if(compact && !$('.dropdown[data-native=choice]'))throw Error('compact-library');
    if(toggle().getAttribute('aria-expanded')!=='false')throw Error('default-expanded');
    $('[data-action=recommendedLists]').click();
    await wait(()=>sitePages.netease.items?.length===3,'recommended-lists');
    $('#heading [data-action=goBack]').click();
    toggle().click();
    await wait(()=>$('.genreGrid button[data-native=media]'),'native-genres');
    $('.categoryTabs').children[1].click();
    if($('.genreGrid button').textContent!=='清晨')throw Error('switch-group');
    $('.genreGrid button').click();
    await wait(()=>sitePages.netease.items?.length===3,'genre-list');
    receive({control:{event:'escape'}});
    if($('.genreGrid button')?.textContent!=='清晨' || toggle().getAttribute('aria-expanded')!=='true')throw Error('genre-return');
    $('.categoryTabs').children[0].click();
    if(!expanded)toggle().click();
    await wait(()=>$('.episode[data-native=media]') && $('.siteSearch input[data-native=search]'),'native-recent');
    const rows=document.querySelectorAll('.episode');
    if(rows.length!==3 || rows[2].dataset.trackNumber!=='03' || rows[0].dataset.duration!=='3:12')throw Error('numbering');
    if(toggle().getAttribute('aria-expanded')!==String(expanded))throw Error('toggle');
    const changeSource=()=>receive({control:{id:$('#musicSource').key,event:'click'}});
    state.history=publicTracks(samples);
    await changeSource();
    await wait(()=>$('#musicSource').dataset.native==='media','audius-mounted');
    if(musicSource!=='audius'||!$('[data-action=trending]'))throw Error('source');
    const genres=()=>$('[data-action=genre]');
    if(genres()?.getAttribute('aria-expanded')!=='false' || document.querySelectorAll('.episode').length!==3 ||
       !$('.episode').textContent.includes('Guide 0'))throw Error('audius-recent');
    genres().click();
    await wait(()=>$('.genreGrid button[data-native=media]'),'audius-expand');
    $('.genreGrid button').click();
    await wait(()=>content.dataset.page==='musicDestination' && sitePages.audius.items?.length===1,'audius-category');
    receive({control:{event:'escape'}});
    await wait(()=>genres()?.getAttribute('aria-expanded')==='true','audius-return');
    genres().click();
    $('[data-action=trending]').click();
    await wait(()=>content.dataset.page==='musicDestination' && sitePages.audius.items?.length===4,'audius-week');
    $('#heading [data-action=goBack]').click();
    if(genres()?.getAttribute('aria-expanded')!=='false')throw Error('audius-collapse');
    await wait(()=>$('#musicSource')?.dataset.native==='media','audius-remounted');
    state.history=[];
    await changeSource();
    if(musicSource!=='netease'||toggle().getAttribute('aria-expanded')!==String(expanded))throw Error('source-return');
    if(expanded)await wait(()=>$('.genreGrid button[data-native=media]'),'restored-genres');
    await wait(()=>$('.episode[data-native=media]'),'restored-songs');
    if(!expanded&&!compact){
      signedIn=true;
      library('music');
      await wait(()=>$('[data-action=loginSaved]')?.dataset.native==='media','account');
      if(!$('.cloudTip').hidden || !$('.siteSearch [data-action=scanCode]').hidden)throw Error('saved-home');
      $('[data-action=loginSaved]').click();
      await wait(()=>accountMenu,'account-menu');
      // 与离线 SwiftUI 参考图使用同一访客状态，并检查身份切换后提示是否恢复。
      signedIn=false;
      library('music');
      await wait(()=>$('.siteSearch [data-action=scanCode]')?.dataset.native==='media' &&
        !$('.cloudTip').hidden && $('.episode')?.dataset.native==='media','return-to-guest');
    }
    if(SHOW_AUDIUS){
      sitePages.audius={};
      await changeSource();
      await wait(()=>$('.genreGrid button[data-native=media]'),'empty-audius');
      if(document.querySelectorAll('.genreGrid button').length!==24 || $('.recentHeading') ||
         genres()?.getAttribute('aria-expanded')!=='true')throw Error('audius-default');
    }
    if(audio)throw Error('playback');
    document.title='TEST-PASS music-home';
  }catch(error){document.title='TEST-FAIL music-home '+error.message;}
})();
