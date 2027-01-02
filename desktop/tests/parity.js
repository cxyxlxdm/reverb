// Only appended to an isolated unpack. No real sessions or media URLs.
(async()=>{
  const stage='PARITY_STAGE';
  const check=(value,label)=>{if(!value)throw Error(label);};
  async function wait(test,label){
    for(let n=0;n<120;n++){
      if(test())return;
      await new Promise(resolve=>setTimeout(resolve,60));
    }
    throw Error(label);
  }
  try {
    await wait(()=>$('.tile'),'load');
    const host=call;
    let requests=0,accountMenu;
    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return stage==='following'?'yes':'no';
      if(op==='contextMenu' && stage==='modes'){
        const {items}=JSON.parse(data);
        accountMenu=items;
        return String(items.findIndex(item=>item.text===t('volume')));
      }
      if(op==='contextMenu' && stage==='following'){accountMenu=JSON.parse(data);return '';}
      if(op==='catalog' && stage==='following'){
        const {op:method,fields}=JSON.parse(data);
        if(method==='biliProfile')return JSON.stringify({code:0,data:{isLogin:true,mid:100,uname:"测试账号"}});
        if(method==='creators'){
          requests++;
          if(requests===2)throw Error('fixture-retry');
          const second=fields.pn==='2';
          return JSON.stringify({code:0,data:{list:[{mid:102,uname:'林间电台'},
            second?{mid:222,uname:'海岸观察室'}:{mid:101,uname:'轻舟工作室'}],total:150}});
        }
      }
      if(['catalog','login','website','download','feed','cover','playback','browser'].includes(op))
        throw Error('unexpected-'+op);
      return host(op,data);
    };
    state.prefs.language=stage==='poster-scaled'?'fr':'zh-Hans';
    if(stage==='poster-scaled')state.prefs.fontScale=130;
    state.prefs.art=false;
    localize();
    const songs=['沿海公路','听见余音','窗边来信','山林深处'].map((title,i)=>
      siteItem('song',200+i,title,{show:'余音 · 声音实验室',duration:120,sourceUrl:'private-test-marker'}));
    if (stage==='modes'){
      state.prefs.mode='order';
      state.queue=[];
      state.history=[];
      current=songs[1];sourceList=songs;
      playerPage();
      check($('#playerWindow').textContent.includes('余音 · 声音实验室 · '+t('netease')),'music-source');
      $('.playerToolbar [data-action=moreActions]').click();
      await wait(()=>sheet.open && sheet.querySelector('input'),'music-volume');
      check(['details','night','timer','volume'].every(key=>accountMenu.some(item=>item.text===t(key))),'music-actions');
      const volume=sheet.querySelector('input');
      check(volume.getAttribute('aria-label')===t('volume') && +volume.value===state.prefs.volume,'volume-value');
      await wait(()=>volume.dataset.native==='range','native-volume');
      check(JSON.parse(lastFrame).volumeSheet,'compact-volume');
      const originalLevel=+volume.value;
      receive({control:{id:volume.key,event:'choose',value:50}});
      check(state.prefs.volume===.5 && sheet.querySelector('h2').textContent.endsWith('50%'),'volume-change');
      receive({control:{id:volume.key,event:'choose',value:Math.round(originalLevel*100)}});
      sheet.close();
      const mode=$('#musicMode');
      check(mode && mode.textContent===t('order'),'mode-control');
      mode.click();
      check(playbackMode()==='loop' && mode.textContent===t('repeatSong') && adjacent(1)===songs[2],'manual-next');
      mode.click();
      check(!adjacent(-1) && $('#back').disabled,'shuffle-first');
      const visited=[current];
      while(adjacent(1) && visited.length<8){
        current=adjacent(1);
        check(adjacent(-1)===visited.at(-1),'previous');
        visited.push(current);
        updateControls();
      }
      check(new Set(visited).size===4 && visited.length===4 && $('#next').disabled,'shuffle-end');
      current={...guide};
      check(playbackMode()==='order','podcast-mode');
      current=songs[1];
      audio={paused:true,readyState:4,duration:120,currentTime:35};
      remember();
      audio=null;
      check(!JSON.stringify(state.resumeList).includes('private-test-marker'),'queue-metadata');
      await save();
      playerPage();
    } else if(stage==='following'){
      check(!audio && current?.media===songs[1].media && sourceList.length===4 &&
        playbackMode()==='shuffle' && current.position===35,'restore-queue');
      check(!adjacent(-1) && adjacent(1),'restored-controls');
      go('bilibili');
      accountPage('followingUsers');
      await wait(()=>$('#followingFilter')?.dataset.native==='search','search-control');
      await wait(()=>$('#tools [data-action=loginSaved]')?.dataset.native==='media','account-control');
      $('#tools [data-action=loginSaved]').click();
      await wait(()=>accountMenu,'account-menu');
      check(accountMenu.items[0].text==='测试账号' && !accountMenu.items[0].enabled &&
        accountMenu.items[1].danger && !sheet.open && !JSON.stringify(state).includes('测试账号'),'identity');
      const filter=$('#followingFilter');
      filter.value='222';filter.oninput();
      await wait(()=>requests===2 && $('#content [data-action=refresh]'),'retry');
      $('#content [data-action=refresh]').click();
      await wait(()=>$('.episode strong')?.textContent==='海岸观察室','search-next-page');
      check(filter===$('#followingFilter') && sitePages.bilibili.items.length===3,'focus-dedupe');
      filter.value='';filter.oninput();
      await new Promise(resolve=>setTimeout(resolve,450));
      check(requests===3 && document.querySelectorAll('.episode').length===3,'stop-filter');
      filter.value='海岸';filter.oninput();
      await wait(()=>requests===4 && !sitePages.bilibili.followNext,'no-infinite-pagination');
    } else {
      const lyrics=stage==='poster-lyrics';
      const quote=lyrics?'穿过清晨的长街\n下一站，听见余音':'';
      const song=songs[1];
      sharePoster(song,quote,undefined,lyrics);
      const canvas=$('canvas.poster');
      await wait(()=>canvas?.dataset.native==='picture','native-preview');
      await wait(()=>$('#sheet [data-action=done]')?.dataset.native==='button' &&
        $('#sheet [data-action=shareImage]')?.dataset.native==='button','native-poster-actions');
      const data=canvas.poster,caption=posterCaption(song,data);
      check(data.layout===(lyrics?'lyrics':'song') && data.code.length>20 && caption.endsWith(shareHome),'brand');
      check(caption.includes('music.163.com/#/song?id=201') && !caption.includes('private-test-marker'),'public-song');
      check(!posterCaption({...song,media:'file:///private'},data).includes('163.com'),'mismatched-id');
      check(posterCaption(siteItem('video','BV1111111111','test',{part:2}),data).includes('?p=2'),'video-part');
      const handle=call,shares=[];
      let menu;
      call=async(op,payload)=>{
        if(op==='contextMenu'){menu=JSON.parse(payload);return '';}
        if(op==='share'){shares.push(JSON.parse(payload));return 'cancel';}
        return handle(op,payload);
      };
      await $('#sheet [data-action=moreActions]').onclick();
      check(menu?.items.map(i=>i.text).join('|')===[t('copyCaption'),t('copyImage')].join('|'),'copy-options');
      await $('#sheet [data-action=shareText]').onclick();
      await $('#sheet [data-action=shareImage]').onclick();
      check(shares.length===2 && shares[0].text===caption && !shares[0].poster &&
        !shares[1].text && shares[1].poster.title===data.title && sheet.open,'share-cancel');
      call=handle;
      const png=await call('poster',JSON.stringify(data));
      check(png.startsWith('iVBOR'),'render');
      if(process.env.GITHUB_ACTIONS){
        const bytes=Buffer.from(png,'base64');
        check(bytes.readUInt32BE(16)===1080 && bytes.readUInt32BE(20)===1440,'png-dimensions');
        require('node:fs').writeFileSync(require('node:path').join(process.env.REVERB_TEST_PROFILE,stage+'.png'),bytes);
        check(await call('copyCaption',caption)==='ok' && await call('copyPoster',JSON.stringify(data))==='ok','clipboard');
      }
      $('#sheet input').click();
      check(!canvas.poster.code.length && !posterCaption(song,canvas.poster).includes(shareHome),'unbranded');
      check((await call('poster',JSON.stringify(canvas.poster)))!==png || !process.env.GITHUB_ACTIONS,'render-toggle');
      $('#sheet input').click();
    }
    document.title='TEST-PASS '+stage;
  } catch(error) {
    console.error(error.stack);
    document.title='TEST-FAIL '+stage+' '+error.message;
  }
})();
