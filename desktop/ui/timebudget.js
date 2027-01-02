'use strict';

// Same source priority and rounding as TimeBudgetResult on macOS. Desktop times are seconds.
function timeMatches(minutes,offlineFiles=null) {
  const seen=new Set(),finished=new Set(state.played);
  const history=new Map(state.history.map(e=>[e.media,e]));
  const local=offlineFiles && new Set(state.downloads.filter(e=>offlineFiles[e.id]).map(e=>e.media));
  const matches=[];
  for(const entry of [...allEpisodes(),...state.history,...state.queue,...state.downloads]){
    const id=entry.media;
    if(!id || seen.has(id) || finished.has(id) || entry.live || (local && !local.has(id)))continue;
    seen.add(id);
    const saved=history.get(id)||savedProgress(entry),active=current?.media===id;
    const position=active?(audio?.currentTime??current.position):saved?.position;
    const playingLength=active && (audio?.duration>0?audio.duration:current.total);
    const length=Number.isFinite(playingLength)&&playingLength>0?playingLength:
      saved?.total>0?saved.total:duration(entry);
    const rate=isMusicItem(entry)?1:parseFloat(state.prefs.speed);
    if(!(rate>0 && Number.isFinite(rate) && Number.isFinite(length)))continue;
    const remaining=Math.ceil((Math.round(length*1000)-Math.max(0,Math.round((position??0)*1000)))/(1000*rate));
    if(remaining>0 && remaining<=minutes*60)matches.push({entry,minutes:Math.ceil(remaining/60),rate});
  }
  return matches.sort((a,b)=>a.minutes-b.minutes);
}
function timeBudgetSheet(){
  let minutes=18,available=null;
  const minutesValue=node('strong'),count=node('strong'),list=node('div');
  const summary=row(node('span',t('fitCount')),count,node('span',parseFloat(state.prefs.speed)+'×'));
  summary.classList.add('fitSummary');
  const slider=node('input'),offline=node('input'),filter=node('label');
  slider.type='range';
  slider.max=179; // The native range starts at zero.
  slider.step=1;
  slider.onchange=()=>update(Number(slider.value)+1);
  offline.type='checkbox';
  label(offline,'offline');
  filter.append(offline,t('offline'));
  offline.onchange=async()=>{
    if(!offline.checked){available=null;update(minutes);return;}
    available={};
    list.replaceChildren();
    count.textContent='';
    try{
      const found=JSON.parse(await call('files'));
      if(!sheet.open || !offline.isConnected || !offline.checked)return;
      available=found;
      // Only update the download entries checked for offline playback.
      for(const {id} of state.downloads){
        if(found[id])files[id]=found[id];
        else delete files[id];
      }
    }catch{if(offline.isConnected && offline.checked)notice('storage');}
    if(offline.isConnected && offline.checked)update(minutes);
  };
  const less=button('−',()=>update(minutes-1)),more=button('+',()=>update(minutes+1));
  less.dataset.action='fitLess';
  more.dataset.action='fitMore';
  for(const [control,sign] of [[less,'−'],[more,'+']])control.title=sign+' 1 '+t('minutes');
  const stepper=row(node('span',t('fitHave')),minutesValue,node('span',t('minutes')),more,less);
  stepper.classList.add('fitStepper');
  function update(value,keepPosition=false){
    minutes=Math.max(1,Math.min(180,value));
    slider.value=minutes-1;
    less.disabled=minutes===1;
    more.disabled=minutes===180;
    minutesValue.textContent=String(minutes);
    slider.title=[t('fitHave'),minutes,t('minutes')].join(' ');
    const matches=timeMatches(minutes,available);
    count.textContent=String(matches.length);
    list.replaceChildren();
    if(!matches.length)list.append(node('p',t('fitNone')));
    for(const match of matches){
      const {entry,minutes,rate}=match;
      const choice=button('',()=>{
        sheet.close();
        if(current?.media!==entry.media || !audio || audio.paused || audio.ended)select(entry);
      },'record fitChoice');
      choice.append(node('strong',entry.title),node('small',entry.show||''),
        node('small',[t('fitLeft'),minutes,t('minutes'),'·',rate+'×'].join(' ')));
      list.append(choice);
    }
    if(!keepPosition)sheet.scrollTop=0;
  }
  modal('fitTime',stepper,slider,filter,summary,list);
  sheet.classList.add('fitSheet');
  sheet.firstChild.lastChild.replaceWith(command('fitClear',()=>sheet.close(),'soft'));
  for(const child of sheet.children)if(child!==list)child.classList.add('fitControls');
  // A playing episode can enter the list at a minute boundary while the panel is open.
  function playingMinute(){
    if(!current || !audio || audio.paused)return '';
    const speed=isMusicItem(current)?1:parseFloat(state.prefs.speed);
    return current.media+' '+Math.ceil(((audio.duration||duration(current))-audio.currentTime)/(60*speed));
  }
  let last=playingMinute();
  const timer=setInterval(()=>{
    if(!sheet.open || !list.isConnected){clearInterval(timer);return;}
    const next=playingMinute();
    if(next!==last){last=next;update(minutes,true);}
  },1000);
  sheet.addEventListener('close',()=>clearInterval(timer),{once:true});
  update(minutes);
}
