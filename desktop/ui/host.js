'use strict';

const bridge = window.chrome?.webview || window.webkit.messageHandlers.reverb;
const pending = new Map();
let sequence = 0;
window.receive = ({id, value, preference, control}) => {
  if (control) return desktopControls.receive(control);
  if (preference) return preferenceEvent(preference);
  const request = pending.get(id);
  if (!request) return;
  pending.delete(id);
  value === null ? request.reject(Error('network')) : request.resolve(value);
};
window.chrome?.webview?.addEventListener('message', e => window.receive(e.data));
function call(op, data = '') {
  return new Promise((resolve, reject) => {
    const id = ++sequence;
    pending.set(id, {resolve, reject});
    bridge.postMessage(JSON.stringify({id, op, data}));
  });
}
