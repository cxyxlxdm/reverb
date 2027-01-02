'use strict';

// QR codes always point at Reverb. Only explicitly copied text can include
// a public, reconstructed source link. Never copy RSS, file or stream URLs.
const shareHome='https://cxyxl.cn/reverb/';
let shareCode;
function posterCaption(entry,data) {
  const label=[data.title,data.author].filter(Boolean).join(' — ');
  let url='';
  if (siteTrack(entry) && entry.media===siteItem(entry.kind,entry.id,'',{part:entry.part}).media)
    url=siteAddress(entry);
  if (isAudius(entry.media)) url='https://audius.co/embed/track/'+entry.media.split('/').at(-2);
  return [data.quote,label,data.time,url,data.credit?'\n'+t('shareFrom')+'\n'+shareHome:''].filter(Boolean).join('\n');
}
function posterText(value) {
  return plainTitle(value).replace(/(?:file:|[a-z]:[\\/]|\/)[^\s]+/gi,'').trim();
}
function drawPoster(canvas,entry,quote,at,credit,lyrics=false) {
  canvas.width=1080;
  canvas.height=1440;
  if(typeof nativeModel!=='undefined'){
    const song=entry.local || cloudSong(entry) || isAudius(entry.media);
    if (credit) shareCode??=QrCode.encode(shareHome).modules.map(row=>row.map(Number).join(''));
    canvas.poster={...entry.stampGrid,title:posterText(entry.title),author:posterText(entry.show||entry.author),
      quote:quote.split('\n').map(posterText).join('\n'),time:Number.isFinite(at)?time(at):'',credit,
      layout:entry.stampGrid?.layout||(lyrics?'lyrics':song&&!quote?'song':'episode'),code:credit?shareCode:[],scan:t('scanDownload'),
      cover:entry.guide?'guide':state.prefs.art && !entry.local && String(entry.art).startsWith('https:')?entry.art:'fallback'};
    invalidate();
    return;
  }
  const ctx=canvas.getContext('2d');
  ctx.scale(3,3);
  const dark=document.documentElement.classList.contains('dark') || night ||
    (document.documentElement.classList.contains('system') && matchMedia('(prefers-color-scheme:dark)').matches);
  const paper=dark?'#11282b':'#faf6eb',ink=dark?'#fff8e6':'#183f41',muted=dark?'#a5c6bf':'#55706a';
  ctx.fillStyle=paper;
  ctx.fillRect(0,0,360,480);
  const sky=ctx.createLinearGradient(0,0,360,215);
  sky.addColorStop(0,'#0a2b38');
  sky.addColorStop(1,'#428f83');
  ctx.fillStyle=sky;
  ctx.fillRect(0,0,360,220);
  ctx.fillStyle='#ffdc92';
  ctx.beginPath();
  ctx.arc(264,70,31,0,2*Math.PI);
  ctx.fill();
  function hill(color,y,a,b,c,d,end) {
    ctx.fillStyle=color;
    ctx.beginPath();
    ctx.moveTo(0,y);
    ctx.bezierCurveTo(a,b,c,d,360,end);
    ctx.lineTo(360,220);ctx.lineTo(0,220);ctx.fill();
  }
  hill('#498f83',193,132,238,184,102,141);
  hill('#7db9a5',150,130,97,224,220,196);
  hill(paper,183,98,227,218,156,178);
  const font='system-ui, "Microsoft YaHei", "Noto Sans CJK SC", sans-serif';
  function lines(value,y,size,max,weight,color) {
    ctx.font=weight+' '+size+'px '+font;
    ctx.fillStyle=color;
    const text=Array.from(posterText(value).slice(0,1024));
    for (let i=0;i<max && text.length;i++) {
      let part='';
      while (text.length && ctx.measureText(part+text[0]).width<300) part+=text.shift();
      if (text.length && i===max-1) {
        while (ctx.measureText(part+'…').width>300) part=Array.from(part).slice(0,-1).join('');
        part+='…';
      }
      ctx.fillText(part.trim(),30,y);
      y+=size*1.43;
    }
    return y;
  }
  if (Number.isFinite(at)) {
    ctx.font='600 14px '+font;
    ctx.fillStyle='#ffedbd';
    ctx.fillText(time(at),30,42);
  }
  const title=posterText(entry.title)||t('brand');
  if (lyrics) {
    const rows=quote.split('\n').map(posterText);
    let size=17,wrapped;
    do {
      ctx.font='500 '+size+'px '+font;
      wrapped=[];
      for (const row of rows) {
        let line='';
        for (const char of row) {
          if (ctx.measureText(line+char).width>300) {wrapped.push(line);line='';}
          line+=char;
        }
        wrapped.push(line);
      }
      if (wrapped.length*size*1.35<=165) break;
      size--;
    } while (size>=8);
    ctx.fillStyle=ink;
    wrapped.forEach((line,i)=>ctx.fillText(line,30,205+(i+1)*size*1.35));
    lines(title,389,14,1,650,ink);
    lines(entry.show,413,12,1,500,muted);
  } else if (quote) {
    lines('“'+quote+'”',235,19,4,500,ink);
    lines(title,368,15,2,650,ink);
    lines(entry.show,415,12,1,500,muted);
  } else {
    const y=lines(title,245,22,3,650,ink);
    lines(entry.show||entry.author,y+4,15,2,500,muted);
  }
  if (credit) {
    ctx.fillStyle=muted;
    ctx.fillRect(30,437,300,.6);
    ctx.font='600 12px '+font;
    ctx.fillText('Reverb',30,461);
    for (let i=0;i<16;i++) {
      const height=4+Math.abs(Math.sin(i*.7)*Math.cos(i*.25))*18;
      ctx.fillRect(267+i*4,456-height/2,2,height);
    }
  }
}
function sharePoster(entry,quote='',at,lyrics=false) {
  const canvas=node('canvas','','poster'),credit=node('input');
  credit.type='checkbox';
  credit.checked=true;
  const refresh=()=>drawPoster(canvas,entry,quote,at,credit.checked,lyrics);
  credit.onchange=refresh;
  refresh();
  const caption=node('label',t('credit'));
  caption.prepend(credit);
  const saveImage=command('saveImage',async()=>{
    try {
      const text=canvas.poster?await call('poster',JSON.stringify(canvas.poster)):canvas.toDataURL('image/png').split(',')[1];
      if (await call('export',JSON.stringify({type:'png',text}))) {
        sheet.close();
        notice('saved');
      }
    } catch {sheet.close();notice('storage');}
  },'soft');
  if (typeof nativeModel==='undefined') return modal('shareImage',canvas,row(caption,saveImage));
  const title=lyrics?'shareLyrics':canvas.poster.layout==='song'?'shareSong':'shareImage';
  const heading=node('h2',t(title));
  let restore;
  function feedback(key) {
    if (!heading.isConnected) return;
    clearTimeout(restore);
    heading.textContent=t(key);
    restore=setTimeout(()=>{heading.textContent=t(title);},1800);
  }
  async function copy(image) {
    try {
      const data=canvas.poster;
      const value=await call(image?'copyPoster':'copyCaption',image?JSON.stringify(data):posterCaption(entry,data));
      feedback(value==='ok'?'clipboardDone':'storage');
    } catch {feedback('storage');}
  }
  let sharing=false;
  async function share(image) {
    if (sharing) return;
    sharing=true;
    try {
      const data=canvas.poster;
      const result=await call('share',JSON.stringify({title:t(image?'shareImage':'shareText'),
        ...(image?{poster:data}:{text:posterCaption(entry,data)})}));
      if (result!=='ok' && result!=='cancel') feedback('shareUnavailable');
    } catch {feedback('shareUnavailable');}
    finally {sharing=false;}
  }
  const more=action('moreActions','moreActions',()=>itemMenu({
    currentTarget:more,preventDefault(){}
  },[command('copyCaption',()=>copy(false)),command('copyImage',()=>copy(true))]));
  modal(title,canvas,caption,
    group(saveImage,command('shareText',()=>share(false)),command('shareImage',()=>share(true),'primary')));
  sheet.classList.add('posterSheet');
  sheet.firstChild.replaceChildren(heading,more,command('done',()=>sheet.close()));
}
