// 个人调试构建专用。此目录不在 entry 源集内。
import webview from '@ohos.web.webview';
import util from '@ohos.util';
import { PlayerController } from '../playback/PlayerController';
import { AvSessionBridge } from '../playback/AvSessionBridge';
import { Scheme } from '../theme/Theme';
import { L } from '../util/L';

interface WidgetState {
  ready: boolean;
  title: string;
  position: number;
  duration: number;
  playing: boolean;
  done: boolean;
  stalled: boolean;
}

@Component
export struct WebMusic {
  @Prop scheme: Scheme;
  @ObjectLink player: PlayerController;
  close: () => void = () => {};
  @State text: string = '';
  @State title: string = '';
  @State entries: string[] = [];
  @State current: number = -1;
  @State failed: boolean = false;
  @State stalled: boolean = false;
  @State playing: boolean = false;
  @State duration: number = 0;
  @State pos: number = 0;
  @State expand: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();
  private timer: number = -1;
  private serial: number = 0;
  private autoplay: boolean = false;
  private busy: boolean = false;
  private watchdog: number = -1;
  private starting: boolean = false;
  private active: boolean = false;

  private parse(): void {
    const urls: string[] = [];
    if (this.text.length <= 8192) {
      this.text.split(/[\s：]+/).forEach((token: string) => {
        const m = /^https?:\/\/(?:y\.)?music\.163\.com\/(?:#\/|m\/)?(song|playlist)\?([^\s#]+)$/.exec(token);
        if (!m) return;
        const ids = m[2].split('&').filter((part: string) => part.startsWith('id='));
        if (ids.length !== 1 || !/^id=[1-9][0-9]{0,18}$/.test(ids[0])) return;
        const id = ids[0].substring(3);
        const song = m[1] === 'song';
        const url = 'https://music.163.com/m/outchain/player?type=' + (song ? '2' : '0') +
          '&id=' + id + '&auto=0&height=' + (song ? '66' : '380');
        if (!urls.includes(url)) urls.push(url);
      });
    }
    this.failed = urls.length === 0;
    if (this.failed) return;
    this.entries = urls;
    this.text = '';
    this.open(0, false);
  }

  private reset(): void {
    this.serial++;
    clearTimeout(this.watchdog);
    this.starting = false;
    clearInterval(this.timer);
    this.timer = -1;
    this.title = '';
    this.duration = 0;
    this.pos = 0;
    this.playing = false;
    this.stalled = false;
    this.busy = false;
    this.expand = false;
  }

  aboutToDisappear(): void {
    this.reset();
    if (this.active) AvSessionBridge.get().leaveWidget(this.player);
    this.active = false;
  }

  private open(index: number, auto: boolean): void {
    if (index < 0 || index >= this.entries.length) return;
    this.player.pausePlayback();
    this.reset();
    this.failed = false;
    this.autoplay = auto;
    if (auto) this.waitForPlayback();
    const reload = this.current >= 0;
    this.current = index;
    if (reload) this.controller.loadUrl(this.entries[index]);
  }

  private isList(): boolean {
    return this.current >= 0 && this.entries[this.current].includes('type=0');
  }

  // 切歌时的短暂停顿不是用户暂停。失败或加载超时时归还后台任务。
  private waitForPlayback(): void {
    this.starting = true;
    clearTimeout(this.watchdog);
    this.watchdog = setTimeout(() => {
      this.starting = false;
      if (!this.playing) {
        this.failed = true;
        if (this.active) AvSessionBridge.get().leaveWidget(this.player);
        this.active = false;
      }
    }, 15000);
  }

  private command(action: string, ms: number = 0): void {
    if (this.current < 0) return;
    if (!this.isList() && (action === 'prev' || action === 'next')) {
      this.open(this.current + (action === 'next' ? 1 : -1), true);
      return;
    }
    if (!['prev','next','play','pause','seek'].includes(action)) return;
    if (action === 'play') this.waitForPlayback();
    if (action === 'pause') {
      this.autoplay = false;
      this.starting = false;
      clearTimeout(this.watchdog);
    }
    this.controller.runJavaScript("window.reverbPlayer?.('" + action + "'," + ms / 1000 + ")")
      .catch(() => { this.failed = true; });
  }

  private async attach(url: string): Promise<void> {
    if (url !== this.entries[this.current]) return;
    const serial = this.serial;
    try {
      const data = this.getUIContext().getHostContext()!.resourceManager.getRawFileContentSync('reverb-player.js');
      await this.controller.runJavaScript(new util.TextDecoder('utf-8').decodeToString(data));
      if (serial !== this.serial) return;
      clearInterval(this.timer);
      this.timer = setInterval(() => { this.tick(serial); }, 450);
    } catch (_) {
      if (serial === this.serial) this.failed = true;
    }
  }

  private async tick(serial: number): Promise<void> {
    if (this.busy || serial !== this.serial) return;
    this.busy = true;
    try {
      const raw = await this.controller.runJavaScript('window.reverbPlayer?.()');
      if (serial !== this.serial || !raw || raw === 'null' || raw === 'undefined') return;
      const value = JSON.parse(raw) as WidgetState;
      if (!value.ready) return;
      this.title = value.title.substring(0, 180);
      this.duration = Math.floor(value.duration * 1000);
      this.pos = Math.floor(value.position * 1000);
      this.playing = value.playing;
      this.stalled = value.stalled;
      if (this.autoplay) {
        this.autoplay = false;
        this.command('play');
      } else if (value.done && !this.isList() && this.current + 1 < this.entries.length) {
        this.command('next');
        return;
      }
      if (this.playing) {
        this.starting = false;
        clearTimeout(this.watchdog);
        this.failed = false;
      }
      if (this.starting) return;
      if (this.playing || this.active) {
        this.active = true;
        await AvSessionBridge.get().widgetState(this.title, this.pos, this.duration, this.playing,
          (action: string, ms: number) => { this.command(action, ms); });
      }
    } catch (_) {
      if (serial === this.serial) this.failed = true;
    } finally {
      if (serial === this.serial) this.busy = false;
    }
  }

  build() {
    Column({ space: 12 }) {
      Row() {
        Text('网易云音乐 · 网页').fontColor(this.scheme.onSurface).fontSize(18).layoutWeight(1)
        Button(L.s('action_back')).onClick(() => this.close())
      }.width('100%')
      if (this.current < 0) {
        Text('打开后连接网易云音乐，网站可获取曲目编号、IP 和设备信息，并可能使用 Cookie。仅在本次页面中播放。')
          .fontColor(this.scheme.onSurfaceVariant)
        TextArea({ text: this.text, placeholder: '粘贴单曲或歌单完整链接，多个链接以空格分隔' })
          .onChange((value: string) => { this.text = value; })
        Button('打开网页播放器').onClick(() => this.parse())
      } else {
        Web({ src: this.entries[this.current], controller: this.controller })
          .width('100%').height(this.isList() ? 200 : (this.expand || !this.title ? 96 : 1))
          .mediaPlayGestureAccess(false).domStorageAccess(true).fileAccess(false)
          .onLoadIntercept((event) => {
            if (!event) return true;
            const url = event.data.getRequestUrl();
            return !url.startsWith('https://') || (event.data.isMainFrame() && url !== this.entries[this.current]);
          })
          .onPageEnd((event) => { if (event) this.attach(event.url); })
        if (this.title) {
          Text(this.title).fontColor(this.scheme.onSurface).fontSize(20).maxLines(2)
            .onClick(() => { this.expand = !this.expand; })
          if (this.duration > 0) {
            Slider({ value: this.pos, min: 0, max: this.duration })
              .onChange((v: number, mode: SliderChangeMode) => {
                if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.command('seek', Math.floor(v));
              })
          }
          Row({ space: 14 }) {
            Button('⏮').enabled(this.isList() || this.current > 0).onClick(() => this.command('prev'))
            Button(this.playing ? 'Ⅱ' : '▶').onClick(() => this.command(this.playing ? 'pause' : 'play'))
            Button('⏭').enabled(this.isList() || this.current < this.entries.length - 1).onClick(() => this.command('next'))
          }
        }
        List() {
          ForEach(this.entries, (url: string, index: number) => {
            ListItem() {
              Text((url.includes('type=0') ? '歌单 ' : '单曲 ') + url.split('&id=')[1].split('&')[0])
                .fontColor(index === this.current ? this.scheme.primary : this.scheme.onSurface)
                .padding(12).onClick(() => this.open(index, false))
            }
          }, (url: string) => url)
        }.layoutWeight(1).width('100%')
      }
      if (this.stalled) { Text('网页未开始播放，请重试或选择其他曲目。').fontColor(this.scheme.onSurfaceVariant) }
      else if (this.failed) { Text(L.s('load_failed')).fontColor(this.scheme.onSurfaceVariant) }
    }.width('100%').layoutWeight(1)
  }
}
