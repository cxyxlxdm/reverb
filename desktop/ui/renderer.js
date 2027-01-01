'use strict';

const rendererCall=(action,url,xml)=>call('cast',JSON.stringify({action,url,xml}));
const serviceType='urn:schemas-upnp-org:service:AVTransport:1';
let casting;
function description(url,text) {
  if (/<!DOCTYPE/i.test(text)) throw Error();
  const doc=new DOMParser().parseFromString(text,'application/xml');
  const get=(root,key)=>root.getElementsByTagNameNS('*',key)[0]?.textContent.trim();
  for (const service of doc.getElementsByTagNameNS('*','service')) {
    if (get(service,'serviceType')!==serviceType) continue;
    const link=get(service,'controlURL');
    if (!link) continue;
    const control=new URL(link,get(doc,'URLBase')||url);
    if (control.hostname!==new URL(url).hostname || control.protocol!=='http:' || control.username || control.password) continue;
    return {name:get(doc,'friendlyName')?.slice(0,80)||control.host,url:control.href};
  }
  throw Error();
}
async function transportAction(device,action,uri) {
  const escape=s=>s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
  const args=action==='SetAVTransportURI'?'<CurrentURI>'+escape(uri)+'</CurrentURI><CurrentURIMetaData/>':
    action==='Play'?'<Speed>1</Speed>':'';
  const body='<?xml version="1.0" encoding="utf-8"?>'+
    '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'+
    '<s:Body><u:'+action+' xmlns:u="'+serviceType+'"><InstanceID>0</InstanceID>'+args+'</u:'+action+'></s:Body></s:Envelope>';
  const response=await rendererCall(action,device.url,body);
  if (!response.includes(action+'Response') || /<(\w+:)?Fault\b/.test(response)) throw Error();
}
function castPanel(failed=false) {
  const entry=current;
  const media=entry && !entry.local && !entry.online && !isAudius(entry.media) && webUrl(entry.media);
  const list=node('div');
  let sending=false;
  async function control(device,action) {
    if (sending) return;
    sending=true;
    try {
      if (action==='SetAVTransportURI') {
        await transportAction(device,action,media);
        casting={device,title:entry.title};
        action='Play';
      }
      await transportAction(device,action);
      if (action==='Play') audio?.pause();
      if (action==='Stop') casting=null;
      if (list.isConnected && sheet.open) castPanel();
    } catch {
      if (list.isConnected && sheet.open) castPanel(true);
      else notice('castError');
    } finally {sending=false;}
  }
  const sections=failed?[node('p',t('castError'))]:[];
  if (casting) {
    const {device,title}=casting;
    sections.push(node('strong',device.name+' · '+title),
      group(...['Play','Pause','Stop'].map((a,i)=>command(['play','pause','stopCast'][i],()=>control(device,a),'soft'))));
  }
  if (media) sections.push(node('p',t('castHelp')),node('strong',entry.title+' · '+new URL(media).hostname),
    command('findRenderer',async event=>{
      const button=event.currentTarget;
      button.disabled=true;
      list.replaceChildren(node('p',t('searchCast')));
      try {
        const urls=JSON.parse(await rendererCall('discover'));
        const results=await Promise.allSettled(urls.map(async url=>description(url,await rendererCall('describe',url))));
        list.replaceChildren();
        for (const {value:device} of results) if (device) {
          const choose=command('sendCast',()=>control(device,'SetAVTransportURI'),'primary');
          list.append(row(node('span',device.name+' · '+new URL(device.url).hostname),choose));
        }
        if (!list.childElementCount) list.append(node('p',t('noRenderer')));
      } catch {list.replaceChildren(node('p',t('castError')));}
      finally {button.disabled=false;}
    },'soft'));
  modal('cast',...sections,list);
}
