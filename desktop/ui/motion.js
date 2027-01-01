'use strict';

const reducedMotion=matchMedia('(prefers-reduced-motion: reduce)');
function slideIn(element,from) {
  if (!element || !from || reducedMotion.matches) return;
  element.dataset.sliding='1';
  const animation=element.animate([{transform:'translateX('+from+'px)'},{transform:'translateX(0)'}],
    {duration:160,easing:'ease-out'});
  animation.onfinish=animation.oncancel=()=>delete element.dataset.sliding;
}

// Let horizontal strips and vertical lists keep their own scrolling. Settle only
// the mounted page, even if a query completes while a gesture is still in flight.
function pager(target,body,pages,selected,move,indicator) {
  const index=pages.indexOf(selected);
  if (index<0) return;
  let start, distance=0, timer;
  const ignored='input,select,textarea,.strip,.categoryTabs,dialog:not(#playerWindow)';
  function drag(dx) {
    distance=dx;
    if (reducedMotion.matches) return;
    body.dataset.sliding="1";
    const direction=Math.sign(dx);
    const neighbor=pages[index+direction];
    const progress=Math.min(1,Math.abs(dx)/Math.max(1,body.clientWidth));
    body.style.transform='translateX('+(-direction*progress*(neighbor?90:24))+'px)';
    if (indicator && neighbor) {
      const next=target.querySelector('[data-action="'+neighbor+'"]');
      const active=indicator.parentElement;
      const shift=next.offsetLeft-active.offsetLeft+(next.offsetWidth-active.offsetWidth)/2;
      indicator.style.transform='translateX('+shift*progress+'px)';
    } else if (indicator) indicator.style.transform='';
  }
  function settle(cancel=false) {
    clearTimeout(timer);
    start=null;
    if (!body.isConnected) return;
    const direction=Math.sign(distance);
    const next=pages[index+direction];
    const commit=!cancel && next && Math.abs(distance)>=70;
    distance=0;
    if (commit) return move(next);
    delete body.dataset.sliding;
    for (const el of [body,indicator]) {
      if (!el) continue;
      const from=el.style.transform;
      el.style.transform='';
      if (from && !reducedMotion.matches) slideIn(el,parseFloat(from.slice('translateX('.length)));
    }
  }
  target.onwheel=e=>{
    if (!body.isConnected || e.ctrlKey || e.target.closest(ignored) || Math.abs(e.deltaX)<=Math.abs(e.deltaY)) return;
    e.preventDefault();
    if (Date.now()<swipeLock) return;
    drag(distance+e.deltaX*(e.deltaMode===1?16:e.deltaMode===2?body.clientWidth:1));
    clearTimeout(timer);
    timer=setTimeout(()=>{
      if (!body.isConnected) return;
      if (Math.abs(distance)>=70) swipeLock=Date.now()+240;
      settle();
    },85);
  };
  target.ontouchstart=e=>{
    clearTimeout(timer);
    if (e.touches.length!==1 || e.target.closest(ignored)) return settle(true);
    start=e.touches[0];
  };
  target.ontouchmove=e=>{
    if (!start) return;
    const dx=start.clientX-e.touches[0].clientX, dy=start.clientY-e.touches[0].clientY;
    if (Math.abs(dy)>Math.abs(dx)) return settle(true);
    if (Math.abs(dx)>5) {e.preventDefault();drag(dx);}
  };
  target.ontouchend=()=>settle();
  target.ontouchcancel=()=>settle(true);
}

// Mirrors macOS DissolveParticles.swift. A placeholder holds the previous
// bar's height while it disperses. No delayed callback owns the audio session.
let cancelDissolve;
function dismissBar() {
  const rect=$('footer').getBoundingClientRect();
  remember();
  stop();
  if (!rect.height || reducedMotion.matches) return;
  const ghost=node('div','','barGhost'),canvas=node('canvas','','dissolve');
  canvas.setAttribute('aria-hidden','true');
  ghost.style.height=rect.height+'px';
  const ratio=window.devicePixelRatio||1, height=Math.ceil(rect.height+250);
  canvas.width=Math.ceil(rect.width*ratio);
  canvas.height=height*ratio;
  canvas.style.height=height+'px';
  const ctx=canvas.getContext('2d');
  if (!ctx) return;
  ctx.scale(ratio,ratio);
  document.body.append(ghost,canvas);
  const accent=getComputedStyle(canvas).color;
  const darks=['#3a3f4a','#2e333d','#4a4e57'];
  const step=rect.height/8.5,shards=[],random=Math.random;
  for (let y=step/2;y<rect.height+step/2;y+=step) {
    for (let x=step/2;x<rect.width+step/2;x+=step) {
      const left=x<rect.width*.3,r=random(),up=random()<.7;
      const angle=(up?-120+random()*60:random()*360)*Math.PI/180;
      const speed=up?200+random()*360:100+random()*220;
      shards.push({x,y:y+height-rect.height,vx:speed*Math.cos(angle),vy:speed*Math.sin(angle),
        color:y<rect.height*.06?accent:left?darks[Math.floor(r*3)]:x>rect.width*.76 && r<.3?accent:'#8c8c8c',
        size:step*(left ? .55+.45*random() : .35+.35*random()),life:600+random()*400,delay:random()*60});
    }
  }
  const start=performance.now();
  let frame;
  const collapse=setTimeout(()=>{
    ghost.animate([{height:rect.height+'px'},{height:'0px'}],
      {duration:320,easing:'cubic-bezier(.22,.82,.25,1.04)'}).onfinish=()=>ghost.remove();
  },650);
  const cleanup=()=>{
    cancelAnimationFrame(frame);
    clearTimeout(collapse);
    ghost.remove();
    canvas.remove();
    cancelDissolve=null;
  };
  function draw(now) {
    const elapsed=now-start;
    if (elapsed>1090 || reducedMotion.matches) return cleanup();
    ctx.clearRect(0,0,rect.width,height);
    for (const s of shards) {
      const time=elapsed-s.delay, progress=time/s.life;
      if (time<0 || progress>=1) continue;
      const opacity=(1-progress)**2.5;
      if (opacity<=.02) continue;
      const size=s.size*(1-.35*progress), shift=(1-Math.exp(-2.4*time/1000))/2.4;
      ctx.globalAlpha=opacity;
      ctx.fillStyle=s.color;
      ctx.fillRect(s.x+s.vx*shift-size/2,s.y+s.vy*shift-size/2,size,size);
    }
    frame=requestAnimationFrame(draw);
  }
  cancelDissolve=cleanup;
  frame=requestAnimationFrame(draw);
}

// InkWave in PlayerView.swift, using the same three sine bands and 24 Hz cap.
// Each cover owns its clock. Pausing freezes the phase, detaching stops the loop.
function inkWave() {
  const canvas=node('canvas','','inkWave');
  canvas.width=800;
  canvas.height=680;
  canvas.setAttribute('aria-hidden','true');
  const ctx=canvas.getContext('2d');
  let frame=0,last=0,elapsed=0;
  function paint() {
    if (!ctx) return;
    const {width,height}=canvas;
    ctx.clearRect(0,0,width,height);
    ctx.strokeStyle=getComputedStyle(canvas).color;
    for (let i=0;i<3;i++) {
      ctx.globalAlpha=.18-.04*i;
      ctx.lineWidth=4+2*i;
      ctx.beginPath();
      const phase=elapsed*(.6+.25*i)+i;
      for (let x=0;x<=width+12;x+=12) {
        const amplitude=.06*(i+1);
        const y=height*(.4+.12*i+amplitude*Math.sin(x/width*(1.2+.4*i)*2*Math.PI+phase));
        ctx.lineTo(x,y);
      }
      ctx.stroke();
    }
  }
  function run(now) {
    frame=0;
    if (!canvas.isConnected || reducedMotion.matches || !audio || audio.paused ||
        document.hidden || sheet.open) {last=0;return;}
    if (now-last>=1000/24) {
      if (last) elapsed+=Math.min(100,now-last)/1000;
      last=now;
      paint();
    }
    frame=requestAnimationFrame(run);
  }
  canvas.sync=()=>{
    if (!frame) {paint();run(performance.now());}
  };
  return canvas;
}
function syncWave() { $('.inkWave')?.sync(); }
reducedMotion.addEventListener('change',syncWave);
document.addEventListener('visibilitychange',syncWave);
sheet.addEventListener('close',syncWave);
