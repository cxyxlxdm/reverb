'use strict';

const desktopTag='desktop-v0.7.0-preview.1';
function nextRelease(releases,asset) {
  function version(tag) {
    const match=/^desktop-v(\d{1,6})\.(\d{1,6})\.(\d{1,6})(?:-preview\.(\d{1,6}))?$/.exec(tag);
    return match && match.slice(1).map(n=>Number(n??Infinity));
  }
  let best=version(desktopTag),tag;
  for (const release of releases) {
    const v=version(release.tag_name);
    if (!v || release.draft || !release.assets?.some(a=>a.name===asset && a.state==='uploaded')) continue;
    const i=v.findIndex((value,i)=>value!==best[i]);
    if (i>=0 && v[i]>best[i]) {best=v;tag=release.tag_name;}
  }
  return tag;
}
let checking=false;
async function checkDesktop(manual) {
  if (checking || !state.consent) return;
  checking=true;
  const owner=state;
  try {
    const asset=await call('asset');
    if (state!==owner || (!manual && !state.prefs.autoCheck)) return;
    // Record the attempt even when GitHub is offline. Manual retries remain available.
    state.prefs.lastCheck=Date.now();
    await save();
    if (state!==owner || (!manual && !state.prefs.autoCheck)) return;
    const releases=await fetchData('https://api.github.com/repos/cxyxlxdm/reverb/releases?per_page=100');
    const tag=nextRelease(releases,asset);
    if (owner!==state || (!manual && !state.prefs.autoCheck)) return;
    if (!tag) {if (manual) notice('upToDate');return;}
    if (!manual && state.prefs.ignored===tag) return;
    if (sheet.open || owner!==state) return notice('newDesktop',' · '+tag);
    modal('newDesktop',node('strong',tag),node('p',asset),
      row(command('later',()=>{state.prefs.ignored=tag;save();sheet.close();}),
        command('browser',()=>{sheet.close();browser('https://github.com/cxyxlxdm/reverb/releases/tag/'+tag);},'primary')));
  } catch {if (manual) notice('network');}
  finally {checking=false;}
}
function due(last,interval) {
  return !Number.isFinite(last) || Date.now()-last>=interval || last>Date.now();
}
function periodic() {
  const p=state.prefs;
  if (!state.consent || sheet.open || privacy.open) return;
  if (p.autoCheck && due(p.lastCheck,86400000)) checkDesktop(false);
  if (p.autoRefresh && !busy && state.feeds.length && due(p.lastFetch,3600000)) {
    p.lastFetch=Date.now();
    refreshFeeds(state.feeds.map(f=>f.source),true);
  }
}
