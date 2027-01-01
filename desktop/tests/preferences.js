'use strict';
(async()=>{
  async function wait(test,label) {
    for (let i=0;i<160;i++) {
      if (test()) return;
      await new Promise(resolve=>setTimeout(resolve,75));
    }
    throw Error(label);
  }
  try {
    await wait(()=>$('.tile'),'load');
    state.prefs.language='en';
    state.prefs.theme='system';
    localize();
    const keys=preferenceModel().form.groups.flatMap(g=>g.rows.map(r=>r.key));
    if (new Set(keys).size!==keys.length) throw Error('duplicate-control');
    const restored=current;
    musicTab='local';
    go('music');
    const wheel=(dx,dy=0)=>$('.musicBody').dispatchEvent(new WheelEvent('wheel',
      {deltaX:dx,deltaY:dy,bubbles:true,cancelable:true}));
    if (!wheel(5,100) || wheel(30)) throw Error('scroll-axis');
    if (!reducedMotion.matches && !$('.musicIndicator').style.transform) throw Error('indicator');
    await wait(()=>!$('.musicIndicator').style.transform,'rebound');
    if (musicTab!=='local') throw Error('short-swipe');
    wheel(95);
    await wait(()=>musicTab==='mine','swipe');
    $('.musicTabs .active').dispatchEvent(new KeyboardEvent('keydown',{bubbles:true,key:'ArrowLeft'}));
    if (musicTab!=='local' || document.activeElement!==$('.musicTabs .active')) throw Error('focus');
    go('discover');
    current={...guide};
    updateControls();
    $('#dismiss').click();
    if (current || (!reducedMotion.matches && !$('.dissolve'))) throw Error('dismiss');
    current={...guide};
    updateControls();
    if ($('.dissolve') || $('.barGhost') || $('footer').hidden) throw Error('interrupted-dismiss');
    $('#dismiss').click();
    await wait(()=>!$('.dissolve') && !$('.barGhost'),'collapse');
    if (current || !$('footer').hidden) throw Error('stop');
    current=restored;
    updateControls();
    const track=current?.media;
    if (await settings()!=='opened' || await settings()!=='updated') throw Error('singleton');
    document.title='TEST-PREFERENCES';
    await wait(()=>state.prefs.theme==='light','native-combo');
    if (!document.documentElement.classList.contains('light') || view!=='discover' || current?.media!==track)
      throw Error('main-state');
    await save();
    await closePreferences();
    if (await settings()!=='opened') throw Error('reopen');
    await wait(()=>preferencesOpen,'closed');
    if (JSON.parse(await call('load')).prefs.theme!=='light')
      throw Error('save');
    document.title='TEST-PASS preferences';
  } catch (error) {document.title='TEST-FAIL preferences '+error.message;}
})();
