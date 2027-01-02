'use strict';

function drawCode(canvas,text) {
  const matrix=QrCode.encode(text);
  const scale=Math.max(4,Math.floor(280/(matrix.size+8)));
  canvas.height=canvas.width=(matrix.size+8)*scale;
  if (typeof nativeModel!=='undefined') {
    canvas.qr=matrix.modules.map(row=>row.map(Number).join(''));
    invalidate();
    return;
  }
  const ctx=canvas.getContext('2d');
  ctx.fillStyle='#fff';
  ctx.fillRect(0,0,canvas.width,canvas.height);
  ctx.fillStyle='#000';
  for (let y=0;y<matrix.size;y++) for (let x=0;x<matrix.size;x++)
    if (matrix.at(x,y)) ctx.fillRect((x+4)*scale,(y+4)*scale,scale,scale);
}

function loginSuccess(provider,after){
  if(provider==='bilibili')forgetVideoReading();
  sitePages[provider]={};
  refreshView();
  notice('loginSaved');
  after?.();
}

let activeLogin;
function signIn(provider,after) {
  if (!siteEnabled(provider)) return;
  activeLogin?.cancel();
  const canvas=node('canvas'),status=node('p',t('loading')),box=node('div','','qrLogin');
  const waiting=provider==='netease'?'cloudLoginHint':'qrWaiting';
  const label=provider==='bilibili'?'biliLogin':'cloudLogin';
  const send=cmd=>call('login',JSON.stringify({cmd,provider}));
  let timer,finished=false;
  function cancel() {
    clearTimeout(timer);
    sheet.removeEventListener('close',closed);
    if (activeLogin?.cancel===cancel) activeLogin=null;
    if (!finished) send('cancel').catch(()=>{});
    finished=true;
    canvas.width=0;
  }
  function visible() {return !finished && siteEnabled(provider) && sheet.open && box.isConnected;}
  function retry(key) {
    cancel();
    confirmLogin.hidden=verify.hidden=canvas.hidden=true;
    official.hidden=hint.hidden=false;
    status.textContent=t(key);
    refresh.hidden=false;
  }
  async function step(first) {
    if (!visible()) return cancel();
    try {
      const result=await send(first?'begin':'poll');
      if (!visible()) return cancel();
      if (provider==='netease' && ['verify-phone','verify-site'].includes(result)) {
        // 8821 is a challenge, not a session. Resume only after a user action.
        canvas.hidden=true;
        status.textContent=t(result==='verify-site'?'qrSitePrompt':'qrPhonePrompt');
        official.hidden=false;
        verify.hidden=result!=='verify-site';
        confirmLogin.hidden=refresh.hidden=false;
        timer=setTimeout(()=>{if(visible())retry('qrExpired');},Math.max(0,expires-Date.now()));
        return;
      }
      if (result==='official-login' && provider==='netease') {
        retry('qrOfficial');
        refresh.hidden=false;
        return;
      }
      const failure={'invalid-qr':'qrInvalid','no-session':'qrNoSession','storage-error':'qrStorage',
        'rejected':'qrRejected','expired':'qrExpired'}[result];
      if (failure) return retry(failure);
      if (first && result.startsWith('https://')) {
        drawCode(canvas,result);
        canvas.hidden=false;
        refresh.hidden=provider!=='bilibili';
        status.textContent=t(waiting);
      } else if (result==='saved') {
        finished=true;
        cancel();
        sheet.close();
        loginSuccess(provider,after);
        return;
      } else if (result==='confirm' || result==='waiting') {
        canvas.hidden=false;
        official.hidden=true;
        status.textContent=t(result==='confirm'?'qrConfirm':waiting);
      }
      else if (result!=='waiting') throw Error();
      timer=setTimeout(()=>step(false),provider==='netease'?2500:2000);
    } catch {if (visible()) retry('qrFailed');else cancel();}
  }
  const expires=Date.now()+180000;
  const verify=command('qrVerify',async()=>{
    if(!visible())return;
    try {
      const result=await send('verify');
      if(visible()&&result==='expired')retry('qrExpired');
    } catch {if(visible())status.textContent=t('qrFailed');}
  });
  const confirmLogin=command('qrResume',()=>{
    if(!visible()||confirmLogin.hidden)return;
    clearTimeout(timer);
    confirmLogin.hidden=verify.hidden=refresh.hidden=true;
    status.textContent=t('loading');
    step(false);
  },'primary');
  confirmLogin.hidden=verify.hidden=true;
  const refresh=command('qrRefresh',()=>signIn(provider,after),'primary');
  refresh.hidden=canvas.hidden=true;
  status.setAttribute('role','status');
  const official=command('openSite',()=>{
    cancel();
    const verify=provider==='netease';
    openSite(provider,verify?cloudHome+'login':biliHome,t(provider),null,verify,after);
  },'soft');
  official.hidden=true;
  const hint=node('small',t(provider==='bilibili'?'scanBili':'scanCloud'),'scanHint');
  if(provider==='bilibili' && typeof nativeModel!=='undefined')box.append(loginTabs(false,after));
  box.append(...(provider==='bilibili'?[hint,canvas]:[canvas,hint]),status,verify,confirmLogin,refresh);
  box.append(official);
  modal(label,box);
  sheet.classList.add('loginSheet');
  box.dataset.provider=provider;
  activeLogin={cancel,provider};
  // A close event from the previous dialog may still be queued when we reopen it.
  function closed() {if (!sheet.open) cancel();}
  sheet.addEventListener('close',closed);
  step(true);
}
