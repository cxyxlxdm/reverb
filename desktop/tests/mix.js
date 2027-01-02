// 目录和 RSS 只返回本地样例，两条地址均指向回环上的余音引导录音。
(async()=>{
  const noOutput=false;
  const clock=pcmOutput();
  let meter;
  function check(ok,label){if(!ok)throw Error(label);}
  async function wait(fn,label){
    for(let i=0;i<180;i++){
      if(fn())return;
      await new Promise(r=>setTimeout(r,60));
    }
    throw Error(label+' '+clock.error());
  }
  try {
    await wait(()=>$('.tile'),'launch');
    if(!noOutput && process.env.GITHUB_ACTIONS && process.env.REVERB_METER)meter=await endpointMeter();
    Object.assign(state.prefs,{language:'zh-Hans',volume:meter ? 0.3 : 0,speed:'1×',mode:'loop',art:false,onlineCatalog:false});
    localize();
    discover();
    state.history=[];state.feeds=[];state.queue=[];
    const key='contextualRadio';
    const button=()=>$('#tools [data-action=mix]');
    const mode=()=>preferenceModel().form.groups.flatMap(g=>g.rows).find(r=>r.key===key);
    check(mode().value===0 && button().title===t('randomMixAction'),'random-default');
    preferenceModel().handlers.get(key)(1);
    await save();
    check(mode().value===1 && button().title===t('contextMixAction') &&
      normalize(JSON.parse(await call('load'))).prefs.contextualRadio===true,'context-save');
    const genres=['1489','1489','1303','1318','1303','1512'];
    [5,9,12,14,18,22].forEach((hour,i)=>{
      const ids=mixGenres(hour);
      check(ids[0]===genres[i] && ids.join()!==mixGenres(hour-1).join(),'genre-'+hour);
      const pool=mixPool(true,hour);
      check(pool.length>=10 && new Set(pool.map(f=>f.source)).size===pool.length,'unique-'+hour);
    });
    check([4,5,10,11,16,17,19,20].map(mixIcon).join()==='moon,sunrise,sunrise,sun,sun,sunset,sunset,moon','icons');
    const past=Array.from({length:41},(_,i)=>({media:'https://example.invalid/'+i}));
    check(mixPick(past,past)===past[0] && !mixPick(past.slice(1),past),'forty');
    const host=call,urls=['STREAM_BASE/guide1.m4a','STREAM_BASE/guide2.m4a'];
    let reads=0,late,menu=false,fail=false;
    call=async(op,data)=>{
      if(op==='feed'){
        reads++;
        if(fail)throw Error('offline');
        const xml='<rss><channel><title>余音</title>'+urls.map((url,i)=>
          '<item><title>引导录音 '+(i+1)+'</title><enclosure url="'+url+'"/></item>').join('')+'</channel></rss>';
        const result=JSON.stringify({url:data,body:Buffer.from(xml).toString('base64')});
        if(reads===3)return new Promise(resolve=>{late=()=>resolve(result);});
        return result;
      }
      if(op==='contextMenu'){
        const {anchor,items}=JSON.parse(data);
        menu=anchor===button().key && items.length===1 && items[0].text===t('endMix') && items[0].danger;
        return '0';
      }
      if(op==='playback'){
        const req=JSON.parse(data);
        if(req.cmd==='open'&&!urls.includes(req.source))throw Error('unexpected-url');
        if(noOutput)return clock.send(req);
      }
      if(['catalog','login','website','browser','cover','download'].includes(op))throw Error('offline-only');
      return host(op,data);
    };
    button().click();button().click();
    await wait(()=>audio?.playing && audio.currentTime>0 && audio.duration>2,'first');
    const peaks=meter?[await meter.sample(1400)]:[];
    const first=current.media;
    check(reads===1 && $('#back').disabled && !$('#next').disabled,'first-controls');
    seek(audio.duration-1.2);
    await wait(()=>audio?.playing && audio.currentTime>0 && current.media!==first,'natural-next');
    if(meter){
      peaks.push(await meter.sample(1400));
      check(Math.min(...peaks)>.001,'silent '+peaks);
    }
    const second=current.media;
    check(state.played.includes(first) && reads===2 && !$('#back').disabled,'ended');
    $('#back').click();
    await wait(()=>audio?.playing && current.media===first,'back');
    button().click();
    await wait(()=>audio?.playing && current.media===second,'forward');
    check(reads===2,'reuse-history');
    sleepUntil=-1;
    seek(audio.duration-1.2);
    await wait(()=>audio?.ended && !sleepUntil,'sleep');
    check(reads===2 && current.media===second,'stop-after');
    button().click();
    await wait(()=>late,'pending');
    receive({control:{id:button().key,event:'context'}});
    await wait(()=>menu && !podcastMix,'stop-menu');
    late();
    await new Promise(r=>setTimeout(r,250));
    check(reads===3 && current.media===second && $('#next').disabled,'stale-feed');
    fail=true;
    await mix();
    check(reads===9 && !podcastMix && current.media===second,'bounded-failure');
    notice();
    document.title='TEST-PASS mix two-tracks'+(meter?' peaks '+peaks.map(v=>v.toFixed(5)).join(' '):'');
  }catch(error){document.title='TEST-FAIL mix '+error.message;}
  finally {meter?.close();}
})();
