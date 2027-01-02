// Local display helper only. Use the same browser challenge as the desktop app.
// Bilibili requests, account storage and the restart check run inside Ubuntu.
'use strict';
if (process.env.CI || process.stdout.isTTY || process.stdin.isTTY) process.exit(2);
const {spawn} = require('node:child_process');
const {createInterface} = require('node:readline');
const source = require('node:fs').readFileSync(__dirname + '/../model/sms.js','utf8');
const verifySlider = new Function('require','locale','t',source + '\nreturn verifySlider;')(
  require,0,key=>({smsSlide:'请手动完成验证',smsReturn:'请返回余音输入验证码',smsFailure:'验证失败，请返回余音'})[key]);
const guest = spawn('/usr/bin/ssh',['-T','-F',process.env.LIMA_HOME+'/rv/ssh.config',
  '-o','BatchMode=yes','lima-rv','cd /tmp && timeout 540 bash desktop/tests/linux-account.sh bilibili sms'],
  {stdio:['pipe','pipe','ignore']});
const abort = new AbortController();
function close(){
  abort.abort();
  guest.stdin.end();
}
process.stdin.on('end',close);
process.on('SIGTERM',close);
guest.stdin.on('error',close);
guest.on('close',code=>process.exit(code || 0));
const status = new Set(['ready','sent','account-ok','restored','played','persistent','play-error',
  'restore-error','unverified','wrong-code','expired','network-error','storage-error','no-session',
  'rejected','too-frequent','verify-failed','clear-error','cancelled']);
let waiting;
createInterface({input:process.stdin}).on('line',line=>{
  if (!waiting || !waiting.test(line)) return close();
  waiting=null;
  guest.stdin.write(line+'\n');
});
createInterface({input:guest.stdout}).on('line',async line=>{
  if (line.startsWith('{')){
    const proof=await verifySlider(JSON.parse(line),async url=>{
      process.stdout.write(url+'\n');
      return 'ok';
    },abort.signal);
    if (!abort.signal.aborted) guest.stdin.write(JSON.stringify(proof)+'\n');
    return;
  }
  if (!status.has(line) && !/^rejected:-?\d{1,10}(?::(limit|slider))?$/.test(line)) return close();
  if (line==='ready') waiting=/^1[3-9][0-9]{9}$/;
  if (line==='sent'||line==='wrong-code') waiting=/^[0-9]{6}$/;
  process.stdout.write(line+'\n');
});
