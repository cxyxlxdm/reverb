import { NavStore, NAV_CHANGED, allowed, CLASSIC, MODULES } from '../store/NavigationLayout';
import { navLabel } from '../view/NavigationEditor';
import { navMargin } from '../util/NavGeometry';
import { Features } from '../Features';
import { Theme, Scheme, TypeScale, Tracking, Metrics, withAlpha } from '../theme/Theme';
import { SettingsStore } from '../store/SettingsStore';
import { SubscriptionStore, FavoriteStore, HistoryStore } from '../store/Stores';
import { SearchHistoryStore } from '../store/SearchHistoryStore';
import { StationStore } from '../store/StationStore';
import { InboxStore } from '../store/InboxStore';
import { DownloadStore } from '../store/DownloadStore';
import { StampStore } from '../store/StampStore';
import { ListenStatsStore } from '../store/ListenStatsStore';
import { DownloadManager } from '../playback/DownloadManager';
import { RadioStation } from '../playback/RadioStation';
import { AppContainer } from '../AppContainer';
import { ScreenHeader, EmptyHint, Glyph, Sym } from '../view/Widgets';
import { DiscoverPage } from '../view/DiscoverPage';
import { FeedPage } from '../view/FeedPage';
import { PodcastDetailPage } from '../view/PodcastDetailPage';
import { NoteStore, EpisodeNote } from '../store/NoteStore';
import { ChapterStore } from '../store/ChapterStore';
import { PlayerPage } from '../view/PlayerPage';
import { MiniPlayerBar } from '../view/MiniPlayerBar';
import {
  BALL_ICONS, SystemTabItem, barFloating, pickMaterialType, measuredTabHeight, TAB_KEY, TAB_KIND_KEY, MORPH_KEY, MORPH_SLOPE,
  MINI_H, MINI_GAP, morphSpring, barReserve, channelMiniBottom
} from '../view/BottomBar';
import { DissolveParticles, DissolveState } from '../view/DissolveParticles';
import { hdsMaterial, HdsTabs } from '@kit.UIDesignKit';
import { LibraryPage } from '../view/LibraryPage';
import { SettingsPage } from '../view/SettingsPage';
import { PrivacyConsentPage } from '../view/PrivacyConsentPage';
import { ListenStatsPage } from '../view/ListenStatsPage';
import { QueuePage } from '../view/QueuePage';
import { FootprintPage } from '../view/FootprintPage';
import { AboutPage } from '../view/AboutPage';
import { LicensesPage } from '../view/LicensesPage';
import { PlayerController } from '../playback/PlayerController';
import { Podcast, Episode, emptyPodcast, listenedMsOf } from '../model/Models';
import { Log } from '../util/Logger';
import { L } from '../util/L';
import { WidgetRoute } from '../widget/WidgetRoute';
import type common from '@ohos.app.ability.common';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import window from '@ohos.window';
import { TapGuard } from '../util/TapGuard';
import { formatListenDuration } from '../view/Components';

/**
 * 双击底部 tab 的时间窗(毫秒)。与 Android `GlassNavBar.DOUBLE_TAP_MS` **同值** ——
 * 同一颗栏的手感不该两端两个数。380ms 比系统双击判定(约 300–500ms)中间偏紧:
 * 太宽会把"点一下没反应、再补一下"读成双击,太窄又要求手速。
 */
const TAB_DOUBLE_TAP_MS: number = 380;

/// 顶层外壳:Navigation 承载全屏页(频道详情等),内页是「发现 / 电台 / 追更 / 音阁」四 tab。
/// 与 Android 一致的取舍:全屏页整体转场,底部栏不产生占位跳动。
@Entry
@Component
struct Index {
  /**
   * 各 store 一律由外壳以 `@State` 持有、再以 `@ObjectLink` 下发给页面。
   *
   * 为什么不让页面自己 `AppContainer.get().xxx` 取(那样代码更短):那样拿到的是
   * **未被 ArkUI 观察**的裸对象,改了字段页面不会重渲。音阁的宫格切换/清空历史/删除下载、
   * 「追更」(2026-10-08 之前它是音阁的「最新」段)刷新结果上屏,以及设置页的配色,都曾因此
   * 点了没反应 —— 有些看着正常,
   * 只是恰好被别的 `@State` 变化(切分段、关对话框、播放状态 tick)顺带刷新了,属偶然。
   * 详见 TROUBLESHOOTING H26 / H27。
   */
  @State settings: SettingsStore = AppContainer.get().settings;
  @State subscriptions: SubscriptionStore = AppContainer.get().subscriptions;
  /// 直播电台(顶层「电台」页的数据源)。与订阅同一档:@State 持有、@ObjectLink 下发。
  @State stations: StationStore = AppContainer.get().stations;
  /// 搜索历史:只在本机留存(不进备份 / 局域网同步),发现页以 @ObjectLink 观察
  @State searchHistory: SearchHistoryStore = AppContainer.get().searchHistory;
  @State favorites: FavoriteStore = AppContainer.get().favorites;
  @State history: HistoryStore = AppContainer.get().history;
  @State inbox: InboxStore = AppContainer.get().inbox;
  @State downloads: DownloadStore = AppContainer.get().downloads;
  @State stamps: StampStore = AppContainer.get().stamps;
  /// 批注(音阁第 6 段的数据源)。必须是 @State:它在 播放页写、音阁列表读,
  /// 裸对象赋值观察不到(H27)。
  @State notes: NoteStore = AppContainer.get().notes;
  /// 章节表状态机(播放页 @ObjectLink 观察;仓库里 store 一律按这个形状下发,见上面 H26/H27)
  @State chapters: ChapterStore = AppContainer.get().chapters;
  @State listenStats: ListenStatsStore = AppContainer.get().listenStats;
  @State downloadManager: DownloadManager = AppContainer.get().downloadManager;
  @State radio: RadioStation = AppContainer.get().radio;
  /**
   * 当前 tab。**放 AppStorage 而不是 @State**:栏项的选中色由 `SystemTabItem` 自己订阅这个键
   * (见 `BottomBar.TAB_KEY`),不依赖"父级 build 有没有重跑"。
   * 提交只有两个来源:栏的点按(`.onChange` 回写)与系统回退等处的程序化改值,都写这一个键。
   */
  @StorageLink(TAB_KEY) tab: number = 0;
  /**
   * 当前 tab 的**稳定页号**(发现 0 / 电台 1 / 追更 2 / 音阁 3)。
   *
   * `tab` 是**可见下标** —— 设置里关掉直播电台后底栏少一格,下标会整体前移。
   * 凡是要判断"用户在哪一页"(回退、双击回顶、小圆球图标)都读这一格;
   * 只有 `SystemTabItem` 与 `HdsTabs` 才按可见下标工作。与 Android `selectedKind` 同解。
   */
  @StorageLink(TAB_KIND_KEY) tabKind: number = 0;
  /**
   * 播放条是否收束进底部栏。同样走 AppStorage(栏项要读),这里 @StorageLink 是**写的一侧**:
   * 滚动累计量到阈值就翻它,见 [feedScroll]。
   */
  @StorageLink(MORPH_KEY) collapsed: boolean = false;
  /**
   * 双击底部 tab 回顶(**四格各一颗**)。外层只负责数,滚动由各页自己的 `Scroller` 做 ——
   * 从外壳把列表的滚动状态提上来需要改四页的 body,而这里只需要一个会变的数。
   *
   * 为什么是四颗而不是"当前页一颗":用户可能双击的是**没显示的那一格**吗?不会 ——
   * 但四格各自保住自己的"第几次双击"更简单,而且与 Android 侧 `MainShell` 的四颗同形。
   */
  @State discoverTopToken: number = 0;
  @State feedTopToken: number = 0;
  @State feedSearchRequested: boolean = false;
  private discoveringForFeed: boolean = false;
  @State libraryTopToken: number = 0;
  /**
   * 双击判据:`[0]` 上一次点栏的时刻、`[1]` 点的是第几格。只在 `onTabBarClick` 里读写,
   * 不进状态、不触发重渲(同 [morphAcc])。
   */
  private lastTabTapAt: number = -1;
  private lastTabTapIdx: number = -1;
  /// 收/展的累计滚动量(vp)。只在 [feedScroll] 里读写,不进状态、不触发重渲。
  private morphAcc: number = 0;
  /**
   * **手指按住屏幕那一段**的滚动方向(0 未定 / +1 往后翻 / −1 往前翻)。只在 [feedScroll] 里读写。
   *
   * 存在的理由:列表撞到边界之后的**回弹**也走 `onDidScroll`,而且符号与刚才那一下相反
   * —— 一路往下滑到底会被回弹掀回展开态(装机逐帧取证见 [feedScroll] 那段 ⚠️)。
   * 回弹是 `ScrollState.Fling`,而"手指真的在往回划"必先经过 `ScrollState.Scroll`,
   * 所以方向记忆只在 Scroll 帧更新,Fling 帧只许延续、不许反悔。
   */
  private morphDir: number = 0;
  /**
   * 悬浮栏的材质档位。**冷启动探测一次**,不进 build 重算(见 `BottomBar.pickMaterialType`)。
   * 探测是必需的:直接写 IMMERSIVE 在不支持的机器上会得到**透明栏**(官方示例明确点过这一条)。
   */
  private readonly materialType: hdsMaterial.MaterialType = pickMaterialType();
  /**
   * 设备此刻是否深色。**由 EntryAbility 写 AppStorage**(启动种一次,系统切深浅时在
   * `onConfigurationUpdate` 里再写),这里只 @StorageLink 读 —— 理由见 `Theme.SYSTEM_DARK_KEY`。
   * @Watch 那一下是给状态栏/导航条的:它们不在组件树里,主题跟着翻了、图标色不会自己翻。
   */
  @StorageLink(Theme.SYSTEM_DARK_KEY) @Watch('onSystemDarkChanged') systemDark: boolean = false;
  /**
   * 服务卡片要求打开播放页时,**EntryAbility** 往 AppStorage 里 +1(见 `WidgetRoute`)。
   * 冷启动时 onCreate 早于本页构建,@StorageLink 的初值就是那一格;热启动则靠 @Watch。
   */
  @StorageLink(WidgetRoute.OPEN_PLAYER) @Watch('onWidgetOpenPlayer') widgetOpen: number = 0;
  /**
   * 从卡片进播放页的途中**盖住首页**。
   *
   * 卡片点的是"打开播放页",用户要看到的第一帧就该是播放页。而 `Navigation` 的
   * `pushPathByName` 在 `aboutToAppear` 里(组件树还没挂出来)会被丢掉,只能等一小会儿;
   * 这一小会儿里首页已经画出来了 —— 冷启动的观感就是"先进首页,再跳播放页"(2026-11-12 用户报)。
   * 盖一层与页面同色的底 + 无动画 push,把这段路程藏掉;见 [openPlayerIfRequested]。
   */
  @State private widgetBootCover: boolean = false;
  /** 卡片意图已接住、正在等会话态(见 [waitPlayerThenOpen])。普通字段即可,不进渲染。 */
  private widgetOpenPending: boolean = false;
  /**
   * 播放页是不是**从服务卡片**推进来的。决定返回键的语义:
   * 卡片是"直接看这一集",它下面没有用户建的页面栈 —— 返回就该退出 App,
   * 而不是先退到首页再让用户按第二次(2026-11-12 用户报)。
   * 应用内展开(迷你条 / 播放批注)不置这一位,照旧 pop 回首页。
   * 普通字段:只影响回调里的分支,不参与渲染。
   */
  private playerFromWidget: boolean = false;
  @State stack: NavPathStack = new NavPathStack();
  /// 当前要展示的频道(进详情页前设置;ArkTS 的 NavPathStack 传参用 param,这里用状态更直观)
  @State detailSeed: Podcast = emptyPodcast();
  /// 音阁子页要展示的段 id。普通字段就够:只在 push 前写一次、由 NavDestination builder 读一次,
  /// 不参与渲染。之前用 @State,每次进出子页都额外触发 Index 整页重渲(三 tab + 抽屉 + 播放条),
  /// 返回时明显发卡 —— 见 2026-12-17 的性能记录。
  private libSection: string = '';
  /// 左侧抽屉(设置 / 听觉足迹 / 关于余音):drawerOpen 决定挂不挂,drawerFrac 是 0..1 的进度。
  @State drawerOpen: boolean = false;
  @State drawerFrac: number = 0;
  /// 抽屉拖动是否已起手(只在手势回调里读写,不进状态)。
  private drawerDragging: boolean = false;
  /// 本次拖动起手时的抽屉进度(0 = 从关闭态拉开,1 = 从打开态收起),
  /// 用来区分「拉开阈值」与「收起阈值」—— 收起只需要滑一小段。
  private drawerStartFrac: number = 0;
  /// 状态栏 / 导航条避让高度(px→vp)。窗口设了全屏布局,故需自行避让。
  @State topInset: number = 0;
  @State bottomInset: number = 0;
  /**
   * 当前窗口宽(vp)。悬浮栏的 `barWidth` 要用它 —— 见 `BottomBar.barFloating` 里那条
   * 「不要给 '100%'」:百分比顶掉侧边距,宽度必须是"窗口宽 − 2×23vp"这个绝对量。
   * 和避让区同一次异步读取带回来,所以首帧是 0(那一帧不给 barWidth)。
   */
  @State windowWVp: number = 0;
  /// 窗口高是给点 X 的粒子消散算条子屏幕坐标用的(见 [closeMini])。
  @State windowHvp: number = 0;
  /// 点 X 的粒子消散:tick 变化触发一轮;rect 四分量是条子在**屏幕坐标系**的位置。
  /// barGhost 让条子在粒子期间隐身但**占位保留** —— 430ms 后才 close() 收布局
  /// (参考视频的次序:粒子散尽,内容才上移)。
  @State dissolve: DissolveState = new DissolveState();
  @State barGhost: boolean = false;
  @State player: PlayerController = PlayerController.get();
  /// 播放状态变化触发重渲的计数(PlayerController 非 @Observed 字段级追踪,用它兜底刷新)
  @State tick: number = 0;
  /**
   * 本实例挂到 `player.onStateChanged` 上的**那一层**,以及进来时链上已有的**上一层**。
   *
   * 为什么要存成实例字段(见 REVIEW-2026-10-25 低·族D D1):`player` 是进程级单例,链子跨
   * 组件树存活;而语言切换会让 EntryAbility **整体重建**这棵 `@Entry` 树。原先每次
   * `aboutToAppear` 都无条件再链一层、又从不退 —— 换几次语言链上就叠几层,每层闭包抓住的是
   * **已销毁的旧实例**,播放状态每次变化它们都照常执行并往死树上写 `@State tick` 与
   * `@StorageLink(MORPH_KEY)`(泄漏 + 无谓的 AppStorage 写)。存下来才能在
   * `aboutToDisappear` 里精确退掉自己那一层。
   *
   * ⚠️ 硬规矩 7:加这两个字段只为"能摘下来"。**不要**顺手把 tick / 播放态挪到
   * PlayerController 这类被整体观察的对象上 —— 那是秒级高频变化,会让整棵树重渲。
   */
  private myStateHandler: (() => void) | null = null;
  private chainedStateHandler: (() => void) | null = null;
  /// 「这一集播不了」那层回调(见 aboutToAppear)。同样要能在销毁时摘掉,理由与上一对相同。
  private myRefuseHandler: (() => void) | null = null;
  /// 长按菜单开着(以及刚关掉那一瞬)—— 整屏盖一层「误触盾」,见 TapGuard。
  @StorageLink('tapShield') tapShield: boolean = false;

  aboutToAppear(): void {
    // getContext() 已废弃,API 12+ 用 UIContext 取宿主 context
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const app = AppContainer.get();
    app.boot(ctx);
    if (!NavStore.loaded) {
      NavStore.read(this.settings.bilibiliEnabled, this.settings.audiusEnabled);
      this.tabKind = this.kindOf(NavStore.current().home);
    }
    this.refreshLayout();
    this.player = app.player;
    // 播放状态变化时驱动界面刷新。挂法见 [myStateHandler]:这一层必须能在 aboutToDisappear 里退掉。
    const prev = app.player.onStateChanged;
    this.chainedStateHandler = prev;
    const handler: () => void = (): void => {
      if (prev !== null) prev();
      this.tick = this.tick + 1;
      // 已经没有播放条了,收束标志必须跟着清:否则下次起播时栏项一上来就是淡没状态,
      // 界面上看就是"底部栏空了半条"
      if (this.collapsed && this.player.current === null) this.collapsed = false;
    };
    this.myStateHandler = handler;
    app.player.onStateChanged = handler;
    // 「这一集播不了」的一次性提示(2026-10-31,见 H232)。
    // 为什么挂在外壳而不是 PlayerController 里直接弹:PlayerController 只拿得到
    // `UIAbilityContext`,而 showToast 在 UIContext 上 —— 数据层不该反过来去找界面。
    // 判据在 notifyUnplayable 那一侧(只有用户主动点播时才回调,冷启动恢复不弹)。
    const refuse = (): void => {
      this.getUIContext().getPromptAction().showToast({ message: L.s('play_refused') });
    };
    this.myRefuseHandler = refuse;
    app.player.onPlayRefused = refuse;
    this.readInsets();
    this.applySystemBar();
    this.applyColorMode();
    // 上次停机前可能停在「电台」,而这一版用户把它关了 —— 冷启动第一帧就要把两个键对齐。
    this.syncTabToVisible();
    this.openPlayerIfRequested();
    Log.i('UI', `外壳就绪 systemDark=${this.systemDark}`);
  }

  /**
   * 树被销毁(换语言 / 换深浅色这类 EntryAbility 重载)时退掉**自己这一层**监听。
   *
   * 判据是**身份比较**:只有链头仍是本实例挂上去的那个函数时才摘,并把上一层原样接回去。
   * 若时序上已有新实例往链上叠过(旧树销毁晚于新树构建),这里什么都不动 ——
   * 多留一层是可回收的账,把别人的链拦腰截断则是把界面刷新弄坏,两害取轻。
   *
   * 为什么不在这里置 `null`:`startGated` 里 `AvSessionBridge` 那一层是全局的
   * (锁屏 / 控制中心的播控同步靠它),清空会连带把它关掉。
   */
  aboutToDisappear(): void {
    const p = this.player;
    if (this.myStateHandler !== null && p.onStateChanged === this.myStateHandler) {
      p.onStateChanged = this.chainedStateHandler;
      Log.i('UI', '外壳销毁,退掉刷界面那一层播放状态监听');
    }
    this.myStateHandler = null;
    // 摘法与上面同理:只摘自己挂的那个,别人后来挂上去的别动
    if (this.myRefuseHandler !== null && p.onPlayRefused === this.myRefuseHandler) {
      p.onPlayRefused = null;
    }
    this.myRefuseHandler = null;
  }

  /**
   * 系统深浅色翻转(经 AppStorage 传过来)之后要补的一件事。
   * 主题本身是 `scheme()` 现算的,整树重建会跟着翻;唯一不在组件树里的是状态栏与
   * 导航条的**图标颜色**,它不会自己翻,必须重设(否则深色图标压在水墨底上糊成一团)。
   */
  private onSystemDarkChanged(): void {
    this.applySystemBar();
  }

  /// 热启动:卡片被点击时 EntryAbility 会把计数 +1,@Watch 收到就走同一条路。
  private onWidgetOpenPlayer(): void {
    this.openPlayerIfRequested();
  }

  /**
   * 从服务卡片进播放页。
   *
   * 先把计数复位再导航:换语言会重建这棵 `@Entry` 树,不复位的话新树 `aboutToAppear`
   * 又会拿同一个计数再跳一次。
   * 延迟 100ms 是给 `Navigation` 的:冷启动时本方法跑在 `aboutToAppear` 里,
   * 此刻组件树还没挂出来,直接 `pushPathByName` 会被丢掉。
   * 没有在播的集(空态卡片)就留在首页 —— 空卡本来就不该把人带进一个空播放页。
   *
   * **两处让"直接进播放页"成立**(2026-11-12 用户报"先进首页,再跳播放详情页"):
   *  - `widgetBootCover`:首页那一帧整层盖住。不盖的话,100ms 的等待期里首页已经画出来了;
   *  - `pushPathByName(..., false)`:不带动画。带转场时首页会在下层滑走,一眼就看出"先有首页"。
   * 盖层在 push 之后再多留 320ms:让播放页完成首次布局再揭开,避免露出中间那一帧。
   * 盖层与页面同色,`HitTestMode.Block` 顺手吃掉这段时间里的点击(下面什么都没有,不该可点)。
   */
  private openPlayerIfRequested(): void {
    if (this.widgetOpen <= 0 || this.widgetOpenPending) return;
    const recoverable = AppContainer.get().playbackState.snapshot.current !== null;
    // 空态卡片(没有可继续的内容):留在首页。与旧注释同一口径 —— 空卡不该让人进一个空播放页。
    if (this.player.current === null && !recoverable) {
      Log.i('UI', '卡片要求进播放页,但没有可恢复的会话,留在首页');
      this.widgetOpen = 0;
      return;
    }
    // 消费掉这一格:换语言会重建这棵 `@Entry` 树,新树 `aboutToAppear` 不该再跳一次。
    this.widgetOpen = 0;
    this.widgetOpenPending = true;
    this.widgetBootCover = true;
    Log.i('UI', `卡片要求进播放页 cur=${this.player.current === null ? '恢复中' : '已就绪'}`);
    this.waitPlayerThenOpen(0);
  }

  /**
   * 等会话态真的落到 `player.current` 再进播放页。
   *
   * 冷启动实测(2026-11-12):`restoreFromState` 的日志已经打出来,`current` 却还是 null ——
   * `startEpisode` 是走 Promise 链的异步装载,赋值在它里面。此时若照着 `current === null`
   * 直接 return,卡片点开的意图就被静默吞掉,只能停在首页(用户看到的"先进首页")。
   * 判据要用**盘上有没有可恢复的会话**(`playbackState.snapshot.current`)而不是内存里的 current。
   * 3 秒等不到就认作没有会话:揭开盖层,留在首页。
   */
  private waitPlayerThenOpen(tries: number): void {
    if (this.player.current === null) {
      if (tries >= 30) {
        this.widgetOpenPending = false;
        this.widgetBootCover = false;
        Log.w('UI', '卡片要求进播放页,等待会话态超时');
        return;
      }
      setTimeout(() => this.waitPlayerThenOpen(tries + 1), 100);
      return;
    }
    this.widgetOpenPending = false;
    setTimeout(() => {
      this.playerFromWidget = true;
      /**
       * 播放页已经在栈顶(卡片被重复点、或用户先按迷你条展开又点了卡片):
       * 再 push 一层就是两个一模一样的播放页,返回还得先退掉一层。
       * 这里只把"从卡片来"的语义补上,不动栈。
       */
      const names = this.stack.getAllPathName();
      if (names.length > 0 && names[names.length - 1] === 'player') {
        Log.i('UI', '卡片要求进播放页,但播放页已在栈顶,不重复入栈');
        this.widgetBootCover = false;
        return;
      }
      this.stack.pushPathByName('player', null, false);
      Log.i('UI', `卡片进播放页 push 完成 size=${this.stack.size()}`);
      setTimeout(() => { this.widgetBootCover = false; }, 320);
    }, 100);
  }

  /**
   * 收起播放页。**从卡片进来的那一次是退出 App**。
   *
   * 为什么不是"pop 到首页再退":卡片点开时首页只是被压在下面的一层壳,用户从没经过它;
   * 第一次返回退到首页,第二次才退出去,读起来像"返回键不灵"(2026-11-12 用户报)。
   *
   * 但只在播放页是**唯一一层**时才退出:用户若从频道详情里点卡片(热启动,栈上已有页面),
   * 返回应该退回那个页面 —— 把别人的页面栈一起丢掉是另一种"返回错"。
   */
  private closePlayer(): void {
    const fromWidget = this.playerFromWidget;
    this.playerFromWidget = false;
    if (fromWidget && this.stack.size() <= 1) {
      this.exitApp();
      return;
    }
    this.stack.pop();
  }

  /// 读状态栏/手势导航条避让高度与**窗口宽**(px→vp)。窗口设了全屏布局,故需自行避让;
  /// 窗口宽是给悬浮栏算 `barWidth` 用的(见 [windowWVp])。
  private readInsets(): void {
    try {
      const win = window.getLastWindow(this.getUIContext().getHostContext());
      win.then((w: window.Window) => {
        const ui = this.getUIContext();
        const top = w.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        const nav = w.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
        this.topInset = ui.px2vp(top.topRect.height);
        this.bottomInset = ui.px2vp(nav.bottomRect.height);
        // 全屏布局下窗口宽 == 屏宽。用窗口而不是 display:旋转 / 分屏时跟着窗口走。
        this.windowWVp = ui.px2vp(w.getWindowProperties().windowRect.width);
        this.windowHvp = ui.px2vp(w.getWindowProperties().windowRect.height);
        Log.i('UI', `避让 top=${this.topInset} bottom=${this.bottomInset} winW=${this.windowWVp} winH=${this.windowHvp}`);
      }).catch((e: Error) => {
        Log.w('UI', `读取避让区失败 ${e.message}`);
      });
    } catch (e) {
      Log.w('UI', '读取避让区异常');
    }
  }

  /**
   * 把状态栏/导航条的**内容色**调成与当前主题相反,否则在沉浸式下看不见。
   *
   * 应用开了 `setWindowLayoutFullScreen(true)`,内容铺到状态栏底下;但系统栏图标的颜色
   * **不会跟着应用背景自动变** —— 默认是为浅色背景准备的深色图标,压在水墨深色底上
   * 几乎不可见(时间/WiFi/电量全糊成一团)。必须显式声明:深色主题用白色内容,浅色用黑色。
   *
   * 主题可在设置里随时改,所以除了启动,`onChanged` 里也要再调一次。
   */
  private applySystemBar(): void {
    const light = this.scheme().isDark ? '#FFFFFF' : '#000000';
    try {
      window.getLastWindow(this.getUIContext().getHostContext()).then((w: window.Window) => {
        w.setWindowSystemBarProperties({
          statusBarContentColor: light,
          navigationBarContentColor: light
        }).catch((e: Error) => {
          Log.w('UI', `设置系统栏内容色失败 ${e.message}`);
        });
      }).catch((e: Error) => {
        Log.w('UI', `取窗口失败 ${e.message}`);
      });
    } catch (e) {
      Log.w('UI', '设置系统栏内容色异常');
    }
  }

  private scheme(): Scheme {
    return Theme.scheme(this.settings.themeMode, this.settings.accentIndex, this.systemDark);
  }

  /**
   * 把应用内主题档位**告诉系统**,和上面那句 `setWindowSystemBarProperties` 是同一类事:
   * 主题不是只有组件树那一半。
   *
   * 底部栏用的是系统材质 `BlurStyle.COMPONENT_THICK`,它取的是「**应用生效深浅态**」——
   * 而我们从不声明,于是它等于**设备**的深浅态。默认主题是水墨(2),设备在浅色模式时
   * 装机实测到的是**一块白磨砂压在水墨界面上**;同一块磨砂在收束态还是播放条的背景。
   * 系统弹窗、半屏面板、键盘同理。
   *
   * 档位 3「纯白」是浅色的一种,所以只有 2 映射 DARK、0 映射 NOT_SET,其余走 LIGHT。
   */
  private applyColorMode(): void {
    const mode: number = this.settings.themeMode;
    const cm: ConfigurationConstant.ColorMode = mode === 2
      ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
      : (mode === 0 ? ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET
        : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      ctx.getApplicationContext().setColorMode(cm);
    } catch (e) {
      Log.w('UI', `设置应用深浅态失败 ${(e as Error).message}`);
    }
  }

  private fontScale(): number {
    return Theme.fontScale(this.settings.fontIndex);
  }

  private openPodcast(p: Podcast): void {
    this.detailSeed = p;
    this.stack.pushPathByName('podcast', null);
  }

  /**
   * 从播放页跳频道主页。播放中的单集只带 `feedUrl`,这里把它还原成一个 Podcast 种子。
   *
   * 先在订阅里找现成的 —— 已订阅的频道能立刻显示作者与简介,不必等 RSS 回来。
   * 找不到(从「最新」或电台播的、还没订阅的频道)就用单集信息拼一个最小种子:
   * **详情页只依赖 `seed.feedUrl` 去取 RSS**,其余字段拉到之后会被 `loaded` 整体覆盖,
   * 所以这个种子只需要够撑住第一帧不空白。
   */
  private openPodcastByFeed(feedUrl: string): void {
    if (feedUrl.length === 0) return;
    const subs: Podcast[] = this.subscriptions.subscriptions;
    const idx: number = subs.findIndex((p: Podcast) => p.feedUrl === feedUrl);
    if (idx >= 0) {
      this.openPodcast(subs[idx]);
      return;
    }
    const seed: Podcast = emptyPodcast();
    seed.feedUrl = feedUrl;
    seed.id = feedUrl;
    const e: Episode | null = this.player.current;
    if (e !== null) {
      seed.title = e.podcastTitle;
      seed.artworkUrl = e.artworkUrl;
    }
    this.openPodcast(seed);
  }

  /**
   * 列表行内点某一集起播。
   *
   * @param tag 这一列的身份("inbox" / "fav" / "dl" / "podcast:<feedUrl>"),不属于任何
   *   可见列表的入口传空串。**必须一路传到 `playOrToggle`** —— 少了它,从某一集起播之后
   *   分段条/频道主页那颗播放按钮认不出「这颗按钮管的就是正在播的这一段」,
   *   点它会回到「从头播这一段」而不是切播放模式(Android 侧同一处踩过,
   *   见 `PlayerController.playOrToggle` 的注释)。
   */
  private playEpisode(e: Episode, queue: Episode[], tag: string): void {
    Log.i('UI', `播放 "${e.title}" 队列=${queue.length} tag='${tag}'`);
    this.player.playOrToggle(e, queue, tag);
  }

  /**
   * 音阁 · 批注那一行:从**批注记下的那一秒**起播,不是从上次听到的位置。
   *
   * 走 `playAt` 而不是 `playOrToggle`:后者第一句就是"同一集则暂停/继续" ——
   * 正在播这一集时点批注会被判成按了暂停。与 Android 侧同一分岔(那边是 `playAt` vs `play`)。
   */
  private playNote(n: EpisodeNote): void {
    Log.i('UI', `播放批注 @${n.positionMs}ms "${n.episode.title}"`);
    this.player.playAt(n.episode, n.positionMs);
  }

  /// 系统返回:抽屉开着先关抽屉(与 Android BackHandler 同一条)。
  onBackPress(): boolean {
    if (this.drawerOpen) {
      this.closeDrawer();
      return true;
    }
    if (this.stack.size() === 0 && this.tabKind !== this.kindOf(NavStore.current().home)) {
      this.selectTarget(NavStore.current().home);
      return true;
    }
    return false;
  }

  build() {
    // 未同意隐私政策时**整棵界面树只有同意页** —— 发现页一进来就会拉榜单,
    // 只要它没被渲染,同意前就一个网络请求都不会发生(平台合规指引)。
    if (!this.settings.privacyAccepted) {
      PrivacyConsentPage({
        scheme: this.scheme(),
        fontScale: this.fontScale(),
        // 本页在 shell() 之外,吃不到那里的避让内边距,只能把 inset 传进去自己让
        topInset: this.topInset,
        bottomInset: this.bottomInset,
        onAccept: () => this.acceptPrivacy(),
        onDecline: () => this.exitApp()
      })
    } else {
      // Stack 的作用只有一个:让「误触盾」盖在 Navigation **之上** ——
      // 这样连 NavDestination(频道详情、播放页、队列)一起罩住,盾只需这一处。
      Stack() {
        Navigation(this.stack) {
          this.shell()
        }
        .navDestination(this.destination)
        .mode(NavigationMode.Stack)
        .hideTitleBar(true)
        .width('100%')
        .height('100%')
        .backgroundColor(this.scheme().background)

        if (this.tapShield) {
          // 全透明、只吃事件。`HitTestMode.Block` = 自己响应,兄弟节点(Navigation)不响应。
          // 接到那一下就立刻自我撤除,免得某条路径漏了 lowerSoon 把界面点死(见 TapGuard)。
          Row()
            .width('100%').height('100%')
            .hitTestBehavior(HitTestMode.Block)
            .onClick(() => { TapGuard.lower(); })
        }

        /**
         * 粒子消散层(点 X):必须挂在**这个根 Stack** —— 第一版挂在 shell() 的 Stack
         * (Navigation 的内容区)里,频道详情页的 NavDestination 一打开就把它整个盖住,
         * 详情页点 X 粒子全画在了页面背后(2026-10-26 装机像素比对定位)。
         * 这里在 Navigation 与误触盾之后 ⇒ 压过一切页面;碎片飞出条子上方几百 vp 不被裁,
         * 平时只是个零绘制的 Canvas 节点。rect 用屏幕绝对 vp,与 [closeMini] 同坐标系。
         */
        DissolveParticles({
          state: this.dissolve,
          primaryColor: this.scheme().primary
        })
          .width('100%')
          .height('100%')
          .hitTestBehavior(HitTestMode.None)

        // 从卡片进来时盖住首页那一帧(理由见 [openPlayerIfRequested])。同色、不透明、
        // 吃事件;正常使用时 `widgetBootCover` 恒为 false,这一层不产生任何节点外的效果。
        if (this.widgetBootCover) {
          Row()
            .width('100%')
            .height('100%')
            .backgroundColor(this.scheme().background)
            .hitTestBehavior(HitTestMode.Block)
        }
      }
      .width('100%')
      .height('100%')
    }
  }

  /// 同意:落盘后立刻装配此前被门控的组件,再让界面切到主树。
  private acceptPrivacy(): void {
    this.settings.acceptPrivacy();
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    AppContainer.get().startGated(ctx);
    // settings 是 @State 持有的 @Observed 对象,acceptPrivacy 改了字段即触发重渲
  }

  /// 不同意:退出应用。本应用没有可脱离网络使用的核心功能,不提供残缺状态。
  private exitApp(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      ctx.terminateSelf();
    } catch (e) {
      Log.w('App', `退出失败 ${(e as Error).message}`);
    }
  }

  @Builder
  destination(name: string, _param: object) {
    if (name === 'temporary') {
      NavDestination() { this.targetPage(this.temporary) }.onDisAppear(() => { this.temporary = ''; })
        .hideTitleBar(true).padding({ top: this.topInset, bottom: this.bottomInset })
        .backgroundColor(this.scheme().background)
    } else if (name === 'settings') {
      NavDestination() {
        SettingsPage({
          scheme: this.scheme(),
          fontScale: this.fontScale(),
          // 传对象本体:设置页以 @ObjectLink 观察它,改了字段本页才会重渲(见 SettingsPage 注释)
          settings: this.settings,
          onBack: () => { this.stack.pop(); },
          onChanged: () => {
            this.tick = this.tick + 1;
            // 主题可能刚被改过,系统栏内容色要跟着翻
            this.applySystemBar();
            // 系统材质那一半也要翻(底部栏那块磨砂不读我们的 Scheme)
            this.applyColorMode();
            // 聚合开关里可能刚撤掉/加回「电台」这一格;可见下标与页身份要重新对齐。
            this.syncTabToVisible();
          },
          onOpenTarget: (id: string) => { this.stack.pop(); this.selectTarget(id); },
          onOpenAbout: () => { this.stack.pushPathByName('about', null); },
          onOpenLicenses: () => { this.stack.pushPathByName('licenses', null); }
        })
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'player') {
      NavDestination() {
        PlayerPage({
          scheme: this.scheme(),
          fontScale: this.fontScale(),
          player: this.player,
          favorites: this.favorites,
          stamps: this.stamps,
          notes: this.notes,
          settings: this.settings,
          chapters: this.chapters,
          onBack: () => { this.closePlayer(); },
          onOpenQueue: () => { this.stack.pushPathByName('queue', null); },
          onOpenPodcast: (feedUrl: string) => { this.openPodcastByFeed(feedUrl); }
        })
      }
      .hideTitleBar(true)
      /**
       * 系统返回(手势 / 返回键)也要走同一扇门。默认行为是把这一层 NavDestination
       * pop 掉 —— 卡片进来的那一次于是先回到首页,用户要按第二次才退出。
       * 返回 true = 已处理,不要再做默认 pop。
       */
      .onBackPressed(() => {
        if (!this.playerFromWidget) return false;
        this.closePlayer();
        return true;
      })
      .padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'listen_stats') {
      NavDestination() {
        ListenStatsPage({
          scheme: this.scheme(), fontScale: this.fontScale(),
          listenStats: this.listenStats,
          onBack: () => { this.stack.pop(); }
        })
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'about') {
      NavDestination() {
        AboutPage({
          scheme: this.scheme(), fontScale: this.fontScale(),
          onBack: () => { this.stack.pop(); }
        })
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'licenses') {
      NavDestination() {
        LicensesPage({
          scheme: this.scheme(), fontScale: this.fontScale(),
          onBack: () => { this.stack.pop(); }
        })
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'footprint') {
      NavDestination() {
        FootprintPage({
          scheme: this.scheme(), fontScale: this.fontScale(),
          stamps: this.stamps,
          onBack: () => { this.stack.pop(); }
        })
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'library_section') {
      // 音阁子页(订阅 / 收藏 / 下载 / 待播 / 历史 / 批注 / 哔哩哔哩 / 电台):
      // 全屏页,底栏收起,悬浮迷你条常驻 —— 与 Android `library/{section}` 路由同形。
      NavDestination() {
        Stack({ alignContent: Alignment.Bottom }) {
          LibraryPage({
            scheme: this.scheme(),
            fontScale: this.fontScale(),
            initialSection: this.libSection,
            onBack: () => { this.stack.pop(); },
            player: this.player,
            settings: this.settings,
            subscriptions: this.subscriptions,
            inbox: this.inbox,
            stations: this.stations,
            favorites: this.favorites,
            downloads: this.downloads,
            history: this.history,
            notes: this.notes,
            downloadManager: this.downloadManager,
            bottomPad: this.player.current === null
              ? this.bottomInset : this.detailLanding() + MINI_H,
            onOpenPodcast: (p: Podcast) => this.openPodcast(p),
            onOpenChannel: (feedUrl: string) => this.openPodcastByFeed(feedUrl),
            onPlayEpisode: (e: Episode, q: Episode[], tag: string) => this.playEpisode(e, q, tag),
            onPlayNote: (n: EpisodeNote) => this.playNote(n)
          })
          if (this.player.current !== null) {
            MiniPlayerBar({
              side: navMargin(this.windowWVp),
              scheme: this.scheme(),
              fontScale: this.fontScale(),
              player: this.player,
              onExpand: () => { this.stack.pushPathByName('player', null); },
              onOpenQueue: () => { this.stack.pushPathByName('queue', null); },
              onClose: () => this.closeMini(this.detailMiniRect())
            })
              .margin({ bottom: this.detailLanding() })
              .opacity(this.barGhost ? 0 : 1)
          }
        }
        .width('100%')
        .height('100%')
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'queue') {
      NavDestination() {
        QueuePage({
          scheme: this.scheme(), fontScale: this.fontScale(),
          player: this.player,
          onBack: () => { this.stack.pop(); },
          onOpenChannel: (feedUrl: string) => this.openPodcastByFeed(feedUrl)
        })
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(this.scheme().background)
    }
    else if (name === 'podcast') {
      NavDestination() {
        /**
         * 频道页的播放条是**悬浮层**,不是 Column 的末行(2026-10-15 改)。
         *
         * 旧写法它自己占一行、底边正好贴在避让区上沿 —— 于是胶囊下半截的两个圆角
         * 吃在屏幕边里,读出来就是"底部一块不透明的长方形板",和三个 tab 页上那颗
         * 悬浮椭圆不是同一个东西。现在两页同一口径:左右同那道 23vp 缝(在组件内部的
         * [navMargin(this.windowWVp)])、列表侧用 `contentEndOffset` 让出「落点 + 条高」,
         * 否则末项永远滚不出条子底下。
         * 这一页没有 tab 栏,所以**永不收束**(`collapsed` 用组件默认值 false)。
         *
         * ⚠️ **但只改成悬浮还不够**(2026-10-16 用户第二次指出「底部依然有一小段不透明」,
         * 并确认说的不是胶囊):那块板是这一支的 `padding({ bottom: bottomInset })` 留下的 ——
         * 避让区那一条被 `backgroundColor` 铺成纯色,列表滚到边就截断,胶囊坐在板上方,
         * 整页底部读起来就是"内容里嵌了一块不透明的东西"。三个 tab 页没有这一条:
         * 外壳只垫 `top`(见下面 `.padding({ top: this.topInset })`),底部由 `HdsTabs`
         * 自己按 `barBottomMargin = bottomInset` 落。所以这里改成同一口径,**inset 进两处**:
         * 胶囊落点、列表让位 = 落点 + 条高。
         * 只进一处都不成立 —— 只进落点则末行藏进小白条,只进让位量则那条板照旧。
         *
         * ⚠️ **落点不走 tab 页那式子(`inset + 缝`)**,走 [channelMiniBottom] —— 它把基准
         * 钳到 Android 那道 16vp。2026-10-17 用户第三次提这一处:量出来 Android 24dp /
         * 鸿蒙 36vp(占屏 3.06% vs 4.35%),差的全在鸿蒙那道更高的指示器区上。
         */
        Stack({ alignContent: Alignment.Bottom }) {
          PodcastDetailPage({
            scheme: this.scheme(),
            fontScale: this.fontScale(),
            seed: this.detailSeed,
            subscriptions: this.subscriptions,
            downloadManager: this.downloadManager,
            history: this.history,
            listenStats: this.listenStats,
            // 单集行的「正在播放」高亮要读播放态
            player: this.player,
            bottomPad: this.player.current === null
              ? this.bottomInset : this.detailLanding() + MINI_H,
            onBack: () => { this.stack.pop(); },
            onPlayEpisode: (e: Episode, q: Episode[], tag: string) => this.playEpisode(e, q, tag)
          })
          if (this.player.current !== null) {
            MiniPlayerBar({
              side: navMargin(this.windowWVp),
              scheme: this.scheme(),
              fontScale: this.fontScale(),
              player: this.player,
              onExpand: () => { this.stack.pushPathByName('player', null); },
              onOpenQueue: () => { this.stack.pushPathByName('queue', null); },
              onClose: () => this.closeMini(this.detailMiniRect())
            })
              .margin({ bottom: this.detailLanding() })
              .opacity(this.barGhost ? 0 : 1)
              /**
               * 塌陷退场:纵向压扁到 0 + 淡出(参考视频里播放条被压成细缝后消失,
               * 不是横滑也不是纯淡出)。出现时同一形状反向弹出。
               * 与 [closeMini] 的 animateTo 配套 —— transition 只管条子自己的形,
               * 列表让位量那条在 animateTo 的隐式动画里。
               */
              .transition(TransitionEffect.scale({ x: 1, y: 0 })
                .combine(TransitionEffect.OPACITY)
                .animation({ curve: morphSpring() }))
          }
        }
        .width('100%').height('100%')
      }
      .hideTitleBar(true)
      .padding({ top: this.topInset })
      .backgroundColor(this.scheme().background)
    }
  }

  /**
   * 三个 tab 页的滚动都汇到这里(页面各自在滚动容器上挂 `.onDidScroll` 再传上来)。
   *
   * 口径与参考对象一致:**往下滚(看后面的内容)收束,往上滚展开**。
   * 判据用**累计量**而不是单帧量 —— `onDidScroll` 每帧给的是这一帧滚了多少,
   * 惯性滑动里一帧只有 1–8vp,按单帧判阈值要么一碰就翻、要么永远不翻。
   * 每次翻转后清零,所以"往回滚 40vp"要重新攒满,不会在临界点来回抖。
   *
   * ⚠️ 这个回调**每帧都跑**,所以里面只许有加减法和几次布尔比较(硬规矩 6)。
   * 真正被改的状态只有 `collapsed`,而它只让栏项的 opacity、播放条的四个几何量,以及**每翻转一次**
   * 重建一份 `barFloatingStyle`(第五轮起里面多了 `barOpacity`)重算 —— 都是按次而非按帧,
   * 不动列表数据、也不让页面重新 measure(让位量按展开态恒定,见 [underBarPad])。
   *
   * ⚠️ **展开那一支必须按"这一阵动的拖拽方向"过滤,不能只看 dy 的符号**(2026-10-16 装机逐帧取证)。
   * 现象:首页一路往下滑到底,播放条刚收进去就自己弹回展开态,而且**每次划到底都必然发生**。
   * 在发现页那一处真正在滚的容器上挂探针打 `(dy, st)` 之后,结论是
   * **列表撞到边界之后的回弹同样走 `onDidScroll`,而且是 `st=Fling`、符号与刚才那一下相反**:
   * 一次惯性划到底 = 拖拽段 `st=Scroll` 每帧 +1~+5vp(累计过 40 → 收束、清零),
   * 松手后回弹段 `st=Fling` 每帧 −3~−10.6vp、**一整串合计 −45 ~ −48vp** ——
   * 阈值只有 40,所以回弹必然把 `collapsed` 掀回 false。当场 30 次翻转里 15 次是这种"收束后 0.5~1.3 秒被回弹掀翻"。
   * 修法是把方向**锚在手指真的按住屏幕的那一段**:只有 `Scroll` 帧更新 [morphDir],
   * `Fling`/`Idle` 帧只许延续它 —— 回弹与拖拽段反号 ⇒ 不计入 ⇒ **滑到底保持收束**;
   * 而"轻轻一划靠惯性往回滚"这种真意图照旧算(它的拖拽段本身就是负号)。
   * 顺带把硬规矩 9 补上:程序化滚动(`scrollTo` / 换 tab 复位)没有拖拽段,`morphDir` 仍是 0
   * ⇒ 两支都不认,原先那种"进页自动滚一段就把栏掀一下"的路径一并堵掉。
   *
   * 另一端**不需要同构**:Android 那侧读的是 `NestedScrollConnection` 的 `consumed`,
   * 边界回弹不进 `consumed`(它走 overscroll 通道),所以那边装机 10 轮划到底没有这一现象。
   * 按硬规矩 2,这属于"两端滚动回调给的东西本来就不同形",不是可以互相类推的参数。
   */
  private feedScroll(dy: number, st: ScrollState): void {
    if (this.player.current === null) return;
    const dir: number = dy > 0 ? 1 : (dy < 0 ? -1 : 0);
    if (dir === 0) return;
    if (st === ScrollState.Scroll) {
      this.morphDir = dir;
    } else if (this.morphDir !== dir) {
      // 惯性段与方向相反的帧 = 边界回弹,不是用户改主意的证据
      return;
    }
    this.morphAcc += dy;
    if (this.morphAcc >= MORPH_SLOPE) {
      this.morphAcc = 0;
      // 显式判重再赋值:连续往下滚会反复越过阈值,而"同值也要写进 AppStorage"会让三个
      // 栏项和播放条每攒满 40vp 就白重算一遍
      if (!this.collapsed) this.collapsed = true;
    } else if (this.morphAcc <= -MORPH_SLOPE) {
      this.morphAcc = 0;
      if (this.collapsed) this.collapsed = false;
    }
  }

  /**
   * 底部栏被点一下(`HdsTabs.onTabBarClick`)。**只数双击,不切页** —— 切页是组件自己的事
   * (它读 `index`,并且会回调 `onChange`)。
   *
   * 为什么双击要贴着栏判、不放进 `onChange`:切格才走 `onChange`,而用户双击的是**当前那一格**,
   * 那一下根本不换页 ⇒ 回调里永远数不到第一下。Android 侧同一条(`GlassNavBar` 里
   * `commitIdx == currentSelected` 那支),两端理由是同一个。
   *
   * 判据用**同一格 + 间隔 ≤ [TAB_DOUBLE_TAP_MS]**,一次双击只认一次(触发后把窗口清掉,
   * 第三下重新算)—— 否则连点三下会回顶两次。切格会清窗口(见 `.onChange`),
   * 免得"点 A 切过去,再点一下"被读成双击。
   */
  private onTabBarClick(i: number): void {
    const now: number = Date.now();
    if (this.lastTabTapIdx === i && now - this.lastTabTapAt <= TAB_DOUBLE_TAP_MS) {
      this.lastTabTapAt = -1;
      this.lastTabTapIdx = -1;
      // 栏给的是可见下标,回顶 token 按**页身份**分发(底栏现在是发现 0 / 追更 2 / 音阁 3)。
      const kind = this.kindAt(i);
      if (kind === 0) this.discoverTopToken++;
      else if (kind === 2) this.feedTopToken++;
      else this.libraryTopToken++;
    } else {
      this.lastTabTapAt = now;
      this.lastTabTapIdx = i;
    }
  }

  /// 底栏可见页的稳定页号序列。三格恒定,不再随「启用电台」设置增减。
  private visibleKinds(): number[] {
    // 1.1.6:发现 0 / 追更 2 / 音阁 3;电台挪进音阁菜单「哔哩哔哩」下面,设置移入左侧抽屉。
    return this.routes.map((id: string) => this.kindOf(id));
  }

  /// 稳定页号 → 可见下标;页不可见时落回 0(调用方只会在可见页上问)。
  private visibleIndexOf(kind: number): number {
    const i = this.visibleKinds().indexOf(kind);
    return i < 0 ? 0 : i;
  }

  /// 可见下标 → 稳定页号。
  private kindAt(i: number): number {
    const kinds = this.visibleKinds();
    return i >= 0 && i < kinds.length ? kinds[i] : kinds[0];
  }

  /// 把 `tab` 与 `tabKind` 对齐到当前可见序列。功能开关变化与冷启动都走这一处。
  private syncTabToVisible(): void {
    const kinds = this.visibleKinds();
    let kind = this.tabKind;
    if (kinds.indexOf(kind) < 0) kind = this.kindOf(NavStore.current().home);
    this.tabKind = kind;
    this.tab = kinds.indexOf(kind);
  }

  /// 收束态左端那颗小圆球:只把播放条放回两行共存,不改当前 tab(盘上是当前那一格,点它不切页)。
  private expandMini(): void {
    this.morphAcc = 0;
    this.morphDir = 0;
    this.collapsed = false;
  }

  /**
   * 点 X 关掉播放条 —— **粒子消散版**(2026-10-25 第二版形态,参考用户视频):
   * 条子立即隐身但占位保留,同屏炸出碎片;430ms(粒子散尽)后才在 animateTo 里
   * `close()` 收布局 —— 于是"内容上移补位"落在散尽之后,与视频次序一致。
   * 若直接 close(),布局收拢和粒子飞散同时发生,读起来是"边散边塌"。
   *
   * rect 来自两处组装点(tab 外壳/频道页),坐标系是**屏幕绝对 vp** —— 粒子层
   * 是根 Stack 里的全屏 Canvas,两边必须同一坐标系。
   */
  private closeMini(rect: number[]): void {
    this.dissolve.burst(rect[0], rect[1], rect[2], rect[3]);
    this.barGhost = true;
    setTimeout((): void => {
      this.getUIContext().animateTo({ curve: morphSpring() }, () => {
        this.player.close();
      });
      // 条子已随 current=null 摘除,ghost 复位只影响"下一次起播"的初始透明度
      this.barGhost = false;
    }, 650);
  }

  /// tab 外壳那一处播放条的屏幕矩形。2026-11-09 起两态同高([MINI_H] = [MINI_H_COLLAPSED]),
  /// 收束只改落点、不改高度。
  private tabMiniRect(): number[] {
    return [navMargin(this.windowWVp), this.windowHvp - this.miniBottom() - MINI_H,
      this.windowWVp - navMargin(this.windowWVp) * 2, MINI_H];
  }

  /// 频道详情页那一处(永不收束,恒 [MINI_H],落点走 [detailLanding])。
  private detailMiniRect(): number[] {
    return [navMargin(this.windowWVp), this.windowHvp - this.detailLanding() - MINI_H,
      this.windowWVp - navMargin(this.windowWVp) * 2, MINI_H];
  }

  /**
   * 播放条这一整块距屏底的落点。
   *
   * - 展开:抬到栏**上方**再留 8vp 缝(参考片实测那两道 26px);
   * - 收束:落进栏那 56vp 里,于是只剩手势区那一道。
   *
   * 2026-11-09 起两态块高相同(见 [MINI_H]),所以这里改的 64vp 是**纯平移**
   * —— 上一版还叠着"块高 48 → 56"那一档,两端看起来一样高、实际是两条曲线叠出来的。
   *
   * 栏由 `HdsTabs` 画,它自己按 `barBottomMargin = bottomInset` 浮在避让区上方
   * (见 `BottomBar.barFloating`),所以两种落点都以"屏底往上 bottomInset"为基准,不用自己算栏高。
   */
  // 三个页签、播放条和滚动余量多次读同一高度，避免每次播放进度变化都重测。
  private tabMeasureKey: string = '';
  private measuredHeight: number = 56;

  private tabHeight(): number {
    const ui = this.getUIContext();
    const scale = this.fontScale();
    const key = [this.windowWVp.toString(), ui.vp2px(1).toString(), ui.fp2px(12 * scale).toString(),
      L.s('nav_discover'), L.s('nav_feed'), L.s('nav_library')].join('|');
    if (key !== this.tabMeasureKey) {
      this.measuredHeight = measuredTabHeight(ui, this.windowWVp, scale);
      this.tabMeasureKey = key;
    }
    return this.measuredHeight;
  }

  private miniBottom(): number {
    return this.collapsed ? this.bottomInset : this.bottomInset + this.tabHeight() + MINI_GAP;
  }

  /**
   * 频道页(没有 tab 栏那一支)悬浮胶囊的落点。见 [channelMiniBottom] 的账 ——
   * 那一页的落点与列表让位必须同源于此,否则改了落点忘了让位,末行会藏进胶囊底下。
   */
  private detailLanding(): number {
    return channelMiniBottom(this.bottomInset);
  }

  /**
   * 页面滚动内容需为底部悬浮层让出的空间 = 栏高 + 手势区 + 播放条(展开态那一档)。
   *
   * 式子收在 `BottomBar.barReserve` 里,和栏自己的几何同源 —— 收小留白时最容易漏这一处,
   * 漏了列表末尾多出一条空白(或者末项被栏压住)。
   *
   * ⚠️ **不含 collapsed**:收束时播放条整块落进栏里,本可以少让 56vp,但那样每次翻转都要
   * 重排整条列表,而翻转恰恰发生在滚动中。宁可末尾多一条空白。
   */
  private underBarPad(): number {
    return barReserve(this.bottomInset, this.player.current !== null, this.tabHeight());
  }

  /// 三个 tab 项的栏内容。@Builder 只负责"挂上组件",**所有会变的量都由组件自己订阅**
  /// (见 `BottomBar.SystemTabItem` 的注释),这里不按值传选中态。
  @State routes: string[] = CLASSIC.slice();
  @State temporary: string = '';
  @StorageProp(NAV_CHANGED) @Watch('refreshLayout') navVersion: number = 0;
  private kinds: string[] = ['discover', '', 'inbox', 'library', ''].concat(MODULES.slice(3));
  private kindOf(id: string): number {
    if (!this.kinds.includes(id)) this.kinds.push(id);
    return this.kinds.indexOf(id);
  }
  private refreshLayout(): void {
    if (!NavStore.loaded) return;
    this.routes = NavStore.current().items.slice();
    this.lastTabTapIdx = -1;
    this.syncTabToVisible();
  }
  private selectTarget(id: string): void {
    if (!allowed(id, NavStore.value.music, this.settings.bilibiliEnabled)) return;
    if (this.temporary) { this.stack.pop(); this.temporary = ''; }
    if (this.routes.includes(id)) {
      this.tabKind = this.kindOf(id);
      this.syncTabToVisible();
    } else {
      this.temporary = id;
      this.stack.pushPathByName('temporary', null);
    }
  }
  private sectionFor(id: string): string {
    if (id === 'library') return '';
    if (id === 'subscriptions') return 'subs';
    if (id === 'downloads') return 'dl';
    return id;
  }
  @Builder
  navSlot(id: string) {
    SystemTabItem({
      tabHeight: this.tabHeight(), index: this.routes.indexOf(id), label: navLabel(id),
      icon: id === 'discover' ? Sym.discover : id === 'library' ? Sym.library : BALL_ICONS[this.kindOf(id)] ?? Sym.library,
      iconFill: BALL_ICONS[this.kindOf(id)] ?? Sym.libraryFill,
      hasFill: id === 'discover' || id === 'library', settings: this.settings
    })
  }
  @Builder
  targetPage(id: string) {
    if (id === 'discover') {
      DiscoverPage({
        onSettings: () => { this.stack.pushPathByName('settings', null); },
        scheme: this.scheme(),
        fontScale: this.fontScale(),
        active: (this.tabKind === 0 && this.stack.size() === 0) || this.temporary === 'discover',
        settings: this.settings,
        history: this.history,
        subscriptions: this.subscriptions,
        searchHistory: this.searchHistory,
        radio: this.radio,
        // `CATALOG=false` 的降级渠道下,有订阅的人首屏主体就是「最新」+ 播放态高亮(见 subscribeStarter)
        inbox: this.inbox,
        player: this.player,
        bottomPad: this.underBarPad(),
        onScrollDy: (dy: number, st: ScrollState) => this.feedScroll(dy, st),
        // 双击底部「发现」回顶(见 [onTabBarClick])
        scrollTopToken: this.discoverTopToken,
        onOpenFeed: () => {
          this.discoveringForFeed = false;
          this.selectTarget('inbox');
          this.feedTopToken++;
        },
        feedSearchRequested: $feedSearchRequested,
        onOpenPodcast: (p: Podcast) => this.openPodcast(p),
        // 封面/头像单独可点 → 频道页。与上面那颗不同:那颗拿整个 Podcast(发现页
        // 手上就有),这颗只拿 feedUrl(列表行只有这一集),由 openPodcastByFeed 查/合成种子。
        onOpenChannel: (feedUrl: string) => this.openPodcastByFeed(feedUrl),
        onPlayEpisode: (e: Episode, q: Episode[], tag: string) => this.playEpisode(e, q, tag)
      })
    } else if (id === 'inbox') {
      FeedPage({
        onSettings: () => { this.stack.pushPathByName('settings', null); },
        active: this.tabKind === 2 || this.temporary === 'inbox',
        scheme: this.scheme(),
        fontScale: this.fontScale(),
        player: this.player,
        inbox: this.inbox,
        subscriptions: this.subscriptions,
        history: this.history,
        bottomPad: this.underBarPad(),
        onScrollDy: (dy: number, st: ScrollState) => this.feedScroll(dy, st),
        scrollTopToken: this.feedTopToken,
        onDiscover: () => {
          this.discoveringForFeed = true;
          this.selectTarget('discover');
          if (Features.CATALOG) this.discoverTopToken++;
          else this.feedSearchRequested = true;
        },
        onSubscribed: () => {
          if (!this.discoveringForFeed || this.tabKind !== 0) return;
          this.discoveringForFeed = false;
          this.selectTarget('inbox');
        },
        onOpenChannel: (feedUrl: string) => this.openPodcastByFeed(feedUrl),
        onPlayEpisode: (e: Episode, q: Episode[], tag: string) => this.playEpisode(e, q, tag)
      })
    } else if (allowed(id, NavStore.value.music, this.settings.bilibiliEnabled)) {
      LibraryPage({
        onSettings: () => { this.stack.pushPathByName('settings', null); },
        initialSection: this.sectionFor(id),
        onBack: () => { this.stack.pushPathByName('settings', null); },
        scheme: this.scheme(),
        fontScale: this.fontScale(),
        player: this.player,
        settings: this.settings,
        subscriptions: this.subscriptions,
        favorites: this.favorites,
        downloads: this.downloads,
        history: this.history,
        downloadManager: this.downloadManager,
        bottomPad: this.underBarPad(),
        onScrollDy: (dy: number, st: ScrollState) => this.feedScroll(dy, st),
        scrollTopToken: this.libraryTopToken,
        onOpenPodcast: (p: Podcast) => this.openPodcast(p),
        onOpenChannel: (feedUrl: string) => this.openPodcastByFeed(feedUrl),
        notes: this.notes,
        inbox: this.inbox,
        // 电台作为音阁子页需要电台 store(原来它自己占底栏那一格时由 Index 直传)
        stations: this.stations,
        onPlayEpisode: (e: Episode, q: Episode[], tag: string) => this.playEpisode(e, q, tag),
        onPlayNote: (n: EpisodeNote) => this.playNote(n),
        onOpenListenStats: () => { this.stack.pushPathByName('listen_stats', null); },
        // 菜单某一行 → 全屏子页(底栏收起,悬浮迷你条常驻,与 Android `library/{section}` 同形)
        onOpenSection: (id: string) => {
          this.libSection = id;
          this.stack.pushPathByName('library_section', null);
        }
      })
    }
  }

  @Builder
  shell() {
    // Stack 叠层(自上而下两层):内容(HdsTabs,栏由它画)在底、播放条在顶。
    // 之所以还要这层 Stack:播放条要能**落进**栏那 56vp 里(收束态),而栏是悬浮胶囊、
    // 压在页面内容之上,页面内容进不去 —— 只能盖在上面。
    Stack({ alignContent: Alignment.Bottom }) {
      // ── 侧边抽屉(位于主界面下层,与主界面同一 z 轴高度;主界面整体右移让出抽屉)──
      if (this.drawerOpen) {
        Column() {
          // 1.1.8:品牌「余音 + 余音绕梁,隽永悠长」从发现页顶部挪到抽屉顶部 ——
          // 发现页头部只留「发现」二字,与追更 / 音阁同形;侧边栏是全局入口,
          // 品牌放这里比放在某一页的页头更站得住。
          // 下面那行声波徽标 + 累计收听时长是原有小统计头(与听觉足迹呼应),保留。
          Column({ space: 2 }) {
            Text(L.s('app_title'))
              .fontSize(TypeScale.headlineMedium * this.fontScale())
              .fontWeight(600)
              .fontColor(this.scheme().onSurface)
            Text(L.s('app_slogan'))
              .fontSize(TypeScale.body * this.fontScale())
              .fontColor(this.scheme().onSurfaceVariant)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 24, right: 24, top: 28, bottom: 14 })

          // 分割线放在品牌(余音 + 标语)与累计收听之间 —— 品牌是抽屉的抬头,
          // 统计头与下面的菜单项同属功能区。
          Divider()
            .strokeWidth(0.5)
            .color(withAlpha(this.scheme().outline, 0.5))
            .margin({ left: 20, right: 20 })

          // 与下面的 drawerItem / 主题切换同一套图标规格(36vp 圆角底 + 20vp 图标)
          // 与同一左边距(20vp):侧边栏里所有图标必须等大、左缘对齐。
          Row({ space: 14 }) {
            Row() {
              Glyph({ symbol: Sym.playing, dim: 20, color: this.scheme().primary })
            }
            .width(36)
            .height(36)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(withAlpha(this.scheme().primary, 0.12))
            .borderRadius(10)

            Column({ space: 2 }) {
              Text(L.s('drawer_listen_total'))
                .fontSize(TypeScale.label * this.fontScale())
                .fontColor(this.scheme().onSurfaceVariant)
              if (this.listenTotalMs() > 0) {
                Text(formatListenDuration(Math.floor(this.listenTotalMs() / 1000)))
                  .fontSize(TypeScale.titleMedium * this.fontScale())
                  .fontWeight(600)
                  .fontColor(this.scheme().onSurface)
              } else {
                Text(L.s('listen_stats_empty'))
                  .fontSize(TypeScale.body * this.fontScale())
                  .fontColor(this.scheme().onSurfaceVariant)
              }
            }
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          // bottom 与 drawerItem 的 vertical 同为 12vp:累计收听 → 听觉足迹的间隙
          // = 12 + 12 = 24vp,与下面各菜单项之间完全一致(不再另加间隔)。
          .padding({ left: 20, right: 20, top: 14, bottom: 12 })
          .alignItems(VerticalAlign.Center)

          this.drawerItem(Sym.footprint, L.s('footprint_title'), () => {
            this.closeDrawer();
            this.stack.pushPathByName('footprint', null);
          })
          this.drawerItem(Sym.settings, L.s('nav_settings'), () => {
            this.closeDrawer();
            this.stack.pushPathByName('settings', null);
          })
          // 关于只在设置里有入口;侧边栏不再重复放。

          Blank()
          // 底部左侧:一键切换日间 / 夜间模式。
          this.drawerThemeToggle(this.settings.themeMode === 2 ||
            (this.settings.themeMode === 0 && this.systemDark))
        }
        .width(this.drawerW())
        .height('100%')
        .position({ x: 0, y: 0 })
        .translate({ x: -this.drawerW() * (1 - this.drawerFrac) })
        // 与主界面同用 background(浅色宣纸 / 深色水墨),不用更白的 surface。
        .backgroundColor(this.scheme().background)
        .padding({ top: this.topInset, bottom: this.bottomInset })
        .gesture(
          PanGesture({ direction: PanDirection.Horizontal, distance: 8 })
            .onActionStart(() => { this.drawerDragging = true; this.drawerStartFrac = 1; })
            .onActionUpdate((e: GestureEvent) => {
              if (!this.drawerDragging || e.offsetX >= 0) return;
              this.drawerFrac = this.clampFrac(1 + e.offsetX / this.drawerW());
            })
            .onActionEnd(() => { this.endDrawerDrag(); })
            .onActionCancel(() => { this.endDrawerDrag(); })
        )
      }

      // ── 主界面(随抽屉进度整体右移,左侧圆角露出下层抽屉;不缩小/不模糊/不盖遮罩)──
      Stack({ alignContent: Alignment.Bottom }) {
          Column() {
            HdsTabs({ barPosition: BarPosition.End, index: this.visibleIndexOf(this.tabKind) }) {
              ForEach(this.routes, (id: string) => {
                TabContent() { this.targetPage(id) }.tabBar(this.navSlot(id))
              }, (id: string) => id)

            }
            /**
             * 栏交给 **`HdsTabs` 的悬浮样式**画(2026-10-14,路线 A;自绘胶囊退役进
             * `harmony/shelved/PillTabBar.ets`,恢复步骤在那份文件头部)。
             *
             * **悬浮样式要求三条同时成立**(官方示例的硬条件,少一条就画成普通通栏):
             * `barOverlap(true)` + `vertical(false)` + `barPosition(BarPosition.End)`。
             *
             * - `barHeight`:栏高按最长译名和实际字号测量，至少 56vp;
             * - `barOverlap(true)`:栏**透**——糊的是它背后那行列表内容。这要求页面给底部让出
             *   余量([underBarPad]),否则滚到底末项被栏压住;
             * - `barFloatingStyle`:侧边距 23vp、宽度 = 窗口宽 − 2×23vp、距屏底 = 整个手势避让区,
             *   材质档位见 `BottomBar.barFloating`;**其中 `barOpacity` 按 `collapsed` 取**
             *   (2026-10-15 第五轮):收束态整条系统栏淡到 0,因为那一行由播放条自己当容器,
             *   两层胶囊叠着就不是参考片那个形态。代价是**这一行三个 tab 在收束态点不动** —— 那条
             *   现在是设计的必然(先点球展开再切格),不是待修的 bug,口径见 `BottomBar` 头部那一节;
             * - **不再写 `barBackgroundColor` / `barBackgroundBlurStyle` / `divider`**。这三条是
             *   "近似磨砂"那一版的零件,而这一版要验的正是**系统材质自己长什么样** —— 同时压上去
             *   就等于又自绘一层,装机看到的不是系统的东西(深浅态那一侧的坑见 H174);
             * - `scrollable(false)`:左右滑切页仍关着,与自绘版一致(列表里有横滑组件,会抢手势);
             * - **`padding` 只留 top**(见下一层):栏底到屏底那一段由 `barBottomMargin` 给,
             *   所以 Tabs 必须铺到屏底,列表才滚得到栏**背后**。系统栏那版在这里压了
             *   `bottom: bottomInset`,那是"栏贴着手势区上沿"的形状,已经不适用。
             */
            .barHeight(this.tabHeight())
            .barMode(BarMode.Fixed)
            .vertical(false)
            .scrollable(false)
            .barOverlap(true)
            .barFloatingStyle(barFloating(this.bottomInset, this.windowWVp, this.materialType, this.collapsed, this.drawerFrac))
            // 双击回顶的判定(见 [onTabBarClick])。⚠️ 它与 `onChange` **不是一回事**:
            // 点当前那一格不换页、不走 `onChange`,但这里照样回调 —— 双击的第一下只能在这儿数到。
            .onTabBarClick((i: number) => { this.onTabBarClick(i); })
            .onChange((i: number) => {
              this.tab = i;
              // 同时记下页身份:可见下标会随「电台」在场与否变化,后面所有"在哪一页"的判断读它。
              this.tabKind = this.kindAt(i);
              if (this.tabKind !== 0) this.discoveringForFeed = false;
              // 换格就把双击窗口清掉:先点 A 切过去、紧接着补一下,不该被读成"双击 A"
              this.lastTabTapAt = -1;
              this.lastTabTapIdx = -1;
            })
            .width('100%')
            .height('100%')
          }
          .width('100%')
          .height('100%')
          .padding({ top: this.topInset })

        /**
         * 播放条。**挂在 Tabs 之后**:两者同处底部对齐的 Stack,后写的在上,
         * 收束态播放条才盖得住悬浮栏那 56vp。
         */
        if (this.player.current !== null) {
          Column() {
            MiniPlayerBar({
              side: navMargin(this.windowWVp),
              scheme: this.scheme(),
              fontScale: this.fontScale(),
              player: this.player,
              collapsed: this.collapsed,
              // 三个 tab 外壳这一颗**开**封面跳转;频道详情页那处(上面 `podcast` 分支)保持关,
              // 在那里点自己这档的头像等于往栈上再压一份同一个页面。
              coverOpensChannel: true,
              onExpand: () => { this.stack.pushPathByName('player', null); },
              onOpenQueue: () => { this.stack.pushPathByName('queue', null); },
              onOpenChannel: (feedUrl: string) => this.openPodcastByFeed(feedUrl),
              onBallTap: () => this.expandMini(),
              onClose: () => this.closeMini(this.tabMiniRect())
            })
            .opacity((this.barGhost ? 0 : 1) * (1 - this.drawerFrac))
          }
          .width('100%')
          /**
           * 落点随收束态在 `bottomInset` 与 `bottomInset + 56 + 8` 之间弹簧过去,
           * 曲线与播放条内部那几个几何量同源([morphSpring])—— 两处不同步就是"散架"。
           */
          .padding({ bottom: this.miniBottom() })
          /**
           * **自身不吃触摸**。这一层是"落点容器",它的 `padding({ bottom })` 一直铺到屏底,
           * 默认命中模式下会把整块透明区域(含 tab 栏那 56vp)的点击全吞掉 —— 于是
           * **"只要播放条在显示,三个 tab 就全部点不动"**(装机实测:点音阁无反应,
           * 而同一坐标在收起态会命中播放条自己的按钮)。
           * `HitTestMode.None` 只放过容器自身,子节点(播放条那一行)照常响应。
           */
          .hitTestBehavior(HitTestMode.None)
          .animation({ curve: morphSpring() })
          /** 塌陷退场与频道页那处同一条(见 podcast 分支的注释)。 */
          .transition(TransitionEffect.scale({ x: 1, y: 0 })
            .combine(TransitionEffect.OPACITY)
            .animation({ curve: morphSpring() }))
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.scheme().background)
      .translate({ x: this.drawerW() * this.drawerFrac })
      .borderRadius({
        topLeft: 24 * this.drawerFrac,
        bottomLeft: 24 * this.drawerFrac
      })
      .clip(true)

      // 抽屉打开时罩住主界面:轻点收起,向左拖动跟手收起(不让触摸穿透到列表)。
      if (this.drawerOpen) {
        Row()
          .width(Math.max(0, this.windowWVp - this.drawerW() * this.drawerFrac))
          .height('100%')
          .position({ x: this.drawerW() * this.drawerFrac, y: 0 })
          // 不压暗主界面:主界面与抽屉同用 background 底色,压暗会让抽屉显得更白。
          .onClick(() => { this.closeDrawer(); })
          .gesture(
            PanGesture({ direction: PanDirection.Left, distance: 4 })
              .onActionStart(() => { this.drawerDragging = true; this.drawerStartFrac = 1; })
              .onActionUpdate((e: GestureEvent) => {
                if (!this.drawerDragging) return;
                this.drawerFrac = this.clampFrac(1 + e.offsetX / this.drawerW());
              })
              .onActionEnd(() => { this.endDrawerDrag(); })
              .onActionCancel(() => { this.endDrawerDrag(); })
          )
      }

      // 左侧起手区:横向整屏都能起手(原先只有屏宽 38%,靠右一点就拉不出来);
      // 透明且不拦下层点击(HitTestMode.Transparent),只认向右的横向拖动。
      if (!this.drawerOpen) {
        Row()
          .width('100%')
          // 底栏那一条的横滑交给 HdsTabs 切页,不能被这里抢成抽屉起手。
          // 栏顶 = 窗口高 − 手势避让区 − TAB_BAR_H。
          .height(Math.max(0, this.windowHvp - this.bottomInset - this.tabHeight()))
          .position({ x: 0, y: 0 })
          .hitTestBehavior(HitTestMode.Transparent)
          .gesture(
            PanGesture({ direction: PanDirection.Right, distance: 4 })
              .onActionStart(() => {
                this.drawerDragging = true;
                this.drawerStartFrac = 0;
                this.drawerOpen = true;
              })
              .onActionUpdate((e: GestureEvent) => {
                if (!this.drawerDragging) return;
                this.drawerFrac = this.clampFrac(e.offsetX / this.drawerW());
              })
              .onActionEnd(() => { this.endDrawerDrag(); })
              .onActionCancel(() => { this.endDrawerDrag(); })
          )
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.scheme().background)
  }

  /// 抽屉宽度:300vp 与屏宽 78% 取小(与 Android 侧同式)。
  private drawerW(): number {
    const w = this.windowWVp > 0 ? this.windowWVp * 0.78 : 300;
    return Math.min(300, w);
  }

  private clampFrac(v: number): number {
    if (v < 0) return 0;
    if (v > 1) return 1;
    return v;
  }

  /// 松手:从关闭态拉开仍要过半(阈值 0.35,与 Android 一致);
  /// 从打开态收起只要滑一小段 —— 拖过抽屉宽度的 12%(约 36~45vp)就收起。
  private endDrawerDrag(): void {
    if (!this.drawerDragging) return;
    this.drawerDragging = false;
    const wasOpen = this.drawerStartFrac > 0.5;
    const open = wasOpen ? this.drawerFrac > 0.88 : this.drawerFrac > 0.35;
    this.getUIContext().animateTo({ duration: 300, curve: Curve.Friction }, () => {
      this.drawerFrac = open ? 1 : 0;
    });
    if (!open) {
      setTimeout(() => {
        if (!this.drawerDragging && this.drawerFrac < 0.01) this.drawerOpen = false;
      }, 320);
    }
  }

  private closeDrawer(): void {
    this.drawerDragging = false;
    this.getUIContext().animateTo({ duration: 260, curve: Curve.Friction }, () => {
      this.drawerFrac = 0;
    });
    setTimeout(() => { this.drawerOpen = false; }, 280);
  }

  /// 抽屉里的一行:图标圆角底 + 文字(与 Android DrawerItem 同形)。
  /// 右侧不画 ">" 箭头:整行可点,图标与文字已表明是入口(与音阁菜单同一口径)。
  @Builder
  drawerItem(icon: Resource, label: string, act: () => void) {
    Row() {
      Row() {
        Glyph({ symbol: icon, dim: 20, color: this.scheme().primary })
      }
      .width(36)
      .height(36)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(withAlpha(this.scheme().primary, 0.12))
      .borderRadius(10)

      Text(label)
        .fontSize(TypeScale.body * this.fontScale())
        .fontColor(this.scheme().onSurface)
        .margin({ left: 14 })
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
    .alignItems(VerticalAlign.Center)
    .onClick(act)
  }

  /// 抽屉底部左侧的日夜切换:当前深色就显示「日间模式」(点一下切浅色),反之亦然。
  @Builder
  drawerThemeToggle(dark: boolean) {
    Row() {
      Row() {
        Glyph({ symbol: dark ? Sym.sun : Sym.moon, dim: 20, color: this.scheme().primary })
      }
      .width(36)
      .height(36)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(withAlpha(this.scheme().primary, 0.12))
      .borderRadius(10)

      Text(L.s(dark ? 'drawer_light_mode' : 'drawer_dark_mode'))
        .fontSize(TypeScale.body * this.fontScale())
        .fontColor(this.scheme().onSurface)
        .margin({ left: 14 })
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.toggleTheme(); })
  }

  /// 抽屉顶部「累计收听」:所有频道累计时长之和。
  private listenTotalMs(): number {
    const arr = this.listenStats.stats;
    let total = 0;
    for (let i = 0; i < arr.length; i++) total += listenedMsOf(arr[i]);
    return total;
  }

  private toggleTheme(): void {
    const mode: number = this.settings.themeMode;
    const dark: boolean = mode === 2 || (mode === 0 && this.systemDark);
    this.settings.setThemeMode(dark ? 1 : 2);
    this.tick = this.tick + 1;
    this.applySystemBar();
    this.applyColorMode();
  }
}
