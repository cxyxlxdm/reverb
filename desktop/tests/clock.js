// Only injected into the temporary test unpack. Nodes receive no external
// address, account data or system media paths from the test catalog.
function pcmOutput() {
  let processId,child,lines,queue=Promise.resolve(),failure='';
  async function read() {
    const {value,done}=await lines.next();
    if (done || value.startsWith('error-')) {
      failure=value||'exit';
      throw Error(failure);
    }
    return value;
  }
  async function handle({id,cmd,source,value,provider}) {
    if (cmd==='open') {
      if (provider==='guide' && source==='guide') source=require('node:path').join(__dirname,'guide.m4a');
      else if (provider==='local' && files[source]?.startsWith('file:')) source=require('node:url').fileURLToPath(files[source]);
      else if (!/^http:\/\/127\.0\.0\.1:\d+\/(guide[12]\.m4a|audio\.wav)$/.test(source)) throw Error('source');
      child?.stdin.end();
      processId=id;
      child=require('node:child_process').spawn(process.env.REVERB_PCM_TEST,[source],{windowsHide:true});
      child.stdin.on('error',()=>{failure='pipe';});
      lines=require('node:readline').createInterface({input:child.stdout})[Symbol.asyncIterator]();
      return read();
    }
    if (!child || id!==processId) throw Error('stale');
    if (cmd==='stop') {
      child.stdin.end();
      child=null;
      return 'ok';
    }
    child.stdin.write(cmd+' '+(value||0)+'\n');
    return read();
  }
  return {send(req) {
    const result=queue.then(()=>handle(req));
    queue=result.catch(()=>{});
    return result;
  },error:()=>failure};
}

// Separate from the sample sink. Only the isolated Windows audio job
// provides this executable. Measure the system render endpoint after mixing.
async function endpointMeter(){
  const meter=require('node:child_process').spawn(process.env.REVERB_METER,[],{windowsHide:true});
  const lines=require('node:readline').createInterface({input:meter.stdout})[Symbol.asyncIterator]();
  async function read(){
    const result=await lines.next();
    if(result.done)throw Error();
    return result.value;
  }
  async function sample(ms=0){
    let peak=0;
    const end=Date.now()+ms;
    do {
      meter.stdin.write('peak\n');
      const value=Number(await read());
      if(!Number.isFinite(value)||value<0||value>1)throw Error();
      peak=Math.max(peak,value);
      if (ms) await new Promise(r=>setTimeout(r,18));
    } while(Date.now()<end);
    return peak;
  }
  if(await read()!=='ready')throw Error('endpoint');
  return {sample,close:()=>meter.stdin.end()};
}
