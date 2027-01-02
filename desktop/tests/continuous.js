// The temporary test unpack streams the project's spoken guide over loopback.
'use strict';
(async()=>{
  const noOutput=false;
  const bili='PROVIDER_NAME'==='bilibili';
  const clock=pcmOutput();
  const peaks=[0,0];
  let meter;
  let started=0,signal=false,ended=false;
  const wait=async(predicate,label)=>{
    for (let i=0;i<200;i++) {
      if (predicate()) return;
      await new Promise(r=>setTimeout(r,60));
    }
    throw Error([label,started,audio?.readyState,audio?.currentTime,clock.error(),signal,ended].join('/'));
  };
  try {
    await wait(()=>$('.tile'),'load');
    state.prefs.language='zh-Hans';
    if (!noOutput && process.env.GITHUB_ACTIONS && process.env.REVERB_METER) meter=await endpointMeter();
    state.prefs.volume=meter ? 0.3 : 0;
    state.prefs.mode='order';
    state.prefs.speed='1.5×';
    state.queue=bili?[]:[{media:'guide',title:'待播'}];
    state.history=[];
    localize();
    const head=JSON.parse(await call('stationHead','STREAM_BASE/guide1.m4a'));
    if(head.type!=='audio/mp4'||head.icy)throw Error('station-header');
    const host=call;
    const songs=[101,102].map((id,i)=>bili?
      siteItem('video','BV1111111111','引导音频 · '+(i+1),{part:i+1,show:'余音'}):siteItem('song',id,'引导音频 · '+(i+1),{show:'余音'}));
    const cues=['[00:00.00]正在播放余音内置引导音频','[00:01.00]高亮会跟随播放进度',
      '[00:03.50]点击这一行可以回听','[00:05.00]也可以拖动下方的进度条',
      '[00:09.00]时间标记支持毫秒精度','[00:15.00]暂停时高亮会留在当前行',
      '[00:22.00]切换曲目后仍会停留在歌词页','[00:28.00]即将自动播放下一首'];
    call=async(op,data)=>{
      if (op==='catalog') {
        const args=JSON.parse(data);
        if (args.op==='video') return JSON.stringify({code:0,data:{bvid:songs[0].id,
          pages:[{page:1,cid:101},{page:2,cid:102}]}});
        if (args.op==='videoStream') return JSON.stringify({code:0,data:{dash:{
          audio:[{baseUrl:'https://fixture.bilivideo.com/'+args.fields.cid}]}}});
        if (args.op==='captions') return JSON.stringify({code:0,data:{subtitle:{
          subtitles:[{subtitle_url:'//i0.hdslb.com/guide.json'}]}}});
        if (args.op==='lyrics') return JSON.stringify({code:200,lrc:{lyric:cues.join('\n')}});
        if (args.op==='songStream') return JSON.stringify({code:200,data:[
          {code:200,id:JSON.parse(args.fields.ids)[0],url:'https://fixture.music.126.net/'+JSON.parse(args.fields.ids)[0]}]});
        throw Error('unexpected-query');
      }
      if (op==='feed' && data==='https://i0.hdslb.com/guide.json') {
        const body=cues.map(line=>({from:Number(line.slice(4,9)),content:line.slice(10)}));
        return JSON.stringify({url:data,body:Buffer.from(JSON.stringify({body})).toString('base64')});
      }
      if (['website','feed','download','login'].includes(op)) throw Error('external-request');
      if (op!=='playback') return host(op,data);
      const req=JSON.parse(data);
      if (req.cmd==='open') {
        const base=bili?'https://fixture.bilivideo.com/':'https://fixture.music.126.net/';
        if (req.source!==base+(101+started) || (started && (!signal || !ended))) throw Error('unknown-media');
        signal=false;
        req.provider='podcast';
        req.source='STREAM_BASE/guide'+(++started)+'.m4a';
      }
      const response=await (noOutput?clock.send(req):host('playback',JSON.stringify(req)));
      if (req.cmd==='status') {
        const status=JSON.parse(response);
        if (meter && status.phase==='playing' && status.position>0.15) {
          const i=started-1;
          peaks[i]=Math.max(peaks[i],await meter.sample());
        }
        if (status.phase==='ended') ended=true;
        if (noOutput?status.signal && status.bytes>4096:status.position>0) signal=true;
      }
      return response;
    };
    select(songs[0],songs);
    playerPage('lyrics');
    const overlay=$('#playerWindow');
    if (!overlay?.open || !$('.tile') ||
        document.querySelectorAll('.musicPages button').length!==2) throw Error('player-overlay');
    overlay.querySelector('[data-action=goBack]').click();
    if ($('#playerWindow') || !$('.tile') || view!=='discover') throw Error('player-restore');
    playerPage('lyrics');
    const active=()=>$('.cue.current')?.dataset.cue;
    await wait(()=>active()==='1' && audio.currentTime>=1,'first-line');
    if (audio.playbackRate!==(bili?1.5:1) || !$('#back').disabled || $('#next').disabled) throw Error('first-controls');
    if(bili)audio.pause();
    else {
      showQueue();
      await wait(()=>$('.queueRows .episode.current[data-native=media]'),'queue-first');
      $('.queueRows .episode.current').click();
      await wait(()=>sheet.open && audio.paused,'queue-pause');
      sheet.close();
      await wait(()=>$('.lyricLines .current[data-native=media]'),'return-paused-lyrics');
    }
    await new Promise(r=>setTimeout(r,400));
    const at=audio.currentTime;
    await new Promise(r=>setTimeout(r,420));
    if (Math.abs(at-audio.currentTime)>.2) throw Error('pause');
    document.querySelectorAll('.cue')[2].click();
    await wait(()=>active()==='3.5' && audio.currentTime>=3.45,'click-cue');
    await wait(()=>active()==='5','clock');
    const slider=$('#expandedSeek');
    if (!slider || slider.disabled || slider.dataset.native!==(bili?'range':'media')) throw Error('native-seek');
    receive({control:{id:slider.key,event:'choose',value:Math.floor(audio.duration)-1}});
    if(!bili){
      showQueue();
      await wait(()=>$('.queueRows .episode.current[data-native=media]'),'before-advance');
    }
    await wait(()=>current.media===songs[1].media && audio.playing && started===2,'auto-next');
    if(!bili){
      await wait(()=>sheet.open && $('.queueRows .episode.current')?.dataset.media===songs[1].media,'queue-advanced');
      sheet.close();
    }
    if (!$('#playerWindow')?.open || !$('.lyricsPane')) throw Error('lost-lyrics-on-advance');
    await wait(()=>active()==='1' && signal,'second-line');
    if (!state.played.includes(songs[0].media) || playerTab!=='lyrics' || /fixture\.|127\.0\.0\.1:\d+\/guide/.test(JSON.stringify(state)))
      throw Error('history');
    audio.pause();
    await wait(()=>$('.lyricLines .current[data-native=media]'),'native-lyrics');
    const activeRow=$('.lyricLines .current');
    activeRow.emit('contextmenu');
    if (!activeRow.matches('[aria-pressed=true]')) throw Error('lyric-select');
    $('.lyricsPane [data-action=cancel]').click();
    if ($('#lineup').textContent!==(bili?'0':'2') || $('#back').disabled || !$('#next').disabled)
      throw Error('last-controls');
    // Let the native sheet replace the lyrics even on a fast headless host.
    showQueue();
    await wait(()=>JSON.parse(lastFrame).modal===sheet.id,'queue-mounted');
    if (bili) {
      if (!sheet.textContent.includes(t('emptyManual'))) throw Error('manual-queue');
    } else {
      await wait(()=>sheet.querySelector('.episode.current[data-native=media]'),'native-queue');
      if (sheet.querySelectorAll('.episode').length!==2 || state.queue[0]?.media!=='guide') throw Error('music-queue');
    }
    sheet.close();
    renderNative();
    const restored=JSON.parse(lastFrame);
    if (restored.modal!=='playerWindow' || restored.center!==activeRow.key) throw Error('resume-active-line');
    await wait(()=>$('.lyricLines .current[data-native=media]'),'native-resume');
    const bottom=$('.album input[aria-label="'+t('volume')+'"]');
    if (bottom && bottom.getBoundingClientRect().bottom>innerHeight) throw Error('transport-offscreen');
    const levels=meter?' peaks '+peaks.map(v=>v.toFixed(5)).join(' '):'';
    if (meter && !(Math.min(...peaks)>.001)) throw Error('silent'+levels);
    document.title='TEST-PASS '+(noOutput?'mf-pcm':'native-clock')+' two-tracks'+levels;
  } catch(error) {document.title='TEST-FAIL continuous '+error.message;}
  finally {meter?.close();meter=null;}
})();
