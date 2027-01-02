'use strict';
// Local, non-rendering command tree shared with the offline preview. Only
// packaged functions can bind callbacks. No markup, network or script loader.
const crypto=require('node:crypto').webcrypto;
const navigator={language:process.argv[2]||'en'};
const nativeModel=true;
const window=globalThis,bridge=true;
let innerWidth=1240,innerHeight=860,serial=0,requestId=0,focusId=0,scheduled=false,booted=false;
const pending=new Map(),listeners=new Map(),reducedMotion={matches:false};
const matchMedia=()=>({matches:systemDark,addEventListener(){}});
let systemDark=false;
function addEventListener(name,fn){listeners.set(name,fn);}
function send(data){process.stdout.write(JSON.stringify(data)+'\n');}
function call(op,data='',onProgress){
  return new Promise((resolve,reject)=>{
    const id=++requestId;
    pending.set(id,{resolve,reject,onProgress});
    send({op,data,id});
  });
}
function invalidate(){
  if(!booted||scheduled)return;
  scheduled=true;
  setImmediate(()=>{scheduled=false;renderNative();});
}
class Widget {
  constructor(tag){
    this.tagName=tag.toUpperCase();
    this.key=++serial;
    this.children=[];
    this.attrs={};
    this.dataset=new Proxy({},{set:(obj,k,v)=>{obj[k]=String(v);return true;}});
    this.style={};
    this.events=new Map();
    this._text='';
    this._value='';
    this._class='';
    this.classList={
      contains:k=>this.className.split(' ').includes(k),
      add:(...args)=>this.className=[...new Set([...this.className.split(' '),...args])].join(' ').trim(),
      remove:(...args)=>this.className=this.className.split(' ').filter(k=>!args.includes(k)).join(' '),
      toggle:(k,on=!this.classList.contains(k))=>{this.classList[on?'add':'remove'](k);return on;}
    };
  }
  get options(){return this.children;}
  get selectedIndex(){return this.children.findIndex(c=>c.value===this.value);}
  set selectedIndex(n){this.value=this.children[n]?.value??'';}
  get textContent(){return this._text+this.children.map(c=>c.textContent).join('');}
  set textContent(v){
    const text=String(v??'');
    if(this._text===text&&!this.children.length)return;
    this.replaceChildren();this._text=text;
  }
  get className(){return this._class;}
  set className(v){if(this._class!==v){this._class=v;invalidate();}}
  get parentElement(){return this.parentNode;}
  get firstChild(){return this.children[0];}
  get lastChild(){return this.children.at(-1);}
  get nextSibling(){const c=this.parentNode?.children;return c?.[c.indexOf(this)+1];}
  get isConnected(){return document.body.contains(this);}
  contains(el){for(;el;el=el.parentNode)if(el===this)return true;return false;}
  insertBefore(child,anchor){
    if(!(child instanceof Widget))child=Object.assign(new Widget('text'),{_text:String(child)});
    child.remove();
    child.parentNode=this;
    this.children.splice(anchor?this.children.indexOf(anchor):this.children.length,0,child);
    invalidate();
  }
  append(...cs){cs.forEach(c=>this.insertBefore(c));}
  add(c){this.append(c);}
  prepend(...cs){for(const c of cs.reverse())this.insertBefore(c,this.firstChild);}
  before(c){this.parentNode.insertBefore(c,this);}
  replaceWith(c){this.before(c);this.remove();}
  remove(){
    if(!this.parentNode)return;
    const a=this.parentNode.children;a.splice(a.indexOf(this),1);this.parentNode=null;invalidate();
  }
  replaceChildren(...cs){
    this._text='';
    for(const c of this.children)c.parentNode=null;
    this.children=[];this.append(...cs);invalidate();
  }
  setAttribute(k,v){this.attrs[k]=String(v);invalidate();}
  getAttribute(k){return this.attrs[k]??null;}
  removeAttribute(k){delete this.attrs[k];invalidate();}
  matches(q){
    if(q.includes(':not([hidden])'))return !this.hidden&&this.matches(q.replace(':not([hidden])',''));
    if(q.includes('>')){const [a,b]=q.split('>');return this.matches(b)&&this.parentNode?.matches(a);}
    if(q.includes(','))return q.split(',').some(s=>this.matches(s.trim()));
    if(q.includes(' ')){const i=q.lastIndexOf(' ');return this.matches(q.slice(i+1))&&!!this.parentNode?.closest(q.slice(0,i));}
    if(q.startsWith(':'))return false;
    return q.split(/(?=[.#\[])/).every(k=>{
      if(k[0]==='#')return this.id===k.slice(1);
      if(k[0]==='.')return this.classList.contains(k.slice(1));
      if(k[0]==='['){
        const [a,b]=k.slice(1,-1).replace(/"/g,'').split('=');
        const value=a.startsWith('data-')?this.dataset[a.slice(5)]:this.attrs[a]??this[a];
        return b===undefined?value!=null&&value!==false:String(value)===b;
      }
      return k==='*'||this.tagName===k.toUpperCase();
    });
  }
  closest(q){for(let c=this;c;c=c.parentNode)if(c.matches(q))return c;}
  querySelectorAll(q){
    const out=[];
    const walk=c=>{for(const v of c.children){if(v.matches(q))out.push(v);walk(v);}};
    walk(this);return out;
  }
  querySelector(q){return this.querySelectorAll(q)[0]||null;}
  addEventListener(name,fn,opts){if(!this.events.has(name))this.events.set(name,new Map());this.events.get(name).set(fn,opts?.once);}
  removeEventListener(name,fn){this.events.get(name)?.delete(fn);}
  emit(name,data={}){
    const e={target:this,currentTarget:this,type:name,preventDefault(){},stopPropagation(){},...data};
    this['on'+name]?.(e);
    for(const [fn,once] of this.events.get(name)||[]){if(once)this.removeEventListener(name,fn);fn(e);}
    invalidate();
  }
  requestSubmit(){this.emit('submit');}
  dispatchEvent(e){this.emit(e.type);}
  async click(){
    if(this.type==='checkbox'){this.checked=!this.checked;this.emit('change');return;}
    if(this.disabled)return;
    if(this.type!=='file')return this.emit('click');
    try{
      const text=await call('importBackup',this.accept==='.lrc'?'lrc':'transcript');
      if(!text)return;
      this.files=[{size:Buffer.byteLength(text),text:async()=>text}];
      this.emit('change');
    }catch{notice('storage');}
  }
  focus(){focusId=this.key;invalidate();}
  showModal(){this.open=true;}
  close(){if(this.open){this.open=false;this.emit('close');}}
  get scrollTop(){return this.top||0;}
  set scrollTop(n){this.top=this.restore=Math.round(n);invalidate();}
  scrollIntoView(){centerId=this.key;invalidate();}
  getBoundingClientRect(){return {left:0,bottom:0,right:innerWidth,top:0};}
}
for(const attr of ['title','value','disabled','hidden','open','checked','max','placeholder','inert']){
  Object.defineProperty(Widget.prototype,attr,{
    get(){return this['_'+attr];},
    set(v){if(attr==='value')v=String(v);if(this['_'+attr]!==v){this['_'+attr]=v;invalidate();}}
  });
}
class Option extends Widget{
  constructor(text,value){super('option');this.textContent=text;this.value=value;}
}
const document=new Widget('document');
document.createElement=tag=>new Widget(tag);
document.createElementNS=(_,tag)=>new Widget(tag);
document.createDocumentFragment=()=>new Widget('group');
document.documentElement=new Widget('root');
document.body=new Widget('body');
document.append(document.body);
function mount(parent,tag,id,cls='',hidden=false){
  const w=new Widget(tag);Object.assign(w,{id,className:cls,hidden});parent.append(w);return w;
}
function shell(){
  const head=mount(document.body,'header');
  mount(head,'div','heading');mount(head,'nav');mount(head,'div','tools');
  mount(document.body,'aside',null,'',true);
  const main=mount(document.body,'main'),form=mount(main,'form',null,'',true);
  mount(form,'span','searchIcon');mount(form,'input','query').type='search';mount(form,'button','add').onclick=()=>form.emit('submit');
  mount(main,'section','content');mount(document.body,'div','notice','',true);
  const foot=mount(document.body,'footer',null,'',true);
  mount(foot,'progress','progress');mount(foot,'input','seek').type='range';
  mount(foot,'button','artwork');
  const track=mount(foot,'button',null,'track');
  mount(track,'strong','track');mount(track,'small','show');
  mount(foot,'time','elapsed');mount(foot,'time','duration');mount(foot,'select','speed');
  for(const key of ['back','play','next','lineup','dismiss'])mount(foot,'button',key);
  mount(document.body,'dialog','sheet');
  const gate=mount(document.body,'dialog','privacy');
  mount(gate,'h2').dataset.i='consentTitle';
  const copy=mount(gate,'div','consentCopy');
  for(const k of ['privacy','onlineHelp','searchPrivacy','providerHelp','accountPrivacy','readingPrivacy','pairPrivacy','devicesPrivacy','localTools','consentNote'])
    mount(copy,'p').dataset.i=k;
  mount(gate,'div','permission');
  for(const k of ['readPolicy','decline','agree'])
    mount(gate,'button',k,k==='agree'?'primary':'').dataset.i=k==='decline'?'declineExit':k;
  mount(gate,'p','storageError','',true).dataset.i='storage';
}
shell();
const desktopControls={start(){booted=true;}};
const visibleArt={observe(el){el.pendingArtwork=true;}};
let centerId=0, cancelDissolve;
function slideIn(){} // The host observes page identity and animates its own viewport.
function pager(target,body,pages,selected,move){target.pages={body,pages,selected,move};}
function dismissBar(){remember();stop();}
function inkWave(){return node('wave','','inkWave');}
function syncWave(){invalidate();}
function getComputedStyle(){return {getPropertyValue:()=>palette().fill};}
