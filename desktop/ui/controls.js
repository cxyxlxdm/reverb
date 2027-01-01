'use strict';

// Only the packaged local page can project controls into the host. The DOM owns
// layout and callbacks. A new element gets a new id, even for the same route.
const desktopControls=(()=>{
  if (typeof bridge==='undefined') return null;
  const ids=new WeakMap(), revisions=new WeakMap();
  let serial=0, bound=new Map(), previous='', scheduled=false, running=false, dirty=false;
  let focus=null;
  const selector=mediaSelector+',nav button,nav select,aside button,#query,main input[type=search],main select,main .segments button,.musicPages button,.musicTabs button,#playerWindow input[type=range]';
  // Avoid measuring thousands of offscreen cues on every frame of a smooth
  // scroll. Rows can wrap, so locate the first visible one by its real offset.
  function* candidates(frame) {
    if (frame?.id!=='playerWindow') {
      yield* (frame||document).querySelectorAll(selector);
      return;
    }
    yield* frame.querySelectorAll('.stampCover,.lyricsPane>.group button,.musicPages button,input[type=range],.record');
    const lines=frame.querySelector('.lyricLines');
    if (!lines) return;
    const rows=lines.children,top=lines.scrollTop,end=top+lines.clientHeight;
    let lo=0,hi=rows.length;
    while (lo<hi) {
      const mid=(lo+hi)>>1,el=rows[mid];
      if (el.offsetTop+el.offsetHeight<=top) lo=mid+1;else hi=mid;
    }
    for (let i=lo;i<rows.length && rows[i].offsetTop<end;i++) yield rows[i];
  }
  function spec(el,frame) {
    if (frame && !frame.contains(el)) return;
    const r=el.getBoundingClientRect();
    if (r.width<15 || r.height<8 || r.bottom<=0 || r.top>=innerHeight || r.left<0 || r.right>innerWidth+1) return;
    // Do not put a native child on top of a sticky header or a clipped list.
    const media=el.matches(mediaSelector);
    let top=r.top,bottom=r.bottom;
    const list=el.closest('.lyricLines,.queueRows');
    const viewport=list || (media && !frame && el.closest('main'));
    if (viewport) {
      const bounds=viewport.getBoundingClientRect();
      top=Math.max(top,bounds.top);
      bottom=Math.min(bottom,bounds.bottom);
    }
    if (top<0 || bottom>innerHeight+1 || bottom-top<4) return;
    const x=r.left+r.width/2;
    // The invisible fallback range thumb can extend into the title by a few pixels.
    const probes=el.closest('footer')?[r.top+r.height/2]:[top+2,bottom-2];
    if (!probes.every(y=>el.contains(document.elementFromPoint(x,y)))) return;
    if (el.closest('footer')?.getAnimations().some(a=>a.playState==='running')) return;
    if (el.closest('[data-sliding]') || frame?.getAnimations().some(a=>a.playState==='running')) return;
    if (!ids.has(el)) ids.set(el,++serial);
    const style=getComputedStyle(el);
    const kind=media?'media':el.type==='search'?'search':el.type==='range'?'range':el.tagName==='SELECT'?'choice':
      el.closest('aside')?'side':el.closest('.musicTabs')?'music':'segment';
    const pad=kind==='side'?38:kind==='search'?2:0;
    const item={id:ids.get(el),kind,x:Math.round(r.left+pad),y:Math.round(r.top),
      w:Math.round(r.width-pad),h:Math.round(r.height-(kind==='music'?5:0)),
      label:el.getAttribute('aria-label')||el.placeholder||el.textContent,
      size:Math.round(parseFloat(style.fontSize)),selected:el.classList.contains('active'),
      disabled:!!el.disabled,focus:focus===el};
    if (media) {
      const details=mediaSpec(el,r);
      if (!details) return;
      Object.assign(item,details,{offset:Math.round(top-r.top),full:item.h,y:Math.round(top),h:Math.round(bottom)-Math.round(top)});
    }
    if (kind==='search') Object.assign(item,{value:el.value,revision:revisions.get(el)||0,
      placeholder:el.placeholder,limit:el.maxLength>0?el.maxLength:8192});
    if (kind==='choice') Object.assign(item,{options:Array.from(el.options,o=>o.text),value:el.selectedIndex});
    if (kind==='range') Object.assign(item,{max:Math.round(+el.max/(+el.step||1)),
      value:Math.round(+el.value/(+el.step||1))});
    return item;
  }
  function clear() {
    for (const el of bound.values()) el.removeAttribute('data-native');
    bound.clear();
    previous='';
  }
  async function flush() {
    scheduled=false;
    if (running) {dirty=true;return;}
    if (!state?.consent) return clear();
    const frame=$('#sheet[open]')||$('#privacy[open]')||$('#playerWindow[open]');
    const fields=[],next=new Map();
    if (!document.body.inert && !document.hidden && (!frame || frame.id==='playerWindow' || frame.classList.contains('queueSheet'))) {
      for (const el of candidates(frame)) {
        const item=spec(el,frame);
        if (!item) continue;
        fields.push(item);
        next.set(item.id,el);
      }
    }
    const root=getComputedStyle(document.body);
    const color=k=>root.getPropertyValue('--'+k).trim();
    // The native color parsers only accept literals. Resolve the dark theme's
    // 48% accent / 52% white mix separately from the solid button fill.
    const fill=color('fill');
    const accent=color('accent').startsWith('color-mix')?
      fill.replace(/[0-9a-f]{2}/gi,pair=>Math.round(parseInt(pair,16)*.48+255*.52).toString(16)):color('accent');
    const payload=JSON.stringify({fields,ink:color('ink'),paper:color('paper'),panel:color('panel'),
      toolbar:color('toolbar'),accent,fill,muted:color('muted'),art:!!state.prefs.art});
    if (payload===previous) return;
    focus=null;
    running=true;
    try {
      const count=await call('controls',payload);
      if (Number(count)!==fields.length) throw Error('controls');
      for (const [id,el] of bound) if (!next.has(id)) el.removeAttribute('data-native');
      for (const item of fields) next.get(item.id).dataset.native=item.kind;
      bound=next;
      previous=payload;
    } catch {clear();}
    finally {
      running=false;
      if (dirty) {dirty=false;schedule();}
    }
  }
  function schedule() {
    if (scheduled) return;
    scheduled=true;
    requestAnimationFrame(flush);
  }
  function receive({id,event,value,revision}) {
    if (!state?.consent || privacy.open || document.body.inert) return;
    const el=bound.get(id);
    if (!el?.isConnected || el.disabled) return;
    if (sheet.open ? !el.closest('#sheet.queueSheet') : $('#playerWindow[open]') && !el.closest('#playerWindow')) return;
    if (event==='click') el.click();
    if (event==='context') el.dispatchEvent(new MouseEvent('contextmenu',{bubbles:true,cancelable:true}));
    if (event==='horizontal') el.dispatchEvent(new WheelEvent('wheel',{deltaX:value,bubbles:true,cancelable:true}));
    if (event==='arrow') {
      const next=value===1?el.nextElementSibling:el.previousElementSibling;
      if (next?.tagName==='BUTTON') {
        const scope=el.closest('nav')?'nav':el.closest('aside')?'aside':el.closest('.musicTabs')?'.musicTabs':el.closest('.musicPages')?'.musicPages':'.segments';
        next.click();
        document.querySelector(scope+' button.active')?.focus({preventScroll:true});
      }
    }
    if (event==='escape') {
      if (sheet.open) sheet.close();
      else if (view==='player') closePlayer();
      else document.onkeydown({key:'Escape',target:document.body});
    }
    if (event==='focus') el.onfocus?.();
    if (event==='input' || event==='enter') {
      revisions.set(el,revision);
      if (el.value!==value) {
        el.value=value;
        el.dispatchEvent(new Event('input',{bubbles:true}));
      }
      if (event==='enter' && el.isConnected) {
        if (el.form) el.form.requestSubmit();
        else el.dispatchEvent(new KeyboardEvent('keydown',{key:'Enter',bubbles:true}));
      }
    }
    if (event==='choose') {
      if (el.tagName==='SELECT') el.selectedIndex=value;
      else el.value=value*(+el.step||1);
      el.dispatchEvent(new Event('input',{bubbles:true}));
      el.dispatchEvent(new Event('change',{bubbles:true}));
    }
    if (event==='shortcut') document.onkeydown({key:value,ctrlKey:true,target:document.body,preventDefault(){}});
    if (event==='scroll') {
      const list=el.closest('.lyricLines');
      if (list) list.manualUntil=Date.now()+3500;
      (list||el.closest('.queueRows,.reading')||$('main')).scrollBy(0,value);
    }
    schedule();
  }
  function start() {
    new MutationObserver(schedule).observe(document.documentElement,{attributes:true,attributeFilter:['class','style']});
    new MutationObserver(schedule).observe(document.body,{childList:true,subtree:true,attributes:true,
      attributeFilter:['class','hidden','open','inert','disabled','max','data-sliding','data-art','aria-pressed']});
    const resize=new ResizeObserver(schedule);
    for (const el of [document.body,content,$('main'),$('header'),$('footer')]) resize.observe(el);
    for (const name of ['scroll','visibilitychange','animationend','transitionend','change'])
      document.addEventListener(name,schedule,true);
    document.addEventListener('focusin',e=>{
      if (e.target.matches(selector)) {focus=e.target;schedule();}
    });
    matchMedia('(prefers-color-scheme:dark)').addEventListener('change',schedule);
    schedule();
  }
  return {start,receive,schedule};
})();
