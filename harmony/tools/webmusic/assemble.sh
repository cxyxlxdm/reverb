#!/bin/bash
# 单独组装本机调试 HAP。所有注入只在临时镜像内进行，不改变商店工程或签名配置。
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/harmony"
ln -s "$root/../shared" "$work/shared"
rsync -a --exclude=.hvigor --exclude=.cxx --exclude=.idea --exclude=.asr-cache \
  --exclude=build --exclude=dist --exclude=/store --exclude=signature --exclude=shelved \
  --exclude=/tools --exclude=.test ./ "$work/harmony/"
ln -s "$root/signature" "$work/harmony/signature"
cd "$work/harmony"
cp "$root/tools/webmusic/WebMusic.ets" entry/src/main/ets/view/
cp "$root/../shared/webplayer/reverb-player.js" entry/src/main/resources/rawfile/
python3 - <<'PY'
from pathlib import Path
e=Path('entry/src/main/ets')
p=e/'view/MusicLibrary.ets'
s="import { WebMusic } from './WebMusic';\n"+p.read_text()
s=s.replace('export struct MusicLibrary {','export struct MusicLibrary {\n  @State webOpen: boolean = false;')
s=s.replace("  build() {\n    Column({ space: 10 }) {", """  build() {
    Column({ space: 10 }) {
      if (this.webOpen) {
        WebMusic({ scheme: this.scheme, player: this.player, close: () => { this.webOpen = false; } })
      } else {
      Button('网易云音乐 · 网页').onClick(() => { this.webOpen = true; })
""",1)
s=s.replace('    }.padding({ left: 16, right: 16 }).width(\'100%\').layoutWeight(1)',"      }\n    }.padding({ left: 16, right: 16 }).width('100%').layoutWeight(1)",1)
p.write_text(s)
p=e/'playback/AvSessionBridge.ets'
s=p.read_text()
for action,cmd in [('play','play'),('pause','pause'),('playPrevious','prev'),('playNext','next'),('seek','seek')]:
 pos=s.index("        Log.d('AVSession',",s.index("s.on('"+action+"'"))
 s=s[:pos]+"        if (this.widget) { this.widget('"+cmd+"', "+("t" if action=='seek' else '0')+"); return; }\n"+s[pos:]
s=s.replace('  async sync(player: PlayerController): Promise<void> {',"""  private widget: ((action: string, ms: number) => void) | null = null;
  private widgetTitle: string = '';
  private widgetDuration: number = -1;

  async widgetState(title: string, pos: number, duration: number, playing: boolean,
    command: (action: string, ms: number) => void): Promise<void> {
    const session = this.session;
    if (!session) return;
    this.widget = command;
    if (playing) this.setBackgroundWanted(true);
    if (title !== this.widgetTitle || duration !== this.widgetDuration) {
      this.metadataGeneration++;
      this.lastMetadataSig = '';
      await session.setAVMetadata({ assetId: 'web:' + title, title: title, artist: '网易云音乐', duration: duration });
      if (this.widget !== command) return;
      this.widgetTitle = title;
      this.widgetDuration = duration;
    }
    await session.setAVPlaybackState({
      state: playing ? avSession.PlaybackState.PLAYBACK_STATE_PLAY : avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
      position: { elapsedTime: pos, updateTime: Date.now() }, speed: 1
    });
    if (!playing && this.widget === command) this.setBackgroundWanted(false);
  }

  leaveWidget(player: PlayerController): void {
    this.widget = null;
    this.widgetTitle = '';
    this.widgetDuration = -1;
    this.lastStateSig = '';
    this.lastMetadataSig = '';
    this.setBackgroundWanted(false);
    if (player.current) {
      this.sync(player);
    } else if (this.session) {
      this.session.setAVPlaybackState({ state: avSession.PlaybackState.PLAYBACK_STATE_STOP }).catch(() => {});
    }
  }

  async sync(player: PlayerController): Promise<void> {
    if (this.widget) return;""")
p.write_text(s)
PY
export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-/Applications/DevEco-Studio.app/Contents/sdk}"
if [ -x "$HOME/Library/OpenHarmony/node-v22.14.0/bin/node" ]; then
  export NODE_HOME="$HOME/Library/OpenHarmony/node-v22.14.0"
  export PATH="$NODE_HOME/bin:$PATH"
fi
HV="${HVIGORW:-/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw}"
"$HV" assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
hap=entry/build/default/outputs/default/entry-default-signed.hap
unzip -p "$hap" ets/modules.abc >"$work/modules"
LC_ALL=C grep -aF 'music.163.com/m/outchain/player' "$work/modules" >/dev/null
unzip -p "$hap" resources/rawfile/reverb-player.js | cmp - "$root/../shared/webplayer/reverb-player.js"
mkdir -p "$root/dist"
cp "$hap" "$root/dist/reverb-webmusic-debug.hap"
