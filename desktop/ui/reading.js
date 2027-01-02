'use strict';

// 草稿只在会话内保留。已保存的逐字稿独立存放，避免保存进度时重复写入。
const drafts=new Map();
const readingKey=(entry,kind)=>JSON.stringify([kind,entry.guid||entry.media,entry.media]);
async function readingFile(action,key,text){
  const result=await call('reading',JSON.stringify({action,key,text}));
  if(action==='clear' && typeof nativeModel!=='undefined' && current)chapterMarks(current,[]);
  return result;
}
function cueRecords(text) {
  const records=parseCues(text).filter(c=>Number.isFinite(c.at) && c.at>=0 &&
    typeof c.text==='string' && c.text.trim()).sort((a,b)=>a.at-b.at);
  if (!records.length || records.length>30000) throw Error('invalid transcript');
  return records;
}
async function exportText(type,text) {
  try {
    if (await call('export',JSON.stringify({type,text}))) notice('saved');
  } catch {notice('storage');}
}
function plainTitle(text) {
  return String(text||'').replace(/https?:\/\/\S+/gi,'').replace(/[\r\n]+/g,' ').trim();
}
function markdown(entry,records) {
  const heading=plainTitle(entry.title).replace(/[\\<>*_#\[\]`]/g,'\\$&');
  const title=heading?'# '+heading+'\n\n':'';
  return title+[...records].sort((a,b)=>a.at-b.at).map(n=>
    '## '+time(n.at)+'\n\n    '+n.text.replace(/\r?\n/g,'\n    ')).join('\n\n')+'\n';
}
function notebook(box,entry,close) {
  const key=readingKey(entry,'notes');
  const position=()=>Math.max(0,Math.floor(audio?.currentTime??entry.position??0));
  const draft=drafts.get(key)||{at:position(),text:''};
  const editor=node('textarea'),stamp=node('strong',time(draft.at)),list=node('div');
  editor.value=draft.text;
  editor.maxLength=8000;
  editor.placeholder=t('note');
  label(editor,'notebook');
  const pin=at=>{
    draft.at=at;
    drafts.set(key,draft);
    stamp.textContent=time(at);
    editor.focus();
  };
  const commit=command('saveNote',async()=>{
    const text=editor.value.trim();
    if (!text || commit.disabled) return;
    commit.disabled=true;
    const record={id:crypto.randomUUID(),date:Date.now(),entry:{...entry},text,at:draft.at};
    state.notes.unshift(record);
    if (!await save()) {
      state.notes=state.notes.filter(n=>n!==record);
      commit.disabled=false;
      return;
    }
    if (editor.value.trim()===text) {
      drafts.delete(key);
      editor.value='';
      draft.text='';
    }
    renderList();
    editor.oninput();
  },'primary');
  editor.oninput=()=>{
    if (!drafts.has(key)) draft.at=position();
    draft.text=editor.value;
    stamp.textContent=time(draft.at);
    if (draft.text) drafts.set(key,draft);
    commit.disabled=!draft.text.trim();
  };
  editor.onkeydown=e=>{
    if (e.isComposing || !(e.ctrlKey || e.metaKey)) return;
    if (e.key==='Enter') {e.preventDefault();commit.click();}
    if (e.shiftKey && e.key.toLowerCase()==='t') {e.preventDefault();pin(position());}
  };
  commit.disabled=!draft.text.trim();
  function renderList() {
    const rows=state.notes.filter(n=>readingKey(n.entry,'notes')===key).sort((a,b)=>a.at-b.at);
    const selected=new Set();
    const publish=command('exportNotes',()=>exportText('md',markdown(entry,selected)),'soft');
    publish.disabled=true;
    list.replaceChildren();
    for (const note of rows) {
      const input=node('input');
      input.type='checkbox';
      label(input,'chooseNote');
      input.onchange=()=>{
        if (input.checked) selected.add(note); else selected.delete(note);
        publish.disabled=!selected.size;
      };
      list.append(row(button(time(note.at)+'  '+note.text,()=>replay(entry,note.at),'record'),input));
    }
    if (rows.length) list.append(publish);
  }
  renderList();
  box.replaceChildren(row(node('h2',t('notebook')),action('hideNotes','close',close)),
    row(stamp,command('anchor',()=>pin(position()))),editor,row(node('small',t('draft')),commit),list);
  return pin;
}
const offlineTool=args=>call('offline',JSON.stringify(args));
async function translateCues(records,from) {
  const text=records.map(c=>c.text.replace(/[\r\n]+/g,' ').trim()).join('\n');
  const output=await offlineTool({action:'translate',from,to:from==='en'?'zh':'en',text});
  const lines=output.trim().split(/\r?\n/);
  if (lines.length!==records.length || lines.some(s=>!s.trim())) throw Error();
  return records.map((c,i)=>({at:c.at,text:c.text+'\n'+lines[i].trim()}));
}
function summaryChapters(entry){
  const times=(entry.summary||'').split('\n').filter(s=>/^(\d+:){1,2}\d{2}/.test(s));
  return times.map(s=>({
    at:s.match(/^[\d:]+/)[0].split(':').reduce((n,p)=>n*60+Number(p),0),text:s.replace(/^[\d:]+\s*/,'')||s}));
}
async function cues(container,kind) {
  const entry=current;
  const key=readingKey(entry,kind);
  const url=webUrl(entry[kind]);
  const transcript=kind==='transcript';
  const valid=()=>container.isConnected && current===entry;
  const page=node('div','','reader'),side=node('section','','notebook'),tools=node('div','','readerTools');
  const body=node('div','','lines');
  const toggle=action('notebook','note',()=>showNotesPanel(side.hidden));
  let pin;
  function showNotesPanel(open) {
    side.hidden=!open;
    toggle.classList.toggle('active',open);
    if (open && !pin) pin=notebook(side,entry,()=>showNotesPanel(false));
  }
  container.classList.add('split');
  page.append(tools,body);
  container.append(page,side);
  showNotesPanel(false);
  const filter=node('input');
  filter.type='search';
  filter.placeholder=t('findText');
  const input=node('input');
  input.type='file';
  input.accept='.vtt,.srt,.txt,.json';
  const importButton=action('importText','plus',()=>input.click());
  input.onchange=async()=>{
    const file=input.files[0];
    if (!file) return;
    try {
      if (file.size>4*1024**2) throw Error();
      const raw=await file.text();
      const records=cueRecords(raw);
      if (!valid()) return;
      const replace=()=>persist(raw,records);
      if (offline) confirmAction('importText',replace,t('replaceText')); else await replace();
    } catch {notice('badReading');}
    finally {input.value='';}
  };
  let offline=false,following=false;
  const follow=action('followText','play',()=>{
    following=!following;
    follow.classList.toggle('active',following);
    if (following) {filter.value='';filter.oninput();}
  });
  function detach() {
    following=false;
    follow.classList.remove('active');
  }
  page.onwheel=detach;
  page.ontouchstart=detach;
  filter.addEventListener('input',detach);
  async function persist(raw,records) {
    if (!valid()) return;
    try {
      await readingFile('save',key,raw);
      if (!valid()) return;
      offline=true;
      render(raw,records);
      notice('saved');
    } catch {notice('storage');}
  }
  function localTools(raw,records,original) {
    const file=findEntry(state.downloads,entry);
    const controls=[];
    async function process(key,task,apply) {
      let cancelled=false;
      const cancel=()=>{cancelled=true;offlineTool({action:'cancel'}).catch(()=>{});};
      const status=node('p',t('processing'));
      modal(key,status,command('cancel',()=>sheet.close()));
      sheet.addEventListener('close',cancel,{once:true});
      try {
        const result=await task();
        if (cancelled || !valid() || !sheet.open || !status.isConnected) return;
        sheet.removeEventListener('close',cancel);
        sheet.close();
        await apply(result);
      } catch {
        if (!cancelled && status.isConnected && sheet.open) modal(key,node('p',t('toolError')),node('p',t('localTools')));
      } finally {sheet.removeEventListener('close',cancel);}
    }
    const transcribe=()=>process('transcribe',async()=>{
      const text=await offlineTool({action:'transcribe',id:file.id});
      if (!text.includes('-->')) throw Error();
      return [text,cueRecords(text)];
    },async([text,lines])=>persist(text,lines));
    if (file && files[file.id]) controls.push(command('transcribe',()=>{
      if (offline) confirmAction('transcribe',transcribe,t('replaceText')); else transcribe();
    },'primary'));
    else controls.push(command('download',()=>download(entry),'soft'));
    if (records) for (const from of ['en','zh']) {
      const lines=original||records;
      controls.push(button(from==='en'?'English → 中文':'中文 → English',()=>
        process('translateText',()=>translateCues(lines,from),result=>render(raw,result,lines)),'soft'));
    }
    modal('localToolsTitle',node('p',t('localTools')),node('small',t('transcribeHelp')),...controls);
  }
  const localAction=(...args)=>action('localToolsTitle','moreActions',()=>localTools(...args));
  function empty(reason) {
    container.followAt=null;
    tools.replaceChildren(row(node('strong',entry.title),...(transcript?[importButton,toggle,localAction()]:[])));
    body.replaceChildren(node('p',t(reason)));
    if (transcript && reason!=='readingHelp') body.append(node('p',t('readingHelp')));
  }
  function render(raw,records,original=null) {
    if(!transcript && typeof nativeModel!=='undefined')chapterMarks(entry,records);
    const controls=[];
    if (transcript) controls.push(follow,importButton,toggle,localAction(raw,records,original));
    if (raw) controls.push(offline?action('deleteReading','close',()=>confirmAction('deleteReading',async()=>{
      try {
        await readingFile('delete',key);
        transcriptCache.delete(url);
        if(!transcript && typeof nativeModel!=='undefined')chapterMarks(entry,[]);
        if (valid()) {offline=false;empty('emptyList');}
      } catch {notice('storage');}
    })):action('saveReading','download',()=>persist(raw,original||records)));
    controls.push(button('TXT',()=>exportText('txt',records.map(c=>time(c.at)+'  '+c.text).join('\n'))),
      button('MD',()=>exportText('md',markdown(entry,records))));
    tools.replaceChildren(row(filter,...controls));
    if (original) tools.append(command('originalText',()=>render(raw,original),'soft'));
    if (offline) tools.append(node('small',t('offlineText')));
    filter.oninput=()=>{
      const shown=records.filter(c=>matches(filter.value,c.text));
      body.replaceChildren();
      let count=0,last=-1;
      // 长稿按播放位置切窗口，拖到末尾不必先渲染此前的几千行。
      container.followAt=position=>{
        if (!following || !shown.length) return;
        let low=0,high=shown.length;
        while (low<high) {
          const mid=(low+high)>>>1;
          if (shown[mid].at<=position) low=mid+1;else high=mid;
        }
        const index=Math.max(0,low-1);
        if (last===index) return;
        last=index;
        if (!body.querySelector('[data-line="'+index+'"]')) {
          body.replaceChildren();
          count=Math.max(0,index-45);
          if (count) body.append(action('goBack','up',()=>{detach();filter.oninput();$('main').scrollTop=0;}));
          more();
        }
        body.querySelector('[data-line="'+index+'"]')?.scrollIntoView({block:'center',behavior:reducedMotion.matches?'auto':'smooth'});
      };
      function more() {
        for (const [i,cue] of shown.slice(count,count+160).entries()) {
          const el=button(time(cue.at)+'   '+cue.text,()=>replay(entry,cue.at),'cue');
          el.dataset.cue=cue.at;
          el.dataset.line=count+i;
          const line=row(el);
          if (transcript) line.append(action('atCue','note',()=>{showNotesPanel(true);pin(cue.at);}));
          body.append(line);
        }
        count+=160;
        if (count<shown.length) {
          const next=command('more',()=>{next.remove();more();timeline();});
          body.append(next);
        }
      }
      more();
      timeline();
      if (!shown.length) body.append(node('p',t('noMatch')));
    };
    filter.oninput();
  }
  body.append(node('p',t('loading')));
  try {
    const local=await readingFile('load',key);
    if (!valid()) return;
    if (local) {
      offline=true;
      return render(local,cueRecords(local));
    }
    if (!url) {
      if (!transcript) {
        const times=summaryChapters(entry);
        if(times.length)return render('',times);
      }
      return empty(transcript?'readingHelp':'noChapters');
    }
    const raw=transcriptCache.get(url)||await fetchText(url);
    if (!valid()) return;
    const records=cueRecords(raw);
    if (transcriptCache.size>=8) transcriptCache.delete(transcriptCache.keys().next().value);
    transcriptCache.set(url,raw);
    render(raw,records);
  } catch {if (valid()) empty(offline?'badReading':'network');}
}

// Like ChapterArc.swift, use aligned local chapters only. Opening the cover
// must not start a network request or change the current media.
function chapterEntry(cover,entry) {
  const open=command('chapters',()=>playerPage('chapters'),'chapterEntry');
  const caption=node('span',t('chapters'));
  open.replaceChildren(caption,glyph('down'));
  open.title=t('chapters');
  if (entry.chapters && cover.isConnected) chapterArc(cover,entry,open,caption);
  return open;
}
async function chapterArc(cover,entry,open,caption) {
  const key=readingKey(entry,'chapters');
  let rows;
  try {
    const raw=await readingFile('load',key)||transcriptCache.get(webUrl(entry.chapters));
    if (!raw || !cover.isConnected || current!==entry) return;
    rows=cueRecords(raw);
  } catch {return;}
  if (rows.some((r,i)=>i && r.at<=rows[i-1].at)) return;
  const outline=node('canvas','','chapterArc'),badge=node('span','','chapterBadge');
  outline.width=outline.height=620;
  outline.setAttribute('aria-hidden','true');
  const ctx=typeof nativeModel==='undefined' && outline.getContext('2d');
  const showArc=state.prefs.chapterArc && (typeof nativeModel!=='undefined'||ctx?.roundRect);
  const name=node('span'),clock=node('span');
  badge.append(name,clock);
  if (showArc) cover.append(outline,badge);
  let active=-1,timeout;
  // Bound the popup even for very long chapter files. The first action always
  // opens the full searchable list, with its download and export controls.
  if (typeof bridge!=='undefined') open.onclick=event=>{
    const start=Math.max(0,Math.min(active-9,rows.length-20));
    const actions=[command('chapters',()=>playerPage('chapters')),
      button((state.prefs.chapterArc?'✓  ':'')+t('chapterArc'),()=>pref('chapterArc',!state.prefs.chapterArc))];
    for (const [offset,row] of rows.slice(start,start+20).entries()) {
      const text=row.text.replace(/[\r\n\t]+/g,' ').slice(0,64);
      actions.push(button((start+offset===active?'✓  ':'')+time(row.at)+'   '+text,()=>seek(row.at)));
    }
    return itemMenu(event,actions);
  };
  cover.progress=(position,total)=>{
    let lo=0,hi=rows.length;
    while (lo<hi) {
      const mid=(lo+hi)>>1;
      if (rows[mid].at<=position) lo=mid+1;else hi=mid;
    }
    const i=lo-1;
    const end=rows[i+1]?.at??total;
    const valid=i>=0 && (total<=0 || rows[rows.length-1].at<total);
    const index=valid?i:-1;
    const changed=active!==index;
    if (changed) caption.textContent=valid?rows[i].text:t('chapters');
    active=index;
    if (!showArc) return;
    outline.hidden=badge.hidden=!valid || end<=position;
    if (outline.hidden) return;
    if (changed) {
      name.textContent=rows[i].text;
      name.hidden=false;
      clearTimeout(timeout);
      if (!reducedMotion.matches) timeout=setTimeout(()=>{name.hidden=true;},2400);
    }
    const text=(i+1)+'/'+rows.length+'   '+t('chapterLeft')+' '+time(Math.ceil(end-position));
    if (clock.textContent!==text) clock.textContent=text;
    const ratio=(position-rows[i].at)/(end-rows[i].at);
    cover.chapterProgress=ratio;
    if (!ctx) return;
    const length=4*(612-2*46)+2*Math.PI*46;
    ctx.clearRect(0,0,620,620);
    ctx.beginPath();
    ctx.roundRect(4,4,612,612,46);
    ctx.strokeStyle=getComputedStyle(outline).color;
    ctx.globalAlpha=.2;
    ctx.lineWidth=4;
    ctx.setLineDash([]);
    ctx.stroke();
    ctx.globalAlpha=1;
    ctx.lineWidth=6;
    ctx.lineCap='round';
    ctx.setLineDash([ratio*length,length]);
    ctx.stroke();
  };
  timeline();
}
