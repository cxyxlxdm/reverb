'use strict';

// Only the external browser runs the provider's challenge. The listener serves
// one random path on loopback, never a phone number, SMS code or session.
function verifySlider({gt,challenge},open,signal){
  const safe=s=>typeof s==='string' && /^[a-zA-Z0-9_-]{1,256}$/.test(s);
  if(!safe(gt)||!safe(challenge)||signal.aborted)return Promise.resolve(null);
  return new Promise(resolve=>{
    const path='/'+require('node:crypto').randomBytes(24).toString('hex');
    const lang=['zh-cn','zh-tw','en','fr','es'][locale];
    const page=`<!doctype html><meta charset="utf-8"><meta name="referrer" content="no-referrer">
<title>Reverb · Bilibili</title><style>body{display:grid;place-items:center;height:90vh;font:15px system-ui;color-scheme:light dark}main{text-align:center}#cap{margin:24px auto;width:300px}</style>
<main><h2>Reverb · Bilibili</h2><div id="cap"></div><p id="msg">${t('smsSlide')}</p></main>
<script src="https://static.geetest.com/static/js/gt.0.4.9.js"></script>
<script>
let finished=false;
async function submit(value){
  if(finished)return;
  finished=true;
  let ok=false;
  try {
    const response=await fetch(location.pathname,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(value)});
    ok=response.ok && !!value.validate;
  }catch{}
  document.getElementById('cap').replaceChildren();
  document.getElementById('msg').textContent=ok?${JSON.stringify(t('smsReturn'))}:${JSON.stringify(t('smsFailure'))};
}
const fail=()=>submit({});
try{
  initGeetest({gt:'${gt}',challenge:'${challenge}',new_captcha:true,offline:false,https:true,product:'popup',width:'300px',lang:'${lang}'},obj=>{
    obj.onError(fail);
    obj.onSuccess(()=>{
      const r=obj.getValidate();
      if(!r||!r.geetest_challenge||!r.geetest_validate||!r.geetest_seccode)return fail();
      submit({challenge:r.geetest_challenge,validate:r.geetest_validate,seccode:r.geetest_seccode});
    });
    obj.appendTo('#cap');
  });
}catch{fail()}
</script>`;
    let done=false,origin;
    const server=require('node:http').createServer({maxHeaderSize:8192},(req,res)=>{
      const end=(code,body='')=>{
        res.writeHead(code,{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store',
          'Referrer-Policy':'no-referrer','X-Frame-Options':'DENY','X-Content-Type-Options':'nosniff',
          'Content-Security-Policy':"frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
          'Connection':'close'});
        res.end(body);
      };
      if(done||!origin||'http://'+req.headers.host!==origin||req.url!==path)return end(404);
      if(req.method==='GET')return end(200,page);
      if(req.method!=='POST'||req.headers.origin!==origin||req.headers['content-type']!=='application/json')return end(403);
      let body='';
      req.setEncoding('utf8');
      req.on('data',s=>{body+=s;if(body.length>2048)req.destroy();});
      req.on('error',()=>{});
      req.on('end',()=>{
        if(done)return end(410);
        let proof;
        try{proof=JSON.parse(body);}catch{return end(400);}
        if(!proof||typeof proof!=='object')return end(400);
        const {validate,seccode}=proof;
        const valid=s=>typeof s==='string' && /^[!-~]{1,512}$/.test(s);
        const result=safe(proof.challenge)&&valid(validate)&&valid(seccode)
          ?{challenge:proof.challenge,validate,seccode}:null;
        end(result?204:400);
        finish(result);
      });
    });
    function finish(result){
      if(done)return;
      done=true;
      signal.removeEventListener('abort',cancel);
      clearTimeout(timer);
      server.close();
      server.closeIdleConnections?.();
      resolve(result);
    }
    const cancel=()=>finish(null);
    const timer=setTimeout(cancel,165000);
    signal.addEventListener('abort',cancel,{once:true});
    server.maxConnections=8;
    server.setTimeout(6000);
    server.on('error',cancel);
    server.listen(0,'127.0.0.1',async()=>{
      if(done)return server.close();
      origin='http://127.0.0.1:'+server.address().port;
      try{if(await open(origin+path)!=='ok')cancel();}catch{cancel();}
    });
  });
}

function loginTabs(sms,after){
  const tabs=node('div','','segments');
  tabs.append(command('scanCode',()=>{if(sms)signIn('bilibili',after);},sms?'':'active'),
    command('smsTab',()=>{if(!sms)smsLogin(after);},sms?'active':''));
  return tabs;
}

function smsLogin(after){
  const provider='bilibili';
  if(!siteEnabled(provider))return;
  activeLogin?.cancel();
  const box=node('div','','qrLogin smsLogin');
  box.dataset.provider=provider;
  const pane=node('div'),message=node('p');
  const controller=new AbortController();
  const flow=require('node:crypto').randomBytes(16).toString('hex');
  const send=(cmd,fields={})=>call('login',JSON.stringify({cmd,provider,flow,...fields}));
  let timer,countdown,resendAt=0,phone='',busy=false;
  const visible=()=>!controller.signal.aborted && sheet.open && box.isConnected && siteEnabled(provider);
  function cancel(){
    if(controller.signal.aborted)return;
    clearTimeout(timer);
    clearTimeout(countdown);
    controller.abort();
    phone='';
    pane.replaceChildren();
    sheet.removeEventListener('close',cancel);
    if(activeLogin?.cancel===cancel)activeLogin=null;
    send('cancel').catch(()=>{});
  }
  const restart=command('smsRestart',()=>smsLogin(after),'soft');
  function fail(key,result,sending=false){
    clearTimeout(timer);
    clearTimeout(countdown);
    phone='';
    send('cancel').catch(()=>{});
    pane.replaceChildren();
    const code=/^rejected:(-?\d{1,10})(?::(limit|slider))?$/.exec(result);
    if(sending && code?.[1]==='86005'){
      const hint=code[2]==='limit'?'smsLimit':code[2]==='slider'?'smsFailure':'smsDeclined';
      message.textContent=t(hint)+' (86005)';
      pane.append(command('scanCode',()=>{if(visible())signIn(provider,after);},'primary'));
    }else message.textContent=code ? t('smsRejected')+' ('+code[1]+')' : t(key);
    restart.textContent=t('smsRestart');
    restart.hidden=false;
  }
  async function requestCode(){
    clearTimeout(timer);
    clearTimeout(countdown);
    busy=true;
    pane.replaceChildren();
    restart.hidden=true;
    message.textContent=t('loading');
    try{
      const raw=await send('sms-begin');
      if(!visible())return;
      if(!raw.startsWith('{'))return fail(raw==='too-frequent'?'smsLimit':'smsFailure',raw);
      message.textContent=t('smsBrowser');
      restart.hidden=false;
      const proof=await verifySlider(JSON.parse(raw),url=>send('sms-browser',{url}),controller.signal);
      if(!visible())return;
      if(!proof)return fail('smsFailure');
      message.textContent=t('loading');
      restart.hidden=true;
      const result=await send('sms-send',{tel:phone,...proof});
      if(!visible())return;
      if(result!=='sent')return fail(result==='too-frequent'?'smsLimit':result==='verify-failed'?'smsFailure':'qrFailed',result,true);
      resendAt=Date.now()+60000;
      edit(true);
      timer=setTimeout(()=>{if(visible())fail('smsExpired');},300000);
    }catch{if(visible())fail('qrFailed');}
  }
  function edit(code=false){
    clearTimeout(countdown);
    busy=false;
    const field=node('input');
    field.value='';
    field.maxLength=code?6:11;
    const caption=t(code?'smsDigits':'smsPhone');
    field.setAttribute('aria-label',caption);
    const next=command(code?'smsSubmit':'smsNext',submit,'primary');
    next.disabled=true;
    field.oninput=()=>{next.disabled=busy||!(code?/^[0-9]{6}$/:/^1[3-9][0-9]{9}$/).test(field.value);};
    field.onkeydown=e=>{if(e.key==='Enter'&&!e.isComposing)submit();};
    async function submit(){
      if(!visible()||busy||next.disabled)return;
      busy=field.disabled=next.disabled=true;
      message.textContent=t('loading');
      try{
        if(code){
          const result=await send('sms-code',{code:field.value});
          if(!visible())return;
          if(result==='saved'){
            sheet.close();
            loginSuccess(provider,after);
          }else if(result==='wrong-code'){
            edit(true);
            message.textContent=t('smsWrong');
          }else fail(result==='expired'?'smsExpired':result==='storage-error'?'qrStorage':
              result==='too-frequent'?'smsLimit':'qrFailed',result);
          return;
        }
        phone=field.value;
        await requestCode();
      }catch{if(visible())fail('qrFailed');}
    }
    restart.hidden=true;
    message.textContent=code?'':t('smsHint');
    // Keep the region code and full accessible name when the cue disappears on focus.
    field.placeholder=code?caption:t('smsNumber');
    const resend=command('smsResend',()=>{
      if(visible()&&!busy&&phone&&Date.now()>=resendAt)requestCode();
    },'soft');
    if(code)pane.replaceChildren(node('small',t('smsSent')),field,group(resend,next));
    else pane.replaceChildren(row(node('span','+86'),field),next);
    function tick(){
      if(!visible()||!resend.isConnected)return;
      const remaining=Math.ceil((resendAt-Date.now())/1000);
      resend.disabled=busy||remaining>0;
      restart.hidden=remaining>0;
      if(!restart.hidden)restart.textContent=t('goBack');
      resend.textContent=t('smsResend')+(remaining>0?' ('+remaining+'s)':'');
      if(remaining>0)countdown=setTimeout(tick,1000);
    }
    if(code)tick();
    field.focus();
  }
  box.append(loginTabs(true,after),node('h3',t('smsHeading')),pane,message,restart);
  modal('biliLogin',box);
  sheet.classList.add('loginSheet');
  sheet.addEventListener('close',cancel);
  activeLogin={cancel,provider};
  edit();
}
