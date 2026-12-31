import fs from '@ohos.file.fs';
import { isMusic } from '../net/Audius';
import { minutesNeeded } from '../util/TimeBudget';
import { TAG_INBOX, playInboxEpisode } from '../playback/InboxPlayback';
import { Features } from '../Features';
import { Files } from '../util/Files';
import { BackupManager } from '../store/BackupManager';
import type common from '@ohos.app.ability.common';
import { Scheme } from '../theme/Theme';
import { L } from '../util/L';
import { LengthMetrics } from '@kit.ArkUI';
import { InboxReading, readingKey, inboxPrefixCount } from '../store/InboxReading';
import { JsonFile } from '../store/JsonFile';
import { Episode, Podcast, HistoryEntry } from '../model/Models';
import { AppContainer } from '../AppContainer';
import { SubscriptionStore, HistoryStore } from '../store/Stores';
import { InboxStore } from '../store/InboxStore';
import { PlayerController } from '../playback/PlayerController';
import { ScreenHeader, EmptyHint, LoadingBox } from './Widgets';
import { EpisodeListItem, PlayModeButton, EpisodeBatchBar, BATCH_BAR_GAP, BATCH_AVOID, batchEnqueueAndToast } from './Components';
import { Log } from '../util/Logger';

interface FitEntry {
  episode: Episode;
  minutes: number;
  rate: number;
}

/// 顶层「追更」页 = 标题栏 + 全部订阅的**全部单集**(2026-10-10 起 store 内存侧不再截断)。
/// 对应 Android `InboxScreen.kt` 的 `FeedScreen` + `InboxBody`。
///
/// 为什么从音阁的一个分段提上来:内容是"订阅频道播过的集",是每天打开 App 要看的第一眼,
/// 原先却埋在音阁六个分段里、要靠横滑才够得着。
///
/// 发现页的最新更新只显示三条，播放时与这里使用同一份 InboxStore 和 TAG_INBOX。
///
/// 渲染规模:这里用的是 `List` + `ForEach` 而不是 `LazyForEach`。看着像 bug,但
/// **H137 那一条已经用真机否掉过"ForEach 会整表实化"** —— 1400 句稿的逐字稿页 `dumpLayout`
/// 只数到 15 个稿行节点,即 `List` 里的 `ForEach` 只建可见行。所以几千行不需要引入工程内
/// 0 先例的 `LazyForEach`;真机若在这页量出与节点数不符的成本,再按那一页重算(判据写进 ROADMAP)。
@Component
export struct FeedPage {
  @Prop shortcut: boolean = false;
  onReturn?: () => void;
  onSettings?: () => void;
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  onDiscover: () => void = () => {};
  onSubscribed: () => void = () => {};
  @State importing: boolean = false;
  /// 底部栏悬浮,列表要让出的空间(与音阁/发现同一口径,Index 算好传入)
  @Prop bottomPad: number = 0;
  /// 作为音阁子页内嵌时置 true:标题与播放模式按钮由子页 TopBar 承担,本页不再画页头。
  @Prop subPage: boolean = false;
  /**
   * 双击底部「追更」格回顶的触发器(Index 递增,见那里的 `onTabBarClick`)。
   * 只认"变了":首次挂载时 `@Watch` 不会回调,所以不需要挡第一趟。
   */
  @Prop @Watch('onScrollTopToken') scrollTopToken: number = 0;
  /// 滚动量交给外壳,由它决定播放条收不收进底部栏(见 DiscoverPage 同名注释)
  onScrollDy: (dy: number, st: ScrollState) => void = () => {};
  /**
   * store 一律 `@ObjectLink` 接收,不要退回 `this.app.xxx` 直读 ——
   * 裸对象字段变了界面不重渲(这条坑记在 H26 / H27,音阁那四处交互就是它)。
   */
  @ObjectLink player: PlayerController;
  // 也接收页面外发起的刷新，浏览中不主动回顶。
  @ObjectLink @Watch('onInboxChanged') inbox: InboxStore;
  /**
   * 订阅集变了就重聚合(与 Android `LaunchedEffect(subs)` 同一口径)。
   * 没有这一笔,退订/新订后追更会继续摆着"已退订那一档的单集",直到用户手动下拉 ——
   * 装机实测就是这么摆着的(2026-11-09)。`refreshIfStale` 自带签名判断与防重入,重复触发无害。
   */
  @ObjectLink @Watch('onSubscriptionsChanged') subscriptions: SubscriptionStore;
  @ObjectLink @Watch('onHistoryChanged') history: HistoryStore;
  @Prop @Watch('readSession') active: boolean = false;
  @State rows: Episode[] = [];
  @State boundary: number = 0;
  @State unheard: boolean = false;
  @State feed: string = '';
  private previous: Record<string, string> = {};
  private saved: Record<string, string> = {};
  private readonly readingFile: string = 'inbox_reading.json';
  onPlayEpisode: (e: Episode, queue: Episode[], tag: string) => void = () => {};
  /**
   * 点封面进这一集所属的频道页。外壳(Index 的三个 tab 那一支)传 `openPodcastByFeed`。
   *
   * ⚠️ 与行上的 `showChannelJump` **成对传**:ArkTS 没有 Android 那个 CompositionLocal,
   * 判据只能写成"开关 + 动作"两个 prop,只开不给就是"看着能点、点了没反应"的假封面。
   */
  onOpenChannel: (feedUrl: string) => void = () => {};

  /**
   * 多选(批量加入待播)的已选集合。**放在这一层而不是行里** —— 「全选」要能一次改整列,
   * 作用域本来就是整列(与 Android `InboxBody` 的 `picked` 同位)。
   *
   * ⚠️ **只走整体替换**(`this.picked = new Set(...)`),不许 `this.picked.add(...)`:
   * ArkUI V1 对 `@State` 上的 Set 是否观察其方法调用没有可靠口径,而赋值一定触发重渲。
   * Android 那份本来就是 immutable Set 的整体替换,两边同形。
   */
  @State picked: Set<string> = new Set();

  private app: AppContainer = AppContainer.get();
  private scroller: Scroller = new Scroller();
  private firstIndex: number = 0;
  @State pendingCount: number = 0;

  private reveal(): void {
    this.updateRows(true, true);
    this.scroller.scrollEdge(Edge.Top);
  }

  readSession(): void {
    if (!this.active) return;
    this.previous = this.saved;
    this.updateRows(true, true);
  }

  onHistoryChanged(): void {
    if (this.unheard && this.active) this.updateRows(false);
  }

  private updateRows(save: boolean, reveal: boolean = false): void {
    const heard = new Set<string>();
    if (this.unheard) {
      for (const h of this.history.history) {
        if (h.played || h.positionMs > 0) heard.add(h.episode.id);
      }
    }
    const reading = new InboxReading(this.inbox.episodes, this.previous, this.feed, heard);
    const leading = this.picked.size === 0 ? 1 : 0;
    const index = this.firstIndex - leading;
    const anchor = !reveal && index >= 0 && index < this.rows.length ? this.rows[index].id : '';
    const count = !reveal && (anchor.length > 0 || this.pendingCount > 0)
      ? inboxPrefixCount(this.rows, reading.rows) : 0;
    const rows = count > 0 ? reading.rows.slice(count) : reading.rows;
    const target = anchor ? rows.findIndex((e: Episode) => e.id === anchor) : -1;
    const rect = target >= 0 && target !== index ? this.scroller.getItemRect(this.firstIndex) : null;
    this.pendingCount = count;
    this.rows = rows;
    this.boundary = Math.max(0, reading.boundary - count);
    if (rect !== null && rect.height > 0) {
      this.scroller.scrollToIndex(target + leading, false, ScrollAlign.START, {
        extraOffset: LengthMetrics.vp(-rect.y)
      });
    }
    if (!save || !this.active || count > 0) return;
    const next: Record<string, string> = {};
    for (const p of this.subscriptions.subscriptions) {
      const key = readingKey(p.feedUrl);
      const head = reading.heads[key] ?? this.saved[key];
      if (head) next[key] = head;
    }
    this.saved = next;
    JsonFile.writeJsonDebounced(this.readingFile, next);
  }

  private filter(url: string, unheard: boolean): void {
    this.feed = url;
    this.unheard = unheard;
    this.updateRows(true, true);
    this.scroller.scrollEdge(Edge.Top);
  }

  aboutToAppear(): void {
    this.saved = (JsonFile.readObject(this.readingFile) ?? {}) as Record<string, string>;
    this.readSession();
    // 进页即按需刷新(订阅集未变则跳过,避免切 tab 反复全量刷)。
    // 原先这笔刷新挂在**音阁**的 aboutToAppear 上,因为那时「最新」是音阁的第 2 段;
    // 段搬成页之后,刷新跟着这一页走 —— 冷启动不建这页就不会发请求。
    this.refreshInbox(false);
  }

  onInboxChanged(): void {
    if (this.active) this.updateRows(true);
  }

  /// 订阅集变了 → 重聚合(理由见 [subscriptions] 字段注释)。
  onSubscriptionsChanged(): void {
    if (!this.subscriptions.subscriptions.some((p: Podcast) => p.feedUrl === this.feed)) this.feed = '';
    if (this.active) this.updateRows(true);
    if (this.subscriptions.subscriptions.length > 0) this.onSubscribed();
    else this.picked = new Set<string>();
    this.refreshInbox(false);
  }

  /// 刷新。loading 状态由 store 自己持有(inbox.refreshing):
  /// 若用本地标志,被重入拒绝的那次调用会把转圈提前关掉——Android 上踩过这个坑。
  private async refreshInbox(force: boolean): Promise<void> {
    const subs = this.subscriptions.subscriptions;
    if (subs.length === 0 && this.inbox.episodes.length === 0) return;
    if (force) await this.inbox.refresh(subs, this.app.repository);
    else await this.inbox.refreshIfStale(subs, this.app.repository);
    Log.i('Feed', `追更:当前 ${this.inbox.episodes.length} 条`);
  }

  /// 双击底部「追更」→ 回顶(见 [scrollTopToken])。
  onScrollTopToken(): void {
    this.reveal();
  }

  @Builder
  showMenu() {
    Menu() {
      MenuItem({ content: L.s('inbox_show_all') }).onClick(() => this.filter('', false))
      ForEach(this.subscriptions.subscriptions, (p: Podcast) => {
        MenuItem({ content: p.title }).onClick(() => this.filter(p.feedUrl, this.unheard))
      }, (p: Podcast) => p.feedUrl)
    }
  }

  private filterTitle(): string {
    return this.subscriptions.subscriptions.find((p: Podcast) => p.feedUrl === this.feed)?.title ?? L.s('inbox_filter');
  }

  @Builder
  filters() {
    Row({ space: 8 }) {
      Button(L.s('inbox_all')).fontSize(14 * this.fontScale)
        .backgroundColor(!this.unheard && !this.feed ? this.scheme.primaryContainer : this.scheme.surfaceVariant)
        .fontWeight(!this.unheard && !this.feed ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(!this.unheard && !this.feed ? this.scheme.onPrimary : this.scheme.onSurfaceVariant)
        .onClick(() => this.filter('', false))
      Button(L.s('inbox_unheard')).fontSize(14 * this.fontScale)
        .backgroundColor(this.unheard ? this.scheme.primaryContainer : this.scheme.surfaceVariant)
        .fontWeight(this.unheard ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.unheard ? this.scheme.onPrimary : this.scheme.onSurfaceVariant)
        .onClick(() => this.filter(this.feed, !this.unheard))
      Button(this.filterTitle()).fontSize(14 * this.fontScale).layoutWeight(1)
        .backgroundColor(this.feed ? this.scheme.primaryContainer : this.scheme.surfaceVariant)
        .fontWeight(this.feed ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.feed ? this.scheme.onPrimary : this.scheme.onSurfaceVariant)
        .bindMenu(this.showMenu())
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @State showBudget: boolean = false;
  @State minutes: number = 18;
  @State offlineOnly: boolean = false;
  private complete: Set<string> = new Set<string>();

  private openBudget(): void {
    this.minutes = 18;
    this.offlineOnly = false;
    this.complete.clear();
    for (const row of this.app.downloads.downloads) {
      try {
        const stat = fs.statSync(row.localPath);
        if (stat.isFile() && stat.size > 0) this.complete.add(row.episode.id);
      } catch (_) {
        // 文件可能已被系统移除。
      }
    }
    this.showBudget = true;
  }

  private fits(): FitEntry[] {
    const all = this.inbox.episodes.slice();
    const prior = new Map<string, HistoryEntry>();
    for (const h of this.history.history) {
      prior.set(h.episode.id, h);
      all.push(h.episode);
    }
    for (const e of this.player.userQueue) all.push(e);
    for (const d of this.app.downloads.downloads) all.push(d.episode);
    const seen = new Set<string>();
    const matches: FitEntry[] = [];
    for (const e of all) {
      if (seen.has(e.id) || e.isLive || (this.offlineOnly && !this.complete.has(e.id))) continue;
      seen.add(e.id);
      const h = prior.get(e.id);
      if (h?.played) continue;
      const active = this.player.current?.id === e.id;
      const pos = active ? this.player.positionMs : (h?.positionMs ?? 0);
      const known = active && this.player.durationMs > 0 ? this.player.durationMs : (h?.durationMs ?? 0);
      const rate = isMusic(e) ? 1 : this.player.speed;
      const need = minutesNeeded(known > 0 ? known : e.durationSec * 1000, pos, rate, this.minutes);
      if (need > 0) matches.push({ episode: e, minutes: need, rate: rate });
    }
    return matches.sort((a: FitEntry, b: FitEntry) => a.minutes - b.minutes);
  }

  @Builder
  fitPanel() {
    Column({ space: 12 }) {
      Row() {
        Text(L.s('fit_time')).layoutWeight(1).fontWeight(FontWeight.Medium).fontColor(this.scheme.onBackground)
        Button(L.s('fit_clear')).backgroundColor(this.scheme.surfaceVariant).fontColor(this.scheme.primary).onClick(() => { this.showBudget = false; })
      }
      Row({ space: 10 }) {
        Text(L.s('fit_have') + ' ' + this.minutes.toString() + ' ' + L.s('fit_mins'))
          .fontColor(this.scheme.onBackground).layoutWeight(1)
        Button('−', { type: ButtonType.Circle }).width(44).height(44).fontSize(21)
          .backgroundColor(this.scheme.surfaceVariant).fontColor(this.scheme.primary)
          .accessibilityText('− 1 ' + L.s('fit_mins'))
          .enabled(this.minutes > 1).onClick(() => { this.minutes--; })
        Button('+', { type: ButtonType.Circle }).width(44).height(44).fontSize(21)
          .backgroundColor(this.scheme.surfaceVariant).fontColor(this.scheme.primary)
          .accessibilityText('+ 1 ' + L.s('fit_mins'))
          .enabled(this.minutes < 180).onClick(() => { this.minutes++; })
      }
      Slider({ value: this.minutes, min: 1, max: 180, step: 1 })
        .trackColor(this.scheme.surfaceVariant).selectedColor(this.scheme.primary).blockColor(this.scheme.primary)
        .accessibilityText(this.minutes.toString() + ' ' + L.s('fit_mins'))
        .onChange((v: number) => { this.minutes = Math.round(v); })
      Row() {
        Text(L.s('fit_offline')).layoutWeight(1).fontColor(this.scheme.onBackground)
        Toggle({ type: ToggleType.Switch, isOn: this.offlineOnly }).selectedColor(this.scheme.primary)
          .onChange((v: boolean) => { this.offlineOnly = v; })
      }
      this.fitResults(this.fits())
    }.width('100%').height('100%').padding(20)
  }

  @Builder
  fitResults(matches: FitEntry[]) {
    Text(L.s('fit_count') + ' · ' + matches.length.toString() + '   ' + this.player.speed.toString() + '×')
      .fontColor(this.scheme.primary)
    if (matches.length === 0) {
      Text(L.s('fit_empty')).fontColor(this.scheme.onSurfaceVariant)
    }
    List() {
      ForEach(matches, (row: FitEntry) => {
        ListItem() {
          Column({ space: 6 }) {
            Text(row.episode.title).fontColor(this.scheme.onBackground).fontWeight(FontWeight.Medium)
            Text(row.episode.podcastTitle).fontColor(this.scheme.onSurfaceVariant).fontSize(13)
            Text(L.s('fit_need') + ' ' + row.minutes.toString() + ' ' + L.s('fit_mins') + ' · ' + row.rate.toString() + '×')
              .fontColor(this.scheme.primary)
          }.alignItems(HorizontalAlign.Start).width('100%').padding(12).onClick(() => {
            if (this.player.current?.id !== row.episode.id || !this.player.isPlaying) {
              this.player.playOrToggle(row.episode, [row.episode]);
            }
            this.showBudget = false;
          })
        }
      }, (row: FitEntry) => row.episode.id + '/' + row.minutes.toString() + '/' + row.rate.toString())
    }.scrollBar(BarState.Off).layoutWeight(1).width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        if (!this.subPage) {
          ScreenHeader({ onReturn: this.onReturn, onSettings: this.onSettings, shortcut: this.shortcut,
            scheme: this.scheme,
            fontScale: this.fontScale,
            title: L.s('nav_feed'),
            notice: this.pendingCount > 0 && this.picked.size === 0 ? L.f('inbox_new_above', this.pendingCount) : '',
            onNotice: () => this.reveal(),
            // 标题栏右端这颗是**本列的播放模式按钮**。它原先挂在音阁分段条的右端,
            // 搬家不能把功能搬丢:三态图标与点击口径与频道主页、收藏、下载共用同一颗
            // (`Components.PlayModeButton`)。
            action: () => { this.modeAction() }
          })
        }

        if (this.picked.size === 0) {
          Button(L.s('fit_time')).fontColor(this.scheme.primary).backgroundColor(this.scheme.surface)
            .margin({ bottom: 6 }).onClick(() => this.openBudget())
            .bindSheet($$this.showBudget, this.fitPanel(), { showClose: false,
              height: SheetSize.LARGE, backgroundColor: this.scheme.surface
            })
        }
        Refresh({ refreshing: this.inbox.refreshing }) {
          Column() {
            if (this.subscriptions.subscriptions.length === 0) {
              this.startListening()
            } else if (this.inbox.episodes.length === 0) {
              if (this.inbox.refreshing) {
                LoadingBox({ scheme: this.scheme, fontScale: this.fontScale })
              } else {
                EmptyHint({ scheme: this.scheme, fontScale: this.fontScale, text: L.s('empty_inbox') })
              }
            } else {
              List({ scroller: this.scroller }) {
                if (this.picked.size === 0) {
                  ListItem() { this.filters() }
                }
                if (this.rows.length === 0) {
                  ListItem() {
                    Column({ space: 12 }) {
                      Text(L.s('inbox_filter_empty')).fontSize(15 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
                      Button(L.s('inbox_show_all')).fontColor(this.scheme.onPrimary).backgroundColor(this.scheme.primaryContainer)
                        .onClick(() => this.filter('', false))
                    }.width('100%').padding(24)
                  }
                }
                ForEach(this.rows, (e: Episode, index: number) => {
                  ListItem() {
                    Column() {
                      EpisodeListItem({
                        scheme: this.scheme, fontScale: this.fontScale, episode: e,
                        showPodcastTitle: true, compactDate: true,
                        isCurrent: this.player.current !== null && this.player.current.id === e.id,
                        isPlaying: this.player.isPlaying,
                        played: this.history.isPlayed(e.id),
                        onPlay: () => playInboxEpisode(e, this.rows, this.onPlayEpisode),
                        onPlayNext: () => { this.player.playNext(e); },
                        onEnqueue: () => { this.player.enqueue(e); },
                        showChannelJump: true, onOpenChannel: this.onOpenChannel,
                        showBatch: true,
                        onEnterSelection: () => { this.picked = new Set<string>([e.id]); },
                        selectionMode: this.picked.size > 0,
                        selected: this.picked.has(e.id),
                        onToggleSelect: () => this.togglePick(e.id)
                      })
                      if (index + 1 === this.boundary) {
                        Row({ space: 12 }) {
                          Divider().layoutWeight(1).color(this.scheme.outline)
                          Text(L.s('inbox_boundary')).fontSize(13 * this.fontScale).fontColor(this.scheme.primary)
                          Divider().layoutWeight(1).color(this.scheme.outline)
                        }.width('100%').padding(16)
                      }
                    }
                  }
                }, (e: Episode, index: number) => this.rowKey(e.id) + (index + 1 === this.boundary ? "|b" : ""))
              }
              .onScrollIndex((first: number) => { this.firstIndex = first; })
              .scrollBar(BarState.Off)
              // 顶部不再需要 CHIPS_RESERVE_H 占位行:那一层是给悬浮的**分段条**让位的,
              // 这一页没有分段条,页头已经把它压在下面。底部照旧让给玻璃栏。
              .contentEndOffset(this.endOffset())
              .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
              .width('100%').height('100%')
            }
          }
          .width('100%').height('100%')
        }
        .onRefreshing(() => { this.refreshInbox(true); })
        .layoutWeight(1)
      }
      .width('100%').height('100%')

      // 多选浮条。只在非选择态**不组合**(与各段"没内容就不摆动作"同一条规矩),
      // 落点与列表让位量的配对见 `BATCH_AVOID` 的注释 —— 两处都要进。
      if (this.picked.size > 0) {
        EpisodeBatchBar({
          scheme: this.scheme, fontScale: this.fontScale,
          picked: this.picked.size, total: this.rows.length,
          onSelectAll: () => this.pickAll(),
          onEnqueue: () => this.enqueuePicked(),
          onExit: () => { this.picked = new Set<string>(); }
        })
          .margin({ bottom: this.bottomPad + BATCH_BAR_GAP })
      }
    }
    .width('100%').height('100%')
  }

  /// 勾选 / 取消一条(整体替换,理由见 `picked` 的注释)。
  private togglePick(id: string): void {
    const next = new Set<string>(this.picked);
    if (next.has(id)) next.delete(id); else next.add(id);
    this.picked = next;
  }

  private pickAll(): void {
    const next = new Set<string>();
    this.rows.forEach((e: Episode) => next.add(e.id));
    this.picked = next;
  }

  /// 批量入队 → 提示 → 退出选择态。三步收在 `batchEnqueueAndToast` 里,四个列共用一份口径。
  private enqueuePicked(): void {
    batchEnqueueAndToast(this.getUIContext(), this.rows, this.picked);
    this.picked = new Set<string>();
  }

  /**
   * ⚠️ **key 必须带上勾选位**。`ForEach` 在 key 不变时**复用行、不重建**,于是
   * `selected` 这个 @Prop 就不会更新 —— 点勾选没反应。这条坑在本仓库踩过一次
   * (H113:音阁「就地标记已播完」不刷新,修法就是往 key 里拼那个渲染位)。
   */
  private rowKey(id: string): string {
    return `${id}|${this.picked.has(id) ? 1 : 0}`;
  }

  private endOffset(): number {
    return this.bottomPad + (this.picked.size > 0 ? BATCH_AVOID : 0);
  }

  private async importSubscriptions(): Promise<void> {
    if (!Features.CATALOG || this.importing) return;
    this.importing = true;
    try {
      const picked = await Files.pickText(this.getUIContext().getHostContext() as common.UIAbilityContext);
      if (picked.cancelled) return;
      const n = await BackupManager.importOpml(this.app, picked.text);
      this.getUIContext().getPromptAction().showToast({ message: L.f('opml_imported', n) });
    } finally {
      this.importing = false;
    }
  }

  @Builder
  startListening() {
    Scroll() {
      Column({ space: 12 }) {
        Text(L.s('inbox_start'))
          .fontSize(21 * this.fontScale).fontWeight(FontWeight.Medium)
          .fontColor(this.scheme.onBackground).textAlign(TextAlign.Center)
        Text(L.s('empty_inbox_nosubs'))
          .fontSize(15 * this.fontScale).fontColor(this.scheme.onSurfaceVariant)
          .textAlign(TextAlign.Center).margin({ bottom: 12 })
        Button(Features.CATALOG ? L.s('inbox_discover') : L.s('search_hint_url'))
          .fontSize(16 * this.fontScale).constraintSize({ minHeight: 48 })
          .backgroundColor(this.scheme.primaryContainer).fontColor(this.scheme.onPrimary)
          .onClick(() => this.onDiscover())
        if (Features.CATALOG) {
          Button(L.s('inbox_import')).fontSize(16 * this.fontScale)
            .constraintSize({ minHeight: 48 }).enabled(!this.importing)
            .backgroundColor(Color.Transparent).fontColor(this.scheme.primary)
            .border({ color: this.scheme.primary, width: 1 })
            .onClick(() => { this.importSubscriptions(); })
          if (this.importing) {
            LoadingProgress().width(24).height(24).color(this.scheme.primary)
          }
        }
      }.width('100%').padding(24)
    }.scrollBar(BarState.Off).width('100%').height('100%').padding({ bottom: this.bottomPad })
  }

  @Builder
  modeAction() {
    if (this.subscriptions.subscriptions.length > 0 && this.inbox.episodes.length > 0) {
      PlayModeButton({ inHeader: true, scheme: this.scheme, player: this.player, tag: TAG_INBOX })
    }
  }
}
