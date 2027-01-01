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
    const atom = readFeed(url,JSON.stringify({url,body:btoa('<feed><title>Atom</title><entry><link rel="enclosure" href="audio.wav"/></entry></feed>')}));
    check(atom.episodes[0].media === url.replace('feed.xml','audio.wav'),'atom');
    await until(() => privacy.open || $('.tile'),'load');
    if (privacy.open) {
      check(await call('feed',url).then(() => false, () => true),'consent');
      const migrated=normalize({consent:1,feeds:[{source:url,title:'Preview 0.1',episodes:[]}],history:[{media:'old',position:12}]});
      check(migrated.history[0].position===12 && migrated.queue.length===0 && migrated.schemaVersion===2,'migration');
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
      check(state.feeds[0].source === url && state.feeds.length === 1,'failed-refresh');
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
      playerPage();
      annotate();
      $('#sheet input').value='Test note';
      $('#sheet [data-action=save]').click();
      check(state.notes[0].at===8,'note');
      annotate(true);
      $('#sheet [data-action=happy]').click();
      check(state.stamps[0].at===8,'stamp');
      const copy=mergeBackup(backup());
      check(copy.feeds.length===1 && copy.favorites.length===1 && copy.notes.length===1 && copy.history.length===1,'merge');
      check(backup().history[0].positionMs===8000,'history-unit');
      await download(first);
      check(state.downloads.length===1 && localUri(first).startsWith('file:'),'offline');
      goBack();
      await call('load');
    } else {
      check(state.feeds.length === 1 && state.history[0]?.position === 8,'restore');
      check(!audio,'autoplay');
      check(state.favorites.length===1 && state.queue.length===1 && state.notes.length===1 && state.stamps.length===1,'restart');
      check(localUri(current)?.startsWith('file:'),'offline-restart');
      await activate($('#play'));
      await until(() => audio.currentTime >= 8.1 && audio.currentTime < 11,'resume');
      $('#play').click();
      check(audio.currentSrc.startsWith('file:'),'offline-source');
      $('#discover').click();
      for (const k of Object.keys(sections)) library(k);
      go('library');
      library('favorites');
    }
    document.title = 'TEST-PASS';
  } catch (error) {
    document.title = 'TEST-FAIL ' + error.message;
  }
})();
