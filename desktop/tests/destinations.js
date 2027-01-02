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
    let queries=0,uploads=0,collectionCalls=0,libraryCalls=0;
    const host=call;
    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return stage==='music-cloud'?'yes':'no';
      if(op==='login' && stage==='music-history')return 'waiting';
      if(op==='contextMenu'){
        const {anchor,items}=JSON.parse(data);
        const index=items.findIndex(item=>item.text===t('parts'));
        check(anchor===$('.episode').key && index>=0 && items.some(item=>item.text===t('play')) &&
          items.some(item=>item.text===t('favorites')||item.text===t('favoriteOff')),'video-menu');
        return String(index);
      }
      if(op==='catalog'){
        const request=JSON.parse(data),{op:key,fields}=request;
        const sample=sampleCatalog(request);
        if(key==='videos')queries++;
        if(key==='uploads'){
          uploads++;
          if(stage==='bili-creator' && uploads===2)return JSON.stringify({code:-352});
          sample.data.page.count=31;
          if(fields.pn==='2')sample.data.list.vlist[0].bvid='BV1000000099';
        }
        if(key==='collection' && stage==='music-recommended'){
          collectionCalls++;
          if(collectionCalls===1)return JSON.stringify({code:500});
          if(collectionCalls===2)return JSON.stringify({code:200,playlist:{id:fields.id,name:'空歌单',tracks:[]}});
        }
        if(key==='profile')return JSON.stringify({code:200,account:{id:18}});
        if(key==='mine'){
          libraryCalls++;
          if(libraryCalls===1)return JSON.stringify({code:500});
          if(libraryCalls===2)return JSON.stringify({code:200,playlist:[]});
          const lists=sampleCatalog({op:'recommendedLists',fields:{}}).result;
          lists[0].specialType=5;lists[0].name='我喜欢的音乐';lists[2].subscribed=true;
          lists.push({id:606,name:'晨间收听与傍晚散步'.repeat(10)});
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
      $('main').scrollTop=112;
      action('hotVideos').click();
      check(page().items.length===5,'hot');
      action('biliSearch').click();
      check($('main').scrollTop===112 && queries===1 && page().items===results && $('#videoId').value==='城市','restore-search');
      $('.siteSearch [data-action=erase]').click();
      check($('#videoId') && !$('.episode'),'clear');
      searchVideos('城市');
      await ready();
      if(stage==='bili-creator' || stage==='bili-uploads'){
        action('creatorSearch').click();
        await ready();
        const creators=page().items;
        $('main').scrollTop=73;
        $('.episode').click();
        check($('aside').hidden && $('#heading [data-action=goBack]') && !$('.siteHeading'),'creator-loading');
        if(stage==='bili-creator'){
          await wait(()=>page().failed==='uploadsDenied' && action('retryLyrics'),'manual-retry');
          check(page().items.length===1 && !action('more') && uploads===2,'preserve-uploads');
          action('retryLyrics').click();
        }
        const expected=stage==='bili-creator'?3:2;
        await wait(()=>uploads===expected && page().items?.length===2,'visible-footer');
        await ready();
        check(!page().more && page().entry.title==='海岸观察室','creator');
        check($('#heading strong').textContent==='海岸观察室' && !$('.biliTabs') && !$('.siteSearch') &&
          $('#tools [data-action=pinCreator]') && $('#tools [data-action=moreActions]') && !$('.siteHeading'),'creator-title');
        if(stage==='bili-creator'){
          receive({control:{event:'escape'}});
          check(!$('aside').hidden && $('#videoId').value==='城市' && $('main').scrollTop===73 &&
            page().scope==='creatorSearch' && page().items===creators && creators.length===5,'back');
          $('.episode').click();
          await wait(()=>page().items?.length===2,'cached-creator');
          action('goBack').click();
          check(page().items===creators && uploads===expected,'cached-back');
        }
      }else if(stage==='bili-parts'){
        check($('.line').children.length===1 && !action('parts'),'video-actions-in-menu');
        receive({control:{id:$('.episode').key,event:'context'}});
        await wait(()=>page().entry?.kind==='video','parts-via-menu');
        await ready();
        check(page().entry.title.startsWith('P1') && page().parts?.length===3 && document.querySelectorAll('.episode').length===3,'parts');
      }
    }else if(stage==='music-recommended'){
      action('recommendedLists').click();
      await ready();
      check($('.episode small').textContent==='7','count');
      check($('aside').hidden && !$('.musicTabs') && !$('.siteSearch') && $('#heading [data-action=goBack]'),'destination');
      $('.episode').click();
      await wait(()=>action('retryLyrics') && content.textContent.includes(t('cloudListError')),'collection-failed');
      check(!content.querySelector('[data-action=openSite]'),'native-retry');
      action('retryLyrics').click();
      await wait(()=>content.textContent.includes(t('noTracks')),'empty-tracks');
      action('goBack').click();
      check(page().items.length===3,'back-after-retry');
      $('.episode').click();await ready();
      check(page().items.length===7,'open');
      action('goBack').click();
      check(page().items.length===3,'back');
      receive({control:{event:'escape'}});
      check(!$('aside').hidden && $('.musicTabs') && action('recommendedLists'),'restore-directory');
      action('recommendedLists').click();await ready();
    }else if(stage==='music-cloud'){
      action('mine').click();
      $('#tools [data-action=cloudPlaylists]').click();
      await wait(()=>action('retryLyrics') && content.textContent.includes(t('cloudLibraryError')),'personal-failed');
      action('retryLyrics').click();
      await wait(()=>content.textContent.includes(t('emptyCloudLibrary')),'personal-empty');
      action('goBack').click();
      check(musicTab==='mine','return-after-retry');
      $('#tools [data-action=cloudPlaylists]').click();
      await ready();
      check($('.episode').dataset.destination==='personal' && page().items[2].subscribed,'personal');
      check(page().items[3].title.length>64 && document.querySelectorAll('.episode').length===4,'long-title');
      $('.episode').click();await ready();
      check(content.textContent.includes(t('trackLimit')),'limit');
      action('goBack').click();
      action('goBack').click();
      check(musicTab==='mine' && $('.categoryTabs'),'restore-mine');
      action('cloudPlaylists').click();await ready();
    }else if(stage==='music-history'){
      state.lists=[]; // Same fixture as SwiftUI, before the first custom playlist.
      const songs=parseCloud(sampleCatalog({op:'songs',fields:{s:''}}).result.songs);
      const video=siteItem('video','BV1000000001','视频');
      current=songs[0];sourceList=songs;
      state.history=[...songs,video,guide];state.siteRecent=[songs[1],video];
      state.favorites=[video,songs[2]];
      action('mine').click();
      action('cloudPlaylists').click();
      await wait(()=>sheet.open && $('.qrLogin'),'guest-login');
      receive({control:{event:'escape'}});
      check(!sheet.open && musicTab==='mine' && $('.categoryTabs'),'cancel-guest-login');
      const filter=key=>$('.categoryTabs [data-action='+key+']').click();
      filter('musicQueue');
      check(document.querySelectorAll('.episode').length===7,'music-queue');
      filter('recent');
      $('#content [data-action=clearMusicHistory]').click();
      $('#sheet [data-action=clearMusicHistory]').click();
      check(state.history.length===2 && state.history[0]===video && state.history[1]===guide &&
        state.siteRecent.length===1 && state.siteRecent[0]===video && sourceList===songs,'clear-only-music');
      filter('favorites');
      check(document.querySelectorAll('.episode').length===1,'music-favorites');
      state.history=[...songs,video,guide];
      filter('recent');
      action('songFilter').click();
      const field=$('.musicBody input');
      field.value=songs[0].title;field.oninput();
      check(document.querySelectorAll('.episode').length===1,'filter-history');
      action('songFilter').click();
      check(document.querySelectorAll('.episode').length===7,'restore-history');
      action('selected').click();
      check(action('allSelected') && action('addList').disabled,'batch-history');
      action('cancel').click();
      updateControls();
    }else if(stage==='music-mine'){
      check(state.lists.length===3 && state.lists.every(l=>l.items.length===1 && l.online.length===1),'restart');
      check(state.sitePins.some(e=>e.kind==='artist' && e.id==='300'),'artist-restart');
      action('mine').click();
      const choose=name=>$('.categoryTabs').children.find(c=>c.textContent===name).click();
      choose(state.lists[0].name);
      $('.line [data-action=moreActions]').click();
      const first=$('#sheet label input');
      check(first.checked,'preselected');
      first.click();
      $('#sheet [data-action=done]').click();
      check(!state.lists[0].items.length && !state.lists[0].online.length && state.lists[1].items.length===1,'remove-one');
      choose(state.lists[1].name);
      check(!action('moveUp') && !action('moveDown'),'single-track-order');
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
        open();
        const follow=()=>$('#sheet [data-action=followArtist]');
        follow().click();
        $('#sheet [data-action=unfollowArtist]').click();
        check(!state.sitePins.some(e=>e.kind==='artist' && e.id==='300'),'unfollow');
        follow().click();
        await save();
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
