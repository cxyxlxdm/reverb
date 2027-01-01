// Windows 11 云镜像的系统欢迎页可能遮挡整个桌面。只操作隔离测试进程里的本地页面。
import { writeFileSync } from 'node:fs';
const [port, expected, capture] = process.argv.slice(2);
const targets = await (await fetch('http://127.0.0.1:' + port + '/json/list')).json();
const page = targets.find(item => item.type === 'page' && item.url === expected);
if (!page) throw Error('Missing Reverb test page');
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((resolve, reject) => {
  ws.onopen = resolve;
  ws.onerror = reject;
});
let sequence = 0;
function call(method, params = {}) {
  return new Promise((resolve, reject) => {
    const id = ++sequence;
    ws.onmessage = event => {
      const message = JSON.parse(event.data);
      if (message.id !== id) return;
      if (message.error) reject(Error(message.error.message));
      else resolve(message.result);
    };
    ws.send(JSON.stringify({id, method, params}));
  });
}
try {
  await call('Page.bringToFront');
  if (capture) {
    const {data} = await call('Page.captureScreenshot', {format:'png'});
    writeFileSync(capture, Buffer.from(data,'base64'));
  } else {
    const key = {key:'Enter', code:'Enter', windowsVirtualKeyCode:13, nativeVirtualKeyCode:13};
    await call('Emulation.setFocusEmulationEnabled', {enabled:true});
    await call('Input.dispatchKeyEvent', {...key, type:'keyDown', text:'\r'});
    await call('Input.dispatchKeyEvent', {...key, type:'keyUp'});
  }
} finally {
  ws.close();
}
