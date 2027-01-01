# 余音 · Reverb

[Windows 与 Linux 桌面预览](docs/DESKTOP.md)支持发现、追更、音阁、离线收听、逐字稿笔记、音乐歌单、分区备份、局域网同步与接力、DLNA 投播，以及哔哩哔哩和网易云音乐的原生音频播放、分 P 和歌单连播、同步歌词与字幕、选句分享和扫码登录，可在 Mac 离线体验界面，测试包独立于正式版本。

[English](README.md) · 简体中文 · [构建指南](docs/BUILD.zh-CN.md)

> 余音绕梁，隽永悠长。 · *Every echo lingers.*

一款轻量的多端播客客户端，四个原生端：**Android**(Kotlin / Compose)、**HarmonyOS**(ArkTS / ArkUI)、**macOS**(Swift / SwiftUI)、**iOS**(Swift / SwiftUI)。水墨底 + 青瓷 + 梁金配色，图标以「金色横梁 + 环绕向上的声波」诠释「余音绕梁」。

> **[Android · Google Play](https://play.google.com/store/apps/details?id=com.yuyin.reverb.android) · [HarmonyOS · 华为应用市场](https://appgallery.huawei.com/app/detail?id=com.yuyin.reverb&channelId=SHARE&source=appshare)**
>
> 余音 1.2.4（33）已开放封闭测试。请先在[测试页](https://cxyxl.cn/reverb/alpha.html)查看适用地区和年龄要求，再入群领码。用同一账号在 Google Play 确认参加测试，兑换后安装。从构建 33 起，Play 版与官网和 GitHub 原正式版的签名一致，请先备份，取得安装资格后尝试直接更新。若更新失败或已安装 Alpha 1，请保留应用并联系开发者。
>
> [下载 macOS 和 iOS 版](https://cxyxl.cn/reverb/download.html)。iOS 开发签名包仅限已登记设备，描述文件到期后需重新签名。鸿蒙版的功能范围见 [渠道差异](docs/FEATURES.md)。
>
> iOS 版 2026-11-02 加入，与 macOS 共用同一套数据 / 播放层；构建命令见 `docs/IOS.md`（其中 TestFlight 相关段落仅作历史参考）。

---

## 播客源方案（目录搜索与 RSS 直连）

播客的本质是 **RSS 订阅源 + enclosure 音频直链**。余音的取源遵循「发现走目录、播放回 RSS」的正规路径：

> **全链路零配置**：打开即用，无需登录、无需任何 API Key，公开播客源不另收费。

| 层级 | 来源 | 说明 | 成本 |
|------|------|------|------|
| **默认** | **Apple iTunes Search API** | `search?media=podcast` 检索直接返回 `feedUrl`；`lookup?id=` 取详情。全球稳定、中文覆盖好。 | 免费、无需 Key |
| 兜底① | **fyyd.de 搜索 API** | 公开播客搜索，`data[].xmlURL` 即 RSS。无需 Key、无需登录。 | 免费 |
| 兜底② | **gpodder.net 搜索 API** | 公开播客目录，返回 feed url。无需 Key、无需登录。 | 免费 |
| 兜底③ | **RSS 直连 / OPML 导入** | 用户直接粘贴 feed 地址（输入框自动识别 http/https），或从其他客户端导出的 OPML 批量导入。 | 免费 |
| 播放核心 | **发布方 RSS 的 enclosure 原始直链** | 无论从哪发现节目，播放时都回到发布方 RSS，由各端系统播放器直接流式拉取原始音频。 | 免费 |

> 为什么不用需要 Key 的目录（如 PodcastIndex）或自建代理服务？——Key 会带来配置负担且易被限流，自建服务会引入托管成本、维护与单点故障，均与「零成本、无限制、打开即用」相悖。上述全部源都是公开、免鉴权的，无需任何后端。

> 上表适用于完整功能档（Android / macOS / iOS）；HarmonyOS 采用华为商店精简档，不提供上表的
> 公开目录浏览和关键词搜索节目，但手动 RSS 取源与音频播放仍可使用。Android / macOS / iOS 随包带
> `seed_podcasts.json`；HarmonyOS 保留随包电台清单，但当前界面没有电台入口。准确边界以
> [`docs/FEATURES.md`](docs/FEATURES.md) 的「渠道差异」为准，历史商店方案不再维护。

### 关于 getpodcast.xyz
该站点（及同类下载器）本质也是「目录检索 → 解析 RSS → 取 enclosure 直链」这套模型，只是多了一层第三方 Web 中继——会带来可用性风险与潜在 ToS 问题。余音选择**直接对接 Apple / fyyd / gpodder / RSS**，更稳、更可控。

### 版权与成本
- **不转存、不代理、不抓取音频**：只流式播放发布方自己的 CDN 直链，这正是所有正规播客客户端的做法，是播客内容被设计出来的消费方式。
- **仅使用免费、公开、面向客户端开放的接口**（全部免 Key、免登录、免鉴权），**运行成本为 0**。
- 未做任何付费墙内容抓取。

---

## 技术架构 · Android

> 各端的分层、播放链路、渠道隔离与 native 模块见 `docs/ARCHITECTURE.md`，本节只是 Android 侧的速览。

- **UI**：Jetpack Compose + Material3（Compose BOM 2024.06），单 Activity + Navigation Compose。
- **播放**：Media3 1.3.1（ExoPlayer + MediaSessionService），后台播放、媒体通知、锁屏控制。
- **网络**：OkHttp；JSON 用内置 `org.json`，RSS/OPML 用内置 `XmlPullParser`——**零额外解析依赖**。
- **持久化**：一组 JSON 文件存于应用私有目录，**不引入数据库**，构建更稳。
- **依赖注入**：手写 `AppContainer`，避免 DI 框架带来的构建复杂度。

```
data/
  model/        Podcast、Episode、FeedResult
  remote/       ITunesSource(检索) · AppleChartsSource(热榜) · FyydSource · GpodderSource(兜底) ·
                RssParser · OpmlSupport · TranscriptFetcher · PodcastRepository(编排/降级)
  local/        SubscriptionStore / HistoryStore / InboxStore / ListenStatsStore /
                TranscriptStore / BackupManager … 各功能域一个 JSON store
playback/       PlaybackService(MediaSessionService) · PlayerController(门面/StateFlow)
ui/             ReverbRoot(导航) · theme/ · components/ · screens/ · share/(剪藏与足迹海报) · ViewModels
update/         WorkManager 订阅更新巡检 + 新集通知
```

## 仓库结构

- `android/` — Android 版(Kotlin / Jetpack Compose)
- `harmony/` — HarmonyOS 版(ArkTS / ArkUI)
- `macos/` — macOS 版(Swift / SwiftUI)
- `ios/` — iOS 版(Swift / SwiftUI,与 macOS 共用 `Data` / `Playback`;ipa 由下载页分发)
- `docs/PRODUCT.md` — **功能介绍**(面向使用者与评审:每个功能是什么、怎么用、各端之间有何不同)
- `docs/FEATURES.md` — **功能清单**(开发用矩阵,逐项标注平台差异;需要精确对照时以这份为准)
- `docs/ARCHITECTURE.md` — **核心技术实现**(分层、播放链路、持久化、渠道隔离、native 模块、性能规律)
- `docs/HISTORY.md` — **开发历程**(顺序与因果,以及哪里返了工)
- `docs/ROADMAP.md` — **进度、遗留问题与演进方向**(各端到哪一步、哪些路径还没验过、以后可能往哪走)
  —— 2026-12-14 起拆成五件套:没验过清单明细在 `docs/ROADMAP-OPEN.md`,已结历史在 `docs/ROADMAP-ARCHIVE.md`,
  1.0.4 / 1.0.5 发版门原文在 `docs/ROADMAP-GATES-104.md` / `ROADMAP-GATES-105.md`(原文照抄)
- `docs/TRANSCRIPT.md` — 逐字稿 / 语音转文字的实现与取舍(含鸿蒙接入 sherpa-onnx 的落地记录)
- `docs/IOS.md` — **iOS 端**:与 macOS 的共享层、工程结构、编译门、TestFlight 前置条件与流程、本机现状
- `docs/TROUBLESHOOTING.md` — 踩坑记录:现象、根因、修法、可复用的规律
  —— 2026-12-14 起为**索引**(维护约定 + 通用/Android/macOS 三节 + H 编号→块索引表);
  330 条 H 条目原文拆在 `docs/TROUBLESHOOTING-H-01..15.md`,引用「见 Hxxx」先查索引表
- `docs/PRIVACY.md` — 隐私政策(与 `site/reverb/privacy.html` 必须同步)
- `CHANGELOG.md` — 更新日志(面向使用者的版本变更记录)
- `docs/LOCAL-ASSETS.md` — **本地资产与换机迁移**(哪些东西不在 git 里、换一台电脑怎么完整重建)

> 分发登记材料与**发布运营物料**(发布文案、上传图标、商店截图、物料包)
> **不入版本控制**,只留在本地(硬规矩 19)。
> 清单与换机流程见 `docs/LOCAL-ASSETS.md`;渠道合规口径见 `docs/FEATURES.md`「渠道差异」
> 与 H70。
- `AGENTS.md` — **在本仓库工作的约定**(环境准备、构建命令、硬规矩、版本与发版、验证方式、代码与提交风格);`CLAUDE.md` 是指向它的薄指针

> `docs/PRODUCT.md` 与 `docs/FEATURES.md` 是同一件事的两种粒度:前者叙述、后者矩阵。
> 功能有变动时**两份都要改** —— 这个项目已经因为"功能改了自述没改"栽过一轮(见 `docs/HISTORY.md` 阶段七)。

## 构建

[四端构建指南](docs/BUILD.zh-CN.md)包含环境准备、构建命令、签名和配置项。
