'use strict';

// The host owns image decoding, cropping and its memory cache. Keep a small
// thumbnail for clipped cells and transitions without a second network request.
const artworkJobs=new Map();
const visibleArt=new IntersectionObserver(entries=>{
  for (const {target,isIntersecting} of entries) {
    if (!target.isConnected) {visibleArt.unobserve(target);continue;}
    if (!isIntersecting) continue;
    visibleArt.unobserve(target);
    loadArtwork(target);
  }
});
async function loadArtwork(el) {
  for (const url of el.sources) {
    if (!state?.consent || !state.prefs.art || !el.isConnected) return;
    let request=artworkJobs.get(url);
    if (!request) {
      request=call('cover',url).finally(()=>artworkJobs.delete(url));
      artworkJobs.set(url,request);
    }
    try {
      const thumb=await request;
      if (!thumb || !el.isConnected || !state.consent || !state.prefs.art) continue;
      const img=node('img');
      img.alt='';
      img.src='data:image/jpeg;base64,'+thumb;
      el.append(img);
      el.dataset.art=url;
      return;
    } catch { /* Try the subscribed channel's artwork. */ }
  }
}

// Points in a 24-unit drawing space. Both hosts stroke these with their own
// vector APIs so transport and list commands have the same hit areas and symbols.
const symbols={
  play:[[6,3,21,12,6,21,6,3]],pause:[[7,4,7,20],[17,4,17,20]],
  prev:[[12,4,2,12,12,20,12,4],[22,4,12,12,22,20,22,4]],
  skip:[[2,4,12,12,2,20,2,4],[12,4,22,12,12,20,12,4]],
  refresh:[[20,10,18,6,14,4,9,4,5,7,4,12,6,17,10,20,15,20,19,17],[20,4,20,10,14,10]],
  close:[[5,5,19,19],[5,19,19,5]],plus:[[5,12,19,12],[12,5,12,19]],
  up:[[5,15,12,8,19,15]],down:[[5,9,12,16,19,9]],
  queue:[5,12,19].flatMap(y=>[[3,y,4,y],[8,y,21,y]]),
  moreActions:[5,12,19].map(x=>[x,12,x+.2,12]),
  heart:[[12,21,3,12,2,9,2.5,6,5,4,8,3.5,10,4.5,12,6.5,14,4.5,16,3.5,19,4,21.5,6,22,9,21,12,12,21]],
  info:[Array.from({length:25},(_,i)=>[12+9*Math.cos(i*Math.PI/12),12+9*Math.sin(i*Math.PI/12)]).flat(),
    [12,11,12,16],[12,7,12,7.3]]
};
const mediaSelector='.episode,.line>.icon,.channelLink,.tile,.resume,.record,.summary>.cover,.statLine .cover,'+
  '.stampCover,.lyricLines .cue,.lyricsPane>.group button,footer button,#seek';
function mediaSpec(el,r) {
  const role=el.id==='seek'?'timeline':el.matches('.cue')?'lyric':el.matches('.tile')?'tile':
    el.matches('.episode,.resume,.record,.track')?'row':el.matches('.icon,footer button:not(#artwork)')?'symbol':
    el.closest('.lyricsPane')?'action':'art';
  const box=child=>{
    const b=child.getBoundingClientRect();
    return [b.x-r.x,b.y-r.y,b.width,b.height].map(Math.round);
  };
  const font=child=>Math.round(parseFloat(getComputedStyle(child).fontSize));
  const current=el.classList.contains('current'), picking=el.closest('.lyricLines')?.classList.contains('picking')||false;
  const picked=el.getAttribute('aria-pressed')==='true';
  const data={role,current,picking,picked,resume:el.matches('.resume')||!!el.closest('.queueSheet'),bar:!!el.closest('footer'),passive:el.tagName!=='BUTTON' && role!=='timeline',
    lines:[],label:el.getAttribute('aria-label')||el.title||el.textContent,context:!!el.closest('.line')};
  if (role==='timeline') Object.assign(data,{max:Number(el.max)||0,value:Number(el.value)||0});
  if (role==='lyric' || role==='action') {
    data.label=el.textContent;
    data.primary=el.classList.contains('primary');
  }
  for (const tag of el.querySelectorAll('strong,small')) {
    if (!tag.textContent) continue;
    const rect=box(tag);
    // Pango and GDI+ measure text differently. Let them use the remaining
    // row width instead of clipping at the browser's intrinsic text width.
    rect[2]=Math.max(rect[2],Math.floor(r.width)-rect[0]-6);
    data.lines.push({rect,size:font(tag),sub:tag.tagName==='SMALL',text:tag.textContent});
  }
  if (role==='row' && !data.lines.length)
    data.lines.push({rect:[6,0,Math.round(r.width)-12,Math.round(r.height)],size:font(el),sub:false,text:el.textContent});
  const art=el.matches('.cover')?el:el.querySelector('.cover,.recordArt');
  if (art) {
    const badge=el.querySelector('.chapterBadge:not([hidden])');
    data.art=art.matches('.recordArt')?'record':art.dataset.art||'fallback';
    data.image=box(art);
    data.radius=Math.round(parseFloat(getComputedStyle(art).borderRadius))||0;
    if (badge) {
      data.badge=[...badge.children].filter(c=>!c.hidden).map(c=>c.textContent);
      data.ratio=el.chapterProgress||0;
    }
  }
  const icon=el.querySelector('svg');
  if (icon && icon.getBoundingClientRect().width) {
    const name=[...icon.classList].find(c=>c.startsWith('glyph-'))?.slice(6);
    if (!symbols[name]) return null;
    data.strokes=symbols[name];
    data.symbol=box(icon);
    data.weight=name==='pause'?4:name==='moreActions'?3.8:1.8;
    data.filled=['play','prev','skip'].includes(name)||name==='heart'&&el.classList.contains('active');
    if (el.id==='lineup') data.count=el.textContent;
  }
  return data;
}
