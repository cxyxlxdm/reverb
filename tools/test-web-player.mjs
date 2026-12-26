// Run with node --test tools/test-web-player.mjs, no external audio or account needed.
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import vm from 'node:vm';

const bridge = readFileSync(new URL('../shared/webplayer/reverb-player.js', import.meta.url), 'utf8');
const single = 'https://music.163.com/m/outchain/player?type=2&id=123&auto=0';

function widget(url = single, framed = false) {
  class Media extends EventTarget {
    paused = true;
    ended = false;
    readyState = 0;
    currentTime = 0;
    duration = 25;
    get src() { throw Error('must not read a source'); }
    get currentSrc() { throw Error('must not read a source'); }
    play() { this.paused = false; return Promise.resolve(); }
  }
  const audio = new Media();
  const clicks = [];
  const root = {
    querySelector(selector) {
      if (selector === '#title') return { textContent: '  Test  ' };
      const name = selector.match(/data-action="(\w+)"/)?.[1];
      if (!name) return null;
      return { click() {
        clicks.push(name);
        if (name === 'play') audio.play();
        if (name === 'pause') audio.paused = true;
      } };
    }
  };
  const window = {};
  window.top = framed ? {} : window;
  const context = {
    HTMLAudioElement: Media, HTMLMediaElement: Media, window, location: new URL(url),
    URLSearchParams, document: { querySelector: s => s === '#player' ? root : null }
  };
  const original = Media.prototype.play;
  vm.runInNewContext(bridge, context);
  return { invoke: window.reverbPlayer, clicks, audio, patched: original !== Media.prototype.play };
}

test('account pages, other origins and subframes stay untouched', () => {
  for (const obj of [widget('https://music.163.com/#/discover'), widget(single, true),
    widget(single.replace('https:', 'http:')), widget(single.replace('.com/', '.com.example/'))]) {
    assert.equal(obj.invoke, undefined);
    assert.equal(obj.patched, false);
  }
});

test('only report actual playback, seek within the track and deliver end once', () => {
  const { invoke, audio, clicks } = widget();
  assert.equal(invoke().title, 'Test');
  assert.deepEqual(clicks, []);
  assert.equal(invoke('play'), true);
  assert.equal(invoke().playing, false);
  audio.readyState = 3;
  assert.equal(invoke().playing, true);
  assert.equal(invoke('seek', Infinity), false);
  invoke('seek', 29);
  assert.equal(invoke().position, 25);
  invoke('pause');
  assert.equal(invoke().playing, false);
  audio.dispatchEvent(new Event('ended'));
  assert.equal(invoke().done, true);
  assert.equal(invoke().done, false);
  assert.equal(invoke('next'), false);
  assert.deepEqual(clicks, ['play', 'pause']);
});

test('playlist transitions stay with the widget, never double advance', () => {
  const { invoke, clicks, audio } = widget(single.replace('type=2', 'type=0').replace('/m/', '/'));
  invoke('play');
  audio.dispatchEvent(new Event('ended'));
  assert.equal(invoke().done, false);
  invoke('prev');
  invoke('next');
  assert.equal(invoke('home'), false);
  assert.deepEqual(clicks, ['play', 'prev', 'next']);
});
