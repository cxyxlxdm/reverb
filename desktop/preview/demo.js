// 代替宿主。init 在第一个 await 处交还执行权，示例加载后才会开始渲染。
const demoFiles=new Map();
function sampleFeed(show) {
  const episodes=['认识余音','从发现到订阅','留下一枚听觉印记'].map((title,i)=>({
    title,media:show.source+'#demo'+i,duration:'32',sample:true,date:Date.now()-i*86400000,
    summary:'播放时可以切换倍速、写批注、添加印记，或设置睡眠定时。试试点击封面。'
  }));
  return {...show,episodes,summary:'这里展示的是示例单集。所有音频均为余音内置的使用引导。'};
}
async function call(op,data) {
  if (op==='load') {
    const feeds=catalog.seeds['cn:0'].slice(0,5).map(sampleFeed);
    const history=feeds.map((f,i)=>({...feedEntries(f)[0],position:10+i,total:32,updated:Date.now()}));
    const listenStats=feeds.map((f,i)=>({key:f.source,feedUrl:f.source,title:f.title,perDevice:{demo:(5-i)*865000}}));
    const notes=[{id:'demo',entry:history[0],at:8,text:'点左边的句子可以回听，点笔形图标可以从这一秒开始写笔记。',date:Date.now()}];
    return JSON.stringify({consent:1,feeds,history,notes,listenStats,queue:[history[1]],favorites:history.slice(0,2),
      prefs:{language:'zh-Hans',region:'cn'}});
  }
  if (op==='catalog') return JSON.stringify(sampleCatalog(JSON.parse(data)));
  if (op==='website') {
    const {cmd}=JSON.parse(data);
    if (cmd==='saved') return 'no';
    if (cmd==='open') {
      setTimeout(()=>{modal('openSite',node('p',t('demoSite')));},0);
    }
    return 'ok';
  }
  if (op==='files') return '{}';
  if (op==='save' || op==='delete') return 'ok';
  if (op==='reading') {
    const {key,action,text}=JSON.parse(data);
    if (action==='load') return demoFiles.get(key)??JSON.stringify([
      {start:0,text:'欢迎体验余音桌面版。以下是演示用的时间标记。'},
      {start:5,text:'试着搜索一句话，或点这里从第 5 秒开始播放。'},
      {start:10,text:'用右侧的笔形图标记下这一刻。'},
      {start:16,text:'切到简介再回来，草稿仍留在本次会话。'},
      {start:23,text:'选择保存过的笔记，就能导出 Markdown 文件。'},
      {start:29,text:'试试切换深色模式，或打开收听时长。'}
    ]);
    if (action==='save') demoFiles.set(key,text);
    if (action==='delete') demoFiles.set(key,'');
    if (action==='clear') demoFiles.clear();
    return 'ok';
  }
  if (op==='export') {
    const {type,text}=JSON.parse(data);
    const link=node('a');
    link.href=type==='png'?'data:image/png;base64,'+text:'data:text/plain;charset=utf-8,'+encodeURIComponent(text);
    link.download='Reverb-demo.'+type;
    link.click();
    return 'ok';
  }
  throw Error('offline');
}
// Browser preview only. All sample tracks use the packaged spoken guide.
const previewSelect=select;
select=(entry,list)=>{
  if (siteTrack(entry) && !findEntry(state.lyrics,entry)) {
    state.lyrics.push({media:entry.media,text:[
      '[00:00]离线预览 · 当前播放余音内置引导音频',
      '[00:04]这里用时间标记演示同步高亮',
      '[00:08]点击任意一行，可跳到相应时间',
      '[00:12]暂停和继续播放时，高亮会跟随进度',
      '[00:16]也可以在底栏拖动进度条',
      '[00:20]下一首会沿用当前页面',
      '[00:24]试试切换上一首和下一首',
      '[00:28]演示即将结束'
    ].join('\n')});
  }
  return previewSelect(entry,list);
};
ProviderAudio=class extends Audio {
  constructor() {super(localUri({guide:true}));}
  dispose() {this.pause();this.removeAttribute('src');this.load();}
};
localUri=e=>e.sample||e.guide?'AUDIO_DATA':'';
openFeed=async(show,add=false)=>{
  const known=catalog.seeds['cn:0'].find(f=>f.source===show.source)||show;
  const entry=state.feeds.find(f=>f.source===show.source)||sampleFeed(known);
  if (add && !state.feeds.includes(entry)) state.feeds.unshift(entry);
  showFeed(entry);
};
signIn=()=>modal('scanCode',node('p',t('demoSite')));
$('#demoLyrics').onclick=()=>{
  if (!state.prefs.music) return notice('disabledSite');
  state.queue=[];
  state.prefs.mode='order';
  const tracks=[1011,1012].map((id,i)=>siteItem('song',id,'引导音频 · '+(i+1),{show:'余音'}));
  if (audio) stop();
  select(tracks[0],tracks);
  playerPage('lyrics');
};
$('#demoOpen').onclick=()=>{current ||= state.history[0]||guide;playerPage();};
$('#demoRead').onclick=()=>{
  current ||= state.history[0]||guide;
  playerPage('transcript');
  setTimeout(()=>$('.reader [data-action=notebook]')?.click(),0);
};
$('#demoStats').onclick=()=>{tab='library';library('stats');};
$('#demoTheme').onclick=()=>{
  state.prefs.theme=document.documentElement.classList.contains('dark')?'light':'dark';
  applyTheme();
};

$('#demoBili').onclick=()=>{
  if (!state.prefs.bilibili) return notice('disabledSite');
  state.queue=[];tab='library';library('bilibili');searchVideos('');
};
$('#demoCloud').onclick=()=>{
  if (!state.prefs.music) return notice('disabledSite');
  state.queue=[];musicTab='online';musicSource='netease';tab='library';library('music');
  resetSite('netease');
};

// Browser-only preview. Installed clients use GTK or WinForms controls.
function previewPreferences(form) {
  let dialog=$('#previewSettings');
  if (!dialog) {
    dialog=node('dialog');
    dialog.id='previewSettings';
    dialog.onclose=()=>preferenceEvent({key:'closed'});
    document.body.append(dialog);
  }
  dialog.oncancel=event=>{if (form.editing) {event.preventDefault();preferenceEvent({key:'cancel'});}};
  const top=dialog.dataset.editing===String(form.editing)?dialog.scrollTop:0,focus=document.activeElement?.dataset.preference;
  dialog.dataset.editing=form.editing;
  dialog.replaceChildren(row(node('h2',form.title),action('close','close',closePreferences)));
  if(form.article){
    dialog.append(button('‹ '+form.article.back,()=>preferenceEvent({key:'cancel'})));
    for(const {style,text} of form.article.lines)
      dialog.append(node(({title:'h2',heading:'h3',caption:'small'})[style]||'p',text));
  }
  for (const section of form.groups) {
    const card=node('div','','settingsBox');
    dialog.append(node('h3',section.label),card);
    for (const item of section.rows) {
      const {key,kind,value}=item;
      const change=value=>preferenceEvent({key,value});
      let field;
      if (kind==='choice') field=picker(item.options.map((text,i)=>[String(i),text]),value,v=>change(+v),key);
      else if (kind==='segments') {
        field=group(...item.options.map((name,i)=>button(name,()=>{
          if (i!==value && confirm(item.confirm+' · '+name)) change(i);
        },i===value?'active':'')));
        card.append(field);
        continue;
      } else if (kind==='routes') {
        field=picker([['',item.label],...item.options.map((name,i)=>[String(i),name])],'',v=>{if (v) change(+v);},'moreActions');
      } else if (kind==='slider') {
        const slider=node('input'),text=node('span',item.options[value]);
        slider.type='range';slider.min=0;slider.max=item.options.length-1;slider.value=value;
        slider.setAttribute('aria-label',item.label);
        slider.oninput=()=>{text.textContent=item.options[slider.value];};
        slider.onchange=()=>change(+slider.value);
        field=group(text,slider);
      } else if (kind==='toggle') {
        field=node('input');
        field.type='checkbox';
        field.checked=value;
        field.onchange=()=>change(field.checked);
      } else if (kind==='text') field=node('small',value);
      else field=action(key.replace(/^action\./,''),'right',()=>change(null));
      field.title=item.label;
      field.dataset.preference=key;
      field.setAttribute('aria-label',item.label);
      const line=row(node('span',item.label),field);
      if (item.route) {
        const r=item.route;
        const grip=node('span','☰','routeGrip');
        grip.draggable=true;
        grip.title=r.dragLabel;
        grip.ondragstart=e=>{
          e.dataTransfer.setData('application/x-reverb-route',JSON.stringify({revision:r.revision,from:r.id}));
          e.dataTransfer.effectAllowed='move';
        };
        line.ondragover=e=>{
          if (!e.dataTransfer.types.includes('application/x-reverb-route')) return;
          e.preventDefault();line.classList.add('dropTarget');
        };
        line.ondragleave=()=>line.classList.remove('dropTarget');
        line.ondrop=e=>{
          line.classList.remove('dropTarget');
          e.preventDefault();
          const data=e.dataTransfer.getData('application/x-reverb-route');
          let move;
          try { move=JSON.parse(data); } catch { return; }
          preferenceEvent({key:'moveRoute',value:{...move,to:r.id}});
        };
        const home=button('⌂',()=>preferenceEvent({key:'home.'+r.id}),r.home?'active':'');
        home.title=r.homeLabel;
        line.prepend(grip);
        field.before(home);
      }
      card.append(line);
    }
    if (section.help) dialog.append(node('small',section.help));
  }
  if (!dialog.open) dialog.showModal();
  dialog.querySelector('[data-preference="'+focus+'"]')?.focus({preventScroll:true});
  dialog.scrollTop=top;
}
