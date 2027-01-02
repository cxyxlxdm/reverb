'use strict';

// The original transport and its queue remain loaded while a clip is playing.
function replayRange(note,local) {
  const e=note.entry,at=note.at,total=duration(e);
  if(!e.media || e.live || e.local || e.online || siteTrack(e) || isAudius(e.media) ||
    !Number.isFinite(at) || at<0 || (total>0 && at>total))return null;
  const url=localUri(e)||(!local && webUrl(e.media));
  if(!url)return null;
  return {url,start:Math.max(0,at-10),end:Math.min(at+20,total>0?total:Infinity)};
}
function replayNotes() {
  const local=node('input');
  local.type='checkbox';
  local.checked=true;
  label(local,'onlyLocalNotes');
  const filter=node('label');
  filter.append(local,t('onlyLocalNotes'));
  const list=node('div'),selected=[];
  let original,restore=false,clip,watch,failed=false,index=0,playlist=[];
  const start=command('startNotes',begin,'primary');
  function choose(){
    list.replaceChildren();
    for(const n of state.notes){
      const i=selected.indexOf(n);
      const choice=button('',()=>{
        if(i<0)selected.push(n);else selected.splice(i,1);
        choose();
      },'record noteChoice');
      choice.setAttribute('aria-pressed',String(i>=0));
      choice.dataset.order=String(i+1);
      choice.append(node('strong',n.text),node('small',time(n.at)+' · '+n.entry.title));
      if(!replayRange(n,local.checked))choice.append(node('small',t('noteUnavailable')));
      else if(!local.checked&&!localUri(n.entry))choice.append(node('small',t('noteOnline')));
      list.append(choice);
    }
    start.disabled=!selected.some(n=>replayRange(n,local.checked));
  }
  function release(){
    clearInterval(watch);
    clip?.dispose();
    clip=null;
  }
  function begin(){
    if(audio&&!audio.readyState&&!audio.error)return notice('loading');
    playlist=selected.filter(n=>state.notes.includes(n)&&replayRange(n,local.checked));
    if(!playlist.length)return choose();
    failed=playlist.length<selected.length;
    original=audio;
    restore=!!original&&!original.paused&&!original.ended;
    if(restore)original.pause();
    advanceClip();
  }
  function advanceClip(){
    release();
    let range;
    while(index<playlist.length && !(range=replayRange(playlist[index],local.checked))){
      failed=true;index++;
    }
    const n=playlist[index],body=node('div','','clipBody');
    const finish=command(current?'restoreNotes':'endNotes',()=>{
      sheet.close();
      if(restore && original===audio && original.paused)original.play().catch(()=>notice('playback'));
    },'primary');
    sheet.replaceChildren(sheet.firstChild,body,finish);
    sheet.scrollTop=0;
    let last=performance.now();
    watch=setInterval(()=>{
      if(!state.consent || audio!==original || original&&!original.paused)return sheet.close();
      if(clip&&!clip.paused&&performance.now()-last>20000)next(true);
    },300);
    const player=clip=n?new ProviderAudio(n.entry,'notePlayback'):null;
    function next(error=false){
      if(!player||clip!==player)return;
      failed||=error;
      index++;
      advanceClip();
    }
    if(n){
      let whole=false;
      const clock=node('p'),toggle=command('pause',()=>{
        if(player.paused){last=performance.now();player.play();}
        else player.pause();
        toggle.textContent=t(player.paused?'resumeNote':'pause');
      });
      const extend=command('fullNote',()=>{whole=true;extend.hidden=true;});
      body.append(clock,node('h2',n.entry.title),node('p',n.text),
        group(toggle,command('nextNote',()=>next())),group(extend));
      const show=at=>{
        const text=(index+1)+' / '+playlist.length+' · '+time(at);
        if(clock.textContent!==text)clock.textContent=text;
      };
      show(range.start);
      player.src=range.url;
      player.volume=state.prefs.volume;
      player.addEventListener('loadedmetadata',()=>{
        if(player.duration>0&&n.at>player.duration)return next(true);
        player.currentTime=range.start;
      });
      let prior=-1;
      player.addEventListener('timeupdate',()=>{
        const at=player.currentTime;
        if(at!==prior){last=performance.now();prior=at;}
        if(!whole&&at+.04>=range.end)return next();
        show(at);
      });
      player.addEventListener('ended',()=>next());
      player.addEventListener('error',()=>next(true));
      player.play();
    }else body.append(node('h2',t('notesDone')));
    if(failed)body.append(node('small',t('skipNotes')));
    body.append(node('p',t('queueHeld')));
    if(current)body.append(node('p',current.title));
  }
  local.onchange=choose;
  choose();
  modal('noteReplay',node('p',t('replayHelp')),filter,list,start);
  sheet.classList.add('replaySheet');
  sheet.firstChild.lastChild.replaceWith(command('close',()=>sheet.close(),'soft'));
  sheet.addEventListener('close',release,{once:true});
}

function noteRows(rows,box){
  if(!rows.length)return box.append(node('p',t('noNotes')));
  const entry=command('noteReplay',replayNotes,'record replayEntry');
  entry.prepend(glyph('play'));
  box.append(entry);
  for(const n of rows){
    const e=n.entry;
    const jump=()=>select(e,[e],null,n.at);
    const play=action('replay','play',jump);
    play.classList.add('noteJump');
    const text=button('',jump,'record noteRow channelEpisode');
    readingRow(text,'notes',n.noteId||JSON.stringify([e.media,n.date,n.at]));
    play.dataset.media=text.dataset.media=e.media;
    for(const el of [text,play])el.classList.toggle('current',current?.media===e.media);
    const cover=button('',webUrl(e.source)?()=>openFeed({source:e.source}):jump,'channelLink');
    cover.append(artwork(e));
    cover.setAttribute('aria-label',e.show||e.title);
    text.append(node('strong',n.text),node('small',time(n.at)+'  ·  '+e.title));
    const remove=()=>confirmAction('deleteNote',()=>{
      const i=state.notes.indexOf(n);
      if(i>=0){state.notes.splice(i,1);changed();}
    },t('deleteNoteHint').replace('%@',()=>n.text));
    text.oncontextmenu=event=>itemMenu(event,[
      command('edit',()=>ask('edit',value=>{n.text=value;changed();},n.text)),
      command('shareImage',()=>sharePoster(e,n.text,n.at)),command('deleteNote',remove,'danger')]);
    const line=row(cover,text,play,action('deleteNote','trash',remove));
    line.classList.add('line');
    box.append(line);
  }
}

function stampCalendar(stamps){
  const months=new Map(),seen=new Set();
  for(const s of stamps){
    const id=s.entry.guid||s.entry.media;
    if(id&&seen.has(id))continue;
    seen.add(id);
    const ms=s.date>=1e11?s.date:s.date*1000,date=new Date(ms);
    const known=ms>0&&ms<253402300800000;
    const key=known?date.getFullYear()*100+date.getMonth()+1:0;
    const day=known?date.getDate():0;
    if(!months.has(key))months.set(key,new Map());
    const days=months.get(key);
    if(!days.has(day))days.set(day,[]);
    days.get(day).push(s);
  }
  return months;
}
function stampGallery(stamps,box){
  if(!stamps.length)return box.append(node('p',t('noStamps')));
  const titleOf=k=>k?Math.floor(k/100)+' · '+String(k%100).padStart(2,'0'):t('unknownStamp');
  const mark=s=>seals[s.text]||'·';
  const tools=$('#tools');
  function gallery(){
    const grid=node('div','','stampGrid');
    const menu=(s,event)=>itemMenu(event,[
      ...(s.entry.media?[command('replay',()=>replay(s.entry,s.at))]:[]),
      command('shareImage',()=>sharePoster(s.entry,t(s.text),s.at)),
      command('delete',()=>confirmAction('delete',()=>{
        const i=state.stamps.indexOf(s);
        if(i>=0){state.stamps.splice(i,1);changed();}
      }),'danger')]);
    for(const s of stamps){
      const chip=button('',event=>menu(s,event),'record stampChip');
      chip.dataset.seal=mark(s);
      chip.setAttribute('aria-label',t(s.text)+' · '+s.entry.title);
      chip.append(node('strong',s.entry.title),node('small',s.entry.show||''));
      chip.oncontextmenu=event=>menu(s,event);
      grid.append(chip);
    }
    const share=page=>{
      const pages=Math.ceil(stamps.length/12);
      const pageItems=stamps.slice(page*12,page*12+12);
      const author=t('stampCount').replace('%lld',stamps.length)+(pages>1?' · '+(page+1)+' / '+pages:'');
      sharePoster({media:'',title:t('footprints'),show:author,stampGrid:{
        layout:'seals',cells:pageItems.map(s=>[String(mark(s)),posterText(s.entry.title).slice(0,100)])}});
    };
    tools.append(action('shareImage','share',event=>{
      if(stamps.length<=12)return share(0);
      itemMenu(event,Array.from({length:Math.ceil(stamps.length/12)},(_,i)=>
        button((i*12+1)+'–'+Math.min((i+1)*12,stamps.length),()=>share(i))));
    }));
    box.append(group(command('stampMonth',()=>monthView())),grid);
  }
  function monthView(){
    const book=stampCalendar(stamps);
    const options=[...book.keys()].sort((a,b)=>b-a).map(k=>[String(k),titleOf(k)]);
    const weekdays=Array.from({length:7},(_,i)=>new Date(2024,0,1+i).toLocaleDateString(locales[locale],{weekday:'narrow'}));
    const page=node('div'),month=picker(options,options[0][0],()=>render(+month.value),'stampMonth');
    const back=()=>library('footprints');
    tools.querySelector('[data-action=shareImage]')?.remove();
    const heading=$('#heading');
    heading.replaceChildren(action('goBack','left',back),node('strong',t('stampBook')));
    content.dataset.page='stampMonth';
    box.replaceChildren(group(month),page);
    function render(key,day){
      const days=book.get(key);
      day??=Math.max(...days.keys());
      page.replaceChildren();
      if(key){
        const y=Math.floor(key/100),m=key%100;
        const offset=(new Date(y,m-1,1).getDay()+6)%7;
        const length=new Date(y,m,0).getDate();
        const poster=[];
        for(let i=-7;i<offset+length;i+=7){
          const week=node('div','','stampWeek');
          for(let col=0;col<7;col++){
            const number=i+col-offset+1;
            const caption=i<0?weekdays[col]:number<1||number>length?'':String(number);
            const items=i<0?null:days.get(number);
            const seal=items?mark(items[0])+(items.length>1?' ×'+items.length:''):'';
            const cell=button('',()=>render(key,number),'record stampDay');
            if(i<0)cell.classList.add('weekday');
            else if(day===number)cell.classList.add('active');
            cell.disabled=!items;
            cell.dataset.seal=seal;
            cell.dataset.day=caption;
            cell.setAttribute('aria-label',caption+' '+seal);
            week.append(cell);
            poster.push([caption,seal]);
          }
          page.append(week);
        }
        page.append(group(command('monthExport',()=>sharePoster({media:'',title:t('stampBook'),
          show:titleOf(key),stampGrid:{layout:'month',cells:poster}}))));
      }
      for(const s of days.get(day)||[]){
        const id=s.entry.guid||s.entry.media;
        const matches=e=>id&&e&&(e.guid||e.media)===id;
        const notes=state.notes.filter(n=>matches(n.entry));
        const e=state.history.find(matches)||notes[0]?.entry||state.favorites.find(matches)||
          state.downloads.find(matches)||allEpisodes().find(matches)||(matches(current)?current:null);
        page.append(node('strong',mark(s)+'  '+s.entry.title),node('small',s.entry.show||''));
        for(const note of notes)page.append(node('p',note.text));
        if(e?.media)page.append(command('listenStamp',()=>{
          if(!matches(current)||!audio||audio.paused)select(e,[e]);
          back();
        }));
        else page.append(node('small',t('goneEpisode')));
      }
    }
    render(+month.value);
    $('main').scrollTop=0;
  }
  gallery();
}
