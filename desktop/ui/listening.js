'use strict';

// 与 Mac 的 ChannelListen 字段一致。分设备保留累计值，重复导入取最大值。
function mergeListening(...sources) {
  const result=new Map();
  for (const rows of sources) {
    for (const item of rows) {
      if (typeof item?.key!=='string' || !item.key) continue;
      const entry=result.get(item.key)||{
        key:item.key,title:String(item.title||''),artworkUrl:webUrl(item.artworkUrl),
        feedUrl:webUrl(item.feedUrl),perDevice:Object.create(null)
      };
      const devices=item.perDevice && Object.keys(item.perDevice).length ?
        item.perDevice : {legacy:item.listenedMs};
      for (const [id,value] of Object.entries(devices)) {
        if (!/^[\w-]{1,128}$/.test(id) || !Number.isSafeInteger(value) || value<=0) continue;
        entry.perDevice[id]=Math.max(entry.perDevice[id]||0,value);
      }
      if (Object.keys(entry.perDevice).length) result.set(entry.key,entry);
    }
  }
  return Array.from(result.values());
}
function listenedMs(item) {
  return item?Object.values(item.perDevice).reduce((total,n)=>total+n,0):0;
}
function countListening(entry,ms) {
  if (entry.live || entry.local || entry.online || entry.guide || isAudius(entry.media) || !ms) return;
  const key=entry.source || entry.show;
  if (!key) return;
  let item=state.listenStats.find(c=>c.key===key);
  if (!item) {
    item={key,feedUrl:entry.source||'',title:entry.show||'',artworkUrl:entry.art||'',perDevice:{}};
    state.listenStats.push(item);
  }
  item.perDevice[state.deviceId]=(item.perDevice[state.deviceId]||0)+ms;
}
function durationLabel(seconds) {
  const whole=Math.round(seconds);
  return whole<3600?time(whole):Math.floor(whole/3600)+':'+time(whole%3600).padStart(5,'0');
}
let statsMode='channel',statsRange='all';
function listeningPage(heading){
  const daily=statsMode==='byDay';
  const toggle=action(daily?'channel':'byDay',daily?'stats':'clock',()=>{
    statsMode=daily?'channel':'byDay';
    library('stats');
  });
  $('#tools').append(toggle);
  let data;
  if(daily){
    heading.append(keys(['all','week','month'],statsRange,v=>{statsRange=v;refreshView();},'filter'));
    data=state.stats.filter(s=>statsRange==='all'||s.date>=day(new Date(period(statsRange))));
    if(data.length)content.append(node('h1',durationLabel(data.reduce((n,item)=>n+item.seconds,0))),node('small',t('dayHelp')));
  }else{
    data=state.listenStats.map(item=>({...item,seconds:listenedMs(item)/1000}))
      .filter(c=>c.seconds>0).sort((a,b)=>b.seconds-a.seconds);
  }
  if(!data.length){
    const empty=node('div','','localEmpty');
    const icon=node('span','','statsEmpty');
    icon.append(glyph('stats'));
    empty.append(icon,node('p',t('emptyStats')));
    return content.append(empty);
  }
  const max=data.reduce((n,c)=>Math.max(n,c.seconds),1);
  const feeds=new Map(state.feeds.map(f=>[f.source,f]));
  for(const item of data){
    const title=item.date||item.title||t('unknownChannel');
    const total=daily?durationLabel(item.seconds):episodeDuration(item.seconds);
    const feed=!daily&&feeds.get(item.feedUrl);
    const line=feed?button('',()=>openFeed(feed),'record statLine'):node('span','','record statLine');
    line.ratio=Math.max(0,item.seconds/max);
    line.setAttribute('aria-label',title+' · '+total);
    if(!daily)line.append(artwork({title,art:item.artworkUrl}));
    line.append(node('strong',title),node('small',total));
    content.append(line);
  }
}
