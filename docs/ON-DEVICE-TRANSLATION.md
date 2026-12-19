# 端侧离线翻译（Android / HarmonyOS，1.1.7）

> 状态：**已实现并发布（2026-12-18 / 1.1.7）**——Android 与 HarmonyOS 端侧翻译、macOS 与 iOS 系统翻译均已在真机验过：
> Android 见 7.7 / 7.7.1，鸿蒙见 7.8 / 7.8.1，macOS 与 iOS 见 7.9 / 7.9.1；未验项见 7.10。
> 2026-12-10 由用户决定启动，2026-12-11 用户再次确认方案口径；12-18 完成 M1 / M2 代码与构建验证。
> 背景：1.1.2 的逐字稿中英互译只在 macOS 15+ / iOS 18+ 可用（系统 `Translation` 框架）。
> Android / 鸿蒙没有系统级文本翻译接口，仓库又禁止接三方 SDK，所以当时明确列为平台边界。
> 本文件把「补上这两端」从一句遗憾变成一个有验收口径的工程。

⚠️ **方案口径（不要记反）**：Android 与鸿蒙**都要接**端侧离线翻译模型；模型**按需下载，不随包**，
走与 ASR 模型完全相同的 `ModelCatalog` + `ModelStore` 链路（本站主源 / GitHub 兜底 / `.part`
断点续传 / size + sha256 双校验 / 蜂窝闸门）。随包的只有推理引擎，与 ASR 的 jar / `.so` 同形态。
解包判据是翻译模型 **0 命中**、下载器在包里。任何「内置翻译模型、包体变大」的说法都是错的。

## 一、目标与非目标

目标：在 Android 与 HarmonyOS 的逐字稿页提供与 Apple 两端**同语义**的中英互译——

- 英文稿译成中文、中文稿译成英文，方向由正文判定，不跟界面语言；
- 译文作为原句下的第二行对照显示，再点一次收起；
- 翻译全程在设备上，**原文不出设备**；
- 首次使用某个语言对时按需下载模型，之后离线可译；
- 译文缓存口径与现有三端一致（集 × 源语言 × 目标语言 + 正文内容 SHA-256）。

非目标：

- 不做云端翻译（哪怕只在用户同意后）——违背零后端与「原文不出设备」；
- 不做 APP 之外的翻译入口（划词翻译、系统输入法等）；
- 不做英中以外的语言对（现有 `TranscriptTranslation` 明确拒绝非中英稿）；
- 不追求与 Apple 系统翻译逐句同质量，但要给出可复核的抽样基线。

## 二、硬约束（不可商量）

| 约束 | 对本项目的具体含义 |
|---|---|
| 零后端 | 模型只能从本站静态镜像 `cxyxl.cn/reverb/models/` 下载；没有任何把原文发出去的路径 |
| 不接三方 SDK | 不能上 ML Kit / 云翻译 API。推理引擎按 ASR 的既有形态处理：引擎二进制随包、模型按需下载 |
| 合规是设计输入 | 隐私政策要补「翻译模型下载」一条，与 ASR 模型同构；下载是出站请求，原文仍不出设备 |
| 包里有 / 没有可验证 | 解包必须 **0 命中**翻译模型文件；`ModelStore` / `ModelCatalog` 必须在包里 |

⚠️ 「不接三方 SDK」与「内置 ONNX Runtime 之类的推理引擎」这条边界要先在 M0 定清楚。仓库里 ASR 已经用随包的 jar / `.so` 跑 ONNX 模型，翻译若沿用同一形态，就属于同一类依赖，不是新接 SDK；但这一点要在立项评审里显式确认，不能默认。

## 三、技术路线（M0 要验证的三件事）

### 3.1 模型选型

候选方向，按体积从小到大试：

1. ** opus-mt-en-zh / opus-mt-zh-en 两个单向 Marian 模型，int8 量化**。两个模型意味着两份下载，但每份比多语种大模型小，且质量在新闻/口语域有公开基线。
2. **单个多语种小模型（NLLB-distilled 一档的 int8）**。一次下载覆盖双向，代价是体积和首字延迟都更大。
3. **端侧 LLM**（HarmonyOS 7 的 3B 系统模型 / Android 的端侧模型 API）。省掉自带模型，但要确认是否有**对三方应用开放、且可保证纯端侧**的文本生成接口。

M0 必须实测而不是照卡片数字：模型文件字节数、sha256、量化后 BLEU/人工抽样、单次 40 句批推理耗时、峰值内存。没有这些数字不许进 M1。

**2026-12-10 已查到的候选数据**（Hugging Face 模型 API，只是选型输入，不是验收数字）：

| 仓库 | 许可证 | 量化文件大小 |
|---|---|---|
| `Helsinki-NLP/opus-mt-en-zh` | apache-2.0 | 原始 `pytorch_model.bin` 312,087,009 B |
| `Helsinki-NLP/opus-mt-zh-en` | cc-by-4.0 | 原始 `pytorch_model.bin` 312,087,009 B |
| `R4kSo1997/opus-mt-en-zh-onnx-int8` | **未声明** | encoder 52,874,964 B + decoder_with_past 90,157,482 B |
| `R4kSo1997/opus-mt-zh-en-onnx-int8` | **未声明** | encoder 52,874,963 B + decoder_with_past 90,157,481 B |
| `onnx-community/opus-mt-en-zh` | cc-by-4.0 | int8 decoder 192,882,669 B（encoder 未计入） |

两个 R4k 量化仓库合计约 286 MB（不含约 6.4 MB/份的 tokenizer），体积能接受，但**许可证字段为空，核实前不得使用**。原厂两仓的许可证彼此还不一样（apache-2.0 / cc-by-4.0），所以"OPUS-MT 都是 CC-BY"这类口头结论不成立。逐条核实并留档（权重许可证与训练语料许可证是两回事），**以模型卡实际声明为准**。

### 3.2 下载与缓存

不新写下载器。`docs/ON-DEMAND-ASSETS.md` 第七节已经留了位置：

- `ModelCatalog` 增加翻译模型条目，钉死 sha256 与字节数；
- `ModelStore`（Android）/ 鸿蒙对应实现复用同一套：`.part` 断点续传、206 追加、size + sha256 双校验、`CellularGate`、全局 Mutex；
- 主源本站静态镜像，兜底 GitHub `models-v1`，与 ASR 模型同策略；
- 模型落点与 ASR 分开目录，设置页「清除缓存」要一并清掉译文与模型。

### 3.3 推理与调度

- 逐字稿翻译现有的是 40 句一批（`docs/TRANSCRIPT.md` 第六节），两端沿用这个批量口径，避免「0/1700」长时间不动；
- 推理放后台线程，UI 只收进度；切集 / 换语言 / 重转时取消在途任务并使旧译文失效；
- HarmonyOS 侧可用 MindSpore Lite Kit / Neural Network Runtime Kit（HarmonyOS 7 起公开），但要确认 ArkTS 可直接调用还是必须写 C++ 层；**M0 未验证前不假设可行**；
- Android 侧引擎与模型都走 `android/app/src/main/jniLibs` + `filesDir` 的既有形态，不动 Gradle 版本矩阵。

## 四、里程碑

| 阶段 | 交付物 | 出门条件 |
|---|---|---|
| M0 可行性 | 模型选型报告 + 两个真机基准（Pixel 3 / 鸿蒙机） | 体积、时延、内存、许可四项有数字；确认不违反「不接三方 SDK」 |
| M1 Android | 翻译按钮、下载、推理、译文展示与缓存 | 142 项单测全绿；解包 0 模型；首次下载/续传/sha 校验/离线可译四项真机通过 |
| M2 HarmonyOS | 同样的六步验收 | 91 项测试全绿；与 Android 同一套文案键 |
| M3 收口 | 隐私政策、发布说明、下载页、版本表 | 四端文档口径一致；五语资源齐全 |

> **2026-12-18 现状**：M0 的模型体积 / 许可证 / 主机推理已实测，真机时延与内存**未测**；
> M1 / M2 的代码、构建门、单测与解包审计已完成，真机四项（首次下载 / 续传 / sha 校验 / 离线可译）
> 待装到 Pixel 3 与鸿蒙机上跑；M3 的隐私版本 / 同意页 / 隐私政策 / 文档与五语文案已同步，
> 模型上传镜像与 GitHub `models-v1`、发布说明与下载页仍待发版时处理。详见文末「实现记录」。

工期与人力在 M0 报告出来后估，不在没有基准数字时拍脑袋。

## 五、验收判据（继承仓库硬规矩）

1. **解包 grep**：`assets/sensevoice` 与新增翻译模型在包里都是 0 命中，下载器在包里；
2. **下载链路**：首下进度可见、杀进程后续传、sha256 与 `ModelCatalog` 一致、蜂窝闸门拦截生效；
3. **翻译语义**：方向判定、40 句批量进度、译文第二行、再点收起、切集失效，与 Apple 端一致；
4. **离线**：下载完成后关闭网络，仍可翻译新的一段；
5. **合规**：抓包确认只有模型文件的 GET，没有任何含逐字稿正文的出站请求；
6. **文案**：新增字符串必须五语齐全；能复用现有键（如 `transcript_search_none`）就不新增。

## 六、风险与未决

- **HarmonyOS 推理路径**：NNRt / MindSpore Lite 的 ArkTS 可用性与最低系统版本尚未验证，可能要写 native 层；这是 M0 最大的不确定性。
- **低端机性能**：Pixel 3（Android 12）是现有真机基线，NMT 在它上面可能慢到需要缩小批量；Benchmark 不过就换模型，不换验收标准。
- **模型体积**：若双向模型合计超过 ASR 模型的 239 MB，需要考虑与 ASR 共用下载框架但分开触发，避免「只想翻译却下语音模型」。
- **质量基线**：播客口语与 OPUS 训练语域不完全一致，抽样集要自己建，不能用新闻 BLEU 代替。
- **Apple 端真机译文**：截至 2026-12-10 仍未在 GUI 里跑完一次完整翻译（系统语言包未安装），这一项与本项目无关，但四端对齐验收时要一并补。

---

## 七、实现记录（2026-12-18，1.1.7）

### 7.1 选型与实测（M0 已完成的部分）

- **模型**：`onnx-community/opus-mt-en-zh` 与 `onnx-community/opus-mt-zh-en`（Marian，模型卡声明
  **cc-by-4.0**；上游 `Helsinki-NLP/opus-mt-*`）。每方向三个文件：
  `*-encoder.int8.onnx`（52,875,078 B）、`*-decoder.int8.onnx`（193,290,224 B，merged decoder，
  带 `past_key_values` 与 `use_cache_branch`）、`*-tokenizer.json`（约 6.38 MB）。每方向合计约
  246 MB；两个方向独立触发，只想翻译不需要下语音模型。文件名带方向前缀（`en-zh-encoder.int8.onnx` 等），
  因为 GitHub Release 资产名是扁平的。
- **字节数与 sha256** 钉在 `ModelCatalog`（Android / HarmonyOS 同一组值），已与 Hugging Face API 的
  `lfs.oid` 逐字节核对；上传镜像前的生成目录用 `android/tools/pack-models.sh`（含 `check`）。
- **推理**：`shared/native/translate/translate_engine.cpp`，共享 C++ 核心，ONNX Runtime C API 通过
  `dlopen` 动态取用（进程已加载 → `dlopen("libonnxruntime.so")` → `REVERB_ORT_LIB`），不新增依赖、
  不链接第二份运行时。greedy 解码；en→zh 加目标语言前缀 `>>cmn_Hans<<`，zh→en 不加；
  merged decoder 的 encoder past 固定取 step0 的 `present.*.encoder.*`，decoder past 用上一步的
  `present.*.decoder.*`；词表直接读 `tokenizer.json`（HuggingFace Unigram，65001 项）。
- **主机 CLI 实测**（macOS 主机加载 Python 版 ONNX Runtime，非真机）：
  「Hello, this is a podcast about technology and the future of work.」→
  「你好,这是关于科技和工作未来的播客。」；
  「今天我们来聊一聊人工智能对工作的影响。」→
  「Today we're going to talk about the impact of artificial intelligence on work.」。
  两方向输出可读，**真机时延、峰值内存、40 句批耗时均未测**。

### 7.2 Android

- **下载**：复用 `ModelCatalog` / `ModelStore`，新增 `translateEnZh` / `translateZhEn` 两项，
  落点 `filesDir/translate-en-zh/` 与 `filesDir/translate-zh-en/`；主源本站镜像
  `cxyxl.cn/reverb/models/translate-opus-mt-{en,zh}-en/v1/{file}`，兜底 GitHub `models-v1`；
  `.part` 续传、size + sha256 双校验、`CellularGate` 全部沿用现有实现。
- **推理**：`playback/translate/TranslateEngine.kt` 的 `OpusMtEngine` 持有两个 `ModelStore`，
  同一时刻只常驻一个方向的句柄（切方向先关旧的）；JNI 胶水 `android/app/src/main/cpp/translate_jni.cpp`
  编成 `libreverb_translate.so`（NDK clang，`android/tools/build-translate.sh` 可只编引擎或备模型）。
- **状态机与 UI**：`data/local/TranslationStore.kt` 负责语言判定、40 句一批、缓存读写与状态；
  `ui/screens/TranscriptPane.kt` 加翻译条（进度 / 重试 / 显示或收起）与每句第二行译文；
  `ui/screens/SettingsScreen.kt` 加两行模型管理（已下载显示占用并可删除，未下载可下载）。
- **文案**：五语各新增 14 键（`translate_*` / `confirm_delete_translate_model`），另为隐私同意页新增
  `privacy_consent_translate`。
- **验证**：`./gradlew :app:compileReleaseKotlin` 通过；`TranscriptTranslationTest` 12 条通过
  （含 en / zh-Hans / zh-Hant / fr / es / ja / ko / 空文本、方向、摘要、缓存文件名、方向与模型清单对齐）；
  `./tools/build-translate.sh --engine-only` 编出约 0.9 MB 的 stripped `.so`（`-s`），`pack-models.sh` 六文件校验通过；
  release 包 `android/dist/reverb.apk` 32,095,437 B（versionName 1.1.7 / versionCode 19）解包审计通过：
  翻译模型 0 命中、`libreverb_translate.so` 在包、dex 含 `TranslateNative`、下载器在包。

### 7.3 HarmonyOS

- **下载**：`data/ModelCatalog.ets` 引入 `ModelSpec`（`asr()` / `translateEnZh()` / `translateZhEn()`），
  `data/ModelStore.ets` 改为按 `ModelSpec` 实例化（构造参数 `(ctx, settings, model)`），落点
  `filesDir/translate-en-zh/` 与 `filesDir/translate-zh-en/`；下载器行为与 Android 同口径。
- **推理**：`entry/src/main/cpp/reverb_translate.cpp` 为 NAPI 模块（`open` / `translate` / `close` /
  `lastError`），CMake 编成 `libreverb_translate.so`，链接共享核心源码；`playback/translate/TranslateWorker.ets`
  在 Worker 线程里调用 native（避免阻塞 UI）；`OpusMtEngine.ets` 管模型下载与 Worker 消息协议。
- **状态机与 UI**：`store/TranslationStore.ets`（`@Observed`）负责语言判定、40 句一批与缓存；
  `view/TranscriptPane.ets` 加翻译条与第二行译文；`view/PlayerPage.ets` 接按钮；
  `view/SettingsPage.ets` 加两行模型管理。五语文案键与 Android 完全同名。
- **验证**：`hvigorw assembleHap` BUILD SUCCESSFUL，产物含 `libreverb_translate.so` 且无翻译模型；
  `hvigorw test` **105 条 / 0 失败 / 0 错误**（含 `Translation.test.ets` 8 条）；
  release 包 `harmony/dist/reverb.app` 16,737,989 B 解包审计通过（翻译模型 0 命中、引擎在包、下载器在包、无 debugKey）；
  构建日志仅剩既有 API 兼容性警告（`createMd` / `digest` 等）。

### 7.4 语言判定与缓存口径（两端逐条对齐）

- 方向：汉字数 / 拉丁字母数 / 其它文字数三者比较；其它文字（假名、谚文、西里尔、阿拉伯、泰文等）
  占比超过 1/8 判 `null`；拉丁稿再用英 / 其它语言高频功能词打分与非 ASCII 拉丁字母计分，
  法语 / 西语 / 德语稿判 `null`（UI 显示不支持），避免拿英中模型乱译。
- 缓存：`CACHE_VERSION = 1`；摘要 `sha256("v1|<target>|" + 每句正文 + "\n")`；
  文件名 `<sanitize(episodeId) 截 120>.<source>.<target>.translation.json`，与逐字稿同目录，
  设置页「清除缓存」会一并清掉；换集 / 重转 / 断句变化后摘要不符即失效。
- 语义与 Apple 端一致：方向由正文判定、译文作为第二行对照、再点收起、40 句一批、译完自动显示。

### 7.5 合规与收口

- 四端 `PRIVACY_VERSION` +1：Android / HarmonyOS 13 → 14、macOS / iOS 14 → 15（共享隐私政策文本同步）；
  同意页新增「端侧离线翻译」一段（五语）；`docs/PRIVACY.md` 与 `site/reverb/privacy.html`
  的地址表与说明补上翻译模型下载。
- 许可：模型卡声明 cc-by-4.0（`onnx-community/opus-mt-en-zh` / `opus-mt-zh-en`），
  上游为 `Helsinki-NLP/opus-mt-*`；权重许可证与训练语料许可证是两回事，此处只记录模型卡实际声明。

### 7.6 模型上传（2026-12-18 已完成并端到端核对）

- 6 个文件已上传到主镜像 `cxyxl.cn/reverb/models/translate-opus-mt-{en,zh}-en/v1/`：
  `curl -I` 全部 200、`Content-Length` 与本地字节数逐字一致、`Accept-Ranges: bytes`；
  两个 encoder 文件经镜像下载后 `shasum -a 256` 与 `ModelCatalog` 一致。
- GitHub 兜底源 `models-v1` release 追加 6 个资产（共 8 个，含原有 ASR 两文件）：
  API 返回的 `size` / `digest` 与本地逐字一致；直链 `Range: bytes=1000-` 实测 **206 Partial Content**。
  大文件按 H327 用 `curl --http1.1` 逐个直传（`gh release create` 传大包会 unexpected EOF）。

### 7.7 真机验证（2026-12-18，Pixel 3 / Android 12，1.1.7-debug）

用 debug 包（独立 applicationId，与正式包共存）注入 10 句英文 / 9 句中文测试稿到引导单集
`xmly_track_1039736346`，逐条实测（截图为证）：

| 判据 | 结果 |
| --- | --- |
| 首下进度 | 翻译条显示「正在下载翻译模型 35% (84.7 MB / 240.8 MB)」，进度与字节数对 |
| 杀进程续传 | decoder 下到 185,646,832 B 时 force-stop，`.part` 保留；重启再点翻译从断点续到完整 193,290,224 B，生成 `.verified.json` |
| size + sha256 双校验 | 三个文件落盘字节数与 `ModelCatalog` 一致，`.verified.json` 生成（校验通过的标记） |
| 运行时加载 `libonnxruntime.so` | **通过**：模型加载完成并产出译文，证明 `dlopen` 链在真机命中（无需 `REVERB_ORT_LIB` 兜底） |
| en→zh 译文质量 | 「Hello everyone, welcome back to the show.」→「大家好 欢迎回到节目里」；「Artificial intelligence is changing the way we live.」→「人工智能正在改变我们的生活方式」 |
| zh→en 译文质量 | 「今天我们来聊一聊人工智能对工作的影响。」→「Today we're going to talk about the impact of artificial intelligence on work.」 |
| 方向判定 | 英文稿显示「译成中文」、中文稿显示「译成英文」，不跟界面语言 |
| 显示 / 收起 | 译完自动显示第二行；点「隐藏译文」后第二行消失、按钮变「显示译文」 |
| 译文缓存 | `files/transcripts/` 下写出 `<id>.en.zh-Hans.translation.json` 与 `<id>.zh-Hans.en.translation.json` |
| 断网离线可译 | 飞行模式 + 重启后点翻译，命中缓存秒显中文译文，无下载 / 加载进度 |
| 正式包覆盖安装 | `adb install -r android/dist/reverb.apk` 成功，正式包 1.1.5 → 1.1.7（versionCode 16 → 19） |

#### 7.7.1 真机基准（2026-12-19 补测，Pixel 3 / Android 12，1.1.7-debug）

用同一份 428 句英文稿（从鸿蒙那集 Short Wave 的离线转写稿注入 debug 包 `files/transcripts/xmly_track_1039736346.zh-CN.json`），冷启动进程、模型已下载、删译文缓存后点「译成中文」；计时用临时加在 `TranslationStore.runTranslate` 的日志（测完已回退），内存用主机侧每 0.5 秒读 `/proc/<pid>/status`。首轮点翻译时模型还未下载（首句含 240 MB 下载 25.7 s），以下取第二轮干净读数，首轮稳态数据附后。

| 项 | 读数 |
| --- | --- |
| 428 句总耗时 | 150,781 ms（≈151 s） |
| 首句（含模型加载 + 建会话） | 3,551 ms（模型加载约 3.3 s） |
| 单句（稳态） | 中位 319 ms，p95 503 ms，最大 3,937 ms（首轮：中位 310 ms / p95 485 ms） |
| 40 句批 | 第 1 批（含加载）18,240 ms；稳态第 2–10 批 12,495–14,800 ms，均 13,565 ms（≈339 ms/句）；尾批 28 句 10,432 ms；首轮稳态批均 13,183 ms |
| 内存（仅翻译，独立新进程） | 基线 RSS 189 MB（VmHWM 225 MB）→ 加载后 RSS ≈778 MB → 峰值 VmHWM 805 MB → 译完后 RSS ≈796 MB（模型常驻） |

与鸿蒙对照（同一份 428 句稿，见 7.8.1）：鸿蒙 97–99 s / 单句中位 194–200 ms / 40 句批均 8.2–8.4 s / 峰值 VmHWM 1.24 GB；Android 151 s / 中位 319 ms / 批均 13.6 s / 峰值 805 MB。两端推理核心同一份，差异来自设备 CPU（Pixel 3 对比鸿蒙设备 9CN0224A08003297）与 ORT 版本（Android 1.28.2、鸿蒙 1.16.3）。

### 7.8 鸿蒙真机验证（2026-12-19，HarmonyOS 设备 9CN0224A08003297，1.1.7-debug）

用应用自身 UI 走完整链路（沙箱对 `hdc` 只读，逐字稿注入改走应用离线转写）：

| 判据 | 结果 |
| --- | --- |
| 设置页首下 | 点「离线翻译模型（英译中）→ 下载」后进度到「已下载 240.8 MB」；`translate-en-zh/` 三文件 + `.verified.txt` 落盘 |
| sha256 双校验 | 设备侧 `sha256sum` 六个 onnx/json 文件与 `ModelCatalog` 逐字一致，含 `.verified.txt` 标记 |
| 杀进程续传 | zh→en 下到约 66 MB 时 `aa force-stop`，`.part` 保留；重启再点下载从 38% / 92.9 MB 起步而非从零，完成后六文件 sha256 一致 |
| 删除 / 重下 | 两方向模型均可从设置页删除（目录清空）、再下载，标记重新生成 |
| 逐字稿来源 | 顺手修掉一个既有 bug：`PlayerPage.startTranscript()` 只查下载目录，随包引导音频在 `filesDir` 里，导致「转写失败」；改为回落 `GuideEpisode.pathFor()` 后离线转写成功 |
| zh→en 译文 | 引导稿 8 句逐句译出，如「欢迎使用语音余音是一个纯本地的播客客」→「Welcome to voice-over. It's a strictly local podcast.」，第二行对照显示 |
| 显示 / 收起 / 缓存 | 「隐藏译文」→「显示译文」正常；点回即由 `reverb___guide_intro.zh-Hans.en.translation.json` 秒显，不再推理 |
| 断网离线 | `svc wifi disable` 后 `ping cxyxl.cn` 失败；清缓存 → 离线转写 → 离线翻译仍出译文，应用进程存活 |
| 主线程保护 | 曾试验把推理放主线程：模型 `open` 读 240 MB + ORT 建会话超过 6 秒，被系统 `THREAD_BLOCK_6S` 杀掉；改回 Worker 后连跑三次均正常，无崩溃、无系统 kill |
| en→zh 译文 | 应用内搜索 NPR《Short Wave》，取单集「What's wrong with the carbon cycle?」(14:13) 离线转写 428 句英文稿后点「译成中文」：428 句全部译出、第二行对照显示（如「this message comes from ted's podcast」→「这条消息来自泰德的播客」），译文缓存 `*.en.zh-Hans.translation.json` 落盘 |
| 真机基准 | 见下「7.8.1 真机基准」 |

#### 7.8.1 真机基准（2026-12-19，鸿蒙，同设备）

同一集英文稿（428 句，每句约 2 秒语音的 ASR 片段），冷启动进程、模型已下载、删译文缓存后点「译成中文」，跑两轮；计时用临时加在 `TranslationStore.runTranslate` 的日志（测完已回退，不进包），内存用主机侧每 0.5 秒读 `/proc/<pid>/status`（`VmRSS` / `VmHWM`）。

| 项 | 读数 |
| --- | --- |
| 428 句总耗时 | 97,020 ms / 98,967 ms（两轮） |
| 首句（含模型加载 + 建会话） | 7,485 ms / 7,536 ms（`TranslateWorker` 侧记 7,469 ms / 7,518 ms） |
| 单句（稳态） | 中位 194 ms / 200 ms，p95 317 ms / 322 ms；偶发长句 2.1–2.4 秒（37 字符、解码到 `maxTokens` 上限） |
| 40 句批 | 第 1 批（含加载）16,727 ms / 16,927 ms；稳态第 2–10 批 7,337–9,248 ms，两轮均值 8,189 ms / 8,388 ms（约 205–210 ms/句）；尾批 28 句 6,540–6,585 ms |
| 内存（仅翻译，独立新进程） | 基线 RSS 217 MB（VmHWM 219 MB）→ 建会话瞬间峰值 VmHWM 1,238 MB（≈1.21 GB）→ 稳态 RSS 727–735 MB；译完后模型常驻 Worker，RSS 保持约 735 MB |

说明：① 单句耗时随输出 token 数变化，不是随输入字符线性 —— 428 句里只有 3–4 句超过 500 ms，其余在 200 ms 上下；② 峰值出现在模型加载阶段（约 3–4 秒的窗口），稳态内存约 +510 MB（模型 + ORT arena）；③ 以上是鸿蒙端读数，Android 未单独采样（同一份共享 C++ 核心，首句含加载约 8 秒的观察值一致）。

鸿蒙真机过程中修掉的四个问题（都已进入最终包）：

1. `ModelStore.downloadAll()` 没建目录：ASR 的 `sensevoice/` 是 1.1.1 从 rawfile 拷贝时顺手建的，翻译是新目录，首次下载卡在 `.part` 的 `openSync`；补 `mkdirSync`（与 Android `parentFile?.mkdirs()` 同口径）。
2. ORT 版本不匹配：har 里是 1.16.3（API 16），最初按 Android 的 1.28.2（API 28）头文件 `GetApi(28)` 取空；改为按端编译、从高到低探测可用 API，并直接链接 har 的运行时（鸿蒙上 `dlopen("libonnxruntime.so")` 实测 SIGSEGV）。
3. 模型 IR 10 与 1.16.3 不兼容：算子只是 opset 14（完全支持），差的是 `ModelProto.ir_version` 一个字节。鸿蒙编译分支在内存里把 10 改成 9 后用 `CreateSessionFromArray` 建会话，**落盘模型与 sha256 一律不动**，Android / 镜像 / 兜底 release 全保持原样。
4. NAPI 字符串读取：`napi_get_value_string_utf8(env, v, nullptr, 0, &len)` 在鸿蒙上会 SIGSEGV，改成固定栈缓冲一次读取。

**Apple 端**：macOS 已补验，见 7.9；iOS 真机译文未跑，见 7.10。

**测试痕迹已清理**：2026-12-19 收尾时鸿蒙设备上用设置页「清除缓存」清空逐字稿与译文缓存、并「清空播放历史」，应用已停止；此前一轮已清过 Android 侧测试稿、两份译文缓存与两个下载模型。原中文测试稿在 Android 覆盖前备份失败，未能还原 —— 那是测试机上可重新生成的缓存，下次点「生成转录」即可重转。

### 7.9 Apple 端（macOS / iOS）系统翻译验证（2026-12-19，1.1.7 正式包）

Apple 端走的是系统 `Translation` 框架，语言包由系统提供，与 Android / 鸿蒙的 Opus-MT 是两条独立实现（对照见 `docs/TRANSCRIPT.md` 第六节）。本机（macOS 27，Apple Silicon）此前 `en ↔ zh-Hans` 语言包状态是 `supported`（未安装），这一轮从余音自己的翻译按钮把整条链路走通。

注入方式：把鸿蒙那集 Short Wave 的 80 句英文转写稿写进 `~/Library/Application Support/Reverb/Transcripts/6b1843418b841ef58e5b8981.zh-Hans.json`（`version: 6`，`episodeId` 取本机历史里已有的一集「385-美国黑人如何积累政治力量？为何亚裔难以复制？」），`open "reverb://player?id=…"` 打开播放面板（sheet），CGEvent 点底部第三个分页圆点切到转写页，再点工具栏的翻译图标。

| 判据 | 结果 |
| --- | --- |
| 语言包下载确认 | 点翻译按钮后系统弹「下载语言以翻译」，列出 英语 (美国) 与 中文 (普通话，简体)，各有「下载」，右下「完成」；弹窗挂在余音进程自己的 AX 树里（三个按钮 `1263,424` / `1263,480` / `1273,599`，各 50×24），CGEvent 点击可用 |
| 语言包下载 | 点第一行「下载」后两行同时开始下载（英文进度条刚起步、中文已到约 25%）；完成后 `defaults read com.apple.translationd` 的 `InstalledLocales` 为 `(zh_CN, en_US)`，系统资源 `/System/Library/AssetsV2/com_apple_MobileAsset_UAF_Translation_Assets` 约 815 MB |
| 译文生成 | 日志 `18:26:23.554 [Translate] 开始翻译 80 句 en→zh-Hans` → `18:29:20.193 [Translate] 翻译完成 80 句`（约 177 s，绝大部分是 815 MB 系统语言包下载；下载完成后系统自动继续，无需再点） |
| 双语显示 | 每句英文下方出现中文第二行（如「this message comes from ted's podcast」→「这条消息来自ted的播客」），翻译按钮高亮 |
| 显示 / 收起 | 再点翻译按钮第二行消失（图标恢复普通色），再点一次又出现 |
| 译文缓存 | `Transcripts/6b1843418b841ef58e5b8981.en.zh-Hans.translation.json` 落盘：`version: 1`、`source: en`、`target: zh-Hans`、`digest: aebdc3b7…`、`lines` 80 条全非空 |
| 重启缓存命中 | 退出重启后重走一遍（深链 → 圆点 → 翻译按钮），日志 `18:30:15.800 [Translate] 命中译文缓存 80 句`，第二行立即显示，无下载 / 等待 |
| 日志 | 翻译窗口（18:26–18:35）内 `[W]` / `[E]` 0 条 |

说明：① 译文质量是系统语言包的水平，ASR 稿句首小写、断句碎，译出来也碎（如「S和来自人们的实用见解」），是输入本身的问题，不是缓存或渲染错位；② 系统语言包已留在系统里（系统级资源、所有 App 共用），未卸载；③ 测试注入的逐字稿与译文缓存验收后已从 `Transcripts/` 删除，应用已退出；④ iOS 与 macOS 共用 `TranscriptTranslation.swift` / `TranscriptPage.swift` 这一份代码，iOS 真机已补验，见 7.9.1。

#### 7.9.1 iOS 真机（2026-12-19 收尾，iPhone 16 Pro / iOS 27.2.1，1.1.7 build 15 开发签名包）

iOS 上没有点击注入通道（`devicectl` 不能点屏幕，WDA runner 装不上），所以注入与取证在主机侧做，中间的手指动作由用户在手机上点：点底部迷你播放条进播放页 → 左滑到第三页「转录」→ 点翻译图标 → 系统「下载语言以翻译」→ 下载 → 完成。

注入：用 `xcrun devicectl device copy to --domain-type appDataContainer --domain-identifier com.yuyin.reverb` 把 20 句英文稿（同一份 Short Wave 稿的前 20 句，时间轴按 32 秒引导音频重排）写进 `Library/Application Support/Reverb/Transcripts/reverb___guide_intro.zh-Hans.json`（`version: 6`，`episodeId: reverb://guide-intro` —— 当时手机正在播「余音使用引导」，也是历史里唯一一集）。

| 判据 | 结果 |
| --- | --- |
| 语言包下载 | 系统弹「下载语言以翻译」→ 用户点「下载」并等完；从点下到译完约 146 s，绝大部分是语言包下载（语言包是系统级资源，手机上装过之后其他 App 也能用） |
| 译文生成 | 日志 `19:32:41.069 [Translate] 开始翻译 20 句 en→zh-Hans id=reverb://guide-intro` → `19:35:06.856 [Translate] 翻译完成 20 句` |
| 双语显示 | 截图（`devicectl device capture screenshot`，1206×2622）：转录页 20 句英文下方逐句出现中文第二行（如「this message comes from ted's podcast」→「这条消息来自泰德的播客」、「Lly graham uncovers valuable framework」→「Lly graham揭示了有价值的框架」），头部翻译图标高亮 |
| 译文缓存 | `reverb___guide_intro.en.zh-Hans.translation.json` 落盘（841 B）：`version: 1`、`source: en`、`target: zh-Hans`、`digest: a7a744f5…`、`lines` 20 条全非空 |
| 日志 | 翻译窗口（19:25–19:39）内 `[W]` / `[E]` 0 条 |
| 显示 / 收起 | 第二轮补验（容器重置、重启后，语言包已在系统里）：用户点翻译图标收起第二行、再点恢复，界面切换正常（此步无日志） |
| 重启命中缓存 | 杀掉并重开余音 → 点「余音使用引导」→ 播放页 → 转录 → 点翻译：日志 `19:54:50.217 [Translate] 命中译文缓存 20 句`，19:55 截图显示 20 句英文下方直接出现中文第二行、翻译图标高亮；缓存文件 digest 仍为 `a7a744f5…`、20 行全非空 |
| 清除缓存连译文一起清 | 用户在 设置 → 清除缓存 确认后：日志 `20:11:39.136 [Repo] 清除缓存 popular=1 份`、`20:11:39.138 [Transcript] clearAll files=2`（注入的逐字稿 + 译文缓存两份一起删）、`[AudioCache] clearAll entries=0`、`[Artwork] clearAll files=8`；`Transcripts/` 目录 0 文件 |
| 一条瞬时告警（如实记录） | 第二轮第一次点翻译（`19:49:16.882`）后 0.15 s 报 `19:49:17.031 [W] [Translate] 语言包准备失败:无法翻译`（界面此时为「需要先下载语言包，请重试」）；重试（`19:49:21.600`）后直到 `19:54:38.306` 才再次 `开始翻译` 并 `19:54:38.906 翻译完成`（0.6 s，语言包已在系统里）。**原因未定位**（仅出现这一次；疑似容器重置/重启后系统翻译服务的瞬时不可用或语言包被要求重新准备，用户未描述当时弹窗），不阻塞结论，后续若复现优先查 iOS 系统日志的 `translationd` |

**清理时踩的坑（如实记录）**：想删掉注入的两个文件，用了 `xcrun devicectl device copy to … --source <空目录> --destination "Library/Application Support/Reverb/Transcripts" --remove-existing-content true` —— 它没有只清 `Transcripts`，而是把**整个应用数据容器**清空了（`Library/Application Support/Reverb`、`Library/Preferences`、日志、封面缓存、历史、播放状态全没了；随后报 `Failed to retrieve the file node for …/Transcripts`）。这台是测试机，丢掉的是安装当天的默认数据（历史里只有引导集，设置全是默认值），没有用户数据；系统语言包在系统层，未受影响。**重启实测（19:38）**：没有重弹隐私同意页（`privacy_version` 由 cfprefsd 缓存着，与「直接写 plist 会被缓存挡住」是同一件事的两面），直接进主界面；丢的是历史与播放状态（重启后 Widget 为 `empty=true`、发现页只剩「余音使用引导」卡片），封面与热门缓存在启动时自动重建、日志 0 条 `[W]`/`[E]`。**`devicectl` 没有删除单文件的命令，也不要用 `--remove-existing-content` 去清应用容器**；要清就靠 App 自己的「清除缓存」（20:11 实测可用，见上表）或接受整容器重置。

### 7.10 未验 / 待办（如实记录）

1. ~~**真机基准数字**~~：✅ 2026-12-19 已补两端读数（鸿蒙见 7.8.1，Android 见 7.7.1）。
2. ~~**en→zh 鸿蒙推理**~~：✅ 2026-12-19 已补（428 句英文稿全译出，见 7.8）。
3. ~~**Apple 端真机译文**~~：✅ 2026-12-19 macOS（7.9）与 iOS（7.9.1）均已补验，iOS 的显示 / 收起、重启命中缓存、清除缓存连译文一起清也已补齐（7.9.1 第二轮）。1.1.7 验证项全部完成。
4. **发布已完成（2026-12-19）**：tag `1.1.7`、GitHub Release `https://github.com/cxyxlxdm/reverb/releases/tag/1.1.7`
   已发出，四端资产 `reverb.apk`（`e276e38f…`）、`Reverb.dmg`（`d9185214…`）、
   `reverb-harmony-1.1.7.app.zip`（`776ec646…`）、`reverb-ios-1.1.7-15-development-signed.ipa`
   （`12354980…`）与本地 SHA-256 逐字一致；`CHANGELOG.md` / `docs/RELEASE-NOTES.md` /
   `site/reverb/download.html` / `docs/ROADMAP.md` / `AGENTS.md` 均已同步。
   官网 `download.html` 与 `privacy.html` 已按单文件流程上传，仓库 / 服务器 / 公网三方 SHA-256 相同。
