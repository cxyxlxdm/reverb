'use strict';

function webUrl(value, base) {
  if (typeof value!=='string' || !value.trim()) return '';
  try {
    const url = new URL(value.trim(), base);
    if (!['https:', 'http:'].includes(url.protocol) || url.username || url.password) return '';
    url.hash = '';
    return url.href;
  } catch { return ''; }
}

function decode(response) {
  const {url, body} = JSON.parse(response);
  // 旧系统没有 fromBase64。大源逐字节写入，避免先分配数百万个数组元素。
  let bytes;
  if (Uint8Array.fromBase64) bytes = Uint8Array.fromBase64(body);
  else {
    const binary = atob(body);
    bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  }
  const encoding = new TextDecoder().decode(bytes.slice(0, 160))
    .match(/^\s*<\?xml[^>]*encoding\s*=\s*["']([\w.-]+)["']/i)?.[1] || 'utf-8';
  return {url, text:new TextDecoder(encoding).decode(bytes)};
}

async function readFeed(source, response, allowEmpty=false) {
  const {url,text:xml} = decode(response);
  if (/<!DOCTYPE/i.test(xml)) throw Error('invalid');
  const doc = await readXML(xml);
  if (doc.querySelector('parsererror')) throw Error('invalid');
  const root = doc.documentElement;
  const children = (node, tag) => Array.from(node.children).filter(c => c.localName === tag);
  const field = (node, tag) => children(node, tag)[0]?.textContent.trim().slice(0, 500) || '';
  const atom = root.localName === 'feed';
  const channel = atom ? root : children(root, 'channel')[0];
  if (!channel || !atom && !/^(rss|rdf)$/i.test(root.localName)) throw Error('invalid');
  const address = (node, key) => {
    const el = children(node,key)[0];
    return webUrl(el?.getAttribute('url') || el?.getAttribute('href'),url);
  };
  const art = node => address(node,'image') || webUrl(field(node,'logo') ||
    children(node,'image')[0]?.querySelector('url')?.textContent,url);
  const summary = node => (children(node,'description')[0] || children(node,'summary')[0] ||
      children(node,'content')[0])?.textContent.slice(0,5000)
    .replace(/<(br|\/p|\/div)\b[^>]*>/gi,'\n').replace(/<[^>]*>/g,'')
    .replace(/&nbsp;/g,' ').replace(/&amp;/g,'&').trim() || '';
  const episodes = [], seen = new Set();
  for (const item of children(channel, atom ? 'entry' : 'item')) {
    const links = atom ? children(item, 'link').filter(el => el.getAttribute('rel') === 'enclosure')
                       : children(item, 'enclosure');
    const media = links.filter(el => !/^(image|text|video)\//i.test(el.getAttribute('type')))
      .map(el => webUrl(el.getAttribute(atom ? 'href' : 'url'), url)).find(Boolean);
    if (!media || seen.has(media)) continue;
    seen.add(media);
    const date = Date.parse(field(item, 'pubDate') || field(item, 'published') || field(item, 'updated'));
    episodes.push({media, guid:field(item,atom?'id':'guid') || media, title: field(item, 'title') || media, date: Number.isFinite(date) ? date : 0,
      duration: field(item, 'duration').slice(0, 16), art:art(item),
      summary:summary(item), transcript:address(item,'transcript'), chapters:address(item,'chapters')});
    if (episodes.length === 200) break;
  }
  if (!episodes.length && !allowEmpty) throw Error('empty');
  return {source, fetchedAt:Date.now(), title: field(channel, 'title') || new URL(source).hostname,
    author: field(channel, 'author'), art:art(channel), summary:summary(channel), episodes};
}

async function readXML(text) {
  if (typeof nativeModel==='undefined') return new DOMParser().parseFromString(text,'application/xml');
  const convert=([localName,attrs,value,children])=>{
    const node=new Widget(localName);
    node.localName=localName;
    node.attrs=attrs;
    node._text=value;
    node.children=children.map(convert);
    node.getElementsByTagNameNS=(_,tag)=>node.querySelectorAll(tag);
    return node;
  };
  const doc=convert(['doc',{},'',[JSON.parse(await call('xml',text))]]);
  doc.documentElement=doc.firstChild;
  return doc;
}
