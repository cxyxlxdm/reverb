// Injected into an isolated unpack only. The host clicks the real card buttons.
(async()=>{
  const size='WIDGET_SIZE', previousSize='PREVIOUS_SIZE', noOutput=HEADLESS_AUDIO;
  const host=call, clock=pcmOutput();
  call=async(op,data)=>{
    if (['website','feed','download','login','cover'].includes(op)) throw Error('unexpected-network');
    if (noOutput && op==='playback') return clock.send(JSON.parse(data));
    return host(op,data);
  };
  async function wait(test,label){
    for(let n=0;n<160;n++){
      if(test())return;
      await new Promise(resolve=>setTimeout(resolve,80));
    }
    throw Error(label+' '+clock.error());
  }
  try {
    await wait(()=>$('.tile'),'load');
    if(state.prefs.desktopWidget!==previousSize || (widgetSnapshot()?.size||'off')!==previousSize)
      throw Error('restore-'+state.prefs.desktopWidget);
    const {handlers,form}=preferenceModel();
    const option=form.groups.flatMap(g=>g.rows).find(r=>r.key==='desktopWidget');
    if(!option || option.options.length!==5)throw Error('settings');
    state.prefs.language='zh-Hans';
    state.prefs.theme=size==='large'?'dark':'light';
    localize();
    if(size==='small'){
      current=null;
      updateControls();
    }
    handlers.get('desktopWidget')(Object.keys(widgetOptions).indexOf(size));
    await save();
    if(size==='off'){
      if(widgetSnapshot())throw Error('disable');
    } else {
      if(size==='small' && widgetSnapshot().play)throw Error('empty');
      current={...guide,title:'听见余音 · 从这里开始',show:'余音 Reverb',position:9,total:36};
      sourceList=[{media:'before'},current,{media:'after'}];
      if(size==='large')current.guide=false;
      updateControls();
      const card=widgetSnapshot();
      if(card.progress!==250||!card.back||!card.next||!card.play||card.playing)throw Error('snapshot');
      state.consent=0;
      if(widgetSnapshot())throw Error('privacy');
      state.consent=1;
      if(size==='medium'){
        document.title='TEST-WIDGET-play';
        await wait(()=>audio?.currentTime>.2 && widgetSnapshot().playing,'play');
        document.title='TEST-WIDGET-pause';
        await wait(()=>audio?.paused && !widgetSnapshot().playing,'pause');
      }
      if(size==='large'){
        document.title='TEST-WIDGET-open';
        await wait(()=>view==='player','open');
      }
    }
    document.title='TEST-PASS widget-'+size;
  }catch(e){document.title='TEST-FAIL widget-'+size+' '+e.message;}
})();
