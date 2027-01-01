// Only injected into a temporary test unpack on Windows machines with no
// render endpoint. The decoder probe runs separately. This tests the controller
// against a monotonic clock and cannot establish audible playback.
function testClock(){
  let position=0,playing=false,tick=0,rate=1,duration=0;
  return request=>{
    const now=performance.now();
    if(playing)position+=(now-tick)*rate/1000;
    tick=now;
    switch(request.cmd){
      case 'open':duration=request.provider==='guide'?32:25;position=0;rate=1;playing=false;break;
      case 'play':playing=true;break;
      case 'pause':case 'stop':playing=false;break;
      case 'rate':rate=request.value;break;
      case 'seek':position=request.value;break;
      case 'status':return JSON.stringify({duration,position,phase:position>=duration?'ended':playing?'playing':'paused'});
    }
    return 'ok';
  };
}
