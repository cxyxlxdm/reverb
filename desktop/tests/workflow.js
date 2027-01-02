'use strict';
(async function test() {
  function check(ok, message) { if (!ok) throw Error(message); }
  async function until(condition, step) {
    document.title = 'TEST-WAIT-' + step;
    for (let i=0; i<180; i++) {
      if (condition()) return;
      await new Promise(r => setTimeout(r,100));
    }
    throw Error(step + ' ' + $('#notice').textContent + ' ' + audio?.error?.message + ' ' + playError+' '+clock.error());
  }
  const activate=async el=>el.click();
  let playError='';
  const headless=false;
  const clock=pcmOutput();
  const url = 'http://127.0.0.1:PORT/feed.xml';
  const send=call;
  call=async(op,data,progress)=>{
    if(headless&&op==='playback'&&JSON.parse(data).id!==300)return clock.send(JSON.parse(data));
    try {return await send(op,data,progress);}
    catch {
      const cmd=op==='peer'?JSON.parse(data).op:['website','playback'].includes(op)?JSON.parse(data).cmd:'';
      throw Error(op+'-'+cmd+'-'+document.title.slice(0,35));
    }
  };
  try {
    for (const [key,arr] of Object.entries(messages)) {
      check(arr.length === 5 && arr.every(s => s.trim()),key);
      check(arr.slice(2).every(s => !/[\u4e00-\u9fff]/.test(s)),key);
    }
    check(!webUrl('javascript:alert(1)') && !webUrl('file:///etc/passwd') && !webUrl('https://a:b@example.org/'),'unsafe-url');
    const song={id:'abc',title:'Demo',is_available:true,is_unlisted:false,is_streamable:true,is_stream_gated:false,access:{stream:true}};
    check(publicTracks([song,{...song,id:'private',is_stream_gated:true},{...song,id:'restricted',allowed_api_keys:['test']}]).length===1,'track-rights');
    check(!videoId('file:///video/BV1111111111') && videoId('https://www.bilibili.com/video/BV1111111111/')==='BV1111111111','video');
    check((await parseOPML('<opml><body><outline xmlUrl="file:///x"/></body></opml>')).length===0,'unsafe-opml');
    const atom = await readFeed(url,JSON.stringify({url,body:btoa('<feed><title>Atom</title><entry><link rel="enclosure" href="audio.wav"/></entry></feed>')}));
    check(atom.episodes[0].media === url.replace('feed.xml','audio.wav'),'atom');
    await until(() => privacy.open || $('.tile'),'load');
    if (privacy.open) {
      const site=(cmd,url='https://music.163.com/',provider='netease')=>call('website',JSON.stringify({cmd,url,provider,hide:'Back',end:'Close'}));
      check(await call('login',JSON.stringify({cmd:'poll',provider:'netease'})).then(()=>false,()=>true),'qr-consent');
      for (const op of ['preferences','contextMenu','importBackup','controls'])
        check(await call(op,'close').then(()=>false,()=>true),op+'-consent');
      check(await site('validate').then(()=>false,()=>true),'web-consent');
      check(await offlineTool({action:'cancel'}).then(()=>false,()=>true),'offline-consent');
      check(await rendererCall('describe',url).then(()=>false,()=>true),'cast-consent');
      check(await peerIO('addresses').then(()=>false,()=>true),'peer-consent');
      check(await readingFile('load','x').then(()=>false,()=>true),'reading-consent');
      check(await call('feed',url).then(() => false, () => true),'consent');
      const migrated=normalize({consent:1,feeds:[{source:url,title:'Preview 0.1',episodes:[]}],history:[{media:'old',position:12}]});
      check(migrated.history[0].position===12 && migrated.queue.length===0 && migrated.schemaVersion===6,'migration');
      $('#agree').click();
      await until(() => $('.tile'),'catalog');
      {
        check(!state.prefs.autoCheck && !state.prefs.autoRefresh && !due(Date.now(),86400000) &&
          due(Date.now()-86400000,86400000),'offline-defaults');
        document.title='TEST-WAIT-native';
        const native=(cmd,fields={})=>call('playback',JSON.stringify({cmd,id:300,...fields}));
        for (const source of ['file:///etc/passwd','https://notmusic.126.net/a','https://x.music.126.net.evil.org/a'])
          check(await native('open',{provider:'netease',source,volume:0}).then(()=>false,()=>true),'native-host');
        await native('open',{provider:'guide',source:'guide',volume:0});
        let progress;
        for (let i=0;i<80;i++) {
          progress=JSON.parse(await native('status'));
          if (progress.phase!=='loading') break;
          await new Promise(r=>setTimeout(r,100));
        }
        if (headless && progress.code?.endsWith('-C00D36FA')) {
          check(progress.phase==='error','no-output');
        } else {
          check(progress.phase==='paused' && progress.duration>3,'native-open-'+progress.phase+'-'+progress.code);
          await native('play');
          for (let i=0;i<70;i++) {
            await new Promise(r=>setTimeout(r,100));
            progress=JSON.parse(await native('status'));
            if (progress.phase==='error' || progress.phase==='playing' && progress.position>.2) break;
          }
          check(progress.phase==='playing' && progress.position>0,'native-progress-'+progress.phase+'-'+progress.position+'-'+progress.code);
          await native('pause');
          await native('rate',{value:1.5});
          await native('seek',{value:progress.duration-1.2});
          await native('play');
          for (let i=0;i<65;i++) {
            await new Promise(r=>setTimeout(r,100));
            progress=JSON.parse(await native('status'));
            if (progress.phase==='error' || progress.phase==='ended') break;
          }
          check(progress.phase==='ended','native-eos-'+progress.phase);
        }
        await native('stop');
        check(await native('play').then(()=>false,()=>true),'stale-player');
        document.title='TEST-WAIT-website';
        for (const url of ['https://music.163.com.evil.org/','https://a@music.163.com/','http://music.163.com/',
          'file:///etc/passwd','https://music.163.com:8443/','https://www.bilibili.com/']) {
          check(await site('validate',url).then(()=>false,()=>true),'web-host');
        }
        check(await site('validate','https://www.bilibili.com/video/BV1111111111','bilibili')==='ok','web-bili');
        for (const provider of ['bilibili','netease']) {
          const login=cmd=>call('login',JSON.stringify({provider,cmd}));
          check(await login('cancel')==='ok' && await login('poll')==='expired','qr-cancelled');
        }
        const matrix=QrCode.encode('hello');
        check(matrix.size===21 && matrix.modules[0].map(Number).join('')==='111111100101101111111','qr-matrix');
        check(await site('saved')==='no','clean-login');
        check(await site('remember').then(()=>false,()=>true),'external-login-isolated');
        await site('forget');
        check(await site('resume').then(()=>false,()=>true),'web-close');
        const asset=await call('asset');
        const releases=['v9.0.0','desktop-v0.10.1-preview.2','desktop-v0.9.0',desktopTag].map(tag_name=>
          ({tag_name,assets:[{name:asset,state:'uploaded'}]}));
        check(nextRelease(releases,asset)==='desktop-v0.10.1-preview.2' && !nextRelease(releases,'other') &&
          !nextRelease(releases.slice(3),asset),'desktop-update');
        const deviceUrl=url.replace('feed.xml','renderer.xml');
        const xml=await rendererCall('describe',deviceUrl);
        const device=await description(deviceUrl,xml);
        check(device.name==='Desk','renderer');
        let blocked=false;
        try {await description(deviceUrl,xml.replace('/control','http://example.org/control'));} catch {blocked=true;}
        check(blocked,'renderer-host');
        for (const action of ['SetAVTransportURI','Play','Pause','Stop'])
          await transportAction(device,action,'https://example.org/test?a=1&b=2');
        document.title='TEST-WAIT-pair';
        await peerIO('connect','127.0.0.1:SYNC_PORT');
        await peerIO('write','余音'.repeat(100000));
        check(await peerIO('read')==='余音'.repeat(100000),'peer-frame');
        await peerIO('close');
        await peerIO('listen','127.0.0.1:RECEIVE_PORT');
        document.title='TEST-WAIT-inbound';
        check(await fetchText(url.replace('feed.xml','peer-ready'))==='ready','peer-ready');
        await peerIO('accept');
        check(await peerIO('read')==='test','peer-accept');
        await peerIO('close');
        const pins=[],merged=[];
        const pipes=[new TransformStream(),new TransformStream()];
        const pairTest=i=>{
          const writer=pipes[i].writable.getWriter(),reader=pipes[1-i].readable.getReader();
          return exchange(async(op,data)=>{
            if (op==='write') {writer.write(data);return;}
            return (await reader.read()).value;
          },!!i,pin=>{pins.push(pin);return true;},data=>merged.push(data.sender),
          ()=>({sender:i,text:'测试'.repeat(60000)}));
        };
        await Promise.all([pairTest(0),pairTest(1)]);
        check(pins.length===2 && pins[0]===pins[1] && merged.join()==='0,1','encrypted-sync');
        const payload={version:1,subscriptions:[{feedUrl:url,title:'Synced'}],stations:[{url}],desktop:{queue:[{audioUrl:url}]}};
        const result=syncMerge(payload);
        check(result.feeds.length===1 && !result.stations.length && !result.queue.length,'sync-scope');
        payload.tombstones=[{kind:'subscriptions',id:url,deletedAt:Date.now()}];
        check(!syncMerge(payload).feeds.length && !syncSnapshot().desktop,'sync-delete');
      }
      {
        const ep={id:'one',audioUrl:'https://example.org/audio.wav'};
        const queue=[{t:'pb',playing:true,ep,pos:7000},{t:'taken',playing:false,ep:{...ep,id:'two'},pos:8000}];
        check(await handoffSession(async()=>{},async()=>queue.shift(),(_,__,take)=>take(),()=>{})
          .then(()=>false,()=>true),'wrong-episode');
      }
      {
        const oldCall=call;
        const ids=cloudLinks('分享《歌单》：https://y.music.163.com/m/playlist?id=123&userid=9 https://music.163.com/#/song?id=99 https://music.163.com/song?id=99');
        check(ids.length===2 && ids[0].title==='歌单' && ids[1].id==='99','cloud-share');
        check(!cloudLinks('https://music.163.com/song?id=1&id=2 https://music.163.com.evil/song?id=1').length,'link-host');
        check(videoLink('https://www.bilibili.com/video/av123/?p=2').part===2 && !videoId('BV1111111111/../'),'video-links');
        const fakeVideo={bvid:'BV1111111111',title:'<em>海</em>岸',duration:80,owner:{name:'River',mid:12},
          pages:[{page:1,cid:101,part:'Intro',duration:20},{page:2,cid:102,part:'Main',duration:60}]};
        const song={id:99,name:'Sea',dt:62000,ar:[{id:5,name:'Artist'}]};
        let uploadCalls=0,needOfficial=false,resumed=false,verificationChecks=0;
        let cancelled=false,opened='',resolveSlow,streamId,phase,position=0;
        call=async(op,data)=>{
          if (op==='contextMenu') {
            const menu=JSON.parse(data);
            const index=menu.items.findIndex(item=>item.text===t('parts'));
            check(index>=0 && menu.anchor===$('.episode').key,'parts-command');
            return String(index);
          }
          if (op==='login') {
            const cmd=JSON.parse(data).cmd;
            if (cmd==='cancel') cancelled=true;
            if (needOfficial && cmd==='poll') return ++verificationChecks===1?'verify-site':'verify-phone';
            return cmd==='begin'?'https://example.org/login-fixture':'waiting';
          }
          if (op==='website' && JSON.parse(data).cmd==='saved') return 'yes';
          if (op==='feed' && data==='https://i0.hdslb.com/mock.json') return JSON.stringify({url:data,
            body:btoa(JSON.stringify({body:[{from:0,content:'intro'},{from:2,content:'second'}]}))});
          if (op==='website') {opened=JSON.parse(data).url;return 'ok';}
          if (op==='playback') {
            const req=JSON.parse(data);
            if (req.cmd==='open') {streamId=req.source;phase='paused';position=0;}
            if (req.cmd==='play') phase='playing';
            if (req.cmd==='pause') phase='paused';
            if (req.cmd==='seek') position=req.value;
            if (req.cmd==='status') return JSON.stringify({position,duration:60,phase});
            return 'ok';
          }
          if (op!=='catalog') return oldCall(op,data);
          const request=JSON.parse(data);
          if (request.op==='uploads') {
            uploadCalls++;
            if (request.fields.mid==='345') return JSON.stringify({code:-352});
            if (request.fields.mid==='999') return JSON.stringify({httpStatus:412,retryAfter:true});
            if (uploadCalls===1) return JSON.stringify({httpStatus:412,retryAfter:false});
            return JSON.stringify({code:0,data:{list:{vlist:[{...fakeVideo,length:'1:20'}]},page:{count:1}}});
          }
          if (request.op==='songs' && request.fields.s==='slow') await new Promise(r=>{resolveSlow=r;});
          return JSON.stringify({
            biliProfile:{code:0,data:{isLogin:true,mid:567}},
            creators:{code:0,data:{list:[{mid:345,uname:'Sea'},{mid:678,uname:'River'}],total:2}},
            following:{code:0,data:{items:[{modules:{module_dynamic:{major:{archive:fakeVideo}}}}]}},
            captions:{code:0,data:{subtitle:{subtitles:[{subtitle_url:'//i0.hdslb.com/mock.json'}]}}},
            profile:{code:200,account:{id:555}},mine:{code:200,playlist:[{id:123,name:'Private'}]},
            myCollection:{code:200,playlist:{id:123,name:'Private',trackIds:[{id:99}]}},
            daily:{code:200,data:{dailySongs:[song]}},
            videoStream:{code:0,data:{dash:{audio:[{baseUrl:'https://test.bilivideo.com/'+request.fields.cid}]}}},
            songStream:{code:200,data:[{code:200,id:99,url:'https://test.music.126.net/99'},
              {code:200,id:60,url:'https://test.music.126.net/60'}]},
            lyrics:{code:200,lrc:{lyric:'[00:00]first\n[00:05.50]second'}},
            video:{code:0,data:fakeVideo},ranking:{code:0,data:{list:[fakeVideo]}},
            songs:{code:200,result:{songs:[song,song]}},
            tags:{code:200,categories:{0:'Genre'},sub:[{category:0,name:'Mood'}]},
            selections:{code:200,playlists:[{id:123,name:'Travel'}]},
            collection:{code:200,playlist:{id:123,name:'Travel',trackIds:[{id:99},{id:60}]}},
            details:{code:200,songs:[{...song,id:60,name:'Night'},song]}
          }[request.op]);
        };
        try {
          const ready=name=>until(()=>sitePages[name].task && !sitePages[name].busy,'results-'+name);
          state.videos=[{id:fakeVideo.bvid,name:'Legacy'}];
          go('bilibili');
          $('#tools [data-action=favorites]').click();
          check($('.episode strong').textContent==='Legacy','legacy-video');
          $('[data-action=hotVideos]').click();
          await ready('bilibili');
          check($('.episode strong').textContent==='海岸','video-title');
          await until(()=>$('.episode').dataset.native==='media','video-row');
          receive({control:{id:$('.episode').key,event:'context'}});
          await until(()=>sitePages.bilibili.entry?.kind==='video','parts-menu');
          await ready('bilibili');
          check(document.querySelectorAll('.episode').length===2,'video-parts');
          document.querySelectorAll('.episode')[0].click();
          await until(()=>audio?.playing && streamId.endsWith('/101'),'native-first-part');
          phase='ended';
          await until(()=>audio?.playing && streamId.endsWith('/102'),'native-second-part');
          playerPage('lyrics');
          await until(()=>document.querySelectorAll('.cue').length===2,'bili-caption');
          check(!opened && current.part===2 && state.siteRecent.length===2,'play-without-page');
          stop();go('bilibili');
          accountPage('following');
          await ready('bilibili');
          check(sitePages.bilibili.items[0].id===fakeVideo.bvid,'following');
          accountPage('followingUsers');
          await ready('bilibili');
          const filter=Array.from(document.querySelectorAll('#content input[type=search]')).pop();
          filter.value='678';
          filter.oninput();
          check(document.querySelectorAll('.episode').length===1 && $('.episode strong').textContent==='River','creator-uid');
          const creator=sitePages.bilibili.items[1];
          $('.episode').click();
          await ready('bilibili');
          check(uploadCalls===2 && duration(sitePages.bilibili.items[0])===80,'uploads-retry');
          openCreator(creator);
          await ready('bilibili');
          check(uploadCalls===2 && sitePages.bilibili.items.length===1,'uploads-reuse');
          openCreator(siteItem('creator','345','Sea'));
          await ready('bilibili');
          check(uploadCalls===3 && sitePages.bilibili.failed==='uploadsDenied','uploads-restricted');
          openCreator(siteItem('creator','999','Sea'));
          await ready('bilibili');
          check(uploadCalls===4 && sitePages.bilibili.failed==='uploadsUnavailable','uploads-delay');
          musicTab='online';go('music');
          signIn('netease');
          await until(()=>$('.qrLogin canvas:not([hidden])'),'qr');
          check($('.qrLogin canvas').width>120 && !JSON.stringify(state).includes('login-fixture'),'qr-canvas');
          sheet.close();
          await until(()=>cancelled,'qr-cancel');
          needOfficial=true;
          signIn('netease',()=>{resumed=true;});
          await until(()=>$('.qrLogin p').textContent.includes('8821'),'official-code');
          check(!$('.qrLogin [data-action=qrVerify]').hidden && verificationChecks===1,'verify-link');
          $('.qrLogin [data-action=qrResume]').click();
          await until(()=>verificationChecks===2 && !$('.qrLogin [data-action=qrResume]').hidden,'verify-resume');
          check($('.qrLogin [data-action=qrVerify]').hidden && !resumed,'no-session-on-8821');
          $('.qrLogin [data-action=openSite]').click();
          await until(()=>opened===cloudHome+'login','official-page');
          check(!resumed,'external-login-not-imported');
          sheet.close();
          opened='';needOfficial=false;
          accountPage('dailyMusic');
          await ready('netease');
          check(sitePages.netease.items[0].id==='99','daily-songs');
          accountPage('cloudPlaylists');
          await ready('netease');
          $('.episode').click();
          await ready('netease');
          check(sitePages.netease.items.length===1 && sitePages.netease.entry.personal,'my-collection');
          resetSite('netease');
          if ($('[data-action=listGenres]').getAttribute('aria-expanded')==='false') $('[data-action=listGenres]').click();
          await until(()=>$('.genreGrid button'),'inline-genres');
          $('.genreGrid button').click();
          await ready('netease');
          $('.episode').click();
          await ready('netease');
          const tracks=sitePages.netease.items;
          check(tracks.map(x=>x.id).join()==='99,60' && tracks[0].duration===62,'track-order');
          $('#tools [data-action=selected]').click();
          $('#sheet [data-action=allSelected]').click();
          $('#sheet [data-action=addList]').click();
          $('#sheet [data-action=newList]').click();
          $('#sheet input').value='Cloud';
          $('#sheet [data-action=save]').click();
          check(state.lists[0].items.length===2 && state.lists[0].online.length===2,'cloud-playlist');
          if (sheet.open) sheet.close();
          select(tracks[0],tracks);
          await until(()=>audio?.playing && streamId.endsWith('/99'),'native-song');
          playerPage('lyrics');
          await until(()=>$('.cue'),'online-cues');
          $('.lyricsPane [data-action=selected]').click();
          $('.cue').click();
          $('.lyricsPane [data-action=shareLyrics]').click();
          check(sheet.open && $('.poster')?.width===1080 && !position,'lyric-poster');
          sheet.close();
          $('.lyricsPane [data-action=cancel]').click();
          document.querySelectorAll('.cue')[1].click();
          await until(()=>$('.cue.current')?.dataset.cue==='5.5','cue-seek');
          phase='ended';
          await until(()=>audio?.playing && streamId.endsWith('/60'),'native-next-song');
          check(!opened && playerTab==='lyrics' && !JSON.stringify(state).includes('test.music.126.net'),'no-url');
          stop();go('music');
          const snapshot=JSON.stringify(backup());
          check(!snapshot.includes('netease:song') && !snapshot.includes('BV1111111111'),'local-only');
          searchCloud('slow');
          searchCloud('new');
          await ready('netease');
          resolveSlow();
          await new Promise(r=>setTimeout(r,20));
          check(sitePages.netease.query==='new' && sitePages.netease.items.length===1,'latest-query');
          $('#musicSource').value='audius';$('#musicSource').onchange();
          check(!$('#songQuery').value && !!$('[data-action=trending]'),'independent-source');
          $('#musicSource').value='netease';$('#musicSource').onchange();
          check($('#songQuery').value==='new','source-return');
          state.prefs.music=false;
          opened='';
          await visitItem(tracks[0]);
          check(!opened && !audio,'disabled-provider');
          state.prefs.music=true;
        } finally {
          call=oldCall;
          stop();state.played=[];state.history=[];state.lists=[];state.videos=[];state.siteRecent=[];
          sitePages.netease={};sitePages.bilibili={};musicSource='netease';
          go('discover');
        }
      }
      const large = url.replace('feed.xml','large.xml');
      check((await readFeed(large, await call('feed',large))).episodes.length === 2,'large-feed');
      $('#query').value = url;
      $('form').requestSubmit();
      await until(() => $('.episode'),'subscribe');
      check(document.querySelectorAll('.episode').length === 2,'filter');
      check(!$('#content img'),'html');
      await subscribe(url + '#fragment');
      check(state.feeds.length === 1,'duplicate');
      const navBefore=layout(),sceneBefore=state.prefs.scene;
      const pin=()=>$('.summary [data-action=pin]');
      const unpin=()=>$('.summary [data-action=removeRoute]');
      check(pin()?.getAttribute('aria-pressed')==='false','channel-pin');
      pin().click();
      const channelRoute=layout().at(-1);
      check(unpin() && /^channel-[a-f0-9-]{36}$/.test(channelRoute) && layout().length===navBefore.length+1,'channel-pin-click');
      go(channelRoute);
      check(tab===channelRoute && view==='detail' && !$('#heading [data-action=goBack]'),'channel-root');
      const protectedLayout=JSON.stringify(state.prefs.layouts);
      check(!protectedLayout.includes(url) && !protectedLayout.includes(state.feeds[0].title),'channel-private');
      await subscribe(url, true);
      check(pinnedFeed(channelRoute)===state.feeds[0] && unpin(),'channel-refresh');
      state.prefs.layouts[sceneBefore]=[channelRoute];
      refreshView();
      check(unpin()?.disabled,'channel-last');
      state.prefs.layouts[sceneBefore]=[...navBefore,channelRoute];
      refreshView();
      unpin().click();
      check(layout().join()===navBefore.join() && pin(),'channel-remove');
      state.prefs.layouts[sceneBefore]=['discover','inbox','library','notes','music'];
      state.prefs.homes[sceneBefore]='music';
      refreshView();
      pin().click();
      check(sheet.open && sheet.querySelectorAll('button').length===6,'channel-full');
      sheet.querySelectorAll('button')[5].click();
      check(home()===channelRoute && layout().length===5 && !sheet.open,'channel-replace');
      state.prefs.layouts.commute=['library',channelRoute];
      state.prefs.homes.commute=channelRoute;
      $('.summary [data-action=subscribed]').click();
      check(!state.feeds.length && !JSON.stringify(state.prefs.layouts).includes(channelRoute) &&
        state.prefs.homes.commute==='library','channel-unsubscribe');
      $('.summary [data-action=subscribe]').click();
      state.prefs.layouts={};state.prefs.homes={};
      go('discover');
      await subscribe(url);
      check(state.feeds[0].source === url && state.feeds.length === 1,'refresh');
      const percentages=[];
      const offline = JSON.parse(await call('download', url.replace('feed.xml','audio.wav'),p=>percentages.push(p)));
      check(percentages.length>1 && percentages.at(-1)===99 &&
        percentages.every((p,i)=>Number.isInteger(p) && p>=0 && (!i || p>percentages[i-1])),'download-progress');
      check(offline.size > 1000 && JSON.parse(await call('files'))[offline.id] === offline.uri,'download');
      check(await call('delete','../library-v1.json').then(() => false, () => true),'delete-boundary');
      document.title='TEST-WAIT-offline-tools';
      check(await offlineTool({action:'transcribe',id:'../bad.wav'}).then(()=>false,()=>true),'offline-path');
      const generated=cueRecords(await offlineTool({action:'transcribe',id:offline.id}));
      const translated=await translateCues(generated,'en');
      check(translated[0].at===8 && translated[0].text==='Wind\n风' && generated[0].text==='Wind','offline-tools');
      if(!headless){
        const local=new ProviderAudio({media:'local:'+offline.id});
        files[offline.id]=local.src=offline.uri;
        local.volume=0;
        await local.play();
        await until(()=>local.duration===25,'local-file');
        local.dispose();
        delete files[offline.id];
      }
      await call('delete',offline.id);
      check(!JSON.parse(await call('files'))[offline.id], 'delete');
      check((await parseOPML(opml()))[0].source===url,'OPML');
      check(parseCues('WEBVTT\n\n00:01.000 --> 00:04.000\nCue')[0].at===1,'transcript');
      check(parseCues('{"chapters":[{"startTime":7,"title":"Two"}]}')[0].at===7,'chapters');
      const oldLanguage=state.prefs.language;
      state.prefs.language='zh-Hans';localize();
      go('inbox');
      check(document.querySelectorAll('.episode').length===2,'inbox');
      const [first,second]=allEpisodes();
      $('#tools [data-action=multi]').click();
      check(!sheet.open && $('.episodeCheck') && !$('.channelLink'),'inline-checks');
      $('.episode').click();
      check($('.episodeCheck').checked && !audio,'inline-no-playback');
      $('#tools [data-action=allSelected]').click();
      check($('#tools [data-action=allSelected]').disabled,'inline-all');
      $('#tools [data-action=queueAdd]').click();
      check(state.queue.length===2 && state.queue[0].media===first.media,'queue-batch');
      state.prefs.language=oldLanguage;localize();
      toggleFavorite(first);
      enqueue(second);
      enqueue(first,true);
      check(state.queue[0].media===first.media,'queue-order');
      go('library');
      library('favorites');
      check(document.querySelectorAll('.episode').length===1,'favorite');
      library('queue');
      check(document.querySelectorAll('.episode').length===2,'queue');
      check(preferenceModel().form.groups.length>5,'settings-model');
      pref('theme','dark');
      pref('scene','commute');
      check($('#music') && document.documentElement.classList.contains('dark'),'layout');
      pref('theme','system');
      pref('scene','daily');
      go('discover');
      await subscribe(url);
      await activate($('.episode'));
      await until(() => audio?.currentTime > .2,'playing');
      $('#speed').value = '1.5×';
      $('#speed').dispatchEvent(new Event('change'));
      check(audio.playbackRate === 1.5, 'speed');
      $('#play').click();
      await until(() => audio.paused,'pause');
      $('#seek').value = 8;
      $('#seek').dispatchEvent(new Event('change'));
      await until(() => state.history[0]?.position === 8,'seek');
      check(state.queue.length===1 && state.queue[0].media===second.media,'dequeue');
      playerPage();
      await until(()=>$('#expandedSeek')?.dataset.native==='range','plain-podcast-slider');
      playerPage('chapters');
      await until(()=>$('.cue')?.dataset.cue==='7','chapter-fetch');
      $('#content [data-action=saveReading]').click();
      await until(()=>$('#content [data-action=deleteReading]'),'chapter-save');
      playerPage();
      await until(()=>$('.chapterBadge:not([hidden])') && $('.inkWave') &&
        $('#expandedSeek')?.dataset.native==='media' && $('.stampCover')?.dataset.native==='media','chapter-arc-slider');
      check(markSource.entry===current && markSource.marks.some(m=>!m.note&&m.at===7&&m.text==='Sea'),'chapter-tick');
      check($('.chapterBadge').textContent.includes('1/1'),'chapter-count');
      check($('.chapterEntry span').textContent==='Sea','chapter-title');
      pref('chapterArc',false);
      await until(()=>$('.chapterEntry span')?.textContent==='Sea','chapter-title-without-arc');
      check(!$('.chapterBadge'),'arc-disabled');
      pref('chapterArc',true);
      playerPage('transcript');
      await until(()=>document.querySelectorAll('.cue').length===2,'vtt-fetch');
      const follow=$('[data-action=followText]');
      follow.click();
      check(follow.classList.contains('active'),'follow');
      const filter=$('.reading input');
      filter.value='Waves';
      filter.dispatchEvent(new Event('input'));
      check(!follow.classList.contains('active'),'manual-search');
      check(document.querySelectorAll('.cue').length===1 && $('.cue.current')?.dataset.cue==='8','vtt-search');
      $('#content [data-action=saveReading]').click();
      await until(()=>$('#content [data-action=deleteReading]'),'text-save');
      $('#content [data-action=atCue]').click();
      const draft=$('.notebook textarea');
      draft.value='Unpublished';
      draft.oninput();
      check(drafts.get(readingKey(current,'notes')).at===8,'cue-anchor');
      check(!JSON.stringify(backup()).includes('Unpublished'),'draft-private');
      playerPage();
      annotate();
      $('#sheet input').value='Test note';
      $('#sheet [data-action=save]').click();
      check(state.notes[0].at===8,'note');
      $('#content [data-action=edit]').click();
      $('#sheet textarea').value='Updated';
      $('#sheet [data-action=save]').click();
      check(state.notes[0].text==='Updated' && state.notes[0].at===8,'edit-note');
      annotate(true);
      $('#sheet [data-action=happy]').click();
      check(state.stamps[0].at===8,'stamp');
      countListening(current,4500);
      const payload=backup();
      const channel=payload.listenStats.find(e=>e.key===url);
      check(channel && channel.listenedMs>=4500 && channel.listenedMs<7500,'listen-seek');
      const again=mergeListening(payload.listenStats,payload.listenStats,
        [{key:url,perDevice:{Mac:1100}},{key:url,perDevice:{Mac:900}}]);
      check(again.length===1 && listenedMs(again[0])===channel.listenedMs+1100,'stats-merge');
      const minimal=subset(payload,['subscriptions']);
      check(!minimal.listenStats && !minimal.history && !minimal.desktop.stats && minimal.subscriptions.length===1,'backup-sections');
      pickSections(payload,false);
      for (const input of sheet.querySelectorAll('input')) input.click();
      check($('#sheet [data-action=exportBackup]').disabled,'selection-required');
      sheet.close();
      sharePoster(current,'Test',8);
      const canvas=$('canvas.poster');
      check(canvas.width===1080 && canvas.height===1440 && (await call('poster',JSON.stringify(canvas.poster))).startsWith('iVBOR'),'poster');
      check(!posterText('https://example.org/feed?token=x') && !posterText('file:///tmp/a'),'poster-private');
      const before=JSON.stringify(canvas.poster);
      $('#sheet input').click();
      check(before!==JSON.stringify(canvas.poster),'poster-credit');
      sheet.close();
      check(payload.stamps[0].episodeId==='sea-1' && payload.stamps[0].seal==='喜','stamp-format');
      check(Array.isArray(payload.stations),'station-format');
      const imported=mergeBackup({version:1,stations:[{name:'Radio',url}],stamps:[
        {episodeId:'unavailable',seal:'暖',createdAt:1700000000,title:'Missing episode'}]});
      check(imported.stations[0].media===url && imported.stamps.some(n=>n.text==='healed'&&!n.entry.media),'mac-backup');
      const copy=mergeBackup(payload);
      check(copy.stamps.length===1 && copy.stamps[0].at===8,'stamp-merge');
      check(copy.feeds.length===1 && copy.favorites.length===1 && copy.notes.length===1 && copy.history.length===1,'merge');
      check(backup().history[0].positionMs===8000,'history-unit');
      await download(first);
      check(state.downloads.length===1 && localUri(first).startsWith('file:'),'offline');
      goBack();
      playerPage();
      check($('#expandedSeek').value==='8' && $('#mainPlay'),'player');
      playerPage('transcript');
      await until(()=>$('.cue'),'note-return');
      $('#content [data-action=notebook]').click();
      check($('.notebook textarea').value==='Unpublished','draft-return');
      $('.notebook input').click();
      check(!$('.notebook [data-action=exportNotes]').disabled && markdown(current,state.notes).includes('## 0:08'),'select-export');
      if (process.platform==='win32') playerPage();
      await call('load');
    } else if (current?.title==='From 0.1') {
      check(current.position===12 && state.feeds[0].title==='Preview 0.1' && !audio,'upgrade');
      check(!state.prefs.onlineCatalog && !state.prefs.art,'upgrade-privacy');
      if (process.platform!=='win32') {state.prefs.language='zh-Hans';localize();}
      go('discover');
      check(await save(),'upgrade-save');
    } else {
      const cached=state.feeds[0];
      await subscribe(url,true);
      check(state.feeds[0]===cached && $('.episode') && cached.fetchedAt>0,'failed-refresh');
      const updated=new Date(cached.fetchedAt).toLocaleString(locales[locale],{dateStyle:'short',timeStyle:'short'});
      check($('.channelOffline')?.textContent===t('feedCached').replace('%@',updated),'offline-update-time');
      check(state.feeds.length === 1 && state.history[0]?.position === 8,'restore');
      check(!audio,'autoplay');
      check(listenedMs(state.listenStats[0])>=4500,'stats-restart');
      const device=state.deviceId;
      check(state.listenStats[0].perDevice[device]>=4500,'stats-device');
      check(state.favorites.length===1 && state.queue.length===1 && state.notes.length===1 && state.stamps.length===1,'restart');
      check(localUri(current)?.startsWith('file:'),'offline-restart');
      playerPage('transcript');
      await until(()=>$('#content [data-action=deleteReading]') && $('.cue.current')?.dataset.cue==='8','text-offline');
      $('#content [data-action=notebook]').click();
      check(!$('.notebook textarea').value,'draft-ephemeral');
      const editor=$('.notebook textarea');
      editor.value='Saved from offline reader';
      editor.oninput();
      $('.notebook [data-action=saveNote]').click();
      await until(()=>!editor.value && state.notes.length===2,'notebook-save');
      check(state.notes[0].at===8 && state.notes[0].id,'notebook-position');
      playerPage('chapters');
      await until(()=>$('.cue')?.dataset.cue==='7','chapter-offline');
      await readingFile('clear');
      check(!await readingFile('load',readingKey(current,'chapters')),'reading-clear');
      goBack();
      await activate($('#play'));
      await until(() => audio.currentTime >= 8.1 && audio.currentTime < 11,'resume');
      $('#play').click();
      check(audio.src.startsWith('file:'),'offline-source');
      $('#discover').click();
      for (const lang of locales) {
        state.prefs.language=lang;
        localize();
        for (const k of Object.keys(sections)) library(k);
        check(preferenceModel().form.title===t('settings'),'settings-language');
        const original=layout().join();
        layoutEditor();
        const edit=(key,i)=>preferenceModel().handlers.get(key)(i);
        edit('templates',0);
        check(navEditor.draft.landing==='mine' && layout().join()===original,'layout-draft');
        const drop={revision:navEditor.revision,from:'music',to:'inbox'};
        edit('moveRoute',drop);
        edit('moveRoute',drop);
        check(navEditor.undo.length===2 && navEditor.draft.items[1]==='music','drag-revision');
        edit('undo');
        edit('route.music',0);
        check(navEditor.draft.items[1]==='music','layout-move');
        edit('undo');
        check(navEditor.draft.items[0]==='music','layout-undo');
        edit('cancel');
        check(!navEditor && layout().join()===original,'layout-cancel');
      }
      state.prefs.language=process.platform==='win32'?'system':'zh-Hans';
      localize();
      const file=state.downloads[0];
      const track={id:file.id,media:'local:'+file.id,title:'Test track',local:true};
      state.tracks.push(track);
      musicTab='local';
      library('music');
      choosePlaylist([track]);
      $('#sheet [data-action=newList]').click();
      $('#sheet input').value='Playlist';
      $('#sheet [data-action=save]').click();
      check(state.lists[0].items[0]===track.media,'playlist-create');
      choosePlaylist([track]);
      $('#sheet>button').click();
      check(state.lists[0].items.length===1,'playlist-duplicate');
      const remote=publicTracks([song])[0];
      choosePlaylist([remote]);
      $('#sheet>button').click();
      musicTab='mine';
      playlist='Playlist';
      library('music');
      check(document.querySelectorAll('.episode').length===2,'playlist-sources');
      const previousCall=call;
      try{
        call=async(op,data)=>{
          if(op!=='contextMenu')return previousCall(op,data);
          const {items}=JSON.parse(data);
          const move=items.findIndex(i=>i.text===t('moveDown'));
          if(move>=0)return String(move);
          check(items[0].text===t('pin') && items.at(-1).danger,'playlist-menu');
          return String(items.findIndex(i=>i.text===t('rename')));
        };
        $('.line').oncontextmenu({currentTarget:$('.episode'),preventDefault(){}});
        await until(()=>state.lists[0].items[0]===remote.media,'playlist-move');
        $('.musicActions [data-action=moreActions]').click();
        await until(()=>$('#sheet input'),'playlist-rename-prompt');
      }finally{call=previousCall;}
      $('#sheet input').value='Updated';
      $('#sheet [data-action=save]').click();
      check(state.lists[0].name==='Updated' && playlist==='Updated','playlist-rename');
      const old=current;
      current=track;
      state.lyrics=[{media:track.media,text:'[offset:100]\n[00:01.10][00:02.20]Test'}];
      playerPage('lyrics');
      check(document.querySelectorAll('.cue').length===2 && Math.abs(+$('.cue').dataset.cue-1.2)<.001,'lrc');
      current=old;
      state.lyrics=[];state.lists=[];state.tracks=[];playlist='';
      await save();
      go('library');
      library('favorites');
      if (process.platform==='win32') sharePoster(current,'A walk by the sea',8);
      else library('stats');
    }
    document.title = 'TEST-PASS';
  } catch (error) {
    document.title = 'TEST-FAIL ' + error.message;
  }
})();
