import media from '@ohos.multimedia.media';
import fs from '@ohos.file.fs';
import { Scheme } from '../theme/Theme';
import { PlayerController } from '../playback/PlayerController';
import { replayWindow, toggleReplay } from '../playback/ReplayPlan';
import { EpisodeNote, NoteStore } from '../store/NoteStore';
import { SettingsStore } from '../store/SettingsStore';
import { isMusic } from '../net/Audius';
import { blockedByCellular } from '../util/CellularGate';
import { L } from '../util/L';
import { formatTime } from './Components';

@Component
export struct NoteReplayEntry {
  @Prop scheme: Scheme;
  @ObjectLink player: PlayerController;
  @ObjectLink notes: NoteStore;
  @ObjectLink settings: SettingsStore;
  @State open: boolean = false;

  @Builder
  panel() {
    ReplayPanel({ scheme: this.scheme, player: this.player, notes: this.notes, settings: this.settings,
      close: () => { this.open = false; } })
  }

  build() {
    Text(L.s('replay_notes')).fontColor(this.scheme.primary).padding(16)
      .onClick(() => { this.open = true; })
      .bindSheet($$this.open, this.panel(), { height: SheetSize.LARGE, backgroundColor: this.scheme.surface })
  }
}

@Component
struct ReplayPanel {
  @Prop scheme: Scheme;
  @ObjectLink player: PlayerController;
  @ObjectLink notes: NoteStore;
  @ObjectLink settings: SettingsStore;
  close: () => void = () => {};
  @State ids: string[] = [];
  @State local: boolean = true;
  @State blocked: boolean = true;
  @State list: EpisodeNote[] = [];
  @State index: number = 0;
  @State replayPosition: number = 0;
  @State whole: boolean = false;
  @State paused: boolean = false;
  @State failed: boolean = false;
  private paths: Map<string, string> = new Map();
  private audio: media.AVPlayer | null = null;
  private file: fs.File | null = null;
  private generation: number = 0;
  private resume: boolean = false;
  private original: string = '';
  private ready: boolean = false;
  private timer: number = -1;
  private lastUpdate: number = 0;

  aboutToAppear(): void {
    for (const note of this.notes.notes) {
      const e = note.episode;
      if (this.paths.has(e.id)) continue;
      const path = this.player.localFileProvider?.(e) ?? '';
      try {
        if (path.length > 0 && fs.statSync(path).size > 0) this.paths.set(e.id, path);
      } catch (_) {}
    }
  }

  aboutToDisappear(): void { this.releaseAudio(); }

  private source(n: EpisodeNote): string {
    const ep = n.episode;
    if (isMusic(ep) || ep.isLive || !replayWindow(n.positionMs, ep.durationSec)) return '';
    const path = this.paths.get(ep.id);
    if (path) return path;
    if (this.local || this.blocked || !/^https?:\/\/[^/]+/i.test(ep.audioUrl)) return '';
    return ep.audioUrl;
  }

  private selected(): EpisodeNote[] {
    const result: EpisodeNote[] = [];
    for (const id of this.ids) {
      const note = this.notes.notes.find((n: EpisodeNote) => n.noteId === id);
      if (note && this.source(note).length > 0) result.push(note);
    }
    return result;
  }

  private async begin(): Promise<void> {
    const notes = this.selected();
    if (notes.length === 0 || this.list.length > 0) return;
    this.list = notes;
    this.failed = notes.length < this.ids.length;
    this.resume = this.player.isPlaying;
    this.original = this.player.current?.id ?? '';
    const token = this.generation;
    if (this.resume) await this.player.pauseForHandoff();
    if (token !== this.generation) return;
    if (this.player.isPlaying) { this.close(); return; }
    this.load();
  }

  private releaseAudio(): void {
    this.generation++;
    if (this.timer >= 0) clearInterval(this.timer);
    this.timer = -1;
    this.ready = false;
    const audio = this.audio;
    const file = this.file;
    this.audio = null;
    this.file = null;
    if (audio !== null) {
      audio.release().catch(() => {}).finally(() => {
        if (file !== null) { try { fs.closeSync(file); } catch (_) {} }
      });
    }
  }

  private finish(): void {
    this.releaseAudio();
    if (this.resume && !this.player.isPlaying && this.original === this.player.current?.id) {
      this.player.resumePlayback();
    }
    this.close();
  }

  private next(error: boolean, token: number): void {
    if (token !== this.generation) return;
    this.releaseAudio();
    if (error) this.failed = true;
    this.index++;
    if (this.index < this.list.length) this.load();
  }

  private async load(): Promise<void> {
    const token = ++this.generation;
    const note = this.list[this.index];
    const window = replayWindow(note.positionMs, note.episode.durationSec);
    const path = this.source(note);
    this.paused = false;
    this.whole = false;
    this.lastUpdate = Date.now();
    if (!window || path.length === 0) { this.next(true, token); return; }
    this.replayPosition = window.start;
    try {
      const p = await media.createAVPlayer();
      if (token !== this.generation) { await p.release(); return; }
      this.audio = p;
      const fail = (): void => this.next(true, token);
      this.timer = setInterval(() => {
        if (token !== this.generation) return;
        if (this.player.isPlaying || this.original !== (this.player.current?.id ?? '')) {
          this.releaseAudio();
          this.close();
        } else if (!this.paused && Date.now() - this.lastUpdate > 20000) fail();
      }, 250);
      p.on('error', fail);
      p.on('stateChange', (state: string) => {
        if (token !== this.generation) return;
        if (state === 'initialized') p.prepare().catch(fail);
        if (state === 'prepared') {
          try { p.seek(window.start, media.SeekMode.SEEK_CLOSEST); } catch (_) { fail(); }
        }
        if (state === 'completed') this.next(false, token);
      });
      p.on('seekDone', () => {
        if (token !== this.generation) return;
        this.ready = true;
        if (!this.paused) p.play().catch(fail);
      });
      p.on('timeUpdate', (ms: number) => {
        if (token !== this.generation || !this.ready) return;
        this.replayPosition = ms;
        this.lastUpdate = Date.now();
        if (!this.whole && ms >= window.end) this.next(false, token);
      });
      if (path.startsWith('/')) {
        const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
        this.file = file;
        p.fdSrc = { fd: file.fd };
      } else {
        if (await blockedByCellular(this.settings, 'Replay')) { fail(); return; }
        if (token !== this.generation) return;
        const auth = this.player.authHeaderProvider?.(path);
        if (auth) await p.setMediaSource(media.createMediaSourceWithUrl(path, { 'Authorization': auth }));
        else p.url = path;
      }
    } catch (_) { this.next(true, token); }
  }

  private toggle(): void {
    this.paused = !this.paused;
    this.lastUpdate = Date.now();
    const token = this.generation;
    const p = this.audio;
    if (!this.ready || !p) return;
    if (this.paused) p.pause().catch(() => this.next(true, token));
    else p.play().catch(() => this.next(true, token));
  }

  @Builder
  row(n: EpisodeNote) {
    Row({ space: 10 }) {
      Text(this.ids.includes(n.noteId) ? String(this.ids.indexOf(n.noteId) + 1) : '○')
        .width(28).fontColor(this.scheme.primary)
      Column({ space: 5 }) {
        Text(n.text).maxLines(2).fontColor(this.scheme.onBackground)
        Text(formatTime(n.positionMs) + ' · ' + n.episode.title)
          .fontColor(this.scheme.onSurfaceVariant).fontSize(14).maxLines(1)
        if (!this.paths.has(n.episode.id) || !this.source(n)) {
          Text(L.s(this.source(n) ? 'replay_net' : 'replay_skip')).fontSize(13).fontColor(this.scheme.onSurfaceVariant)
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding({ top: 12, bottom: 12 })
    .onClick(() => { this.ids = toggleReplay(this.ids, n.noteId); })
  }

  build() {
    Column({ space: 14 }) {
      Text(L.s('replay_notes')).fontColor(this.scheme.onBackground).fontSize(20).fontWeight(FontWeight.Bold)
      if (this.list.length === 0) {
        Text(L.s('replay_hint')).fontColor(this.scheme.onSurfaceVariant)
        Row() {
          Text(L.s('replay_local')).layoutWeight(1).fontColor(this.scheme.onBackground)
          Toggle({ type: ToggleType.Switch, isOn: this.local }).selectedColor(this.scheme.primary)
            .onChange((value: boolean) => {
              this.local = value;
              this.blocked = true;
              if (!value) blockedByCellular(this.settings, 'Replay').then((b: boolean) => { this.blocked = b; });
            })
        }
        List() {
          ForEach(this.notes.notes, (n: EpisodeNote) => {
            ListItem() { this.row(n) }
          }, (n: EpisodeNote) => n.noteId)
        }.scrollBar(BarState.Off).layoutWeight(1)
        Button(L.s('replay_start')).backgroundColor(this.scheme.primary).fontColor(this.scheme.onPrimary)
          .enabled(!this.player.loading && this.selected().length > 0).onClick(() => { this.begin(); })
      } else {
        if (this.index < this.list.length) {
          Text(String(this.index + 1) + ' / ' + this.list.length + ' · ' + formatTime(this.replayPosition))
            .fontColor(this.scheme.onSurfaceVariant)
          Text(this.list[this.index].episode.title).fontColor(this.scheme.onBackground).maxLines(2)
          Text(this.list[this.index].text).fontColor(this.scheme.onBackground).maxLines(3)
          Row({ space: 12 }) {
            Button(L.s(this.paused ? 'replay_play' : 'replay_pause')).onClick(() => this.toggle())
            Button(L.s('replay_next')).onClick(() => this.next(false, this.generation))
          }
          if (!this.whole) {
            Button(L.s('replay_whole')).onClick(() => { this.whole = true; })
          }
        } else {
          Text(L.s('replay_done')).fontColor(this.scheme.onBackground)
        }
        if (this.failed) { Text(L.s('replay_failed')).fontColor(this.scheme.onSurfaceVariant) }
        Text(L.s('replay_saved')).fontColor(this.scheme.onSurfaceVariant)
        Button(L.s(this.player.current ? 'replay_return' : 'replay_end'))
          .backgroundColor(this.scheme.primary).fontColor(this.scheme.onPrimary).onClick(() => this.finish())
      }
    }.padding({ top: 32, bottom: 32, left: 20, right: 20 }).width('100%').height('100%')
  }
}
