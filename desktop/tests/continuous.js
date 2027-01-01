// Runs only in a temporary unpack. Use the actual packaged M4A, not an online track.
// Do not synthesize position, timeupdate or ended. With no audio endpoint the
// Windows test uses a muted media element as a separate check of the UI clock.
'use strict';
(async()=>{
  const noOutput=false;
  let sink,started=0;
  const wait=async(predicate,label)=>{
    for (let i=0;i<200;i++) {
      if (predicate()) return;
      await new Promise(r=>setTimeout(r,60));
    }
    throw Error([label,started,audio?.readyState,audio?.currentTime,sink?.readyState,
      sink?.paused,sink?.error?.code].join('/'));
  };
  try {
    await wait(()=>$('.tile'),'load');
    state.prefs.language='zh-Hans';
    state.prefs.volume=0;
    state.prefs.mode='order';
    state.queue=[];
    state.history=[];
    localize();
    const host=call;
    const songs=[101,102].map((id,i)=>siteItem('song',id,'引导音频 · '+(i+1),{show:'余音'}));
    const cues=['[00:00.00]正在播放余音内置引导音频','[00:01.00]高亮会跟随播放进度',
      '[00:03.50]点击这一行可以回听','[00:05.00]也可以拖动下方的进度条',
      '[00:09.00]时间标记支持毫秒精度','[00:15.00]暂停时高亮会留在当前行',
      '[00:22.00]切换曲目后仍会停留在歌词页','[00:28.00]即将自动播放下一首'];
    call=async(op,data)=>{
      if (op==='catalog') {
        const args=JSON.parse(data);
        if (args.op==='lyrics') return JSON.stringify({code:200,lrc:{lyric:cues.join('\n')}});
        if (args.op==='songStream') return JSON.stringify({code:200,data:[
          {code:200,id:JSON.parse(args.fields.ids)[0],url:'https://fixture.music.126.net/guide'}]});
        throw Error('unexpected-query');
      }
      if (['website','feed','download','login'].includes(op)) throw Error('external-request');
      if (op!=='playback') return host(op,data);
      const req=JSON.parse(data);
      if (req.cmd==='open') {
        if (req.source!=='https://fixture.music.126.net/guide') throw Error('unknown-media');
        req.source=req.provider='guide';
        started++;
      }
      if (!noOutput) return host('playback',JSON.stringify(req));
      switch (req.cmd) {
        case 'open':
          sink=new Audio('guide.wav'); // Decoded by the native Media Foundation probe.
          sink.preload='auto';
          sink.muted=true;
          sink.load();
          break;
        case 'status': return JSON.stringify({duration:sink.duration,position:sink.currentTime,
          phase:sink.error?'error':!sink.readyState?'loading':sink.ended?'ended':sink.paused?'paused':'playing'});
        case 'play': await sink.play();break;
        case 'pause': sink.pause();break;
        case 'stop': sink.pause();sink.removeAttribute('src');sink.load();break;
        case 'seek': sink.currentTime=req.value;break;
        case 'rate': sink.playbackRate=req.value;break;
      }
      return 'ok';
    };
    if (noOutput) {
      const start=button('Start',()=>{});
      content.prepend(start);
      start.focus();
      document.title='TEST-ENTER';
      await new Promise(resolve=>start.addEventListener('click',resolve,{once:true}));
      document.title='TEST-WAIT-clock';
    }
    select(songs[0],songs);
    playerPage('lyrics');
    const overlay=$('#playerWindow');
    if (!overlay?.open || Math.abs(overlay.getBoundingClientRect().width-440)>1 ||
        overlay.getBoundingClientRect().height>701 || !$('.tile') ||
        document.querySelectorAll('.musicPages button').length!==2) throw Error('player-overlay');
    overlay.querySelector('[data-action=goBack]').click();
    if ($('#playerWindow') || !$('.tile') || view!=='discover') throw Error('player-restore');
    playerPage('lyrics');
    const active=()=>$('.cue.current')?.dataset.cue;
    await wait(()=>active()==='1' && audio.currentTime>=1,'first-line');
    audio.pause();
    await new Promise(r=>setTimeout(r,400));
    const at=audio.currentTime;
    await new Promise(r=>setTimeout(r,420));
    if (Math.abs(at-audio.currentTime)>.2) throw Error('pause');
    document.querySelectorAll('.cue')[2].click();
    await wait(()=>active()==='3.5' && audio.currentTime>=3.45,'click-cue');
    await wait(()=>active()==='5','clock');
    seek(audio.duration-1.3);
    await wait(()=>current.id==='102' && audio.playing && started===2,'auto-next');
    if (!$('#playerWindow')?.open || !$('.lyricsPane')) throw Error('lost-lyrics-on-advance');
    await wait(()=>active()==='1','second-line');
    if (!state.played.includes(songs[0].media) || playerTab!=='lyrics' || JSON.stringify(state).includes('fixture.music'))
      throw Error('history');
    audio.pause();
    await wait(()=>$('.lyricLines .current[data-native=media]'),'native-lyrics');
    const activeRow=$('.lyricLines .current');
    activeRow.dispatchEvent(new MouseEvent('contextmenu',{bubbles:true,cancelable:true}));
    if (!activeRow.matches('[aria-pressed=true]')) throw Error('lyric-select');
    $('.lyricsPane [data-action=cancel]').click();
    if ($('#lineup').textContent!=='2') throw Error('music-count');
    showQueue();
    await wait(()=>sheet.querySelector('.episode.current[data-native=media]'),'native-queue');
    if (sheet.querySelectorAll('.episode').length!==2) throw Error('music-queue');
    sheet.close();
    await wait(()=>$('.lyricLines .current[data-native=media]'),'native-resume');
    const bottom=$('.album input[aria-label="'+t('volume')+'"]');
    if (bottom && bottom.getBoundingClientRect().bottom>innerHeight) throw Error('transport-offscreen');
    document.title='TEST-PASS '+(noOutput?'muted-clock':'native-clock')+' two-tracks';
  } catch(error) {document.title='TEST-FAIL continuous '+error.message;}
})();
