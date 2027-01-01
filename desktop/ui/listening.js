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
let statsMode='';
function listeningPage(heading) {
  const mode=statsMode || (state.listenStats.length?'channel':'byDay');
  heading.append(group(...['channel','byDay'].map(k=>command(k,()=>{
    statsMode=k;refreshView();
  },mode===k?'active':''))));
  let data;
  if (mode==='byDay') {
    heading.append(keys(['all','week','month'],range,v=>{range=v;refreshView();},'filter'));
    data=state.stats.filter(s=>range==='all'||s.date>=day(new Date(period(range))));
  } else {
    data=state.listenStats.map(item=>({...item,seconds:listenedMs(item)/1000}))
      .sort((a,b)=>b.seconds-a.seconds);
  }
  if (!data.length) return content.append(node('p',t('emptyStats')));
  const total=data.reduce((n,item)=>n+item.seconds,0);
  content.append(node('h1',durationLabel(total)),node('small',t(mode==='channel'?'channelHelp':'dayHelp')));
  const list=node('div','','listening');
  const max=data.reduce((n,c)=>Math.max(n,c.seconds),1);
  for (const item of data) {
    const bar=node('progress');
    bar.max=max;
    bar.value=item.seconds;
    const title=item.date||item.title||t('unknownChannel');
    bar.setAttribute('aria-label',title);
    const body=node('div');
    body.append(row(node('strong',title),node('span',durationLabel(item.seconds))),bar);
    const line=node('div','','statLine');
    if (!item.date) line.append(artwork({title,art:item.artworkUrl}));
    line.append(body);
    const feed=state.feeds.find(f=>f.source===item.feedUrl);
    if (feed) line.append(action('expand','right',()=>openFeed(feed)));
    list.append(line);
  }
  content.append(list);
}
