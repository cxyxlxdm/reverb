/**
 * 编译期功能开关。对应 Android 的 flavor + buildConfigField。
 *
 * 鸿蒙端**只经应用市场分发**(不支持自由侧载),不像 Android 那样需要"同一份代码打两种包",
 * 所以这里用常量而不是 hvigor 的 product —— 少一层构建配置,将来要放开也只是改一行。
 */
export class Features {
  /**
   * 是否提供**内置内容目录**:分类热门榜、随机/情境电台、随包精选电台清单。
   *
   * **2026-12-02 起为 false**(华为第二次驳回 1.1.0 之后,审核指南 9.5:
   * 「应用含知名播客、CCTV 电台等内容,未提供授权证明」)。口径与 Android 商店包一致:
   * 包内不提供任何**下拉可见**的内容 —— 榜单、分类、随机电台、随包电台清单全部关掉;
   * 播客与直播电台只能由用户**搜索或粘贴链接**得到,订阅 / 收藏 / 播放都照常。
   *
   * ⚠️ 这里关的是「内置内容」,**不是**关键词检索。检索是用户主动输入触发的那一步,
   * 属于被允许的路径(见 PodcastRepository.search 的注释)。原先 CATALOG 连检索一起关,
   * 那是「纯 RSS 阅读器」口径,已作废。
   *
   * ⚠️ 鸿蒙没有 Android 的 R8:常量只关调用路径,**不删代码**,`radio_stations.json`
   * 才是靠删文件证明「包里没有」(见 rawfile 与 TROUBLESHOOTING H312)。
   */
  static readonly CATALOG: boolean = false;

  /**
   * 是否提供**本机语音转写**(没有官方逐字稿时,自己把音频转成文字)。
   *
   * **1.0.8 起为 true**:引擎换成了 sherpa-onnx + 随包的 SenseVoiceSmall int8
   * (实现见 `playback/asr/`,跑在 Worker 子线程)。原先 false 的理由是**真机实测的结论**:
   * 系统的 Core Speech Kit 离线档是给"短语音输入/命令词"设计的 —— 一次会话的 VAD
   * 检测到句末静音就收工,10 分钟的中文单集只出 14 行碎片(见 TROUBLESHOOTING H62)。
   * 换引擎之后同一段素材能出完整稿件,中文准确率也明显更好;代价是模型 228 MB 要进包
   * (与 Android 同一取舍,用户已拍板"只带 SenseVoice")。
   *
   * 翻成 true 意味着三条同时生效:
   *  - 播放页第三页对任何一集都出现(受设置里「逐字稿」总开关控制);
   *  - 设置里显示「逐字稿」总开关;
   *  - 首次转写把模型从 rawfile 拷到私有目录(之后按大小跳过)。
   *
   * 要再关掉:把这一行改回 false,界面三处门控会自动收掉。但**模型仍会打进包**
   * (与 Android 的 `HAS_ENGINE` 同一个性质:常量只关调用路径,不删文件,见硬规矩 3)。
   */
  static readonly LOCAL_ASR: boolean = true;
}
