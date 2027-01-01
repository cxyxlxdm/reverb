# Windows 与 Linux 桌面预览 0.2

在 [Desktop preview](https://github.com/cxyxlxdm/reverb/actions/workflows/desktop.yml) 的成功任务中下载对应的 Preview 附件，解开 GitHub 提供的外层 ZIP。产物保留 7 天，未签名，独立于现有四端的发布流程。正式版官网暂无下载入口。

| 系统 | 启动方式 |
|---|---|
| Windows x64 / ARM64 | 解开内层 ZIP，保留整个目录，运行 Reverb.exe。包含 .NET 运行时，需要系统安装 Microsoft Edge WebView2 Runtime。 |
| Ubuntu 24.04 桌面 x64 / ARM64 | 在下载目录运行 `sudo apt install ./reverb-desktop_0.2.0~preview1_all.deb`，在应用列表搜索 Reverb。 |
| Linux 便携目录 | 安装下述依赖后解开 Reverb-Linux.tar.gz，执行 `./Reverb/reverb`。 |

升级 0.1 前可先退出应用、复制下方数据目录留底。Windows 解包到新目录即可，Linux 可覆盖安装 deb。首次运行沿用本机同意状态、订阅和历史，按新结构补齐缺省值。不要用旧版回写新版资料。

## 对照 macOS

| 入口 | 桌面预览已提供 | 适用范围 |
|---|---|---|
| 发现 | 继续收听、内置引导与分类、搜索历史、榜单、节目与单集检索、随心听 | 默认搜索本地，在线目录与联网封面需分别开启。点卡片查看详情，再点订阅。粘贴 RSS / Atom 地址回车直接订阅 |
| 追更 | 按日期混排、批量刷新、隐藏已播完、仅离线、按剩余时间筛选 | 手动刷新。时长筛选计入倍速，缺时长的单集不参与 |
| 音阁 | 可收起侧栏、订阅、收藏、下载、待播排序、最近收听、批注、印记、按日统计 | 批注可跳转、编辑和导出文本。统计按本机播放时间累计 |
| 播放器 | 底栏、居中大封面、宽进度条、倍速、快进退、音量、顺序 / 循环 / 随机、睡眠定时、夜间模式 | 点底栏标题展开。切换简介、章节和发布方逐字稿，可检索文本、跳转和导出。系统媒体键及可播格式取决于系统媒体组件 |
| 音乐 | 在线、本地、我的音乐、批量添加、歌单改名和调序、同步歌词 | 在线支持 Audius 公开曲目。导入本地文件后可从播放页选择配套 LRC。网易云搜索交给系统浏览器 |
| 直播电台与视频 | 随包电台、自定义电台、Radio Browser、BV 号收藏和搜索 | 直播不记进度。哔哩哔哩用系统浏览器打开，未接账号及应用内视频播放 |
| 设置 | 五种语言、主题、强调色、字号、日常 / 通勤 / 睡前布局、自定义主导航及启动页、备份和隐私 | 支持 Ctrl+数字切主导航，Ctrl+F 搜索，Ctrl+逗号开设置，Esc 返回 |

尚未接入本机语音转写和翻译、局域网同步、投播、分享海报、自动更新。窗口和媒体控件使用目标系统的组件，字体、标题栏和交互细节与 SwiftUI 存在差异。

## 数据、隐私和备份

| 平台 | 独立数据目录 |
|---|---|
| Windows | `%LOCALAPPDATA%\Reverb\Desktop` |
| Linux | `$XDG_DATA_HOME/reverb-desktop`，默认在 `~/.local/share` 下 |

沿用 `library-v1.json` 文件名，内部标记 `schemaVersion=2`。每源响应上限 16 MiB，缓存前 200 条可识别的音频单集。最近收听保留 500 条，按音频地址续播，地址变更可能影响进度。播放中约每 5 秒记录，暂停和跳转也会记录，强制退出可能丢失最后数秒。下载和导入只管理 `media` 下的副本，单文件上限 1 GiB。取消订阅保留历史。撤回同意会清空记录及音频副本，保留原文件和已导出的备份。联网和数据用途见[隐私政策](PRIVACY.md)。

- OPML 只交换订阅。导入后在「音阁 → 我的订阅」刷新以获取单集。
- JSON 采用四端备份 version 1 的部分字段。支持订阅、网络单集收藏、历史和进度、批注、印记及电台。合并时按来源或音频地址去重，历史保留较新的记录。只有 GUID 且找不到单集的 Mac 印记只能查看。桌面扩展保存网络待播、印记时间点和按日统计。
- 不迁移音频文件、歌词、本机曲库、歌单、下载清单、设置或 Mac 的跨设备统计。导入文件上限 32 MiB。私人订阅和媒体地址可能包含令牌，请勿公开资料或备份。

## 开发与验收

从仓库根目录执行 `python3 desktop/build.py`。目标系统生成 `desktop/build/Reverb` 与 `desktop/dist`，在 Mac 仅准备共享资源。Windows 需要 Python 3.10+、.NET 10 SDK 及系统 WebView2。Linux 使用发行版提供的 Python、GTK 3、WebKitGTK 4.1 和 GStreamer。检测到 dpkg-deb 时额外生成架构无关的安装包。

```sh
sudo apt install python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1 gstreamer1.0-plugins-good gstreamer1.0-libav
python3 desktop/build.py
desktop/build/Reverb/reverb
```

[工作流](../.github/workflows/desktop.yml) 在 Windows Server x64、Windows 11 ARM64 和 Ubuntu 24.04 两种架构上构建，解包比对后在临时目录对副本追加测试脚本。请在独立图形会话中运行 `python3 desktop/tests/smoke.py`，它会操作窗口并截图。Windows ARM 云桌面可能被引导页遮挡，因此仅在同时启用独立测试目录和测试标志时，通过进程内 WebView2 接口激活按钮并截图，不开放调试端口。Linux 的 Xvfb 和音频服务见工作流。

| 测试阶段 | 验收重点 |
|---|---|
| podcast | 同意前拦截、回环 RSS 与大源、支持 Range 的 25 秒无声 WAV、播放时间推进、暂停、倍速、跳转、下载、收藏、队列、批注、印记、章节、VTT、备份 |
| restored | 关闭回环服务再重启，失败刷新保留缓存，不自动播放，从本地文件第 8 秒续播。检查语言、歌单及歌词交互 |
| upgrade | 写入模拟的 0.1 资料，重新启动并从磁盘核对升级后的订阅和历史 |

自动测试不能确认实际扬声器、蓝牙、休眠唤醒、系统文件选择器、外部服务可用性和其他 Linux 发行版。测试服务、测试流程和配置数据均不进包。
