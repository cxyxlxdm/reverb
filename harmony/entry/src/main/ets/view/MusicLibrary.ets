import { picker } from '@kit.CoreFileKit';
import fs from '@ohos.file.fs';
import type common from '@ohos.app.ability.common';
import { LocalMusic, MusicLine } from '../store/LocalMusic';
import { PlayerController } from '../playback/PlayerController';
import { PlaybackClock } from '../playback/PlaybackClock';
import { Scheme, withAlpha } from '../theme/Theme';
import { Episode } from '../model/Models';
import { L } from '../util/L';
import { PlayModeButton } from './Components';
import { SeekBar } from './SeekBar';
import { Sym } from './Widgets';


@Component
struct MusicRecord {
  @Prop scheme: Scheme;

  build() {
    Stack() {
      Row() {}.width(146).height(146).borderRadius(146).backgroundColor(withAlpha(this.scheme.primary, 0.08))
      Row() {}.width(128).height(128).borderRadius(128).backgroundColor('#202127')
      ForEach([62, 74, 86, 98, 110, 122], (size: number) => {
        Row() {}.width(size).height(size).borderRadius(size).border({ width: 1, color: '#33FFFFFF' })
      }, (size: number) => size.toString())
      Row() {}.width(52).height(52).borderRadius(52).backgroundColor(this.scheme.primary)
      Row() {}.width(11).height(11).borderRadius(11).backgroundColor('#17181D')
    }
  }
}

@Component
export struct MusicLibrary {
  @Prop scheme: Scheme;
  @Prop bottomPad: number;
  @ObjectLink player: PlayerController;
  @State names: string[] = [];
  @State lists: string[] = [];
  @State tab: number = 0;
  @State confirmClear: boolean = false;
  @State query: string = '';
  @State filter: string = '*';
  @State menu: string = '';
  @State draft: string = '';
  @State removing: string = '';
  @State busy: boolean = false;
  @State failed: boolean = false;

  aboutToAppear(): void {
    this.names = LocalMusic.scan();
    this.refresh();
  }

  private refresh(): void {
    const keys = new Set<string>();
    this.names.forEach((name: string) => {
      this.members(name).forEach((tag: string) => { if (tag !== '*') keys.add(tag); });
    });
    this.lists = Array.from(keys).sort();
    if (this.filter.startsWith('list:') && !keys.has(this.filter.substring(5))) this.filter = '*';
  }

  private members(name: string): string[] { return this.player.musicTags[name] ?? []; }

  private toggle(name: string, key: string): void {
    this.player.toggleMusicTag(name, key);
    this.refresh();
    this.menu = '';
  }

  private visible(mine: boolean): string[] {
    if (!mine) return this.names.filter((name: string) => name.toLowerCase().includes(this.query.toLowerCase()));
    if (this.filter === 'queue') return this.player.musicQueue().map((e: Episode) => e.id.substring(12));
    if (this.filter === 'history') return this.player.musicRecent.filter((n: string) => this.names.includes(n));
    const key = this.filter === '*' ? '*' : this.filter.substring(5);
    return this.names.filter((name: string) => this.members(name).includes(key));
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
      this.player.updateMusicTags(remaining);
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
      .padding(10).onClick(() => { this.filter = key; this.menu = ''; this.confirmClear = false; })
  }

  @Builder
  song(name: string, index: number, mine: boolean) {
    Row({ space: 12 }) {
      Text(index < 9 ? '0' + (index + 1).toString() : (index + 1).toString())
        .fontColor(this.scheme.onSurfaceVariant).fontSize(13).constraintSize({ minWidth: 24 })
      Column({ space: 4 }) {
        Text(LocalMusic.episode(name).title)
          .fontColor(this.player.current?.id === LocalMusic.episode(name).id ? this.scheme.primary : this.scheme.onBackground)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(LocalMusic.episode(name).podcastTitle).fontColor(this.scheme.onSurfaceVariant).fontSize(13).maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).onClick(() => {
        const visible = this.visible(mine);
        this.player.playOrToggle(LocalMusic.episode(name), visible.map((n: string) => LocalMusic.episode(n)), 'music');
      })
      SymbolGlyph(this.members(name).includes('*') ? Sym.favorite : Sym.favoriteOff)
        .fontColor([this.scheme.primary]).fontSize(22)
        .accessibilityText(L.s(this.members(name).includes('*') ? 'music_unlike' : 'music_favorites'))
        .onClick(() => { this.toggle(name, '*'); })
      Text('•••').fontColor(this.scheme.onBackground).padding(10)
        .onClick(() => { this.menu = this.menu === name ? '' : name; this.draft = ''; this.removing = ''; })
    }.width('100%').padding({ top: 10, bottom: 10 })
    if (this.menu === name && mine === (this.tab === 1)) {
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
        if (!mine) {
          Text(L.s('lib_music_remove')).fontColor(this.scheme.onSurfaceVariant).padding(12)
            .onClick(() => { this.removing = name; })
        }
      }
    }
  }

  @Builder
  tabButton(index: number, title: string) {
    Column({ space: 6 }) {
      Text(title).fontSize(17).fontWeight(FontWeight.Medium)
        .fontColor(this.tab === index ? this.scheme.primary : this.scheme.onSurfaceVariant)
      Row() {}.width(28).height(3).borderRadius(2)
        .backgroundColor(this.tab === index ? this.scheme.primary : Color.Transparent)
    }.padding({ top: 10, bottom: 10 }).onClick(() => { this.tab = index; })
  }

  @Builder
  tracks(mine: boolean) {
    if (this.visible(mine).length === 0) {
      Text(L.s(!mine ? 'lib_music_empty' : this.filter === '*' ? 'music_no_favorites' :
        this.filter === 'history' ? 'music_no_history' : this.filter === 'queue' ? 'music_no_queue' : 'lib_music_empty'))
        .fontColor(this.scheme.onSurfaceVariant).padding(18)
    }
    List() {
      ForEach(this.visible(mine), (name: string, index: number) => {
        ListItem() { Column() { this.song(name, index, mine) } }
      }, (name: string, index: number) => index.toString() + ':' + name)
    }.layoutWeight(1).width('100%').contentEndOffset(this.bottomPad + 16)
  }

  @Builder
  localPage() {
    Column({ space: 12 }) {
      if (this.failed) { Text(L.s('lib_music_failed')).fontColor(this.scheme.onSurfaceVariant) }
      if (this.names.length === 0) {
        Scroll() {
          Column({ space: 12 }) {
            MusicRecord({ scheme: this.scheme }).margin({ bottom: 12 })
            Text(L.s('music_empty')).fontSize(22).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground)
            Text(L.s('music_hint')).fontSize(14).fontColor(this.scheme.onSurfaceVariant).textAlign(TextAlign.Center)
            Button('+  ' + L.s('lib_music_add')).enabled(!this.busy).onClick(() => { this.pick(); })
              .backgroundColor(this.scheme.primary).fontColor(this.scheme.onPrimary).height(48)
              .padding({ left: 24, right: 24 }).margin({ top: 12 })
            Text('MP3  ·  M4A  ·  AAC  ·  FLAC  ·  WAV').fontSize(12).fontColor(this.scheme.onSurfaceVariant)
          }.padding({ top: 16, bottom: this.bottomPad + 20 }).width('100%')
        }.layoutWeight(1).width('100%').align(Alignment.Center)
      } else {
        Row({ space: 12 }) {
          Image($r('sys.media.ohos_ic_public_search_filled')).width(20).height(20).fillColor(this.scheme.onSurfaceVariant)
          TextInput({ text: this.query, placeholder: L.s('lib_music_find') })
            .placeholderColor(this.scheme.onSurfaceVariant).fontColor(this.scheme.onBackground)
            .backgroundColor(Color.Transparent).padding(0).layoutWeight(1).enterKeyType(EnterKeyType.Search)
            .onChange((v: string) => { this.query = v; })
          if (this.query.length > 0) {
            SymbolGlyph(Sym.close).fontSize(18).fontColor([this.scheme.onSurfaceVariant]).padding(8)
              .accessibilityText(L.s('action_clear')).onClick(() => { this.query = ''; })
          }
        }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor(withAlpha(this.scheme.onSurfaceVariant, 0.10)).borderRadius(24)
        Text('+  ' + L.s('lib_music_add')).fontColor(this.scheme.primary).fontSize(15).padding(10)
          .alignSelf(ItemAlign.End).enabled(!this.busy).onClick(() => { this.pick(); })
        this.tracks(false)
      }
    }.height('100%').width('100%')
  }

  @Builder
  minePage() {
    Column({ space: 10 }) {
      Scroll() {
        Row() {
          this.chip('*', L.s('music_favorites'))
          this.chip('queue', L.s('music_queue'))
          this.chip('history', L.s('music_history'))
          ForEach(this.lists, (key: string) => { this.chip('list:' + key, key) }, (key: string) => key)
        }
      }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.Start)
      if (this.filter === 'history' && this.player.musicRecent.length > 0) {
        if (this.confirmClear) {
          Text(L.s('music_clear')).fontColor(this.scheme.onBackground)
          Row({ space: 18 }) {
            Button(L.s('lib_music_cancel')).onClick(() => { this.confirmClear = false; })
            Button(L.s('action_clear_confirm')).onClick(() => {
              this.player.clearMusicHistory();
              this.confirmClear = false;
            })
          }
        } else {
          Text(L.s('action_clear_confirm')).fontColor(this.scheme.primary).padding(10).alignSelf(ItemAlign.End)
            .onClick(() => { this.confirmClear = true; })
        }
      }
      this.tracks(true)
    }.height('100%').width('100%')
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 20 }) {
        this.tabButton(0, L.s('music_tab_local'))
        this.tabButton(1, L.s('music_mine'))
      }.width('100%')
      Swiper() {
        this.localPage()
        this.minePage()
      }.index(this.tab).loop(false).indicator(false).layoutWeight(1).width('100%')
        .onChange((index: number) => {
          this.tab = index;
          this.menu = '';
          this.confirmClear = false;
        })
    }.padding({ left: 16, right: 16 }).width('100%').layoutWeight(1)
  }
}

@Component
export struct MusicNowPlaying {
  @ObjectLink player: PlayerController;
  @Prop scheme: Scheme;
  clock: PlaybackClock = new PlaybackClock();
  onBack: () => void = () => {};
  onOpenQueue: () => void = () => {};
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
        SymbolGlyph((this.player.musicTags[this.player.current?.id.substring(12) ?? ''] ?? []).includes('*')
          ? Sym.favorite : Sym.favoriteOff).fontColor([this.scheme.primary]).padding(10)
          .accessibilityText(L.s((this.player.musicTags[this.player.current?.id.substring(12) ?? ''] ?? []).includes('*')
            ? 'music_unlike' : 'music_favorites'))
          .onClick(() => {
            if (this.player.current !== null) this.player.toggleMusicTag(this.player.current.id.substring(12), '*');
          })
        SymbolGlyph(Sym.queue).fontColor([this.scheme.primary]).padding(10)
          .accessibilityText(L.s('music_queue')).onClick(() => { this.onOpenQueue(); })
        PlayModeButton({ scheme: this.scheme, player: this.player, tag: 'music' })
      }.width('100%')
      Blank()
      MusicRecord({ scheme: this.scheme })
      Text(this.player.current?.title ?? '').fontSize(24).maxLines(2).fontColor(this.scheme.onBackground)
      Text(this.player.current?.podcastTitle ?? '').fontColor(this.scheme.onSurfaceVariant)
      if (this.words.length > 0) {
        Text(this.words).maxLines(3).textAlign(TextAlign.Center).fontColor(this.scheme.primary)
      }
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
