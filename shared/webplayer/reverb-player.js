// Controls for the visible NetEase outchain widget. No media URLs or account state cross the bridge.
(() => {
  'use strict';
  if (location.origin !== 'https://music.163.com' ||
      !/^\/(m\/)?outchain\/player$/.test(location.pathname) ||
      window !== window.top || window.reverbPlayer) return;
  const playlist = new URLSearchParams(location.search).get('type') === '0';
  const root = () => document.querySelector('#player');
  const button = name => root()?.querySelector('[data-action="' + name + '"]');
  let active = null, ended = false, deadline = 0;
  const observed = new WeakSet();
  // The widget creates new Audio() off-DOM. Forward play() unchanged, observing only media events.
  const original = HTMLMediaElement.prototype.play;
  HTMLMediaElement.prototype.play = function (...args) {
    if (this instanceof HTMLAudioElement) {
      active = this;
      if (!observed.has(this)) {
        observed.add(this);
        this.addEventListener('ended', event => {
          if (this !== active || playlist) return;
          // The widget wraps to track zero even on a single. Only the native queue should advance.
          event.stopImmediatePropagation();
          deadline = 0;
          ended = true;
        }, true);
      }
    }
    return Reflect.apply(original, this, args);
  };
  const control = (action, seconds) => {
    if (!root()) return false;
    switch (action) {
      case 'play':
        if (!button('play')) return false;
        ended = false;
        deadline = Date.now() + 10000;
        button('play').click();
        break;
      case 'pause':
        deadline = 0;
        button('pause')?.click();
        break;
      case 'prev':
      case 'next':
        if (!playlist || !button(action)) return false;
        button(action).click();
        break;
      case 'seek':
        if (!active || !Number.isFinite(seconds) || !Number.isFinite(active.duration)) return false;
        active.currentTime = Math.min(active.duration, Math.max(0, seconds));
        break;
      default: return false;
    }
    return true;
  };
  window.reverbPlayer = (action = 'state', seconds) => {
    if (action !== 'state') return control(action, seconds);
    const player = root();
    const title = (player?.querySelector('.z-sel .name') || player?.querySelector('#title'))?.textContent.trim().slice(0, 180) || '';
    const playing = !!active && active.readyState >= 2 && !active.paused && !active.ended;
    if (playing) deadline = 0;
    const done = ended;
    ended = false;
    return {
      ready: !!button('play') && !!title,
      title, playing, done, playlist, stalled: deadline > 0 && Date.now() >= deadline,
      duration: Number.isFinite(active?.duration) ? active.duration : 0,
      position: active?.currentTime || 0
    };
  };
})();
