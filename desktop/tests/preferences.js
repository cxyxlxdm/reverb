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
    const form=preferenceModel().form.groups.flatMap(g=>g.rows);
    if (form[0].kind!=='segments' || form.find(r=>r.key==='region').options.length!==12 ||
        form.find(r=>r.key==='fontScale').options.join()!=='85%,90%,95%,100%,105%,110%,115%,120%,125%,130%')
      throw Error('settings-options');
    if (normalize({feeds:[],history:[],prefs:{size:'16'}}).prefs.fontScale!==115) throw Error('upgrade-size');
    go('discover');
    await wait(()=>$('#query').dataset.native==='search' && $('#library')?.dataset.native==='segment','native-bound');
    await wait(()=>$('.tile[data-native=media]'),'native-tiles');
    document.title='TEST-CONTROLS';
    await wait(()=>$('#query').value==='reverb42','native-search');
    await wait(()=>tab==='library' && ($('aside [data-native=side]')||$('.dropdown[data-native=choice]')),'native-library');
    document.title='TEST-WAIT-gestures';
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
    await wait(()=>['#artwork','.track','#play','#back','#next','#lineup','#dismiss','#seek'].every(
      key=>$(key)?.dataset.native==='media'),'native-bar');
    $('#lineup').click();
    if (!sheet.open || !sheet.classList.contains('queueSheet')) throw Error('queue-sheet');
    sheet.close();
    document.title='TEST-MEDIA';
    await wait(()=>$('#playerWindow[open] .stampCover[data-native=media]'),'native-expand');
    document.title='TEST-WAIT-collapse';
    closePlayer();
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
    preferenceEvent({key:'action.custom'});
    const testDrag=false;
    if (testDrag) {
      await settings();
      document.title='TEST-DRAG';
      await wait(()=>navEditor.draft.items.join()==='inbox,library,discover','native-drag');
      if (layout().join()!=='discover,inbox,library') throw Error('uncommitted');
      preferenceEvent({key:'undo'});
      if (navEditor.draft.items[0]!=='discover') throw Error('undo-drag');
    }
    preferenceEvent({key:'templates',value:0});
    if (await settings()!=='updated' || !navEditor || navEditor.draft.landing!=='mine') throw Error('navEditor');
    preferenceEvent({key:'cancel'});
    if (await settings()!=='updated' || navEditor) throw Error('navEditor-return');
    preferenceEvent({key:'fontScale',value:9});
    if (state.prefs.fontScale!==130 || parseFloat(getComputedStyle(document.documentElement).fontSize)<16)
      throw Error('font-scale');
    preferenceEvent({key:'fontScale',value:3});
    preferenceEvent({key:'language',value:4});
    if (await settings()!=='updated' || document.documentElement.lang!=='fr') throw Error('localize');
    preferenceEvent({key:'language',value:3});
    await save();
    await closePreferences();
    if (await settings()!=='opened') throw Error('reopen');
    await wait(()=>preferencesOpen,'closed');
    if (JSON.parse(await call('load')).prefs.theme!=='light')
      throw Error('save');
    document.title='TEST-PASS preferences';
  } catch (error) {document.title='TEST-FAIL preferences '+error.message;}
})();
