'use strict';

function drawCode(canvas,text) {
  const matrix=QrCode.encode(text);
  const scale=Math.max(4,Math.floor(280/(matrix.size+8)));
  canvas.height=canvas.width=(matrix.size+8)*scale;
  const ctx=canvas.getContext('2d');
  ctx.fillStyle='#fff';
  ctx.fillRect(0,0,canvas.width,canvas.height);
  ctx.fillStyle='#000';
  for (let y=0;y<matrix.size;y++) for (let x=0;x<matrix.size;x++)
    if (matrix.at(x,y)) ctx.fillRect((x+4)*scale,(y+4)*scale,scale,scale);
}

let activeLogin;
function signIn(provider,after) {
  if (!siteEnabled(provider)) return;
  if (activeSite) return confirmAction('endSession',async()=>{
    await endSite();signIn(provider,after);
  },t('switchSite'));
  activeLogin?.cancel();
  const canvas=node('canvas'),status=node('p',t('loading')),box=node('div','','qrLogin');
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
    canvas.hidden=true;
    status.textContent=t(key);
    refresh.hidden=false;
  }
  async function step(first) {
    if (!visible()) return cancel();
    try {
      const result=await send(first?'begin':'poll');
      if (!visible()) return cancel();
      if (result==='official-login' && provider==='netease') {
        retry('qrOfficial');
        refresh.hidden=true;
        official.className='primary';
        official.textContent=t('verifyOnline');
        return;
      }
      const failure={'invalid-qr':'qrInvalid','no-session':'qrNoSession','storage-error':'qrStorage',
        'rejected':'qrRejected','expired':'qrExpired'}[result];
      if (failure) return retry(failure);
      if (first && result.startsWith('https://')) {
        drawCode(canvas,result);
        canvas.hidden=false;
        status.textContent=t('qrWaiting');
      } else if (result==='saved') {
        finished=true;
        cancel();
        sheet.close();
        sitePages[provider]={};
        refreshView();
        notice('loginSaved');
        after?.();
        return;
      } else if (result==='confirm') status.textContent=t('qrConfirm');
      else if (result!=='waiting') throw Error();
      timer=setTimeout(()=>step(false),provider==='netease'?2500:2000);
    } catch {if (visible()) retry('qrFailed');else cancel();}
  }
  const refresh=command('qrRefresh',()=>signIn(provider,after),'primary');
  refresh.hidden=canvas.hidden=true;
  status.setAttribute('role','status');
  const official=command('siteAccount',()=>{
    cancel();
    const verify=provider==='netease';
    openSite(provider,verify?cloudHome+'login':biliHome,t(provider),null,verify,after);
  },'soft');
  box.append(canvas,status,refresh,node('small',t('qrInfo')),official);
  modal(label,box);
  activeLogin={cancel};
  // A close event from the previous dialog may still be queued when we reopen it.
  function closed() {if (!sheet.open) cancel();}
  sheet.addEventListener('close',closed);
  step(true);
}
