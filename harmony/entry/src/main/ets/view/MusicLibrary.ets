import { Audius, musicKey } from '../net/Audius';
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
  @Prop @Watch('resetOnline') online: boolean = false;
  @State local: Episode[] = [];
  private byName: Map<string, Episode> = new Map<string, Episode>();
  @State results: Episode[] = [];
  @State term: string = '';
  @State stage: string = 'idle';
  private request: number = 0;
  private scanId: number = 0;
  private pager: SwiperController = new SwiperController();
  private genres: string[] = ['华语', '国风', 'Jazz', 'Indie', 'R&B', 'Rock', 'Piano', 'Pop'];
  private symbols: Resource[] = [Sym.feed, Sym.sun, Sym.playing, Sym.moon, Sym.radio, Sym.shuffle, Sym.queue, Sym.libraryFill];
  @State lists: string[] = [];
  @State tab: number = 0;
  @State confirmClear: boolean = false;
  @State query: string = '';
  @State filter: string = '*';
  @State menu: string = '';
  @State menuPage: string = '';
  @State draft: string = '';
  @State removing: string = '';
  @State busy: boolean = false;
  @State failed: boolean = false;

  aboutToAppear(): void {
    this.scanLocal();
    this.refresh();
  }

  aboutToDisappear(): void { this.request++; this.scanId++; }

  private resetOnline(): void {
    this.tab = 0;
    this.menu = '';
    this.edit('');
    this.refresh();
  }

  private edit(value: string): void {
    this.request++;
    this.term = value;
    this.stage = 'idle';
    this.results = [];
    this.menu = '';
  }

  private async search(value: string): Promise<void> {
    const query = value.trim();
    if (!this.online || !query || (this.stage === 'loading' && query === this.term)) return;
    this.getUIContext().getFocusController().clearFocus();
    this.edit(query);
    const request = this.request;
    this.stage = 'loading';
    try {
      const songs = await Audius.search(query);
      if (request !== this.request || !this.online) return;
      this.results = songs;
      this.stage = 'ready';
    } catch (_) {
      if (request === this.request && this.online) this.stage = 'error';
    }
  }

  private async scanLocal(): Promise<void> {
    const scan = ++this.scanId;
    const files = await LocalMusic.scan();
    if (scan !== this.scanId) return;
    this.local = files.map((name: string) => LocalMusic.episode(name));
    this.byName = new Map<string, Episode>();
    this.local.forEach((song: Episode) => { this.byName.set(musicKey(song), song); });
  }

  private refresh(): void {
    const keys = new Set<string>();
    Object.keys(this.player.musicTags).forEach((name: string) => {
      if (!this.online && Audius.valid(name)) return;
      this.members(name).forEach((tag: string) => { if (tag !== '*') keys.add(tag); });
    });
    this.lists = Array.from(keys).sort();
    if (this.filter.startsWith('list:') && !keys.has(this.filter.substring(5))) this.filter = '*';
  }

  private members(name: string): string[] { return this.player.musicTags[name] ?? []; }

  private toggle(song: Episode, key: string): void {
    this.player.toggleMusicTag(song, key);
    this.refresh();
    this.menu = '';
  }

  private visible(page: string): Episode[] {
    if (page === 'online') return this.online ? this.results : [];
    if (page === 'local') {
      const term = this.query.trim().toLowerCase();
      return term ? this.local.filter((e: Episode) => musicKey(e).toLowerCase().includes(term)) : this.local;
    }
    if (this.filter === 'queue') return this.player.musicQueue();
    const key = this.filter === '*' ? '*' : this.filter.substring(5);
    const keys = this.filter === 'history' ? this.player.musicRecent :
      Object.keys(this.player.musicTags).filter((name: string) => this.members(name).includes(key));
    const matches: Episode[] = [];
    keys.forEach((name: string) => {
      const e = this.byName.get(name) ?? (this.online ? this.player.onlineSongs[name] : undefined);
      if (e !== undefined) matches.push(e);
    });
    return matches;
  }

  private remove(): void {
    const name = this.removing;
    this.removing = '';
    this.menu = '';
    try {
      fs.unlinkSync(LocalMusic.dir() + '/' + name);
      this.player.forgetMusic(name);
      this.scanId++;
      this.byName.delete(name);
      this.local = this.local.filter((e: Episode) => musicKey(e) !== name);
      const remaining: Record<string, string[]> = {};
      Object.keys(this.player.musicTags).forEach((n: string) => { if (n !== name) remaining[n] = this.members(n); });
      this.player.updateMusicTags(remaining);
      this.refresh();
      const lyric = LocalMusic.lyrics(name);
      const path = LocalMusic.dir() + '/' + lyric;
      if (!this.local.some((e: Episode) => LocalMusic.lyrics(musicKey(e)) === lyric) && fs.accessSync(path)) fs.unlinkSync(path);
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
      await this.scanLocal();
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
  song(song: Episode, name: string, index: number, page: string) {
    Row({ space: 12 }) {
      Text(index < 9 ? '0' + (index + 1).toString() : (index + 1).toString())
        .fontColor(this.scheme.onSurfaceVariant).fontSize(13).constraintSize({ minWidth: 24 })
      Column({ space: 4 }) {
        Text(song.title)
          .fontColor(this.player.current?.id === song.id ? this.scheme.primary : this.scheme.onBackground)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(song.podcastTitle).fontColor(this.scheme.onSurfaceVariant).fontSize(13).maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).onClick(() => {
        this.player.playOrToggle(song, this.visible(page), 'music');
      })
      Row() {
        SymbolGlyph(this.members(name).includes('*') ? Sym.favorite : Sym.favoriteOff)
          .fontColor([this.scheme.primary]).fontSize(22).width(44).height(44)
          .accessibilityText(L.s(this.members(name).includes('*') ? 'music_unlike' : 'music_favorites'))
          .onClick(() => { this.toggle(song, '*'); })
        Column({ space: 3 }) {
          ForEach([0, 1, 2], (dot: number) => {
            Row() {}.width(3.5).height(3.5).borderRadius(2).backgroundColor(this.scheme.onSurfaceVariant)
          }, (dot: number) => dot.toString())
        }.width(44).height(44).justifyContent(FlexAlign.Center)
          .accessibilityText(L.s('lib_music_list'))
          .onClick(() => {
            this.menuPage = page;
            this.menu = this.menu === name ? '' : name;
            this.draft = '';
            this.removing = '';
          })
      }
    }.width('100%').padding({ top: 8, bottom: 8 })
    if (this.menu === name && this.menuPage === page) {
      if (this.removing === name) {
        Text(L.s('lib_music_confirm')).fontColor(this.scheme.onBackground)
        Row({ space: 12 }) {
          Button(L.s('lib_music_cancel')).onClick(() => { this.removing = ''; })
          Button(L.s('lib_music_remove')).onClick(() => { this.remove(); })
        }
      } else {
        ForEach(this.lists, (key: string) => {
          Text((this.members(name).includes(key) ? '✓ ' : '') + key).fontColor(this.scheme.primary)
            .padding(10).onClick(() => { this.toggle(song, key); })
        }, (key: string) => key)
        Row() {
          TextInput({ text: this.draft, placeholder: L.s('lib_music_new') }).layoutWeight(1).maxLength(80)
            .onChange((s: string) => { this.draft = s; })
          Button(L.s('lib_music_done')).enabled(this.draft.trim().length > 0 && this.draft.trim() !== '*' &&
            !this.lists.includes(this.draft.trim())).onClick(() => { this.toggle(song, this.draft.trim()); })
        }
        if (page === 'local') {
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
    }.padding({ top: 10, bottom: 10 }).onClick(() => {
      this.pager.changeIndex(index, Math.abs(index - this.tab) === 1);
    })
  }

  @Builder
  tracks(page: string) {
    if (this.visible(page).length === 0) {
      Text(L.s(page !== 'mine' ? 'lib_music_empty' : this.filter === '*' ? 'music_no_favorites' :
        this.filter === 'history' ? 'music_no_history' : this.filter === 'queue' ? 'music_no_queue' : 'lib_music_empty'))
        .fontColor(this.scheme.onSurfaceVariant).padding(18)
    }
    List() {
      ForEach(this.visible(page), (song: Episode, index: number) => {
        ListItem() { Column() { this.song(song, musicKey(song), index, page) } }
      }, (song: Episode, index: number) => index.toString() + ':' + song.id)
    }.layoutWeight(1).width('100%').scrollBar(BarState.Off).contentEndOffset(this.bottomPad + 16)
  }

  @Builder
  genre(index: number) {
    Row() {
      Text(this.genres[index]).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground)
      Blank()
      SymbolGlyph(this.symbols[index]).fontSize(20).fontColor([this.scheme.primary])
    }.layoutWeight(1).padding(16).height(64).borderRadius(16)
      .backgroundColor(withAlpha(this.scheme.primary, 0.09))
      .onClick(() => { this.search(this.genres[index]); })
  }

  @Builder
  onlinePage() {
    Column({ space: 12 }) {
      Row() {
        Image($r('sys.media.ohos_ic_public_search_filled')).width(44).height(44).padding(12)
          .fillColor(this.scheme.primary).accessibilityText(L.s('online_music_search'))
          .onClick(() => { this.search(this.term); })
        TextInput({ text: this.term, placeholder: L.s('lib_music_find') })
          .placeholderColor(this.scheme.onSurfaceVariant).fontColor(this.scheme.onBackground)
          .backgroundColor(Color.Transparent).padding(0).layoutWeight(1).enterKeyType(EnterKeyType.Search)
          .maxLength(120).onChange((s: string) => { if (s !== this.term) this.edit(s); }).onSubmit(() => { this.search(this.term); })
        if (this.term.length > 0) {
          SymbolGlyph(Sym.close).fontSize(18).fontColor([this.scheme.onSurfaceVariant]).padding(12)
            .accessibilityText(L.s('action_clear')).onClick(() => { this.edit(''); })
        }
      }.width('100%').height(52).padding({ left: 2, right: 8 })
        .backgroundColor(withAlpha(this.scheme.onSurfaceVariant, 0.10)).borderRadius(24)
      if (this.stage === 'idle') {
        Scroll() {
          Column({ space: 12 }) {
            Text(L.s('music_genres')).fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor(this.scheme.onBackground).alignSelf(ItemAlign.Start).padding({ top: 10, bottom: 4 })
            ForEach([0, 2, 4, 6], (index: number) => {
              Row({ space: 12 }) { this.genre(index); this.genre(index + 1) }.width('100%')
            }, (index: number) => index.toString())
          }.width('100%').padding({ bottom: this.bottomPad + 16 })
        }.layoutWeight(1).width('100%').align(Alignment.Top)
      } else {
        GridRow({ columns: { xs: 4, sm: 4, md: 8, lg: 8 }, gutter: 8,
          breakpoints: { value: ['360vp', '600vp', '840vp'], reference: BreakpointsReference.ComponentSize } }) {
          ForEach(this.genres, (genre: string) => {
            GridCol() {
              Text(genre).width('100%').height(36).textAlign(TextAlign.Center).fontSize(14).borderRadius(18)
                .fontWeight(genre === this.term ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(genre === this.term ? this.scheme.primary : this.scheme.onSurfaceVariant)
                .backgroundColor(withAlpha(this.scheme.primary, genre === this.term ? 0.16 : 0.06))
                .onClick(() => { this.search(genre); })
            }
          }, (genre: string) => genre)
        }.width('100%')
        if (this.stage === 'loading') {
          LoadingProgress().width(36).height(36).color(this.scheme.primary)
        } else if (this.stage === 'error') {
          Text(L.s('online_music_error')).fontColor(this.scheme.onSurfaceVariant)
          Button(L.s('action_retry')).onClick(() => { this.search(this.term); })
        } else {
          this.tracks('online')
        }
      }
    }.height('100%').width('100%')
  }

  @Builder
  localPage() {
    Column({ space: 12 }) {
      if (this.failed) { Text(L.s('lib_music_failed')).fontColor(this.scheme.onSurfaceVariant) }
      if (this.local.length === 0) {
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
        this.tracks('local')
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
      }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%').align(Alignment.Start)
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
      this.tracks('mine')
    }.height('100%').width('100%')
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 20 }) {
        if (this.online) { this.tabButton(0, L.s('music_tab_online')) }
        this.tabButton(this.online ? 1 : 0, L.s('music_tab_local'))
        this.tabButton(this.online ? 2 : 1, L.s('music_mine'))
        if (this.online && this.tab === 0) {
          Blank()
          Text('Audius').fontColor(this.scheme.primary).fontWeight(FontWeight.Medium).fontSize(15)
        }
      }.width('100%')
      Swiper(this.pager) {
        if (this.online) { this.onlinePage() }
        this.localPage()
        this.minePage()
      }.index(this.tab).cachedCount(this.online ? 2 : 1).duration(160).loop(false).indicator(false).layoutWeight(1).width('100%')
        .onChange((index: number) => {
          this.getUIContext().getFocusController().clearFocus();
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
    if (ep === null || !ep.id.startsWith('local-music:')) {
      if (this.words) this.words = '';
      return;
    }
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
        SymbolGlyph((this.player.musicTags[musicKey(this.player.current)] ?? []).includes('*')
          ? Sym.favorite : Sym.favoriteOff).fontColor([this.scheme.primary]).padding(10)
          .accessibilityText(L.s((this.player.musicTags[musicKey(this.player.current)] ?? []).includes('*')
            ? 'music_unlike' : 'music_favorites'))
          .onClick(() => {
            if (this.player.current !== null) this.player.toggleMusicTag(this.player.current, '*');
          })
        SymbolGlyph(Sym.queue).fontColor([this.scheme.primary]).padding(10)
          .accessibilityText(L.s('music_queue')).onClick(() => { this.onOpenQueue(); })
        PlayModeButton({ scheme: this.scheme, player: this.player, tag: 'music' })
      }.width('100%')
      Blank()
      MusicRecord({ scheme: this.scheme })
      Text(this.player.current?.title ?? '').fontSize(24).maxLines(2).fontColor(this.scheme.onBackground)
      Text((this.player.current?.podcastTitle ?? '') + (Audius.valid(musicKey(this.player.current)) ? ' · Audius' : ''))
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.scheme.onSurfaceVariant)
      if (this.player.playbackError.length > 0) {
        Text(this.player.playbackError).fontColor(this.scheme.onSurfaceVariant).textAlign(TextAlign.Center)
      }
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
