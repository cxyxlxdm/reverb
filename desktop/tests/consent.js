// Fresh profile. Never launch an external browser, exit the host or accept for the user.
(async()=>{
  const stage='CONSENT_STAGE';
  const check=(ok,why)=>{if(!ok)throw Error(why);};
  const pause=()=>new Promise(resolve=>setTimeout(resolve,55));
  const fire=(el,event='click',value)=>receive({control:{id:el.key,event,value}});
  try{
    const language=privacy.querySelector('select'),agree=$('#agree'),permissions=$('#permission').querySelectorAll('input');
    for(let i=0;i<100&&!agree.dataset.native;i++)await pause();
    check(privacy.open && agree.dataset.native==='button' && language.dataset.native==='choice','native');
    const host=call;
    check(await host('privacyPolicy','https://example.invalid').then(()=>false,()=>true),'custom URL');
    let policy=0,quit=0,writes=0;
    call=async(op,data='')=>{
      if(op==='privacyPolicy' && data===''){policy++;throw Error('no browser');}
      if(op==='quit'){quit++;return;}
      if(op==='save'){writes++;throw Error('full disk');}
      throw Error('unexpected '+op);
    };
    if(stage==='privacy-bottom'){
      privacy.scrollTop=100000;
      await pause();
      for(const input of permissions)fire(input);
    }
    for(const index of [2,3,4,5,0,1]){
      fire(language,'choose',index);
      await pause();
      check(locale===(index?index-1:systemLocale) && language.selectedIndex===index,'locale');
      for(const el of privacy.querySelectorAll('[data-i]'))check(el.textContent===t(el.dataset.i),'copy');
      const summary=$('#consentCopy').querySelectorAll('p[data-i]').map(el=>el.textContent);
      check(summary.includes(t('accountPrivacy')) && summary.includes(t('searchPrivacy')) &&
        t('searchPrivacy').includes('Radio Browser') && t('accountPrivacy').includes(locale<2?['极验','極驗'][locale]:'GeeTest'),'disclosures');
      check(state.prefs.onlineCatalog===(stage==='privacy-bottom') && state.prefs.art===state.prefs.onlineCatalog,'permissions');
    }
    receive({control:{event:'escape'}});
    fire($('#decline'));
    fire($('#readPolicy'));
    await pause();
    check(privacy.open && policy===1 && quit===1 && !writes && $('#notice').textContent===t('siteError'),'dismiss');
    fire(agree);
    fire(agree);
    await pause();
    check(privacy.open && !agree.disabled && writes===1 && !$('#storageError').hidden,'save retry');
    notice();
    $('#storageError').hidden=true;
    if(stage==='privacy-bottom'){
      fire(language,'choose',4);
      document.title='TEST-COMPACT';
      for(let i=0;i<100&&innerWidth>=960;i++)await pause();
      check(innerWidth<960 && innerHeight<640,'resize');
      privacy.scrollTop=0;
      await pause();
      for(const [key,down] of [['PAGEDOWN',true],['PAGEUP',false],['END',true],['HOME',false],['END-AGAIN',true]]){
        document.title='TEST-'+key;
        for(let i=0;i<100 && (privacy.scrollTop>0)!==down;i++)await pause();
        check((privacy.scrollTop>0)===down && privacy.open && !agree.disabled,'policy scroll '+key);
      }
      check(permissions.every(input=>input.checked && input.dataset.native==='check'),'switches');
    }
    await pause();
    document.title='TEST-PASS '+stage;
  }catch(error){
    console.error(error.stack);
    document.title='TEST-FAIL '+stage+' '+error.message;
  }
})();
