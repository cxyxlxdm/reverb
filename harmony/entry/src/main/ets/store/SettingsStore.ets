import i18n from '@ohos.i18n';
import { Prefs } from './Prefs';
import { JsonFile } from './JsonFile';
import { Log } from '../util/Logger';

export interface WidgetContentPolicy {
  enabled: boolean;
  revision: number;
}

/// 应用设置。与 Android SettingsStore / macOS SettingsStore 的键位对齐。
/// 用 @Observed 让界面直接观察;每个 setter 立即落盘。
@Observed
export class SettingsStore {
  /**
   * 隐私政策版本。**政策有实质性变更时把这个数 +1**,所有用户会再看一次同意页。
   * 与 Android 的 SettingsStore.PRIVACY_VERSION **保持同步**。
   *
   * 什么算"实质性变更":新增/变更网络访问地址、新增权限、改变数据的收集或用途、
   * 新增会外发数据的功能。纯措辞润色不必 +1。
   *
   * 变更历史:
   *   1 = 首个版本(2026-08)。
   *   2 = 2026-10(应随 1.0.5 与另两端同步**未跟进**,本端实际一直停在 1 —— 见下)。
   *   3 = 2026-10-29(随 1.0.6)。新增网络访问地址:视频站公开接口 `api.bilibili.com`、
   *       其内容分发网络(`*.bilivideo.com` / `*.bilivideo.cn` 等,含第三方 CDN 节点)、
   *       封面图地址与短链 `b23.tv`;同意页多一段「视频链接」自述。
   *       ⚠️ 本端从 1 直接跳到 3 不是漏改,是**补上落后的那一档**:Android / macOS 在 1.0.5
   *       已升到 2(应用内更新带来的新地址),本端当时既没有那个功能、也没跟着 +1。
   *       这次一起算,免得鸿蒙用户连跳两级却只被重问一次、而看到的条款增量对不上。
   *       **1.0.7 的直播流没有 +1**:它不引入任何有名有姓的第三方 —— 请求的就是用户自己
   *       粘贴的那条流地址,与「粘 RSS」同一类,同意页正文已写明「直接请求发布方或托管方」。
   *       所以只改自述(docs/PRIVACY.md 与 privacy.html),不重问同意。
   *   4 = 未发版(私有订阅)。不引入新的网络地址,但**新增一类本机保存、并随请求发出去的数据**:
   *       用户为某个源输入的用户名与密码(HTTP Basic),只发给该源自己的主机。
   *       这是"改变数据的收集或用途",按上面的口径要 +1。同意页多一段「私有订阅」。
   *       Android 同步到 4;macOS / iOS 原来因桌面应用内更新停在 4,本轮一起到 5。
   *   5 = 未发版(跨设备播放交接,2026-11-15)。同步配对后、页面不关闭期间,把**当前这一集**的
   *       标题、封面与音频地址、播放位置、播放态与倍速发给对端 —— 一类新的离开本机的数据,
   *       不属于原来自述的六个备份分区,所以 +1。没有新增加密连接、没有新的第三方地址,
   *       同意页只在「局域网同步」那一段补一句。同轮 Android 4 → 5、macOS / iOS 5 → 6。
   *   6 = 未发版(1.0.9 直播电台 + 投播)。新增第三方目录地址 `radio-browser.info`
   *       (搜索词发给它),并在播放页接入系统接收端选择器 —— 后者由系统负责发现与传输,
   *       本端不自己扫网;鸿蒙的「本地网络」也不是需要单独申请的运行时权限。
   *       同意页多一段「直播电台与投播」。同轮 Android 5 → 6、macOS / iOS 6 → 7。
   *   7 = 未发版(1.1.0 搜索历史 + 语音搜索)。**新增一项运行时权限**:麦克风
   *       (ohos.permission.MICROPHONE;此前本端不声明它 —— 播放页频谱用的是系统可视化,
   *       与 Android 那条 RECORD_AUDIO 不是一回事)。新增一类本机数据:搜索历史
   *       (最近搜过的词,最多 20 条,只存本机、不进备份、不上传,可单条删除或一键清空)。
   *       语音搜索只在用户点按麦克风时录音,识别在本机离线完成(sherpa-onnx + SenseVoice),
   *       录音只活在内存里、用完即丢。同意页多一段「搜索历史与语音搜索」。
   *       同轮 Android 6 → 7、macOS / iOS 7 → 8。
   *   8 = 未发版(1.1.1)。新增网络访问地址:第三方转接源 `rssgen.podwise.ai` 与音频 CDN
   *       `media.xyzcdn.net`(部分内置精选节目的原始 feed 无法直接读取时才使用)。
   *       本端没有应用内更新,所以不新增下载镜像地址;同意页「联网时」那一段同步改写。
   *       同轮 Android 7 → 8、macOS / iOS 8 → 9。
   *   9 = 未发版(1.1.1 小宇宙源兼容,2026-12-04)。新增解析服务 `cgi.getpodcast.xyz`
   *       (只收到用户粘贴的公开地址,不收到账号、标识符、订阅列表或收听内容)。
   *   10 = 未发版(1.1.1,2026-12-05)。自有镜像(cxyxl.cn)成为唯一正式更新服务口径,
   *        同意页与隐私政策同步改写。本端没有应用内更新,但与另三端一起重问,
   *        避免四端的"已同意版本"语义分叉。
   *   11 = 未发版(1.1.2)。**语音识别模型改为按需下载**(`docs/ON-DEMAND-ASSETS.md`):
   *        安装包里不再有 228 MB 的模型,首次使用「生成转录」或语音搜索时,从
   *        `cxyxl.cn/reverb/models/asr-sensevoice-int8/v1/` 下载一次。这是**既有域名的
   *        新用途**(下载可执行模型的二进制),也是"改变数据的用途",按口径 +1。
   *        请求只有 `GET` 一个静态文件与可选的 `Range` 头,不携带账号、标识符、
   *        订阅列表或收听内容;模型只进不出,不上传任何东西。
   *        同意页「离线语音转文字」一段整段改写(原来写的是"随包的 SenseVoiceSmall 模型")。
   *        同轮 Android 10 → 11、macOS / iOS 11 → 12 —— 政策文本是同一份,四端一起重问。
   *   12 = 未发版(1.1.4)。扫码关联 B 站账号后,登录 Cookie(`SESSDATA` 等)只存本机
   *        `bilibili_auth.json`,不进备份 / 导出 / 日志;登录接口 `passport.bilibili.com`
   *        是新增域名,关注 / 动态 / 投稿请求带这份 Cookie。同意页新增一段,
   *        同轮 Android 11 → 12、macOS / iOS 12 → 13。
   *   13 = 未发版(1.1.7)。**端侧翻译模型按需下载**(`docs/ON-DEVICE-TRANSLATION.md`):
   *        安装包里只有推理引擎,中英双向的 Opus-MT 模型(每方向约 246 MB)不随包,
   *        首次翻译某个语言对时从 `cxyxl.cn/reverb/models/translate-opus-mt-{en,zh}-en/v1/`
   *        下载一次;请求只有 `GET` 与可选的 `Range` 头,不携带账号、标识符或逐字稿内容,
   *        逐字稿原文与译文都不离开设备。这是**既有域名的新用途**(下载另一类模型二进制),
   *        按口径 +1;同意页新增「端侧离线翻译」一段。
   *        同轮 Android 13 → 14、macOS / iOS 14 → 15 —— 政策文本四端共用一份。
   *
   * 改这个数之后**必须重新打包两端**,并同步更新 docs/PRIVACY.md 与 reverb/privacy.html。
   */
  // 17 增加本机音乐播放历史，最近 200 首，可单独清空。
  // 18 新增可选的 Audius 搜索和在线播放。
  static readonly PRIVACY_VERSION: number = 18;
  /// 跨 ArkUI 组件同步三方内容开关;持久化键与 Android 保持一致。
  static readonly THIRD_PARTY_KEY: string = 'third_party_content_enabled';
  /// 地区选择要通知已经留在页面栈里的发现页重拉榜单,不能只依赖 preferences。
  static readonly REGION_KEY: string = 'region_override';
  /// 卡片扩展进程每次从磁盘重读的原子标志,不能依赖 preferences 的跨进程内存快照。
  static readonly THIRD_PARTY_FILE: string = 'third_party_content.flag';
  private static readonly REGION_CODES: string[] =
    ['cn', 'hk', 'tw', 'mo', 'us', 'jp', 'kr', 'gb', 'sg', 'au', 'ca', 'de'];

  static normalizeRegionOverride(v: string): string {
    const normalized = v.trim().toLowerCase();
    return SettingsStore.REGION_CODES.indexOf(normalized) >= 0 ? normalized : '';
  }

  static readThirdPartyPolicyForWidget(): WidgetContentPolicy {
    return SettingsStore.parseThirdPartyPolicyForWidget(
      JsonFile.readText(SettingsStore.THIRD_PARTY_FILE) ?? '');
  }

  static parseThirdPartyPolicyForWidget(value: string): WidgetContentPolicy {
    const raw = value.trim();
    const split = raw.indexOf(':');
    if (split < 0) return { enabled: raw === '1', revision: 0 };
    const revision = Number.parseInt(raw.substring(split + 1), 10);
    return {
      enabled: raw.substring(0, split) === '1',
      revision: Number.isFinite(revision) ? revision : 0
    };
  }

  static readThirdPartyContentForWidget(): boolean {
    return SettingsStore.readThirdPartyPolicyForWidget().enabled;
  }

  private static writeThirdPartyContentForWidget(v: boolean): void {
    const previous = SettingsStore.readThirdPartyPolicyForWidget().revision;
    const revision = Math.max(Date.now(), previous + 1);
    JsonFile.writeText(SettingsStore.THIRD_PARTY_FILE, `${v ? '1' : '0'}:${revision}`);
  }

  /// 0 跟随系统 / 1 浅色(宣纸) / 2 深色(水墨) / 3 纯白
  /// **默认 2(水墨)**,与 Android `theme_mode` 的默认值一致 —— 品牌主观感是水墨,
  /// 不是"跟随系统"。原先本端默认 0,两端首启是两套界面;而 0 这条路本身在 H126 之前是坏的。
  themeMode: number = 2;
  /// ACCENTS 索引:0 青瓷 / 1 黛蓝 / 2 绯红 / 3 竹青
  accentIndex: number = 0;
  /// FONT_SCALES 索引(4 档)
  fontIndex: number = 1;
  /// 界面语言:"" 跟随系统,否则 zh-CN / zh-TW / en / fr / es(与 Android 同一套标签,见 langTag)
  language: string = '';
  /// 目录检索地区:"" 自动
  regionOverride: string = '';
  defaultSpeed: number = 1.0;
  skipBackSec: number = 10;
  skipForwardSec: number = 30;
  /**
   * 列表播放模式的**回落值**,存的是 `PlayMode` 的 **ordinal**(与 Android `play_mode` 同键同口径)。
   *
   * 它服务两种情况:①老版本只有这一份全局设置,升级后它就是"没单独设过的列"的走法;
   * ②起播时**没有列身份**(发现页、历史行、迷你条、「下一个播放」)就按它走。
   *
   * ⚠️ 因为是 ordinal,**新增模式只能加在枚举末尾** —— 往中间插一个位置,
   * 老用户存的数就会指向另一个模式。读侧另有越界回落(降级安装时存的可能是未来值)。
   */
  playModeDefault: number = 0;
  /**
   * **每一列自己的**播放模式:key 是 `playQueue` 的 tag
   * ("inbox" / "fav" / "dl" / "podcast:<feedUrl>"),value 是 `PlayMode` 的 ordinal。
   * 见 H119(原先"全局一份",装机反馈「在收藏里切了单曲循环,下载也变了」)。
   *
   * 与 Android 的 `play_mode_map` **同名不同编码**:那边是一个字符串集合,元素写成
   * `tag=ordinal`,读的时候必须按**最后一个** `=` 切 —— 频道那一列的 tag 本身就是 feedUrl,
   * query 里带 `=` 就会把整条静默丢掉(H119 修法 1)。鸿蒙这边 preferences 没有集合的对等物,
   * 索性把整张表存成一段 JSON,**key 里出现 `=` 不需要任何转义,那个坑在结构上不存在**。
   * 两端的键名与语义一致,容器不同;这份数据不跨端搬运(备份分区里没有播放模式)。
   */
  playModeByTag: Record<string, number> = {};
  /// 订阅段是否宫格排布
  subsGrid: boolean = false;
  /// 电台模式:false 随机 / true 情境(按时段选分类)
  contextualRadio: boolean = false;
  /// 订阅更新提醒(周期检查 + 本地通知)
  updatesEnabled: boolean = false;
  /**
   * 是否**允许**在计费网络(蜂窝)下下载。**默认关**,与 Android `cellular_dl` 的默认值一致。
   *
   * ⚠️ 这里原先的注释写的是「与 Android allowCellular 同名同义」而本端默认 `true` ——
   * 那句是错的:Android 的字段叫 `allowCellularDownload`、键是 `cellular_dl`、**默认 false**,
   * 于是同一次改动里两端「什么都不设」的下载行为正好相反(鸿蒙走蜂窝、Android 拦)。
   * 界面那一行是反向的开关(`set_wifi_only`,显示的是"仅 Wi-Fi"),所以翻转默认值时
   * 界面文案不用动,只有首启的用户会看到开关处于"仅 Wi-Fi"这一侧。
   */
  allowCellular: boolean = false;
  /**
   * 逐字稿总开关(播放页第三页)。与 Android `transcriptionEnabled` 同名同义、同默认值。
   *
   * **本端目前不显示这一行**:它只在有本机识别时才有意义(那时它决定"任何一集都能转"),
   * 而 `Features.LOCAL_ASR = false`,第三页仅在该集有官方稿时出现。字段留着是为了
   * 将来接上真正可用的引擎时一行都不用改(见 Features.LOCAL_ASR 的注释)。
   */
  transcriptionEnabled: boolean = true;
  /// 直播电台(默认开)。关闭后底部不再出现「电台」格,正在播的直播流由设置页当场停掉。
  radioEnabled: boolean = true;
  /**
   * 完整直播电台功能(默认**开**)。关闭时「电台」页只保留搜索与试听;
   * 开启后显示我的电台、热门、随包精选与添加/编辑/删除。账本与随包清单始终保留。
   *
   * 2026-11-23 华为曾以「应用含有 CCTV 电台等内容」拒审 1.0.9,当时选的是默认隐藏;
   * 2026-12-04 起不再向商店提交包,该理由已不存在,默认值翻成 true、与另三端一致。
   * 开关保留,老用户已存的值仍沿用。
   */
  radioFullEnabled: boolean = true;
  /// 投播(默认开):播放页顶栏的系统接收端选择器。关闭即隐藏入口。
  castEnabled: boolean = true;
  stampShortcut: boolean = false;
  /// 局域网同步(默认开):设置里的入口。关闭即隐藏入口并收起已打开的面板。
  lanSyncEnabled: boolean = true;
  /**
   * 哔哩哔哩(默认**关**):音阁菜单里的「哔哩哔哩」入口与面板。
   * 2026-12-19 华为应用商店上架档:只有用户在设置 → 功能开关里手动勾选后才显示。
   * 关闭只影响音阁入口,不影响粘贴 B 站链接当单集播放的既有功能。
   */
  bilibiliEnabled: boolean = false;
  audiusEnabled: boolean = false;
  /**
   * 三方内容目录与封面(默认**开**):同时控制播客榜单、随包种子与三方封面。
   * 2026-12-04 起不再向应用商店提交包,当初为合规默认关掉内置目录的理由已不存在,
   * 默认值翻成 true、与其它三端一致;开关保留,老用户已存的值仍沿用。
   * 关键词搜索与用户主动粘贴的 RSS / 视频链接不属于这个开关的裁剪范围。
   */
  resumePreview: boolean = true;
  thirdPartyContentEnabled: boolean = true;
  /**
   * 逐字高亮:跟读时**逐字点亮**,而不是整句一起亮。与 Android `wordHighlight` 对齐。
   *
   * 本端的词级时间只有一个来源:**发布方的逐字稿本身带不带**(JSON 格式的稿一词一条,
   * 通常带;SRT/VTT 只有句级时间)。稿里没有词级时间时自动退化成整句高亮。
   */
  wordHighlight: boolean = true;
  /**
   * 是否已同意**当前版本**的隐私政策。
   *
   * **同意之前不得装配任何会联网或读系统网络信息的东西** —— 平台合规指引要求首次启动即
   * 显著提示阅读隐私政策,且同意前不申请个人信息/权限。Android 端已因此被判不通过一次
   * (见 MainActivity.startGatedComponents)。鸿蒙这边的门控点:整棵界面树(发现页一进来
   * 就会拉榜单)、订阅更新的 workScheduler 周期任务、系统媒体会话。
   * 详见 AppContainer.startGated 与 Index.build。
   *
   * 落盘的是**已同意的政策版本号**而不是布尔:政策有实质性变更时(新增网络访问点、
   * 新增权限、改变数据用途…),按合规惯例应重新征求同意。把 PRIVACY_VERSION +1
   * 即可让所有用户再看一次同意页。
   */
  privacyAccepted: boolean = false;

  load(): void {
    this.themeMode = Prefs.getNumber('theme_mode', 2);
    this.accentIndex = Prefs.getNumber('accent_index', 0);
    this.fontIndex = Prefs.getNumber('font_index', 1);
    // 老版本(1.0.x)存的是 zh-Hans / zh-Hant,不归一的话升级后设置页会显示「跟随系统」。
    // 归一放在读盘这一侧(硬规矩 10:不变式在数据出口保证),下面 applyLanguage 拿到的就只能是新标签。
    this.language = SettingsStore.langTag(Prefs.getString('app_language', ''));
    this.regionOverride = SettingsStore.normalizeRegionOverride(Prefs.getString('region_override', ''));
    AppStorage.setOrCreate(SettingsStore.REGION_KEY, this.regionOverride);
    this.defaultSpeed = Prefs.getNumber('default_speed', 1.0);
    this.skipBackSec = Prefs.getNumber('skip_back', 10);
    this.skipForwardSec = Prefs.getNumber('skip_fwd', 30);
    this.playModeDefault = Prefs.getNumber('play_mode', 0);
    this.playModeByTag = readPlayModeMap();
    this.subsGrid = Prefs.getBool('subs_grid', false);
    this.contextualRadio = Prefs.getBool('contextual_radio', false);
    this.updatesEnabled = Prefs.getBool('updates_enabled', false);
    this.allowCellular = Prefs.getBool('allow_cellular', false);
    this.transcriptionEnabled = Prefs.getBool('transcription_enabled', true);
    this.radioEnabled = Prefs.getBool('radio_enabled', true);
    this.radioFullEnabled = Prefs.getBool('radio_full_enabled', true);
    this.stampShortcut = Prefs.getBool('player_stamp_shortcut', false);
    this.castEnabled = Prefs.getBool('cast_enabled', true);
    this.lanSyncEnabled = Prefs.getBool('lan_sync_enabled', true);
    this.audiusEnabled = Prefs.getBool('audius_enabled', false);
    this.bilibiliEnabled = Prefs.getBool('bilibili_enabled', false);
    this.resumePreview = Prefs.getBool('resume_preview', true);
    this.thirdPartyContentEnabled = Prefs.getBool(SettingsStore.THIRD_PARTY_KEY, true);
    SettingsStore.writeThirdPartyContentForWidget(this.thirdPartyContentEnabled);
    AppStorage.setOrCreate(SettingsStore.THIRD_PARTY_KEY, this.thirdPartyContentEnabled);
    this.wordHighlight = Prefs.getBool('word_highlight', true);
    this.privacyAccepted = this.loadPrivacyAccepted();
    SettingsStore.applyLanguage(this.language);
    Log.i('Settings', `加载 theme=${this.themeMode} accent=${this.accentIndex} font=${this.fontIndex} region=${this.regionOverride === '' ? 'auto' : this.regionOverride}`);
  }

  setThemeMode(v: number): void {
    this.themeMode = v;
    Prefs.put('theme_mode', v);
  }
  setAccentIndex(v: number): void {
    this.accentIndex = v;
    Prefs.put('accent_index', v);
  }
  setFontIndex(v: number): void {
    this.fontIndex = v;
    Prefs.put('font_index', v);
  }
  /// 语言切换后由入口 Ability 注入:重新 loadContent 让整棵界面树重建。
  /// 为什么必须整树重建,而不是靠状态刷新:
  ///  1) `@Builder` 的**值参数是一次性**的(见 H6),设置页的行标题都是值参,状态变化不重算;
  ///  2) 其它已挂载页面(发现/音阁)把 `L.s()` 写在 build 里,但**并不观察语言**这个状态,
  ///     没有任何信号会触发它们重建。
  /// 与 Android「切换语言重建界面」同一策略。播放层是树外单例,重建不打断播放。
  static onLanguageChanged: (() => void) | null = null;
  /// 三方内容变化时由容器注入:作废在途目录请求,并停止尚未开始的封面下载。
  static onThirdPartyContentChanged: ((enabled: boolean) => void) | null = null;

  /// 设置界面语言。"" = 跟随系统。写入应用级偏好语言,资源随即按新语言解析。
  setLanguage(v: string): void {
    // 同值必须短路掉重建。恢复备份时 `BackupManager.apply` 只要备份里有 language 键
    // 就会调进来,语言通常**根本没变**;若照旧重建整棵树,界面会被踢回发现页,
    // 连「已恢复」提示一起冲掉 —— 用户无从确认恢复是否成功。详见 H23。
    // 归一在**进来这一步**做,所以下面的比较是"归一后 vs 当前(也已归一)",不会误判成变了。
    const next = SettingsStore.langTag(v);
    const changed = next !== this.language;
    this.language = next;
    Prefs.put('app_language', next);
    SettingsStore.applyLanguage(next);
    if (!changed) return;
    const reload = SettingsStore.onLanguageChanged;
    if (reload !== null) {
      // 延后一帧再重建:此刻还在下拉菜单的点击回调里,立即销毁整棵树会连带销毁
      // 正在收起的菜单。
      setTimeout(() => { reload(); }, 150);
    }
  }

  /**
   * 语言标签**归一到 Android 那一套**:"" / zh-CN / zh-TW / en / fr / es。
   *
   * 为什么是这一套而不是本端原先的 `zh-Hans` / `zh-Hant`:
   * ① **契约以已发布的那一端为准** —— Android 1.0.2 在外,它本地存的一直是 zh-CN/zh-TW,
   *    而它的备份**从这一版起**才第一次导出 `language`;本端的语言值从未离开过本端,
   *    换掉不破坏任何现存备份。
   * ② 本端资源目录本来就是按**地区**切的(`base` 放简体 + `zh_TW`/`en_US`/`fr_FR`/`es_ES`),
   *    `zh-TW` 与目录名同形,`zh-Hant` 反而要靠 i18n 的规范化才落得上去。
   *
   * ⚠️ 已发布的鸿蒙 1.0.x 里存的是 `zh-Hans` / `zh-Hant`,所以**读盘也要过这一道**
   * (见 `load()` 里那句),否则升级后老用户的语言会在界面上显示成「跟随系统」。
   */
  static langTag(v: string): string {
    if (v === 'zh-Hans' || v === 'zh_CN') return 'zh-CN';
    if (v === 'zh-Hant' || v === 'zh_TW') return 'zh-TW';
    return v;
  }

  /// 启动时把已存的语言偏好套用到系统(否则重启后回落系统语言)。
  static applyLanguage(v: string): void {
    try {
      // 「跟随系统」**不能直接传 'default'**:SDK 里这个值写明**只在冷启动时生效**
      // (`@ohos.i18n.d.ts` 对 `setAppPreferredLanguage` 的说明),而本端切语言是当场
      // `loadContent` 重画整棵树 —— 于是勾「跟随系统」之后界面仍是旧语言,要等下一次
      // 冷启动才回正,看起来就像这一项点了没反应(见 H146)。显式语言没有这个限制。
      // 改成**当场把系统语言解析成具体标签**再交给它,让它走与显式语言同一条当场生效的路。
      // 持久化的仍是空串,所以每次冷启动都按**当时的**系统语言重新解析,
      // 不会钉死在勾选那一刻。
      const tag = v.length > 0 ? v : i18n.System.getSystemLanguage();
      i18n.System.setAppPreferredLanguage(tag);
      Log.i('Settings', `应用语言 ${v.length === 0 ? `跟随系统(${tag})` : v}`);
    } catch (e) {
      Log.w('Settings', `设置语言失败 ${(e as Error).message}`);
    }
  }
  setRegionOverride(v: string): void {
    this.regionOverride = SettingsStore.normalizeRegionOverride(v);
    Prefs.put('region_override', this.regionOverride);
    AppStorage.setOrCreate(SettingsStore.REGION_KEY, this.regionOverride);
  }
  setDefaultSpeed(v: number): void {
    this.defaultSpeed = v;
    Prefs.put('default_speed', v);
  }
  setSkipBackSec(v: number): void {
    this.skipBackSec = v;
    Prefs.put('skip_back', v);
  }
  setSkipForwardSec(v: number): void {
    this.skipForwardSec = v;
    Prefs.put('skip_fwd', v);
  }
  /**
   * 写**某一列**的播放模式并落盘。**空 tag 不进这张表** —— 它表示"没有列身份",
   * 走 `setPlayModeDefault`。这条分流与 Android 同口径,且不是防御性摆设:
   * 表里的 `""` 一旦有值就会和回落键打架,两处各存一份、读的时候不知听谁。
   *
   * 整个对象**换新引用**再写:ArkUI 的观察粒度是对象不是字段,原地改属性不会通知任何人,
   * 而这里的语义正是"表变了"。退订的频道不会从这张表里被清掉 —— 与 Android 一致,
   * 一条 URL 的整数不值得为它加回收逻辑(残留量以"用户订阅过的频道数"为上界)。
   * **这是决定,不是待办**(理由记在 H119):没有消费方会把"表里有这个键"当成"还在订阅",
   * 清它反而丢掉"重新订阅接上原模式"这份好处。别再当 bug 翻出来。
   */
  setPlayModeFor(tag: string, v: number): void {
    if (tag.length === 0) {
      this.setPlayModeDefault(v);
      return;
    }
    if (this.playModeByTag[tag] === v) return;
    const next: Record<string, number> = {};
    const keys = Object.keys(this.playModeByTag);
    for (let i = 0; i < keys.length; i++) next[keys[i]] = this.playModeByTag[keys[i]];
    next[tag] = v;
    this.playModeByTag = next;
    Prefs.put('play_mode_map', JSON.stringify(next));
  }

  /// 回落值:没有列身份的起播按它走(也是老版本那份全局设置的现名)。
  setPlayModeDefault(v: number): void {
    this.playModeDefault = v;
    Prefs.put('play_mode', v);
  }
  setContextualRadio(v: boolean): void {
    this.contextualRadio = v;
    Prefs.put('contextual_radio', v);
  }
  setUpdatesEnabled(v: boolean): void {
    this.updatesEnabled = v;
    Prefs.put('updates_enabled', v);
  }
  setAllowCellular(v: boolean): void {
    this.allowCellular = v;
    Prefs.put('allow_cellular', v);
  }
  setTranscriptionEnabled(v: boolean): void {
    this.transcriptionEnabled = v;
    Prefs.put('transcription_enabled', v);
  }
  setRadioEnabled(v: boolean): void {
    this.radioEnabled = v;
    Prefs.put('radio_enabled', v);
  }
  setRadioFullEnabled(v: boolean): void {
    this.radioFullEnabled = v;
    Prefs.put('radio_full_enabled', v);
  }
  setStampShortcut(v: boolean): void {
    this.stampShortcut = v;
    Prefs.put('player_stamp_shortcut', v);
  }

  setCastEnabled(v: boolean): void {
    this.castEnabled = v;
    Prefs.put('cast_enabled', v);
  }
  setLanSyncEnabled(v: boolean): void {
    this.lanSyncEnabled = v;
    Prefs.put('lan_sync_enabled', v);
  }
  setAudiusEnabled(v: boolean): void {
    this.audiusEnabled = v;
    Prefs.put('audius_enabled', v);
  }
  setBilibiliEnabled(v: boolean): void {
    this.bilibiliEnabled = v;
    Prefs.put('bilibili_enabled', v);
  }
  setResumePreview(enabled: boolean): void {
    this.resumePreview = enabled;
    Prefs.put('resume_preview', enabled);
  }

  setThirdPartyContentEnabled(v: boolean): void {
    this.thirdPartyContentEnabled = v;
    SettingsStore.writeThirdPartyContentForWidget(v);
    Prefs.put(SettingsStore.THIRD_PARTY_KEY, v);
    AppStorage.setOrCreate(SettingsStore.THIRD_PARTY_KEY, v);
    const changed = SettingsStore.onThirdPartyContentChanged;
    if (changed !== null) changed(v);
  }
  setWordHighlight(v: boolean): void {
    this.wordHighlight = v;
    Prefs.put('word_highlight', v);
  }
  /// 同意当前版本的隐私政策。紧接着就要装配此前被门控的组件,故先落盘再置内存态。
  acceptPrivacy(): void {
    Prefs.put('privacy_version', SettingsStore.PRIVACY_VERSION);
    this.privacyAccepted = true;
  }

  private loadPrivacyAccepted(): boolean {
    const v = Prefs.getNumber('privacy_version', 0);
    if (v > 0) return v >= SettingsStore.PRIVACY_VERSION;
    // 兼容早期版本:那时只存了布尔 privacy_accepted。视为已同意版本 1。
    if (Prefs.getBool('privacy_accepted', false)) {
      Prefs.put('privacy_version', 1);
      return 1 >= SettingsStore.PRIVACY_VERSION;
    }
    return false;
  }
  setSubsGrid(v: boolean): void {
    this.subsGrid = v;
    Prefs.put('subs_grid', v);
  }
}

/**
 * 读「按列存的播放模式」表。整张表是一段 JSON 对象(`{"inbox":1,"podcast:https://…":2}`)。
 *
 * 三个回落都必须静默:空串(从没设过)、JSON 解析失败(手改过文件 / 未来版本换了格式)、
 * 值不是数字。这张表读不出来时用回落值(`play_mode`)播就行 —— 它在启动时同步读,
 * **绝不能因为一段坏 JSON 让整个应用起不来**。
 */
function readPlayModeMap(): Record<string, number> {
  const raw = Prefs.getString('play_mode_map', '');
  if (raw.length === 0) return {};
  let out: Record<string, number> = {};
  try {
    const root = JSON.parse(raw) as Record<string, Object>;
    const keys = Object.keys(root);
    for (let i = 0; i < keys.length; i++) {
      const v = root[keys[i]];
      if (typeof v === 'number' && v >= 0) out[keys[i]] = v;
    }
  } catch (e) {
    Log.w('Settings', `play_mode_map 解析失败,按空表处理:${(e as Error).message}`);
    out = {};
  }
  return out;
}
