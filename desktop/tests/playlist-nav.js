// Two processes share only an isolated library. No network, provider session or playback.
(async()=>{
  const stage='PLAYLIST_STAGE';
  const check=(ok,why)=>{if(!ok)throw Error(why);};
  async function wait(fn,why){
    for(let i=0;i<120;i++){
      if(fn())return;
      await new Promise(resolve=>setTimeout(resolve,40));
    }
    throw Error(why);
  }
  try{
    await wait(()=>stage==='music-pin'?$('.tile'):$('.episode'),'startup');
    const host=call,p=state.prefs;
    let choice='',menu=[],fail=false;
    call=async(op,data)=>{
      if(op==='website' && JSON.parse(data).cmd==='saved')return 'no';
      if(op==='contextMenu'){
        menu=JSON.parse(data).items;
        return String(menu.findIndex(i=>i.text===t(choice)&&i.enabled));
      }
      if(op==='save' && fail)throw Error('simulated disk failure');
      return host(op,data);
    };
    const tools=()=>$(content.dataset.page==='pinnedPlaylist'?'#tools [data-action=moreActions]':'.musicActions [data-action=moreActions]');
    async function choose(key){
      choice=key;menu=[];
      tools().click();
      await wait(()=>menu.length,'menu');
      check(menu.some(i=>i.text===t(key)),key);
    }
    const answer=value=>receive({control:{id:sheet.prompt.confirm.key,event:'prompt',value}});
    const mine=list=>{tab='library';musicTab='mine';playlist=list.name;library('music');};
    if(stage==='music-pin'){
      p.language='zh-Hans';localize();
      const songs=parseCloud(sampleCatalog({op:'songs',fields:{s:''}}).result.songs);
      state.favorites=[songs[2]];
      state.lists=['安静的夜晚','午后书房','散步'].map(name=>({name,items:[]}));
      for(const list of state.lists)addToList(list,[songs[0]]);
      const list=state.lists[2];
      addToList(list,songs.slice(1,3));
      mine(list);
      function step(value){
        const active=$('.categoryTabs .active');
        receive({control:{id:active.key,event:'arrow',value}});
      }
      await wait(()=>$('.categoryTabs .active')?.dataset.native==='media','category-ready');
      const index=$('.categoryTabs').children.findIndex(c=>c.textContent===list.name);
      const delta=index===3?1:-1;
      // Rebuilding the list used to destroy keyboard focus on mouse selection.
      const selected=$('.categoryTabs .active');
      selected.click();
      check(focusId===$('.categoryTabs .active').key,'click-focus');
      await wait(()=>$('.categoryTabs .active')?.dataset.native==='media','chip-ready');
      if (process.platform==='linux') document.title='TEST-CHIP-'+(delta>0?'Right':'Left');
      else step(delta);
      await wait(()=>playlist!==list.name && $('.categoryTabs .active')?.dataset.native==='media','next-list');
      step(-delta);
      check(playlist===list.name,'previous-list');
      fail=true;
      await choose('pin');
      await wait(()=>!layout().includes(list.navId) && !$('#notice').hidden,'failed-save');
      fail=false;
      await choose('pin');
      await wait(()=>sheet.open && sheet.prompt?.title===t('routeHome'),'ask-home');
      answer(null);
      check(home()!==list.navId && layout().includes(list.navId),'decline');
      await choose('routeHome');
      answer('');
      await wait(()=>home()===list.navId && tools().getAttribute('aria-pressed')==='true','home');
      await choose('rename');
      answer('清晨散步');
      check(routeTitle(home())==='清晨散步' && !JSON.stringify(p.layouts).includes(list.name),'rename');
      await save();
    }else if(stage==='music-queue'){
      const songs=parseCloud(sampleCatalog({op:'songs',fields:{s:''}}).result.songs);
      current=songs[0];sourceList=songs;
      showQueue();
      await wait(()=>$('.queueRows .episode')?.dataset.native==='media','queue-open');
      check($('.queueRows .episode').dataset.trackNumber==='01' && $('.queueRows .episode').dataset.artist.startsWith(t('netease')),'queue-source');
      const originalSelect=select;
      let switched;
      select=(entry,items)=>{switched=items;current=entry;updateControls();};
      sheet.scrollTop=42;
      const lines=document.querySelectorAll('.queueRows .episode');
      lines[1].click();
      check(sheet.open && switched===songs && lines[1].classList.contains('current') &&
        !lines[0].classList.contains('current') && sheet.scrollTop===42,'switch-in-place');
      lines[0].click();
      sheet.scrollTop=0;
      select=originalSelect;
      const favorite=$('.queueRows [data-action=favorites]');
      favorite.click();
      check(sheet.open && findEntry(state.favorites,current),'favorite-in-place');
      favorite.click();
      check(sheet.open && !findEntry(state.favorites,current),'unfavorite-in-place');
      $('.queueRows [data-action=moreActions]').click();
      check(sheet.classList.contains('trackLists'),'edit');
      receive({control:{event:'escape'}});
      await wait(()=>sheet.open && $('.queueRows .episode')?.dataset.native==='media','restore-cancel');
      $('.queueRows [data-action=moreActions]').click();
      const checkboxes=sheet.querySelectorAll('label input');
      checkboxes.at(-1).click();
      $('#sheet [data-action=done]').click();
      await wait(()=>sheet.open && $('.queueRows .episode')?.dataset.native==='media','restore-saved');
      check(sourceList===songs && document.querySelectorAll('.queueRows .episode').length===songs.length,'queue-unchanged');
    }else{
      const list=state.lists[2],id=list.navId;
      check(tab===id && home()===id && $('aside').hidden && routeTitle(id)==='清晨散步','restore');
      check(!sitePageActive('netease') && !$('.categoryTabs') && document.querySelectorAll('.episode').length===3,'independent');
      for(const key of ['moveDown','moveUp']){
        choice=key;
        const index=key==='moveDown'?0:1;
        const target=document.querySelectorAll('.episode')[index];
        const first=list.items[0];
        target.parentNode.oncontextmenu({currentTarget:target,preventDefault(){}});
        await wait(()=>list.items[0]!==first,'reorder-'+key);
      }
      check($('.episode').dataset.artist===t('netease')+' · '+list.online[0].show,'music-source');
      const oldSelect=select;
      let queue;
      select=(e,items)=>{queue=items.map(i=>i.media);};
      $('.episode').click();
      select=oldSelect;
      check(queue.join()===list.items.join(),'queue-order');
      await choose('pinnedRoute');
      answer(null);
      check(tab===id && layout().includes(id),'cancel-unpin');
      p.music=false;
      check(!layout().includes(id) && home()!==id,'disabled');
      p.music=true;
      p.scene='commute';
      p.layouts.commute=['discover','library','music','notes','inbox'];
      p.homes.commute='inbox';
      mine(list);
      await choose('pin');
      check(sheet.open && sheet.querySelectorAll('button').length===6,'replacement');
      sheet.querySelectorAll('button')[5].click();
      await wait(()=>home()===id && !sheet.open && tools().getAttribute('aria-pressed')==='true','replace-home');
      go(id);
      await choose('pinnedRoute');
      answer('');
      await wait(()=>tab==='discover' && $('.tile'),'remove-current');
      check(!layout().includes(id) && p.homes.daily===id,'isolated');
      p.layouts.sleep=[id];p.homes.sleep=id;p.scene='sleep';
      go(id);
      await choose('pinnedRoute');
      check(!menu[0].enabled && !sheet.open,'only');
      // Delete a second pinned playlist and check cleanup without touching the startup list.
      const other=state.lists[1];
      p.scene='daily';mine(other);
      await choose('pin');
      await wait(()=>sheet.open && sheet.prompt?.title===t('routeHome'),'second');
      answer(null);
      p.layouts.commute=[other.navId];p.homes.commute=other.navId;
      await choose('delete');
      answer('');
      check(p.homes.commute==='library' && !JSON.stringify(p.layouts).includes(other.navId),'clean');
      go(home());
      check(tab===id && tools().getAttribute('aria-pressed')==='true','return');
      await save();
    }
    document.title='TEST-PASS '+stage;
  }catch(error){
    console.error(error.stack);
    document.title='TEST-FAIL '+stage+' '+error.message;
  }
})();
