// Loaded only by smoke.py in a disposable profile. No cloud requests or audio.
(async()=>{
  const stage='LIBRARY_STAGE';
  const check=(ok,msg)=>{if(!ok)throw Error(msg);};
  async function wait(test,msg){
    for(let i=0;i<140;i++){
      if(test())return;
      await new Promise(r=>setTimeout(r,65));
    }
    throw Error(msg);
  }
  const tool=key=>document.querySelector('[data-action='+key+']');
  try{
    await wait(()=>$('.tile'),'boot');
    const host=call;
    let menu;
    call=async(op,data)=>{
      if(op==='contextMenu'){menu=JSON.parse(data);return '1';}
      if(['feed','website','download','login','cover','catalog','playback'].includes(op))throw Error('unexpected IO');
      return host(op,data);
    };
    Object.assign(state.prefs,{language:'zh-Hans',art:false,onlineCatalog:false,collapsed:false});
    localize();
    tab='library';
    const feed={source:'https://example.invalid/sample',title:'余音手记',episodes:[]};
    const episodes=Array.from({length:96},(_,i)=>({
      title:'收听笔记 '+(i+1),media:'https://example.invalid/'+i+'.wav',source:feed.source,
      show:feed.title,duration:600,date:Date.UTC(2026,7,25-i),updated:Date.now()
    }));
    if(stage==='reading-return'){
      // Keep the anchor above a two-line row in both window sizes.
      episodes[13].title='收听笔记 14 · 从城市里的早班电车出发，沿着海岸走到山谷深处，听风吹过松林，再回到街角的小书店。'.repeat(3);
      state.favorites=episodes.slice();
      library('favorites');
      await wait(()=>$('.episode')?.dataset.native==='media','favorites');
      document.title='TEST-PAGEDOWN';
      await wait(()=>libraryReading.has('favorites'),'native-scroll');
      const mark=libraryReading.get('favorites');
      const index=episodes.findIndex(e=>e.media===mark);
      check(index>=4 && index<=12,'first-visible-'+index);
      state.history=episodes.slice(0,50).concat({...episodes[0],media:'https://example.invalid/future.wav',updated:Date.now()+35*86400000});
      library('recent');
      await wait(()=>activeReading==='recent-all','history');
      check($('main').scrollTop===0,'history-independent');
      // Emulate a saved cursor beyond the first page and a history range switch.
      libraryReading.set('recent-all',episodes[74].media);
      const select=value=>{const input=tool('historyRange');input.value=value;input.onchange();};
      select('week');
      await wait(()=>activeReading==='recent-week','week');
      check(!$('main').scrollTop&&!tool('clearMusicHistory'),'range-isolated');
      select('month');
      await wait(()=>activeReading==='recent-month','month');
      check(![...content.querySelectorAll('.episode')].some(e=>e.dataset.media.endsWith('future.wav')),'future-date');
      state.history=episodes.slice();
      select('all');
      await wait(()=>$('main').scrollTop>5000,'history-restore');
      library('subscriptions');
      await wait(()=>$('.blankSymbol')?.dataset.native==='media','leave');
      state.tracks=episodes.slice(0,4);
      musicTab='local';
      library('music');
      const query=()=>content.querySelector('input');
      query().value='笔记 3';
      query().oninput();
      await wait(()=>activeReading==='local','local');
      library('downloads');
      await wait(()=>$('.blankSymbol')?.dataset.native==='media','downloads');
      library('music');
      check(query().value==='笔记 3' && content.querySelectorAll('.episode').length===1,'query');
      state.favorites.unshift({...episodes[0],media:'https://example.invalid/new.wav',title:'新加入的单集'});
      library('favorites');
      await wait(()=>$('main').scrollTop>0,'restore');
      check($('main').scrollTop===8+(index+1)*86,'restore-offset-'+$('main').scrollTop);
      const item=content.querySelectorAll('.episode')[index+1];
      await wait(()=>item.dataset.native==='media','restored-item');
      check(item.dataset.media===mark,'restore-id');
      library('subscriptions');
      await wait(()=>$('.blankSymbol')?.dataset.native==='media','leave-again');
      state.favorites.splice(index+1,1);
      library('favorites');
      await wait(()=>$('.episode')?.dataset.native==='media','deleted');
      check(!libraryReading.has('favorites')&&!$('main').scrollTop,'deleted-anchor');
      state.favorites.splice(index+1,0,episodes[index]);
      library('downloads');
      await wait(()=>$('.blankSymbol')?.dataset.native==='media','return-again');
      libraryReading.set('favorites',mark);
      library('favorites');
      await wait(()=>$('main').scrollTop===8+(index+1)*86,'final-restore');
    }else{
      if(stage.startsWith('inbox-')){
        state.feeds=[{...feed,episodes:episodes.slice(0,3)}];
        go('inbox');
        const fit=tool('fitTime');
        fit.emit('contextmenu');
        await wait(()=>tool('fitClear'),'offline-filter');
        check(menu.items[1].text===t('offline'),'menu');
        tool('fitClear').click();
        check(content.querySelectorAll('.episode').length===3,'reset');
        state.feeds=stage==='inbox-empty'?[]:[feed];
        go('inbox');
        if(!state.feeds.length){
          tool('goDiscover').click();
          check(view==='discover','go-discover');
          go('inbox');
        }
      }else{
        const id=stage.split('-')[0];
        library(id==='stamps'?'footprints':id);
      }
      await wait(()=>$('.blankSymbol')?.dataset.native==='media','native-empty');
      const key={subscriptions:'emptyFeeds',favorites:'emptyFavorites',downloads:'emptyDownloads',
        recent:'emptyHistory',notes:'noNotes',stamps:'noStamps',inbox:state.feeds.length?'noSubs':'inboxHint'}[stage.split('-')[0]];
      check(content.textContent.includes(t(key)),'message');
    }
    document.title='TEST-PASS '+stage;
  }catch(err){console.error(err.stack);document.title='TEST-FAIL '+stage+' '+err.message;}
})();
