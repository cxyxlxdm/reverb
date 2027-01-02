// Isolated library and offline metadata only. Never open a provider or request media.
(async()=>{
  const stage='DESTINATION_STAGE';
  const check=(ok,why)=>{if(!ok)throw Error(why);};
  async function wait(test,why) {
    for(let i=0;i<140;i++){
      if(test())return;
      await new Promise(resolve=>setTimeout(resolve,50));
    }
    throw Error(why);
  }
  const action=key=>$('[data-action='+key+']');
  try{
    await wait(()=>$('.tile'),'load');
    let queries=0,uploads=0;
    const host=call;
    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return stage==='music-cloud'?'yes':'no';
      if(op==='catalog'){
        const request=JSON.parse(data),{op:key,fields}=request;
        const sample=sampleCatalog(request);
        if(key==='videos')queries++;
        if(key==='uploads'){
          uploads++;
          sample.data.page.count=31;
          if(fields.pn==='2')sample.data.list.vlist[0].bvid='BV1000000099';
        }
        if(key==='profile')return JSON.stringify({code:200,account:{id:18}});
        if(key==='mine'){
          const lists=sampleCatalog({op:'recommendedLists',fields:{}}).result;
          lists[0].specialType=5;lists[0].name='我喜欢的音乐';lists[2].subscribed=true;
          return JSON.stringify({code:200,playlist:lists});
        }
        if(key==='myCollection'){
          const full=sampleCatalog({op:'collection',fields});
          full.playlist.trackCount=501;
          return JSON.stringify(full);
        }
        return JSON.stringify(sample);
      }
      if(['website','feed','browser','login','download','playback','cover'].includes(op))throw Error('offline-only');
      return host(op,data);
    };
    Object.assign(state.prefs,{language:'zh-Hans',collapsed:false,fontScale:100,art:false});
    localize();
    tab='library';musicTab='online';musicSource='netease';
    const bili=stage.startsWith('bili-'),name=bili?'bilibili':'netease';
    const page=()=>sitePages[name];
    const ready=()=>wait(()=>page().task && !page().busy && !page().failed && $('.episode')?.dataset.native==='media','results');
    library(bili?'bilibili':'music');
    if(bili){
      await ready();
      action('biliSearch').click();
      const search=$('#videoId');
      search.value='城市';search.oninput();search.onkeydown({key:'Enter'});
      await ready();
      const results=page().items;
      action('hotVideos').click();
      check(page().items.length===5,'hot');
      action('biliSearch').click();
      check(queries===1 && page().items===results && $('#videoId').value==='城市','restore-search');
      $('.siteSearch [data-action=erase]').click();
      check($('#videoId') && !$('.episode'),'clear');
      searchVideos('城市');
      await ready();
      if(stage==='bili-creator'){
        action('creatorSearch').click();
        await ready();
        $('.episode').click();
        await ready();
        await wait(()=>uploads===2 && page().items?.length===2,'visible-footer');
        check(!page().more && page().entry.title==='海岸观察室','creator');
        action('goBack').click();
        check(page().scope==='creatorSearch' && page().items.length===5,'back');
      }else if(stage==='bili-parts'){
        action('parts').click();
        await ready();
        check(page().parts?.length===3 && document.querySelectorAll('.episode').length===3,'parts');
      }
    }else if(stage==='music-recommended'){
      action('recommendedLists').click();
      await ready();
      check($('.episode small').textContent.includes('7 首'),'count');
      $('.episode').click();await ready();
      check(page().items.length===7,'open');
      action('goBack').click();
      check(page().items.length===3,'back');
    }else if(stage==='music-cloud'){
      accountPage('cloudPlaylists');await ready();
      check($('.episode').dataset.destination==='personal' && page().items[2].subscribed,'personal');
      $('.episode').click();await ready();
      check(content.textContent.includes(t('trackLimit')),'limit');
      action('goBack').click();
    }else if(stage==='music-mine'){
      check(state.lists.length===3 && state.lists.every(l=>l.items.length===1 && l.online.length===1),'restart');
      action('mine').click();
      playlist=state.lists[0].name;refreshView();
      $('.line [data-action=moreActions]').click();
      const first=$('#sheet label input');
      check(first.checked,'preselected');
      first.click();
      $('#sheet [data-action=done]').click();
      check(!state.lists[0].items.length && !state.lists[0].online.length && state.lists[1].items.length===1,'remove-one');
      playlist=state.lists[1].name;refreshView();
    }else{
      searchCloud('星野');await ready();
      check($('.siteHeading strong').textContent.includes('搜索结果'),'query-title');
      if(stage==='music-lists'){
        state.lists=['清晨散步','安静的夜晚'].map(name=>({name,items:[]}));
        const open=()=>$('.line [data-action=moreActions]').click();
        const done=()=>$('#sheet [data-action=done]');
        open();
        $('#sheet label input').click();
        receive({control:{event:'escape'}});
        check(!state.lists[0].items.length && !sheet.open,'discard');
        open();
        $('#sheet [data-action=newList]').click();
        const field=$('#sheet input');
        const type=v=>{field.value=v;field.oninput();};
        type('*');check(done().disabled,'reserved');
        type('🌊'.repeat(81));check(done().disabled,'long');
        type('🌊'.repeat(80));check(!done().disabled,'graphemes');
        type(' 清晨散步 ');check(done().disabled,'duplicate');
        $('#sheet [data-action=useExisting]').click();
        document.querySelectorAll('#sheet label input')[1].click();
        $('#sheet [data-action=newList]').click();
        type(' 午后书房 ');done().click();
        check(state.lists.length===3 && state.lists.every(l=>l.online?.length===1),'assign');
        await save();
        open();
        $('#sheet .episode').click();
        await ready();
        check(page().entry?.kind==='artist' && page().items.length===2,'artist-link');
        action('goBack').click();
        open();
        await wait(()=>$('#sheet label input')?.dataset.native==='check','native-selection');
      }
    }
    document.title='TEST-PASS '+stage;
  }catch(error){
    console.error(error.stack);
    document.title='TEST-FAIL '+stage+' '+error.message;
  }
})();
