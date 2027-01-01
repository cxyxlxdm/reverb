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
    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return 'no';
      if(op==='contextMenu'){
        const {anchor,items}=JSON.parse(data);
        if(anchor!==$('#musicSource').key || items.length!==2)throw Error('menu');
        return musicSource==='netease'?'1':'0';
      }
      if(op==='catalog')return JSON.stringify(sampleCatalog(JSON.parse(data)));
      if(['website','feed','browser','download','playback','login','cover'].includes(op))throw Error('offline-only');
      return host(op,data);
    };
    state.prefs.language='zh-Hans';
    state.prefs.collapsed=false;
    state.prefs.art=false;
    localize();
    state.siteRecent=parseCloud(sampleCatalog({op:'songs',fields:{s:''}}).result.songs).slice(0,3);
    state.sitePins=[];
    tab='library';musicTab='online';musicSource='netease';
    library('music');
    const toggle=()=>$('[data-action=listGenres]');
    await wait(()=>$('[data-action=recommendedLists][data-native=media]'),'native-recommendations');
    await wait(()=>$('.siteSearch [data-action=scanCode]')?.dataset.native==='media','native-music-account');
    const field=$('#songQuery');
    receive({control:{id:field.key,event:'input',value:'清晨',revision:1}});
    const clear=()=>$('.siteSearch [data-action=erase]');
    await wait(()=>clear()?.dataset.native==='media','clear-visible');
    receive({control:{id:clear().key,event:'click'}});
    if(field.value || !clear().hidden || focusId!==field.key)throw Error('clear-search');
    if(compact && !$('.dropdown[data-native=choice]'))throw Error('compact-library');
    if(toggle().getAttribute('aria-expanded')!=='false')throw Error('default-expanded');
    $('[data-action=recommendedLists]').click();
    await wait(()=>sitePages.netease.items?.length===3,'recommended-lists');
    $('.siteHeading [data-action=goBack]').click();
    toggle().click();
    await wait(()=>$('.genreGrid button[data-native=media]'),'native-genres');
    $('.categoryTabs').children[1].click();
    if($('.genreGrid button').textContent!=='清晨')throw Error('switch-group');
    $('.categoryTabs').children[0].click();
    if(!expanded)toggle().click();
    await wait(()=>$('.episode[data-native=media]') && $('.siteSearch input[data-native=search]'),'native-recent');
    const rows=document.querySelectorAll('.episode');
    if(rows.length!==3 || rows[2].dataset.trackNumber!=='03' || rows[0].dataset.duration!=='3:12')throw Error('numbering');
    if(toggle().getAttribute('aria-expanded')!==String(expanded))throw Error('toggle');
    const changeSource=()=>receive({control:{id:$('#musicSource').key,event:'click'}});
    await changeSource();
    await wait(()=>$('#musicSource').dataset.native==='media','audius-mounted');
    if(musicSource!=='audius'||!$('[data-action=trending]'))throw Error('source');
    await changeSource();
    if(musicSource!=='netease'||toggle().getAttribute('aria-expanded')!==String(expanded))throw Error('source-return');
    if(expanded)await wait(()=>$('.genreGrid button[data-native=media]'),'restored-genres');
    await wait(()=>$('.episode[data-native=media]'),'restored-songs');
    if(audio)throw Error('playback');
    document.title='TEST-PASS music-home';
  }catch(error){document.title='TEST-FAIL music-home '+error.message;}
})();
