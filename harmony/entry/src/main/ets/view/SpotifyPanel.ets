import { L } from '../util/L';
import { Log } from '../util/Logger';
import { AppContainer } from '../AppContainer';
import {
  SpotifySource, SpotifyShow, SpotifyEpisode, SpotifyShowPage, SpotifyEpisodePage,
  SpotifySearchResult, SpotifyAuthRequest, SpotifyCallback
} from '../net/SpotifySource';
import { SpotifyAuthStore, SpotifyAuth } from '../store/SpotifyAuthStore';
import { Scheme, TypeScale, Metrics } from '../theme/Theme';
import { Glyph, Sym, TopBar } from './Widgets';

/**
 * Spotify 账号关联面板(1.1.9)。与 Android `SpotifyScreen.kt` 同一口径。
 *
 * 未登录:填 Client ID → 系统浏览器 OAuth 授权 → 回调换 token。
 * 已登录:最新动态(收藏节目的最新单集)/ 收藏节目 / 搜索,点节目看单集。
 * Spotify Web API 不提供完整音频流,单集点击交给系统在 Spotify 打开。
 *
 * 鸿蒙端默认不显示入口(设置 → 功能开关里勾选 `spotify_enabled` 后才有),
 * 与哔哩哔哩同一口径。
 */
@Component
export struct SpotifyPanel {
  @Prop scheme: Scheme;
  @Prop fontScale: number = 1;
  @Prop embedded: boolean = false;
  @Prop bottomPad: number = 0;
  onBack: () => void = () => {};

  @State auth: SpotifyAuth | null = null;
  @State clientId: string = '';
  @State loggingIn: boolean = false;
  @State loginError: boolean = false;

  @State feed: SpotifyEpisode[] = [];
  @State feedLoading: boolean = false;
  @State feedFailed: boolean = false;

  @State saved: SpotifyShow[] = [];
  @State savedLoading: boolean = false;
  @State savedFailed: boolean = false;
  @State savedHasMore: boolean = false;
  @State savedOffset: number = 0;
  @State savedLoadingMore: boolean = false;
  @State savedMoreFailed: boolean = false;

  @State selectedShow: SpotifyShow | null = null;
  @State showEpisodes: SpotifyEpisode[] = [];
  @State showLoading: boolean = false;
  @State showFailed: boolean = false;
  @State showHasMore: boolean = false;
  @State showOffset: number = 0;
  @State showLoadingMore: boolean = false;
  @State showMoreFailed: boolean = false;

  @State pane: number = 0;
  @State query: string = '';
  @State searchShows: SpotifyShow[] = [];
  @State searchEpisodes: SpotifyEpisode[] = [];
  @State searching: boolean = false;
  @State searched: boolean = false;
  @State searchHasMore: boolean = false;
  @State searchOffset: number = 0;

  private alive: boolean = true;

  private store(): SpotifyAuthStore {
    return SpotifyAuthStore.get();
  }

  private source(): SpotifySource {
    return AppContainer.get().repository.spotify;
  }

  aboutToAppear(): void {
    this.alive = true;
    const st = this.store();
    this.auth = st.current();
    this.clientId = st.currentClientId();
    const cb = st.takeCallback();
    if (cb.length > 0) {
      this.handleCallback(cb);
    } else if (this.auth !== null) {
      this.loadAll();
    }
  }

  aboutToDisappear(): void {
    this.alive = false;
  }

  private async handleCallback(url: string): Promise<void> {
    const cb: SpotifyCallback = SpotifySource.parseCallback(url);
    const st = this.store();
    this.loggingIn = true;
    this.loginError = false;
    let ok = false;
    if (cb.error.length === 0 && cb.code.length > 0 && cb.state === st.pendingState()) {
      try {
        ok = await this.source().exchangeCode(cb.code, st.pendingVerifier());
      } catch (e) {
        ok = false;
      }
    }
    st.clearPending();
    this.loggingIn = false;
    if (!this.alive) return;
    if (ok) {
      this.auth = st.current();
      this.loginError = false;
      this.pane = 0;
      this.loadAll();
    } else {
      this.loginError = true;
    }
  }

  private async loadAll(): Promise<void> {
    await this.loadFeed();
    await this.loadSaved();
  }

  private async loadFeed(): Promise<void> {
    if (this.auth === null) return;
    this.feedLoading = true;
    this.feedFailed = false;
    try {
      this.feed = await this.source().fetchLatestFeed();
    } catch (e) {
      this.feedFailed = true;
    }
    this.feedLoading = false;
  }

  private async loadSaved(): Promise<void> {
    if (this.auth === null) return;
    this.savedLoading = true;
    this.savedFailed = false;
    this.savedHasMore = false;
    try {
      const page: SpotifyShowPage | null = await this.source().fetchSavedShows(0, 50);
      if (page !== null) {
        this.saved = page.shows;
        this.savedOffset = page.nextOffset;
        this.savedHasMore = page.hasMore && page.shows.length > 0;
      } else {
        this.savedFailed = true;
      }
    } catch (e) {
      this.savedFailed = true;
    }
    this.savedLoading = false;
  }

  private async loadMoreSaved(force: boolean = false): Promise<void> {
    if (this.savedLoadingMore || !this.savedHasMore) return;
    if (this.savedMoreFailed && !force) return;
    this.savedLoadingMore = true;
    try {
      const page = await this.source().fetchSavedShows(this.savedOffset, 50);
      if (page !== null) {
        const merged: SpotifyShow[] = this.saved.slice();
        for (let i = 0; i < page.shows.length; i++) {
          const s = page.shows[i];
          if (!merged.some((x: SpotifyShow) => x.id === s.id)) merged.push(s);
        }
        this.saved = merged;
        this.savedOffset = page.nextOffset;
        this.savedHasMore = page.hasMore && page.shows.length > 0;
        this.savedMoreFailed = false;
      } else {
        this.savedMoreFailed = true;
      }
    } catch (e) {
      this.savedMoreFailed = true;
    }
    this.savedLoadingMore = false;
  }

  private async openShow(show: SpotifyShow): Promise<void> {
    this.selectedShow = show;
    this.showEpisodes = [];
    this.showHasMore = false;
    this.showMoreFailed = false;
    this.showOffset = 0;
    this.showLoading = true;
    this.showFailed = false;
    try {
      const page: SpotifyEpisodePage | null =
        await this.source().fetchShowEpisodes(show.id, show.name, 0, 20);
      if (page !== null) {
        this.showEpisodes = page.episodes;
        this.showOffset = page.nextOffset;
        this.showHasMore = page.hasMore && page.episodes.length > 0;
      } else {
        this.showFailed = true;
      }
    } catch (e) {
      this.showFailed = true;
    }
    this.showLoading = false;
  }

  private async loadMoreShow(force: boolean = false): Promise<void> {
    const show = this.selectedShow;
    if (show === null || this.showLoadingMore || !this.showHasMore) return;
    if (this.showMoreFailed && !force) return;
    this.showLoadingMore = true;
    try {
      const page = await this.source().fetchShowEpisodes(show.id, show.name, this.showOffset, 20);
      if (page !== null) {
        const merged: SpotifyEpisode[] = this.showEpisodes.slice();
        for (let i = 0; i < page.episodes.length; i++) {
          const ep = page.episodes[i];
          if (!merged.some((x: SpotifyEpisode) => x.id === ep.id)) merged.push(ep);
        }
        this.showEpisodes = merged;
        this.showOffset = page.nextOffset;
        this.showHasMore = page.hasMore && page.episodes.length > 0;
        this.showMoreFailed = false;
      } else {
        this.showMoreFailed = true;
      }
    } catch (e) {
      this.showMoreFailed = true;
    }
    this.showLoadingMore = false;
  }

  private async doSearch(nextOffset: number): Promise<void> {
    const q = this.query.trim();
    if (q.length === 0 || this.searching) return;
    this.searching = true;
    try {
      const r: SpotifySearchResult | null = await this.source().search(q, nextOffset);
      if (r !== null) {
        if (nextOffset === 0) {
          this.searchShows = r.shows;
          this.searchEpisodes = r.episodes;
        } else {
          const mergedShows: SpotifyShow[] = this.searchShows.slice();
          for (let i = 0; i < r.shows.length; i++) {
            const s = r.shows[i];
            if (!mergedShows.some((x: SpotifyShow) => x.id === s.id)) mergedShows.push(s);
          }
          this.searchShows = mergedShows;
          const mergedEps: SpotifyEpisode[] = this.searchEpisodes.slice();
          for (let i = 0; i < r.episodes.length; i++) {
            const ep = r.episodes[i];
            if (!mergedEps.some((x: SpotifyEpisode) => x.id === ep.id)) mergedEps.push(ep);
          }
          this.searchEpisodes = mergedEps;
        }
        this.searchOffset = r.nextOffset;
        this.searchHasMore = r.hasMore;
      }
    } catch (e) {
      Log.w('Spotify', 'search failed');
    }
    this.searched = true;
    this.searching = false;
  }

  private authorize(): void {
    const st = this.store();
    st.saveClientId(this.clientId);
    const req: SpotifyAuthRequest | null = this.source().beginAuth();
    if (req === null) {
      this.loginError = true;
      return;
    }
    st.savePending(req.verifier, req.state);
    this.loginError = false;
    this.loggingIn = true;
    if (!this.openUrl(req.url)) {
      this.loggingIn = false;
      this.loginError = true;
    }
  }

  private openUrl(url: string): boolean {
    if (url.length === 0) return false;
    try {
      const ctx = this.getUIContext().getHostContext();
      if (ctx === null || ctx === undefined) return false;
      (ctx as ESObject).startAbility({
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: url
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  private logout(): void {
    this.store().clear();
    this.auth = null;
    this.feed = [];
    this.saved = [];
    this.selectedShow = null;
    this.showEpisodes = [];
    this.pane = 0;
  }

  private displayNameOf(): string {
    const a = this.auth;
    if (a === null) return '';
    return a.displayName.length > 0 ? a.displayName : a.userId;
  }

  private titleOf(): string {
    const s = this.selectedShow;
    return s !== null ? s.name : L.s('lib_spotify');
  }

  @Builder
  topAction() {
    if (this.auth !== null && this.selectedShow === null) {
      Text(L.s('spotify_logout'))
        .fontSize(TypeScale.labelLarge * this.fontScale)
        .fontColor(this.scheme.primary)
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .onClick(() => this.logout())
    }
  }

  @Builder
  loginPane() {
    Scroll() {
      Column({ space: 12 }) {
        Text(L.s('spotify_login_desc'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .width('100%')
        TextInput({ placeholder: L.s('spotify_client_id_label'), text: this.clientId })
          .fontSize(TypeScale.body * this.fontScale)
          .fontColor(this.scheme.onBackground)
          .width('100%')
          .onChange((v: string) => { this.clientId = v; })
        Text(L.s('spotify_redirect_hint'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .width('100%')
        Button(this.loggingIn ? L.s('spotify_login_waiting') : L.s('spotify_login_button'))
          .fontSize(TypeScale.label * this.fontScale)
          .enabled(!this.loggingIn)
          .onClick(() => this.authorize())
        if (this.loginError) {
          Text(L.s('spotify_login_failed'))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.error)
            .width('100%')
        }
      }
      .width('100%')
      .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 16 })
      .alignItems(HorizontalAlign.Start)
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  paneTabs() {
    Row({ space: 18 }) {
      ForEach([L.s('spotify_tab_feed'), L.s('spotify_tab_saved'), L.s('spotify_tab_search')],
        (label: string, i: number) => {
          Text(label)
            .fontSize(TypeScale.label * this.fontScale)
            .fontColor(this.pane === i ? this.scheme.primary : this.scheme.onSurfaceVariant)
            .onClick(() => { this.pane = i; })
        }, (label: string) => label)
    }
    .width('100%')
    .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 12, bottom: 6 })
  }

  @Builder
  episodeList(list: SpotifyEpisode[], footer: number) {
    List({ space: 0 }) {
      ForEach(list, (ep: SpotifyEpisode) => {
        ListItem() {
          Column({ space: 2 }) {
            Text(ep.title)
              .fontSize(TypeScale.body * this.fontScale)
              .fontColor(this.scheme.onBackground)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            Row({ space: 8 }) {
              if (ep.showName.length > 0) {
                Text(ep.showName)
                  .fontSize(TypeScale.caption * this.fontScale)
                  .fontColor(this.scheme.onSurfaceVariant)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              if (ep.releaseDate.length > 0) {
                Text(ep.releaseDate)
                  .fontSize(TypeScale.caption * this.fontScale)
                  .fontColor(this.scheme.onSurfaceVariant)
              }
            }.width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
          .width('100%')
          .onClick(() => { this.openUrl(ep.externalUrl); })
        }
      }, (ep: SpotifyEpisode) => ep.id)
      if (footer === 1 && (this.showLoadingMore || this.showMoreFailed || this.showHasMore)) {
        ListItem() {
          Column() {
            if (this.showLoadingMore) {
              LoadingProgress().width(22).height(22).color(this.scheme.primary)
            } else if (this.showMoreFailed) {
              Text(L.s('action_retry'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => this.loadMoreShow(true))
            } else {
              Text(L.s('bili_more'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .onClick(() => this.loadMoreShow(true))
            }
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
        }
      }
    }
    .scrollBar(BarState.Off)
    .contentEndOffset(this.bottomPad)
    .onReachEnd(() => {
      if (footer === 1) this.loadMoreShow();
    })
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  showList(list: SpotifyShow[]) {
    List({ space: 0 }) {
      ForEach(list, (show: SpotifyShow) => {
        ListItem() {
          Column({ space: 2 }) {
            Text(show.name)
              .fontSize(TypeScale.body * this.fontScale)
              .fontColor(this.scheme.onBackground)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            if (show.publisher.length > 0) {
              Text(show.publisher)
                .fontSize(TypeScale.caption * this.fontScale)
                .fontColor(this.scheme.onSurfaceVariant)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
          }
          .alignItems(HorizontalAlign.Start)
          .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
          .width('100%')
          .onClick(() => { this.openShow(show); })
        }
      }, (show: SpotifyShow) => show.id)
    }
    .scrollBar(BarState.Off)
    .contentEndOffset(this.bottomPad)
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  savedPane() {
    Column() {
      if (this.savedLoading && this.saved.length === 0) {
        LoadingProgress().width(28).height(28).color(this.scheme.primary)
      } else if (this.savedFailed && this.saved.length === 0) {
        Text(L.s('action_retry'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.scheme.primary)
          .padding(16)
          .onClick(() => { this.loadSaved(); })
      } else if (this.saved.length === 0) {
        Text(L.s('spotify_saved_empty'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .padding(16)
      } else {
        List({ space: 0 }) {
          ForEach(this.saved, (show: SpotifyShow) => {
            ListItem() {
              Column({ space: 2 }) {
                Text(show.name)
                  .fontSize(TypeScale.body * this.fontScale)
                  .fontColor(this.scheme.onBackground)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                if (show.publisher.length > 0) {
                  Text(show.publisher)
                    .fontSize(TypeScale.caption * this.fontScale)
                    .fontColor(this.scheme.onSurfaceVariant)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                }
              }
              .alignItems(HorizontalAlign.Start)
              .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 10 })
              .width('100%')
              .onClick(() => { this.openShow(show); })
            }
          }, (show: SpotifyShow) => show.id)
          if (this.savedLoadingMore || this.savedMoreFailed || this.savedHasMore) {
            ListItem() {
              Column() {
                if (this.savedLoadingMore) {
                  LoadingProgress().width(22).height(22).color(this.scheme.primary)
                } else if (this.savedMoreFailed) {
                  Text(L.s('action_retry'))
                    .fontSize(TypeScale.label * this.fontScale)
                    .fontColor(this.scheme.primary)
                    .onClick(() => this.loadMoreSaved(true))
                } else {
                  Text(L.s('bili_more'))
                    .fontSize(TypeScale.label * this.fontScale)
                    .fontColor(this.scheme.primary)
                    .onClick(() => this.loadMoreSaved(true))
                }
              }
              .width('100%')
              .padding({ top: 12, bottom: 12 })
            }
          }
        }
        .scrollBar(BarState.Off)
        .contentEndOffset(this.bottomPad)
        .onReachEnd(() => { this.loadMoreSaved(); })
        .layoutWeight(1)
        .width('100%')
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  feedPane() {
    Column() {
      Row() {
        Blank()
        Text(L.s('spotify_refresh'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.scheme.primary)
          .padding({ left: 16, right: Metrics.pagePadding, top: 8, bottom: 8 })
          .onClick(() => { if (!this.feedLoading) this.loadFeed(); })
      }
      .width('100%')
      if (this.feedLoading && this.feed.length === 0) {
        LoadingProgress().width(28).height(28).color(this.scheme.primary)
      } else if (this.feedFailed && this.feed.length === 0) {
        Text(L.s('action_retry'))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.scheme.primary)
          .padding(16)
          .onClick(() => { this.loadFeed(); })
      } else if (this.feed.length === 0) {
        Text(L.s('spotify_feed_empty'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .padding(16)
      } else {
        this.episodeList(this.feed, 0)
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  searchPane() {
    Column() {
      Stack({ alignContent: Alignment.End }) {
        TextInput({ placeholder: L.s('spotify_search_hint'), text: this.query })
          .fontSize(TypeScale.body * this.fontScale)
          .width('100%')
          .padding({ right: 48 })
          .onChange((v: string) => { this.query = v; })
          .onSubmit(() => this.doSearch(0))
        Button() {
          Glyph({ symbol: Sym.search, dim: 20, color: this.scheme.primary })
        }
        .type(ButtonType.Circle)
        .backgroundColor(Color.Transparent)
        .width(36).height(36)
        .margin({ right: 4 })
        .enabled(this.query.trim().length > 0 && !this.searching)
        .accessibilityText(L.s('bili_search_action'))
        .onClick(() => this.doSearch(0))
      }
      .width('100%')
      .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, bottom: 8 })

      if (this.searching && this.searchShows.length === 0 && this.searchEpisodes.length === 0) {
        LoadingProgress().width(28).height(28).color(this.scheme.primary)
      } else if (this.searched && this.searchShows.length === 0 && this.searchEpisodes.length === 0) {
        Text(L.s('spotify_search_empty'))
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .padding(16)
      } else {
        List({ space: 0 }) {
          if (this.searchShows.length > 0) {
            ListItem() {
              Text(L.s('spotify_tab_saved'))
                .fontSize(TypeScale.caption * this.fontScale)
                .fontColor(this.scheme.onSurfaceVariant)
                .width('100%')
                .padding({ left: Metrics.pagePadding, top: 10, bottom: 4 })
            }
            ForEach(this.searchShows, (show: SpotifyShow) => {
              ListItem() {
                Column({ space: 2 }) {
                  Text(show.name)
                    .fontSize(TypeScale.body * this.fontScale)
                    .fontColor(this.scheme.onBackground)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  if (show.publisher.length > 0) {
                    Text(show.publisher)
                      .fontSize(TypeScale.caption * this.fontScale)
                      .fontColor(this.scheme.onSurfaceVariant)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 8, bottom: 8 })
                .width('100%')
                .onClick(() => { this.openShow(show); })
              }
            }, (show: SpotifyShow) => `s-${show.id}`)
          }
          if (this.searchEpisodes.length > 0) {
            ListItem() {
              Text(L.s('spotify_episodes'))
                .fontSize(TypeScale.caption * this.fontScale)
                .fontColor(this.scheme.onSurfaceVariant)
                .width('100%')
                .padding({ left: Metrics.pagePadding, top: 10, bottom: 4 })
            }
            ForEach(this.searchEpisodes, (ep: SpotifyEpisode) => {
              ListItem() {
                Column({ space: 2 }) {
                  Text(ep.title)
                    .fontSize(TypeScale.body * this.fontScale)
                    .fontColor(this.scheme.onBackground)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  if (ep.showName.length > 0) {
                    Text(ep.showName)
                      .fontSize(TypeScale.caption * this.fontScale)
                      .fontColor(this.scheme.onSurfaceVariant)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 8, bottom: 8 })
                .width('100%')
                .onClick(() => { this.openUrl(ep.externalUrl); })
              }
            }, (ep: SpotifyEpisode) => `e-${ep.id}`)
          }
          if (this.searchHasMore) {
            ListItem() {
              Text(L.s('bili_more'))
                .fontSize(TypeScale.label * this.fontScale)
                .fontColor(this.scheme.primary)
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: 12, bottom: 12 })
                .onClick(() => { this.doSearch(this.searchOffset); })
            }
          }
        }
        .scrollBar(BarState.Off)
        .contentEndOffset(this.bottomPad)
        .layoutWeight(1)
        .width('100%')
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  build() {
    Column() {
      TopBar({
        scheme: this.scheme,
        fontScale: this.fontScale,
        title: this.titleOf(),
        onBack: () => {
          if (this.selectedShow !== null) this.selectedShow = null;
          else this.onBack();
        },
        action: () => { this.topAction() }
      })

      if (this.auth === null) {
        this.loginPane()
      } else {
        Text(this.displayNameOf())
          .fontSize(TypeScale.caption * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
          .width('100%')
          .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 2 })
        if (this.selectedShow === null) {
          this.paneTabs()
          Text(L.s('spotify_open_hint'))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
            .width('100%')
            .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, bottom: 4 })
        }

        if (this.selectedShow !== null) {
          if (this.showLoading) {
            LoadingProgress().width(28).height(28).color(this.scheme.primary)
              .margin({ top: 24 })
          } else if (this.showFailed) {
            Text(L.s('action_retry'))
              .fontSize(TypeScale.label * this.fontScale)
              .fontColor(this.scheme.primary)
              .padding(16)
              .onClick(() => {
                const s = this.selectedShow;
                if (s !== null) this.openShow(s);
              })
          } else if (this.showEpisodes.length === 0) {
            Text(L.s('spotify_episodes_empty'))
              .fontSize(TypeScale.caption * this.fontScale)
              .fontColor(this.scheme.onSurfaceVariant)
              .padding(16)
          } else {
            this.episodeList(this.showEpisodes, 1)
          }
        } else if (this.pane === 0) {
          this.feedPane()
        } else if (this.pane === 1) {
          this.savedPane()
        } else {
          this.searchPane()
        }
      }
    }
    .width('100%')
    .height('100%')
  }
}
