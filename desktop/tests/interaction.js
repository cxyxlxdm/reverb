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
    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return 'no';
      if(op==='login'){
        const {cmd}=JSON.parse(data);
        if(cmd==='cancel'){cancels++;return 'ok';}
        if(cmd==='begin')return 'https://example.invalid/preview/'+(++refreshes);
        if(cmd==='poll')return 'waiting';
      }
      if(op==='catalog')return JSON.stringify(sampleCatalog(JSON.parse(data)));
      if(['website','feed','browser','login','playback','cover','download'].includes(op))throw Error('offline-only');
      return host(op,data);
    };
    Object.assign(state.prefs,{fontScale:100,art:false,language:'zh-Hans',collapsed:false});
    state.tracks=[];
    localize();
    tab='library';musicTab='online';musicSource='netease';
    const bili=stage==='bili-login';
    library(bili?'bilibili':'music');
    if(stage==='local-empty'){
      await wait(()=>$('#musicSource')?.dataset.native==='media','online-tab');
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
    }
    document.title='TEST-PASS '+stage;
  }catch(error){
    console.error(error.stack);
    document.title='TEST-FAIL '+stage+' '+error.message;
  }
})();
