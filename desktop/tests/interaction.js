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
    async function sliderFixture(url){
      const {origin}=new URL(url);
      const page=await (await fetch(url)).text();
      check(page.includes("gt:'sample'")&&!page.includes('10000000000'),'browser-scope');
      check((await fetch(origin+'/unknown')).status===404,'route');
      const post=from=>fetch(url,{method:'POST',headers:{'content-type':'application/json',origin:from},
        body:JSON.stringify({challenge:'completed',validate:'test-proof',seccode:'test-only'})});
      check((await post('https://example.invalid')).status===403,'origin');
      check((await post(origin)).status===204,'return');
      return 'ok';
    }
    let sent=0,attempts=0,hold=false,held;

    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return 'no';
      if(op==='login'){
        const {cmd,url,code,tel,challenge,validate}=JSON.parse(data);
        if(cmd==='sms-begin')return JSON.stringify({gt:'sample',challenge:'fixture'});
        if(cmd==='sms-browser'){
          if(hold){held=url;return 'ok';}
          return sliderFixture(url);
        }
        if(cmd==='sms-send'){
          check(tel==='10000000000'&&challenge===undefined&&validate==='test-proof','verified');
          sent++;
          return sent===1?'rejected:86005':'sent';
        }
        if(cmd==='sms-code')return ++attempts===1?'wrong-code':code==='111111'?'saved':'rejected';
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
    const bili=stage.startsWith('bili-');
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
      if(['bili-sms','bili-code','bili-refused'].includes(stage)){
        const click=key=>$('.qrLogin [data-action='+key+']').click();
        const entry=()=>$('.smsLogin input');
        const type=value=>receive({control:{id:entry().key,event:'input',value,revision:1}});
        click('smsTab');
        await wait(()=>entry()?.dataset.native==='search','sms-field');
        check(cancels===refreshes,'stop-qr');
        type('100');
        check($('.smsLogin .primary').disabled,'short-phone');
        type('10000000000');
        hold=true;
        click('smsNext');
        await wait(()=>held,'opened');
        click('scanCode');
        await wait(ready,'back-qr');
        check(!sent,'cancel-sms');
        hold=false;
        click('smsTab');
        await wait(()=>entry()?.dataset.native==='search','again');
        type('10000000000');
        click('smsNext');
        await wait(()=>$('.smsLogin p')?.textContent.includes('86005'),'sms-refusal');
        check($('.smsLogin .primary').dataset.action==='scanCode' && $('.smsLogin p').textContent.includes(t('smsDeclined')),'sms-fallback');
        check(sent===1 && !entry() && !JSON.stringify(state).includes('10000000000'),'refused');
        if(stage==='bili-refused'){
          await wait(()=>$('.smsLogin .primary')?.dataset.native==='button','refusal-button');
          check(sent===1 && !$('.qrLogin canvas'),'no-retry');
          document.title='TEST-PASS '+stage;
          return;
        }
        if(stage==='bili-sms'){
          $('.smsLogin .primary').click();
          await wait(ready,'manual-qr-after-refusal');
          check(sent===1,'no-resend-on-qr');
          click('smsTab');
        }else click('smsRestart');
        await wait(()=>entry()?.dataset.native==='search','restart');
        if(typeof nativeSmsInput!=='undefined'){
          document.title='TEST-ENTRY-PHONE';
          await wait(()=>entry()?.value==='10000000000','native-phone');
        }else type('10000000000');
        click('smsNext');
        await wait(()=>entry()?.maxLength===6||$('.smsLogin p')?.textContent===t('smsFailure'),'sms-response');
        check(sent===2,'sms-sent');
        const now=Date.now;
        check($('.smsLogin [data-action=smsResend]').disabled,'resend-delay');
        click('smsResend');
        check(sent===2 && entry()?.maxLength===6,'no-duplicate');
        Date.now=()=>now()+61000;
        try{
          await wait(()=>!$('.smsLogin [data-action=smsResend]').disabled,'resend-enabled');
          click('smsResend');
        }finally{Date.now=now;}
        await wait(()=>sent===3 && entry()?.maxLength===6,'resend');
        check(!entry().value,'resend-cleared');
        type('123');
        check($('.smsLogin .primary').disabled,'short-code');
        type('000000');
        click('smsSubmit');
        await wait(()=>$('.smsLogin p')?.textContent===t('smsWrong'),'wrong-code');
        check(!entry().value,'cleared');
        if(typeof nativeSmsInput!=='undefined'){
          await wait(()=>entry()?.dataset.native==='search','mount-code');
          document.title='TEST-ENTRY-CODE';
          await wait(()=>entry()?.value==='111111','native-code-input');
        }else type('111111');
        click('smsSubmit');
        await wait(()=>!sheet.open,'sms-saved');
        check(!JSON.stringify(state).includes('10000000000'),'not-persisted');
        $(selector).click();
        await wait(ready,'open-again');
        click('smsTab');
        await wait(()=>entry()?.dataset.native==='search','field');
        if(stage==='bili-code'){
          type('10000000000');
          click('smsNext');
          await wait(()=>entry()?.maxLength===6 && entry()?.dataset.native==='search','empty-code');
        }
      }
    }
    document.title='TEST-PASS '+stage;
  }catch(error){
    console.error(error.stack);
    document.title='TEST-FAIL '+stage+' '+error.message;
  }
})();
