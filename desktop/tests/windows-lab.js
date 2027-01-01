// Injected only into a private copy by windows-lab.ps1. No QR, response
// bodies, usernames, IDs or tokens are written to the test report.
(async()=>{
  const env=process.env;
  const fs=require('node:fs'), path=require('node:path');
  const sleep=ms=>new Promise(r=>setTimeout(r,ms));
  const stage='audio';
  let meter, lines;
  const report=text=>fs.appendFileSync(path.join(env.REVERB_TEST_PROFILE,'checks.txt'),text+'\n');
  async function read(){
    const result=await lines.next();
    if(result.done)throw Error();
    return result.value;
  }
  async function sample(ms){
    let peak=0;
    const end=Date.now()+ms;
    while(Date.now()<end) {
      meter.stdin.write('peak\n');
      const value=Number(await read());
      if(!Number.isFinite(value)||value<0||value>1)throw Error();
      peak=Math.max(peak,value);
      await sleep(18);
    }
    return peak;
  }
  async function audioCheck(){
    meter=require('node:child_process').spawn(env.REVERB_METER,[],{windowsHide:true});
    lines=require('node:readline').createInterface({input:meter.stdout})[Symbol.asyncIterator]();
    if(await read()!=='ready')throw Error();
    const native=(cmd,fields={})=>call('playback',JSON.stringify({cmd,id:901,...fields}));
    const status=async()=>JSON.parse(await native('status'));
    await native('open',{source:'guide',provider:'guide',volume:0.3});
    let s=await status();
    for(let i=0;i<100 && s.phase==='loading';i++){await sleep(100);s=await status();}
    if(s.phase!=='paused' || !(s.duration>6))throw Error();
    await sleep(400);
    const baseline=await sample(550);
    await native('play');
    const playing=await sample(2700);
    const first=await status();
    await native('pause');
    await sleep(700);
    const paused=await sample(550);
    const second=await status();
    await native('play');
    const resumed=await sample(2200);
    const last=await status();
    await native('stop');
    report('endpoint peaks '+[baseline,playing,paused,resumed].map(v=>v.toFixed(5)).join(' '));
    report('media positions '+[first,second,last].map(x=>x.position.toFixed(2)).join(' '));
    if(first.phase!=='playing'||second.phase!=='paused'||last.phase!=='playing'||
       first.position<1||Math.abs(second.position-first.position)>.35||last.position-second.position<1||
       Math.min(playing,resumed)<=Math.max(.001,4*baseline,4*paused))throw Error();
  }
  try{
    while(!$('.tile'))await sleep(100);
    await audioCheck();
    report(stage+' passed');
  }catch{
    report(stage+' failed');
  }finally{
    meter?.stdin.end();
    await call('quit').catch(()=>{});
  }
})();
