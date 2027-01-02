// Disposable library with local metadata and the packaged spoken guide only.
(async()=>{
  const stage='LISTEN_STAGE';
  const check=(ok,message)=>{if(!ok)throw Error(message);};
  async function wait(test,message){
    for(let i=0;i<150;i++){
      if(test())return;
      await new Promise(r=>setTimeout(r,60));
    }
    throw Error(message);
  }
  const tool=key=>document.querySelector('[data-action='+key+']');
  try{
    await wait(()=>$('.tile'),'home');
    const host=call;
    call=async(op,data)=>{
      if(['feed','website','login','download','cover','catalog','playback'].includes(op))throw Error('unexpected IO');
      return host(op,data);
    };
    Object.assign(state.prefs,{art:false,onlineCatalog:false,language:'zh-Hans',speed:'1.5×'});
    localize();
    const episode=(id,title,duration,show='岛屿来信')=>({media:'https://example.invalid/'+id,title,duration,show});
    const first=episode(1,'沿着海岸，听风穿过松林',3600);
    const second=episode(2,'早班电车上的十分钟',900);
    const queued=episode(3,'雨声里的老书店',540,'城市漫游');
    const file={...episode(4,'海边的日落',1620,'声音日记'),id:'11111111111111111111111111111111.m4a'};
    const feed={source:'https://example.invalid/feed',title:first.show,episodes:[first,second]};
    state.feeds=[feed];
    if(stage==='fit-time'){
      const partial={...first,guid:'岛屿/未听完'};
      const key=resumeKey(partial);
      check(savedProgress(partial)?.position===360.5 && !state.history.length,'reloaded point');
      check(!savedProgress(first),'guid scope');
      const original=state;
      state={...state,feeds:[],queue:[partial]};
      check(timeMatches(1)[0]?.entry===partial && timeMatches(1)[0].minutes===1,'saved position and duration');
      const payload=backup(),point=payload.resumePoints[key];
      check(!subset(payload,['subscriptions']).resumePoints &&
        subset(payload,['recent']).resumePoints[key].durationMs===450500 &&
        syncSnapshot().resumePoints[key].updatedAtMs===2000,'history only');
      const incoming={episode:toEpisode(partial),positionMs:5000,updatedAt:2,played:true};
      check(!mergeBackup({version:1,history:[incoming]}).history.length,'older history');
      state=mergeBackup({version:1,history:[{...incoming,updatedAt:3}]});
      check(state.history[0].position===5 && !state.resumePoints && state.played.includes(first.media),'newer history');
      check(mergeBackup(payload).history[0].position===5,'older point');
      const merged=mergeBackup({version:1,resumePoints:{[key]:{...point,updatedAtMs:4000}}});
      check(merged.history[0].position===360.5 && merged.history[0].total===450.5 &&
        !merged.history[0].played && !merged.played.includes(first.media) && state.history[0].position===5,'newer point');
      const bad=mergeBackup({version:1,resumePoints:{[key]:{...point,positionMs:450500,updatedAtMs:5000},invalid:point}});
      check(!bad.resumePoints && bad.history[0].position===5,'invalid points');
      state=original;
      library('recent');
      tool('clearMusicHistory').click();
      sheet.querySelector('[data-action=erase]').click();
      check(!state.resumePoints && !backup().resumePoints,'clear invisible history');
      state.feeds=[feed];
    }
    if(stage.startsWith('stats-')){
      tab='library';
      library('stats');
      check($('.statsEmpty')&&content.textContent.includes(t('emptyStats')),'empty');
      if(stage!=='stats-empty'){
        state.listenStats=[1800000,7200000,0,3600000,60000].map((ms,i)=>({
          key:String(i),title:['城市漫游',first.show,'不应出现','声音日记',''][i],
          feedUrl:i===1?feed.source:'',perDevice:{a:ms/2,b:ms/2}}));
        state.stats=[0,1,2].map(i=>({date:day(new Date(Date.now()-i*86400000)),seconds:[300,1800,900][i]}));
        library('stats');
        const rows=content.querySelectorAll('.statLine');
        check(rows.length===4&&rows[0].ratio===1&&rows[1].ratio===.5&&rows[2].ratio===.25,'sorted');
        check(rows[0].tagName==='BUTTON'&&rows[3].textContent.includes(t('unknownChannel')),'channel');
        if(stage==='stats-day'){
          tool('byDay').click();
          check(content.querySelectorAll('.statLine').length===3&&$('.statLine').ratio===1/6,'daily');
        }
        await wait(()=>$('.statLine')?.dataset.native==='media','chart');
      }else await wait(()=>$('.statsEmpty').dataset.native==='media','empty-icon');
    }else{
      state.history=[{...first,total:3000,position:1800},episode(5,'春天的第一封信',360,'窗边闲谈')];
      const music={...episode(6,'本地音乐',1081),local:true};
      state.queue=[first,queued,music,{...episode(7,'直播',60),live:true},episode(8,'未知',0),episode(9,'已播完',90)];
      state.played=[state.queue.at(-1).media];
      state.downloads=[file,{...second,id:'22222222222222222222222222222222.m4a'},{...queued,id:'33333333333333333333333333333333.m4a'}];
      check(timeMatches(18).map(m=>m.minutes).join()==='4,6,10,14,18','remaining');
      const previous=current;
      current={...first,position:2999};
      check(timeMatches(1)[0]?.entry.media===first.media,'live-position');
      current=previous;
      check(timeMatches(19).at(-1).rate===1,'music-speed');
      check(!timeMatches(17).some(m=>m.entry===file),'boundary');
      if(stage==='fit-offline'){
        Object.assign(state.prefs,{theme:'dark',language:'fr',fontScale:130});
        localize();
        file.title='Une promenade au bord de la mer au coucher du soleil, entre les dunes et les maisons de pêcheurs du vieux port';
        document.title='TEST-COMPACT';
        await wait(()=>innerWidth<960&&innerHeight<640,'compact');
      }
      go('inbox');
      tool('multi').click();
      check($('.inboxFilters').hidden,'multi');
      tool('done').click();
      await wait(()=>tool('fitTime')?.dataset.native==='media','inbox-ready');
      tool('fitTime').click();
      const [slider,offline]=sheet.querySelectorAll('input');
      const choices=()=>sheet.querySelectorAll('.fitChoice');
      await wait(()=>slider.dataset.native==='range'&&offline.dataset.native==='check','controls');
      check(choices().length===5,'initial');
      const controls=rows(sheet.querySelector('.fitStepper'))[0];
      check(controls.cells[3].fitStep==='up' && controls.cells[4].fitStep==='down' &&
        controls.cells[3].kind==='media' && controls.cells[3].label.includes('1'),'stepper');
      receive({control:{id:tool('fitLess').key,event:'click'}});
      check(choices().length===4,'less');
      tool('fitMore').click();
      if(stage==='fit-time'){
        // Check both ends while the button is held in the packaged control.
        document.title='TEST-FIT-drag';
        await wait(()=>+slider.value>80 && choices().length===6,'live-drag');
        document.title='TEST-FIT-edge';
        await wait(()=>+slider.value===0 && !choices().length,'drag-outside');
        document.title='TEST-FIT-end';
        await wait(()=>+slider.value===179 && choices().length===6,'end-key');
      }else{
        slider.value=179;slider.emit('change');
      }
      check(tool('fitMore').disabled&&choices().length===6,'max');
      slider.value=0;slider.emit('change');
      check(tool('fitLess').disabled&&!choices().length&&sheet.textContent.includes(t('fitNone')),'min');
      tool('fitClear').click();
      check(!sheet.open,'clear');
      tool('fitTime').click();
      if(stage==='fit-offline'){
        sheet.querySelectorAll('input')[1].click();
        await wait(()=>choices().length===1&&choices()[0].textContent.includes(file.title),'offline');
      }else{
        const transport=select;
        let played;
        select=e=>{played=e;};
        choices()[0].click();
        check(!sheet.open&&played.media===state.history[1].media,'play');
        current=played;
        audio={currentTime:5,duration:360,paused:false};
        played=null;
        tool('fitTime').click();
        choices()[0].click();
        check(!sheet.open&&!played,'do-not-pause');
        select=transport;
        audio=null;
        current=previous;
        tool('fitTime').click();
      }
      await wait(()=>choices()[0]?.dataset.native==='media','matches');
    }
    document.title='TEST-PASS '+stage;
  }catch(err){console.error(err.stack);document.title='TEST-FAIL '+stage+' '+err.message;}
})();
