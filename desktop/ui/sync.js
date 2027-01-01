'use strict';

// Reverb LAN v1. The native hosts handle bounded TCP frames only.
async function exchange(transport,initiator,confirm,merge,snapshot,live) {
  const subtle=crypto.subtle,utf8=new TextEncoder(),decoder=new TextDecoder('utf-8',{fatal:true});
  const random=n=>crypto.getRandomValues(new Uint8Array(n));
  const require=ok=>{if (!ok) throw Error('protocol');};
  const hash=data=>subtle.digest('SHA-256',data);
  function encode(data) {
    const bytes=new Uint8Array(data);
    let s='';
    for (let i=0;i<bytes.length;i+=8192) s+=String.fromCharCode(...bytes.subarray(i,i+8192));
    return btoa(s).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');
  }
  function unpack(s) {
    require(typeof s==='string');
    return Uint8Array.from(atob(s.replace(/-/g,'+').replace(/_/g,'/')),c=>c.charCodeAt(0));
  }
  const curve={name:'ECDH',namedCurve:'P-256'};
  const pair=await subtle.generateKey(curve,false,['deriveBits']);
  const nonce=random(16);
  await transport('write',JSON.stringify({t:'hello',v:1,name:'Reverb Desktop',id:encode(random(16)),
    nonce:encode(nonce),pub:encode(await subtle.exportKey('raw',pair.publicKey)),live:!!live}));
  const hello=JSON.parse(await transport('read'));
  require(hello.t==='hello' && hello.v===1);
  const other=unpack(hello.nonce),pub=unpack(hello.pub);
  require(other.length===16 && pub.length===65 && pub[0]===4);
  const remote=await subtle.importKey('raw',pub,curve,false,[]);
  const secret=await subtle.deriveBits({name:'ECDH',public:remote},pair.privateKey,256);
  const shared=await subtle.importKey('raw',secret,'HKDF',false,['deriveBits','deriveKey']);
  const kdf=(info,salt)=>({name:'HKDF',hash:'SHA-256',info:utf8.encode(info),salt});
  const salt=await hash(new Uint8Array(initiator?[...nonce,...other]:[...other,...nonce]));
  const key=await subtle.deriveKey(kdf('reverb-lan-v1',salt),shared,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);
  const code=await subtle.deriveBits(kdf('reverb-sas',new Uint8Array(32)),shared,32);
  const pin=String(new DataView(code).getUint32(0)%1000000).padStart(6,'0');
  async function send(t,data={}) {
    const iv=random(12);
    const ciphertext=await subtle.encrypt({name:'AES-GCM',iv},key,utf8.encode(JSON.stringify({t,...data})));
    await transport('write',JSON.stringify({n:encode(iv),c:encode(ciphertext)}));
  }
  async function expect(type) {
    const frame=JSON.parse(await transport('read'));
    const iv=unpack(frame.n);
    require(iv.length===12);
    const data=await subtle.decrypt({name:'AES-GCM',iv},key,unpack(frame.c));
    const value=JSON.parse(decoder.decode(data));
    require(!type || value.t===type);
    return value;
  }
  const chunk=256*1024,max=64*1024**2;
  async function upload() {
    const data=utf8.encode(JSON.stringify(snapshot()));
    const size=data.length,chunks=Math.ceil(size/chunk);
    require(size<=max);
    await send('offer',{size,chunks,sha256:encode(await hash(data))});
    for (let i=0;i<chunks;i++) await send('chunk',{i,d:encode(data.subarray(i*chunk,(i+1)*chunk))});
  }
  async function download() {
    const {size,chunks,sha256}=await expect('offer');
    require(Number.isInteger(size) && size>0 && size<=max && chunks===Math.ceil(size/chunk));
    const data=new Uint8Array(size);
    for (let i=0;i<chunks;i++) {
      const piece=await expect('chunk'),bytes=unpack(piece.d);
      require(piece.i===i && bytes.length===Math.min(chunk,size-i*chunk));
      data.set(bytes,i*chunk);
    }
    require(encode(await hash(data))===sha256);
    await merge(JSON.parse(decoder.decode(data)));
  }
  if (!await confirm(pin)) {await send('cancel');return;}
  await send('confirm');
  await expect('confirm');
  if (initiator) {
    await send('request');
    await download();
    await upload();
    await expect('ack');
  } else {
    await expect('request');
    await upload();
    await download();
    await send('ack');
  }
  if (live && hello.live===true) await live(send,expect);
}

const peerIO=(op,data='')=>call('peer',JSON.stringify({op,data}));
const syncParts=['subscriptions','favorites','recent','notes','footprints','stats'];
const syncIds={
  subscriptions:e=>e.source.replace(/\/$/,''),
  favorites:e=>webUrl(e.media) && (e.guid||e.media),
  notes:n=>webUrl(n.entry.media) && (n.id||'desktop-'+n.date),
  stamps:n=>n.entry.guid||webUrl(n.entry.media)
};
function syncIndex(s) {
  return Object.fromEntries(Object.entries(syncIds).map(([kind,id])=>
    [kind,new Set(s[kind==='subscriptions'?'feeds':kind].map(id).filter(Boolean))]));
}
function ledger(items) {
  const now=Date.now(),result=new Map();
  for (const {kind,id,deletedAt} of items) {
    if (!Object.hasOwn(syncIds,kind) || !id || typeof id!=='string' ||
        !Number.isFinite(deletedAt) || deletedAt<now-90*86400000 || deletedAt>now+86400000) continue;
    const k=JSON.stringify([kind,id]);
    if ((result.get(k)?.deletedAt||0)<deletedAt) result.set(k,{kind,id,deletedAt});
  }
  return [...result.values()];
}
let tracked;
function trackChanges() {
  const next=syncIndex(state);
  if (tracked) {
    for (const [kind,ids] of Object.entries(tracked))
      for (const id of ids) if (!next[kind].has(id)) state.tombstones.push({kind,id,deletedAt:Date.now()});
    state.tombstones=ledger(state.tombstones).filter(x=>!next[x.kind].has(x.id));
  }
  tracked=next;
}
function syncSnapshot() {
  const data=subset(backup(),syncParts);
  delete data.desktop;
  data.tombstones=ledger(state.tombstones);
  return data;
}
function syncMerge(data) {
  const filtered=subset(data,syncParts);
  delete filtered.desktop;
  const result=mergeBackup(filtered);
  result.tombstones=ledger([...state.tombstones,...(data.tombstones||[])]);
  for (const [kind,id] of Object.entries(syncIds)) {
    const deleted=new Set(result.tombstones.filter(x=>x.kind===kind).map(x=>x.id));
    const key=kind==='subscriptions'?'feeds':kind;
    result[key]=result[key].filter(x=>!deleted.has(id(x)));
  }
  // Preserve cached episodes when the other peer uses a trailing slash.
  const known=new Map(state.feeds.map(f=>[syncIds.subscriptions(f),f]));
  const sources=new Set();
  result.feeds=result.feeds.filter(f=>{
    const id=syncIds.subscriptions(f);
    if (sources.has(id) || (known.has(id) && known.get(id)!==f)) return false;
    sources.add(id);
    return true;
  });
  return result;
}

function pairing() {
  const input=node('input'),adapters=node('div'),error=node('p');
  input.placeholder='192.168.1.10:47820';
  label(input,'peerAddress');
  const handoff=node('input'),opt=node('label');
  handoff.type='checkbox';
  opt.append(handoff,t('handoff'));
  modal('pairing',node('p',t('pairHelp')),node('small',t('pairPrivacy')),opt,
    row(input,command('connectPeer',()=>run(input.value.trim(),true),'primary')),error,adapters);
  peerIO('addresses').then(s=>{
    const list=JSON.parse(s);
    if (list.length) adapters.append(node('p',t('receivePeer')),...list.map(ip=>
      button(ip+':47820',()=>run(ip+':47820',false),'soft')));
  }).catch(()=>{});
  async function run(target,initiator) {
    if (pairing.active) return;
    const allowLive=handoff.checked;
    if (busy || jobs.size) {error.textContent=t('downloading');return;}
    if (!/^\d{1,3}(\.\d{1,3}){3}(:\d{4,5})?$/.test(target) || !crypto.subtle)
      {error.textContent=t('pairError');return;}
    if (!target.includes(':')) target+=':47820';
    pairing.active=true;
    const progress=node('p',t('pairWait'));
    const cancel=command('cancel',()=>sheet.close());
    modal('pairing',node('strong',target),progress,cancel);
    let cancelled=false,rejectPin,timer;
    const abort=()=>{
      cancelled=true;
      rejectPin?.(Error());
      peerIO('close').catch(()=>{});
    };
    const active=()=>{if (!sheet.open || cancelled || !progress.isConnected) throw Error();};
    sheet.addEventListener('close',abort,{once:true});
    const confirm=pin=>new Promise((resolve,reject)=>{
      active();
      rejectPin=reject;
      timer=setTimeout(()=>reject(Error()),85000);
      progress.replaceChildren(node('strong',pin,'pairCode'),node('p',t('verifyPin')),
        command('matchPin',()=>{
          clearTimeout(timer);
          progress.textContent=t('pairWait');
          resolve(true);
        },'primary'));
    });
    let ok=false,taken;
    const live=async(send,receive)=>{
      active();
      ok=true;
      cancel.textContent=t('done');
      const hint=node('p'),take=command('takeOver',()=>{},'primary');
      take.hidden=true;
      progress.replaceChildren(node('strong',t('paired')),hint,take);
      hint.textContent=t('waitingEpisode');
      const onHint=(ep,position,request)=>{
        hint.textContent=ep?ep.title+' · '+time(position/1000):t('waitingEpisode');
        take.hidden=!ep;
        take.onclick=()=>{take.disabled=true;request();};
      };
      taken=await handoffSession(send,receive,onHint,active).catch(error=>{
        if (take.disabled) ok=false;
        throw error;
      });
    };
    try {
      await peerIO(initiator?'connect':'listen',target);
      active();
      if (!initiator) await peerIO('accept');
      await exchange(async(op,data)=>{active();return peerIO(op,data);},initiator,confirm,async data=>{
        active();
        const next=syncMerge(data);
        if (!await call('save',JSON.stringify(next))) throw Error();
        state=next;
        tracked=syncIndex(state);
        if (!audio) current=state.history[0];
      },syncSnapshot,allowLive?live:null);
      ok=true;
    } catch { /* A closed dialog cancels both directions. */ }
    finally {
      clearTimeout(timer);
      sheet.removeEventListener('close',abort);
      await peerIO('close').catch(()=>{});
      pairing.active=false;
      if (!cancelled && progress.isConnected && sheet.open) {
        sheet.close();
        refreshView();
        if (taken) replay(taken.entry,taken.seconds);
        else notice(ok?'done':'pairError');
      }
    }
  }
}

// Optional LAN v1 handoff. A take request is valid for one specific episode only.
function playbackFrame() {
  if (!audio || !current || current.local || current.guide || current.online || current.live ||
      !webUrl(current.media) || isAudius(current.media)) return {};
  return {ep:toEpisode({...current,summary:''}),playing:!audio.paused && !audio.ended,
    pos:Math.round(audio.currentTime*1000),dur:Math.round(audio.duration*1000)||0,
    rate:audio.playbackRate,at:Date.now()};
}
function transferable(ep) {
  return ep && typeof ep.id==='string' && ep.id && !ep.isLive && webUrl(ep.audioUrl) &&
    !isAudius(ep.audioUrl) && !/^(audius-track|netease-track|local-music):/.test(ep.id);
}
async function handoffSession(write,receive,hint,active) {
  let chain=Promise.resolve(),requested,timeout,ticking=false,ended=false,last='';
  const send=(type,body)=>{
    chain=chain.then(()=>{active();return write(type,body);});
    return chain;
  };
  // Both native hosts require ordered writes while a read is pending.
  let fail;
  const failed=new Promise((_,reject)=>{fail=reject;});
  const tick=setInterval(async()=>{
    if (ticking || ended) return;
    ticking=true;
    try {
      const status=playbackFrame();
      const signature=JSON.stringify([status.ep?.id,status.pos,status.playing]);
      if (status.playing || last!==signature) await send('pb',status);
      last=signature;
    } catch (error) {fail(error);}
    finally {ticking=false;}
  },1000);
  try {
    await send('pb',playbackFrame());
    while (true) {
      const msg=await Promise.race([receive(),failed]);
      active();
      if (msg.t==='ping') {
        await send('pong',{t0:msg.t0,t1:Date.now(),t2:Date.now()});
      } else if (msg.t==='pb' && !requested) {
        const ep=msg.playing===true && transferable(msg.ep)?msg.ep:null;
        hint(ep,msg.pos,()=>{
          if (!ep || requested || ended) return;
          requested={id:ep.id,url:webUrl(ep.audioUrl)};
          timeout=setTimeout(()=>fail(Error()),8000);
          send('take',{expected:ep.id}).catch(fail);
        });
      } else if (msg.t==='take') {
        const status=playbackFrame();
        if (requested || !status.playing || status.ep.id!==msg.expected) {
          await send('taken',{none:true});
        } else {
          audio.pause();
          await send('taken',playbackFrame());
        }
      } else if (msg.t==='taken' && requested) {
        if (msg.playing!==false || !transferable(msg.ep) || msg.ep.id!==requested.id ||
            webUrl(msg.ep.audioUrl)!==requested.url || !Number.isFinite(msg.pos)) throw Error();
        return {entry:fromEpisode(msg.ep),seconds:Math.max(0,msg.dur>0?Math.min(msg.pos,msg.dur):msg.pos)/1000};
      }
    }
  } finally {
    ended=true;
    clearInterval(tick);
    clearTimeout(timeout);
  }
}
