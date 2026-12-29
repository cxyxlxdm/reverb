import { NavigationPin } from './NavigationPin';
import { NavigationObjects } from '../store/NavigationObjects';
import { NavStore, NAV_CHANGED } from '../store/NavigationLayout';
import { JsonFile } from '../store/JsonFile';
import { indicatorCenter } from '../store/MusicPlaylists';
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
import { Sym } from './Widgets';


interface FollowedArtist {
  id: string;
  name: string;
}

@Component
export struct MusicRecord {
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
  @Prop fontScale: number;
  @Prop pinned: string = '';
  // undefined 为音乐首页，空串为本周热门，其他值为风格榜。
  @Prop chartGenre: string | undefined = undefined;
  onOpenChart: (genre: string, onReturn: () => void) => void = () => {};
  @Prop @Watch('scrollToTop') scrollTopToken: number = 0;
  private homeScroller: Scroller = new Scroller();
  private onlineScroller: Scroller = new Scroller();
  private localScroller: Scroller = new Scroller();
  private mineScroller: Scroller = new Scroller();

  private scrollToTop(): void {
    if (this.online && this.tab === 0) {
      if (this.stage === 'idle') this.homeScroller.scrollEdge(Edge.Top);
      else if (this.stage === 'ready') this.onlineScroller.scrollEdge(Edge.Top);
    } else if (this.tab === (this.online ? 2 : 1)) this.mineScroller.scrollEdge(Edge.Top);
    else if (this.local.length) this.localScroller.scrollEdge(Edge.Top);
  }

  @State renaming: boolean = false;
  @State listName: string = '';
  private renameList(): void {
    const to = this.listName.trim();
    const tags = NavigationObjects.rename(this.player.musicTags, this.filter.substring(5), to);
    if (!tags) {
      this.getUIContext().getPromptAction().showToast({ message: L.s('mod_fail') });
      return;
    }
    this.player.musicTags = tags;
    this.filter = 'list:' + to;
    this.refresh();
    this.renaming = false;
  }
  @Prop scheme: Scheme;
  @Prop bottomPad: number;
  @ObjectLink player: PlayerController;
  @Prop @Watch('resetOnline') online: boolean = false;
  @State local: Episode[] = [];
  private byName: Map<string, Episode> = new Map<string, Episode>();
  @State results: Episode[] = [];
  @State artists: FollowedArtist[] = [];
  @State expandedGenres: boolean | undefined = undefined;
  private selectedArtist: string = '';

  private toggleArtist(id: string, name: string): void {
    if (!id || !name || !this.online) return;
    const artist: FollowedArtist = { id: id, name: name };
    this.artists = this.artists.some((a: FollowedArtist) => a.id === id)
      ? this.artists.filter((a: FollowedArtist) => a.id !== id) : [artist, ...this.artists];
    JsonFile.writeJson('audius-artists.json', this.artists);
  }
  @State term: string = '';
  @State stage: string = 'idle';
  private request: number = 0;
  private scanId: number = 0;
  private pager: SwiperController = new SwiperController();
  private genreStart: string[] = ['#983551', '#125E54', '#314484', '#67417B', '#663367', '#973927', '#235366', '#98386D'];
  private genreEnd: string[] = ['#D36951', '#469267', '#527CB6', '#B36992', '#9160AE', '#CD7130', '#438D99', '#E0738A'];
  private genres: string[] = Audius.genres;
  private genreRows: number[] = Audius.genres.map((name: string, index: number) => index).filter((index: number) => index % 2 === 0);
  private symbols: Resource[] = [Sym.feed, Sym.sun, Sym.playing, Sym.moon, Sym.radio, Sym.shuffle, Sym.queue, Sym.libraryFill];
  @State lists: string[] = [];
  @State tab: number = 0;
  @State confirmClear: boolean = false;
  @State query: string = '';
  @State filter: string = '*';
  @State showLists: boolean = false;
  @State editingSong: Episode | null = null;
  @State creating: boolean = false;
  @State sheetSize: SheetSize = SheetSize.MEDIUM;
  @State checked: string[] = [];
  @State allowRemove: boolean = false;
  private counts: Map<string, number> = new Map<string, number>();
  @State centers: number[] = [0, 0, 0];
  @State progress: number = 0;
  @State draft: string = '';
  @State removing: string = '';
  @State busy: boolean = false;
  @State failed: boolean = false;

  @StorageProp(NAV_CHANGED) @Watch('restoreTab') navVersion: number = 0;
  private currentScene: string = '';
  private landing: string = '';
  private previousOnline: boolean = false;
  private restoreTab(): void {
    if (this.chartGenre !== undefined) return;
    if (this.pinned) {
      this.filter = 'list:' + NavigationObjects.playlistName(this.pinned);
      return;
    }
    const active = NavStore.value.activeScene;
    const landing = NavStore.current().musicLanding;
    if (this.currentScene === active && this.landing === landing) return;
    this.currentScene = active;
    this.landing = landing;
    this.previousOnline = this.online;
    const last = JsonFile.readText('music-page-' + active);
    const page = NavStore.page || (landing === 'last' ? last : landing);
    this.tab = page === 'mine' ? (this.online ? 2 : 1) : page === 'local' && this.online ? 1 : 0;
    this.progress = this.tab;
  }
  private openChart(genre: string): void {
    this.getUIContext().getFocusController().clearFocus();
    this.onOpenChart(genre, () => this.reloadShelf());
  }

  private reloadShelf(): void {
    this.artists = (JsonFile.readArray('audius-artists.json') as FollowedArtist[])
      .filter((a: FollowedArtist) => !!a && typeof a.id === 'string' && typeof a.name === 'string' &&
        /^[a-zA-Z0-9_-]{1,64}$/.test(a.id) && a.name.length > 0);
    this.refresh();
  }

  aboutToAppear(): void {
    this.reloadShelf();
    if (this.chartGenre !== undefined) {
      this.search('');
      return;
    }
    this.restoreTab();
    this.scanLocal();
  }

  aboutToDisappear(): void { this.request++; this.scanId++; }

  private resetOnline(): void {
    const mine = this.tab === (this.previousOnline ? 2 : 1);
    this.previousOnline = this.online;
    this.tab = mine ? (this.online ? 2 : 1) : this.online ? 1 : 0;
    this.progress = this.tab;
    NavStore.page = mine ? 'mine' : 'local';
    this.showLists = false;
    this.edit('');
    this.refresh();
  }

  private edit(value: string): void {
    this.request++;
    this.selectedArtist = '';
    this.term = value;
    this.stage = 'idle';
    this.results = [];
  }

  private async search(value: string, artist: string = ''): Promise<void> {
    const genre = this.chartGenre;
    const query = value.trim();
    if (!this.online || (!query && genre === undefined) ||
      (this.stage === 'loading' && query === this.term)) return;
    if (genre === undefined) this.getUIContext().getFocusController().clearFocus();
    this.edit(query);
    this.selectedArtist = artist;
    const request = this.request;
    this.stage = 'loading';
    try {
      const songs = genre === undefined ? await Audius.search(query) : await Audius.trending(genre);
      if (request !== this.request || !this.online) return;
      this.results = artist ? songs.filter((e: Episode) => e.musicArtistId === artist) : songs;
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
    const keys = new Map<string, number>();
    Object.keys(this.player.musicTags).forEach((name: string) => {
      if (!this.online && Audius.valid(name)) return;
      this.members(name).forEach((tag: string) => { if (tag !== '*') keys.set(tag, (keys.get(tag) ?? 0) + 1); });
    });
    this.counts = keys;
    this.lists = Array.from(keys.keys()).sort();
    if (!this.pinned && this.filter.startsWith('list:') && !keys.has(this.filter.substring(5))) this.filter = '*';
  }

  private members(name: string): string[] { return this.player.musicTags[name] ?? []; }

  private toggle(song: Episode, key: string): void {
    this.player.toggleMusicTag(song, key);
    this.refresh();
  }

  private showGenres(): boolean {
    return this.expandedGenres ?? (this.artists.length === 0 &&
      this.visible('recent').length === 0);
  }

  private visible(page: string): Episode[] {
    if (page === 'recent') {
      if (!this.online) return [];
      const seen = new Set<string>();
      const rows: Episode[] = [];
      for (const key of this.player.musicRecent) {
        const track = this.player.onlineSongs[key];
        if (track && Audius.valid(key) && !seen.has(key)) { rows.push(track); seen.add(key); }
        if (rows.length >= 3) break;
      }
      return rows;
    }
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
    Text(title).fontSize(15 * this.fontScale).fontColor(this.filter === key ? this.scheme.primary : this.scheme.onSurfaceVariant)
      .padding(10).onClick(() => { this.filter = key; this.confirmClear = false; })
  }

  @Builder
  song(song: Episode, name: string, index: number, page: string) {
    Row({ space: 12 }) {
      Text(index < 9 ? '0' + (index + 1).toString() : (index + 1).toString())
        .fontColor(this.scheme.onSurfaceVariant).fontSize(13 * this.fontScale).constraintSize({ minWidth: 24 })
      Column({ space: 4 }) {
        Text(song.title).fontSize(16 * this.fontScale)
          .fontColor(this.player.current?.id === song.id ? this.scheme.primary : this.scheme.onBackground)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(song.podcastTitle).fontColor(this.scheme.onSurfaceVariant).fontSize(13 * this.fontScale).maxLines(1)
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
          .accessibilityText(L.s(song.musicArtistId ? 'mod_artist_options' : 'music_add_playlist'))
          .onClick(() => { this.openPlaylists(song, page); })
      }
    }.width('100%').padding({ top: 8, bottom: 8 })
  }

  private openPlaylists(song: Episode, page: string): void {
    this.getUIContext().getFocusController().clearFocus();
    this.editingSong = song;
    this.allowRemove = page === 'local';
    this.removing = '';
    this.draft = '';
    this.creating = !this.lists.length && !song.musicArtistId;
    this.checked = this.members(musicKey(song)).filter((key: string) => key !== '*');
    this.sheetSize = song.musicArtistId ? SheetSize.LARGE : SheetSize.MEDIUM;
    this.showLists = true;
  }

  private canSave(): boolean {
    const key = this.draft.trim();
    if (key) return key !== '*' && !this.lists.includes(key);
    const old = this.members(musicKey(this.editingSong)).filter((s: string) => s !== '*');
    return old.length !== this.checked.length || this.checked.some((s: string) => !old.includes(s));
  }

  private canFinish(): boolean {
    return this.canSave() || (!!this.editingSong?.musicArtistId && !this.creating);
  }

  private saveLists(): void {
    if (this.canFinish() && !this.canSave()) { this.showLists = false; return; }
    const song = this.editingSong;
    if (!song || !this.canSave() || !Audius.allowed(song, this.online)) return;
    const key = this.draft.trim();
    this.player.assignMusicLists(song, key ? this.checked.concat([key]) : this.checked);
    this.refresh();
    this.showLists = false;
  }

  @Builder
  playlistSheet() {
    Column({ space: 10 }) {
      Row() {
        Text(L.s(this.editingSong?.musicArtistId ? 'mod_artist_options' : 'music_add_playlist')).fontSize(21 * this.fontScale).fontWeight(FontWeight.Bold)
          .fontColor(this.scheme.onBackground).layoutWeight(1)
        SymbolGlyph(Sym.close).fontSize(19).fontColor([this.scheme.onSurfaceVariant])
          .width(40).height(40).accessibilityText(L.s('lib_music_cancel')).onClick(() => { this.showLists = false; })
      }.width('100%')
      Text(this.editingSong?.title ?? '').fontSize(14 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).alignSelf(ItemAlign.Start)
      if (this.editingSong?.musicArtistId && this.online) {
        Row() {
          Text(this.editingSong?.podcastTitle ?? '').fontSize(16 * this.fontScale).fontColor(this.scheme.onBackground).layoutWeight(1).maxLines(1)
          Button(L.s(this.artists.some((a: FollowedArtist) => a.id === this.editingSong?.musicArtistId)
            ? 'mod_unfollow_artist' : 'mod_follow_artist'))
            .backgroundColor(withAlpha(this.scheme.primary, 0.12)).fontColor(this.scheme.primary)
            .onClick(() => { this.toggleArtist(this.editingSong?.musicArtistId ?? '', this.editingSong?.podcastTitle ?? ''); })
        }.width('100%')
        Text(L.s('mod_artist_hint')).fontSize(12 * this.fontScale).fontColor(this.scheme.onSurfaceVariant).alignSelf(ItemAlign.Start)
      }
      if (this.removing) {
        Text(L.s('lib_music_confirm')).fontSize(16 * this.fontScale).fontColor(this.scheme.onBackground).padding(12)
        Row({ space: 12 }) {
          Button(L.s('lib_music_cancel')).fontSize(15 * this.fontScale).onClick(() => { this.removing = ''; })
          Button(L.s('lib_music_remove')).fontSize(15 * this.fontScale).onClick(() => { this.showLists = false; this.remove(); })
        }
      } else {
        List() {
          ListItem() {
            if (this.creating) {
              Column() {
                Row() {
                  TextInput({ text: this.draft, placeholder: L.s('lib_music_new') }).fontSize(16 * this.fontScale).layoutWeight(1).maxLength(80)
                    .backgroundColor(withAlpha(this.scheme.onSurfaceVariant, 0.10))
                    .fontColor(this.scheme.onBackground).placeholderColor(this.scheme.onSurfaceVariant)
                    .onFocus(() => { this.sheetSize = SheetSize.LARGE; })
                    .onChange((s: string) => { this.draft = s; })
                  if (this.lists.length > 0 || this.editingSong?.musicArtistId) {
                    SymbolGlyph(Sym.close).fontSize(16).width(40).height(40).fontColor([this.scheme.onSurfaceVariant])
                      .accessibilityText(L.s('lib_music_cancel')).onClick(() => { this.draft = ''; this.creating = false; })
                  }
                }.width('100%').height(56)
                if (this.lists.includes(this.draft.trim())) {
                  Text(L.s('music_existing_playlist')).fontSize(13 * this.fontScale).fontColor(this.scheme.error)
                }
              }
            } else {
              Text('+  ' + L.s('lib_music_new')).fontSize(16 * this.fontScale).fontColor(this.scheme.primary).fontWeight(FontWeight.Medium)
                .constraintSize({ minHeight: 52 }).width('100%').onClick(() => { this.creating = true; })
            }
          }
          ForEach(this.lists, (key: string) => {
            ListItem() {
              Row({ space: 12 }) {
                SymbolGlyph(Sym.queue).fontSize(21).fontColor([this.scheme.onSurfaceVariant])
                Text(key).fontSize(16 * this.fontScale).fontColor(this.scheme.onBackground).layoutWeight(1)
                  .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text((this.counts.get(key) ?? 0).toString()).fontSize(14 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
                Toggle({ type: ToggleType.Checkbox, isOn: this.checked.includes(key) })
                  .selectedColor(this.scheme.primary).hitTestBehavior(HitTestMode.None)
              }.width('100%').constraintSize({ minHeight: 54 }).onClick(() => {
                this.checked = this.checked.includes(key) ? this.checked.filter((s: string) => s !== key) :
                  this.checked.concat([key]);
                if (this.draft.trim() === key) { this.draft = ''; this.creating = false; }
              })
            }
          }, (key: string) => key)
          if (this.allowRemove) {
            ListItem() {
              Text(L.s('lib_music_remove')).fontSize(16 * this.fontScale).fontColor(this.scheme.error).constraintSize({ minHeight: 52 }).width('100%')
                .onClick(() => { this.removing = musicKey(this.editingSong); })
            }
          }
        }.width('100%').layoutWeight(1).scrollBar(BarState.Off)
        Button(L.s('lib_music_done')).fontSize(15 * this.fontScale).enabled(this.canFinish()).backgroundColor(this.canFinish() ? this.scheme.primaryContainer : this.scheme.surfaceVariant)
          .fontColor(this.canFinish() ? this.scheme.onPrimary : this.scheme.onSurfaceVariant).width('100%').height(48).onClick(() => { this.saveLists(); })
      }
    }.padding({ left: 22, right: 22, top: 8, bottom: 20 }).width('100%').height('100%')
  }

  @Builder
  tabButton(index: number, title: string) {
    Column({ space: 6 }) {
      Text(title).fontSize(17 * this.fontScale).maxLines(2).fontWeight(FontWeight.Medium)
        .fontColor(this.tab === index ? this.scheme.primary : this.scheme.onSurfaceVariant)
      Row() {}.width(28).height(3).borderRadius(2)
    }.flexShrink(1).padding({ top: 10, bottom: 10 })
      .onAreaChange((_old: Area, area: Area) => {
        this.centers[index] = Number(area.position.x) + Number(area.width) / 2;
      })
      .onClick(() => {
        const adjacent = Math.abs(index - this.tab) === 1;
        if (!adjacent) this.progress = index;
        this.pager.changeIndex(index, adjacent);
      })
  }

  @Builder
  tracks(page: string) {
    if (this.visible(page).length === 0) {
      Text(L.s(page !== 'mine' ? 'lib_music_empty' : this.filter === '*' ? 'music_no_favorites' :
        this.filter === 'history' ? 'music_no_history' : this.filter === 'queue' ? 'music_no_queue' : 'lib_music_empty'))
        .fontSize(16 * this.fontScale).fontColor(this.scheme.onSurfaceVariant).padding(18)
    }
    List({ scroller: page === 'online' ? this.onlineScroller : page === 'mine' ? this.mineScroller : this.localScroller }) {
      ForEach(this.visible(page), (song: Episode, index: number) => {
        ListItem() { Column() { this.song(song, musicKey(song), index, page) } }
      }, (song: Episode, index: number) => index.toString() + ':' + song.id)
    }.layoutWeight(1).width('100%').scrollBar(BarState.Off).contentEndOffset(this.bottomPad + 16)
  }

  @Builder
  genre(index: number) {
    Stack({ alignContent: Alignment.End }) {
      Stack() {
        ForEach([40, 52, 64, 76, 88, 100, 112], (diameter: number) => {
          Circle().width(diameter).height(diameter).fill(Color.Transparent).stroke('#21FFFFFF').strokeWidth(1)
        })
        Circle().width(36).height(36).fill('#29FFFFFF')
        SymbolGlyph(this.symbols[index % this.symbols.length]).fontSize(18).fontColor(['#FFFFFF'])
      }.translate({ x: 28 })
      Text(this.genres[index]).width('100%').padding({ left: 16, right: 50 })
        .fontSize(16 * this.fontScale).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
    }.layoutWeight(1).height(80 * Math.max(1, this.fontScale)).borderRadius(16).clip(true)
      .linearGradient({ angle: 115, colors: [[this.genreStart[index % this.genreStart.length], 0.0], [this.genreEnd[index % this.genreEnd.length], 1.0]] })
      .onClick(() => { this.openChart(this.genres[index]); })
  }

  @Builder
  onlinePage() {
    Column({ space: 12 }) {
      Row() {
        Image($r('sys.media.ohos_ic_public_search_filled')).width(44).height(44).padding(12)
          .fillColor(this.scheme.primary).accessibilityText(L.s('online_music_search'))
          .onClick(() => { this.search(this.term); })
        TextInput({ text: this.term, placeholder: L.s('lib_music_find') }).fontSize(16 * this.fontScale)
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
        Scroll(this.homeScroller) {
          Column({ space: 12 }) {
            Row({ space: 10 }) {
              SymbolGlyph(Sym.playing).fontSize(20).fontColor(['#FFFFFF'])
              Text(L.s('rec_week')).fontSize(17 * this.fontScale).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
            }.width('100%').constraintSize({ minHeight: 68 }).padding({ left: 18 }).borderRadius(16)
              .linearGradient({ angle: 115, colors: [[this.genreStart[2], 0.0], [this.genreEnd[2], 1.0]] })
              .onClick(() => { this.openChart(''); })
            Row() {
              Text(L.s('music_genres')).fontSize(16 * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground)
              Blank()
              Text(this.showGenres() ? '−' : '+').fontSize(20 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
            }.width('100%').constraintSize({ minHeight: 44 }).onClick(() => { this.expandedGenres = !this.showGenres(); })
            if (this.showGenres()) {
              ForEach(this.genreRows, (index: number) => {
                Row({ space: 12 }) {
                  this.genre(index)
                  if (index + 1 < this.genres.length) { this.genre(index + 1) }
                  else { Blank().layoutWeight(1) }
                }.width('100%')
              }, (index: number) => index.toString())
            }
            if (this.visible('recent').length > 0) {
              Text(L.s('mod_recentmusic')).fontSize(16 * this.fontScale).fontWeight(FontWeight.Medium)
                .fontColor(this.scheme.onBackground).alignSelf(ItemAlign.Start)
              ForEach(this.visible('recent'), (track: Episode, i: number) => {
                this.song(track, musicKey(track), i, 'recent')
              }, (track: Episode, i: number) => i.toString() + ':' + track.id)
            }
            if (this.artists.length > 0) {
              Text(L.s('mod_artists')).fontSize(16 * this.fontScale).fontWeight(FontWeight.Medium)
                .fontColor(this.scheme.onBackground).alignSelf(ItemAlign.Start)
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.artists, (artist: FollowedArtist) => {
                    Row() {
                      Text(artist.name).fontSize(16 * this.fontScale).fontColor(this.scheme.primary).padding({ left: 14 }).height(44)
                        .onClick(() => { this.search(artist.name, artist.id); })
                      SymbolGlyph(Sym.close).fontColor([this.scheme.primary]).fontSize(14).width(44).height(44)
                        .accessibilityText(L.s('mod_unfollow_artist'))
                        .onClick(() => { this.toggleArtist(artist.id, artist.name); })
                    }.borderRadius(22).backgroundColor(withAlpha(this.scheme.primary, 0.1))
                  }, (artist: FollowedArtist) => artist.id)
                }
              }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%').align(Alignment.Start)
            }
          }.width('100%').padding({ bottom: this.bottomPad + 16 })
        }.scrollBar(BarState.Off).layoutWeight(1).width('100%').align(Alignment.Top)
      } else {
        this.onlineResults()
      }
    }.height('100%').width('100%')
  }

  @Builder
  onlineResults() {
    if (this.stage === 'loading') {
      LoadingProgress().width(36).height(36).color(this.scheme.primary)
    } else if (this.stage === 'error') {
      Text(L.s('online_music_error')).fontSize(16 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
      Button(L.s('action_retry')).fontSize(15 * this.fontScale).onClick(() => { this.search(this.term, this.selectedArtist); })
    } else {
      this.tracks('online')
    }
  }

  @Builder
  localPage() {
    Column({ space: 12 }) {
      if (this.failed) { Text(L.s('lib_music_failed')).fontSize(16 * this.fontScale).fontColor(this.scheme.onSurfaceVariant) }
      if (this.local.length === 0) {
        Scroll() {
          Column({ space: 12 }) {
            MusicRecord({ scheme: this.scheme }).margin({ bottom: 12 })
            Text(L.s('music_empty')).fontSize(22 * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground)
            Text(L.s('music_hint')).fontSize(14 * this.fontScale).fontColor(this.scheme.onSurfaceVariant).textAlign(TextAlign.Center)
            Button('+  ' + L.s('lib_music_add')).fontSize(15 * this.fontScale).enabled(!this.busy).onClick(() => { this.pick(); })
              .backgroundColor(!this.busy ? this.scheme.primaryContainer : this.scheme.surfaceVariant).fontColor(!this.busy ? this.scheme.onPrimary : this.scheme.onSurfaceVariant).height(48)
              .padding({ left: 24, right: 24 }).margin({ top: 12 })
            Text('MP3  ·  M4A  ·  AAC  ·  FLAC  ·  WAV').fontSize(12 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
          }.padding({ top: 16, bottom: this.bottomPad + 20 }).width('100%')
        }.scrollBar(BarState.Off).layoutWeight(1).width('100%').align(Alignment.Center)
      } else {
        Row({ space: 12 }) {
          Image($r('sys.media.ohos_ic_public_search_filled')).width(20).height(20).fillColor(this.scheme.onSurfaceVariant)
          TextInput({ text: this.query, placeholder: L.s('lib_music_find') }).fontSize(16 * this.fontScale)
            .placeholderColor(this.scheme.onSurfaceVariant).fontColor(this.scheme.onBackground)
            .backgroundColor(Color.Transparent).padding(0).layoutWeight(1).enterKeyType(EnterKeyType.Search)
            .onChange((v: string) => { this.query = v; })
          if (this.query.length > 0) {
            SymbolGlyph(Sym.close).fontSize(18).fontColor([this.scheme.onSurfaceVariant]).padding(8)
              .accessibilityText(L.s('action_clear')).onClick(() => { this.query = ''; })
          }
        }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor(withAlpha(this.scheme.onSurfaceVariant, 0.10)).borderRadius(24)
        Text('+  ' + L.s('lib_music_add')).fontColor(this.scheme.primary).fontSize(15 * this.fontScale).padding(10)
          .alignSelf(ItemAlign.End).enabled(!this.busy).onClick(() => { this.pick(); })
        this.tracks('local')
      }
    }.height('100%').width('100%')
  }

  @Builder
  listActions() {
    if (this.renaming) {
      Row() {
        TextInput({ text: this.listName }).fontSize(16 * this.fontScale).layoutWeight(1).maxLength(80)
          .onChange((value: string) => { this.listName = value; })
        Button(L.s('mod_rename')).fontSize(15 * this.fontScale).onClick(() => this.renameList())
        Button(L.s('mod_cancel')).fontSize(15 * this.fontScale).onClick(() => { this.renaming = false; })
      }
    } else {
      Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
        NavigationPin({ target: NavigationObjects.id(this.filter.substring(5)), scheme: this.scheme })
        Button(L.s('mod_rename')).fontSize(15 * this.fontScale).height(44).backgroundColor(Color.Transparent).fontColor(this.scheme.primary)
          .onClick(() => { this.listName = this.filter.substring(5); this.renaming = true; })
      }
    }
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
      if (this.filter.startsWith('list:')) { this.listActions() }
      if (this.filter === 'history' && this.player.musicRecent.length > 0) {
        if (this.confirmClear) {
          Text(L.s('music_clear')).fontSize(16 * this.fontScale).fontColor(this.scheme.onBackground)
          Row({ space: 18 }) {
            Button(L.s('lib_music_cancel')).fontSize(15 * this.fontScale).onClick(() => { this.confirmClear = false; })
            Button(L.s('action_clear_confirm')).fontSize(15 * this.fontScale).onClick(() => {
              this.player.clearMusicHistory();
              this.confirmClear = false;
            })
          }
        } else {
          Text(L.s('action_clear_confirm')).fontSize(16 * this.fontScale).fontColor(this.scheme.primary).padding(10).alignSelf(ItemAlign.End)
            .onClick(() => { this.confirmClear = true; })
        }
      }
      this.tracks('mine')
    }.height('100%').width('100%')
  }

  build() {
    Column({ space: 10 }) {
      if (this.chartGenre !== undefined) {
        this.onlineResults()
      } else if (this.pinned) {
        this.listActions()
        if (!this.visible('mine').length) {
          Text(L.s('mod_unavailable')).fontSize(16 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
          Button(L.s('mod_retry')).fontSize(15 * this.fontScale).onClick(() => { this.scanLocal(); })
        } else { this.tracks('mine') }
      } else {
      Stack({ alignContent: Alignment.BottomStart }) {
        Row({ space: this.fontScale > 1 ? 12 : 20 }) {
          if (this.online) { this.tabButton(0, L.s('music_tab_online')) }
          this.tabButton(this.online ? 1 : 0, L.s('music_tab_local'))
          this.tabButton(this.online ? 2 : 1, L.s('music_mine'))
          if (this.online && this.tab === 0) {
            Blank()
            Text('Audius').fontColor(this.scheme.primary).fontWeight(FontWeight.Medium).fontSize(15 * this.fontScale)
          }
        }.width('100%')
        Row() {}.width(28).height(3).borderRadius(2).backgroundColor(this.scheme.primary)
          .translate({ x: indicatorCenter(this.centers, this.progress) - 14, y: -10 })
          .hitTestBehavior(HitTestMode.None)
      }.width('100%')
      Swiper(this.pager) {
        if (this.online) { this.onlinePage() }
        this.localPage()
        this.minePage()
      }.index(this.tab).cachedCount(this.online ? 2 : 1).duration(160).loop(false).indicator(false).layoutWeight(1).width('100%')
        .onContentDidScroll((selected: number, index: number, position: number) => {
          if (selected === index) this.progress = Math.max(0, Math.min(this.online ? 2 : 1, index - position));
        })
        .onAnimationEnd((index: number) => { this.progress = index; })
        .onChange((index: number) => {
          this.getUIContext().getFocusController().clearFocus();
          this.tab = index;
          if (this.currentScene === NavStore.value.activeScene) {
            NavStore.page = this.online && index === 0 ? 'online' : index === (this.online ? 2 : 1) ? 'mine' : 'local';
            JsonFile.writeText('music-page-' + this.currentScene, NavStore.page);
          }
          this.confirmClear = false;
        })
      }
    }.padding({ left: 16, right: 16 }).width('100%').layoutWeight(1)
      .bindSheet($$this.showLists, this.playlistSheet(), {
        height: SheetSize.MEDIUM, detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        detentSelection: this.sheetSize, keyboardAvoidMode: SheetKeyboardAvoidMode.RESIZE_ONLY,
        showClose: false, backgroundColor: this.scheme.surface
      })
  }
}

@Component
export struct MusicLyrics {
  @Prop fontScale: number;
  @ObjectLink player: PlayerController;
  @Prop scheme: Scheme;
  @Prop @Watch('load') songId: string;
  @Prop @Watch('visibilityChanged') active: boolean;
  clock: PlaybackClock = new PlaybackClock();
  onShare: (lines: string[]) => void = () => {};
  @State private selecting: boolean = false;
  @State private selected: number[] = [];
  @State private limit: boolean = false;
  @State private lines: MusicLine[] = [];
  @State private current: number = -1;
  private scroller: Scroller = new Scroller();
  private timer: number = -1;
  private generation: number = 0;

  aboutToAppear(): void {
    this.load();
    this.visibilityChanged();
  }

  aboutToDisappear(): void {
    ++this.generation;
    clearInterval(this.timer);
  }

  private load(): void {
    this.cancel();
    const generation = ++this.generation;
    this.lines = [];
    this.current = -1;
    const ep = this.player.current;
    if (ep === null || ep.id !== this.songId || LocalMusic.path(ep) === null) return;
    const path = LocalMusic.dir() + '/' + LocalMusic.lyrics(musicKey(ep));
    fs.readText(path).then((text: string) => {
      if (generation !== this.generation) return;
      this.lines = LocalMusic.parse(text).filter((line: MusicLine) => line.words.trim().length > 0);
    }).catch(() => {});
  }

  private visibilityChanged(): void {
    clearInterval(this.timer);
    this.current = -1;
    this.cancel();
    if (this.active) this.timer = setInterval(() => { this.tick(); }, 250);
  }

  private cancel(): void {
    this.selecting = false;
    this.selected = [];
    this.limit = false;
    this.current = -1;
  }

  private highlight(index: number): boolean {
    return this.selecting ? this.selected.includes(index) : index === this.current;
  }

  private toggle(index: number): void {
    this.selecting = true;
    const next = this.selected.includes(index)
      ? this.selected.filter((i: number) => i !== index) : this.selected.concat([index]);
    let size: number = 0;
    for (const i of next) size += this.lines[i].words.length;
    this.limit = next.length > 6 || size > 180;
    if (!this.limit) this.selected = next;
  }

  private tick(): void {
    if (this.selecting) return;
    let index = -1;
    for (let i = 0; i < this.lines.length && this.lines[i].time <= this.clock.positionMs; i++) index = i;
    if (this.current === index) return;
    this.current = index;
    this.scroller.scrollToIndex(Math.max(0, index), true, ScrollAlign.CENTER);
  }

  build() {
    Column() {
      if (this.lines.length === 0) {
        Text(L.s(Audius.valid(this.songId) ? 'music_no_lyrics' : 'music_lyrics_hint')).fontSize(16 * this.fontScale)
          .textAlign(TextAlign.Center).fontColor(this.scheme.onSurfaceVariant).padding(20)
      } else {
        Row() {
          if (this.selecting) {
            Text(L.s('action_cancel')).fontSize(16 * this.fontScale).height(44).fontColor(this.scheme.primary).onClick(() => this.cancel())
            Blank()
            Text(this.selected.length.toString() + '/6').fontSize(12 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
            Blank()
            Text(L.s('music_share_lyrics')).fontSize(16 * this.fontScale).height(44).fontColor(this.scheme.primary)
              .enabled(this.selected.length > 0).opacity(this.selected.length > 0 ? 1 : 0.4)
              .onClick(() => {
                if (this.player.current?.id !== this.songId || this.selected.length === 0) return;
                this.onShare(this.lines.filter((line: MusicLine, index: number) => this.selected.includes(index))
                  .map((line: MusicLine) => line.words));
              })
          } else {
            Blank()
            Text(L.s('music_pick_lyrics')).fontSize(16 * this.fontScale).height(44).fontColor(this.scheme.primary)
              .onClick(() => { this.selecting = true; })
          }
        }.width('100%').padding({ left: 22, right: 22 })
        if (this.limit) {
          Text(L.s('music_lyrics_limit')).fontColor(this.scheme.onSurfaceVariant).fontSize(12 * this.fontScale)
        }
        List({ scroller: this.scroller }) {
          ForEach(this.lines, (line: MusicLine, index: number) => {
            ListItem() {
              Row() {
                if (this.selecting) {
                  Text(this.selected.includes(index) ? '✓' : '○').fontSize(16 * this.fontScale).fontColor(this.scheme.primary).width(24)
                }
                Text(line.words).fontSize(16 * this.fontScale).layoutWeight(1).textAlign(TextAlign.Center)
                  .fontWeight(this.highlight(index) ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.highlight(index) ? this.scheme.primary : this.scheme.onSurfaceVariant)
              }.width('100%').constraintSize({ minHeight: 48 }).padding(8)
                .margin({ top: 2, bottom: 2 }).borderRadius(12).backgroundColor(this.selected.includes(index)
                  ? withAlpha(this.scheme.primary, 0.12) : Color.Transparent)
                .gesture(GestureGroup(GestureMode.Exclusive,
                  LongPressGesture({ duration: 500 }).onAction(() => this.toggle(index)),
                  TapGesture().onAction(() => {
                    if (this.selecting) this.toggle(index);
                    else if (this.player.current?.id === this.songId) this.player.seekTo(line.time);
                  })
                ))
            }
          }, (line: MusicLine, index: number) => this.songId + ':' + index.toString())
        }.width('100%').layoutWeight(1).scrollBar(BarState.Off)
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center)
  }
}
