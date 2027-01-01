# Windows 与 Linux 桌面预览

这个预览版独立于现有四端的正式版本号。首次打开后可浏览内置清单，点击节目卡片即可订阅。输入关键词并回车可同时筛选中英文清单，也可直接粘贴 RSS 或 Atom 地址。点击单集播放，再点暂停。下次启动会列出最近收听的节目，点击播放继续。

## 运行

在 [Desktop preview](https://github.com/cxyxlxdm/reverb/actions/workflows/desktop.yml) 的成功任务中下载对应系统的 Preview 附件，先解开 GitHub 提供的外层 ZIP。构建产物保留 7 天，预览包未签名，未上传正式发布渠道。

| 系统 | 启动方式 |
|---|---|
| Windows x64 / ARM64 | 解开内层 ZIP，保留整个目录，运行 Reverb.exe。包含 .NET 运行时，需要系统已安装 Microsoft Edge WebView2 Runtime。 |
| Ubuntu 24.04 桌面 | 在下载目录运行 `sudo apt install ./reverb-desktop_0.1.0~preview1_all.deb`，在应用列表搜索 Reverb。 |
| Linux 便携目录 | 安装下述依赖后解开 Reverb-Linux.tar.gz，执行 `./Reverb/reverb`。 |

## 本地开发

两端在仓库根目录运行 `python3 desktop/build.py`，目录在 `desktop/build/Reverb`，压缩包在 `desktop/dist`。Windows 需要 .NET 10 SDK 和 Python 3.10+，使用官方 WebView2 控件。Linux 使用发行版提供的 Python、GTK 3、WebKitGTK 4.1 和 GStreamer，安装示例见下。检测到 dpkg-deb 时会额外生成架构无关的安装包。

```sh
sudo apt install python3-gi gir1.2-gtk-3.0 gir1.2-webkit2-4.1 gstreamer1.0-plugins-good gstreamer1.0-libav
python3 desktop/build.py
desktop/build/Reverb/reverb
```

`desktop/ui` 只加载包内脚本，标题和作者作为纯文本显示。系统宿主负责同意状态、HTTP(S) 请求及原子替换本地文件。音频由系统 WebView 直接流式播放。RSS 响应上限 16 MiB，每源缓存前 200 条可识别的音频单集，按音频地址去重。最近收听保留 100 条，按音频地址续播，地址变更可能导致进度无法沿用。播放中约每 5 秒记录一次进度，暂停和跳转后也会记录，强制退出可能丢失最后数秒。

## 数据和边界

| 平台 | 独立数据文件 |
|---|---|
| Windows | `%LOCALAPPDATA%\Reverb\Desktop\library-v1.json` |
| Linux | `$XDG_DATA_HOME/reverb-desktop/library-v1.json`，默认位于 `~/.local/share` 下 |

文件保存同意状态、订阅地址、单集信息及最近播放进度。私人订阅链接可能带令牌，请勿公开该文件。重新打开只读取本机数据。取消订阅保留收听历史。在「关于与隐私」中再次确认撤回后清空记录。预览版没有四端备份导入、在线目录检索、下载、逐字稿、电台、音乐、跨设备同步或自动更新。

## 自动验收

工作流见 [desktop.yml](../.github/workflows/desktop.yml)。打包后逐文件解包比对，在临时目录对副本追加测试脚本。测试使用独立配置、回环 RSS、支持 Range 的 25 秒无声 WAV 和键盘输入。Windows 11 ARM64 云桌面有时会被系统首次启动界面遮住，测试进程通过 WebView2 的调试接口激活临时目录中页面的当前焦点按钮并截取页面。该路径要求同时设置测试配置目录和测试视图标志，未启用调试端口。用户程序与压缩包都不包含测试 HTTP 服务。请在独立图形会话中运行 `python3 desktop/tests/smoke.py`，它会操作窗口并截图。Linux 的 Xvfb、音频服务及依赖安装命令见工作流。

通过条件包括同意前拒绝取源、单集过滤、系统播放器时间推进、暂停、跳到第 8 秒、退出重启后保留订阅、无自动播放及续播。截图只包含测试数据。Windows Server x64 与 Windows 11 ARM64 分开记录。实际扬声器、蓝牙、休眠唤醒、真实网络下的节目可用性及其余桌面发行版需另验。
