import { pendingPreviewMs } from './SeekPreview';
import { NavigationObjects } from '../store/NavigationObjects';
import { NavStore } from '../store/NavigationLayout';
import systemDateTime from '@ohos.systemDateTime';
import { QueueContext } from './QueueContext';
import { assignPlaylists } from '../store/MusicPlaylists';
import { Audius, musicKey, isMusic } from '../net/Audius';
import { LocalMusic } from '../store/LocalMusic';
import { JsonFile } from '../store/JsonFile';
import media from '@ohos.multimedia.media';
import { L } from '../util/L';
import { GuideEpisode } from '../store/GuideEpisode';
import fs from '@ohos.file.fs';
import audio from '@ohos.multimedia.audio';
import { Episode } from '../model/Models';
import { HistoryStore } from '../store/Stores';
import { SettingsStore } from '../store/SettingsStore';
import { PlaybackStateStore } from '../store/PlaybackStateStore';
import { PlaybackClock } from './PlaybackClock';
import { BilibiliSource, ResolvedStream } from '../net/BilibiliSource';
import { WidgetUpdater } from '../widget/WidgetUpdater';
import { WidgetRuntime } from '../widget/WidgetRuntime';
import { Log } from '../util/Logger';

/// 播放请求的 User-Agent。与 Http.ets 的 UA 同一形态 —— 不少播客 CDN 会按 UA 拒绝请求。
const PLAYER_UA = 'Reverb/1.0 (HarmonyOS podcast client)';

/// 直播断流后自动重连的退避:1/2/4 秒,最多三次(见 H239 与本次「直播 completed 误判」修复)。
const LIVE_RECONNECT_DELAYS_MS: number[] = [1000, 2000, 4000];

/// 直播 seekableRange 的读数:日志文本 + 可拿来 seek 的「边缘前 3 秒」位置。
/// -1 表示拿不到 range,交给播放器自己落到直播边缘。
interface LiveRangeInfo {
  text: string;
  edgeMs: number;
}

/**
 * 列表播放模式。与 Android `PlayerController.PlayMode` **同名同序**。
 *
 * 顺序 = 播到列表末尾即停;单曲循环 = **本集播完原地再来一遍**(手动按「下一集」仍换下一首,
 * 见 `advanceQueue` 的 `auto`);随机 = 把这个列表打乱播一遍(走完表就停)。
 *
 * 持久化存的是 **ordinal**(SettingsStore 的 `play_mode` / `play_mode_map`),所以**新增项只能加在末尾** ——
 * 中间插一个位置,老用户存的数就会指向另一个模式。
 *
 * ⚠️ ordinal **1 的含义变过**:原来是「列表循环」(整列播完回到开头)。2026-09-28 换成
 * 「单曲循环」(H118),数字不动、含义换 —— 老用户存的 1 会变成单曲循环。这是**明知故犯**的取舍:
 * 加版本号会让所有人已设的模式清零,而"循环"两个字在界面上本来就既可能指列表也可能指单曲,
 * 换过去的代价是让极少数人的那一格变成另一个循环,不换的代价是永远没有单曲循环。
 */
export enum PlayMode { SEQUENTIAL, REPEAT_ONE, SHUFFLE }

/// 播放模式的英文名(只给日志用)。界面文案走 `L.s('play_mode_*')`,见 Components.PlayModeButton。
function modeName(m: PlayMode): string {
  return m === PlayMode.REPEAT_ONE ? 'REPEAT_ONE' : m === PlayMode.SHUFFLE ? 'SHUFFLE' : 'SEQUENTIAL';
}

/// 把存的 ordinal 变成模式;越界(降级安装时存了未来的值)回落顺序。
/// 比的是字面量而不是 `PlayMode.X`:落盘的是普通 number,和枚举成员直接 `===`
/// 在 ArkTS 的严格规则下不稳(同一份代码在 Android 侧走 `entries.getOrNull`)。
function modeFromOrdinal(v: number): PlayMode {
  if (v === 1) return PlayMode.REPEAT_ONE;
  if (v === 2) return PlayMode.SHUFFLE;
  return PlayMode.SEQUENTIAL;
}

/// 模式 → 落盘的 ordinal。手写映射而不是 `mode as number`:与上面 `modeFromOrdinal`
/// 成对,读侧同样是逐值比对,两侧都不依赖"枚举底层就是 number"这个隐式约定。
function modeOrdinal(mode: PlayMode): number {
  if (mode === PlayMode.REPEAT_ONE) return 1;
  if (mode === PlayMode.SHUFFLE) return 2;
  return 0;
}

/// 只有回落值的一张表(`''` = 没有列身份时走什么)。
function onlyFallback(mode: PlayMode): Map<string, PlayMode> {
  const m = new Map<string, PlayMode>();
  m.set('', mode);
  return m;
}

/**
 * 换掉 `audioUrl` 的副本。ArkTS 不支持对象展开,只能逐字段抄 ——
 * **给 `Episode` 加字段时这里漏抄会静默丢**(章节那次就是这么埋进去的:
 * 视频集换直链之后章表入口消失,而界面没有任何报错)。
 *
 * 只在通知缓存时用:缓存模块拿 `audioUrl` 去下载,而视频集身上是 `bilibili://…` 伪地址,
 * 拉不下来(见 `playEpisode` 的解析段)。
 */
function withAudioUrl(e: Episode, audioUrl: string): Episode {
  return {
    id: e.id, title: e.title, description: e.description, audioUrl: audioUrl,
    artworkUrl: e.artworkUrl, podcastTitle: e.podcastTitle, durationSec: e.durationSec,
    pubDate: e.pubDate, feedUrl: e.feedUrl,
    transcriptUrl: e.transcriptUrl, transcriptType: e.transcriptType,
    chaptersUrl: e.chaptersUrl, chaptersType: e.chaptersType
  };
}

/**
 * 复制一集并换掉时长。解析处拿到的**这一 P** 的真值要落回元数据(见 `ResolvedStream`)。
 * 不直接改 `e.durationSec`:搜索结果的 Episode 对象还被那块列表引用着,原地改会让列表
 * 与历史各说一套;换成副本,只影响这一路播放与历史里那一条。
 */
function withDuration(e: Episode, durationSec: number): Episode {
  return {
    id: e.id, title: e.title, description: e.description, audioUrl: e.audioUrl,
    artworkUrl: e.artworkUrl, podcastTitle: e.podcastTitle, durationSec: durationSec,
    pubDate: e.pubDate, feedUrl: e.feedUrl,
    transcriptUrl: e.transcriptUrl, transcriptType: e.transcriptType,
    chaptersUrl: e.chaptersUrl, chaptersType: e.chaptersType
  };
}

/**
 * 播放门面。与 Android `PlayerController.kt` / macOS `PlayerController.swift` 行为对齐:
 * 队列上下文(上/下一集)、倍速 6 档、睡眠定时 + 渐弱、淡入、进度续播、收听时长计数。
 *
 * 三处必须精确移植的要点(踩坑换来的):
 *  1. **pendingSeek 状态机**:AVPlayer 是状态机,seek 必须等 `prepared`;
 *     且保留两条护栏 —— 仅 >3s 才续播、距末尾 10s 内不续播。
 *  2. **countListening 三重门**:同一集 + 播放中 + 增量 ∈[1,3000]ms 才计入,
 *     并在换集时把基线对齐到续播起点(否则 resume 跳转会被误记成收听)。
 *  3. **失败重试 + 可见错误**(采纳 macOS 的更优设计,Android 侧只有日志)。
 */
@Observed
export class PlayerController {
  private static inst: PlayerController | null = null;
  static get(): PlayerController {
    if (PlayerController.inst === null) PlayerController.inst = new PlayerController();
    return PlayerController.inst;
  }

  // ── 对外状态(界面直接观察)──
  current: Episode | null = null;
  isPlaying: boolean = false;
  durationMs: number = 0;
  loading: boolean = false;
  buffering: boolean = false;
  speed: number = 1.0;
  /**
   * **实际交给播放器的速率**。直播恒为 1.0,不能依赖 AVPlayer 默认值 ——
   * 既给日志一个确定的读数,也给界面一个可观察的事实(H239:
   * 直播调 setPlaybackRate 会走 error 事件,这里只记 1.0、绝不调用它)。
   */
  playbackRate: number = 1.0;
  hasNext: boolean = false;
  hasPrev: boolean = false;
  userQueue: Episode[] = [];
  /**
   * 睡眠「定时中」的标志位 —— 只在设时 / 取消 / 到点这三处写,所以留在被观察对象上没问题。
   *
   * 倒计时的**数值本体**不在这里,而在 `clock.sleepRemainingMs`(每秒写一次)。
   * 曾经它就是本类的一个普通字段、由 1 秒 ticker 每秒赋值,于是开了睡眠定时之后
   * 挂着播放态的那些界面每秒整页重建一次(ArkUI V1 观察粒度是对象,不区分 private,见 H64);
   * 这是 `positionMs` 那条老账的漏网同类。
   */
  sleepTimed: boolean = false;
  sleepEndOfEpisode: boolean = false;
  playbackError: string = '';
  /// 是否在台(随机/情境电台):播完自动接下一首
  radioMode: boolean = false;

  readonly speedSteps: number[] = [0.8, 1.0, 1.25, 1.5, 1.75, 2.0];

  /**
   * 播放进度**不放在本类字段上**,而是放进这个普通对象里 —— 见 `PlaybackClock` 的注释:
   * 本类是 `@Observed`,而 ArkUI V1 的观察粒度是整个对象,`timeUpdate` 每 100ms 写一次
   * 就等于把界面整页重建 10 次/秒(H64)。
   *
   * `positionMs` 保留为 **getter**:读起来和以前一样,但 getter 不是自有属性,
   * 读它不会建立依赖、写 clock 也不会触发重建。需要连续进度的界面各自轮询。
   */
  readonly clock: PlaybackClock = new PlaybackClock();

  get positionMs(): number {
    return this.clock.positionMs;
  }

  get displayDurationMs(): number {
    if (!this.loading || this.current === null || this.current.isLive || this.durationMs > 0) return this.durationMs;
    return Math.max(0, this.current.durationSec * 1000);
  }

  get pendingDisplayMs(): number {
    if (!this.loading || this.current === null || this.current.isLive) return -1;
    return pendingPreviewMs(this.pendingSeekMs, this.displayDurationMs, this.pendingSeekExplicit);
  }

  // ── 内部 ──
  private player: media.AVPlayer | null = null;
  private readonly audioSessionManager: audio.AudioSessionManager =
    audio.getAudioManager().getSessionManager();
  /// AudioSession 的目标态与操作代次。系统接口是异步的,快速暂停/继续时必须串行收敛到最后一次意图,
  /// 不能让较早的 activate/deactivate 回来后覆盖较新的动作。
  private audioSessionDesiredActive = false;
  private audioSessionGeneration = 0;
  private audioSessionTask: Promise<void> = Promise.resolve();
  /// 用户最后一次明确的播放意图。加载阶段也必须保留暂停命令,不能只看尚未变成 true 的 isPlaying。
  private playbackDesiredPlaying = false;
  /// 明确的暂停/恢复也串行执行:pause 尚未完成时收到 resume,必须等 pause 落地后再恢复。
  private playbackActionGeneration = 0;
  private playbackActionTask: Promise<void> = Promise.resolve();
  private history: HistoryStore | null = null;
  private settings: SettingsStore | null = null;
  /// 播放态落盘(`playback_state.json`)。null = 尚未装配(AppContainer.boot 之后才有)。
  private stateStore: PlaybackStateStore | null = null;
  /// 「按 feedUrl 取这一节目的那一列」(只读本地频道缓存)。null = 尚未注入,不做上下文补全。
  private feedEpisodes: ((feedUrl: string) => Episode[]) | null = null;
  /**
   * **这一集在本会话里真的出声过**才允许把播放器位置回写进历史。
   *
   * 为什么必须有这道闸:1.0.4 起冷启动会预载上次那一集,于是「有 current」第一次
   * **先于**「播过」而存在。若还按字段判(`current !== null`),预载后任何一次
   * `saveProgress`(暂停事件、ticker)都会拿 `positionMs` 去覆盖历史进度 ——
   * 而预载那一刻它可能是 0,用户上次听到的位置就被静默抹掉了,且无从察觉(H129)。
   * 判据只能是**事件**:走到 `playing` 状态才算播过。
   */
  private playbackStarted = false;
  /// 已下载单集的本地路径提供者(闭包注入,解耦下载模块;采纳 macOS 设计)
  localFileProvider: ((e: Episode) => string | null) | null = null;
  /**
   * 「这一集是走网络起播的」通知(闭包注入,与上面同一解耦风格)。
   * 这是**播过即缓存的唯一触发点**:放在这里而不是列表/详情页,因为只有这一处代表
   * 用户真的要听这一集 —— 否则"扫一眼列表"就会拉几十 MB。
   */
  networkPlayNotice: ((e: Episode, headers: Record<string, string> | null) => void) | null = null;
  /**
   * 私有订阅源的取流头(`Authorization`),闭包注入,与 `localFileProvider` 同一解耦风格。
   * 只有与已存源同主机(或互为子域)的地址才会拿到头;其余一律 null(见 H253)。
   * 音频 / 逐字稿是同一份口径,两边各接一次。
   */
  authHeaderProvider: ((url: string) => string | null) | null = null;
  /**
   * 伪地址 → 一条现取的直链 + **这一 P** 的真时长(视频源专用,闭包注入,与上面同一解耦风格)。
   *
   * 注入的是 `PodcastRepository.bilibili.resolvePlayback` 的**同一个实例** —— 候选流缓存
   * 与探活游标在那一侧,换实例就等于每次起播都重新摸一遍 PCDN。
   * 没绑上时视频集只能报加载失败,普通播客完全不受影响。
   */
  resolvePseudoUrl: ((url: string) => Promise<ResolvedStream | null>) | null = null;
  /**
   * 「这一集播不了」的提示口(闭包注入,与上面同一解耦风格)。
   *
   * 为什么要有它:视频源解析失败时**不切 current**(见 H232),于是 `playbackError` 那条
   * 按「当前这一集」挂的提示用不上 —— 没有可见的落点就等于静默失败。壳层把它接到 toast 上。
   */
  onPlayRefused: (() => void) | null = null;
  /// 播放状态变化回调(供 AVSession 同步)
  onStateChanged: (() => void) | null = null;

  private queue: Episode[] = [];
  musicRecent: string[] = [];
  musicTags: Record<string, string[]> = {};

  onlineSongs: Record<string, Episode> = {};

  disableAudius(): void {
    if (this.current !== null && Audius.valid(this.current.id)) { this.close(); return; }
    if (!this.queue.some((e: Episode) => Audius.valid(e.id))) return;
    this.queue = this.queue.filter((e: Episode) => !Audius.valid(e.id));
    this.queueIndex = Math.max(0, this.queue.findIndex((e: Episode) => e.id === this.current?.id));
    if (this.playMode === PlayMode.SHUFFLE) this.rebuildShuffleOrder();
    this.updateNavFlags();
  }

  // 只保留被引用的曲目元数据。清空历史时同步清理没有收藏、没有加入歌单的项。
  private saveSongs(song: Episode | null = null): void {
    const next: Record<string, Episode> = {};
    const recent = new Set<string>(this.musicRecent);
    const keep = (e: Episode): void => {
      if (Audius.valid(e.id) && (recent.has(e.id) || (this.musicTags[e.id]?.length ?? 0) > 0)) next[e.id] = e;
    };
    Object.keys(this.onlineSongs).forEach((key: string) => { keep(this.onlineSongs[key]); });
    if (song !== null) keep(song);
    this.onlineSongs = next;
    JsonFile.writeJson('music_audius.json', Object.keys(next).map((key: string) => next[key]));
  }

  musicQueue(): Episode[] {
    return this.queue.filter((e: Episode) => isMusic(e));
  }

  updateMusicTags(tags: Record<string, string[]>, song: Episode | null = null): void {
    if (!NavigationObjects.save(tags)) return;
    this.musicTags = tags;
    this.saveSongs(song);
  }

  assignMusicLists(song: Episode, selected: string[]): void {
    if (!Audius.allowed(song, this.settings?.audiusEnabled === true)) return;
    this.updateMusicTags(assignPlaylists(this.musicTags, musicKey(song), selected), song);
  }

  toggleMusicTag(song: Episode, key: string): void {
    if (!Audius.allowed(song, this.settings?.audiusEnabled === true)) return;
    const name = musicKey(song);
    const tags: Record<string, string[]> = {};
    Object.keys(this.musicTags).forEach((k: string) => { if (k !== name) tags[k] = this.musicTags[k]; });
    const old = this.musicTags[name] ?? [];
    const updated = old.includes(key) ? old.filter((k: string) => k !== key) : old.concat([key]);
    if (updated.length) tags[name] = updated;
    this.updateMusicTags(tags, song);
  }

  clearMusicHistory(): void {
    this.musicRecent = [];
    this.saveSongs();
    JsonFile.writeJson('music_recent.json', this.musicRecent);
  }
  private queueIndex = 0;
  /**
   * **正在播的这一列**用哪个模式(不是"全局设置",也不落盘 —— 落盘的是下面那张表)。
   *
   * 表里某一格变了,只有变的正是这一格时才当场改写它;起播时按**那一列自己存的**走法起。
   */
  private playMode: PlayMode = PlayMode.SEQUENTIAL;
  /**
   * **每一列自己的**播放模式(2026-09-28 从"全局一份"改过来,见 H119)。
   * key 是 `playQueue` 的 tag("inbox" / "fav" / "dl" / "podcast:<feedUrl>"),
   * `""` 这条是**回落值**(老版本那份全局设置,也是没有列身份的起播走的)。
   * 这是 SettingsStore 那张 ordinal 表的枚举视图,只给界面读 ——
   * 每颗模式按钮显示的是**它所在那一列**的模式,所以三段之间互不影响。
   *
   * 这两个字段都放在本类上,是因为它们都由 `@ObjectLink player` 观察 —— 与 `positionMs`
   * 不同(H64:高频量必须离开 @Observed),它们**只在用户点按钮时变**,一秒不到一次,
   * 重建面可控。真正要控的是**观察者的数量**:所以读它们的是 `PlayModeButton`
   * 那颗独立小组件,不是整页(同 Android 把 collect 挂在按钮一层)。
   */
  playModes: Map<string, PlayMode> = onlyFallback(PlayMode.SEQUENTIAL);
  /**
   * 正在播的那一列的 tag(`""` = 不属于任何可见列)。**它是功能性的,不是观感补丁**:
   * 「改某一列的模式」只有在改的正是正在播那一列时才当场生效,判据就在这儿。
   *
   * 同一个名字在 Android 侧曾为「一颗按钮扛两件事」(点它=起播还是切模式)而存在,
   * 那件事已经不存在了(起播只走列表行,H118 因此把它删过一轮);
   * 现在留着它只为上面这一个用途 —— 别把它再当成按钮的点亮依据。
   */
  private activeListTag: string = '';
  /// 随机表:按当前模式打乱后的**队列下标**序列;`shufflePos` 是表指针(不是队列下标)
  private shuffleOrder: number[] = [];
  private shufflePos = -1;

  // 电台:下一首从哪来由 RadioStation 提供,是否在台/自动续播由本类统一持有
  private radioNext: (() => Promise<Episode | null>) | null = null;
  private radioGeneration = 0;
  private radioAdvancing = false;
  private radioHistory: Episode[] = [];
  private radioPos = -1;
  private readonly radioHistoryCap = 100;

  private pendingSeekMs = 0;
  /**
   * `playAt` 设的一次性起点覆盖(≥0 生效)。批注「跳回那一秒」用的是它 ——
   * 那条路径不能走默认的「按历史进度续播」,否则点哪一条都落回上次听到的位置。
   *
   * 消费点在 `playEpisode` 取 resumeMs 的那一刻。
   * ⚠️ **不能在入口就清掉**:装载失败会重入 `playEpisode`(重试队列走 `startEpisode`),
   * 而在 `generation` 不匹配时 `playEpisode` 第一行就 return —— 若在入口处清,
   * 冷启动进 App 点批注、或装载重试那一次,起点就没了,表现成"点了没反应"。
   */
  private startMsOverride = -1;
  private startMsEpisodeId: string = '';

  private overrideStart(item: Episode, position: number): void {
    this.startMsEpisodeId = item.id;
    this.startMsOverride = position;
  }

  /// pendingSeekMs 是「用户明确要跳到这一秒」还是「续播」——两者的容差规则不同,见 prepared 分支。
  private pendingSeekExplicit = false;
  private tickTimer = -1;
  private loadRetries = 0;
  /// 直播断流的自动重连次数(成功出声或换集即清零),以及待执行的重连定时器。
  private liveReconnectAttempts = 0;
  private liveReconnectTimer = -1;
  /// 三次重连耗尽后置位:界面把 playbackError 显示成「直播中断,点击重连」。
  /// 公开可读,供界面/日志区分「还没连上」与「已放弃、等用户点」。
  liveInterrupted: boolean = false;
  private loadGeneration = 0;
  private sourceGeneration = 0;
  private failedGeneration = -1;
  private retryTimer = -1;
  private loadTask: Promise<void> = Promise.resolve();
  /**
   * 在途的「伪地址 → 直链」解析(视频源)。
   *
   * 为什么需要一道作废闸:解析是一次网络往返(接口 + 探活,最坏十几秒),而它**排在
   * `loadTask` 这条串行链里** —— 不打断的话,死网络下用户接着点的那一集要等它走完才轮到
   * (Android 那边是独立协程,没这个问题)。同时它也保证"点一下看看、随即划走"不会把
   * 前一集的声音抢回来:旧解析回来时代次已变。
   */
  private resolveSeq = 0;
  private resolveAbort: (() => void) | null = null;
  private playerCreation: Promise<media.AVPlayer | null> | null = null;
  private released = false;
  /// 本地播放时打开的文件句柄(AVPlayer 的 url 只收 fd:// 或网络地址,本地必须走 fdSrc)
  private localFile: fs.File | null = null;

  // 收听时长计数基线放在 clock 里 —— 它每 500ms 变一次,留在本类字段上就会推动整页重建(H64)
  private onListened: ((e: Episode, deltaMs: number) => void) | null = null;
  private onListenFlush: (() => void) | null = null;

  // 淡入 / 睡眠
  private fadeTimer = -1;
  private sleepTimer = -1;
  private readonly fadeInMs = 900;
  private readonly sleepFadeMs = 8000;

  bind(history: HistoryStore, settings: SettingsStore): void {
    this.history = history;
    this.musicTags = NavigationObjects.load();
    const songs: Record<string, Episode> = {};
    for (const raw of JsonFile.readArray('music_audius.json')) {
      if (!raw) continue;
      const e = raw as Episode;
      if (typeof e.id === 'string' && Audius.valid(e.id) && typeof e.title === 'string' && typeof e.podcastTitle === 'string') {
        songs[e.id] = Audius.episode(e.id, e.title, e.podcastTitle, e.durationSec);
        if (typeof e.musicArtistId === 'string' && /^[a-zA-Z0-9_-]{1,64}$/.test(e.musicArtistId)) {
          songs[e.id].musicArtistId = e.musicArtistId;
        }
      }
    }
    this.onlineSongs = songs;
    this.musicRecent = (JsonFile.readArray('music_recent.json') as string[])
      .filter((name: string) => typeof name === 'string' && (LocalMusic.audio(name) || Audius.valid(name))).slice(0, 200);
    this.settings = settings;
    this.speed = settings.defaultSpeed;
    // 播放模式是老用户存过的偏好,起来就恢复:按列的表和回落值一起拉起(越界值在
    // `modeFromOrdinal` 里降级成顺序)。此刻还没有"正在播的那一列",生效模式取回落值。
    this.refreshPlayModes();
    this.playMode = this.fallbackMode();
  }

  /** 注入播放态落盘器。由 AppContainer 在 `bind` 之后调用,恢复则另走 `restoreFromState`。 */
  bindState(store: PlaybackStateStore): void {
    this.stateStore = store;
  }

  /**
   * 注入「按 feedUrl 取这一节目缓存的那一列」。只给 `expandContextFromFeed` 用。
   *
   * 传进来的实现**只许读本地频道缓存**(`FeedCacheStore`),不许联网:桌面卡片上按一下
   * 上一集/下一集不该触发一次 RSS 请求。AppContainer 里接的是 `feedCache.get(…).episodes`。
   */
  bindFeedEpisodes(provider: (feedUrl: string) => Episode[]): void {
    this.feedEpisodes = provider;
  }

  /**
   * 把当前播放态写下去(落盘口径与裁剪见 `PlaybackStateStore.save`)。
   *
   * **电台模式例外:那一档没有可恢复的身份** —— 电台的「上一集/下一集」走的是内存里的
   * `radioHistory`(随机抓来的节目序列,退出即弃),把它写成上下文队列
   * 会让重启后的「下一集」跳进一个毫不相干的列表。所以电台期间只留 up next、清空 current。
   *
   * **直播流按同一条处理**,理由更硬:直播地址是用户粘贴的那一条,它的有效期握在发布方手里
   * (常见是几分钟的 token),写进快照等于保证第二天点开必然"这一集播不了"。
   */
  private persistState(): void {
    const st = this.stateStore;
    if (st === null) return;
    if (this.radioMode || this.current?.isLive === true || isMusic(this.current)) st.save(null, '', [], 0, this.userQueue);
    else st.save(this.current, this.activeListTag, this.queue, this.queueIndex, this.userQueue);
  }

  /**
   * 冷启动把上次退出时的播放态读回来。用户报的是「加入队列的节目下次打开 app 就消失」,
   * 而一起丢的其实是同一份内存里的三样东西:`up next`、**正在播哪一集**、
   * 以及**这一集来自哪一列**(后者决定上/下一集与「播完自动接下一集」)。
   *
   * 口径与 Android 同:**恢复现场,不恢复意图** —— 不自动开播,但把这一集预载到就绪,
   * 于是迷你条上的进度是播放器真值、按下播放键即刻出声。
   * 调用时机:隐私政策已同意、`bind`/`bindState` 之后,且**本会话还没有任何装载**
   * (`current === null`)—— 后台服务还活着时拿旧快照覆盖会把正在播的现场改掉,比丢队列更糟。
   */
  restoreFromState(): void {
    const st = this.stateStore;
    if (st === null || this.current !== null) return;
    const snap = st.snapshot;
    if (snap.isEmpty()) return;
    if (snap.upNext.length > 0) {
      this.userQueue = snap.upNext;
      Log.i('Player', `restore upNext=${snap.upNext.length}`);
    }
    // 引导音频不是一集真正的节目,不该在重启后又冒出来占住播放条
    const saved = snap.current;
    const cur = saved !== null && !(GuideEpisode.isGuide(saved.id) || isMusic(saved)) ? saved : null;
    if (cur === null) {
      // 读侧跳过之外还要**重写一次**:否则引导音频会一直留在文件里,
      // 每次冷启动都白跳一遍,而它占着的那格本可以放真正在播的那一集。
      if (saved !== null) {
        Log.i('Player', 'restore 忽略引导音频,重写播放态');
        this.persistState();
      }
      this.updateNavFlags();
      return;
    }
    const hasInContext = snap.context.some((x: Episode) => x.id === cur.id);
    this.queue = hasInContext ? snap.context : [cur];
    let idx = 0;
    for (let i = 0; i < this.queue.length; i++) if (this.queue[i].id === cur.id) { idx = i; break; }
    this.queueIndex = idx;
    this.activeListTag = snap.listTag;
    // 上一轮就是"单集上下文"时(从卡片或单集入口起播留下的),按本地频道缓存把它补全。
    // 补在这里而不是等用户按上一集/下一集:恢复是唯一能一次补齐**并落盘**的时机,
    // 界面上那两颗键的可用态(`updateNavFlags`)也就跟着对了。
    this.expandContextFromFeed(cur);
    // 先按那一列存着的模式建好随机表,再装载(顺序错了会让随机模式的下一集指回原列表)
    this.applyPlayMode(this.modeFor(snap.listTag));
    // **上/下一集的可点状态要在这里刷一次,不是"反正播起来会刷"**:恢复走的是直接装载
    // (不调 `playQueue`),而预载又是暂停态,`playing` 分支不会为它触发一次。
    // 少这一行的症状是"重启后那两颗按钮灰着,按下播放才亮" —— 而这一列的上下文明明已经读回来了。
    this.updateNavFlags();
    Log.i('Player',
      `restore cur='${cur.title}' ctx=${this.queue.length}@${this.queueIndex} tag='${snap.listTag}' mode=${modeName(this.playMode)}`);
    this.startEpisode(cur, true, false);
  }

  /** 把 SettingsStore 那两份 ordinal 换成一张枚举表(整表换新引用,界面才会收到)。 */
  private refreshPlayModes(): void {
    const s = this.settings;
    if (s === null) return;
    const next = new Map<string, PlayMode>();
    const byTag = s.playModeByTag;
    const keys = Object.keys(byTag);
    for (let i = 0; i < keys.length; i++) {
      if (keys[i].length === 0) continue;
      next.set(keys[i], modeFromOrdinal(byTag[keys[i]]));
    }
    // 回落键**最后写**:表里本来不该有它(空 tag 在落盘处就被分流走了),
    // 万一老数据里有,也以 `play_mode` 为准 —— 两处各存一份时读谁必须有唯一答案。
    next.set('', modeFromOrdinal(s.playModeDefault));
    this.playModes = next;
  }

  /// 回落值(没有列身份时的走法)。
  private fallbackMode(): PlayMode {
    const fb = this.playModes.get('');
    return fb === undefined ? PlayMode.SEQUENTIAL : fb;
  }

  /** 某一列该按什么走法播;没设过的列用回落值。界面读的是 `playModes`,这个只给起播/切换用。 */
  private modeFor(tag: string): PlayMode {
    const own = this.playModes.get(tag);
    return own === undefined ? this.fallbackMode() : own;
  }

  bindListen(add: (e: Episode, deltaMs: number) => void, flush: () => void): void {
    this.onListened = add;
    this.onListenFlush = flush;
  }

  // ── 播放入口 ──

  play(e: Episode): void {
    this.playQueue([e], 0);
  }

  /**
   * 从**指定那一秒**开始播某一集(批注列表「跳回那一句」用),与 Android `PlayerController.playAt` 同构。
   *
   * 与 `play` 的差别只有一处:起点。默认路径的起点来自历史进度(续播),这里由调用方指定 ——
   * 所以它必须绕开 `history.positionFor`,否则整个功能的表现就是"点了没反应"。
   *
   * 队列只放这一集(与 `play` 一致):批注是跨集的时间线,把整条列表塞进队列
   * 会让「下一集」跳出用户点的那一集,语义上不对,也与发现页/历史页的单播口径一致。
   */
  playAt(e: Episode, startMs: number): void {
    Log.i('Player', `playAt ${startMs}ms id=${e.id}`);
    this.overrideStart(e, Math.max(startMs, 0));   // 负数是「没有覆盖」的哨兵值,不能拿来当 0 用
    this.play(e);
  }

  /**
   * 从一个列表开始播放:该列表成为队列,决定上/下一集。startIndex 为起播位置。
   *
   * @param tag 队列身份("inbox" / "fav" / "dl" / 频道主页用 "podcast:<feedUrl>")。
   *   三个用途,少一个都会以很难查的方式坏掉:
   *   ① 起播按**这一列自己存着的**播放模式走(见 `modeFor`);
   *   ② 日志里的列身份(`playQueue count=… tag='inbox'`,装机验收一直靠这一行判断点的是哪一段);
   *   ③ `setPlayModeFor` 判断"改的是不是正在播那一列"。
   *   不属于任何可见列表的入口(「下一个播放」摘出来单播、迷你条)传空串 ⇒ 走回落值。
   */
  private permitsModule(e: Episode): boolean {
    if (isMusic(e)) return NavStore.value.music && Audius.allowed(e, this.settings?.audiusEnabled === true);
    if (BilibiliSource.isPseudo(e.audioUrl)) return this.settings?.bilibiliEnabled === true;
    return !e.isLive;
  }

  playQueue(list: Episode[], startIndex: number, tag: string = ''): void {
    if (list.length && !this.permitsModule(list[Math.max(0, Math.min(startIndex, list.length - 1))])) {
      if (this.onPlayRefused) this.onPlayRefused();
      return;
    }
    if (!list.length || list.some((e: Episode) => !Audius.allowed(e, this.settings?.audiusEnabled === true))) return;
    if (this.radioMode) this.stopRadio();   // 手动播放即退出电台
    this.queue = list;
    this.queueIndex = Math.max(0, Math.min(startIndex, list.length - 1));
    this.activeListTag = tag;
    // 先定模式再播:随机要在这一步把表洗出来(正在播的这一集钉在第一位),
    // 顺序/单曲循环则要保证没有上一次的旧表残留。表是按下标存的,换列表必须重算。
    this.applyPlayMode(this.modeFor(tag));
    Log.i('Player', `playQueue count=${list.length} index=${this.queueIndex} tag='${tag}' mode=${modeName(this.playMode)}`);
    this.startEpisode(this.queue[this.queueIndex], true);
  }

  /// 同一集则暂停/继续,否则以该列表为队列起播。
  playOrToggle(e: Episode, queue: Episode[], tag: string = ''): void {
    if (this.current !== null && this.current.id === e.id) {
      this.togglePlayPause();
      return;
    }
    let idx = queue.findIndex((x: Episode) => x.id === e.id);
    if (idx < 0) idx = 0;
    this.playQueue(queue.length > 0 ? queue : [e], idx, tag);
  }

  /** 作废在途的直链解析(下一次起播一进来就调)。 */
  private cancelPseudoResolve(): void {
    this.resolveSeq += 1;
    const abort = this.resolveAbort;
    this.resolveAbort = null;
    if (abort !== null) abort();
  }

  /**
   * 伪地址 → 现取直链。被新一代起播打断或解析失败都回 null。
   *
   * `Promise.race` 的那一条 `aborted` 是"可中断"的全部实现:ArkTS 没有取消协程的手段,
   * 请求本身带自己的超时(`BilibiliSource` 里 10s + 探活 8s),我们能做的是**不再等它**。
   * 回来的旧结果由 `resolveSeq` 判掉 —— 两道闸都要:前者让串行链立刻放行,后者防旧值覆盖。
   */
  private async resolvePseudoAudio(url: string): Promise<ResolvedStream | null> {
    const resolver = this.resolvePseudoUrl;
    if (resolver === null) return null;
    const seq = this.resolveSeq;
    const aborted = new Promise<ResolvedStream | null>((resolve: (v: ResolvedStream | null) => void) => {
      this.resolveAbort = (): void => resolve(null);
    });
    try {
      const task = resolver(url).catch((err: Error): ResolvedStream | null => {
        Log.w('Player', `解析直链异常 ${err.message}`);
        return null;
      });
      const v = await Promise.race([task, aborted]);
      return seq === this.resolveSeq ? v : null;
    } finally {
      if (seq === this.resolveSeq) this.resolveAbort = null;
    }
  }

  /**
   * 装载某一集。
   *
   * @param autoplay **false = 只预载到就绪,不出声**(冷启动恢复走这条)。
   *   AVPlayer 没有 `playWhenReady` 这个属性,`playbackDesiredPlaying` 就是它在本端的对应物 ——
   *   所以这条"意图要排在装载之前"的约束一字不动地搬过来:必须在绑源(prepare 随后由
   *   `initialized` 分支发起)之前把它按成 false,否则 `prepared` 分支会照旧意图直接起播,
   *   表现成"没经同意就自己响起来"。消费点在 `prepared` 分支开头。
   */
  private startEpisode(e: Episode, resetRetries: boolean, autoplay: boolean = true): void {
    if (this.released) return;
    // 作废上一次在途的直链解析:它回来时已经不属于任何一次起播(见 `resolveAbort` 注释)
    this.cancelPseudoResolve();
    this.cancelLoadRetry();
    if (resetRetries) {
      this.loadRetries = 0;
      this.playbackError = '';
    }
    // 新音源按这里的意图起播,此前排队的暂停/恢复动作不得再落到它身上。
    this.playbackDesiredPlaying = autoplay;
    this.playbackActionGeneration += 1;
    // 同一集解析重试仍保留指定起点，用户改播另一集时不能带入上集的秒数。
    if (this.startMsEpisodeId !== e.id) this.startMsOverride = -1;
    const generation = ++this.loadGeneration;
    this.failedGeneration = -1;
    this.loadTask = this.loadTask
      .then((): Promise<void> => this.playEpisode(e, generation))
      .catch((err: Error): void => {
        Log.e('Player', `装载队列异常 ${(err as Error).message}`);
        this.handleLoadFailure(e, generation);
      });
  }

  /**
   * 起播前半段:**先把视频源的直链解析出来,再提交**。
   *
   * ⚠️ 顺序是修过的(2026-10-31,见 H232):原先先把 `current` 切过去、再 `await` 解析,
   * 解析失败就留下「播放条/播放页是新的一集、耳朵里还是上一集」—— 用户读到的是播放器坏了。
   * 现在解析失败**什么都不提交**,只提示一句,旧的一集继续播。
   */
  private async playEpisode(e: Episode, generation: number): Promise<void> {
    if (generation !== this.loadGeneration) return;
    if (!this.permitsModule(e)) return;
    const localSong = e.id.startsWith('local-music:');
    const online = Audius.valid(e.id);
    const local = localSong ? LocalMusic.path(e) :
      (online || !this.localFileProvider ? null : this.localFileProvider(e));
    if (localSong && local === null) return;
    const useLocal = local !== null && local.length > 0;
    /**
     * 视频源(伪地址)的最后一跳是**现取直链**:模型里存的是 `bilibili://audio/<bvid>/<cid>`
     * 这个坐标,不是地址 —— 那条直链的 `deadline` 是取链时刻 +2 小时(实测),而 Episode 会进
     * 历史、进待播、进播放态快照,甚至进备份,存直链等于第二天点开必然"这一集播不了"。
     *
     * 本地有下载件或缓存件时(useLocal),视频集与普通单集没有任何区别,所以只在流式这一路解析。
     */
    let streamUrl = online ? Audius.stream(e.id) : e.audioUrl;
    let resolvedDuration = 0;
    if (!useLocal && BilibiliSource.isPseudo(e.audioUrl)) {
      const resolved = await this.resolvePseudoAudio(e.audioUrl);
      // 等待往返期间用户可能点了别的集:这次起播已作废(见 `resolveSeq`)
      if (generation !== this.loadGeneration) return;
      if (resolved === null || resolved.url.length === 0) {
        Log.w('Player', `解析直链失败,保持当前一集 id=${e.id}`);
        this.notifyUnplayable(e);
        return;
      }
      streamUrl = resolved.url;
      resolvedDuration = resolved.durationSec;
      Log.i('Player', `解析直链成功 id=${e.id} duration=${resolved.durationSec}s`);
    }
    await this.commitAndPlay(e, generation, useLocal, local, streamUrl, resolvedDuration);
  }

  /**
   * 真正提交成「正在播」并装载。抽出来是为了让 [playEpisode] 只剩「解析直链」一条主干,
   * 而"切 current / 记历史 / 写快照"这些提交动作集中在一处(与 Android 的 `commitAndPlay` 同形)。
   */
  private async commitAndPlay(e: Episode, generation: number, useLocal: boolean,
                              local: string | null, streamUrl: string,
                              resolvedDuration: number): Promise<void> {
    if (generation !== this.loadGeneration || !this.permitsModule(e)) return;
    this.current = e;
    // 换集即重新计数:见 `playbackStarted` 那道地闸的注释
    this.playbackStarted = false;
    this.pendingSeekMs = 0;
    this.pendingSeekExplicit = false;
    this.clock.positionMs = 0;
    this.durationMs = 0;
    this.loading = true;
    this.buffering = false;
    this.isPlaying = false;
    this.clearFade();
    this.stopTicker();
    this.notify();
    // 落这一笔是"正在播哪一集"的**唯一**落盘点:队列动作各自也会写,但换集(含自动续播)
    // 不经过那些入口。写在这里而不是装载成功之后 —— 装载失败重试时快照内容并没有变,
    // 而提前写过才能保证"排完队就杀掉进程"这一格不丢。
    this.persistState();
    if (this.onListenFlush !== null) this.onListenFlush();   // 结算上一集残余

    // 内置引导音频不是一集真正的播客:不进历史、不计收听时长,
    // 否则"收听时长"榜首会是引导音频,「继续收听」里也会挂着它。
    const isGuide = (GuideEpisode.isGuide(e.id) || isMusic(e));
    // 直播流不进历史:它没有"上次听到哪儿"这个概念,留下一条也只会是永远 0 的僵尸记录。
    const isLive = e.isLive === true;
    if (isLive) {
      // 换到直播 / 重连成功都算新的一轮:清掉上一轮的中断态与定时器。
      this.resetLiveReconnect();
      // 速率显式锁 1×:不依赖 AVPlayer 默认值。**不改写 speed 偏好** ——
      // 用户切回点播时仍用之前选的倍速(与另三端同一口径)。界面在直播里隐藏倍速入口,
      // 实际生效值单独记在 playbackRate,日志里两者都看得见。
      this.playbackRate = 1.0;
      Log.i('Player', `直播起播锁速 id=${e.id} rate=1.0 用户倍速偏好=${this.speed} generation=${generation}`);
    }
    if (!isGuide && !isLive && this.history !== null) this.history.record(e, Date.now());
    // 两种来源,一条判别:调用方**明确指定的那一秒**优先于「上次听到哪儿」。
    // 与 Android 同口径 —— `startMsOverride >= 0` 就吃掉它并置 explicit,否则走续播。
    let resumeMs: number;
    if (this.startMsOverride >= 0) {
      resumeMs = this.startMsOverride;
      this.startMsOverride = -1;
      this.pendingSeekExplicit = true;
    } else if (isGuide || isLive) {
      resumeMs = 0;
    } else {
      this.pendingSeekExplicit = false;
      resumeMs = this.history === null ? 0 : this.history.positionFor(e.id);
    }
    this.pendingSeekMs = resumeMs;
    // 统计基线对齐续播起点,避免把 resume 跳转记成收听
    this.clock.countedEpId = e.id;
    this.clock.countedPosMs = resumeMs;

    if (!useLocal && e.audioUrl.length === 0) {
      this.loading = false;
      this.playbackDesiredPlaying = false;
      this.playbackError = L.s('audio_url_invalid');
      this.deactivateAudioSession();
      this.notify();
      return;
    }
    /**
     * 用**这一 P** 的真时长换掉元数据里的那个(见 `ResolvedStream`)。
     *
     * 上面那次 `history.record` 与 `persistState` 写的是解析之前的载荷 —— 搜索接口给的
     * `duration` 对多 P 视频是**整条**的总长(实测 `457:6` = 27426 s,而正在播的 P1
     * 只有 1127 s)。时长错了会让历史行写着 7:37:06、播放器里却 18:47 到底。
     * 同 id 再记一次 = 原地换掉那一条的载荷,进度不动(与 Android 那次 `history?.record(ep,…)`
     * 同一手法)。`audioUrl` 仍是伪地址,不是直链 —— 直链只活在这次起播里。
     */
    if (resolvedDuration > 0 && resolvedDuration !== e.durationSec) {
      const before = e.durationSec;
      const corrected = withDuration(e, resolvedDuration);
      e = corrected;
      this.current = corrected;
      // **队列与待播里那两份也得换掉**。`persistState` 写的是 `this.queue` / `this.userQueue`,
      // 只改 `current` 会留下「快照里 current=1127s、context=27426s」—— 冷启动恢复队列、
      // 队列面板里那条错数会重新冒出来(Android 先验出来的,见 H228)。用 id 守一道:
      // 参考真实时长要一次网络往返,期间用户可能已经切走,照着位置盖下去就是改错人。
      if (this.queueIndex >= 0 && this.queueIndex < this.queue.length &&
        this.queue[this.queueIndex].id === corrected.id) {
        this.queue[this.queueIndex] = corrected;
      }
      this.userQueue = this.userQueue.map((x: Episode) => x.id === corrected.id ? corrected : x);
      if (!isGuide && this.history !== null) this.history.record(corrected, Date.now());
      this.persistState();
      Log.i('Player', `时长更正 ${before}s -> ${resolvedDuration}s id=${e.id}`);
    }
    Log.i('Player', `播放 "${e.title}" 源=${useLocal ? '本地' : '网络'} resume=${resumeMs}ms generation=${generation}`);
    /**
     * 走网络起播 → 通知缓存模块把整集拉一份(与 Android 的 `AudioCacheManager.cache` 同一触发点)。
     *
     * 电台那一路**不缓存**:`radioMode` 为真时是"无限随机换台",每台都会触发一次几十 MB 的
     * 整集拉取,用户听着玩一小时就能把预算刷爆。判据用 `radioMode` 而不是调用方参数,
     * 因为本端 startEpisode 没带电台标志;手动播放会先 stopRadio 再进来,那时它已是 false。
     *
     * 视频集传的是**换成直链的副本**:缓存模块拿 `audioUrl` 去下载,伪地址它拉不下来
     * (会当成畸形 URL 立刻失败,账本里留一条永远下不完的条目)。与 Android
     * `cache(episode.copy(audioUrl = resolved))` 同式。
     *
     * **直播流不缓存**:它的"整集"没有终点,下载任务只会在磁盘上一直长到超时;
     * 而直播本来就该边下边播,缓存没有可复用的那一刻。
     */
    // 取流头:**视频源**整份替换(浏览器 UA + Referer);私有源在默认 UA 之上加
    // `Authorization`;其余普通单集 null(即默认 UA)。见 `authHeaderProvider`。
    const isPseudo = BilibiliSource.isPseudo(e.audioUrl);
    const streamHeaders = isPseudo
      ? BilibiliSource.streamHeaders()
      : isMusic(e) ? null : this.authStreamHeaders(e.audioUrl);
    if (!useLocal && !this.radioMode && !isLive && !isMusic(e) && this.networkPlayNotice !== null) {
      this.networkPlayNotice(isPseudo ? withAudioUrl(e, streamUrl) : e, streamHeaders);
    }

    try {
      const p = await this.ensurePlayer();
      if (generation !== this.loadGeneration) return;
      if (p === null) {
        this.handleLoadFailure(e, generation);
        return;
      }
      // 换源前先解绑旧音源回调;reset 的延迟事件不能套用新代次。
      this.sourceGeneration = 0;
      this.unbindSourceEvents(p);
      if (p.state !== 'idle') await p.reset();
      if (generation !== this.loadGeneration) return;
      this.closeLocalFile();
      this.sourceGeneration = generation;
      this.bindSourceEvents(p, generation);
      if (useLocal) {
        // AVPlayer 不接受普通文件路径,必须用 fdSrc 传文件描述符
        const f = fs.openSync(local, fs.OpenMode.READ_ONLY);
        this.localFile = f;
        p.fdSrc = { fd: f.fd };
      } else {
        await this.setNetworkSource(p, streamUrl, streamHeaders);
      }
      // prepare 在 stateChange 的 'initialized' 分支触发
    } catch (err) {
      Log.e('Player', `装载失败 ${(err as Error).message}`);
      this.handleLoadFailure(e, generation);
    }
  }

  /**
   * 这一集拿不到可播的地址:**什么都不提交**,只在界面上说一句。
   *
   * 不用 `playbackError`:那条提示挂的是「当前这一集」,而当前这一集还是上一集 ——
   * 写成它会被界面按 id 挡掉,等于静默失败。
   */
  private notifyUnplayable(e: Episode): void {
    Log.w('Player', `播不了,保持当前一集 id=${e.id} title="${e.title}"`);
    // 冷启动恢复(`autoplay=false`)失败不提示:那时用户没做任何动作,弹一条只会莫名其妙
    if (!this.playbackDesiredPlaying) return;
    if (this.onPlayRefused !== null) this.onPlayRefused();
  }

  /**
   * 装载网络音源。**带 User-Agent**,而不是直接 `p.url = ...`。
   *
   * 起因:外部反馈「播放会提示加载失败,但偶尔可以播」。RSS/榜单那一侧一直正常,因为
   * `Http.ets` 每个请求都带 UA;而 `p.url = ...` 用的是 AVPlayer 默认请求头,相当多的
   * 播客 CDN(Libsyn / Megaphone / Podbean / 喜马拉雅一类)对无 UA 或陌生 UA 直接 403,
   * 于是"大部分节目放不出、少数能放"。Android 侧 ExoPlayer 默认就会带 UA,故无此问题。
   *
   * `createMediaSourceWithUrl` + `setMediaSource` 自 API 12 起提供。低版本或调用失败时
   * **回落到直接赋 url**,保持原行为,不至于因为这个增强反而放不出声。
   * **但带自定义头的调用方(视频流)不回落** —— 那条路丢了头就是必然 403,见函数里的注释。
   *
   * - Parameter headers: 整份替换要发的头。视频源传 `BilibiliSource.streamHeaders()`
   *   (浏览器 UA + `Referer`,缺 Referer 的节点会 403);私有订阅传 `authStreamHeaders()`
   *   (默认 UA + `Authorization`);普通单集传 null 即本端 UA。
   */
  private async setNetworkSource(p: media.AVPlayer, url: string,
                                 headers: Record<string, string> | null = null): Promise<void> {
    try {
      const src = media.createMediaSourceWithUrl(url, headers ?? { 'User-Agent': PLAYER_UA });
      await p.setMediaSource(src);
      return;
    } catch (err) {
      Log.w('Player', `setMediaSource 不可用:${(err as Error).message}`);
      // 视频流**不能**回落到 `p.url = url`:那条路只剩 AVPlayer 的默认请求头,上面那份
      // UA + Referer 全丢,upos 节点对缺 Referer 的请求直接 403(见 `streamHeaders` 的注释)。
      // 回落等于把"能放"换成一个必然失败、且日志里只剩一句泛泛加载失败的结局;
      // 抛出去交给调用方的 catch 走 `handleLoadFailure`,报出来的才是真实原因。
      if (headers !== null) throw err as Error;
    }
    p.url = url;
  }

  /**
   * 私有订阅的取流头:默认 UA + `Authorization`。
   *
   * 认证头**不在这里做主机匹配** —— 判断"这个 URL 该不该带凭据"是本层的
   * `authHeaderProvider` 给出来的结论(它按订阅源的 feed 主机及其父子域收窄),这里只负责
   * 拼进请求头。理由同另两端:音频常常落在 CDN 上,凭据跟着 feed 主机走才不至于送给第三方。
   *
   * 没有凭据时返回 null 而不是默认 UA 那份 —— `setNetworkSource` 自己会补默认 UA,
   * 而"带了头"与"没带"在它那里还决定**要不要回落**(见函数注释)。
   */
  private authStreamHeaders(url: string): Record<string, string> | null {
    if (this.authHeaderProvider === null) return null;
    const auth = this.authHeaderProvider(url);
    if (auth === null) return null;
    return { 'User-Agent': PLAYER_UA, 'Authorization': auth };
  }

  private async ensurePlayer(): Promise<media.AVPlayer | null> {
    if (this.released) return null;
    if (this.player !== null) return this.player;
    if (this.playerCreation === null) this.playerCreation = this.createPlayer();
    const creating = this.playerCreation;
    const p = await creating;
    if (this.playerCreation === creating) this.playerCreation = null;
    return p;
  }

  private async createPlayer(): Promise<media.AVPlayer | null> {
    let p: media.AVPlayer;
    try {
      p = await media.createAVPlayer();
    } catch (e) {
      Log.e('Player', `创建播放器失败 ${(e as Error).message}`);
      return null;
    }
    if (this.released) {
      try {
        await p.release();
      } catch (e) {
        Log.w('Player', `释放刚创建的播放器失败 ${(e as Error).message}`);
      }
      return null;
    }
    // 声明为音乐用途,系统才允许后台继续出声
    p.audioRendererInfo = {
      usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
      rendererFlags: 0
    };
    p.audioInterruptMode = audio.InterruptMode.SHARE_MODE;

    p.on('timeUpdate', (t: number) => {
      // 约 100ms 一次。**只写 clock、不 notify** —— 这一行是整页重建的源头(H64)
      this.clock.positionMs = t;
    });
    this.player = p;
    return p;
  }

  /**
   * AudioSession 只有一条异步操作链。每次意图变化都换代,排到队头时已过期的任务直接跳过;
   * 已经发给系统的旧操作无法取消,但它结束后新代次一定紧跟着把系统状态收敛到最新目标。
   */
  private requestAudioSession(active: boolean): number {
    this.audioSessionDesiredActive = active;
    const generation = ++this.audioSessionGeneration;
    this.audioSessionTask = this.audioSessionTask.then((): Promise<void> => {
      return this.reconcileAudioSession(generation);
    });
    return generation;
  }

  private async reconcileAudioSession(generation: number): Promise<void> {
    if (generation !== this.audioSessionGeneration) return;
    try {
      const active = this.audioSessionManager.isAudioSessionActivated();
      if (this.audioSessionDesiredActive) {
        if (!active) {
          await this.audioSessionManager.activateAudioSession({
            concurrencyMode: audio.AudioConcurrencyMode.CONCURRENCY_PAUSE_OTHERS
          });
          Log.i('Player', `AudioSession 已激活 generation=${generation}`);
        }
      } else if (active) {
        await this.audioSessionManager.deactivateAudioSession();
        Log.i('Player', `AudioSession 已撤销 generation=${generation}`);
      }
    } catch (e) {
      Log.w('Player', `AudioSession 协调失败 generation=${generation} ${(e as Error).message}`);
    }
  }

  private async activateAudioSession(): Promise<number> {
    const generation = this.requestAudioSession(true);
    const task = this.audioSessionTask;
    await task;
    return generation;
  }

  private isAudioSessionReady(generation: number): boolean {
    if (generation !== this.audioSessionGeneration || !this.audioSessionDesiredActive || this.released) return false;
    try {
      return this.audioSessionManager.isAudioSessionActivated();
    } catch (e) {
      Log.w('Player', `读取 AudioSession 状态失败 ${(e as Error).message}`);
      return false;
    }
  }

  private deactivateAudioSession(): void {
    this.requestAudioSession(false);
  }

  private bindSourceEvents(p: media.AVPlayer, generation: number): void {
    p.on('stateChange', (state: string) => {
      this.onPlayerState(state as media.AVPlayerState, generation);
    });
    p.on('durationUpdate', (d: number) => {
      if (generation !== this.loadGeneration) return;
      this.durationMs = d;
      this.notify();
    });
    p.on('bufferingUpdate', (type: media.BufferingInfoType, _v: number) => {
      if (generation !== this.loadGeneration) return;
      const b = type === media.BufferingInfoType.BUFFERING_START;
      if (this.buffering !== b) {
        this.buffering = b;
        this.notify();
      }
    });
    p.on('error', (err: Error) => {
      Log.e('Player', `播放错误 generation=${generation} ${err.message}`);
      const cur = this.current;
      if (cur !== null) this.handleLoadFailure(cur, generation);
    });
  }

  private unbindSourceEvents(p: media.AVPlayer): void {
    p.off('stateChange');
    p.off('durationUpdate');
    p.off('bufferingUpdate');
    p.off('error');
  }

  private async onPlayerState(state: media.AVPlayerState, generation: number): Promise<void> {
    if (generation <= 0 || generation !== this.loadGeneration) return;
    const p = this.player;
    if (p === null) return;
    Log.d('Player', `state=${state} generation=${generation}`);
    if (state === 'initialized') {
      try {
        await p.prepare();
      } catch (e) {
        const cur = this.current;
        if (cur !== null) this.handleLoadFailure(cur, generation);
      }
      return;
    }
    if (state === 'prepared') {
      this.durationMs = p.duration > 0 ? p.duration : 0;
      // 两种起点,两套容差,**不能共用**(与 Android `STATE_READY` 那段同构):
      //  · 续播沿用原启发式 —— >3s 才回跳、距片尾 10 秒内不如从头播(那是"听完"而不是"听到一半");
      //  · 明确跳转(点批注)只受「别跳过片尾」约束。若让它也吃那条 10 秒规则,
      //    写在片尾 8 秒处的批注就永远点不开(点了落回 0:00),而那是用户**指定**的位置。
      // AVPlayer 必须在 prepared 之后才能 seek。
      const seekMs = this.pendingSeekMs;
      const ceiling = this.durationMs > 0 ? this.durationMs - 2000 : Number.MAX_SAFE_INTEGER;
      const explicit = this.pendingSeekExplicit;
      const ok = explicit
        ? seekMs < ceiling
        : (seekMs > 3000 && (this.durationMs <= 0 || seekMs < this.durationMs - 10000));
      if (ok) {
        p.seek(seekMs, media.SeekMode.SEEK_PREV_SYNC);
        this.clock.positionMs = seekMs;
      } else {
        // 落空必须留一行:装机验收「片尾 8 秒内的批注实跳」靠的就是这条,
        // 而界面上两种情况都表现为"从开头播",无从分辨。
        Log.i('Player', `跳点落空 seek=${seekMs} dur=${this.durationMs} explicit=${explicit}`);
      }
      this.pendingSeekExplicit = false;
      this.pendingSeekMs = 0;
      // 用户可能在 prepare 或 AudioSession 激活期间按了暂停。prepared 不能把旧的自动起播意图复活。
      // 冷启动的**预载**也走这一格:装载到就绪、不激活 AudioSession、不出声,按播放即刻继续。
      if (!this.playbackDesiredPlaying) {
        // 音量抬回满:预载不经过淡入那一段(`setVolume(0)` → fade),而用户随后按播放走的是
        // resume 那条路(也没有淡入)。若上一集被睡眠渐弱压过低音量,这一笔不补就是"声音突然很小"。
        try {
          p.setVolume(1.0);
        } catch (e) {
          Log.w('Player', `预载设置音量失败 ${(e as Error).message}`);
        }
        this.loading = false;
        this.notify();
        return;
      }
      try {
        const sessionGeneration = await this.activateAudioSession();
        // 激活期间可能已经换集、释放或被暂停。旧异步结果只能退出,不能再让旧源开声。
        if (generation !== this.loadGeneration || this.sourceGeneration !== generation
          || this.released || this.player !== p || !this.playbackDesiredPlaying
          || sessionGeneration !== this.audioSessionGeneration || !this.audioSessionDesiredActive) return;
        if (!this.isAudioSessionReady(sessionGeneration)) {
          this.handleAudioSessionFailure(generation);
          return;
        }
        p.setVolume(0);         // 淡入起点
        await p.play();
        if (generation !== this.loadGeneration || this.sourceGeneration !== generation
          || this.released || this.player !== p || !this.playbackDesiredPlaying
          || sessionGeneration !== this.audioSessionGeneration || !this.audioSessionDesiredActive) {
          // pause 可能落在 play() 调用与 Promise 完成之间;只按最新目标态纠偏,不能反向覆盖更新的 resume。
          if (!this.audioSessionDesiredActive && this.player === p && p.state === 'playing') await p.pause();
          return;
        }
        this.applyRate(p, this.speed);
        this.fadeVolume(1.0, this.fadeInMs, generation);
      } catch (e) {
        Log.w('Player', `起播失败 ${(e as Error).message}`);
        const cur = this.current;
        if (cur !== null) this.handleLoadFailure(cur, generation);
      }
      return;
    }
    if (state === 'playing') {
      // pause 可能比 play() 的状态回调先到。最终意图已是暂停时,不能把迟到的 playing 当成成功起播。
      if (!this.playbackDesiredPlaying) {
        try {
          await p.pause();
        } catch (e) {
          Log.w('Player', `纠正迟到起播失败 ${(e as Error).message}`);
        }
        return;
      }
      this.loadRetries = 0;
      this.loading = false;
      this.buffering = false;
      this.playbackError = '';
      this.cancelLoadRetry();
      // 真的出声了才算重连成功:清零次数,否则下一次断流会接着上一轮的计数提前放弃。
      const cur = this.current;
      if (cur !== null && cur.isLive === true) {
        this.liveReconnectAttempts = 0;
        this.liveInterrupted = false;
      }
      this.isPlaying = true;
      if (!this.playbackStarted && cur !== null && isMusic(cur)) {
        const name = musicKey(cur);
        if (this.musicRecent[0] !== name) {
          this.musicRecent = [name].concat(this.musicRecent.filter((n: string) => n !== name)).slice(0, 200);
          this.saveSongs(cur);
          JsonFile.writeJson('music_recent.json', this.musicRecent);
        }
      }
      // **本端"真的出声过"的事件点**。历史进度的回写以它为闸(见 `playbackStarted`),
      // 所以冷启动预载那一集不会把用户上次听到的位置抹成 0。
      this.playbackStarted = true;
      this.startTicker();
      this.notify();
      return;
    }
    if (state === 'paused') {
      this.loading = false;
      this.isPlaying = false;
      this.stopTicker();
      this.saveProgress();
      if (this.onListenFlush !== null) this.onListenFlush();
      // 快速 pause→resume 时旧 paused 事件可能晚到；只让仍然有效的暂停意图释放会话。
      if (!this.playbackDesiredPlaying) this.deactivateAudioSession();
      this.notify();
      return;
    }
    if (state === 'completed') {
      this.loading = false;
      this.isPlaying = false;
      this.stopTicker();
      const cur = this.current;
      // **直播断流**:AVPlayer 一样会报 completed,但直播没有"自然播完"这回事 ——
      // 这一刻既不能写历史(它会把压根没进历史的直播重新造出来),也不能接下一集。
      // 改成自愈重连:reset + seek 到直播边缘,最多三次 1/2/4 秒退避。
      if (cur !== null && cur.isLive === true) {
        void this.handleLiveInterrupt(p, cur, generation);
        return;
      }
      // 点播的「结束」与直播的「中断」分开记,日志里能一眼分辨(见 handleLiveInterrupt)。
      Log.i('Player', `播放结束 kind=结束 源=completed id=${cur === null ? '' : cur.id} `
        + `rate=${this.playbackRate} currentTime=${p.currentTime} dur=${this.durationMs}`);
      if (cur !== null && this.history !== null && !(GuideEpisode.isGuide(cur.id) || isMusic(cur))) {
        this.history.updatePosition(cur.id, 0, this.durationMs);
        this.history.markPlayed(cur.id, true);
      }
      if (this.onListenFlush !== null) this.onListenFlush();
      const stopAfter = this.sleepEndOfEpisode;
      this.sleepEndOfEpisode = false;
      let continues = false;
      if (!stopAfter) {
        if (this.radioMode) {
          continues = true;
          this.advanceRadio();
        } else if (!isMusic(this.current) && this.userQueue.length > 0) {
          continues = true;
          this.consumeQueueAt(0);
        } else {
          // 上下文队列(点某一集起播的):按**这一列**的模式自动续播。
          // 判据必须走 nextQueueIndex() 而不是自己算 +1 —— 随机模式看的是表指针而不是列表下标
          // (与 Android onEnded 同口径)。而「单曲循环播完自己再来一遍」这条特例**只在
          // 这里的 auto 路径上生效**:手动按下一集要走另一条路(见 advanceQueue)。
          continues = this.advanceQueue(true);
        }
      }
      // 自动续集/用户队列/电台取下一首期间保持会话;只有真正播完或睡眠到集尾才释放。
      if (!continues) {
        this.playbackDesiredPlaying = false;
        this.deactivateAudioSession();
      }
      this.notify();
    }
  }

  /**
   * 直播流收到 `completed` 的处理:**一律按中断算,不按结束算**。
   *
   * 直播没有片尾,AVPlayer 的 completed 只可能是断流(网络抖动 / 源侧切片断档)。
   * 保留 `playbackDesiredPlaying` 与 AudioSession —— 若在这里把它置假,重连那一两秒
   * 的空窗会被系统当成"用户不听了"收回长时任务(同 H125 的交接问题)。
   */
  private async handleLiveInterrupt(p: media.AVPlayer, e: Episode, generation: number): Promise<void> {
    this.stopTicker();
    this.isPlaying = false;
    const range = await this.liveRanges(p);
    // 结束/中断分开记,且把 rate / currentTime / seekableRange / id 一次打全 ——
    // 只有 `直播流结束` 五个字时,根本分不清是正常播完还是断流重试耗尽。
    Log.w('Player', `直播中断 kind=中断 源=completed id=${e.id} rate=${this.playbackRate} `
      + `currentTime=${p.currentTime} seekable=${range.text} `
      + `attempt=${this.liveReconnectAttempts}/${LIVE_RECONNECT_DELAYS_MS.length}`);
    // 取 range 是异步的:期间用户可能按了暂停,那就别再自作主张把他拉回直播。
    if (generation !== this.loadGeneration || this.current === null || this.current.id !== e.id
      || !this.playbackDesiredPlaying || this.released) return;
    if (this.onListenFlush !== null) this.onListenFlush();

    if (this.liveReconnectAttempts >= LIVE_RECONNECT_DELAYS_MS.length) {
      this.liveInterrupted = true;
      this.loading = false;
      this.playbackDesiredPlaying = false;
      this.playbackError = L.s('live_interrupted');
      this.deactivateAudioSession();
      Log.e('Player', `直播重连耗尽 id=${e.id} rate=${this.playbackRate} 等待用户点击重连`);
      this.notify();
      return;
    }

    const attempt = ++this.liveReconnectAttempts;
    const delay = LIVE_RECONNECT_DELAYS_MS[attempt - 1];
    this.loading = true;
    this.notify();
    this.liveReconnectTimer = setTimeout((): void => {
      this.liveReconnectTimer = -1;
      if (generation !== this.loadGeneration || this.released || !this.playbackDesiredPlaying
        || this.current === null || this.current.id !== e.id) return;
      this.playbackError = '';
      this.overrideStart(e, range.edgeMs);   // -1 = 不覆盖,播放器自己落到边缘
      Log.i('Player', `直播自动重连 ${attempt}/3 id=${e.id} delay=${delay}ms edge=${range.edgeMs}`);
      this.startEpisode(e, false);
    }, delay);
  }

  /// 取 seekableRange,给日志和「回到边缘前 3 秒」用。拿不到就回 -1,不强依赖该 API。
  private async liveRanges(p: media.AVPlayer): Promise<LiveRangeInfo> {
    try {
      const ranges: media.Range[] = await p.getSeekableTimeRanges();
      if (ranges.length === 0) return { text: '空', edgeMs: -1 };
      let last = ranges[0];
      for (let i = 1; i < ranges.length; i++) if (ranges[i].max > last.max) last = ranges[i];
      // 直播边缘回退 3 秒,避免刚好卡在最后一个切片的断口上又立刻 completed。
      const edge = Math.max(last.min, last.max - 3000);
      return { text: `[${last.min},${last.max}]`, edgeMs: edge };
    } catch (e) {
      // 该 API 自 API 26 起提供,低版本系统上调用会抛 —— 按"拿不到"降级即可。
      Log.w('Player', `直播 seekableRange 不可用 ${(e as Error).message}`);
      return { text: '不可用', edgeMs: -1 };
    }
  }

  /// 清掉一轮直播的中断态与待执行重连(换集 / 手动重连 / stop 时都要走)。
  private resetLiveReconnect(): void {
    if (this.liveReconnectTimer >= 0) {
      clearTimeout(this.liveReconnectTimer);
      this.liveReconnectTimer = -1;
    }
    this.liveReconnectAttempts = 0;
    this.liveInterrupted = false;
  }

  /// 手动点「重连」:起一轮新的重置 + 回到边缘,次数重新从 0 算。
  private async startLiveReconnect(e: Episode): Promise<void> {
    this.resetLiveReconnect();
    this.playbackError = '';
    const p = this.player;
    let range: LiveRangeInfo = { text: '无播放器', edgeMs: -1 };
    if (p !== null) range = await this.liveRanges(p);
    this.overrideStart(e, range.edgeMs);
    Log.i('Player', `直播手动重连 id=${e.id} seekable=${range.text} edge=${range.edgeMs}`);
    this.startEpisode(e, true);
  }

  /// AudioSession 失败不是媒体源失败,不能为此重置音源并重新下载三次。
  private handleAudioSessionFailure(generation: number): void {
    if (generation <= 0 || generation !== this.loadGeneration) return;
    this.loading = false;
    this.isPlaying = false;
    this.buffering = false;
    this.playbackDesiredPlaying = false;
    this.playbackError = L.s('playback_load_failed');
    this.deactivateAudioSession();
    Log.e('Player', `AudioSession 激活失败 generation=${generation}`);
    this.notify();
  }

  /// 同一代次的 prepare/error/play 失败只处理一次;自动重试始终只有一个待执行任务。
  private handleLoadFailure(e: Episode, generation: number): void {
    if (generation <= 0 || generation !== this.loadGeneration
      || this.current === null || this.current.id !== e.id
      || this.failedGeneration === generation) return;
    this.failedGeneration = generation;
    this.clearFade();
    this.stopTicker();
    this.isPlaying = false;
    this.buffering = false;
    if (this.loadRetries < 3) {
      this.loadRetries += 1;
      this.loading = true;
      Log.w('Player', `加载失败,自动重试 ${this.loadRetries}/3 generation=${generation}`);
      this.retryTimer = setTimeout(() => {
        this.retryTimer = -1;
        if (generation === this.loadGeneration && this.current !== null && this.current.id === e.id) {
          this.startEpisode(e, false);
        }
      }, 800);
    } else {
      this.loading = false;
      this.playbackDesiredPlaying = false;
      this.playbackError = L.s('playback_load_failed');
      this.deactivateAudioSession();
      Log.e('Player', `重试耗尽 generation=${generation},等待用户手动重试`);
    }
    this.notify();
  }

  private cancelLoadRetry(): void {
    if (this.retryTimer >= 0) {
      clearTimeout(this.retryTimer);
      this.retryTimer = -1;
    }
  }

  retry(): void {
    const e = this.current;
    if (e === null) return;
    // 直播的「重试」就是手动重连:次数重新计,并回到直播边缘(能拿到 range 就退 3 秒)。
    if (e.isLive === true) {
      void this.startLiveReconnect(e);
      return;
    }
    this.startEpisode(e, true);
  }

  /**
   * 「用户此刻还想不想听」—— **长时任务(后台保活)的判据**,不是 `isPlaying`。
   *
   * 为什么单开一个方法:自动续集那一跳里旧播放器已经 `completed`(`isPlaying` 掉回 false),
   * 而新音源还在装载,`isPlaying` 要 0.8~1.2 秒之后才重新为真。保活若跟着它抖这一次,
   * 系统就在那段空窗里回收连续任务(实测日志:`resource_schedule_service/CONTINUOUS_TASK:
   * All continuous task has stopped of uid …, so notify related subsystems`),见 H125。
   *
   * `playbackDesiredPlaying` 存的正是"意图"这一位,而且维护得完整:起播置真,
   * 明确暂停 / 播完不再续 / 重试耗尽 / 无音源 才置假 —— 所以它在换集全程为真,
   * 用户按暂停后立刻为假,**不会白占系统资源**。
   */
  wantsPlayback(): boolean {
    return this.isPlaying || this.playbackDesiredPlaying;
  }

  // ── 传输控制 ──

  togglePlayPause(): void {
    // loading 时 isPlaying 还没变成 true,只能按明确意图判断这次点击是暂停还是恢复。
    if (this.loading ? this.playbackDesiredPlaying : this.isPlaying) this.pausePlayback();
    else this.resumePlayback();
  }

  /// 明确暂停动作,重复调用不会反向恢复。公开方法保持 fire-and-forget,供 ArkUI 与 AVSession 同步调用。
  pausePlayback(): void {
    this.playbackDesiredPlaying = false;
    const actionGeneration = ++this.playbackActionGeneration;
    this.playbackActionTask = this.playbackActionTask.then((): Promise<void> => {
      return this.pausePlaybackAsync(actionGeneration);
    });
  }

  /**
   * 播放交接的「让位」:先把声音停掉,再返回**停下来的那一刻**位置。
   *
   * 顺序不能反 —— 先取位置再暂停,交出去的是暂停前那一瞬,接手方跳过去会往回退半秒重听。
   * `pausePlayback()` 是 fire-and-forget,这里要等它落地(`playbackActionTask`)才读位置;
   * 否则读到的是 AVPlayer 还在走的那一帧。与 Android `PlayerController.pauseForHandoff` 同构。
   */
  async pauseForHandoff(): Promise<number | null> {
    if (this.isPlaying || this.playbackDesiredPlaying) {
      this.pausePlayback();
      await this.playbackActionTask.catch((e: Error): void => {
        Log.w('Player', `交接暂停失败 ${e.message}`);
      });
    }
    const paused = this.player;
    if (this.playbackDesiredPlaying || !paused || paused.state !== 'paused') return null;
    const ms = paused.currentTime;
    return Number.isFinite(ms) && ms >= 0 ? ms : Math.max(0, this.positionMs);
  }

  private async pausePlaybackAsync(actionGeneration: number): Promise<void> {
    if (actionGeneration !== this.playbackActionGeneration) return;
    const p = this.player;
    if (p === null || p.state !== 'playing') {
      this.deactivateAudioSession();
      return;
    }
    try {
      await p.pause();
      // resume 可能在 pause 的 Promise 返回前已经排队；旧暂停动作不能撤销新的恢复会话。
      if (actionGeneration === this.playbackActionGeneration && !this.playbackDesiredPlaying) {
        this.deactivateAudioSession();
      }
    } catch (e) {
      Log.w('Player', `暂停失败 ${(e as Error).message}`);
    }
  }

  /// 明确恢复动作,重复调用只会确认会话仍激活,不会反向暂停。
  resumePlayback(): void {
    this.playbackDesiredPlaying = true;
    const actionGeneration = ++this.playbackActionGeneration;
    // prepare 尚未完成时只更新意图；prepared 回调会按最新意图激活会话并起播。
    if (this.loading) return;
    if (this.playbackError.length > 0) {
      this.retry();
      return;
    }
    this.playbackActionTask = this.playbackActionTask.then((): Promise<void> => {
      return this.resumePlaybackAsync(actionGeneration);
    });
  }

  private async resumePlaybackAsync(actionGeneration: number): Promise<void> {
    if (actionGeneration !== this.playbackActionGeneration) return;
    const p = this.player;
    if (p === null) {
      const cur = this.current;
      if (cur !== null) this.retry();
      return;
    }
    const generation = this.sourceGeneration;
    try {
      const sessionGeneration = await this.activateAudioSession();
      // AudioSession 激活返回时重新确认播放器、音源和明确动作仍是发起恢复时的对象与代次。
      if (actionGeneration !== this.playbackActionGeneration
        || generation <= 0 || generation !== this.loadGeneration || this.sourceGeneration !== generation
        || this.released || this.player !== p || !this.playbackDesiredPlaying
        || sessionGeneration !== this.audioSessionGeneration || !this.audioSessionDesiredActive) return;
      if (!this.isAudioSessionReady(sessionGeneration)) {
        this.handleAudioSessionFailure(generation);
        return;
      }
      if (p.state !== 'playing') await p.play();
      if (actionGeneration !== this.playbackActionGeneration
        || generation !== this.loadGeneration || this.sourceGeneration !== generation
        || this.released || this.player !== p || !this.playbackDesiredPlaying
        || sessionGeneration !== this.audioSessionGeneration || !this.audioSessionDesiredActive) {
        if (!this.audioSessionDesiredActive && this.player === p && p.state === 'playing') await p.pause();
        return;
      }
      this.applyRate(p, this.speed);
    } catch (e) {
      Log.w('Player', `恢复播放失败 ${(e as Error).message}`);
      const cur = this.current;
      if (cur !== null) this.handleLoadFailure(cur, generation);
    }
  }

  seekTo(ms: number): void {
    const p = this.player;
    if (p === null) return;
    // 直播流没有时间轴:界面上进度条已被 LIVE 标识替掉,但锁屏/耳机/控制中心的
    // 快进键仍可能打到这里。对无时长的流 seek 过去只会让播放器重新缓冲,
    // 用户看到的是"按了一下就卡住"——直接忽略。
    const cur = this.current;
    if (cur !== null && cur.isLive === true && this.durationMs <= 0) return;
    const t = Math.max(0, ms);
    try {
      p.seek(t, media.SeekMode.SEEK_PREV_SYNC);
    } catch (e) {
      Log.w('Player', `seek 失败 ${(e as Error).message}`);
      return;
    }
    this.clock.positionMs = t;
    // seek 后把基线推到新位置,避免跳变被计入收听
    this.clock.countedPosMs = t;
    // seek 是"位置突变",必须 notify:锁屏/控制中心的进度只靠这一下纠偏
    this.notify();
  }

  seekBy(delta: number): void {
    this.seekTo(this.positionMs + delta);
  }

  skipForward(): void {
    this.seekBy((this.settings === null ? 30 : this.settings.skipForwardSec) * 1000);
  }

  skipBackward(): void {
    this.seekBy(-((this.settings === null ? 10 : this.settings.skipBackSec) * 1000));
  }

  setSpeed(s: number): void {
    const cur = this.current;
    // 直播入口也要拦:即使从系统控制调进来,也只忽略请求、不改写用户倍速偏好。
    // 实际生效值仍是 playbackRate=1.0(起播时已锁),点播切回来继续用原来的偏好。
    if (cur !== null && (cur.isLive === true || isMusic(cur))) {
      Log.i('Player', `直播忽略倍速请求 id=${cur.id} 请求=${s} 实际=1.0`);
      return;
    }
    this.speed = s;
    const p = this.player;
    if (p !== null && this.isPlaying) this.applyRate(p, s);
    this.notify();
  }

  /// 设置倍速。AVPlayer 只有播放态允许 setPlaybackRate,状态切换中不发无效操作。
  private applyRate(p: media.AVPlayer, rate: number): void {
    // 直播流一律**不发** setPlaybackRate:AVPlayer 对直播回 `Operate Not Permit: The stream is live
    // stream, not support rate`,而那是走 `error` 事件的 —— try/catch 拦不住,会让 handleLoadFailure
    // 把一路本来播得好好的流当成装载失败、每 0.8 秒重建一次(实测 HLS 电台连打六代)。见 H239。
    // 但速率不能"靠 AVPlayer 默认值":显式把状态字段锁成 1.0,日志里也读得出真实值。
    const cur = this.current;
    if (cur !== null && cur.isLive === true) {
      this.playbackRate = 1.0;
      Log.i('Player', `直播倍速锁定 id=${cur.id} rate=1.0 currentTime=${p.currentTime}`);
      return;
    }
    if (p.state !== 'playing') return;
    try {
      const effective = isMusic(cur) ? 1.0 : rate;
      p.setPlaybackRate(effective);
      this.playbackRate = effective;
    } catch (e) {
      Log.w('Player', `设置倍速失败 ${(e as Error).message}`);
    }
  }

  // ── 队列导航 ──

  /**
   * 当前播放模式下,上下文队列里**手动下一集**要去的下标;没有下一集返回 -1(调用方就此停下)。
   *
   * 顺序与单曲循环在这里是同一个走法:按下「下一集」就是要换一首,原地重播当前这集会被读成按钮坏了。
   * 「单曲循环播完自己再来一遍」那条特例只在 `advanceQueue` 的 `auto` 路径上生效。
   * (这里也不再有任何"列表循环"的回绕分支 —— 那个模式在 2026-09-28 被单曲循环替掉了,见 H118。)
   */
  private nextQueueIndex(): number {
    if (this.playMode === PlayMode.SHUFFLE) {
      return this.shufflePos >= 0 && this.shufflePos < this.shuffleOrder.length - 1
        ? this.shuffleOrder[this.shufflePos + 1] : -1;
    }
    return this.queueIndex >= 0 && this.queueIndex < this.queue.length - 1 ? this.queueIndex + 1 : -1;
  }

  /** 当前播放模式下,上下文队列里的上一集下标;没有返回 -1(随机沿随机表回退)。 */
  private prevQueueIndex(): number {
    if (this.playMode === PlayMode.SHUFFLE) {
      return this.shufflePos > 0 ? this.shuffleOrder[this.shufflePos - 1] : -1;
    }
    const i = this.queueIndex - 1;
    return i >= 0 && i < this.queue.length ? i : -1;
  }

  /** 按当前模式重洗随机表:正在播的这一集钉在第一位,其余打乱。 */
  private rebuildShuffleOrder(): void {
    const rest: number[] = [];
    for (let i = 0; i < this.queue.length; i++) if (i !== this.queueIndex) rest.push(i);
    for (let i = rest.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      const t = rest[i];
      rest[i] = rest[j];
      rest[j] = t;
    }
    this.shuffleOrder = [this.queueIndex].concat(rest);
    this.shufflePos = 0;
  }

  /** 丢掉随机表(切出随机模式、或队列整个换掉时)。留着过期表会让下标指到别的列表。 */
  private clearShuffleOrder(): void {
    this.shuffleOrder = [];
    this.shufflePos = -1;
  }

  /**
   * 沿当前播放模式走到队列的下一集并播它;走到头(顺序播完 / 随机走完表)返回 false,由调用方停下。
   *
   * @param auto 只有「本集自然播完」这条路径传真。**单曲循环只在自动推进时原地重播**;
   *   手动按「下一集」不传,于是走 `nextQueueIndex` 的顺序口径。
   *   注意这等于承认「单曲队列 + 单曲循环 = 这一集无限重播」—— 那正是这个模式的名字。
   *   (列表循环时代刻意躲开的正是它:那时无条件回绕会让"从接下来播放里点一行"
   *   这种单曲队列无限重播,而用户要循环的是他点过播放按钮的那个列表。换成语义明确的
   *   「单曲循环」之后,这条特例不再需要 —— 见本文件 ordinal 1 含义变更那段。)
   *   重播从 0 开始是自然的:`completed` 里先把历史进度写回 0,再走这条路径(见 `positionFor`)。
   */
  private advanceQueue(auto: boolean = false): boolean {
    if (auto && this.playMode === PlayMode.REPEAT_ONE) {
      if (this.queue.length === 0) return false;
      Log.i('Player', `advanceQueue repeat-one index=${this.queueIndex}`);
      this.updateNavFlags();
      this.startEpisode(this.queue[this.queueIndex], true);
      return true;
    }
    const ni = this.nextQueueIndex();
    if (ni < 0) return false;
    if (this.playMode === PlayMode.SHUFFLE) this.shufflePos++;
    this.queueIndex = ni;
    this.updateNavFlags();
    this.startEpisode(this.queue[this.queueIndex], true);
    return true;
  }

  /**
   * 上下文补全:队列里只有正在播的这一集时,顺手把**同一个节目的缓存列表**接上。
   *
   * 为什么需要(2026-11-12 用户报「卡片上点上一首下一首没反应」):`play(e)` 的队列**刻意**
   * 只放这一集(`playAt` 的注释写清了理由),而冷启动恢复、卡片起播、发现页「继续收听」
   * 这类单集入口都走它。于是 `prevQueueIndex()` 恒为 -1 —— 卡片的键点得到、`call` 也送到了,
   * 播放器却无路可走,表现与"没反应"完全一样。真机上那一刻的 `playback_state.json`
   * 是 `context.length=1`,而同一个节目的 `feed_cache.json` 里躺着 50 集。
   *
   * 只读**本地频道缓存**,不联网:卡片按一下不该触发 RSS 请求。缓存里没有这个节目、
   * 或者当前这集已被缓存淘汰时返回 false,走法与以前一致(没有上一集/下一集)。
   *
   * 已有多集上下文时什么都不做 —— 那一列是用户起播时点的那一列,不能被这里的缓存替换掉。
   *
   * ⚠️ 参数是**显式传进来的那一集**,不是 `this.current`:冷启动恢复时 `this.current`
   * 要到末尾 `startEpisode` 才落下来,读字段会让补全在恢复路径上静默失效
   * (2026-11-12 第一版就这么写错,日志里 `ctx=1@0` 一条补全都没有)。
   */
  private expandContextFromFeed(e: Episode | null): boolean {
    if (this.queue.length > 1) return true;
    if (e === null || e.feedUrl.length === 0 || this.feedEpisodes === null) return false;
    const list = this.feedEpisodes(e.feedUrl);
    if (list.length <= 1) return false;
    let idx = -1;
    for (let i = 0; i < list.length; i++) if (list[i].id === e.id) { idx = i; break; }
    if (idx < 0) return false;
    this.queue = list;
    this.queueIndex = idx;
    // 随机模式要按新队列重洗(正在播的这一集钉在第一位,与 rebuildShuffleOrder 的口径一致)
    if (this.playMode === PlayMode.SHUFFLE) this.rebuildShuffleOrder(); else this.clearShuffleOrder();
    Log.i('Player', `上下文补全 ctx=${list.length}@${idx} feed='${e.feedUrl}'`);
    return true;
  }

  next(): void {
    if (this.radioMode) {
      if (this.radioPos >= 0 && this.radioPos < this.radioHistory.length - 1) {
        this.radioPos += 1;
        this.updateNavFlags();
        this.startEpisode(this.radioHistory[this.radioPos], true);
      } else {
        this.advanceRadio();
      }
      return;
    }
    if (!isMusic(this.current) && this.userQueue.length > 0) {
      this.consumeQueueAt(0);
      return;
    }
    if (this.expandContextFromFeed(this.current)) this.updateNavFlags();
    this.advanceQueue();
  }

  previous(): void {
    if (this.radioMode) {
      if (this.radioPos > 0) {
        this.radioPos -= 1;
        this.updateNavFlags();
        this.startEpisode(this.radioHistory[this.radioPos], true);
      }
      return;
    }
    if (this.expandContextFromFeed(this.current)) this.updateNavFlags();
    const pi = this.prevQueueIndex();
    if (pi < 0) return;
    if (this.playMode === PlayMode.SHUFFLE) this.shufflePos--;
    this.queueIndex = pi;
    this.updateNavFlags();
    this.startEpisode(this.queue[this.queueIndex], true);
  }

  // ── 播放模式 ──

  /** 顺序 → 单曲循环 → 随机 → 顺序。某一列右端那颗模式按钮点一下,就走这一列自己的那一格。 */
  cyclePlayMode(tag: string): void {
    // 表而不是 `playMode + 1`:ArkTS 对枚举做算术要显式转 number,而这张表顺带
    // 就是"模式的顺序"这件事的唯一出处(图标顺序、文案顺序都按它读)。
    const modes: PlayMode[] = [PlayMode.SEQUENTIAL, PlayMode.REPEAT_ONE, PlayMode.SHUFFLE];
    let i = 0;
    const cur = this.modeFor(tag);
    for (let k = 0; k < modes.length; k++) if (modes[k] === cur) i = k;
    this.setPlayModeFor(tag, modes[(i + 1) % modes.length]);
  }

  /**
   * 设定**某一列**的播放模式并落盘。
   *
   * 只有改的正是**正在播那一列**时才当场生效;改别的列只是记下它以后的走法 ——
   * 否则「看着收藏但正在播最新」时点一下就把正在播的走法改掉了,那才是真的串。
   */
  setPlayModeFor(tag: string, mode: PlayMode): void {
    if (this.settings !== null) this.settings.setPlayModeFor(tag, modeOrdinal(mode));
    this.refreshPlayModes();
    Log.i('Player', `playMode tag='${tag}' -> ${modeName(mode)}`
      + `${tag === this.activeListTag ? ' (生效)' : ` (未生效:正在播 '${this.activeListTag}')`}`);
    if (tag === this.activeListTag) this.applyPlayMode(mode);
  }

  /**
   * 让某个模式**当场生效**:切进随机要重洗一次表并把当前集钉在第一位
   * (否则从顺序切进随机后「下一集」还按列表顺序走,等于没切);切出随机则丢掉表。
   * 落盘不在这里 —— 模式按列存,见 `setPlayModeFor`。
   */
  private applyPlayMode(mode: PlayMode): void {
    this.playMode = mode;
    if (mode === PlayMode.SHUFFLE) this.rebuildShuffleOrder(); else this.clearShuffleOrder();
    this.updateNavFlags();
  }

  enqueue(e: Episode): void {
    if (this.userQueue.some((x: Episode) => x.id === e.id)) return;
    this.userQueue = this.userQueue.concat([e]);
    this.updateNavFlags();
    this.persistState();
  }

  /**
   * 批量入队:整批**一次去重、一次换数组、一次落盘**,返回真正新增的条数。
   *
   * ⚠️ **调用方不许用 `episodes.forEach(e => this.enqueue(e))` 代替这一条。**
   * 单条那版每次调用都同步落一次盘(`persistState` → `PlaybackStateStore.save` →
   * `JsonFile.writeJson` → `fs.writeSync`,那里是**故意不去抖**的),而「全选」一列
   * 是几千条:Android 侧第一版就写成逐条循环,实测把主线程占到 **ANR**
   * (`Waited 5006ms for MotionEvent`),读数与根因见 `docs/TROUBLESHOOTING.md` H186。
   * 这一版整批只做一次数组替换 + 一次写盘,量级差在「次数」而不是「每次成本」——
   * 与硬规矩 6 的算法同一条。
   *
   * 返回值是**新增数**不是**入参条数**:队列按 id 去重且对重复项静默忽略,而队列内容在
   * 「待播」那一页、当前列表里看不见 —— 提示若报勾选的条数就是一句谎话(见 H185)。
   */
  enqueueAll(episodes: Episode[]): number {
    const seen = new Set<string>();
    this.userQueue.forEach((x: Episode) => { seen.add(x.id); });
    const fresh: Episode[] = [];
    episodes.forEach((e: Episode) => {
      if (!seen.has(e.id)) { seen.add(e.id); fresh.push(e); }
    });
    // 日志无条件打:`added=0` 正是「全选一列但整列都已在待播里」那一轮,装机要靠这行判"没加"还是"加了 0 条"
    Log.i('Queue', `enqueueAll added=${fresh.length} of=${episodes.length} size=${this.userQueue.length + fresh.length}`);
    if (fresh.length === 0) return 0;
    this.userQueue = this.userQueue.concat(fresh);
    this.updateNavFlags();
    this.persistState();
    return fresh.length;
  }

  playNext(e: Episode): void {
    const rest = this.userQueue.filter((x: Episode) => x.id !== e.id);
    this.userQueue = [e].concat(rest);
    this.updateNavFlags();
    this.persistState();
  }

  removeFromQueue(id: string): void {
    this.userQueue = this.userQueue.filter((x: Episode) => x.id !== id);
    this.updateNavFlags();
    this.persistState();
  }

  // ── 随机 / 情境电台 ──

  startRadio(next: () => Promise<Episode | null>): void {
    Log.i('Radio', '开台');
    this.radioGeneration++;
    this.radioAdvancing = false;
    this.radioNext = next;
    this.radioHistory = [];
    this.radioPos = -1;
    this.radioMode = true;
    this.updateNavFlags();
  }

  stopRadio(): void {
    if (this.radioMode) Log.i('Radio', `停台 历史=${this.radioHistory.length}`);
    this.radioGeneration++;
    this.radioAdvancing = false;
    this.radioNext = null;
    this.radioMode = false;
    this.updateNavFlags();
  }

  /**
   * 关闭播放条(迷你条上那枚 X):停止播放并清掉「正在播」的上下文。
   * 语义与 Android / macOS 的 `close` 同一条 —— current 置空(迷你条与让位量的显隐门),
   * 上下文队列清掉,**userQueue 保留**(用户排的队是用户数据,持久化写「无 current、
   * 留 upNext」而不是 `PlaybackStateStore` 的清空),下次起播任何一集条子照常回来。
   *
   * [loadGeneration] 必须先加:装载是异步的,不废掉在途那一代,晚到的完成回调会把
   * `current` 又设回去 —— 用户眼里的"关掉了又自己冒出来"。AVPlayer 只 stop 不 release:
   * 下次 startEpisode 本来就重新 setSource+prepare,release 会让重建路径多一条。
   */
  forgetMusic(name: string): void {
    this.musicRecent = this.musicRecent.filter((n: string) => n !== name);
    JsonFile.writeJson('music_recent.json', this.musicRecent);
    const id = 'local-music:' + name;
    if (this.current?.id === id) { this.close(); return; }
    const index = this.queue.findIndex((e: Episode) => e.id === id);
    if (index < 0) return;
    this.queue = this.queue.filter((e: Episode) => e.id !== id);
    if (index < this.queueIndex) this.queueIndex--;
    if (this.playMode === PlayMode.SHUFFLE) this.rebuildShuffleOrder();
    this.updateNavFlags();
  }

  // 捕获完整来源列表，保留曲目原来的位置。新起播会递增代次，旧撤销不能覆盖新播放。
  closeWithUndo(): () => void {
    const item = this.current;
    const source = item === null ? null : this.queueContext().snapshot(item);
    const tag = this.activeListTag;
    const position = this.pendingDisplayMs >= 0 ? this.pendingDisplayMs : this.positionMs;
    const playing = this.isPlaying;
    this.close();
    const generation = this.loadGeneration;
    return (): void => {
      if (this.released || item === null || this.current !== null || generation !== this.loadGeneration) return;
      if (source === null || !this.permitsModule(item)) return;
      this.queue = source.episodes;
      this.queueIndex = source.index;
      this.activeListTag = tag;
      const mode = this.modeFor(tag);
      if (mode === PlayMode.SHUFFLE && source.cursor >= 0) {
        this.playMode = mode;
        this.shuffleOrder = source.shuffle;
        this.shufflePos = source.cursor;
      } else {
        this.applyPlayMode(mode);
      }
      this.updateNavFlags();
      if (!item.isLive) this.overrideStart(item, position);
      this.startEpisode(item, true, playing);
    };
  }

  close(): void {
    Log.i('Player', `close id=${this.current === null ? '-' : this.current.id}`);
    if (this.radioMode) this.stopRadio();
    this.cancelSleep();
    this.loadGeneration++;
    this.playbackDesiredPlaying = false;
    this.playbackActionGeneration++;
    const p = this.player;
    if (p !== null && p.state !== 'idle') {
      p.stop().catch((e: Object): void => Log.w('Player', `close 时 stop 失败 ${e}`));
    }
    this.current = null;
    this.startMsOverride = -1;
    this.queue = [];
    this.queueIndex = 0;
    this.isPlaying = false;
    this.buffering = false;
    this.loading = false;
    this.playbackError = '';
    this.stopTicker();
    this.deactivateAudioSession();
    this.updateNavFlags();
    this.persistState();
    this.notify();
  }

  /// 地区改变时只丢弃电台前后导航,当前音频与普通收听历史不受影响。
  resetRadioHistory(): void {
    this.radioHistory = [];
    this.radioPos = -1;
    this.updateNavFlags();
  }

  /// 播放电台抓到的一集(记入电台历史,便于「上一首」回看)。
  playRadioEpisode(e: Episode): void {
    this.radioHistory.push(e);
    if (this.radioHistory.length > this.radioHistoryCap) this.radioHistory.shift();
    this.radioPos = this.radioHistory.length - 1;
    this.updateNavFlags();
    this.startEpisode(e, true);
  }

  /// 本集播完:抓下一首;抓不到则自动停台。
  /// 单飞:快速连点「下一首」会并发进来多个,只让第一个真正抓源,
  /// 否则后到的 null 结果会把前一个成功请求刚开的台停掉(见 H74)。
  private async advanceRadio(): Promise<void> {
    if (this.radioAdvancing) return;
    const next = this.radioNext;
    if (next === null) {
      this.playbackDesiredPlaying = false;
      this.deactivateAudioSession();
      return;
    }
    this.radioAdvancing = true;
    const generation = this.radioGeneration;
    Log.i('Radio', '抓下一首…');
    try {
      const e = await next();
      if (generation !== this.radioGeneration || !this.radioMode || this.radioNext !== next) return;
      if (e !== null) this.playRadioEpisode(e);
      else {
        Log.w('Radio', '无下一首,停台');
        this.stopRadio();
        this.playbackDesiredPlaying = false;
        this.deactivateAudioSession();
      }
    } catch (e) {
      if (generation !== this.radioGeneration || !this.radioMode || this.radioNext !== next) return;
      Log.w('Radio', `抓下一首失败 ${(e as Error).message}`);
      this.stopRadio();
      this.playbackDesiredPlaying = false;
      this.deactivateAudioSession();
    } finally {
      if (generation === this.radioGeneration) this.radioAdvancing = false;
    }
  }

  /// 队列内重排(上移/下移)。
  moveInQueue(from: number, to: number): void {
    const n = this.userQueue.length;
    if (from < 0 || from >= n || to < 0 || to >= n || from === to) return;
    const next = this.userQueue.slice();
    const item = next.splice(from, 1)[0];
    next.splice(to, 0, item);
    this.userQueue = next;
    this.updateNavFlags();
    this.persistState();
  }

  clearQueue(): void {
    if (this.userQueue.length === 0) return;
    this.userQueue = [];
    this.updateNavFlags();
    this.persistState();
  }

  private queueContext(): QueueContext {
    return new QueueContext(this.queue, this.queueIndex, this.shuffleOrder, this.shufflePos);
  }

  canPreviewContinuation(): boolean {
    return this.current !== null && this.current.isLive !== true && !isMusic(this.current);
  }

  continuationLabel(): string {
    if (this.radioMode) return L.s('queue_smart');
    if (this.playMode === PlayMode.REPEAT_ONE) {
      const repeat = this.userQueue.length > 0 ? this.userQueue[this.userQueue.length - 1] : this.current;
      if (repeat !== null) return L.s('queue_repeat') + ' · ' + repeat.title;
    }
    const next = this.queueContext().following(this.userQueue);
    if (next === null) return L.s('queue_end');
    let source = L.s('queue_origin');
    if (this.activeListTag === 'inbox') source = L.s('nav_feed');
    if (this.activeListTag === 'fav') source = L.s('lib_favorites');
    if (this.activeListTag === 'dl') source = L.s('lib_downloads');
    return source + ' · ' + (this.playMode === PlayMode.SHUFFLE ? L.s('queue_shuffle') : next.title);
  }

  private consumeQueueAt(index: number): void {
    const e = this.userQueue[index];
    if (!e) return;
    this.userQueue = this.userQueue.filter((x: Episode) => x.id !== e.id);
    if (!this.canPreviewContinuation() || this.radioMode) {
      if (this.radioMode) this.stopRadio();
      this.queue = [e];
      this.queueIndex = 0;
      this.activeListTag = '';
      this.applyPlayMode(this.modeFor(''));
    } else {
      const inserted = this.queueContext().inserting(e);
      this.queue = inserted.episodes;
      this.queueIndex = inserted.index;
      this.shuffleOrder = inserted.shuffle;
      this.shufflePos = inserted.cursor;
    }
    Log.i('Player', `play from userQueue id=${e.id} remaining=${this.userQueue.length}`);
    this.updateNavFlags();
    this.startEpisode(e, true);
  }

  /// 点击队列中的单集直接跳播:从队列摘出立即播放,剩余顺序不动。
  playFromQueue(id: string): void {
    this.consumeQueueAt(this.userQueue.findIndex((x: Episode) => x.id === id));
  }

  private updateNavFlags(): void {
    if (this.radioMode) {
      this.hasPrev = this.radioPos > 0;
      this.hasNext = true;   // 在台永远有下一首(现抓)
    } else {
      // 用户队列非空,或上下文队列在**当前播放模式**下还有后续,都算「有下一集」。
      // 必须走 nextQueueIndex():随机模式看的是表指针而不是列表下标。
      // 而**单曲循环不影响这个判据** —— 它只改自动续播那条路(见 advanceQueue 的 auto):
      // 手动按「下一集」播到列表末尾就是没有下一集,按钮该灰,原地重播不算"还有下一集"。
      this.hasPrev = this.prevQueueIndex() >= 0;
      this.hasNext = (!isMusic(this.current) && this.userQueue.length > 0) || this.nextQueueIndex() >= 0;
    }
    this.notify();
  }

  // ── 睡眠定时 ──

  private sleepDeadline: number = 0;

  extendSleep(): void {
    const now = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
    if (!this.sleepTimed || this.sleepDeadline <= now) return;
    this.sleepDeadline += 300000;
    this.clock.sleepRemainingMs = Math.ceil((this.sleepDeadline - now) / 1000) * 1000;
    this.player?.setVolume(1.0);
  }

  setSleepTimer(minutes: number): void {
    this.sleepEndOfEpisode = false;
    this.clock.sleepRemainingMs = minutes * 60000;
    this.sleepDeadline = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP) + this.clock.sleepRemainingMs;
    this.player?.setVolume(1.0);
    this.sleepTimed = true;
    this.startSleepTicker();
    this.notify();
  }

  setSleepEndOfEpisode(): void {
    this.clearSleepTicker();
    this.clock.sleepRemainingMs = 0;
    this.sleepTimed = false;
    this.sleepEndOfEpisode = true;
    this.player?.setVolume(1.0);
    this.notify();
  }

  cancelSleep(): void {
    this.clearSleepTicker();
    this.clearFade();
    this.clock.sleepRemainingMs = 0;
    this.sleepTimed = false;
    this.sleepEndOfEpisode = false;
    const p = this.player;
    if (p !== null) p.setVolume(1.0);
    this.notify();
  }

  private startSleepTicker(): void {
    this.clearSleepTicker();
    this.sleepTimer = setInterval(() => {
      const now = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
      const remain = Math.ceil((this.sleepDeadline - now) / 1000) * 1000;
      if (remain <= 0) {
        this.clock.sleepRemainingMs = 0;
        this.sleepTimed = false;
        const p = this.player;
        if (p !== null) p.setVolume(1.0);
        this.pausePlayback();
        this.clearSleepTicker();
        // 只有"到点"这一格需要通知:标志位翻了,那颗 chip 要从倒计时切回静态文案。
        // 中间的每一秒**不 notify** —— 那正是本方法以前每秒整页重建的来源(H64 同族)。
        this.notify();
      } else {
        this.clock.sleepRemainingMs = remain;
        // 最后 8 秒线性渐弱
        if (remain <= this.sleepFadeMs) {
          const p = this.player;
          if (p !== null) p.setVolume(remain / this.sleepFadeMs);
        }
      }
    }, 1000);
  }

  private clearSleepTicker(): void {
    if (this.sleepTimer >= 0) {
      clearInterval(this.sleepTimer);
      this.sleepTimer = -1;
    }
  }

  // ── 淡入(50ms 步进软件调音量,与两端一致)──

  private fadeVolume(target: number, durationMs: number, generation: number): void {
    this.clearFade();
    const steps = Math.max(1, Math.floor(durationMs / 50));
    let i = 0;
    this.fadeTimer = setInterval(() => {
      if (generation !== this.loadGeneration) {
        this.clearFade();
        return;
      }
      const p = this.player;
      if (p === null || (p.state !== 'prepared' && p.state !== 'playing'
        && p.state !== 'paused' && p.state !== 'completed')) {
        this.clearFade();
        return;
      }
      i += 1;
      const f = Math.min(1, i / steps);
      try {
        p.setVolume(target * f);
      } catch (e) {
        Log.w('Player', `淡入失败 ${(e as Error).message}`);
        this.clearFade();
        return;
      }
      if (i >= steps) this.clearFade();
    }, 50);
  }

  private clearFade(): void {
    if (this.fadeTimer >= 0) {
      clearInterval(this.fadeTimer);
      this.fadeTimer = -1;
    }
  }

  // ── 500ms ticker:进度落盘 + 收听时长计数 ──

  /**
   * 这里**刻意不 notify**。
   *
   * 原先每 500ms notify 一次,用来驱动界面进度刷新 —— 但 notify 会把 `Index` 的
   * `@State tick` +1,那是整棵树的重建,而且还顺带每 500ms 往 AVSession 推一次状态
   * (日志里伴随 `syncExecutor timeout`)。进度改由各界面按需轮询 `clock` 之后,
   * 这一跳就没有消费者了:notify 只留给**真实状态变化**(播放/暂停/换集/seek/倍速/缓冲/时长)。
   */
  private startTicker(): void {
    this.stopTicker();
    this.tickTimer = setInterval(() => {
      const p = this.player;
      if (p === null) return;
      this.countListening();
      this.clock.ticks += 1;
      if (this.clock.ticks % 10 === 0) this.saveProgress();   // 约每 5 秒
      // 卡片进度约每 5 秒推一次(节流在 WidgetUpdater 里;这里 10 tick × 500ms)。
      // 与落盘错开半个周期(ticks % 10 === 5):进度 5 秒落一次、卡片 5 秒推一次,
      // 同一 tick 推会读到刚排队还没落盘的那一份,卡片永远落后一跳。
      if (this.clock.ticks % 10 === 5) this.refreshWidget(false);
    }, 500);
  }

  private stopTicker(): void {
    if (this.tickTimer >= 0) {
      clearInterval(this.tickTimer);
      this.tickTimer = -1;
    }
  }

  private saveProgress(): void {
    const e = this.current;
    if (e === null || this.history === null) return;
    // 引导音频不写历史:playEpisode 已跳过 record,这里若还写就会又建出一条
    if (GuideEpisode.isGuide(e.id) || isMusic(e)) return;
    // 直播流同样不写(理由见 commitAndPlay 里那次 record 的注释)
    if (e.isLive === true) return;
    // **这一集在本会话里真的播出过声音,才允许回写进度**(H129)。
    // 1.0.4 起冷启动会预载上次那一集,于是"有 current"先于"播过"而存在:
    // 少了这道闸,预载后任何一次 paused 事件或 ticker 都会拿 positionMs(那一刻可能是 0)
    // 去覆盖历史进度 —— 用户上次听到的位置被静默抹成 0:00,而界面上看不出任何异常。
    if (!this.playbackStarted) return;
    this.history.updatePosition(e.id, Math.max(0, this.positionMs), Math.max(0, this.durationMs));
  }

  /// 累计"实际播放过的内容毫秒":同一集 + 播放中 + 增量 ∈[1,3000]ms。
  /// 快进/快退的大跳变与暂停自然被剔除;倍速下按内容时长计。
  private countListening(): void {
    const e = this.current;
    if (e === null) {
      this.clock.countedEpId = '';
      return;
    }
    if (GuideEpisode.isGuide(e.id) || isMusic(e)) return;   // 引导音频不计时长
    if (e.isLive === true) return;            // 直播流也不计:它的"内容时长"是无限的
    if (e.id === this.clock.countedEpId) {
      const delta = this.positionMs - this.clock.countedPosMs;
      if (this.isPlaying && delta >= 1 && delta <= 3000 && this.onListened !== null) {
        this.onListened(e, delta);
      }
    }
    this.clock.countedPosMs = this.positionMs;
    this.clock.countedEpId = e.id;
  }

  /// 关闭上一次本地播放的文件句柄(换源/释放时必须调,否则 fd 泄漏)。
  private closeLocalFile(): void {
    const f = this.localFile;
    this.localFile = null;
    if (f !== null) {
      try {
        fs.closeSync(f);
      } catch (e) {
        // 忽略
      }
    }
  }

  private notify(): void {
    if (this.onStateChanged !== null) this.onStateChanged();
    // 真实状态变化(播放/暂停/换集/seek)立刻排一次卡片推送,口径同 Android WidgetRefresh。
    this.refreshWidget(true);
  }

  /**
   * 桌面卡片的数据推送。`settings` 还没注入(冷启动最开始那几次 notify)时跳过 ——
   * 卡片要的深浅档位就在 settings 里,而 AppContainer 装好之后必然还有一次状态回调。
   */
  private refreshWidget(force: boolean): void {
    // 卡片上的播放/暂停键要画哪一个:这一位不够格进 `playback_state.json`(与另两端共用的格式),
    // 单独落一份极小的 `widget_state.json`;`writePlaying` 自己去重,播放中每 5 秒这次调用不会写盘。
    // 用「意图」而不是 `isPlaying`:装载到一半时后者还是 false,而用户刚刚按下的明明是"播"。
    WidgetRuntime.writePlaying(this.playbackDesiredPlaying);
    const s = this.settings;
    if (s === null) return;
    WidgetUpdater.request(s, force);
  }

  async release(): Promise<void> {
    this.released = true;
    this.playbackDesiredPlaying = false;
    this.loadGeneration += 1;
    this.playbackActionGeneration += 1;
    this.sourceGeneration = 0;
    this.failedGeneration = -1;
    this.cancelLoadRetry();
    this.resetLiveReconnect();
    this.stopTicker();
    this.clearFade();
    this.clearSleepTicker();
    this.loading = false;
    this.buffering = false;
    try {
      await this.loadTask;
      await this.playbackActionTask;
      let p = this.player;
      const creating = this.playerCreation;
      if (p === null && creating !== null) p = await creating;
      this.playerCreation = null;
      this.player = null;
      this.closeLocalFile();
      if (p !== null) {
        try {
          this.unbindSourceEvents(p);
          p.off('timeUpdate');
          await p.release();
        } catch (e) {
          // 忽略
        }
      }
    } finally {
      // 不论播放器释放是否成功,最终都要让串行状态机收敛到「无 AudioSession」。
      this.deactivateAudioSession();
      const task = this.audioSessionTask;
      await task;
    }
  }
}
