// Injected only into a temporary unpack. Never obtain a login URL or contact a provider.
(async()=>{
  const stage='INTERACTION_STAGE';
  const sleep=ms=>new Promise(resolve=>setTimeout(resolve,ms));
  const check=(test,why)=>{if(!test)throw Error(why);};
  async function wait(test,why){
    for(let i=0;i<180;i++){if(test())return;await sleep(50);}
    throw Error(why);
  }
  try{
    await wait(()=>$('.tile'),'ready');
    const host=call;
    let refreshes=0,cancels=0;
    async function sliderFixture(url){
      const {origin}=new URL(url);
      const page=await (await fetch(url)).text();
      check(page.includes("gt:'sample'")&&!page.includes('13000000000'),'browser-scope');
      check((await fetch(origin+'/unknown')).status===404,'route');
      const post=from=>fetch(url,{method:'POST',headers:{'content-type':'application/json',origin:from},
        body:JSON.stringify({challenge:'completed',validate:'test-proof',seccode:'test-only'})});
      check((await post('https://example.invalid')).status===403,'origin');
      check((await post(origin)).status===204,'return');
      return 'ok';
    }
    let sent=0,attempts=0,hold=false,held;

    let transfer;
    call=async(op,data,progress)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return 'no';
      if(op==='login'){
        const {cmd,url,code,tel,challenge,validate}=JSON.parse(data);
        if(cmd==='sms-begin')return JSON.stringify({gt:'sample',challenge:'fixture'});
        if(cmd==='sms-browser'){
          if(hold){held=url;return 'ok';}
          return sliderFixture(url);
        }
        if(cmd==='sms-send'){
          check(tel==='13000000000'&&challenge==='completed'&&validate==='test-proof','verified');
          sent++;
          return sent===1?'rejected:86005':'sent';
        }
        if(cmd==='sms-code')return ++attempts===1?'wrong-code':code==='111111'?'saved':'rejected';
        if(cmd==='cancel'){cancels++;return 'ok';}
        if(cmd==='begin')return 'https://example.invalid/preview/'+(++refreshes);
        if(cmd==='poll')return 'waiting';
      }
      if(stage==='channel-detail' && op==='download' && data==='https://example.invalid/0.wav'){
        await new Promise((resolve,reject)=>{transfer={progress,resolve,reject};});
        return JSON.stringify({id:'episode-test',size:30,uri:'file:///episode-test'});
      }
      if(stage==='channel-detail' && op==='delete' && data==='episode-test')return 'ok';
      if(op==='catalog')return JSON.stringify(sampleCatalog(JSON.parse(data)));
      if(['website','feed','browser','login','playback','cover','download'].includes(op))throw Error('offline-only');
      return host(op,data);
    };
    Object.assign(state.prefs,{fontScale:100,art:false,language:'zh-Hans',collapsed:false});
    state.tracks=[];
    localize();
    tab='library';musicTab='online';musicSource='netease';
    const bili=stage.startsWith('bili-');
    if(!stage.startsWith('discover-'))library(bili?'bilibili':'music');
    if(stage.startsWith('discover-')){
      stop();
      state.feeds=[];state.history=[];state.played=[];state.searches=[];
      Object.assign(state.prefs,{onlineCatalog:false,categoryOrder:[],resumePreview:true,bilibili:true});
      const offline=call;
      const at=(box,key)=>box.querySelector('[data-action='+key+']');
      const send=(el,event,value)=>receive({control:{id:el.key,event,value}});
      let menu=0,videoPages=0,requests=0,position=0,reads=0;
      call=async(op,data)=>{
        if(op==='contextMenu'){
          menu=JSON.parse(data).items.length;
          return String(menu-1);
        }
        if(op==='playback'){
          const req=JSON.parse(data);
          if(req.cmd==='seek')position=req.value;
          return JSON.stringify({phase:'playing',position,duration:1200});
        }
        if(op==='reading'){
          const {key,action}=JSON.parse(data);
          const [kind,,url]=JSON.parse(key);
          check(action==='load'&&!url.includes('token'),'preview-scope');
          reads++;
          if(url.endsWith('1'))return kind==='chapters'?'{"chapters":[{"startTime":2,"title":"第二章 · 夜色里的海岸"}]}':'';
          return 'WEBVTT\n\n00:01.000 --> 00:03.000\n海浪从很远的地方来。\n\n00:04.000 --> 00:06.000\n海风吹过灯塔。\n\n00:07.000 --> 00:49.000\n未听到的内容。';
        }
        if(op==='feed'){
          requests++;
          check(data.startsWith('https://itunes.apple.com/search?'),'only-apple');
          return JSON.stringify({url:data,body:Buffer.from('{"results":[]}').toString('base64')});
        }
        if(op==='catalog'){
          const req=JSON.parse(data);
          check(req.op==='videos'&&req.fields.keyword==='海岸','keyword-scope');
          const page=++videoPages;
          return JSON.stringify({code:0,data:{numPages:2,result:[{bvid:'BV111111111'+page,title:'海岸线 · '+page,author:'沿途风景',duration:312}]}});
        }
        return offline(op,data);
      };
      tab='discover';discover('');
      await wait(()=>$('.guide')?.dataset.native==='media','first-run');
      check(!requests&&!videoPages&&!reads,'offline feed='+requests+' videos='+videoPages+' reads='+reads);
      if(stage==='discover-order'){
        send($('.categoryMenu'),'click');
        await wait(()=>sheet.querySelector('.categoryItem')?.dataset.native==='media','order-window');
        const rows=()=>sheet.querySelectorAll('.categoryItem');
        check(menu===7&&rows().length===6,'seed-categories');
        send(rows()[2],'queueDrop',rows()[0].key);
        check(rows()[2].textContent===t('0'),'category-drop');
        at(sheet,'cancel').click();
        check(!state.prefs.categoryOrder.length,'category-cancel');
        sortCategories(discoverGenres());
        sheet.querySelectorAll('[data-action=moveDown]')[0].click();
        at(sheet,'done').click();
        check(discoverGenres()[1]==='0'&&state.prefs.categoryOrder.length===genres.length,'category-save');
        state.prefs.onlineCatalog=true;
        sortCategories(discoverGenres());
        await wait(()=>sheet.querySelector('.categoryItem')?.dataset.native==='media','order-remount');
      }else if(stage==='discover-resume'){
        const feed='https://example.invalid/feed';
        state.history=Array.from({length:18},(_,i)=>({title:['山与海之间的一段旅程，在灯塔下等待日出','寻找安静的声音','沿着日落的方向','回家的航线'][i]||'风景 '+i,
          media:'https://example.invalid/audio/'+i,source:feed,show:'岛屿来信',position:30+i*8,total:1200,updated:200-i})).reverse();
        state.history.push({media:'skip',position:96,total:100,updated:900});
        check(!permitsResumeHint({...state.history[0],media:feed+'?token=private'})&&
          !permitsResumeHint({...state.history[0],source:feed+'?api_key=x'}),'private');
        check(!previousSentence('00:00.000 --> 00:03.000\nEarlier.',64),'stale-cue');
        discover('');
        const first=()=>$('.resume');
        await wait(()=>$('.previewLine')&&content.textContent.includes('第二章')&&first()?.dataset.native==='media','preview');
        check(first().dataset.media.endsWith('/0')&&first().textContent.includes('海风吹过灯塔。')&&!content.textContent.includes('未听到'),'preview-boundary');
        check(content.textContent.includes('第二章'),'chapter-fallback');
        at(content,'resumeNext').click();
        check(first().dataset.media.endsWith('/1'),'arrow');
        at(content,'resumePrev').click();
        await wait(()=>first()?.dataset.native==='media','before-swipe');
        receive({control:{id:0,event:'page',value:1}});
        await wait(()=>first()?.dataset.native==='media'&&first().dataset.media.endsWith('/1'),'swipe');
        receive({control:{id:0,event:'page',value:-1}});
        await wait(()=>first()?.dataset.media.endsWith('/0'),'swipe-back');
        $('.resumeRewind').click();
        await wait(()=>position===20&&audio.playing,'rewind');
        $('.resumeTime').click();
        check(position===30&&!audio.paused,'play-at');
        stop();
        state.history[0].position=30;
        at(content,'resumeHintOff').click();
        check(!$('.previewLine')&&state.prefs.resumePreview===false,'preview-off');
        at(content,'resumeHintOn').click();
        await wait(()=>$('.previewLine'),'preview-on');
      }else if(stage!=='discover-guide'){
        const trimmed=normalizedSearches([' x ','x',null,' ','海'.repeat(120),...Array.from({length:30},(_,i)=>String(i))]);
        check(trimmed.length===20&&trimmed[0]==='x'&&trimmed[1].length===100,'history-limit');
        const terms=['海岸','城市夜航','周末访谈','山间回声'];
        state.searches=terms.slice();
        const field=$('#query');
        await wait(()=>field.dataset.native==='search','field');
        send(field,'focus');
        at(content,'delete').click();
        check(!state.searches.includes('海岸')&&state.searches.length===3,'remove-one');
        at(content,'erase').click();
        check(sheet.prompt.title===t('clearSearchPrompt')&&state.searches.length===3,'confirm-first');
        sheet.close();
        at(content,'erase').click();
        sheet.prompt.confirm.click();
        check(!state.searches.length&&$('.guide'),'clear-history');
        state.searches=terms.slice();
        searchHistory();
        if(stage==='discover-history')await wait(()=>$('.searchAgain')?.dataset.native==='media','history');
        else{
          state.feeds=[{source:'https://example.invalid/rss',title:'声音日记',episodes:[{title:'海岸散步',media:'https://example.invalid/local',duration:1600}]}];
          state.prefs.onlineCatalog=true;
          $('.searchAgain').click();
          await wait(()=>requests===2&&$('.channelEpisode')?.dataset.native==='media','local-result');
          check(!videoPages&&state.searches.length===4,'explicit-bili');
          const videos=()=>at(content,'includeVideos');
          videos().click();
          await wait(()=>videoPages===1&&videos().textContent===t('moreVideos'),'bili-first');
          videos().click();
          await wait(()=>document.querySelectorAll('.channelEpisode').length===3,'bili-second');
          check(requests===2&&videos().hidden&&videoPages===2,'no-apple-refetch');
        }
      }
    }else if(stage.startsWith('radio-')){
      stop();
      state.stations=[];
      Object.assign(state.prefs,{radio:true,onlineCatalog:false});
      const offline=call;
      let probes=0,feeds=0,menu=0,release;
      const url='https://example.invalid/live';
      call=async(op,data)=>{
        if(op==='contextMenu'){
          check(JSON.parse(data).items.length===2,'radio-menu');
          return String(menu);
        }
        if(op==='stationHead'){
          probes++;
          if(data===url+'/slow')await new Promise(resolve=>release=resolve);
          return JSON.stringify({type:data===url||data===url+'/slow'?'audio/mp4':'text/html',name:'城市之声'});
        }
        if(op==='feed'){
          feeds++;
          const term=new URL(data).searchParams.get('name');
          if(term==='old')await new Promise(resolve=>release=resolve);
          if(term==='retry'&&feeds<=2)throw Error('offline');
          const items=(term?['城市电台','城市之夜']:['晨间新闻','声音漫游','周末访谈']).map((name,i)=>({
            name:term==='old'?'stale':name,url_resolved:url+i,countrycode:'CN',stationuuid:'fixture'+i}));
          return JSON.stringify({url:data,body:Buffer.from(JSON.stringify([...items,items[0],{name:'bad',url:'file:///tmp'}])).toString('base64')});
        }
        return offline(op,data);
      };
      const send=(el,event,value)=>receive({control:{id:el.key,event,value,revision:el.revision}});
      const field=()=>content.querySelector('input');
      const mine=()=>content.querySelector('.myStation');
      const commandIn=(parent,key)=>parent.querySelectorAll('button').find(b=>b.dataset.action===key);
      const editReady=()=>sheet.open&&sheet.querySelector('input')?.dataset.native==='search';
      library('radio');
      await wait(()=>field()?.dataset.native==='search','radio-mounted');
      check(!feeds&&content.textContent.includes(t('stationEmpty')),'offline-first');
      if(stage==='radio-search'){
        if(process.platform==='win32'){
          // The unattended Windows desktop posts characters directly to the
          // native EDIT. Exercise the shortcut routing before sending them.
          receive({control:{event:'shortcut',value:'f'}});
          check(focusId===field().key,'radio-find');
        }else{
          let focused=false;
          field().onfocus=()=>{focused=true;};
          document.title='TEST-FIND-RADIO';
          await wait(()=>focused,'radio-native-focus');
          field().onfocus=null;
        }
        document.title='TEST-ENTRY-RADIO';
        await wait(()=>field()?.value==='city' && radioPage.term==='city','radio-input');
        document.title='TEST-RADIO-CLEAR';
        await wait(()=>field()?.value==='' && !radioPage.term,'radio-clear');
        check(!feeds && section==='radio','radio-shortcuts-offline');
        document.title='TEST-WAIT-radio';
      }
      send(field(),'enter','retry');
      await wait(()=>radioPage.results?.error,'radio-failure');
      commandIn(content,'retryLyrics').click();
      await wait(()=>radioPage.results?.items?.length===2,'radio-retry');
      send(field(),'enter','old');
      await wait(()=>release,'hold-search');
      send(field(),'enter','城市');
      await wait(()=>radioPage.results?.term==='城市'&&radioPage.results.items?.length===2,'radio-search');
      release();
      await sleep(40);
      check(!content.textContent.includes('stale'),'late-radio');
      send(field(),'input','城市音乐');
      check(content.textContent.includes('城市之夜'),'radio-keep-submitted');
      send(field(),'input','城市');
      content.querySelector('.stationCopy').click();
      check(state.stations.length===1 && !audio && content.querySelector('.stationCopy').disabled,'copy-only');
      library('favorites');library('radio');
      check(field().value==='城市'&&mine()&&content.textContent.includes('城市之夜'),'radio-return');
      await wait(()=>mine()?.dataset.native==='media','station-mounted');
      send(mine(),'context');
      await wait(editReady,'radio-edit');
      const inputs=()=>sheet.querySelectorAll('input');
      send(inputs()[0],'input','城市之声');
      send(inputs()[2],'input','https://example.invalid/logo.png');
      sheet.querySelector('select').value='talk';
      send(inputs()[0],'enter','城市之声');
      check(!probes&&!sheet.open&&state.stations[0].group==='talk','edit-no-probe');
      const payload=backup();
      state.stations=[];
      state.stations=mergeBackup(payload).stations;
      const restored=state.stations[0];
      check(restored.stationSource==='directory'&&restored.stationId==='rb:fixture0'&&restored.show==='CN'&&
        restored.group==='talk'&&restored.art.endsWith('logo.png'),'station-backup');
      library('radio');
      commandIn($('#tools'),'stationAdd').click();
      await wait(editReady,'radio-add');
      check(commandIn(sheet,'save').disabled,'blank-station');
      send(inputs()[1],'enter','file:///tmp');
      check(sheet.textContent.includes(t('stationUrl')),'station-url');
      send(inputs()[1],'enter',restored.media);
      check(sheet.textContent.includes(t('stationDuplicate'))&&!probes,'duplicate');
      send(inputs()[1],'enter',url+'/bad');
      await wait(()=>sheet.textContent.includes(t('stationFailed')),'station-html');
      release=null;
      send(inputs()[1],'enter',url+'/slow');
      await wait(()=>release&&commandIn(sheet,'save').disabled,'station-pending');
      send(inputs()[1],'input',url);
      release();
      await new Promise(resolve=>setImmediate(resolve));
      check(sheet.open&&state.stations.length===1&&!commandIn(sheet,'save').disabled,'late-station-probe');
      send(inputs()[1],'enter',url);
      await wait(()=>state.stations.length===2&&mine()?.dataset.native==='media','station-saved');
      check(state.stations[0].title==='城市之声'&&probes===3,'station-icy');
      menu=1;
      send(mine(),'context');
      await wait(()=>sheet.prompt?.confirm,'remove-prompt');
      check(state.stations.length===2&&sheet.prompt.message.includes('城市之声'),'delete-confirm');
      sheet.prompt.confirm.click();
      check(state.stations.length===1,'delete-one');
      notice();
      if(stage==='radio-home'){
        await wait(()=>field()?.dataset.native==='search','radio-return');
        commandIn(content,'erase').click();
        commandIn(content,'popular').click();
        await wait(()=>radioPage.hot?.items?.length===3,'popular');
        check(content.textContent.includes(t('station'))&&field().value==='','clear-search');
        const history=state.history.length;
        const fixture=call;
        let phase='playing';
        call=async(op,data)=>op==='playback'?JSON.stringify({phase,position:8,duration:45}):fixture(op,data);
        mine().click();
        await wait(()=>audio?.playing,'radio-playing');
        check(current.live&&current.show===t('live')&&sourceList.length===1&&$('#seek').disabled,'radio-controls');
        remember();
        check(state.history.length===history,'live-no-history');
        phase='paused';
        mine().click();
      }else if(stage==='radio-edit'){
        menu=0;
        await wait(()=>mine()?.dataset.native==='media','edit-return');
        send(mine(),'context');
        await wait(editReady,'edit-again');
      }
    }else if(stage.startsWith('queue-')){
      stop();
      Object.assign(state.prefs,{mode:'order',scene:'daily',favoritesMode:'order'});
      state.prefs.layouts.daily=['discover','inbox','music','library'];
      const feed={source:'https://example.invalid/sample',title:'余音手记',
        episodes:['清晨的街道','听一场雨','山谷里的回声','夜晚的风'].map((title,i)=>({
          title,media:'https://example.invalid/'+i+'.wav',duration:1080}))};
      state.feeds=[feed];
      const [a,b,c,d]=feedEntries(feed);
      state.favorites=[a,b,c,d];
      const extra={title:'旅途中的声音',show:'声音日记',media:'https://example.invalid/extra.wav'};
      const offline=call;
      let phase='playing';
      call=async(op,data)=>op==='playback'?JSON.stringify({phase,position:1,duration:1080}):offline(op,data);
      const live=()=>audio?.playing;
      const end=async()=>{
        const old=audio;
        phase='ended';
        await old.poll();
        phase='playing';
      };
      const setup=()=>{
        current=a;
        sourceList=Object.assign([a,b,c,d],{shelf:'favorites'});
        state.queue=[extra,b,d];
        library('queue');
        updateControls();
      };
      const controls=()=> (sheet.open?sheet:content);
      const rows=()=>controls().querySelectorAll('.queueEpisode');
      const mounted=()=>rows()[0]?.dataset.native==='media';
      const send=(el,event,value)=>receive({control:{id:el.key,event,value}});
      setup();
      await wait(mounted,'queue-mount');
      check(content.textContent.includes(t('favorites')+' · '+c.title),'reserved');
      const stale=rows()[0];
      if(typeof nativeQueueDrag!=='undefined'){
        document.title='TEST-QUEUE-DRAG';
        await wait(()=>state.queue[2]===extra,'native-queue-drop');
        check(!audio,'drag-does-not-play');
      }else send(rows()[2],'queueDrop',stale.key);
      check(state.queue[2]===extra && state.queue[0]===b,'reorder');
      await wait(mounted,'queue-redraw');
      send(rows()[0],'queueDrop',stale.key);
      check(state.queue[0]===b,'stale-drag');
      send(rows()[1],'queueRemove');
      check(state.queue.length===2 && state.queue[1]===extra,'remove');
      showQueue();
      await wait(mounted,'queue-panel');
      const clear=()=>sheet.querySelector('[data-action=clearQueue]').click();
      clear();
      send(sheet.prompt.confirm,'prompt',null);
      check(sheet.open && rows().length===2 && state.queue.length===2,'cancel-clear');
      clear();
      send(sheet.prompt.confirm,'prompt','');
      check(sheet.open && sheet.textContent.includes(t('emptyManual')) && !state.queue.length,'confirm-clear');
      sheet.close();
      setup();
      showQueue();
      sheet.querySelector('.queueCover').click();
      check(!sheet.open && view==='detail' && detail===feed,'open-channel');
      setup();
      state.prefs.favoritesMode='loop';
      check(continuationLabel()===t('loop')+' · '+d.title,'loop-preview');
      state.prefs.favoritesMode='shuffle';
      shuffledSource=sourceList;
      shuffledOrder=[a,d,c,b];
      check(continuationLabel().endsWith(t('unknownNext')),'shuffle-preview');
      state.queue=[extra,b];
      showQueue();
      rows()[0].click();
      check(state.queue.length===2,'keep-before-playing');
      await wait(live,'inserted');
      check(current.media===extra.media && state.queue.length===1 && adjacent(-1)===a,'manual-play');
      await end();
      await wait(live,'second');
      check(current.media===b.media && !state.queue.length && sourceList.shelf==='favorites','manual-advance');
      await end();
      await wait(live,'return');
      check(current.media===d.media && adjacent(1)===c && shuffledOrder.length===5,'shuffle-return');
      stop();
      state.prefs.favoritesMode='order';
      setup();
      state.queue=[extra,b];
      advance(1);
      await wait(live,'ordered');
      await end();
      await wait(live,'ordered-second');
      await end();
      await wait(live,'ordered-next');
      check(current.media===c.media && adjacent(1)===d && adjacent(-1)===b,'source-return');
      await wait(()=>$('.queueStop')?.dataset.native==='check','switch-mount');
      send($('.queueStop'),'click');
      check(sleepUntil===-1 && !content.querySelector('.queueNext'),'hide-preview');
      await end();
      check(sleepUntil===0 && current.media===c.media && content.querySelector('.queueNext'),'stop-once');
      stop();
      setup();
      if(stage!=='queue-library'){
        extra.title='旅途中的声音 · 从清晨第一班列车出发，听城市苏醒与远方山谷里的回声';
        library('favorites');
        await wait(()=>$('.episode')?.dataset.native==='media','underlying-list');
        await sleep(350);
        showQueue();
        await wait(mounted,'final-panel');
        if(stage==='queue-stop')send(sheet.querySelector('.queueStop'),'click');
      }
      await wait(mounted,'final-rows');
    }else if(stage==='channel-pick'||stage.startsWith('list-')){
      const originalLanguage=state.prefs.language;
      const feed={source:'https://example.invalid/sample',title:'余音手记',
        episodes:Array.from({length:64},(_,i)=>({
          title:['清晨的街道','听一场雨','山谷里的回声','夜晚的风'][i]||'收听笔记 '+(i+1),
          media:'https://example.invalid/'+i+'.wav',duration:1080+i*300,date:Date.UTC(2026,7,25-i)}))};
      const [a,b,c,d]=feedEntries(feed);
      state.feeds=[feed];
      state.favorites=[a,b,c,d];
      state.downloads=[b,c,d];
      state.history=[c,d,b,a].map(e=>({...e,updated:Date.now()}));
      state.queue=[b];
      Object.assign(state.prefs,{favoritesMode:'order',downloadsMode:'order',resumeShelf:''});
      state.prefs.scene='daily';
      state.prefs.layouts.daily=['discover','inbox','music','library'];
      const tool=key=>$('#tools [data-action='+key+']');
      function open(id){tab='library';library(id);}
      open('favorites');
      const base=state.prefs.mode;
      $('.shelfMode').click();
      check(state.prefs.favoritesMode==='loop' && !audio,'favorites-mode');
      open('downloads');
      check($('.shelfMode').dataset.action==='order','independent-downloads');
      $('.shelfMode').click();$('.shelfMode').click();
      check(state.prefs.mode===base && !audio,'no-global-change');
      state.prefs.resumeShelf='downloads';
      restorePlayback();
      check(sourceList.shelf==='downloads' && playbackMode()==='shuffle','restore-shelf');
      setPlaybackMode('order');
      check($('.shelfMode').dataset.action==='order','player-updates-shelf');
      const saved=normalize(JSON.parse(JSON.stringify(state)));
      check(saved.prefs.favoritesMode==='loop'&&saved.prefs.downloadsMode==='order','independent-save');
      // Inbox mode is changed from the player, without another toolbar item.
      go('inbox');
      const realSelect=select;
      let inboxList;
      try {
        select=(_,list)=>{inboxList=list;};
        $('.episodePlay').click();
      }finally{select=realSelect;}
      check(inboxList?.shelf==='inbox' && inboxList.length===64,'inbox-list');
      sourceList=inboxList;
      delete state.prefs.inboxMode;
      state.prefs.mode='loop';
      check(playbackMode()==='loop' && channelMode(feed)==='loop','legacy-global-mode');
      state.prefs.mode=base;
      setPlaybackMode('shuffle');
      check(state.prefs.inboxMode==='shuffle' && state.prefs.mode===base &&
        shelfMode('favorites')==='loop' && shelfMode('downloads')==='order','inbox-independent');
      check(queueContext(b).shelf==='inbox','inbox-queue-detour');
      state.prefs.resumeShelf='inbox';
      restorePlayback();
      check(sourceList.shelf==='inbox' && playbackMode()==='shuffle' &&
        sourceList[0].media===a.media && sourceList.length===64,'inbox-restore');
      state.prefs.resumeInboxFilters={onlyOffline:true};
      restorePlayback();
      check(!sourceList.length,'inbox-offline-no-online-fallback');
      state.prefs.resumeInboxFilters={hideFinished:true};
      const played=state.played;
      state.played=[a.media,c.media];
      restorePlayback();
      check(sourceList.length===63 && sourceList[0].media===b.media &&
        findEntry(sourceList,current),'inbox-keep-current');
      state.played=played;
      delete state.prefs.resumeInboxFilters;
      state.feeds=[];
      restorePlayback();
      check(!sourceList.length && playbackMode()===base,'inbox-missing-feed');
      state.feeds=[feed];
      stop();
      // Keep the footer exit animation out of the still images.
      await sleep(1100);
      // Exercise the compact toolbar and its native menu dispatch without opening a popup.
      state.prefs.language='fr';localize();
      open('recent');
      const send=call;
      call=async(op,data)=>{
        if(op!=='contextMenu')return send(op,data);
        const {items}=JSON.parse(data);
        check(items.length===2 && items[0].enabled && !items[1].enabled,'compact-commands');
        return '0';
      };
      tool('multi').click();
      $('.pickCount').click();
      await wait(()=>$('.episodeCheck')?.checked,'compact-select');
      tool('done').click();
      call=send;
      state.prefs.language=locales[0];localize();
      open('recent');
      const chooseRange=value=>{
        const select=tool('historyRange');
        select.value=value;select.onchange();
      };
      for(const value of ['week','month']){
        chooseRange(value);
        check(!tool('clearMusicHistory'),'history-no-partial-clear');
      }
      chooseRange('all');
      tool('clearMusicHistory').click();
      check(sheet.prompt.title===t('clearHistoryPrompt')&&sheet.prompt.message===t('clearHistoryNote'),'history-warning');
      sheet.close();
      open('queue');
      tool('clearQueue').click();
      check(sheet.prompt.title===t('clearQueuePrompt')&&sheet.prompt.message===t('clearQueueNote'),'queue-warning');
      sheet.close();
      check(state.history.length===4 && state.queue.length===1,'cancel-keeps-items');
      open('recent');
      tool('multi').click();
      $('.episode').click();
      check(!tool('historyRange') && !tool('clearMusicHistory') && !sheet.open && !audio && $('.episodeCheck').checked && !$('.channelLink'),'row-does-not-play');
      open('favorites');
      tool('multi').click();
      check(!$('.episodeCheck').checked && tool('queueAdd').disabled,'no-shared-picks');
      $('.episodeCheck').click();
      const filter=$('.episodeFilter');
      filter.value=b.title;filter.oninput();
      tool('allSelected').click();
      check(tool('allSelected').disabled && $('.episodeCheck').checked,'select-filtered');
      tool('queueAdd').click();
      check(state.queue.length===2 && state.queue[0]===b && state.queue[1]===a,'deduplicate-in-order');
      tool('multi').click();
      $('.episode').click();tool('queueAdd').click();
      check(state.queue.length===2 && $('#notice').textContent===t('episodesQueued'),'no-duplicates');
      go('inbox');
      tool('multi').click();
      $('#content [data-action=more]').click();
      const checks=document.querySelectorAll('.episodeCheck');
      check(checks.length===64,'selection-page');
      checks[63].click();
      tool('done').click();
      check(!$('.episodeCheck') && document.querySelectorAll('.episode').length===64,'done-keeps-page');
      state.prefs.language=originalLanguage;localize();
      if(stage==='channel-pick'){
        current=a;state.played=[];updateControls();
        tab='library';showFeed(feed);
        tool('multi').click();
        const field=$('#content input');
        check(field.hidden,'channel-no-empty-search');
        $('.episode').click();
        tool('episodeResults').click();
        check(!field.hidden,'channel-reveal-search');
        tool('episodeResults').click();
        check(field.hidden && $('.episodeCheck').checked,'channel-preserve-picks');
        document.querySelectorAll('.episodeCheck')[2].click();
        await wait(()=>$('.episodeCheck')?.dataset.native==='check','native-checkbox');
        check(!$('.episodePlay')&&!$('.episodeFile')&&!sheet.open&&!audio,'no-row-actions');
      }else{
        const id=stage.slice(5);
        if(id==='inbox')go('inbox');else open(id);
        await wait(()=>$('.episodePlay')?.dataset.native==='media','row-play');
        if(id==='recent')await wait(()=>tool('historyRange')?.dataset.native==='choice','history-menu');
        if(id==='downloads')check($('[data-action=eraseFile]'),'delete-download');
        if(id==='favorites')check($('[data-action=favoriteOff]'),'unfavorite');
      }
    }else if(stage==='channel-transfers'){
      const feed={source:'https://example.invalid/feed',title:'余音手记',author:'余音编辑部',
        episodes:['清晨的街道','听一场雨','山谷里的回声','夜晚的风'].map((title,i)=>({
          title,media:'https://example.invalid/'+i+'.wav',live:i===3,duration:1080+i*300,date:Date.UTC(2026,7,25-i*7)}))};
      const [first,second,third]=feedEntries(feed);
      state.feeds=[feed];
      state.downloads=[{...third,id:'episode-test'}];
      current=null;updateControls();
      jobs.set(first.media,{percent:62});
      jobs.set(second.media,{percent:-1});
      showFeed(feed);
      const buttons=Array.from(document.querySelectorAll('.episodeFile'));
      await wait(()=>buttons.length===4 && buttons.every(b=>b.dataset.native==='media'),'transfer-buttons');
      check(buttons.map(b=>b.disabled?1:0).join('')==='1101','transfer-disabled');
      check(buttons[0].title.includes('62%') && buttons[1].title===t('downloading') &&
        buttons[2].title===t('fileSaved') && buttons[3].title===t('fileUnavailable'),'transfer-labels');
    }else if(stage==='channel-empty'||stage==='channel-unavailable'){
      const source='https://example.invalid/empty';
      const show={source,title:'余音手记',author:'余音编辑部'};
      const rss=body=>'<rss><channel><title>'+show.title+'</title><author>'+show.author+'</author>'+body+'</channel></rss>';
      const unavailable='<html><channel/></html>';
      let response=unavailable;
      const offline=call;
      call=async(op,data)=>{
        if(op==='feed' && data===source)
          return JSON.stringify({url:data,body:Buffer.from(await response).toString('base64')});
        if(op==='save')return 'ok';
        return offline(op,data);
      };
      state.feeds=[];state.history=[];current=null;updateControls();
      await openFeed(show,true);
      check(!state.feeds.length && detail.unavailable,'channel-invalid-subscription');
      response=rss('');
      const retry=()=>$('.libraryBlank [data-action=retryLyrics]').click();
      retry();
      await wait(()=>state.feeds.length===1 && !detail.unavailable,'channel-retry-subscribe');
      check($('.libraryBlank').textContent.includes(t('feedEmpty')),'channel-valid-empty');
      response=rss('<item><title>清晨</title><enclosure url="https://example.invalid/offline.wav" type="audio/wav"/></item>');
      retry();
      await wait(()=>$('.episode'),'channel-recovered');
      const saved=state.feeds[0];
      for(response of [unavailable,rss('')]){
        await openFeed(show,false,true);
        check(state.feeds[0]===saved && $('.episode') && $('.channelOffline'),'channel-retain-cache');
      }
      let release;
      response=new Promise(resolve=>{release=resolve;});
      const late=openFeed(show,false,true);
      library('favorites');
      release(rss(''));
      await late;
      check(view==='library' && !$('.summary'),'channel-ignore-late');
      state.feeds=[];
      response=stage==='channel-empty'?rss(''):unavailable;
      await openFeed(show);
      check($('.libraryBlank').textContent.includes(t(stage==='channel-empty'?'feedEmpty':'feedUnavailable')),'channel-result');
    }else if(stage==='channel-detail'){
      const feed={source:'https://example.invalid/feed',title:'余音手记',author:'余音编辑部',
        summary:'从一段声音开始，听见日常里的细节。每一期节目分享一次录音背后的故事。',
        episodes:['清晨的街道','听一场雨','山谷里的回声','夜晚的风'].map((title,i)=>({
          title,media:'https://example.invalid/'+i+'.wav',duration:1080+i*300,date:Date.UTC(2026,7,25-i*7)}))};
      state.feeds=[feed];
      state.listenStats=[{key:feed.source,perDevice:{device:3720000}}];
      state.downloads=[];
      state.prefs.scene='daily';
      state.prefs.layouts.daily=['discover','inbox','music','library'];
      showFeed(feed);
      const mode=()=>$('.channelMode');
      const oldMode=state.prefs.mode;
      check(mode().dataset.action==='order','channel-default');
      mode().click();
      check(!audio && state.prefs.mode===oldMode && feed.playMode==='loop','mode-does-not-play');
      const snapshot=normalize(JSON.parse(JSON.stringify(state)));
      check(snapshot.feeds[0].playMode==='loop','channel-persistence');
      const previous=sourceList;
      sourceList=Object.assign(feedEntries(feed),{channel:feed});
      check(playbackMode()==='loop','channel-playback');
      setPlaybackMode('shuffle');
      check(feed.playMode==='shuffle' && state.prefs.mode===oldMode,'channel-player-mode');
      sourceList=previous;
      refreshView();
      check(mode().dataset.action==='shuffle','channel-restore');
      mode().click();
      check(channelMode(feed)==='order','channel-cycle');
      const search=$('#tools [data-action=episodeResults]');
      search.click();
      const field=$('#content input');
      field.value='清晨';field.oninput();
      check(document.querySelectorAll('.episode').length===1,'channel-filter');
      search.click();
      check(document.querySelectorAll('.episode').length===4 && field.hidden,'channel-reset');
      check($('.episodePlay') && $('.episodeFile').dataset.action==='download','channel-actions');
      $('.episodeFile').click();
      await wait(()=>transfer && $('.episodeFile').disabled,'unknown-length');
      check(describe($('.episodeFile')).transfer===-1,'episode-wait-length');
      transfer.progress(40);
      transfer.progress(20);
      transfer.progress(100);
      check(describe($('.episodeFile')).transfer===40 && $('.episodeFile').title.includes('40%'),'episode-progress');
      transfer.reject(Error('partial'));
      await wait(()=>!$('.episodeFile').disabled,'episode-retry');
      check(!state.downloads.length && $('.episodeFile').dataset.action==='download','episode-partial');
      transfer=null;
      $('.episodeFile').click();
      await wait(()=>transfer,'episode-restart');
      transfer.progress(62);
      showFeed(feed);
      check($('.episodeFile').disabled && describe($('.episodeFile')).transfer===62,'episode-progress-remount');
      transfer.resolve();
      await wait(()=>$('.episodeFile')?.dataset.action==='eraseFile','episode-downloaded');
      check(!$('.episodeFile').disabled && describe($('.episodeFile')).savedEpisode,'episode-ready');
      $('.episodeFile').click();
      check(sheet.open && sheet.prompt && state.downloads.length===1,'episode-confirm');
      receive({control:{id:sheet.prompt.confirm.key,event:'prompt',value:null}});
      check(!sheet.open && state.downloads.length===1,'episode-cancel');
      $('.episodeFile').click();
      receive({control:{id:sheet.prompt.confirm.key,event:'prompt',value:''}});
      await wait(()=>!state.downloads.length && $('.episodeFile')?.dataset.action==='download','episode-delete');
      $('.summary [data-action=pin]').click();
      check(!sheet.open && layout().length===5,'pin-direct');
      current=feedEntries(feed)[2];
      state.played=feed.episodes.slice(1,3).map(e=>e.media);
      updateControls();
      go(feed.navId);
      await wait(()=>$('.summary [data-action=removeRoute]')?.dataset.native==='media' &&
         $('.episodeFile')?.dataset.native==='media' && mode()?.dataset.native==='media','channel-native');
    }else if(stage==='local-empty'){
      await wait(()=>$('#musicSource')?.dataset.native==='media','online-tab');
      // Use an explicit paused podcast for comparison with NowPlayingBar.
      // The preceding channel tests may have left any episode in history.
      const sample=i=>({media:'https://example.invalid/bar/'+i+'.wav',title:'山谷里的回声',show:'余音手记',
        source:'https://example.invalid/sample',duration:120,total:120,position:35});
      current=sample(0);
      state.queue=[sample(1),sample(2)];
      sourceList=[current];
      updateControls();
      check($('#lineup').textContent==='2' && $('#back').disabled && !$('#next').disabled &&
        Number($('#seek').value)===35 && !audio,'bar-controls');
      const gestures=['SHORT','NEXT','NEXT2','EDGE','BACK'];
      for(const [i,expected] of ['online','local','mine','mine','local'].entries()){
        document.title='TEST-SWIPE-'+gestures[i];
        if(i===0 || i===3)await sleep(1100);
        await wait(()=>musicTab===expected && $('.musicTabs .active')?.dataset.native==='music','swipe-'+gestures[i]);
        check(!!$('#musicSource')===(expected==='online'),'menu');
        await sleep(250);
      }
      check($('.vinyl')?.dataset.native==='media' && content.textContent.includes('FLAC'),'local-empty');
      // A delayed reply for an old prompt may never confirm its replacement.
      let result='';
      ask('rename',v=>{result=v;},'Original');
      const stale=sheet.prompt.confirm.key;
      confirmAction('delete',()=>{result='removed';});
      receive({control:{id:stale,event:'prompt',value:'wrong'}});
      check(!result && sheet.open,'stale');
      receive({control:{id:sheet.prompt.confirm.key,event:'prompt',value:null}});
      check(!result && !sheet.open,'cancel');
      ask('rename',v=>{result=v;},'Original');
      receive({control:{id:sheet.prompt.confirm.key,event:'prompt',value:'  Updated  '}});
      check(result==='Updated' && !sheet.open,'submit');
    }else{
      const selector=bili?'#tools [data-action=biliLink]':'.siteSearch [data-action=scanCode]';
      await wait(()=>$(selector)?.dataset.native==='media','account');
      $(selector).click();
      const ready=()=>$('.qrLogin canvas')?.dataset.native==='picture';
      await wait(ready,'native-code');
      if(bili){
        const refresh=$('.qrLogin [data-action=qrRefresh]');
        check(!refresh.hidden,'refresh');
        refresh.click();
        await wait(ready,'new-code');
        check(refreshes===2 && cancels===1,'replace');
      }
      receive({control:{id:0,event:'escape'}});
      check(!sheet.open && cancels===refreshes,'dismiss');
      $(selector).click();
      await wait(ready,'reopen');
      $('.qrLogin p').textContent='离线样例 · 无法登录';
      check(!JSON.stringify(state).includes('example.invalid/preview'),'ephemeral');
      if(['bili-sms','bili-code','bili-refused'].includes(stage)){
        const click=key=>$('.qrLogin [data-action='+key+']').click();
        const entry=()=>$('.smsLogin input');
        const type=value=>receive({control:{id:entry().key,event:'input',value,revision:1}});
        click('smsTab');
        await wait(()=>entry()?.dataset.native==='search','sms-field');
        check(entry().placeholder===t('smsNumber') && entry().getAttribute('aria-label')===t('smsPhone') &&
          entry().parentNode.textContent.includes('+86'),'phone-label');
        check(cancels===refreshes,'stop-qr');
        type('10000000000');
        check($('.smsLogin .primary').disabled,'invalid-prefix');
        type('100');
        check($('.smsLogin .primary').disabled,'short-phone');
        type('13000000000');
        hold=true;
        click('smsNext');
        await wait(()=>held,'opened');
        click('scanCode');
        await wait(ready,'back-qr');
        check(!sent,'cancel-sms');
        hold=false;
        click('smsTab');
        await wait(()=>entry()?.dataset.native==='search','again');
        type('13000000000');
        click('smsNext');
        await wait(()=>$('.smsLogin p')?.textContent.includes('86005'),'sms-refusal');
        check($('.smsLogin .primary').dataset.action==='scanCode' && $('.smsLogin p').textContent.includes(t('smsDeclined')),'sms-fallback');
        check(sent===1 && !entry() && !JSON.stringify(state).includes('13000000000'),'refused');
        if(stage==='bili-refused'){
          await wait(()=>$('.smsLogin .primary')?.dataset.native==='button','refusal-button');
          check(sent===1 && !$('.qrLogin canvas'),'no-retry');
          document.title='TEST-PASS '+stage;
          return;
        }
        if(stage==='bili-sms'){
          $('.smsLogin .primary').click();
          await wait(ready,'manual-qr-after-refusal');
          check(sent===1,'no-resend-on-qr');
          click('smsTab');
        }else click('smsRestart');
        await wait(()=>entry()?.dataset.native==='search','restart');
        if(typeof nativeSmsInput!=='undefined'){
          document.title='TEST-ENTRY-PHONE';
          await wait(()=>entry()?.value==='13000000000','native-phone');
        }else type('13000000000');
        click('smsNext');
        await wait(()=>entry()?.maxLength===6||$('.smsLogin p')?.textContent===t('smsFailure'),'sms-response');
        check(sent===2,'sms-sent');
        const now=Date.now;
        check($('.smsLogin [data-action=smsResend]').disabled && $('.smsLogin [data-action=smsRestart]').hidden,'resend-delay');
        check(entry().placeholder===t('smsDigits') && entry().getAttribute('aria-label')===t('smsDigits'),'code-label');
        click('smsResend');
        check(sent===2 && entry()?.maxLength===6,'no-duplicate');
        Date.now=()=>now()+61000;
        try{
          await wait(()=>!$('.smsLogin [data-action=smsResend]').disabled,'resend-enabled');
          check(!$('.smsLogin [data-action=smsRestart]').hidden,'restart-after-delay');
          click('smsResend');
        }finally{Date.now=now;}
        await wait(()=>sent===3 && entry()?.maxLength===6,'resend');
        check(!entry().value,'resend-cleared');
        type('123');
        check($('.smsLogin .primary').disabled,'short-code');
        type('000000');
        click('smsSubmit');
        await wait(()=>$('.smsLogin p')?.textContent===t('smsWrong'),'wrong-code');
        check(!entry().value,'cleared');
        if(typeof nativeSmsInput!=='undefined'){
          await wait(()=>entry()?.dataset.native==='search','mount-code');
          document.title='TEST-ENTRY-CODE';
          await wait(()=>entry()?.value==='111111','native-code-input');
        }else type('111111');
        click('smsSubmit');
        await wait(()=>!sheet.open,'sms-saved');
        check(!JSON.stringify(state).includes('13000000000'),'not-persisted');
        $(selector).click();
        await wait(ready,'open-again');
        click('smsTab');
        await wait(()=>entry()?.dataset.native==='search','field');
        if(stage==='bili-code'){
          type('13000000000');
          click('smsNext');
          await wait(()=>entry()?.maxLength===6 && entry()?.dataset.native==='search','empty-code');
        }
      }
    }
    document.title='TEST-PASS '+stage;
  }catch(error){
    console.error(error.stack);
    document.title='TEST-FAIL '+stage+' '+error.message;
  }
})();
