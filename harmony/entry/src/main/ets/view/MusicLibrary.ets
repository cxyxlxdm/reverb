import { picker } from '@kit.CoreFileKit';
import fs from '@ohos.file.fs';
import type common from '@ohos.app.ability.common';
import { LocalMusic, MusicLine } from '../store/LocalMusic';
import { JsonFile } from '../store/JsonFile';
import { PlayerController } from '../playback/PlayerController';
import { PlaybackClock } from '../playback/PlaybackClock';
import { Scheme } from '../theme/Theme';
import { L } from '../util/L';
import { PlayModeButton } from './Components';
import { SeekBar } from './SeekBar';
import { Sym } from './Widgets';

const LISTS: string = 'music_lists.json';

@Component
export struct MusicLibrary {
  @Prop scheme: Scheme;
  @Prop bottomPad: number;
  @ObjectLink player: PlayerController;
  @State names: string[] = [];
  @State lists: string[] = [];
  @State tags: Record<string, string[]> = {};
  @State query: string = '';
  @State filter: string = '';
  @State menu: string = '';
  @State draft: string = '';
  @State removing: string = '';
  @State busy: boolean = false;
  @State failed: boolean = false;

  aboutToAppear(): void {
    this.tags = (JsonFile.readObject(LISTS) ?? {}) as Record<string, string[]>;
    this.names = LocalMusic.scan();
    this.refresh();
  }

  private refresh(): void {
    const keys = new Set<string>();
    this.names.forEach((name: string) => {
      this.members(name).forEach((tag: string) => { if (tag !== '*') keys.add(tag); });
    });
    this.lists = Array.from(keys).sort();
    if (this.filter !== '*' && !keys.has(this.filter)) this.filter = '';
  }

  private members(name: string): string[] { return this.tags[name] ?? []; }

  private toggle(name: string, key: string): void {
    const old = this.members(name);
    this.tags[name] = old.includes(key) ? old.filter((k: string) => k !== key) : old.concat([key]);
    JsonFile.writeJson(LISTS, this.tags);
    this.refresh();
    this.menu = '';
  }

  private visible(): string[] {
    return this.names.filter((name: string) => name.toLowerCase().includes(this.query.toLowerCase()) &&
      (this.filter === '' || this.members(name).includes(this.filter)));
  }

  private remove(): void {
    const name = this.removing;
    this.removing = '';
    this.menu = '';
    try {
      fs.unlinkSync(LocalMusic.dir() + '/' + name);
      this.player.forgetMusic(name);
      this.names = this.names.filter((n: string) => n !== name);
      const remaining: Record<string, string[]> = {};
      this.names.forEach((n: string) => { remaining[n] = this.members(n); });
      this.tags = remaining;
      JsonFile.writeJson(LISTS, remaining);
      this.refresh();
      const lyric = LocalMusic.lyrics(name);
      const path = LocalMusic.dir() + '/' + lyric;
      if (!this.names.some((n: string) => LocalMusic.lyrics(n) === lyric) && fs.accessSync(path)) fs.unlinkSync(path);
    } catch (_) { this.failed = true; }
  }

  private async pick(): Promise<void> {
    this.busy = true;
    this.failed = false;
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const uris = await new picker.DocumentViewPicker(ctx).select({ maxSelectNumber: 100 });
      for (const uri of uris) {
        if (!(await LocalMusic.copy(uri))) this.failed = true;
      }
      this.names = LocalMusic.scan();
      this.refresh();
    } catch (_) { this.failed = true; }
    finally { this.busy = false; }
  }

  @Builder
  chip(key: string, title: string) {
    Text(title).fontSize(15).fontColor(this.filter === key ? this.scheme.primary : this.scheme.onSurfaceVariant)
      .padding(10).onClick(() => { this.filter = key; this.menu = ''; })
  }

  @Builder
  song(name: string) {
    Row({ space: 14 }) {
      Column({ space: 4 }) {
        Text(LocalMusic.episode(name).title).fontColor(this.scheme.onBackground).maxLines(1)
        Text(LocalMusic.episode(name).podcastTitle).fontColor(this.scheme.onSurfaceVariant).fontSize(13).maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).onClick(() => {
        const visible = this.visible();
        this.player.playQueue(visible.map((n: string) => LocalMusic.episode(n)), visible.indexOf(name), 'music');
      })
      SymbolGlyph(this.members(name).includes('*') ? Sym.favorite : Sym.favoriteOff)
        .fontColor([this.scheme.primary]).fontSize(22).onClick(() => { this.toggle(name, '*'); })
      Text('•••').fontColor(this.scheme.onBackground).padding(10)
        .onClick(() => { this.menu = this.menu === name ? '' : name; this.draft = ''; this.removing = ''; })
    }.width('100%').padding({ top: 10, bottom: 10 })
    if (this.menu === name) {
      if (this.removing === name) {
        Text(L.s('lib_music_confirm')).fontColor(this.scheme.onBackground)
        Row({ space: 12 }) {
          Button(L.s('lib_music_cancel')).onClick(() => { this.removing = ''; })
          Button(L.s('lib_music_remove')).onClick(() => { this.remove(); })
        }
      } else {
        ForEach(this.lists, (key: string) => {
          Text((this.members(name).includes(key) ? '✓ ' : '') + key).fontColor(this.scheme.primary)
            .padding(10).onClick(() => { this.toggle(name, key); })
        }, (key: string) => key)
        Row() {
          TextInput({ text: this.draft, placeholder: L.s('lib_music_new') }).layoutWeight(1).maxLength(80)
            .onChange((s: string) => { this.draft = s; })
          Button(L.s('lib_music_done')).enabled(this.draft.trim().length > 0 && this.draft.trim() !== '*' &&
            !this.lists.includes(this.draft.trim())).onClick(() => { this.toggle(name, this.draft.trim()); })
        }
        Text(L.s('lib_music_remove')).fontColor(this.scheme.onSurfaceVariant).padding(12)
          .onClick(() => { this.removing = name; })
      }
    }
  }

  build() {
    Column({ space: 10 }) {
      Button(L.s('lib_music_add')).enabled(!this.busy).onClick(() => { this.pick(); })
      if (this.failed) { Text(L.s('lib_music_failed')).fontColor(this.scheme.onSurfaceVariant) }
      if (this.names.length === 0) {
        Text(L.s('lib_music_hint')).fontColor(this.scheme.onSurfaceVariant)
      } else {
        TextInput({ text: this.query, placeholder: L.s('lib_music_find') }).onChange((v: string) => { this.query = v; })
        Scroll() {
          Row() {
            this.chip('', L.s('lib_music_all'))
            this.chip('*', L.s('lib_music_liked'))
            ForEach(this.lists, (key: string) => { this.chip(key, key) }, (key: string) => key)
          }
        }.scrollable(ScrollDirection.Horizontal).width('100%')
        if (this.visible().length === 0) { Text(L.s('lib_music_empty')).fontColor(this.scheme.onSurfaceVariant) }
        List() {
          ForEach(this.visible(), (name: string) => {
            ListItem() { Column() { this.song(name) } }
          }, (name: string) => name)
        }.layoutWeight(1).width('100%').contentEndOffset(this.bottomPad + 16)
      }
    }.padding({ left: 16, right: 16 }).width('100%').layoutWeight(1)
  }
}

@Component
export struct MusicNowPlaying {
  @ObjectLink player: PlayerController;
  @Prop scheme: Scheme;
  clock: PlaybackClock = new PlaybackClock();
  onBack: () => void = () => {};
  @State words: string = '';
  private lines: MusicLine[] = [];
  private track: string = '';
  private timer: number = -1;

  aboutToAppear(): void {
    this.timer = setInterval(() => { this.tick(); }, 250);
  }
  aboutToDisappear(): void { clearInterval(this.timer); }

  private tick(): void {
    const ep = this.player.current;
    if (ep === null || !ep.id.startsWith('local-music:')) return;
    if (this.track !== ep.id) {
      this.track = ep.id;
      this.lines = [];
      if (LocalMusic.path(ep) !== null) {
        const path = LocalMusic.dir() + '/' + LocalMusic.lyrics(ep.id.substring(12));
        try { this.lines = LocalMusic.parse(fs.readTextSync(path)); } catch (_) {}
      }
    }
    let value = '';
    for (const line of this.lines) {
      if (line.time > this.clock.positionMs) break;
      value = line.words;
    }
    if (this.words !== value) this.words = value;
  }

  build() {
    Column({ space: 18 }) {
      Row() {
        SymbolGlyph(Sym.down).fontColor([this.scheme.onBackground]).padding(10).onClick(() => { this.onBack(); })
        Blank()
        PlayModeButton({ scheme: this.scheme, player: this.player, tag: 'music' })
      }.width('100%')
      Blank()
      SymbolGlyph(Sym.library).fontSize(70).fontColor([this.scheme.primary])
      Text(this.player.current?.title ?? '').fontSize(24).maxLines(2).fontColor(this.scheme.onBackground)
      Text(this.player.current?.podcastTitle ?? '').fontColor(this.scheme.onSurfaceVariant)
      Text(this.words).maxLines(3).height(80).fontColor(this.scheme.primary)
      SeekBar({ scheme: this.scheme, fontScale: 1, durationMs: this.player.durationMs,
        playing: this.player.isPlaying, clock: this.clock, onSeek: (ms: number) => { this.player.seekTo(ms); } })
      Row({ space: 36 }) {
        Image($r('sys.media.ohos_ic_public_play_last')).width(24).height(24).fillColor(this.scheme.onBackground)
          .accessibilityText(L.s('a11y_prev')).onClick(() => { this.player.previous(); })
        SymbolGlyph(this.player.isPlaying ? Sym.pauseFill : Sym.playFill).fontSize(42)
          .fontColor([this.scheme.onBackground]).onClick(() => { this.player.togglePlayPause(); })
        Image($r('sys.media.ohos_ic_public_play_next')).width(24).height(24).fillColor(this.scheme.onBackground)
          .accessibilityText(L.s('a11y_next')).onClick(() => { this.player.next(); })
      }
      Blank()
    }.padding(24).width('100%').height('100%')
  }
}
