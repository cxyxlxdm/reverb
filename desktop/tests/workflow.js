'use strict';
(async function test() {
  function check(ok, message) { if (!ok) throw Error(message); }
  async function until(condition, step) {
    document.title = 'TEST-WAIT-' + step;
    for (let i=0; i<180; i++) {
      if (condition()) return;
      await new Promise(r => setTimeout(r,100));
    }
    throw Error(step + ' ' + $('#notice').textContent + ' ' + audio?.error?.message + ' ' + playError);
  }
  // 必须由系统按键触发，脚本生成的 click 不被视为媒体播放手势。
  async function activate(el) {
    el.focus();
    document.title = 'TEST-ENTER';
    await new Promise(resolve => el.addEventListener('click', resolve, {once:true}));
  }
  let playError = '';
  const play = HTMLMediaElement.prototype.play;
  HTMLMediaElement.prototype.play = function() {
    return play.call(this).catch(error => { playError = error.message; throw error; });
  };
  const url = 'http://127.0.0.1:PORT/feed.xml';
  try {
    for (const [key,arr] of Object.entries(messages)) {
      check(arr.length === 5 && arr.every(s => s.trim()),key);
      check(arr.slice(2).every(s => !/[\u4e00-\u9fff]/.test(s)),key);
    }
    check(!webUrl('javascript:alert(1)') && !webUrl('file:///etc/passwd') && !webUrl('https://a:b@example.org/'),'unsafe-url');
    const song={id:'abc',title:'Demo',is_available:true,is_unlisted:false,is_streamable:true,is_stream_gated:false,access:{stream:true}};
    check(publicTracks([song,{...song,id:'private',is_stream_gated:true},{...song,id:'restricted',allowed_api_keys:['test']}]).length===1,'track-rights');
    check(!videoId('file:///video/BV1111111111') && videoId('https://www.bilibili.com/video/BV1111111111/')==='BV1111111111','video');
    check(parseOPML('<opml><body><outline xmlUrl="file:///x"/></body></opml>').length===0,'unsafe-opml');
    const atom = readFeed(url,JSON.stringify({url,body:btoa('<feed><title>Atom</title><entry><link rel="enclosure" href="audio.wav"/></entry></feed>')}));
    check(atom.episodes[0].media === url.replace('feed.xml','audio.wav'),'atom');
    await until(() => privacy.open || $('.tile'),'load');
    if (privacy.open) {
      check(await readingFile('load','x').then(()=>false,()=>true),'reading-consent');
      check(await call('feed',url).then(() => false, () => true),'consent');
      const migrated=normalize({consent:1,feeds:[{source:url,title:'Preview 0.1',episodes:[]}],history:[{media:'old',position:12}]});
      check(migrated.history[0].position===12 && migrated.queue.length===0 && migrated.schemaVersion===3,'migration');
      $('#agree').click();
      await until(() => $('.tile'),'catalog');
      const large = url.replace('feed.xml','large.xml');
      check(readFeed(large, await call('feed',large)).episodes.length === 2,'large-feed');
      $('#query').value = url;
      $('form').requestSubmit();
      await until(() => $('.episode'),'subscribe');
      check(document.querySelectorAll('.episode').length === 2,'filter');
      check(!$('#content img'),'html');
      await subscribe(url + '#fragment');
      check(state.feeds.length === 1,'duplicate');
      await subscribe(url, true);
      check(state.feeds[0].source === url && state.feeds.length === 1,'refresh');
      const offline = JSON.parse(await call('download', url.replace('feed.xml','audio.wav')));
      check(offline.size > 1000 && JSON.parse(await call('files'))[offline.id] === offline.uri,'download');
      check(await call('delete','../library-v1.json').then(() => false, () => true),'delete-boundary');
      const local = new Audio(offline.uri);
      local.preload = 'metadata';
      await until(() => local.duration === 25, 'local-file');
      local.removeAttribute('src');
      local.load();
      await call('delete',offline.id);
      check(!JSON.parse(await call('files'))[offline.id], 'delete');
      check(parseOPML(opml())[0].source===url,'OPML');
      check(parseCues('WEBVTT\n\n00:01.000 --> 00:04.000\nCue')[0].at===1,'transcript');
      check(parseCues('{"chapters":[{"startTime":7,"title":"Two"}]}')[0].at===7,'chapters');
      go('inbox');
      check(document.querySelectorAll('.episode').length===2,'inbox');
      const [first,second]=allEpisodes();
      toggleFavorite(first);
      enqueue(second);
      enqueue(first,true);
      check(state.queue[0].media===first.media,'queue-order');
      go('library');
      library('favorites');
      check(document.querySelectorAll('.episode').length===1,'favorite');
      library('queue');
      check(document.querySelectorAll('.episode').length===2,'queue');
      go('settings');
      pref('theme','dark');
      pref('scene','commute');
      check($('#music') && document.documentElement.classList.contains('dark'),'layout');
      pref('theme','system');
      pref('scene','daily');
      go('discover');
      await subscribe(url);
      await activate($('.episode'));
      await until(() => audio?.currentTime > .2,'playing');
      $('#speed').value = '1.5×';
      $('#speed').dispatchEvent(new Event('change'));
      check(audio.playbackRate === 1.5, 'speed');
      $('#play').click();
      await until(() => audio.paused,'pause');
      $('#seek').value = 8;
      $('#seek').dispatchEvent(new Event('change'));
      await until(() => state.history[0]?.position === 8,'seek');
      check(state.queue.length===1 && state.queue[0].media===second.media,'dequeue');
      playerPage('chapters');
      await until(()=>$('.cue')?.dataset.cue==='7','chapter-fetch');
      $('#content [data-action=saveReading]').click();
      await until(()=>$('#content [data-action=deleteReading]'),'chapter-save');
      playerPage('transcript');
      await until(()=>document.querySelectorAll('.cue').length===2,'vtt-fetch');
      const filter=$('.reading input');
      filter.value='Waves';
      filter.oninput();
      check(document.querySelectorAll('.cue').length===1 && $('.cue.current')?.dataset.cue==='8','vtt-search');
      $('#content [data-action=saveReading]').click();
      await until(()=>$('#content [data-action=deleteReading]'),'text-save');
      $('#content [data-action=atCue]').click();
      const draft=$('.notebook textarea');
      draft.value='Unpublished';
      draft.oninput();
      check(drafts.get(readingKey(current,'notes')).at===8,'cue-anchor');
      check(!JSON.stringify(backup()).includes('Unpublished'),'draft-private');
      playerPage();
      annotate();
      $('#sheet input').value='Test note';
      $('#sheet [data-action=save]').click();
      check(state.notes[0].at===8,'note');
      $('#content [data-action=edit]').click();
      $('#sheet input').value='Updated';
      $('#sheet [data-action=save]').click();
      check(state.notes[0].text==='Updated' && state.notes[0].at===8,'edit-note');
      annotate(true);
      $('#sheet [data-action=happy]').click();
      check(state.stamps[0].at===8,'stamp');
      const payload=backup();
      check(payload.stamps[0].episodeId==='sea-1' && payload.stamps[0].seal==='喜','stamp-format');
      check(Array.isArray(payload.stations),'station-format');
      const imported=mergeBackup({version:1,stations:[{name:'Radio',url}],stamps:[
        {episodeId:'unavailable',seal:'暖',createdAt:1700000000,title:'Missing episode'}]});
      check(imported.stations[0].media===url && imported.stamps.some(n=>n.text==='healed'&&!n.entry.media),'mac-backup');
      const copy=mergeBackup(payload);
      check(copy.stamps.length===1 && copy.stamps[0].at===8,'stamp-merge');
      check(copy.feeds.length===1 && copy.favorites.length===1 && copy.notes.length===1 && copy.history.length===1,'merge');
      check(backup().history[0].positionMs===8000,'history-unit');
      await download(first);
      check(state.downloads.length===1 && localUri(first).startsWith('file:'),'offline');
      goBack();
      playerPage();
      check($('#expandedSeek').value==='8' && $('#mainPlay'),'player');
      playerPage('transcript');
      await until(()=>$('.cue'),'note-return');
      $('#content [data-action=notebook]').click();
      check($('.notebook textarea').value==='Unpublished','draft-return');
      $('.notebook input').click();
      check(!$('.notebook [data-action=exportNotes]').disabled && markdown(current,state.notes).includes('## 0:08'),'select-export');
      if (window.chrome?.webview) playerPage();
      await call('load');
    } else if (current?.title==='From 0.1') {
      check(current.position===12 && state.feeds[0].title==='Preview 0.1' && !audio,'upgrade');
      check(!state.prefs.onlineCatalog && !state.prefs.art,'upgrade-privacy');
      if (!window.chrome?.webview) {state.prefs.language='zh-Hans';localize();}
      go('discover');
      check(await save(),'upgrade-save');
    } else {
      const cached=state.feeds[0];
      await subscribe(url,true);
      check(state.feeds[0]===cached && $('#notice').textContent===t('network'),'failed-refresh');
      check(state.feeds.length === 1 && state.history[0]?.position === 8,'restore');
      check(!audio,'autoplay');
      check(state.favorites.length===1 && state.queue.length===1 && state.notes.length===1 && state.stamps.length===1,'restart');
      check(localUri(current)?.startsWith('file:'),'offline-restart');
      playerPage('transcript');
      await until(()=>$('#content [data-action=deleteReading]') && $('.cue.current')?.dataset.cue==='8','text-offline');
      $('#content [data-action=notebook]').click();
      check(!$('.notebook textarea').value,'draft-ephemeral');
      playerPage('chapters');
      await until(()=>$('.cue')?.dataset.cue==='7','chapter-offline');
      await readingFile('clear');
      check(!await readingFile('load',readingKey(current,'chapters')),'reading-clear');
      goBack();
      await activate($('#play'));
      await until(() => audio.currentTime >= 8.1 && audio.currentTime < 11,'resume');
      $('#play').click();
      check(audio.currentSrc.startsWith('file:'),'offline-source');
      $('#discover').click();
      for (const lang of locales) {
        state.prefs.language=lang;
        localize();
        for (const k of Object.keys(sections)) library(k);
        settings();
        layoutEditor();
        sheet.close();
      }
      state.prefs.language=window.chrome?.webview?'system':'zh-Hans';
      localize();
      const file=state.downloads[0];
      const track={id:file.id,media:'local:'+file.id,title:'Test track',local:true};
      state.tracks.push(track);
      musicTab='local';
      library('music');
      choosePlaylist([track]);
      $('#sheet [data-action=newList]').click();
      $('#sheet input').value='Playlist';
      $('#sheet [data-action=save]').click();
      check(state.lists[0].items[0]===track.media,'playlist-create');
      choosePlaylist([track]);
      $('#sheet>button').click();
      check(state.lists[0].items.length===1,'playlist-duplicate');
      const remote=publicTracks([song])[0];
      choosePlaylist([remote]);
      $('#sheet>button').click();
      musicTab='mine';
      playlist='Playlist';
      library('music');
      check(document.querySelectorAll('.episode').length===2,'playlist-sources');
      $('#content [data-action=moveDown]').click();
      check(state.lists[0].items[0]===remote.media,'playlist-move');
      $('#content [data-action=rename]').click();
      $('#sheet input').value='Updated';
      $('#sheet [data-action=save]').click();
      check(state.lists[0].name==='Updated' && playlist==='Updated','playlist-rename');
      const old=current;
      current=track;
      state.lyrics=[{media:track.media,text:'[offset:100]\n[00:01.10][00:02.20]Test'}];
      playerPage('lyrics');
      check(document.querySelectorAll('.cue').length===2 && Math.abs(+$('.cue').dataset.cue-1.2)<.001,'lrc');
      current=old;
      state.lyrics=[];state.lists=[];state.tracks=[];playlist='';
      await save();
      go('library');
      library('favorites');
    }
    document.title = 'TEST-PASS';
  } catch (error) {
    document.title = 'TEST-FAIL ' + error.message;
  }
})();
