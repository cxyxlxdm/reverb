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
