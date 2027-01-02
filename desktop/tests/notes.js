// Injected in a disposable profile only. Both transports use the bundled spoken guide.
(async()=>{
  const stage='NOTES_STAGE',headless=HEADLESS_AUDIO;
  const check=(ok,msg)=>{if(!ok)throw Error(msg);};
  const wait=async(test,label)=>{
    for(let i=0;i<180;i++){
      if(test())return;
      await new Promise(r=>setTimeout(r,65));
    }
    throw Error(label);
  };
  const get=k=>document.querySelector('[data-action='+k+']');
  const click=k=>get(k).click();
  const take=i=>sheet.querySelectorAll('.noteChoice')[i].click();
  let peak=0,meter;
  try{
    await wait(()=>$('.tile'),'home');
    const host=call,clocks=headless?{playback:pcmOutput(),notePlayback:pcmOutput()}:null;
    let opens=0,pos=0,lastId;
    const actual=stage==='notes-playing';
    if(actual&&!headless&&process.env.GITHUB_ACTIONS&&process.env.REVERB_METER)meter=await endpointMeter();
    call=async(op,data)=>{
      if(['feed','website','login','download','cover','catalog'].includes(op))throw Error('network');
      if(op!=='playback'&&op!=='notePlayback')return host(op,data);
      const req=JSON.parse(data);
      if(req.cmd==='open')check(req.provider==='guide'&&req.source==='guide','unexpected-source');
      if(op==='notePlayback'&&req.cmd==='open'){opens++;lastId=req.id;pos=0;}
      const value=await (headless?clocks[op].send(req):host(op,data));
      if(op==='notePlayback' && req.id===lastId && req.cmd==='status'){
        const s=JSON.parse(value);pos=s.position;
        if(meter&&s.phase==='playing'&&pos>3.1)peak=Math.max(peak,await meter.sample());
      }
      return value;
    };
    state.prefs.language='zh-Hans';localize();
    Object.assign(state.prefs,{art:false,onlineCatalog:false,collapsed:false,volume:meter?0.35:0});
    const e={media:'guide',guide:true,title:'沿着海岸，听风穿过松林',show:'岛屿来信',duration:30};
    const other={media:'https://example.invalid/talk',source:'https://example.invalid/feed',title:'春天的第一封信',show:'声音日记',duration:900};
    state.notes=[{entry:e,text:'在熟悉的路上停一会儿，留意平常没有听见的声音。潮水退去以后，沙滩上还留着一串脚印。',at:13},
      {entry:other,text:'记录这一段关于城市声音的对话',at:412},
      {entry:e,text:'听到这里，再回去听一次开头。',at:6}];
    state.notes.forEach((n,i)=>n.date=Date.now()-i*8000);
    state.queue=[other];
    check(replayRange(state.notes[0],true).start===3&&replayRange(state.notes[0],true).end===30,'clip-bounds');
    check(replayRange(state.notes[2],true).end===26&&replayRange(state.notes[2],true).start===0,'lead-in');
    check(!replayRange(state.notes[1],true)&&replayRange(state.notes[1],false).url===other.media,'local-only');
    check(!replayRange({entry:e,at:31},true)&&!replayRange({entry:{...e,live:true},at:3},true),'invalid');
    if(stage==='notes-list'){
      // The library fixture uses a normal episode without remote artwork.
      delete e.guide;
      e.media='https://example.invalid/401.wav';
    }
    tab='library';library('notes');
    await wait(()=>$('.noteRow')?.dataset.native==='media','note-list');
    if(stage==='notes-marks'){
      // Same non-playing episode and two pending entries as SwiftUI.
      delete e.guide;
      e.media='https://example.invalid/203.wav';
      state.queue.push({...other,media:'https://example.invalid/queued.wav'});
      // A regular timeline must seek only once, on release. Exercise a
      // cancelled native drag, then a real one on the same control.
      current={...other,media:'https://example.invalid/plain',total:120,position:9};
      let seeks=0;
      const originalSeek=seek;
      seek=at=>{seeks++;originalSeek(at);};
      updateControls();invalidate();
      const slider=()=>JSON.parse(lastFrame).footer?.[0];
      await wait(()=>slider()?.scrubToken,'plain-mounted');
      const staleToken=slider().scrubToken;
      const commit=(token,fraction)=>receive({control:{id:$('#seek').key,event:'scrubSeek',value:[token,fraction]}});
      commit(staleToken,1.01);
      check(!seeks,'invalid-seek');
      document.title='TEST-PLAIN-DRAG';
      await wait(()=>current.position>59&&current.position<61,'native-seek-'+current.position);
      check(seeks===1&&!audio,'cancelled-or-duplicate-seek');
      commit(staleToken,.123456);
      check(current.position===14.814,'millisecond-seek');
      current={...current,media:'https://example.invalid/new',position:3};
      updateControls();invalidate();
      await wait(()=>slider()?.scrubToken && slider().scrubToken!==staleToken,'plain-replaced');
      commit(staleToken,.9);
      check(current.position===3 && seeks===2,'stale-plain-seek');
      seek=originalSeek;
      current={...e,total:30,position:1,summary:'00:02 第一章\n00:06 第二章\n00:23 第三章'};
      state.notes.push({entry:e,text:'越界',at:31},{entry:{...e,guid:'another'},text:'另一集',at:4});
      updateControls();invalidate();
      await wait(()=>JSON.parse(lastFrame).footer?.[0]?.marks?.length===4 && markSource?.marks.length===5,'marks-mounted');
      const token=markSource.token;
      const drag=(from,to,fine=false,moved=true)=>receive({control:{
        id:$('#seek').key,event:'markedSeek',value:[token,900,from/30,to/30,fine,moved]}});
      drag(13.1,13.1,false,false);
      check(current.position===13&&!audio,'note-snap');
      drag(2,6.2);
      check(Math.abs(current.position-6.2)<.01&&!sheet.open,'drag-no-snap');
      drag(13.1,14.1,true);
      check(Math.abs(current.position-15)<.01,'fine-scrub');
      drag(6,6,false,false);
      check(sheet.open&&sheet.querySelectorAll('.markChoice').length===2,'grouped');
      sheet.querySelector('.markChoice').click();
      check(current.position===6&&!audio,'choice');
      playerPage();
      await wait(()=>$('#expandedSeek')?.dataset.native==='media','expanded-marks');
      closePlayer();
      await wait(()=>JSON.parse(lastFrame).footer?.[0]?.marks?.length===4&&!sheet.open,'compact-marks');
      const steps=[];
      seek=at=>{steps.push(at);originalSeek(at);};
      document.title='TEST-MARK-LIST';
      await wait(()=>sheet.open&&sheet.querySelectorAll('.markChoice').length===5,'native-list');
      seek=originalSeek;
      if(process.platform==='linux')check(steps.join()==='21,6','keyboard-marks-'+steps);
      check(current.position===6,'cancel-gesture-'+current.position);
      check(!sheet.textContent.includes('越界')&&!sheet.textContent.includes('另一集'),'scope');
      const stale=sheet.querySelector('.markChoice');
      current={...other,position:1,total:900};
      stale.click();
      check(current.position===1&&!audio,'stale-choice');
      current={...e,total:30,position:11,summary:'00:02 第一章\n00:06 第二章\n00:23 第三章'};
      updateControls();invalidate();
      await wait(()=>markSource?.entry===current,'new-episode');
      drag(0,24);
      check(current.position===11&&!audio,'stale-gesture');
    }else if(stage==='notes-list'){
      click('deleteNote');
      check(sheet.prompt.message.includes(state.notes[0].text)&&state.notes.length===3,'confirm');
      sheet.close();
      check(state.notes.length===3,'cancel');
    }else if(stage==='notes-pick'||actual){
      if(actual){
        // Deliver a delayed main-player response after the user has already
        // paused or sought. Neither the old position nor EOS may win.
        const probe=new ProviderAudio(e);
        Object.assign(probe,{readyState:4,position:4.5,playing:true,paused:false});
        let reply;
        probe.command=cmd=>cmd==='status'?new Promise(resolve=>{reply=resolve;}):Promise.resolve();
        const stalePause=probe.poll();
        probe.pause();
        reply(JSON.stringify({phase:'playing',position:5.2}));
        await stalePause;
        check(probe.currentTime===4.5 && probe.paused,'late-pause-position');
        await probe.play();
        const staleSeek=probe.poll();
        probe.currentTime=7;
        reply(JSON.stringify({phase:'ended',position:30}));
        await staleSeek;
        check(probe.currentTime===7 && !probe.ended && probe.seeking,'late-seek-ended');
        const fresh=probe.poll();
        reply(JSON.stringify({phase:'playing',position:7.2}));
        await fresh;
        check(probe.currentTime===7.2 && !probe.seeking && probe.playing,'fresh-position');
        probe.dispose();
        state.resumePoints={[resumeKey(e)]:{positionMs:4500,durationMs:30000,updatedAtMs:Date.now()}};
        select(e,[e,other]);
        check(current.position===4.5,'resume-position');
        await wait(()=>audio?.playing&&!audio.seeking&&audio.currentTime>.3,'main-playing');
        check(audio.currentTime>=4 && !state.resumePoints && state.history[0].position>=4,'resume-guide');
      }
      const source=audio,queue=sourceList;
      click('noteReplay');
      take(1);
      check(get('startNotes').disabled,'offline');
      const toggle=sheet.querySelector('input');
      toggle.click();
      check(!get('startNotes').disabled&&sheet.textContent.includes(t('noteOnline')),'opt-in');
      toggle.click();
      take(2);take(0);
      check(sheet.querySelector('.noteChoice').dataset.order==='3','choice-order');
      if(actual){
        click('startNotes');
        const at=source.currentTime;
        const saved=JSON.stringify(state.history);
        await wait(()=>opens===1&&pos>.25,'clip-1');
        check(source.paused&&pos<3&&sheet.textContent.includes(t('skipNotes')),'skipped');
        click('pause');
        click('fullNote');
        check(get('fullNote').hidden,'extend');
        click('nextNote');
        await wait(()=>opens===2&&pos>3.2&&(!meter||peak>.00001),'clip-2');
        check(audio===source && sourceList===queue,'isolated-source');
        check(source.currentTime===at,'isolated-position');
        check(JSON.stringify(state.history)===saved,'isolated-history');
        check(state.queue[0]===other,'isolated-queue');
        click('restoreNotes');
        await wait(()=>!sheet.open&&audio===source&&audio.playing&&source.currentTime>at+.2,'restore');
        audio.pause();
        click('noteReplay');take(0);click('startNotes');
        await wait(()=>opens===3&&pos>3.1,'restart');
        click('pause');
        check(audio.paused,'retained');
      }
    }else{
      const names=['海边的脚印','城市的声音','来时的路','灯塔与风','傍晚的公园','山间回声','春天的第一封信','夜行列车','沿岸散步'];
      state.stamps=names.map((title,i)=>({entry:i===0?e:{media:'https://example.invalid/'+i,title,show:'声音日记'},
        text:Object.keys(seals)[i],at:4,date:i===8?0:new Date(2024,i===7?0:1,[29,29,24,18,12,9,3,20][i],12).getTime()}));
      const months=stampCalendar([...state.stamps,state.stamps[0]]);
      check(months.get(202402).get(29).length===2&&months.get(0).get(0).length===1,'leap');
      check(!get('footprints'),'notes-heading');
      await settings();
      preferenceEvent({key:'action.footprints'});
      check(!preferencesOpen && section==='footprints','open-gallery');
      await wait(()=>$('.stampChip')?.dataset.native==='media','gallery');
      if(stage==='stamps-poster')click('shareImage');
      if(stage==='stamps-month'||stage==='stamps-print'){
        click('stampMonth');
        const selectMonth=content.querySelector('select');
        selectMonth.value='0';selectMonth.onchange();
        check(!$('.stampWeek')&&content.textContent.includes(t('goneEpisode')),'unknown');
        selectMonth.value='202402';selectMonth.onchange();
        check($('.stampDay.active').dataset.seal==='喜 ×2'&&get('listenStamp'),'selected');
        const pick=day=>content.querySelectorAll('.stampDay').find(c=>c.dataset.day===String(day)).click();
        pick(12);
        check(!get('listenStamp')&&content.textContent.includes(t('goneEpisode')),'missing');
        pick(29);
        check(content.textContent.includes(state.notes[0].text),'linked-notes');
        if(stage==='stamps-print')click('monthExport');
      }
      if(sheet.open){
        const poster=sheet.querySelector('canvas').poster;
        check(!JSON.stringify(poster).includes('example.invalid')&&poster.cells.length>0,'safe');
        const png=Buffer.from(await call('poster',JSON.stringify(poster)),'base64');
        check(png.readUInt32BE(16)===1080&&png.readUInt32BE(20)===1440,'poster-size');
        if(process.env.GITHUB_ACTIONS){
          require('node:fs').mkdirSync(process.env.REVERB_TEST_PROFILE,{recursive:true});
          require('node:fs').writeFileSync(require('node:path').join(process.env.REVERB_TEST_PROFILE,stage+'.png'),png);
        }
        sheet.querySelector('input').click();
        const clean=sheet.querySelector('canvas').poster;
        check(!clean.credit&&!clean.code.length&&!png.equals(Buffer.from(await call('poster',JSON.stringify(clean)),'base64')),'unbranded');
        sheet.querySelector('input').click();
      }
    }
    document.title='TEST-PASS '+stage+(actual?' peak '+peak:'');
  }catch(err){console.error(err.stack);document.title='TEST-FAIL '+stage+' '+err.message;}
  finally{meter?.close();}
})();
