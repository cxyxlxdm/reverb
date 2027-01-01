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
      if (provider==='local' && files[source]?.startsWith('file:')) source=require('node:url').fileURLToPath(files[source]);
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
