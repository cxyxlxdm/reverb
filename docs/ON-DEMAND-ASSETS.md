# 按需资源：语音模型与翻译模型（1.1.2）

> 一句话：**安装包只装功能，模型谁用谁下。**
> Android APK 258 MB → **29.6 MB**；鸿蒙 173 MB → **15.8 MB**。不转录的人永远不下那 228 MB。

本文是设计口径。实现落点见文末「代码地图」，验收判据见第六节。

> **1.1.2 已实现（2026-12-08）**。实测产物：`android/dist/reverb.apk` 31,018,466 B（签名后
> 30,291 KB）、`harmony/dist/reverb.app` 16,207 KB。两端解包审计都过了：模型 0 命中、
> 下载器在包里。**两个源都已在 2026-12-09 上传并验证**：主镜像 `cxyxl.cn` 与 GitHub
> `models-v1` release，两文件的字节数与 sha256 都与客户端清单逐字一致，GitHub 侧
> `Range` 请求实测返回 206。
>
> **1.1.7 追加端侧翻译模型（2026-12-18）**：Android / 鸿蒙的中英双向 Opus-MT 模型同样
> 不随包、挂同一套 `ModelCatalog` + `ModelStore`，每方向 3 文件、约 246 MB。实现细节与
> 未验项见 `docs/ON-DEVICE-TRANSLATION.md`；6 个文件已于 2026-12-18 上传到镜像与 GitHub
> `models-v1` 并端到端核对（内容见下）。

---

## 一、为什么改

| 端 | 现在 | 模型按需后 |
| --- | --- | --- |
| Android `reverb.apk` | 258 MB（模型 228 + `.so` 26 + 其余 4） | **约 30 MB** |
| 鸿蒙 `reverb.app` | 173 MB（zip） | **约 15 MB** |
| macOS dmg / iOS ipa | 6.7 MB / 2.4 MB | 不变（本来就没有模型） |

两个直接收益：

1. **新装**少下 228 MB；
2. **每次更新**也少下 228 MB —— 更新是整包替换，模型留在本地不动。这条比第一条更值钱：
   现在每发一版，所有用户（包括从不转录的）都要重下 258 MB。

`build.gradle` 里 `noCompress 'onnx'` 说明模型在包里是**原样存储**的，一分压不掉 —— 只能移出去。

## 二、包里有 / 没有什么（硬规矩 4 的口径反转）

| | 1.1.1 | 1.1.2 |
| --- | --- | --- |
| `assets/sensevoice/model.int8.onnx` | 在 | **不在**（解包 0 命中） |
| `rawfile/sensevoice/model.int8.onnx`（鸿蒙） | 在 | **不在** |
| 识别引擎（`sherpa-onnx` jar / 两份 `.so`） | 在 | **仍在**（约 26 MB，压不下去） |
| 下载器（`ModelStore` / `AssetDownloader`） | 无 | **在**（判据词进 `verify-bundle` / 解包审计） |

引擎与模型是两件事：`.so` 是代码，模型是数据。这次只搬数据。

## 三、资源清单与托管

模型不随包，就必须有一个**稳定、可校验**的来源。清单**写在代码里**（`ModelCatalog`），
不引入远端 manifest：

- 理由：manifest 能让"不更新 App 就换模型"，但也让远端可以替换模型内容。模型是要喂给
  native 的二进制，**sha256 必须钉在客户端**。钉在客户端之后，manifest 只剩下"换 URL"这点
  收益，不值得多一层解析与失败态。
- 换模型的代价 = 发一版 App，与今天"模型随包"完全一样，没有变差。

```kotlin
// 当前唯一一项（Android 与鸿蒙同一份 sha256 / 字节数）
id      = "asr-sensevoice-int8"
version = 1
files   = [
  model.int8.onnx  239,233,841 B  sha256 c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51
  tokens.txt           315,894 B  sha256 f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc
]
```

**下载地址（按序尝试，逐个失败才换下一个）**：

1. `https://cxyxl.cn/reverb/models/asr-sensevoice-int8/v1/<file>`（主路，与更新同一台静态镜像）
2. `https://github.com/cxyxlxdm/reverb/releases/download/models-v1/<file>`（兜底）

> ✅ **两个源都已就绪（2026-12-09）**：主镜像与 GitHub `models-v1` 均已上传两文件；
> `curl -I` 的 `Content-Length` 与 GitHub API 返回的 `digest`（sha256）都与上表一致。
> 主镜像 `Accept-Ranges: bytes`；GitHub 兜底源 `Range: bytes=1000-` 实测返回 **206 Partial
> Content**，断点续传可用。上传踩坑与绕法记在 `docs/TROUBLESHOOTING.md` H327。

**1.1.7 新增两项翻译模型（Android 与鸿蒙同一份 sha256 / 字节数）**：

| id | 文件 | 字节数 | sha256 |
| --- | --- | --- | --- |
| `translate-opus-mt-en-zh` | `en-zh-encoder.int8.onnx` | 52,875,078 | `cb02c542d2ab3010766031f3ce04e9041ffb6bd2df15caa7c41f3aead7cfe6dc` |
| | `en-zh-decoder.int8.onnx` | 193,290,224 | `c6fe901b5bae6235237f07ac0dfb421bf2a14aaaa02d4024bd1965be5b1d215e` |
| | `en-zh-tokenizer.json` | 6,380,952 | `d0c7da27056e8f42adce9e76d8e792e5daa64e15f5acd2e7aabf0121877dd4c1` |
| `translate-opus-mt-zh-en` | `zh-en-encoder.int8.onnx` | 52,875,078 | `86b0dc5a1d5d8062583800654864aae1311fce2172bba80910d02020d3693577` |
| | `zh-en-decoder.int8.onnx` | 193,290,224 | `714881fafd326c8cb56bc6e3e542d1d106a5acf90e6abb71e20423ebf1b47875` |
| | `zh-en-tokenizer.json` | 6,381,339 | `b306d0301cf280bfd647d7067b5ade2a97b987e6d678df110703c002433643ff` |

源地址：主镜像 `https://cxyxl.cn/reverb/models/<id>/v1/<file>`，兜底 GitHub `models-v1`。
**2026-12-18 已上传并核对**：主镜像六个 `Content-Length` / `Accept-Ranges` 全对、encoder 两文件下载后 sha256 一致；GitHub `models-v1` 资产数 8（含原有 ASR 两文件）、每个 `size` / `digest` 与本地逐字一致，`Range: bytes=1000-` 实测 206。Pixel 3 真机首下 / 续传 / 双校验 / 离线可译四项通过，见 `docs/ON-DEVICE-TRANSLATION.md` 7.7。

## 四、下载器

一个下载器管所有按需资源（将来的翻译模型挂同一个），Android / 鸿蒙各一份实现，行为逐条对齐：

| 环节 | 口径 |
| --- | --- |
| 落点 | `<filesDir>/sensevoice/` —— **与旧版从 assets 拷贝的目标路径完全相同**（见第五节迁移） |
| 临时文件 | `<file>.part`，断点续传用 `Range: bytes=<已有>-`；服务端回 200（不支持 Range）则从头写 |
| 校验 | 大小 + **sha256** 全对才 `rename` 成正式文件；不符删掉重下 |
| 重试 | 每个文件 3 次，退避 1s / 3s / 8s；换下一个源也算一次尝试 |
| 并发 | 同一时刻只下一个文件、只下一个模型（全局互斥） |
| 闸门 | 走 `CellularGate`（与下载/缓存/转录前下音频同一判据）。被拦 → `Stage.NeedUnmetered`，不静默降级 |
| 取消 | 协程取消即停；`.part` 保留，下次接着下 |
| 进度 | 每 200 ms 或每 4 MB 回调一次 `(done, total)`，不逐块刷 UI |

**不做的两件事**：

- **不自动重下**：校验失败只重试 3 次，然后如实报错。反复在后台拉 228 MB 是流量事故。
- **不在启动时预下载**：默认什么都不问。用户点「生成转录」或「语音搜索」时才下（见第六节）。

## 五、迁移：老用户不重下

旧版 `SenseVoiceEngine.ensureModelFiles()` 已经把模型拷到 `filesDir/sensevoice/`，
**新下载器写的是同一个路径**。所以升级后的判定顺序是：

1. 文件存在且**字节数**对上 → 直接可用（老用户零下载）；
2. 后台补一次 sha256（228 MB 约 1~2 s，放在识别前的准备阶段，不阻塞 UI）；
3. sha 不符 / 文件缺失 / 只有 `.part` → 走下载。

第 2 步不能省：只信字节数等于给"半个文件恰好大小相同"留门，而模型损坏的表现是
native 侧崩溃或输出乱码，比下载失败难查得多。

## 六、UI

**首次使用（不打扰）**

- 点「生成转录」→ 若模型不在：一行说明「本机转写需要先下载语音模型（228 MB，建议 Wi-Fi）」
  + 进度 + 取消。下完自动接着转，不需要用户再点一次。
- 点语音搜索 → 同样会触发下载；搜索按钮转圈即可，不弹二次确认（它本来就是一次点击）。
- 蜂窝被拦 → 复用既有 `set_wifi_only_sub` 文案（五语已翻），给「重试」。

**设置页（可选管理）**

「设置 → 功能」下新增一行：`离线语音模型 · 已下载 228 MB [删除]` / `未下载 [下载]`。
删除只删模型，不动已生成的逐字稿缓存；下次转写再下。

**文案**：新增 7 条（下载中带进度 / 首次下载说明 / 行标题 / 已下载 / 未下载 / 下载按钮 /
删除确认），五语齐全。不塞没翻译的串。另外**改写**了同意页的「离线语音转文字」一整段 ——
原来写的是"随包的 SenseVoiceSmall 模型"，不改就是虚假陈述。

## 七、翻译模型的位置（1.1.7 已落地）

- **macOS / iOS 已经是按需**：Translation 框架的模型由系统按语言下载、存在系统里，
  我们的包里**一个字节都没有**（1.1.1 → 1.1.2 dmg 只涨了 94 KB，那是代码与文案）。
  所以"翻译模型按需下载"在这两端**已经成立**，不需要改。
- **Android / 鸿蒙（1.1.7）**：随包只有推理引擎（共享 C++ 核心编成 `libreverb_translate.so`，
  通过 `dlopen` 复用包里已有的 `libonnxruntime.so`）；中英双向 Opus-MT 模型不随包，
  挂**同一个下载器**（`ModelCatalog` + `ModelStore`）、同一套状态机：落点
  `filesDir/translate-en-zh/` 与 `filesDir/translate-zh-en/`，主源 `cxyxl.cn/reverb/models/`，
  兜底 GitHub `models-v1`，`.part` 续传、size + sha256 双校验、蜂窝闸门。每方向约 246 MB，
  首次翻译某个语言对时才下；设置页「离线翻译模型（英译中 / 中译英）」可分别删除。
  设计、实测与未验项见 `docs/ON-DEVICE-TRANSLATION.md`。

## 八、隐私与合规

- 新增的网络访问：`cxyxl.cn/reverb/models/...`（同一台更新镜像，但**用途是新的**：
  下载可执行模型的二进制）。按仓库惯例，四端 `PRIVACY_VERSION` **+1**：
  Android 10 → 11、鸿蒙 10 → 11、macOS / iOS 11 → 12（Apple 本端没有这份模型，
  但**隐私政策文本是四端共用的**，且 1.1.2 的 Translation 框架语言包是另一项实质变更）。
  同意页改写「离线语音转文字」整段；`docs/PRIVACY.md` 与 `site/reverb/privacy.html`
  的第三节地址表新增一行，正文两处"随包提供"同步改成"按需下载"。
- **1.1.7 翻译模型追加**：下载地址仍是既有域名 `cxyxl.cn/reverb/models/`（新路径
  `translate-opus-mt-{en,zh}-en/v1/`），用途是下载另一类模型二进制，按同一口径四端
  `PRIVACY_VERSION` 再 **+1**（Android / 鸿蒙 13 → 14、macOS / iOS 14 → 15）；同意页新增
  「端侧离线翻译」一段，隐私政策地址表与说明同步补一行。
- 下载过程**不携带**任何设备标识、订阅、收听记录：只有 `GET` 一个静态文件与 `Range` 头。
- 模型来源与许可证：SenseVoiceSmall（FunASR Model Open Source License 1.1），
  与 1.0.8 起随包分发时**同一份**，许可证页不变；Opus-MT（`onnx-community/opus-mt-en-zh`
  与 `opus-mt-zh-en`，模型卡声明 cc-by-4.0）。

## 九、验收

**解包（硬判据，方向与 1.1.1 相反）**

```bash
unzip -l android/dist/reverb.apk | grep -c 'assets/sensevoice'      # 期望 0
unzip -p android/dist/reverb.apk classes*.dex | grep -c 'ModelStore' # 期望 > 0
```

鸿蒙同理查 `rawfile/sensevoice` 为 0、`ModelStore` 在。

**真机（Android + 鸿蒙各一遍）**

1. 全新安装（清数据）→ 点「生成转录」→ 出现下载进度 → 完成 → 自动开始转写；
2. 下载中杀掉 App → 重进 → 从断点继续，不从头下；
3. 飞行模式点「生成转录」→ 明确说下不到（不是"转写失败"）；
4. 开着「仅 Wi-Fi 下载」用蜂窝点 → 被拦，切 Wi-Fi 后重试成功；
5. 老版本覆盖升级（本地已有模型）→ **不重新下载**，直接能转；
6. 设置页删除模型 → 占用归零 → 再转一次能重新下。

> **Android 已实测（2026-12-09，Pixel 3 / Android 12 / 1.1.2-debug）**：1 / 2 / 3 / 5 / 6
> 与「语音搜索触发同一下载器」全过，设备端 sha256 与清单逐字一致；断点续传从 176 MB 处
> 恢复到 82%。第 4 项因为没有 SIM（没有真实计量蜂窝）只覆盖了同分支的飞行模式 / 无网络。
> 鸿蒙端本机无 `hdc`、无连接设备，六步都还没跑。逐项证据见 `docs/TROUBLESHOOTING.md` H326。

## 十、回滚

把模型放回 `assets/`（鸿蒙 `rawfile/`）、把 `ModelCatalog` 的 `enabled` 置 false、
恢复 `build-release.sh` 的存在性检查即可 —— 下载器代码留着不影响（它只在文件缺失时才跑）。

## 代码地图

| 端 | 文件 | 作用 |
| --- | --- | --- |
| Android | `data/assets/ModelCatalog.kt` | 资源描述（id / 版本 / 字节 / sha256 / 源列表） |
| Android | `data/assets/ModelStore.kt` | 就绪判定、下载、校验、删除、进度、进程级互斥 |
| Android | `playback/asr/SenseVoiceEngine.kt` | 模型来源从 assets 改为 `ModelStore` |
| Android | `playback/asr/AsrEngine.kt` | `Stage` 由 enum 改 sealed interface，加 `DownloadingModel(done,total)` |
| Android | `data/local/TranscriptStore.kt` | 状态映射 |
| Android | `ui/screens/TranscriptPane.kt` | 下载进度（确定进度条 + 百分比 + 已下/总量） |
| Android | `ui/screens/SettingsScreen.kt` | 「离线语音模型」管理行 + 删除确认 |
| Android | `util/Bytes.kt` | 字节数格式化，设置页与播放页共用一份 |
| 鸿蒙 | `data/ModelCatalog.ets` / `data/ModelStore.ets` | 同口径（枚举带不了负载 → 进度放 `TranscriptStore.modelDone/modelTotal`） |
| 鸿蒙 | `playback/asr/SenseVoiceTranscriber.ets` | 模型来源改为 `ModelStore`；rawfile 拷贝三段整体删除 |
| 鸿蒙 | `store/TranscriptStore.ets` | `DownloadingModel` / `NeedUnmetered` 两状态 + 进度字段 |
| 鸿蒙 | `view/TranscriptPane.ets` / `view/SettingsPage.ets` | 进度屏 / 管理行 |
| 构建 | `android/build-release.sh` / `harmony/build-release.sh` | 断言模型**不在**、下载器**在** |
| 工具 | `android/tools/build-asr.sh` / `harmony/tools/build-asr.sh` | 模型落 `.asr-cache/`，并主动清掉旧的 assets/rawfile 残留 |
| 工具 | `android/tools/pack-models.sh` | 生成待上传目录并打印 sha256 / 字节数 |
| Android 翻译 | `data/assets/ModelCatalog.kt`（`translateEnZh` / `translateZhEn`）· `playback/translate/TranslateEngine.kt` · `playback/translate/TranscriptTranslation.kt` · `data/local/TranslationStore.kt` · `ui/screens/TranscriptPane.kt` · `ui/screens/SettingsScreen.kt` | 模型清单 / 推理调度 / 语言判定与缓存 / 状态机 / 翻译条与设置行 |
| Android native | `app/src/main/cpp/translate_jni.cpp` · `tools/build-translate.sh` | JNI 胶水与 `.so` 构建、模型落 `.translate-cache/` |
| 鸿蒙翻译 | `data/ModelCatalog.ets`（`ModelSpec` / `translateEnZh` / `translateZhEn`）· `data/ModelStore.ets` · `playback/translate/OpusMtEngine.ets` · `playback/translate/TranslateWorker.ets` · `playback/translate/TranscriptTranslation.ets` · `store/TranslationStore.ets` · `view/TranscriptPane.ets` · `view/SettingsPage.ets` | 与 Android 同构（Worker 线程跑 native） |
| 鸿蒙 native | `entry/src/main/cpp/reverb_translate.cpp` · `CMakeLists.txt` · `tools/build-translate.sh` | NAPI 模块与 `.so` 构建 |
| 共享核心 | `shared/native/translate/translate_engine.{h,cpp}` · `translate_cli.cpp` · `onnxruntime/` | ONNX Runtime 动态加载、分词、贪心解码；主机 CLI 自测 |
| 构建审计 | `android/build-release.sh` / `harmony/build-release.sh` | 翻译模型 0 命中、`libreverb_translate.so` 在包、下载器在包 |
| 合规 | 四端 `SettingsStore` / `Stores.swift` + 同意页 + 五语 strings | `PRIVACY_VERSION` +1、自述改写 |
