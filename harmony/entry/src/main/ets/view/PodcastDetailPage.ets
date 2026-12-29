import { NavigationPin } from './NavigationPin';
import { channelKey } from '../store/NavigationObjects';
import { Scheme, TypeScale, Metrics } from '../theme/Theme';
import { L } from '../util/L';
import { Podcast, Episode, FeedResult } from '../model/Models';
import { AppContainer } from '../AppContainer';
import { Http } from '../net/Http';
import { SubscriptionStore, HistoryStore } from '../store/Stores';
import { ListenStatsStore } from '../store/ListenStatsStore';
import { DownloadManager, DownloadResult } from '../playback/DownloadManager';
import { PlayerController } from '../playback/PlayerController';
import { TopBar, EmptyHint, LoadingBox, Artwork, Glyph, Sym } from './Widgets';
import {
  EpisodeListItem, PlayModeButton, formatListenDuration, ConfirmDialog, ConfirmSpec,
  FeedAuthDialog, FeedAuthSpec,
  EpisodeBatchBar, BATCH_BAR_GAP, BATCH_AVOID, batchEnqueueAndToast
} from './Components';
import { formatCachedAt } from '../util/DateParse';
import { Log } from '../util/Logger';
import { SharePreview } from './SharePreview';
import { postcardText } from '../util/Postcard';
import { ChannelShareCard, snapshotToPng } from './MomentCard';
import type common from '@ohos.app.ability.common';

const RECENT_FEED_CACHE_MS = 60 * 1000;

/// 频道详情:头部(封面/标题/作者/集数/订阅/可展开简介/付费/赞助)+ 单集列表。
/// 对应 Android `PodcastDetailScreen.kt`。
@Component
export struct PodcastDetailPage {
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  @Prop seed: Podcast;                  // 列表点进来时已知的频道信息(先渲染,再用 RSS 补全)
  /**
   * 列表末尾让出的高度(= 悬浮播放条的 条高 + 它与避让区的缝)。
   *
   * 播放条在这一页是**浮层**(见 `Index` 的 podcast 分支),不再占自己那一行,
   * 所以末项要能滚到条子之上 —— 不给这个余量,最后一集就永远被压住。
   * 与三个 tab 页的 `bottomPad` 同一条口径(那边见 `DiscoverPage.contentEndOffset`)。
   */
  @Prop bottomPad: number = 0;
  @Prop root: boolean = false;
  onBack: () => void = () => {};
  onPlayEpisode: (e: Episode, queue: Episode[], tag: string) => void = () => {};

  @State loaded: Podcast | null = null;
  @State episodes: Episode[] = [];
  @State loading: boolean = false;
  @State failed: boolean = false;
  /// 失败原因:是否为平台级拦截(302 → HTML)。无缓存时据此选「数据源暂不可用」文案,
  /// 不能把被墙的源显示成「该节目暂无内容」——那会让用户以为源本身是空的。
  @State blocked: boolean = false;
  /// 非 0 表示当前内容来自磁盘缓存、联网刷新还没成功(值为缓存落盘时刻),
  /// 据此显示「离线内容 · 上次更新 X」。刷新成功置 0。
  @State staleAt: number = 0;
  /// 待确认的「删除某集下载」(非 null 即弹框),理由见 askDeleteDownload
  @State pendingDelete: ConfirmSpec | null = null;
  /// 私有订阅源的 401 挑战(非 null 即弹登录框),见 H253。
  @State authPrompt: FeedAuthSpec | null = null;
  private previousChallenge: ((feedUrl: string, failed: boolean) => void) | null = null;
  private installedChallenge: ((feedUrl: string, failed: boolean) => void) | null = null;
  @State descExpanded: boolean = false;
  @State sharing: boolean = false;
  @State branded: boolean = true;
  @State pulling: boolean = false;   // 下拉刷新指示器(Refresh 容器)
  /**
   * 多选(批量加入待播)的已选集合。**放在页面这一层而不是行里** —— 「全选」要能一次改整列,
   * 作用域本来就是整列(与追更 / 收藏 / 下载 / 历史四列同一口径)。
   *
   * ⚠️ **只走整体替换**(`this.picked = new Set(...)`),不许 `this.picked.add(...)`:
   * ArkUI V1 对 `@State` 上的 Set 是否观察方法调用没有可靠口径,而赋值一定触发重渲。
   */
  @State picked: Set<string> = new Set();
  private loadGeneration: number = 0;
  /**
   * 订阅态与下载态**直接从被观察的 store 读**,不再镜像成本地 @State。
   *
   * 原先用 `@State subscribed` 镜像 + `@State dlTick` 自增来"驱动重渲",其中 dlTick
   * **只写从不读** —— ArkUI 按依赖刷新,没有元素依赖它,自增触发不了任何重渲,
   * 下载态能变纯属被别的重渲蹭上。详见 H27。
   */
  @ObjectLink subscriptions: SubscriptionStore;
  @ObjectLink downloadManager: DownloadManager;
  @ObjectLink history: HistoryStore;
  @ObjectLink listenStats: ListenStatsStore;
  /// 单集行的"正在播放"高亮要读播放态。只做渲染 —— playNext/enqueue 那种纯写仍走 app.player。
  @ObjectLink player: PlayerController;

  private app: AppContainer = AppContainer.get();

  aboutToAppear(): void {
    this.claimAuthChallenge();
    this.load();
  }

  aboutToDisappear(): void {
    this.loadGeneration += 1;
    // 只撤自己挂上去的那一个(发现页可能压在下面,不能把它一起抹掉)。
    if (this.app.repository.authChallenge === this.installedChallenge) {
      this.app.repository.authChallenge = this.previousChallenge;
    }
  }

  /**
   * 认领本频道的 401。**按 feedUrl 过滤** —— 发现页可能同时挂着(它认自己那次 URL 搜索),
   * 两页各认各的,谁发起的谁弹框;不认领的那个直接返回,回调不会被他吞掉。
   */
  private claimAuthChallenge(): void {
    this.previousChallenge = this.app.repository.authChallenge;
    const claim = (feedUrl: string, failed: boolean): void => {
      if (this.app.repository.cleanUrl(this.seed.feedUrl) !== feedUrl) return;
      const cred = this.app.repository.credentialFor(feedUrl);
      this.authPrompt = new FeedAuthSpec(feedUrl, failed,
        cred === null ? '' : cred.username,
        (user: string, pass: string) => {
          this.app.repository.saveAuth(feedUrl, user, pass);
          this.load();
        });
    };
    this.installedChallenge = claim;
    this.app.repository.authChallenge = claim;
  }

  /// 下拉刷新:强制走网络,与 load() 的区别是**不清空已展示内容** ——
  /// 拉刷新时页面先清空再转圈,观感是「内容闪没了」;失败时沿用现状,
  /// 由 staleAt 标出「离线内容」。走同一把 generation 锁,页面退出后结果作废。
  private async refresh(): Promise<void> {
    const feedUrl = this.seed.feedUrl;
    if (feedUrl.length === 0) {
      this.pulling = false;
      return;
    }
    const generation = ++this.loadGeneration;
    let feed: FeedResult | null = null;
    try {
      // 下拉刷新是明确的用户动作:允许绕过平台拦截的短期熔断重试一次。
      feed = await this.app.repository.feed(feedUrl, null, true);
    } catch (_e) {
      Log.w('Detail', `刷新异常 host=${Http.host(feedUrl)}`);
    } finally {
      if (generation === this.loadGeneration) this.pulling = false;
    }
    if (generation !== this.loadGeneration || feedUrl !== this.seed.feedUrl) return;
    if (feed === null) {
      this.staleAt = this.app.repository.feedCachedAt(feedUrl);
      this.failed = this.episodes.length === 0;
      this.blocked = this.failed && this.app.repository.feedLastBlocked(feedUrl);
      // 失败必须有反馈,否则用户不知道这次下拉做成了没有;成功不加提示 ——
      // 列表内容更新本身可见(用户明确不要「已刷新」toast)
      this.showToast(L.s('refresh_failed'));
      Log.w('Detail', `刷新失败 host=${Http.host(feedUrl)},沿用现有内容`);
      return;
    }
    this.staleAt = 0;
    this.failed = false;
    this.applyFeed(feed, this.seed);
    Log.i('Detail', `刷新 "${this.display().title}" 共 ${feed.episodes.length} 集`);
  }

  private isSubscribed(): boolean {
    return this.subscriptions.isSubscribed(this.display().feedUrl);
  }

  /// 该集下载态:已下载 2 / 进行中 1 / 排队 0 / 未下载 3(用 3 表示"可下载")
  private dlState(id: string): number {
    const s = this.downloadManager.stateOf(id);
    if (s === null) return 3;   // 未下载 → 显示「下载」
    return s.state;
  }

  /// 本频道累计收听时长(频道键:feedUrl 优先,回退频道名)。
  private listenedMs(): number {
    return this.listenStats.listenedMsFor(this.channelKey());
  }

  /**
   * 频道键:feedUrl 优先,回退频道名 —— 听歌时长存的就是这个键(既有口径,不能改)。
   * 与 Android `PodcastDetailScreen` 的 `channelKey` 同式。
   */
  private channelKey(): string {
    const d = this.display();
    return d.feedUrl.length > 0 ? d.feedUrl : d.title;
  }

  /**
   * 这一列的身份:头部那颗模式按钮靠它读写**这一列自己的**播放模式,起播时也随
   * `playQueue` 传下去(装机日志里 `tag='…'` 读到的就是它)。
   * 用 feedUrl 而不是频道名 —— 同名频道不少,撞了名会把两家的设置串成一格。
   * 加前缀是为了**永不可能**撞上那三个列身份串("inbox"「追更」/ "fav" / "dl")。
   */
  private listTag(): string {
    return `podcast:${this.channelKey()}`;
  }

  private display(): Podcast {
    return this.loaded === null ? this.seed : this.loaded;
  }

  private async load(force: boolean = false): Promise<void> {
    const seed = this.seed;
    const feedUrl = seed.feedUrl;
    const generation = ++this.loadGeneration;
    this.loaded = null;
    this.episodes = [];
    this.staleAt = 0;
    this.failed = false;
    this.blocked = false;
    this.descExpanded = false;
    // 换频道(seed 切换 / 重新进入)时勾选集合一起清掉:留着会让「已选 N」指向上一档的单集
    this.picked = new Set<string>();
    if (feedUrl.length === 0) {
      this.loading = false;
      this.failed = true;
      return;
    }
    // 先出缓存:秒开,且断网时也有内容可看。搜索预检刚完整解析过的结果一分钟内无需再下载一遍。
    const cached = this.app.repository.cachedFeed(feedUrl);
    const cachedAt = this.app.repository.feedCachedAt(feedUrl);
    if (cached !== null && cached.episodes.length > 0) {
      this.applyFeed(cached, seed);
      if (Date.now() - cachedAt < RECENT_FEED_CACHE_MS) {
        this.loading = false;
        this.staleAt = 0;
        return;
      }
      this.staleAt = cachedAt;
    }
    this.loading = this.episodes.length === 0;
    let feed: FeedResult | null = null;
    try {
      feed = await this.app.repository.feed(feedUrl, null, force);
    } catch (_e) {
      Log.w('Detail', `加载异常 host=${Http.host(feedUrl)}`);
    } finally {
      // 页面已退出或 seed 已切换时,旧请求绝不能清掉新页面的 loading。
      if (generation === this.loadGeneration && feedUrl === this.seed.feedUrl) this.loading = false;
    }
    if (generation !== this.loadGeneration || feedUrl !== this.seed.feedUrl) return;
    if (feed === null) {
      // 有缓存就继续展示缓存(仅标为陈旧),只有连缓存都没有才算失败。
      // staleAt 在前面读缓存时已置好,离线提示行照常显示;这里只补失败原因。
      this.failed = this.episodes.length === 0;
      this.blocked = this.failed && this.app.repository.feedLastBlocked(feedUrl);
      Log.w('Detail', `抓取失败 host=${Http.host(feedUrl)} `
        + `blocked=${this.blocked}${this.episodes.length > 0 ? ',沿用缓存' : ''}`);
      return;
    }
    this.staleAt = 0;
    this.applyFeed(feed, seed);
    Log.i('Detail', `"${this.display().title}" 共 ${feed.episodes.length} 集`);
  }

  /// 把解析结果落到页面状态。用 RSS 结果补全,但保留列表页已有的封面/标题(RSS 有时缺图)。
  private applyFeed(feed: FeedResult, seed: Podcast): void {
    const p = feed.podcast;
    if (p.artworkUrl.length === 0) p.artworkUrl = seed.artworkUrl;
    if (p.title.length === 0) p.title = seed.title;
    if (p.author.length === 0) p.author = seed.author;
    p.isPaid = seed.isPaid;
    this.loaded = p;
    this.episodes = feed.episodes;
  }

  private async downloadEpisode(e: Episode): Promise<void> {
    const result = await this.downloadManager.download(e);
    if (result === DownloadResult.WIFI_REQUIRED) {
      this.showToast(L.s('download_wifi_required'));
    } else if (result === DownloadResult.NO_NETWORK) {
      this.showToast(L.s('download_no_network'));
    }
  }

  /**
   * 删掉一集已下载的单集之前先确认 —— 与「音阁 · 下载」同一套框、同一句文案。
   *
   * 这一删不可逆:文件是花流量(有时还要等)拿到的,删了只能重下,app 里没有撤销。
   * 原先点一下图标当场就删。注意 **Android 的频道详情页同样没有确认**(它只在
   * `LibraryScreen.kt` 的下载段有),所以本轮两端一起补 —— `docs/FEATURES.md` 写的
   * 「离线单集,删除有二次确认」从今天起才是两个端的实话。
   */
  private askDeleteDownload(ep: Episode): void {
    this.pendingDelete = new ConfirmSpec(
      L.s('download_delete_title'),
      L.f('download_delete_message', ep.title),
      L.s('action_delete'),
      () => { this.downloadManager.delete(ep.id); }
    );
  }

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (e) {
      Log.w('Detail', `提示失败 ${(e as Error).message}`);
    }
  }

  /// 勾选 / 取消一条(整体替换,理由见 `picked` 的注释)。
  private togglePick(id: string): void {
    const next = new Set<string>(this.picked);
    if (next.has(id)) next.delete(id); else next.add(id);
    this.picked = next;
  }

  private pickAll(): void {
    const next = new Set<string>();
    this.episodes.forEach((e: Episode) => next.add(e.id));
    this.picked = next;
  }

  /// 列表末尾的让位量:悬浮播放条那一格(`bottomPad`)+ 选择模式下再多让出浮条那一格。
  private endOffset(): number {
    return this.bottomPad + (this.picked.size > 0 ? BATCH_AVOID : 0);
  }

  @Builder
  sharePanel() {
    SharePreview({ scheme: this.scheme, title: L.s('moments_poster'),
      caption: postcardText(this.display().title),
      render: (branded: boolean) => this.channelPNG(branded), close: () => { this.sharing = false; } })
  }

  private async channelPNG(branded: boolean): Promise<string | null> {
    this.branded = branded;
    // 等待常驻离屏卡片完成本次落款的布局。
    await new Promise<void>((resolve: () => void) => setTimeout(resolve, 64));
    if (!this.sharing) return null;
    const ui = this.getUIContext();
    const ctx = ui.getHostContext() as common.UIAbilityContext;
    return await snapshotToPng(ui, ctx, branded ? 'reverb-moments-credit' : 'reverb-moments-card', 'reverb-moments.png',
      this.app.settings.thirdPartyContentEnabled);
  }

  build() {
    // 浮条落底部 ⇒ 用 Bottom 对齐(与 FeedPage / LibraryPage 各段同一个形状)。
    // 本页其余三个子节点不受影响:整页 Column 与 ConfirmDialog 都是 100%×100%,
    // 分享卡片走显式 `position(-2000, 0)`。
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        Row() {
          TopBar({
            scheme: this.scheme, fontScale: this.fontScale,
            title: this.display().title, rootSettings: this.root,
            onBack: () => this.onBack()
          })
            .layoutWeight(1)
          Row() {
            Glyph({ symbol: Sym.share, dim: 21,
              color: this.sharing ? this.scheme.outline : this.scheme.primary })
          }
          .width(40).height(40).justifyContent(FlexAlign.Center)
          .accessibilityText(L.s('moments_poster'))
          .onClick(() => { this.sharing = true; })
          .bindSheet($$this.sharing, this.sharePanel(), { showClose: false, height: SheetSize.LARGE, backgroundColor: this.scheme.surface })
        }
        .width('100%')
        .padding({ right: 8 })
        .alignItems(VerticalAlign.Center)

      if (this.loading && this.episodes.length === 0) {
        LoadingBox({ scheme: this.scheme, fontScale: this.fontScale }).layoutWeight(1)
      } else {
        // 下拉刷新:Refresh 容器包住列表。onRefreshing 走强制网络刷新(refresh),
        // 与 load() 的「先清空再加载」不同:不清空现有内容,失败沿用现状只标离线。
        // refreshing 必须 $$ 双向绑定:用户松手触发刷新时框架要把内部状态**写回**
        // pulling,单向下拉后 pulling 一直是 false,finally 里的置 false 是无效赋值,
        // 指示器就永远收不回 —— 曾因此转圈不消失。
        Refresh({ refreshing: $$this.pulling }) {
          List() {
            ListItem() {
              this.header()
            }
            // 展示的是缓存、刷新尚未成功 —— 明确告诉用户内容可能不是最新的
            if (this.staleAt > 0) {
              ListItem() {
                Text(L.f('offline_cached_at', formatCachedAt(this.staleAt)))
                  .fontSize(TypeScale.caption * this.fontScale)
                  .fontColor(this.scheme.onSurfaceVariant)
                  .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 2, bottom: 6 })
              }
            }
            if (this.failed && this.episodes.length === 0) {
              ListItem() {
                Column({ space: 12 }) {
                  Text(this.blocked ? L.s('feed_source_unavailable') : L.s('detail_network_unreachable'))
                    .fontSize(TypeScale.body * this.fontScale)
                    .fontColor(this.scheme.onSurfaceVariant)
                  Button(L.s('action_retry'))
                    .fontSize(TypeScale.label * this.fontScale)
                    .backgroundColor(this.scheme.primaryContainer)
                    .fontColor(this.scheme.onPrimary)
                    // 手动重试绕过熔断:熔断只挡自动/同域连续请求,不挡用户明确要求的那一次。
                    .onClick(() => this.load(true))
                }
                .width('100%')
                .padding(30)
              }
            }
            ForEach(this.episodes, (e: Episode) => {
              ListItem() {
                EpisodeListItem({
                  scheme: this.scheme,
                  fontScale: this.fontScale,
                  episode: e,
                  // 正在播的那一集要高亮。此前漏传,于是在详情页点播后列表毫无反应,
                  // 只能靠底部迷你条判断播的是哪条 —— Android 一直是传的。
                  isCurrent: this.player.current !== null && this.player.current.id === e.id,
                  isPlaying: this.player.isPlaying,
                  played: this.history.isPlayed(e.id),
                  downloadState: this.dlState(e.id),
                  // 详情页以浏览选集为主,给行内「加入播放列表」按钮:长按菜单的
                  // 系统触发时长改不了,浏览场景一步入队更顺手(其余列表仍走长按菜单)
                  showQueueAdd: true,
                  onPlay: () => this.onPlayEpisode(e, this.episodes, this.listTag()),
                  onDownload: () => { this.downloadEpisode(e); },
                  onDeleteDownload: () => { this.askDeleteDownload(e); },
                  // 纯动作,不参与本页渲染,直接用容器单例即可(理由同 DiscoverPage)
                  onPlayNext: () => { this.app.player.playNext(e); },
                  onEnqueue: () => { this.app.player.enqueue(e); },
                  // 长按多选(批量加入待播)。与追更/收藏/下载/历史四列同一套;
                  // 与 Android 频道详情页同步落地。
                  showBatch: true,
                  onEnterSelection: () => { this.picked = new Set<string>([e.id]); },
                  selectionMode: this.picked.size > 0,
                  selected: this.picked.has(e.id),
                  onToggleSelect: () => this.togglePick(e.id)
                })
              }
              // key 带勾选位:ForEach 在 key 不变时复用行不重建,勾选态就刷不出来(H113)。
            }, (e: Episode) => `${e.id}|${this.picked.has(e.id) ? 1 : 0}`)
          }
          .scrollBar(BarState.Off)
          .width('100%')
          .height('100%')
          .contentEndOffset(this.endOffset())
        }
        .layoutWeight(1)
        .onRefreshing(() => { this.refresh(); })
      }
      }
      .width('100%')
      .height('100%')

      // 与播放页剪藏相同:组件必须实际参与渲染才能被 componentSnapshot 捕获。
      ChannelShareCard({
        scheme: this.scheme, podcast: this.display(), branded: this.branded
      })
        .id(this.branded ? 'reverb-moments-credit' : 'reverb-moments-card')
        .position({ x: -2000, y: 0 })

      // 多选浮条:只在有勾选时组合(与各列"没内容就不摆动作"同一条规矩)。
      // 让位量与落点成对(见 `BATCH_AVOID` 的注释):这里给落点,`endOffset()` 给列表让位。
      if (this.picked.size > 0) {
        EpisodeBatchBar({
          scheme: this.scheme, fontScale: this.fontScale,
          picked: this.picked.size, total: this.episodes.length,
          onSelectAll: () => this.pickAll(),
          onEnqueue: () => {
            batchEnqueueAndToast(this.getUIContext(), this.episodes, this.picked);
            this.picked = new Set<string>();
          },
          onExit: () => { this.picked = new Set<string>(); }
        })
          .margin({ bottom: this.bottomPad + BATCH_BAR_GAP })
      }

      // 删单集下载的二次确认(见 askDeleteDownload)。挂在本页根 Stack 的**最后** ⇒
      // 遮罩能盖住整页(包括顶栏),与 Android AlertDialog 的范围一致。
      if (this.pendingDelete !== null) {
        ConfirmDialog({
          scheme: this.scheme,
          fontScale: this.fontScale,
          spec: this.pendingDelete,
          onDismiss: () => { this.pendingDelete = null; }
        })
      }

      // 私有订阅源的登录框。与删除确认同址:本页根 Stack 的最后,遮罩盖住整页。
      if (this.authPrompt !== null) {
        FeedAuthDialog({
          scheme: this.scheme,
          fontScale: this.fontScale,
          spec: this.authPrompt,
          onDismiss: () => { this.authPrompt = null; }
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  header() {
    Column({ space: 14 }) {
      Row({ space: 14 }) {
        Artwork({ scheme: this.scheme, url: this.display().artworkUrl, dim: 96, corner: 16 })
        Column({ space: 5 }) {
          Text(this.display().title)
            .fontSize(TypeScale.titleLarge * this.fontScale)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.scheme.onBackground)
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.display().author.length > 0) {
            Text(this.display().author)
              .fontSize(TypeScale.label * this.fontScale)
              .fontColor(this.scheme.onSurfaceVariant)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          if (this.display().isPaid) {
            Text(L.s('paid_show'))
              .fontSize(TypeScale.caption * this.fontScale)
              .fontWeight(600)
              .fontColor(this.scheme.onSurface)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
      // 订阅 / 已订阅
      Button(this.isSubscribed() ? L.s('action_subscribed') : L.s('action_subscribe'))
        .fontSize(TypeScale.label * this.fontScale)
        .fontColor(this.isSubscribed() ? this.scheme.primary : this.scheme.onPrimary)
        .backgroundColor(this.isSubscribed() ? Color.Transparent : this.scheme.primaryContainer)
        .borderWidth(this.isSubscribed() ? 1 : 0)
        .borderColor(this.scheme.primary)
        .borderRadius(18)
        .height(36)
        .padding({ left: 22, right: 22 })
        .onClick(() => { this.subscriptions.toggle(this.display()); })
        if (this.isSubscribed() && channelKey(this.display().feedUrl)) {
          NavigationPin({ target: channelKey(this.display().feedUrl), scheme: this.scheme })
        }
      }

      if (this.display().description.length > 0) {
        Column({ space: 4 }) {
          Text(this.display().description)
            .fontSize(TypeScale.body * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
            .lineHeight(21)
            .maxLines(this.descExpanded ? 100 : 4)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.descExpanded ? L.s('action_collapse') : L.s('action_expand'))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.primary)
            .onClick(() => { this.descExpanded = !this.descExpanded; })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
      }

      if (this.listenedMs() > 0) {
        Text(L.f('listened_prefix', formatListenDuration(Math.floor(this.listenedMs() / 1000))))
          .fontSize(TypeScale.label * this.fontScale)
          .fontColor(this.scheme.onSurfaceVariant)
      }
      // 单集数这一行是这一列的标题行,所以模式按钮挂在它右端 —— 与音阁「段条右端」
      // 同一处语义(动作属于那一段列表,不属于页面顶栏)。Android 同位置同一颗。
      // 与 Android 一致**不看集数**:这一行是标题行,空列表时读「全 0 集」;
      // 而模式按钮在空列上也不是假按钮 —— 它改的是这一列**以后**怎么播。
      Row() {
        Text(L.f('episode_count', this.episodes.length))
          .fontSize(TypeScale.titleSmall * this.fontScale)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme.onBackground)
          .layoutWeight(1)
        PlayModeButton({
          scheme: this.scheme, player: this.player, tag: this.listTag()
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 8, bottom: 8 })
  }
}
