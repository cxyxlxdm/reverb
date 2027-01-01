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
    await until(() => privacy.open || $('.episode'),'load');
    if (privacy.open) {
      check(await call('feed',url).then(() => false, () => true),'consent');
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
      await call('load');
    } else {
      check(state.feeds.length === 1 && state.history[0]?.position === 8,'restore');
      check(!audio,'autoplay');
      await activate($('#play'));
      await until(() => audio.currentTime >= 8.1 && audio.currentTime < 11,'resume');
      $('#play').click();
      $('#discover').click();
    }
    document.title = 'TEST-PASS';
  } catch (error) {
    document.title = 'TEST-FAIL ' + error.message;
  }
})();
