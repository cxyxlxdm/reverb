import { LibraryLandscape } from './LibraryLandscape';
import { NavStore, NAV_CHANGED } from '../store/NavigationLayout';
import { ListenStatsStore } from '../store/ListenStatsStore';
import { StampStore } from '../store/StampStore';
import { listenedMsOf } from '../model/Models';
import { formatListenDuration } from './Components';
import { NoteReplayEntry } from "./NoteReplay";
import { Scheme, TypeScale, Metrics, Tracking, LineHeight, withAlpha } from '../theme/Theme';
import { L } from '../util/L';
import { Podcast, Episode } from '../model/Models';
import { SettingsStore } from '../store/SettingsStore';
import { SubscriptionStore, FavoriteStore, HistoryStore } from '../store/Stores';
import { DownloadStore } from '../store/DownloadStore';
import { DownloadManager } from '../playback/DownloadManager';
import { NoteStore, EpisodeNote } from '../store/NoteStore';
import { InboxStore } from '../store/InboxStore';
import { PlayerController } from '../playback/PlayerController';
import { ScreenHeader, TopBar, EmptyHint, Glyph, Sym, Artwork } from './Widgets';
import { PodcastListItem, PodcastGridItem, EpisodeListItem, PlayModeButton, ConfirmDialog, ConfirmSpec, formatTime, EpisodeBatchBar, BATCH_BAR_GAP, BATCH_AVOID, batchEnqueueAndToast } from './Components';
import { QueueBody } from './QueuePage';
import { MusicLibrary } from './MusicLibrary';
import { BilibiliPanel, BiliBackHandler } from './BilibiliPanel';
import { StationStore } from '../store/StationStore';

/**
 * 音阁两段的「列身份」。与 Android `LibraryScreen.kt` 的 `TAG_FAV/TAG_DL` 同值。
 * 同一个串用在**两处**:段条右端那颗模式按钮按它读写自己那一格,
 * 段内某一行起播时把它随 `playQueue` 传下去(装机日志里 `tag='…'` 读到的就是它)。
 * 两边必须是同一个值 —— 否则「在这一列设的模式」和「这一列起播时用的模式」各走各的,
 * 而且不会报错,只会表现成"设了没生效"。
 *
 * 频道主页用的是 `"podcast:" + (feedUrl 或频道名)`,那个前缀保证它撞不上这些。
 *
 * 「最新」那一列的 `TAG_INBOX` 不在这里了:2026-10-08 它提升成顶层「追更」页,
 * 串跟着搬到 `FeedPage.ets`。**值一个字母没改** —— 模式是按这个串存盘的,
 * 改值会让用户设备上已设的那一格静默失效。
 *
 * 「待播」段也**没有列身份串**:这一列就是 `PlayerController.userQueue` 本体,
 * 起播走 `playFromQueue`,模式在播放器身上那一层已经生效。给它挂一颗模式按钮,
 * 它改的会是"另一列的设置"而那一列就是它自己 —— 只是多一个能设错的地方。
 */
const TAG_FAV = 'fav';
const TAG_DL = 'dl';

/**
 * 音阁六段的**序号**。与 Android `LibraryScreen.kt` 的 `SEG_*` 同一组数,段的顺序两端一致。
 *
 * 为什么不写裸数字(见 H164 / H165):分段条右端那颗动作是**按序号**挂的,而序号会随增删段变化 ——
 * 「最新」提升成顶层页那次,若只改 `segments()` 不改判断,历史段就会挂上待播的动作。
 * 具名常量把契约写在名字上:**加一段时改的是这一组数,漏改会立刻在名字对不上的地方露出来**。
 */
const LIB_SEC_SUBS: string = 'subs';
const LIB_SEC_FAV: string = 'fav';
const LIB_SEC_DL: string = 'dl';
const LIB_SEC_QUEUE: string = 'queue';
const LIB_SEC_HISTORY: string = 'history';
const LIB_SEC_NOTES: string = 'notes';
const LIB_SEC_BILIBILI: string = 'bilibili';

/// 音阁:订阅 / 收藏 / 下载 / 待播 / 历史 / 批注 六分段。
/// 对应 Android `LibraryScreen.kt`。分段用 chips + Swiper 双向联动。
@Component
export struct LibraryPage {
  onReturn?: () => void;
  @Prop root: boolean = false;
  @StorageProp(NAV_CHANGED) navVersion: number = 0;
  @ObjectLink stamps: StampStore;
  @ObjectLink listenStats: ListenStatsStore;
  onOpenFootprint: () => void = () => {};
  @Prop scheme: Scheme;
  @Prop fontScale: number;
  /// 底部栏悬浮后,滚动内容需让出的底部空间(栏 + 手势区 + 播放条,Index 算好传入)。
  /// 只用于各 List 的 contentEndOffset / 宫格的尾部占位行。
  @Prop bottomPad: number = 0;
  /**
   * 双击底部「音阁」格回顶的触发器(Index 递增,见那里的 `onTabBarClick`)。
   * 音阁有六段,各自一条列表 —— 只有**当前这一段**会被滚(见 [onScrollTopToken])。
   */
  @Prop @Watch('onScrollTopToken') scrollTopToken: number = 0;
  /// 滚动量交给外壳,由它决定播放条收不收进底部栏(见 DiscoverPage 同名注释)
  onScrollDy: (dy: number, st: ScrollState) => void = () => {};
  @ObjectLink player: PlayerController;
  /**
   * 本页渲染用到的 store 一律经 `@ObjectLink` 接收(各 store 均已 `@Observed`,
   * 且都是「复制后整体赋值」,故字段变化能被观察到)。
   *
   * 不要退回 `AppContainer.get().xxx` 直读:那是未被观察的裸对象。本页原先四处交互
   * (宫格切换 / 清空历史 / 删除下载 / 「最新」刷新完成)都没有任何本地状态变化,
   * 于是点了界面不动;偶尔看着正常,是切分段或播放状态 tick 顺带刷新的。详见 H27。
   *
   * `inbox` 已经不在这儿了:2026-10-08「最新」提升成顶层「追更」页(`FeedPage.ets`),
   * 音阁换进的是「待播」—— 那份数据在 `player.userQueue` 上,player 本来就是 @ObjectLink。
   */
  @ObjectLink settings: SettingsStore;
  @ObjectLink subscriptions: SubscriptionStore;
  /// 追更回到底栏后这个 store 在本页已不用;保留prop仅为与 Index 的调用形状兼容。
  @ObjectLink inbox: InboxStore;
  /// 电台子页数据源(原来它自己占底栏那一格,1.1.6 随页面一起并进音阁)。
  @ObjectLink stations: StationStore;
  @ObjectLink favorites: FavoriteStore;
  @ObjectLink downloads: DownloadStore;
  @ObjectLink history: HistoryStore;
  @ObjectLink notes: NoteStore;
  @ObjectLink downloadManager: DownloadManager;
  onOpenPodcast: (p: Podcast) => void = () => {};
  /**
   * 单集行点封面进频道页。与行上的 `showChannelJump` **成对传**,理由见 `FeedPage` 同名注释
   * (ArkTS 没有 Android 那个 CompositionLocal,判据只能写成"开关 + 动作"两个 prop)。
   */
  onOpenChannel: (feedUrl: string) => void = () => {};
  onPlayEpisode: (e: Episode, queue: Episode[], tag: string) => void = () => {};
  /// 批注行:从**那一秒**起播(由 Index 走 `player.playAt`,与 `onPlayEpisode` 不是一条路)
  onPlayNote: (n: EpisodeNote) => void = () => {};
  onOpenSettings: () => void = () => {};
  onOpenListenStats: () => void = () => {};
  /// 点菜单某一行 → 由外壳 push 一个子页(Android 侧是 `library/{section}` 路由)。
  biliBack: BiliBackHandler = new BiliBackHandler();
  onOpenChart: (genre: string, onReturn: () => void) => void = () => {};
  onOpenSection: (id: string) => void = () => {};
  /// 子页模式:初始段 id 与返回动作(空串 = 菜单页)。
  @Prop initialSection: string = '';
  onBack: () => void = () => {};

  /// 当前段(空串 = 音阁菜单页)。
  @State section: string = '';
  /// 待确认的「删除某集下载」(非 null 即弹框)。null 表示没在确认。
  @State pendingDelete: ConfirmSpec | null = null;
  /// 待确认的「清空某一段」(历史 / 待播)。与 pendingDelete 分开两颗,是因为两者的
  /// 确认文案与动作不同,而 ConfirmSpec 已经把差异装在自己的四个字段里。
  @State pendingClear: ConfirmSpec | null = null;

  /**
   * 三段(收藏 / 下载 / 历史)**各一份**多选已选集合。
   *
   * 为什么不合成一份:与 Android 同形 —— 那边也是每个 Section 各自 `remember { mutableStateOf(...) }`
   * (`LibraryScreen.kt:324/386/466`)。合成一份的话,横滑到下一段时上一段的勾选还挂在屏幕上,
   * 而「全选 / 加入待播」按的是**当前显示的那一列** ⇒ 勾着收藏的 8 条滑到下载,一句"已加入 8 集"
   * 报的是别的列的数。各段一份,切段就是各看各的,不需要"切段清空"这一步。
   *
   * ⚠️ **只走整体替换**(`this.pickedFav = new Set(...)`),不许 `add/delete`:
   * ArkUI V1 对 @State 上的 Set 方法调用是否触发重渲没有可靠口径,赋值一定有。
   */
  @State pickedFav: Set<string> = new Set();
  @State pickedDl: Set<string> = new Set();
  @State pickedHist: Set<string> = new Set();

  /**
   * 六段各自的滚动控制器(双击回顶用,见 [onScrollTopToken])。
   *
   * 订阅段**两个** —— 行 / 宫格是两套容器,只有当前挂上的那个能滚;另一个 `scrollEdge`
   * 是空操作(它没绑到任何 Scrollable 上),不会有副作用。其余五段各一个(待播段那一份
   * 在 `QueueBody` 内部,由它自己的 token 通道管)。
   */
  @State menuWidth: number = 380;
  private menuScroller: Scroller = new Scroller();
  private subsGridScroller: Scroller = new Scroller();
  private subsListScroller: Scroller = new Scroller();
  private favScroller: Scroller = new Scroller();
  private dlScroller: Scroller = new Scroller();
  private historyScroller: Scroller = new Scroller();
  private notesScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    // 华为应用商店档:音阁里没有电台入口;历史深链送进来的 radio 段一律回菜单。
    // 哔哩哔哩默认关闭,只有设置 → 功能开关里手动勾选后才有入口。
    const invalid = this.initialSection === 'radio' ||
      (this.initialSection === LIB_SEC_BILIBILI && !this.settings.bilibiliEnabled);
    this.section = invalid ? '' : this.initialSection;
  }

  /// 音阁菜单(与 Android `LibraryScreen` 同序):订阅 / 收藏 / 下载 / 待播 /
  /// 历史 / 批注 / 哔哩哔哩 / 音乐,一行一个功能并带图标。
  /// 华为应用商店档没有电台(连入口一起删掉,不受任何设置开关影响);
  /// 哔哩哔哩入口受功能开关控制,默认不显示。
  private menuItems(): LibMenuItem[] {
    const items: LibMenuItem[] = [
      { id: LIB_SEC_SUBS, label: L.s('lib_subscriptions'), icon: Sym.subscribe },
      { id: LIB_SEC_FAV, label: L.s('lib_favorites'), icon: Sym.favoriteOff },
      { id: LIB_SEC_DL, label: L.s('lib_downloads'), icon: Sym.download },
      { id: LIB_SEC_QUEUE, label: L.s('lib_queue'), icon: Sym.queue },
      { id: LIB_SEC_HISTORY, label: L.s('lib_history'), icon: Sym.historyClock },
      { id: LIB_SEC_NOTES, label: L.s('lib_notes'), icon: Sym.note }
    ];
    if (this.settings.bilibiliEnabled) {
      items.push({ id: LIB_SEC_BILIBILI, label: L.s('lib_bilibili'), icon: Sym.biliVideo });
    }
    if (this.navVersion >= 0 && NavStore.value.music) items.push({ id: 'music', label: L.s('lib_music'), icon: Sym.music });
    return items;
  }

  private sectionTitle(): string {
    if (this.section === LIB_SEC_SUBS) return L.s('lib_subscriptions');
    if (this.section === LIB_SEC_FAV) return L.s('lib_favorites');
    if (this.section === LIB_SEC_DL) return L.s('lib_downloads');
    if (this.section === LIB_SEC_QUEUE) return L.s('lib_queue');
    if (this.section === LIB_SEC_HISTORY) return L.s('lib_history');
    if (this.section === LIB_SEC_NOTES) return L.s('lib_notes');
    if (this.section === 'music') return L.s('lib_music');
    if (this.section === LIB_SEC_BILIBILI) return L.s('lib_bilibili');
    return '';
  }

  build() {
    // 弹确认框时要连页头一起遮住(与 Android 的 AlertDialog 同范围),所以确认框挂在
    // 整页的 Stack 上。
    Stack() {
      if (this.section.length === 0 || (this.section === 'music' && this.navVersion >= 0 && !NavStore.value.music) ||
        (this.section === LIB_SEC_BILIBILI && !this.settings.bilibiliEnabled)) {
        this.libraryMenu()
      } else if (this.section === LIB_SEC_BILIBILI) {
        // 哔哩哔哩子页的顶栏由 BilibiliPanel 自己画(普通页 / UP 主页 / 搜索页共用
        // 同一只 TopBar),不能再套通用顶栏。
        this.sectionBody()
      } else {
        this.subPage()
      }

      // 删单集下载的二次确认(见 askDeleteDownload)。null → 非 null 才新建组件,
      // 故 ConfirmDialog 里的 spec 一定拿的是最新值。
      if (this.pendingDelete !== null) {
        ConfirmDialog({
          scheme: this.scheme,
          fontScale: this.fontScale,
          spec: this.pendingDelete,
          onDismiss: () => { this.pendingDelete = null; }
        })
      }

      // 清空历史 / 待播的二次确认(理由见 barActions 里那两颗按钮的注释)
      if (this.pendingClear !== null) {
        ConfirmDialog({
          scheme: this.scheme,
          fontScale: this.fontScale,
          spec: this.pendingClear,
          onDismiss: () => { this.pendingClear = null; }
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  /// 音阁首页:页头 + 竖向图标菜单(类微信「发现」)。
  @Builder
  libraryMenu() {
    Column() {
      ScreenHeader({
        scheme: this.scheme,
        fontScale: this.fontScale,
        title: L.s('nav_library'), onReturn: this.onReturn,
        action: () => { this.headerActions() }
      })

      List({ scroller: this.menuScroller }) {
        ListItem() {
          Column({ space: 10 }) {
            if (this.menuWidth - 32 < 324 * this.fontScale) {
              Row() { this.statTile(true, () => this.durationText(), this.onOpenListenStats) }.width('100%')
              Row() { this.statTile(false, () => this.stampText(), this.onOpenFootprint) }.width('100%')
            } else {
              Row({ space: 10 }) {
                this.statTile(true, () => this.durationText(), this.onOpenListenStats)
                this.statTile(false, () => this.stampText(), this.onOpenFootprint)
              }.width('100%')
            }
          }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
        }
        ForEach(this.menuItems(), (it: LibMenuItem) => {
          ListItem() {
            Column() {
              if (it.id === LIB_SEC_BILIBILI || (it.id === 'music' && !this.settings.bilibiliEnabled)) {
                Blank().height(16)
              } else if (it.id !== LIB_SEC_SUBS) {
                Divider().strokeWidth(0.5).color(withAlpha(this.scheme.outline, 0.4))
                  .padding({ left: 68, right: 16 })
              }
              this.menuRow(it)
            }.width('100%')
          }
        }, (it: LibMenuItem) => it.id + ':' + it.label)
      }
      .onAreaChange((_old: Area, area: Area) => { this.menuWidth = Number(area.width); })
      .scrollBar(BarState.Off)
      .contentEndOffset(this.bottomPad + 8)
      .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }

  private durationText(): string {
    let total = 0;
    for (let i = 0; i < this.listenStats.stats.length; i++) total += listenedMsOf(this.listenStats.stats[i]);
    return total > 0 ? formatListenDuration(Math.floor(total / 1000)) : L.s('library_no_listening');
  }

  private stampText(): string {
    const n = this.stamps.stamps.length;
    return n > 0 ? L.f(n === 1 ? 'library_stamps_one' : 'library_stamps_other', n) : L.s('library_no_stamps');
  }

  private statInk(water: boolean): string {
    return water ? (this.scheme.isDark ? '#96D8C6' : '#2B7265') : (this.scheme.isDark ? '#E5BF8E' : '#805939');
  }

  private statLabel(water: boolean): string {
    return L.s(water ? 'listen_stats_title' : 'footprint_title');
  }

  @Builder
  statTile(water: boolean, value: () => string, open: () => void) {
    Stack({ alignContent: Alignment.Bottom }) {
      LibraryLandscape({ water: water, dark: this.scheme.isDark })
      Column({ space: 7 }) {
        Row() {
          Text(this.statLabel(water)).fontSize(15 * this.fontScale).fontWeight(FontWeight.Medium)
            .fontColor(this.statInk(water)).layoutWeight(1)
          Glyph({ symbol: Sym.chevronRight, dim: 16, color: this.statInk(water) })
        }.width('100%')
        Text() {
          ForEach(value().split(/([0-9]+)/), (part: string) => {
            Span(part).fontSize((/^[0-9]+$/.test(part) ? 25 : 14) * this.fontScale)
              .fontWeight(FontWeight.Medium).fontColor(this.scheme.onSurface)
          }, (part: string, index: number) => index.toString() + part)
        }.lineHeight(30 * this.fontScale)
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 13, left: 12, right: 12, bottom: 44 })
    }.layoutWeight(1).borderRadius(17).clip(true)
      .backgroundColor(water ? (this.scheme.isDark ? '#1D3936' : '#E1EEE6') :
        (this.scheme.isDark ? '#39352B' : '#F5EBDA'))
      .accessibilityGroup(true).accessibilityText(this.statLabel(water) + ' ' + value()).onClick(open)
  }

  private menuCount(id: string): number {
    if (id === LIB_SEC_QUEUE) return this.player.userQueue.length;
    if (id === LIB_SEC_DL) return this.downloads.downloads.length;
    if (id === LIB_SEC_NOTES) return this.notes.notes.length;
    return 0;
  }

  @Builder
  menuRow(it: LibMenuItem) {
    Row() {
      Row() {
        Glyph({ symbol: it.icon, dim: 20, color: this.scheme.primary })
      }
      .width(38)
      .height(38)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(withAlpha(this.scheme.primary, 0.12))
      .borderRadius(10)

      Text(it.label)
        .fontSize(TypeScale.body * this.fontScale)
        .fontColor(this.scheme.onBackground)
        .margin({ left: 14 })
        .layoutWeight(1)
      if (this.menuCount(it.id) > 0) {
        Text(this.menuCount(it.id).toString()).fontColor(this.scheme.onSurfaceVariant)
          .fontSize(14 * this.fontScale).margin({ left: 12 })
      }
      Glyph({ symbol: Sym.chevronRight, dim: 16, color: withAlpha(this.scheme.onSurfaceVariant, 0.7) })
        .margin({ left: 8 })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 13, bottom: 13 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => this.onOpenSection(it.id))
  }

  /// 二级页:返回顶栏(带本段动作)+ 本段内容。
  @Builder
  subPage() {
    Column() {
      TopBar({
        scheme: this.scheme,
        fontScale: this.fontScale,
        title: this.sectionTitle(), rootSettings: this.root,
        onBack: () => this.onBack(),
        action: () => { this.barActions() }
      })

      this.sectionBody()
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  sectionBody() {
    if (this.section === LIB_SEC_SUBS) {
      this.subscriptionsSection()
    } else if (this.section === 'music') {
      MusicLibrary({ fontScale: this.fontScale, online: this.settings.audiusEnabled, player: this.player, scheme: this.scheme,
        bottomPad: this.bottomPad, onOpenChart: this.onOpenChart, scrollTopToken: this.scrollTopToken })
    } else if (this.section === LIB_SEC_FAV) {
      this.favoritesSection()
    } else if (this.section === LIB_SEC_DL) {
      this.downloadsSection()
    } else if (this.section === LIB_SEC_QUEUE) {
      this.queueSection()
    } else if (this.section === LIB_SEC_HISTORY) {
      this.historySection()
    } else if (this.section === LIB_SEC_NOTES) {
      this.notesSection()
    } else if (this.section === LIB_SEC_BILIBILI) {
      this.bilibiliSection()
    }
  }

  /**
   * 分段条右端的动作位(由 `ChipsRow.endAction` 摆位,自己不定位)。
   *
   * ⚠️ **不要再给它们加背景**:底就是那条玻璃。原先各带一块 `backgroundEffect`,
   * 玻璃条上再糊一颗玻璃,装机判为「太丑」。
   * `padding` 在 `onClick` **之前** ⇒ 内边距算进命中框,点字的边缘也触发得了一旁。
   * 左右都留 16:左边是与正在横滚的 chips 之间的缝,右边让文字不贴着条的圆顶。
   * 规则与 Android 同:**这一段没内容就不摆动作**(空列表上的"清空 / 排列"点了什么都
   * 不会发生,是个假按钮)。**唯一的例外是播放模式那颗** —— 它改的是这一列的模式设置,
   * 列空着照样能设,下次有内容时起播就按它走。
   * **两端同值**:Android 侧那颗 `TextButton` 的 `contentPadding` 是 start 16 / end 8,
   * 外加 `endAction` 容器自己的 8dp end 内边距 ⇒ 文字离条右缘同样是 16。
   */
  @Builder
  barActions() {
    // ⚠️ **不看订阅数**:Android 侧同一颗按钮的条件只有 `section == "subs"`,没有"非空才显示"。
    // 排列方式是全局设置,空列表时切了下次进来看得到,没有任何理由藏起来。
    if (this.section === LIB_SEC_SUBS) {
      // 与 Android 一致:图标按钮,且**图标表示切换后的目标布局**(当前是宫格就显示"列表")
      Glyph({
        symbol: this.settings.subsGrid ? Sym.list : Sym.grid,
        dim: 20, color: this.scheme.onSurfaceVariant
      })
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .accessibilityText(L.s('subs_layout_toggle'))
        .onClick(() => { this.settings.setSubsGrid(!this.settings.subsGrid); })
    }
    if (this.section === LIB_SEC_QUEUE && this.player.userQueue.length > 0) {
      // 待播段的动作只有「清空」,**没有播放模式那颗**:这一列就是 `player.userQueue` 本体,
      // 起播走 `playFromQueue`,模式(顺序 / 单曲循环 / 随机)在播放器身上那一层已经生效。
      // 给它挂一颗,它改的是"另一列的设置"而那一列就是它自己 —— 只是多一个能设错的地方。
      // 独立队列页(`QueuePage`)标题栏里那颗是同一个动作,两处同源,不会各清各的。
      //
      // 两颗「清空」都**不直接动手**:一刀切且没有找回办法,与设置页里「清空播放历史」
      // 同待遇(那边一直是先确认再清)。两端同口径,Android 侧见 `LibraryScreen.kt` 的 pendingClear。
      Text(L.s('action_clear'))
        .fontSize(TypeScale.labelLarge * this.fontScale)
        .fontColor(this.scheme.primary)
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .onClick(() => {
          this.pendingClear = new ConfirmSpec(L.s('queue_title'), L.s('confirm_clear_queue'),
            L.s('action_clear_confirm'), () => this.player.clearQueue());
        })
    }
    if (this.section === LIB_SEC_HISTORY && this.history.history.length > 0) {
      Text(L.s('action_clear'))
        // 字号取 labelLarge 与 Android 那颗 TextButton 同档(原先是 caption,比另一端小一号)
        .fontSize(TypeScale.labelLarge * this.fontScale)
        .fontColor(this.scheme.primary)
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .onClick(() => {
          this.pendingClear = new ConfirmSpec(L.s('set_clear_history'), L.s('confirm_clear_history'),
            L.s('action_clear_confirm'), () => this.history.clear());
        })
    }
    /**
     * 两段单集列表(收藏 / 下载):一颗**本列的播放模式按钮**。
     * 三态图标与点击口径收在 `Components.PlayModeButton`
     * (频道主页「全 N 集」那一行右端与顶层「追更」页用的是同一颗)。
     * 两段**各有一份**模式,所以这里传的是**这一段自己的** tag ⇒ 两段看到两个值。
     *
     * 原先这里有三段(最新 / 收藏 / 下载):「最新」那段 2026-10-08 提升成顶层页,
     * 它的模式按钮跟着搬到 `FeedPage` 的标题栏右端,功能没有因为搬家丢掉。
     */
    if (this.section === LIB_SEC_FAV) {
      PlayModeButton({ scheme: this.scheme, player: this.player, tag: TAG_FAV })
    }
    if (this.section === LIB_SEC_DL) {
      PlayModeButton({ scheme: this.scheme, player: this.player, tag: TAG_DL })
    }
    /**
     * 第 6 段(批注)**刻意没有动作**,不是漏做:
     *  · 不放播放模式那颗 —— 批注是跨集的时间线,点一行只把**那一集**放进队列
     *    (`playAt`),没有"这一列接下来播什么"可言,模式按钮在这里没有作用对象;
     *  · 不放「清空」—— 那是用户自己写的字,批量删除一刀切下去没有任何找回办法。
     *    `NoteStore` 也刻意没有 `clear()`(与 HistoryStore 有 clear 相对)。
     * 装机时别把它当成缺的一项补回来。
     */
  }

  /// 与 Android `LibraryScreen.kt` 一致:只有「收听时长」「设置」两个图标按钮。
  /// 「听觉足迹」在 Android 是设置页里的一条(`SettingsScreen.kt` 的 set_footprint),
  /// 不在页头 —— 鸿蒙原先在这儿放了个「印」字按钮,是自创的,已移入设置页对齐。
  @Builder
  headerActions() {
    Row({ space: 18 }) {
      Glyph({ symbol: Sym.settings, dim: 22, color: this.scheme.onSurfaceVariant })
        .width(44).height(44).accessibilityText(L.s('nav_settings'))
        .onClick(() => this.onOpenSettings())
    }
  }

  // ── 订阅 ──
  @Builder
  subscriptionsSection() {
    Column() {
      if (this.subscriptions.subscriptions.length === 0) {
        EmptyHint({ scheme: this.scheme, fontScale: this.fontScale, text: L.s('empty_subscriptions') })
      } else if (this.settings.subsGrid) {
        // **三列**,与 Android 一致。原先写死 `1fr 1fr` 两列 —— 不是密度所致,是硬编码:
        // Android 用的是 `GridCells.Adaptive(minSize = 104.dp)`,在手机上自适应出三列。
        // 两列的封面大得没有必要,一屏只放六个,反而不如列表好用。
        //
        // 另外原先是 `Scroll { Grid }` 外加一句
        // `height(ceil(n / 2) * 230 + 20)` 手算总高 —— Grid 本身就可滚动,套 Scroll 才需要
        // 给死高度,而那个 230 是按两列卡高估的常数:改列数、改字号、改字号倍率都会让它算错
        // (算小了滚不到底,算大了底部拖出一片空白)。直接用 Grid 自己滚,这笔账就不用算。
        Grid(this.subsGridScroller) {
          ForEach(this.subscriptions.subscriptions, (p: Podcast) => {
            GridItem() {
              PodcastGridItem({
                scheme: this.scheme, fontScale: this.fontScale, podcast: p,
                onTap: () => this.onOpenPodcast(p)
              })
            }
          }, (p: Podcast) => p.feedUrl)
          // 尾部占位**一整行**:给玻璃栏底下留滚动余量(宫格用不了 List 的 contentEndOffset)。
          // 同理,只占一格时它和最后一行封面挤在同一行,那一行的行高被撑成 bottomPad,
          // 末行下方拖出一大块空白。
          if (this.bottomPad > 0) {
            ForEach(subsGridSpacers(), (_p: number, i: number) => {
              GridItem() {
                Row().width('100%').height(this.bottomPad)
              }
            }, (_p: number, i: number) => `tail${i}`)
          }
        }
        .columnsTemplate(subsGridTemplate())
        .columnsGap(Metrics.gridSpacing)
        .rowsGap(Metrics.gridSpacing + 4)
        // **top 必须给** —— 原先只写了 left/right/bottom,于是第一行封面紧贴上方的分段 chips。
        // 列表分支之所以没暴露这个问题,是因为它靠每个 PodcastListItem 自带的 `top: 10` 撑开;
        // 宫格里没有那层内边距,不给就是零。10 + chips 行自身下方约 7 的余量 ≈ Android 实测的 16.5dp。
        .padding({ left: Metrics.pagePadding, right: Metrics.pagePadding, top: 10, bottom: 20 })
        // Grid 没有 contentEndOffset(List 专属 API):滚动余量靠上面的尾部占位 GridItem
        .scrollBar(BarState.Off)
        .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
        .width('100%').height('100%')
      } else {
        List({ scroller: this.subsListScroller }) {
          ForEach(this.subscriptions.subscriptions, (p: Podcast) => {
            ListItem() {
              PodcastListItem({
                scheme: this.scheme, fontScale: this.fontScale, podcast: p,
                onTap: () => this.onOpenPodcast(p)
              })
            }
          }, (p: Podcast) => p.feedUrl)
        }
        .scrollBar(BarState.Off)
        .contentEndOffset(this.bottomPad)
        .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
        .width('100%').height('100%')
      }
    }
    .width('100%').height('100%')
  }

  // ── 待播(手动排的接下来播放列表)──
  @Builder
  queueSection() {
    // 与独立队列页共用 `QueuePage.QueueBody`,所以这里只补三件事:
    // 顶出一行给悬浮分段条让位(chipReserve),底部让出玻璃 tab 栏的空间(bottomPad),
    // 封面那颗跳转把这一页自己的动作闭包递下去(与另外几段同一个走法)。
    Column() {
      QueueBody({
        scheme: this.scheme, fontScale: this.fontScale, player: this.player,
        bottomPad: this.bottomPad, chipReserve: false,
        showChannelJump: true, onOpenChannel: this.onOpenChannel,
        // 待播段的回顶由 `QueueBody` 自己做(它持有那一列自己的 Scroller),
        // 所以 `onScrollTopToken` 里 SEG_QUEUE 那一支只留了注释、不重复滚。
        scrollTopToken: this.scrollTopToken
      })
    }
    .width('100%').height('100%')
  }

  // ── 收藏 ──
  @Builder
  favoritesSection() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        if (this.favorites.favorites.length === 0) {
          EmptyHint({ scheme: this.scheme, fontScale: this.fontScale, text: L.s('empty_favorites') })
        } else {
          List({ scroller: this.favScroller }) {
            ForEach(this.favorites.favorites, (e: Episode) => {
              ListItem() {
                EpisodeListItem({
                  scheme: this.scheme, fontScale: this.fontScale, episode: e,
                  showPodcastTitle: true,
                  isCurrent: this.player.current !== null && this.player.current.id === e.id,
                  isPlaying: this.player.isPlaying,
                  played: this.history.isPlayed(e.id),
                  onPlay: () => this.onPlayEpisode(e, this.favorites.favorites, TAG_FAV),
                  showFavorite: true,
                  isFavorite: this.favorites.isFavorite(e.id),
                  onToggleFavorite: () => { this.favorites.toggle(e); },
                  onPlayNext: () => { this.player.playNext(e); },
                  onEnqueue: () => { this.player.enqueue(e); },
                  showChannelJump: true, onOpenChannel: this.onOpenChannel,
                  showBatch: true,
                  onEnterSelection: () => { this.pickedFav = new Set<string>([e.id]); },
                  selectionMode: this.pickedFav.size > 0,
                  selected: this.pickedFav.has(e.id),
                  onToggleSelect: () => { this.pickedFav = this.toggleInto(this.pickedFav, e.id); }
                })
              }
              // key 带勾选位:ForEach 在 key 不变时复用行不重建,勾选态就刷不出来(H113)。
            }, (e: Episode) => `${e.id}|${this.pickedFav.has(e.id) ? 1 : 0}`)
          }
          .scrollBar(BarState.Off)
          .contentEndOffset(this.endOffset(this.pickedFav))
          .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
          .width('100%').height('100%')
        }
      }
      .width('100%').height('100%')

      if (this.pickedFav.size > 0) {
        EpisodeBatchBar({
          scheme: this.scheme, fontScale: this.fontScale,
          picked: this.pickedFav.size, total: this.favorites.favorites.length,
          onSelectAll: () => { this.pickedFav = this.setOfAll(this.favorites.favorites); },
          onEnqueue: () => {
            batchEnqueueAndToast(this.getUIContext(), this.favorites.favorites, this.pickedFav);
            this.pickedFav = new Set<string>();
          },
          onExit: () => { this.pickedFav = new Set<string>(); }
        })
          .margin({ bottom: this.bottomPad + BATCH_BAR_GAP })
      }
    }
    .width('100%').height('100%')
  }

  // ── 下载 ──
  @Builder
  downloadsSection() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        if (this.downloads.downloads.length === 0) {
          EmptyHint({ scheme: this.scheme, fontScale: this.fontScale, text: L.s('empty_downloads') })
        } else {
          List({ scroller: this.dlScroller }) {
            ForEach(this.downloads.downloads, (d: DownloadRow) => {
              ListItem() {
                EpisodeListItem({
                  scheme: this.scheme, fontScale: this.fontScale, episode: d.episode,
                  showPodcastTitle: true,
                  isCurrent: this.player.current !== null && this.player.current.id === d.episode.id,
                  isPlaying: this.player.isPlaying,
                  played: this.history.isPlayed(d.episode.id),
                  downloadState: 2,
                  onPlay: () => this.onPlayEpisode(d.episode, this.downloadEpisodes(), TAG_DL),
                  onDeleteDownload: () => { this.askDeleteDownload(d.episode); },
                  onPlayNext: () => { this.player.playNext(d.episode); },
                  onEnqueue: () => { this.player.enqueue(d.episode); },
                  showChannelJump: true, onOpenChannel: this.onOpenChannel,
                  showBatch: true,
                  onEnterSelection: () => { this.pickedDl = new Set<string>([d.episode.id]); },
                  selectionMode: this.pickedDl.size > 0,
                  selected: this.pickedDl.has(d.episode.id),
                  onToggleSelect: () => { this.pickedDl = this.toggleInto(this.pickedDl, d.episode.id); }
                })
              }
            }, (d: DownloadRow) => `${d.episode.id}|${this.pickedDl.has(d.episode.id) ? 1 : 0}`)
          }
          .scrollBar(BarState.Off)
          .contentEndOffset(this.endOffset(this.pickedDl))
          .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
          .width('100%').height('100%')
        }
      }
      .width('100%').height('100%')

      if (this.pickedDl.size > 0) {
        EpisodeBatchBar({
          scheme: this.scheme, fontScale: this.fontScale,
          picked: this.pickedDl.size, total: this.downloads.downloads.length,
          onSelectAll: () => { this.pickedDl = this.setOfAll(this.downloadEpisodes()); },
          onEnqueue: () => {
            batchEnqueueAndToast(this.getUIContext(), this.downloadEpisodes(), this.pickedDl);
            this.pickedDl = new Set<string>();
          },
          onExit: () => { this.pickedDl = new Set<string>(); }
        })
          .margin({ bottom: this.bottomPad + BATCH_BAR_GAP })
      }
    }
    .width('100%').height('100%')
  }

  /// 多选:勾选 / 取消一条。**返回新集合**,调用方整体赋值(理由见 `pickedFav` 的注释)。
  private toggleInto(cur: Set<string>, id: string): Set<string> {
    const next = new Set<string>(cur);
    if (next.has(id)) next.delete(id); else next.add(id);
    return next;
  }

  /// 多选:「全选」这一列。传入的必须是**屏幕上显示的那一份**,否则会把没显示的也勾进去。
  private setOfAll(list: Episode[]): Set<string> {
    const next = new Set<string>();
    list.forEach((e: Episode) => next.add(e.id));
    return next;
  }

  /**
   * 双击底部「音阁」→ 把**当前这一段**的列表滚回顶部。
   *
   * 只滚当前段:另外五段的列表此刻多半不在视口里(Swiper 只留相邻一页),对它们下发滚动
   * 既看不出来、又可能在切过去时留下一个半路的位置。判据用 `seg` 而不是 `chipSel` ——
   * `chipSel` 只在拖动时跟着手指走,落位之前那一页还没真正显示。
   *
   * 订阅段按当前布局选 scroller:行 / 宫格两套容器同时存在,只有挂上的那个能动。
   */
  onScrollTopToken(): void {
    if (this.section.length === 0) {
      this.menuScroller.scrollEdge(Edge.Top);
    } else if (this.section === LIB_SEC_SUBS) {
      if (this.settings.subsGrid) this.subsGridScroller.scrollEdge(Edge.Top);
      else this.subsListScroller.scrollEdge(Edge.Top);
    } else if (this.section === LIB_SEC_FAV) {
      this.favScroller.scrollEdge(Edge.Top);
    } else if (this.section === LIB_SEC_DL) {
      this.dlScroller.scrollEdge(Edge.Top);
    } else if (this.section === LIB_SEC_HISTORY) {
      this.historyScroller.scrollEdge(Edge.Top);
    } else if (this.section === LIB_SEC_NOTES) {
      this.notesScroller.scrollEdge(Edge.Top);
    }
    // LIB_SEC_QUEUE 不在这里:待播段是 `QueueBody`,它自己按同一个 token 滚(见 queueSection)
  }

  /// 选择模式下各列表要多让出的高度(浮条自己 + 它与底部栏的缝),理由见 `BATCH_AVOID`。
  private endOffset(picked: Set<string>): number {
    return this.bottomPad + (picked.size > 0 ? BATCH_AVOID : 0);
  }

  private downloadEpisodes(): Episode[] {
    return this.downloads.downloads.map((d: DownloadRow) => d.episode);
  }

  /**
   * 删掉一集已下载的单集之前先确认。
   *
   * 这一删是**不可逆**的:文件是用户花流量、有时还要等一会儿才拿到的,删了只能重下,
   * 而 app 里没有撤销。原先点一下图标当场就删了(装机反馈「删除下载前没有确认提示」)。
   * Android 侧「音阁 · 下载」早有这个确认框(`LibraryScreen.kt` 的 pendingDelete),
   * `docs/FEATURES.md` 也一直写着「删除有二次确认 · 两端一致」—— 鸿蒙这边是漏的那一端。
   * 文案与 Android 同源:`download_delete_title` / `download_delete_message(集名)`。
   */
  private askDeleteDownload(ep: Episode): void {
    this.pendingDelete = new ConfirmSpec(
      L.s('download_delete_title'),
      L.f('download_delete_message', ep.title),
      L.s('action_delete'),
      () => { this.downloadManager.delete(ep.id); }
    );
  }

  // ── 历史 ──
  @Builder
  historySection() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        if (this.history.history.length === 0) {
          EmptyHint({ scheme: this.scheme, fontScale: this.fontScale, text: L.s('empty_history') })
        } else {
          List({ scroller: this.historyScroller }) {
            ForEach(this.history.history, (h: HistoryRow) => {
              ListItem() {
                EpisodeListItem({
                  scheme: this.scheme, fontScale: this.fontScale, episode: h.episode,
                  showPodcastTitle: true,
                  isCurrent: this.player.current !== null && this.player.current.id === h.episode.id,
                  isPlaying: this.player.isPlaying,
                  played: h.played,
                  onPlay: () => this.onPlayEpisode(h.episode, this.historyEpisodes(), ''),
                  /**
                   * 历史页这一颗**只承担撤销**:已经标成播完的那些条才给菜单项,而且只往回改。
                   * 正向的「标记为已播完」2026-10-17 起在两端所有单集列表里都不再提供
                   * (口径见 Components.ets 的 showPlayedToggle)。
                   * 为什么这一颗不能一起摘:发现页「继续收听」卡上的「标记已播完」就是把这里的
                   * `played` 置真,而那一横条的数据源正是这份历史列表(未播完 + 进度在 10s~95%);
                   * 不在这儿给回程,那个动作就成了不可撤销的(app 里没有别的撤销机制,
                   * 唯一复原办法是重新播一次 —— `record()` 会把 played 复位)。
                   * 进度本身不受影响:撤销后它带着原来的位置重新回到横条。
                   */
                  // 门用 `h.played`:ForEach 的键值里带了这一位(见下面注释),所以这一位一变
                  // 整行就重建,不存在用旧快照决定"给不给这一项"的问题。
                  showPlayedToggle: h.played,
                  // 方向固定为"改回未播完",所以不再需要回 store 问当前值
                  // (此前这里读 `isPlayed` 是为了绕开闭包快照过期,现在双向切换已经不存在)。
                  onTogglePlayed: () => { this.history.markPlayed(h.episode.id, false); },
                  onPlayNext: () => { this.player.playNext(h.episode); },
                  onEnqueue: () => { this.player.enqueue(h.episode); },
                  showChannelJump: true, onOpenChannel: this.onOpenChannel,
                  showBatch: true,
                  onEnterSelection: () => { this.pickedHist = new Set<string>([h.episode.id]); },
                  selectionMode: this.pickedHist.size > 0,
                  selected: this.pickedHist.has(h.episode.id),
                  onToggleSelect: () => { this.pickedHist = this.toggleInto(this.pickedHist, h.episode.id); }
                })
              }
            }, (h: HistoryRow) => `${h.episode.id}|${h.played ? 1 : 0}|${this.pickedHist.has(h.episode.id) ? 1 : 0}`)
            /**
             * 键值里必须带 `played`,否则长按菜单点「标记已播完」之后**这一行原地不动**:
             * store 那边数组整个换了新的(每项都是新建对象),`@ObjectLink` 也确实通知了本页,
             * 但 ForEach 按**键值**决定要不要重跑 itemGenerator —— 键没变就不重跑,
             * 于是从迭代项身上取的那些参数(`h.played`、`h.episode`)一律停在创建那一刻。
             *
             * ⚠️ 同一行里 `isPlaying` 却是会变的,别被这个误导成"个别字段坏了":
             * 它读的是**另一个** @Observed 对象(`this.player`),走的是属性级订阅那条路,
             * 不经过 ForEach 的键值判断。规律是「**从被迭代的那个数组里取的字段,
             * 改了不会就地刷新;从别的被观察对象取的会**」。真机两侧都量过,见 H154。
             *
             * 代价只有"点一下标记,这一行重建一次",而重建正是我们要的效果。
             * 不改成"从 store 读 `played`"来绕:那个值仍然来自同一个数组,同样不刷新,
             * 还额外给每一行加一次整表扫描(≤100 行 × O(n),渲染路径上不做解析——硬规矩 6)。
             *
             * 键值里**还带勾选位**,是同一条规律的第二次应用:`selected` 是这一行从
             * `this.pickedHist` 取出来的渲染值,勾一下若不换键,封面就一直是旧的那一格
             * (收藏/下载两段同理,见那两处)。
             */
          }
          .scrollBar(BarState.Off)
          .contentEndOffset(this.endOffset(this.pickedHist))
          .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
          .width('100%').height('100%')
        }
      }
      .width('100%').height('100%')

      if (this.pickedHist.size > 0) {
        EpisodeBatchBar({
          scheme: this.scheme, fontScale: this.fontScale,
          picked: this.pickedHist.size, total: this.history.history.length,
          onSelectAll: () => { this.pickedHist = this.setOfAll(this.historyEpisodes()); },
          onEnqueue: () => {
            batchEnqueueAndToast(this.getUIContext(), this.historyEpisodes(), this.pickedHist);
            this.pickedHist = new Set<string>();
          },
          onExit: () => { this.pickedHist = new Set<string>(); }
        })
          .margin({ bottom: this.bottomPad + BATCH_BAR_GAP })
      }
    }
    .width('100%').height('100%')
  }

  private historyEpisodes(): Episode[] {
    return this.history.history.map((h: HistoryRow) => h.episode);
  }

  // ── 批注 ──
  /**
   * 全局批注时间线:所有集的批注按**书写时间**倒排,新写的置顶。
   *
   * 为什么不是按单集分组、也不是按 `positionMs` 排:这个列表要回答的是
   * "我都在哪些时刻停下来写过话",那正是书写时刻的顺序;分组会把刚写的那条埋进某一集里。
   */
  @Builder
  bilibiliSection() {
    Column() {
      // 子页的 TopBar 已给了标题与右上角的登录 / 退出,面板内嵌时不再重复画那行标题。
      BilibiliPanel({
        scheme: this.scheme,
        fontScale: this.fontScale,
        embedded: true, rootSettings: this.root, backHandler: this.biliBack,
        // 与音阁其它分段同一份让位量:末几行不被悬浮迷你播放条盖住。
        bottomPad: this.bottomPad,
        onBack: () => this.onBack()
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  notesSection() {
    Column() {
      if (this.notes.notes.length === 0) {
        EmptyHint({ scheme: this.scheme, fontScale: this.fontScale, text: L.f('note_empty', L.s('action_note')) })
      } else {
        List({ scroller: this.notesScroller }) {
          ListItem() {
            NoteReplayEntry({ player: this.player, notes: this.notes, settings: this.settings, scheme: this.scheme })
          }
          ForEach(this.notes.notes, (n: EpisodeNote) => {
            ListItem() {
              this.noteRowItem(n)
            }
          }, (n: EpisodeNote) => n.noteId)
        }
        .scrollBar(BarState.Off)
        .contentEndOffset(this.bottomPad)
        .onDidScroll((dy: number, st: ScrollState): void => this.onScrollDy(dy, st))
        .width('100%').height('100%')
      }
    }
    .width('100%').height('100%')
  }

  /**
   * 一行批注:封面(叠播放态)+ 自己写的那句话 + 那一秒的徽标 + 所属单集名 + 行末删除。
   *
   * 字号取本端的 `TypeScale.body`(14vp)而不是数值上的 16 —— 与其余各段的**主行**同档
   * (见 `EpisodeListItem` 那条"正文号对齐 Android bodyLarge"的注释:1vp ≈ 1.18 标准 dp,
   * 14vp 占屏与 16sp 相等)。照数值抄会让这一段的行比另五段大一圈。
   */
  @Builder
  noteRowItem(n: EpisodeNote) {
    Row({ space: 12 }) {
      Stack() {
        Artwork({ scheme: this.scheme, url: n.episode.artworkUrl, dim: 52, corner: 10 })
        Row()
          .width(52).height(52)
          .borderRadius(10)
          .backgroundColor(withAlpha('#000000', this.isNoteCurrent(n) ? 0.42 : 0.28))
        Glyph({
          symbol: this.isNoteCurrent(n) && this.player.isPlaying ? Sym.pauseFill : Sym.playFill,
          dim: 24, color: Color.White
        })
          .accessibilityText(this.isNoteCurrent(n) && this.player.isPlaying
            ? L.s('a11y_pause') : L.s('a11y_play'))
      }
      .width(52).height(52)

      Column({ space: 4 }) {
        Text(n.text)
          .fontSize(TypeScale.body * this.fontScale)
          .letterSpacing(Tracking.body)
          .lineHeight(TypeScale.body * this.fontScale * LineHeight.body)
          .fontColor(this.scheme.onBackground)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Row({ space: 8 }) {
          // 那一秒:primary 低饱和底 + primary 字,与时间徽标在 Android 同一形态。
          // 它是这一行的**语义核心**(功能就叫"写下这一秒"),所以不能用灰字。
          Text(formatTime(n.positionMs))
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.primary)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .backgroundColor(withAlpha(this.scheme.primary, 0.12))
            .borderRadius(6)
          Text(n.episode.title)
            .fontSize(TypeScale.caption * this.fontScale)
            .fontColor(this.scheme.onSurfaceVariant)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      // 行末删除。图标名取自 SDK 系统资源表(见 Widgets.Sym.noteDelete),
      // 命中区外扩到 36 见方、并截断冒泡 —— 否则这点触摸会被"点行播放"吃掉。
      Glyph({ symbol: Sym.noteDelete, dim: 20, color: this.scheme.onSurfaceVariant })
        .accessibilityText(L.s('a11y_note_delete'))
        .responseRegion({ x: -8, y: -8, width: 36, height: 36 })
        .onTouch((event: TouchEvent) => event.stopPropagation())
        .onClick(() => { this.askDeleteNote(n); })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .alignItems(VerticalAlign.Top)
    .onClick(() => this.onPlayNote(n))
  }

  private isNoteCurrent(n: EpisodeNote): boolean {
    return this.player.current !== null && this.player.current.id === n.episode.id;
  }

  /**
   * 删一条批注前先确认,**并把被删的那句话写进正文**。
   *
   * 与「删除下载」同一口径(那边装机反馈过"没有确认提示")。这里更进一步:
   * 批注是用户自己写的字,删掉没有任何东西能补回来,而列表里同时躺着好几条形似的短句 ——
   * 只问"确定删除这条批注吗"不够,框里必须看得见要消失的是哪句话。
   */
  private askDeleteNote(n: EpisodeNote): void {
    this.pendingDelete = new ConfirmSpec(
      L.s('note_delete_title'),
      L.f('note_delete_message', n.text),
      L.s('action_delete'),
      () => { this.notes.remove(n.noteId); }
    );
  }
}

/// 音阁 · 订阅宫格的列数。
///
/// **它同时决定了占位项的个数** —— ArkUI 的 `GridItem` 没有 span(Compose 有
/// `GridItemSpan(maxLineSpan)`),一个占位项只吃掉**一格**。只放一格占位时,真实封面
/// 会从第二格开始排,装机实测两个后果:①首行少一张封面、整排右移一格;
/// ②首行顶在 Grid 的 `padding.top`(10vp)处,被上方 44vp 高的玻璃分段条盖掉半张封面
/// (就是用户报的「宫格第一行上半部分被盖住」——占位项在它左边那一格,并没有把它顶下去)。
/// 所以头/尾的占位必须凑满一整行:改列数就在这里改,别只改 `columnsTemplate`。
const SUBS_GRID_COLS = 3;

/// `'1fr 1fr 1fr'` —— 由 SUBS_GRID_COLS 生成,免得模板与占位个数两处各写一份。
function subsGridTemplate(): string {
  const parts: string[] = [];
  for (let i = 0; i < SUBS_GRID_COLS; i++) {
    parts.push('1fr');
  }
  return parts.join(' ');
}

/// 一整行的占位项(下标只用来当 ForEach 的 key)。
function subsGridSpacers(): number[] {
  const out: number[] = [];
  for (let i = 0; i < SUBS_GRID_COLS; i++) {
    out.push(i);
  }
  return out;
}

/// ForEach 的项类型别名(便于在 UI 里标注类型)。
interface HistoryRow {
  episode: Episode;
  played: boolean;
}

interface DownloadRow {
  episode: Episode;
  localPath: string;
}

/// 音阁菜单一行。
interface LibMenuItem {
  id: string;
  label: string;
  icon: Resource;
}
