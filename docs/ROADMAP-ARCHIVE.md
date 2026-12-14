# ROADMAP-ARCHIVE — 发版门历史与已结清单

> 这份是 [`ROADMAP.md`](ROADMAP.md) 拆出来的历史件(2026-12-14,文档写作规矩 2:单文件 ≤100 KB)。
> **内容照抄 ROADMAP 拆分前的原文,未改一字**;ROADMAP 只留「未完成」与「以后」。引用这里的条目时写「ROADMAP-ARCHIVE <节名>」。

## 〇、旧就地注记(2026-12-14 拆分自 ROADMAP 一)

**在架状态(2026-10-12 用户口径)**:鸿蒙 **1.0.4 已在应用市场在架**(上一版 1.0.3 亦审核通过,2026-10-01)
—— 这是三端里当前唯一的公开版本。
Android **只上过华为应用商店**,而**在架版本到 2026-10-18 之前长期停在 1.0.1**(当日用户口径:已上架更新版本 —— 版本号以控制台为准,文档不钉死):1.0.2 审核被拒,拒因就是 H120 那条
`a.gray.BulimiaTGen.f`「风险应用」误报 ⇒ **Android 暂时停止上架**。
✅ **2026-10-17 这条前置解除**(用户口径):真根因在包外 —— **APP 备案登记的签名公钥与打包证书不是同一份**,
换掉备案侧的公钥后商店侧与腾讯管家都不再报 ⇒ 见 **H200**(H120 的两条剧本与"候选包名判别"一并作废)。
**下一步计划**(2026-10-18 更新):✅ **「以后 Android 只维护一个包」已落地** —— 两 flavor 当日合并,
合并包已出并解包验收过(H205;连带翻转的那三处 —— 备案申报口径、硬规矩 1 的解包 grep 期望值、
商店包内留不留应用内更新 —— 已随 H205 逐处改口,备案侧那条见 `docs/BEIAN.md` 的功能对照表)。
**提审节奏(2026-10-18 用户口径)**:鸿蒙 **1.0.5 已提审**;Android 商店侧**在审的是 1.0.4**,
**等它过审,再把含 ASR 的那一份 1.0.5(= 合并后唯一的包)提审**。
⚠️ 「在审的 1.0.4」指的是**华为控制台侧那一份**,不是 `dist/` 里的文件:`android/dist/reverb-store.apk`
现读(全路径 `aapt2 dump badging`,退出码 0)是 `versionCode 6 / versionName 1.0.5`,**不是在审的那一份**;
而 1.0.4 的 store 包本地副本已不存在 —— 同名文件被 10-17 那次 `--store` 覆写,kit zip 里内嵌的也是 1.0.5 那份。
⇒ **要核在审版本只能回控制台,文档和 `dist/` 都顶不了**(任务 #209 的这一半仍未闭)。
⇒ 这一条决定了下一件事:**在 1.0.4 过审之前,商店侧不再动包**;1.0.6 起 Android 只有一个版本号。
macOS 走自分发 dmg,**不存在"上架"这一步**。
下表里的「就绪」只指代码与产物就绪,**不等于在架**。
⚠️ **【2026-10-17 更新,2026-10-18 两次就地订正 —— 下面这张表记的是 1.0.4 那一轮的包,已不是当前发布物】**:
双端 `*/dist/` 现在是 **1.0.5 的最终批次**(`versionCode 6 / 1000005`),以 `ls -lT` 实测为准:
鸿蒙 `reverb.app` 1,127,580 B @ **10-17 22:43:18**(+ 同批 `reverb-symbol.zip` 656,400 B)、
Android **唯一那份** `reverb.apk` 65,028,676 B @ **10-18 22:51:18**(+ 同批 `reverb-mapping.txt` 43,680,899 B)
—— 这一份是**合并两 flavor 之后重打的**(H205),它顶掉了当日 22:44:36 那一份;
后者的副本在 `_backup-1.0.5-published-1018/`,**那一份才是已经传到 GitHub Releases 的**。
`reverb-store.apk` 3,580,267 B @ 10-17 22:46:10、`reverb-store-mapping.txt` 43,443,155 B、`reverb-store-submission-kit*`
是**合并前的历史文件** —— `build-release.sh` 已不再产出它们(参数只剩 `--bundle`),留着只作备查。
⚠️ **同字节数不等于同一个包**(硬规矩 20 那条判据当天又用上一次):已上传那份与合并重打这份**同为 65,028,676 B**,
SHA-256 分别是 `6ac12c3d…` 与 `f3fc9622…`(10-18 现算:本地两份 `shasum -a 256` +
`gh api repos/cxyxlxdm/revert-cast/releases/latest --jq '.assets[0].digest'`)
⇒ **Releases 上挂着的仍是合并前那份 1.0.5,合并后的这份还没上传**。
⚠️ 原文写的「Android 17:07 / 17:09、鸿蒙 17:10」是**同日更早那一批**,当晚已被这几份顶掉,
而早先那两批的归档连同 1.0.4 的备份一起在 10-18 清掉了 —— **同一版本号一天内出几份,只能按 mtime + SHA 认**。
两套商店截图与两份提审 kit 与这三份同批重建 ⇒ 硬规矩 20 这一侧已闭合。
**分发侧(2026-10-18)**:Android 1.0.5 已传公开仓 `revert-cast` 的 Releases(tag `1.0.5`,资产 `reverb.apk`),
应用内更新的指针随之移过来;官网首页那 4 张 `site/reverb/shots/*.jpg` 已重新部署。
**仍没闭的是缓存那批的运行侧判据**(断网实跑三条,见门 3 与三-A),包侧判据按解包 grep 复跑过(门 4)。
**⚠️ 2026-10-24 改口,Android 那半已经闭了**:断网实跑 / 300 MB 预算 LRU / 两口径互不影响三条**在 Pixel 3 全部现跑过**,
逐条读数(含四条曾经的假读数)写在 **H211**;门 3 那一行与三-A 的 ①②③④⑥ 按那份改口。
**仍未跑的**:①②里的**鸿蒙侧**(本机 `hdc list targets` = `[Empty]`)、⑤ 蜂窝闸门(与 H166 同一寸,造不出真实蜂窝计费网)、
⑦ `dataTransfer` 取舍、⑧ 里「release 包里有没有电台那条」—— 那条现在确实是 0,因为 `dist/reverb.apk` 比改动旧,
**发 1.0.6 重打后必须变非 0**(H211 教训 ⑦)。


| | 已出包 | 主干当前 | 分发 | 状态 |
|---|---|---|---|---|
| **Android 自分发版** | 1.0.3(versionCode 4)`dist/reverb.apk` = 63,408 KB,**解包验收过** | **1.0.4 已出包(versionCode 5)`dist/reverb.apk` = 64,958,828 B / 168 条目,解包验收全绿**(当前这份是 **2026-10-10 09:27 的第十三次重打**,上游是「追更 = 全部订阅频道的全部单集」;判据见门 5「第十三 / 第十四次」那两段。核心成对判据:`classes.dex` 里 **`persisted=` / `parse=` / `sort=` 新 1 / 旧 0**) | 官网 / GitHub Releases | ⏸ **暂不发布**(Android 整体暂停,2026-10-01)。体积大是因为内置 57 MB 语音模型 + 1.6 MB `.so`。**这条不经商店审核**,所以那个拒因与它无关 —— 用户这次给的是"上架"口径,自分发渠道此前公开发过哪些版本**不在本次口径内**,别当已上线写。**⚠️ 2026-10-17**:暂停令的前置已解除(⇒ H200),而自分发这一份现在多了**应用内更新**(每次冷启动读 GitHub 公开发布页的 latest 接口,见 A19 与 H199)。**✅ 2026-10-18:1.0.5 的 `reverb.apk` 已传公开仓 `revert-cast` 的 Releases(tag `1.0.5`,资产名沿用 `reverb.apk`)**,应用内更新的指针随之从 1.0.4 移到 1.0.5;`gh api repos/cxyxlxdm/revert-cast/releases/latest --jq .tag_name` 与 `--jq '.assets[0].digest'` 两条已核过(前者等于新版本号,后者等于本地 SHA-256)。**latest 是哪版永远现算,别抄这一句。**
⚠️ **同日合并 flavor 后本机重打了同名包**:现役 `dist/reverb.apk` 65,028,676 B @ 10-18 22:51:18 的 SHA-256 是 `f3fc9622…`,
而 `--jq '.assets[0].digest'` 现读 `6ac12c3d…` —— **两个包同为 65,028,676 B 而字节不同**(判据见上一节注记与 H154 那轮)。
⇒ **Releases 上挂的仍是合并前那次构建**;要不要把它换成合并后的唯一那份**尚未拍板**;要换就按硬规矩 20 三处核 SHA。 |
| **Android 大陆商店版** | 1.0.3(versionCode 4)`dist/reverb-store.apk` = 3,428 KB,**解包验收过** | **1.0.4 已出包(versionCode 5)`dist/reverb-store.apk` = 3,534,995 B / 165 条目,解包验收全绿**(当前这份是 **2026-10-10 09:37 的第十四次**,只重打 store —— 上游是解包验收抓出来的 **H169:store 关于页五语漏改「追更」栏与「待播」段**。`lib/` + 模型 + `RECORD_AUDIO` 三项仍为 0(权限清单 10 行整份打印过,与旧包逐字节相同);15 条新串 new=1/old=0、7 条旧串 new=0/old=1) | **目前只在华为应用商店**(不是"大陆各家") | ⛔ **在架版本停在 1.0.1**(史实不变:1.0.2 提交审核被拒,拒因是 H120 那条 `a.gray.BulimiaTGen.f` 风险应用误报)。**但「Android 暂时停止上架」这条前置已于 2026-10-17 解除** —— 真根因不在包里,是**备案登记的签名公钥 ≠ 打包证书**(在包外面),换掉备案侧公钥后华为侧与腾讯管家都干净了;**「候选包名判别」那条从未做、也不再需要做**,申诉与 CA 证书两条同样出局 —— 完整的根因、三条出局的判别与不变式(三处 signer 一致)见 **H200**,**不要按本节 10-10 之前写的那套修法行动**。**当前状态(10-18 晚间三次更新)**:~~两份上架包材料齐备、待**用户本人**提交市场~~ ⇒ **Android 商店侧在审的是 1.0.4**;当日更早那句「商店已上架了更新版本」(#208 那轮,2026-10-18 用户口径)与它的先后**以华为控制台为准,文档不钉死**。**等 1.0.4 过审,再提审含 ASR 的那份 1.0.5 = 合并 flavor 后唯一那份。** 鸿蒙侧 **1.0.5 已提审**。
⚠️ 本行「主干当前」列写的是**合并前的 store 包**,`build-release.sh` 已不再产出它(H205);且 **1.0.4 过审之前商店侧不再动包**。1.0.4 那一轮「包已出好但先别传」的句子**已过期**,只作为当时的记录留着。 |
| **HarmonyOS** | 1.0.2(versionCode 1000002)`dist/reverb.app` ≈ 952 KB | **1.0.4 已出包 —— 第十三次(2026-10-10 09:26)`dist/reverb.app` 1,098,727 B** / `entry-default.hap` 2,454,922 B / 18 个文件 / versionCode 1000004 / `app.debug=false`;核心串证:`modules.abc` 里 **`末次合并` 新 1 / 旧 0**,`resources.index` 里关于页追更那句**五语各 new=1 / old=0**。前几份曾依次留在 `dist/_backup-1.0.4-preGateWording-2337/`、`_backup-1.0.4-preInboxFull-0925/`,**这两批 10-18 已随 dist 备份清理删除**(见本节开头注记与 H204) | 仅应用市场 | ✅ **1.0.3 已在架**(审核通过,2026-10-01;签名经过见 H123)。审核提的那条 1.0.4 必修项(主题「跟随系统」要重进才生效)**已修并真机复验过**(H126,2026-10-06)。1.0.4 的包**已于 2026-10-12 确认上架**。✅ **1.0.5 的包已重打并解包验收过**(versionCode 1000005,当前 `dist/reverb.app` 1,127,580 B @ 10-17 22:43:18,与 `reverb-symbol.zip` 656,400 B 同批),**截图与 kit 同批**;✅ **1.0.5 已提审**(2026-10-18 用户口径;过审与否以控制台为准);**缓存功能运行侧未装机验** —— 见三-A 与门 3 |
| **macOS** | **1.0.6(build 3)** — `dist/余音-Reverb-1.0.6-universal.dmg` **4,769,509 B** @2026-10-25 15:50 / sha256 `fa6fbbb9cabe…cccf08c0d` / `lipo -archs` = `x86_64 arm64` / 包内二进制 `minos 13.0`。⚠️ **同日 15:50 按新码重打过一次**(14:58–15:40 动了 `Sources/` 的那批体检修复 ⇒ 硬规矩 20);早上 08:56 那份 4,766,205 B / `d0da1c94…ddae50` **已归档在 `dist/_pre-rebuild-1025/`**,不是被覆盖没了。历史包 `dist/余音-Reverb-1.0.2-arm64.dmg` 仍是 9 月 20 日**另一台老机器**打的单架构件(只作参照,不能顶替) | **M1–M12 / D1–D7 全部代码侧落地(2026-10-25,逐条见 `docs/MACOS-GAPS.md` 的「已对齐」列)**:三 tab + 音阁六段、发现页分类排序、批量入队、备份分区选择 + 空序守卫、播放态恢复 + 两级缓存(300 MB 音频 / 20 MB 封面)与两行清除、发布方逐字稿、关于页 / 许可页 / 同意门、详情页对齐;`Info.plist` = 1.0.6 / build 3 | 自分发 dmg,**不存在"上架"这一步**(2026-10-01 用户确认:macOS 无需上架) | ✅ **出包在本机跑通**:10-24 傍晚 Xcode 许可 accept 后 `selftest-verify.sh` / `swift build -c release` / `./package.sh` 三道门全绿,10-25 复跑并出了上面那份 1.0.6(`verify-bundle.sh` 架构集合 / 判据词 / 4 套 `.strings`(各 276 键)/ `Info.plist` 三键 / adhoc 签名全过;`find … -newer` 对 dmg 判据 0 命中,并做过阳性对照)。**⚠️ 运行验收:15:50 第一次真跑起来了一半,另一半被"屏幕锁着"挡住。**
**有运行证据的**(1.0.6 新包,`~/Library/Application Support/Reverb/Logs/reverb.log` 本次会话那 2.3 KB):
启动读回播放态 `cur=xmly_track_1026792173 ctx=41@0` → `restore … mode=SEQUENTIAL` →
`playEpisode … 源=缓存 resume=719000ms` → `AVPlayerItem readyToPlay` ⇒ **M7 跨启动恢复、M8 命中音频缓存、
中-6 那条"续播进度归零"在正常路径上没归零**三条同时落地(719000ms 与盘上 `history.json` 的 `positionMs` 逐字相同);
另有 `[Artwork] 本地封面 55 张 5627KB` + `cached art_ba42734fcf2bc7e1.jpg`(M9)与
`refreshPopular → Charts top → iTunes lookupBatch → 28 频道`(发现页网络链)。
**本次会话 `[W]`/`[E]` 行 0 条、`DiagnosticReports` 无 Reverb 崩溃件、`quit` 后进程干净退出。**
**仍无证据的**:界面一帧没看到,所以排序面板的拖 / 箭头 / 落盘、同意门、关于 / 许可页、清空二次确认、
缓存那两行按钮、自动续播全部照旧(清单在下面三-A)。
**拦路的是环境不是代码**:15:51 那一次 `count of windows` 对 Reverb 报 0,查下来是**整机 GUI 会话锁在登录窗**
—— 同一条枚举语句(遍历所有非后台进程取窗口数)**返回的是一张空表**,而 `frontmost` 取到的是 `loginwindow`,
`screencapture -x` 出全黑帧;所以那个 0 不是"应用没建窗"。解锁需要维护者本人输密码,代理不代做。
▶ **上面那两句「仍无证据的:界面一帧没看到」到同日 18:21 作废了一半** —— 维护者解锁之后,17:03–18:21
用同一份 15:50 的包在本机跑了**一轮真运行验收,零源码改动 ⇒ 包没重打**:19 项里 **12 ✅ / 5 ◐ / 2 ✗**
(D1 地区下拉、D3 追更落盘 300 条两条**仍无运行判据**,原因与阳性对照逐条写在 `docs/MACOS-GAPS.md` 六;
那一节是本表所有「一帧没跑过」尾巴的现行口径)。顺带查出**一处界面缺陷并按"待拍板"处理,不改码 ⇒ 没触发重打**:
设置页缓存那一格只在进页面与清除后重算,窗口常驻期间不跟磁盘变 —— 取证时读过一个不再变化的 572 KB,
现象/根因/取舍见 **H215**。
**原 2026-09-29「出包与运行验收固定在另一台机器」的分工已被 10-24 的实测推翻(那台老机的六层拦路见三-A 最后一行与 H124 补记);这条边界要不要正式改口,由维护者拍** |

> 产物尺寸是**上一版实测值**,新版出包后要重新量(尤其鸿蒙这次改了资源与混淆口径)。

**1.0.3 Android 两渠道的解包验收**(2026-09-29 21:2x,硬规矩 1 的口径;处理量先摆出来:
`reverb.apk` 168 条目 / dex 1 个 6,364,616 B,`reverb-store.apk` 165 条目 / dex 1 个 6,352,056 B):

| 判据 | 期望 | default 实测 | store 实测 |
|---|---|---|---|
| `aapt2 dump badging` 包版本 | 两端都 4 / 1.0.3 | ✅ `versionCode='4' versionName='1.0.3'` | ✅ 同左 |
| `lib/` 条目 | default 1 / store **0** | ✅ `lib/arm64-v8a/libreverb_asr.so` 1,679,264 B | ✅ 0 |
| `whisper-model` 条目 | default 1 / store **0** | ✅ `assets/whisper-model.bin` 59,707,625 B | ✅ 0 |
| `RECORD_AUDIO` | default 1 / store **0** | ✅ 在(9 条权限) | ✅ 0(7 条;比 default 少 `RECORD_AUDIO` + `MODIFY_AUDIO_SETTINGS`) |
| 目录接口 URL(在线目录已恢复,H70) | **两侧都非 0** | ✅ dex 内 `itunes.apple.com`=1 / `fyyd`=3 / `gpodder`=3 | ✅ 同样 1 / 3 / 3 |
| 签名方案 | v2+v3,并**显式补 v1** | ✅ v2 true / v3 true;v1 见下 | ✅ 同左 |

**v1 的判读口径**(容易自己骗自己,写死在这里):`apksigner verify --verbose` 对这两包都报
`Verified using v1 scheme (JAR signing): false` —— **这不是没补上**,而是 minSdk≥24 时平台安装校验
根本不采用 v1,apksigner 如实报"不采用"。要看块在不在,用 `jarsigner -verify`(两包都回
`jar verified.`)或直接查 `META-INF/REVERB.SF` + `REVERB.RSA` + `MANIFEST.MF` 三件齐不齐。
补签这一步在 `build-release.sh` 里,不是 gradle 的 `enableV1Signing`(AGP 8.5 在 minSdk≥24 会忽略它)。

**没扫的**:两包的 dex 里没有再核 `BOOT_COMPLETED`(1.0.3 删掉的那条权限)—— 上面权限清单
已经证明它不在 manifest;至于**代码里**是否还残留接收器类,本轮没扫。

功能完整度(以自分发 Android 版为基准 100%):

- **macOS ≈ 95%**:少真实频谱与后台更新巡检(均为平台限制),多一项「系统级词级转录」质量更好
  (**「批注」2026-10-01 已同构,Android / 鸿蒙已真机跑过(2026-10-05 / 10-07),macOS 仍一帧没看过**)。
  **2026-10-25 这一轮把 `docs/MACOS-GAPS.md` 里 M1–M12 / D1–D7 全部按 Android / 鸿蒙口径补齐了代码**
  —— 完整度缺口因此只剩上面那两条平台限制,**但"补齐"只到编译与解包断言这一层**,运行侧零帧(见三-A)
- **HarmonyOS ≈ 85%**:少真实频谱、少本机语音转写;其余对齐(**「批注」2026-10-01 已同构,并已在这台机上真机跑过六条里的四条 + 备份恢复一整圈**)
- **Android 大陆商店版 ≈ 85%**:少真实频谱、本机语音转写与内置种子;在线目录与电台已恢复,与 HarmonyOS 同档

> ~~一处待统一的小事:macOS 版本号写的是 `1.0`,另两端是 `1.0.0`~~
> ✅ **2026-09-10 已统一并动态化**:三端都是 `1.0.1`,且 App 内展示一律**运行时读取包信息**
> (Android `BuildConfig.VERSION_NAME` / 鸿蒙 `bundleManager` / macOS 读 `Info.plist`),
> 字符串资源里不再写死版本 —— 以后发版只改构建配置一处。


## 一、发版门历史(1.0.2–1.0.5)

### 1.0.2(代码已齐,待正式出包)

两个功能都已在主干实现并过验收(2026-09-13),版本号 bump 与发布材料统一在出包时做:

- **频道分享(三端)**:频道详情页生成含频道 Logo、频道名、简介与「余音 · Reverb」落款的水墨图片,
  交给系统分享面板;不分享 RSS 地址,避免私有订阅源凭据泄露。
  已完成:三端真机验证(macOS 卡片与 ShareLink 面板、Android 两渠道真机、
  鸿蒙 ShareKit 面板与快进不空白探针)。
- **系统级备份(Android Auto Backup + 鸿蒙 BackupExtensionAbility)**:
  白名单数据进用户自己的系统云(H84 记录的决策翻转)。已完成:双渠道 debug 解包
  (manifest + 两份规则各 9 项 include)、鸿蒙 hap 解包、真机 `bm dump` 注册确认
  与数据路径核对;隐私文案五语种同步且**未升 PRIVACY_VERSION**(不重弹同意页)。

**出包前清单**(✅ 2026-09-20 已出包;分发平台的运营事项——截图重拍、物料包重建、
渠道安全扫描、官网部署核验——都不在此文,记在本地运营手册):

1. ✅ 版本号:Android versionCode 3 / versionName 1.0.2,鸿蒙 1000002 / 1.0.2,macOS 1.0.2(8795273)
2. ✅ release 包解包复核(硬规矩 1 全套):商店渠道 native/模型 0、目录接口 grep 4、
   权限无 RECORD_AUDIO;两渠道 allowBackup=true + fullBackupContent 9 项 include +
   dataExtractionRules(云+迁移两段各 9);鸿蒙 release .app 的 modules.abc 目录接口 grep 3、
   BackupExtension + backup_config 8 项 include、权限仅 INTERNET/GET_NETWORK_INFO/KEEP_BACKGROUND_RUNNING;
   版本号三包核对一致
3. ✅/⬜ App 内备份恢复跨端链路已验:桌面 reverb-backup.json(订阅 31/历史 100/统计 88/设置)
   经 hdc 推到鸿蒙 Download → 设置→恢复备份→选文件 → hilog「恢复订阅 31 条/恢复下载 1 集/
   恢复完成 importedSettings=true」,订阅/历史/收听统计页面均实数据渲染(2026-09-20 debug hap 真机)。
   ⬜ 剩系统云备份链路:Android 已验(LocalTransport,见三-A);鸿蒙等市场包发布后走
   (debug 包不进备份选项清单,见 harmony-cloud-backup 卡口)

### 1.0.3(鸿蒙市场包**已出包、解包核对全绿**,2026-09-29 20:05)

2026-09-29:三端里这轮只有鸿蒙要出市场包(Android 代码同批已齐,出包时 bump versionCode 4;
macOS 的 1.0.3 尚未出包 —— 它的播放模式是**同日在 1.0.3 定稿之后**才同构移植过去的,不会回到 1.0.3 那两节
的对外说明里,见 FEATURES.md 该行与 CHANGELOG 的 1.0.4 节)。

- ✅ 版本号:`harmony/AppScope/app.json5` → versionCode 1000003 / versionName 1.0.3
- ✅ `CHANGELOG.md` 1.0.3 节已定稿(对外版本说明的上游)
- ✅ 硬规矩 5 同步:关于页 `about_p_features` 补「播放模式」一项,五语种 × 两端共 10 份文件;
  顺手改掉 fr 一处拼写(`statististiques` → `statistiques`,两端各一处,原本就在)
- ✅ release 模式编译与打包都过(`entry/build/release/…/entry-default-unsigned.hap` 2.36 MB)
- ⚠️ **`SignHap` 失败(2026-09-29 白天,已于当晚 20:05 解决并出包)**:DevEco 的自动生成签名在 09-26 把
  `build-profile.json5` 的 **release 段**一起改写成了绑临时测试包名的 debug 材料。
  - ✅ **配置侧已回滚**:从覆盖前的两份备份(`~/Documents/cast-backup-20260925`、
    `~/Downloads/LANDrop/reverb-migrate-secrets-20260920`,都是 08-15 那一版)整段恢复 release 段,
    拿回 `./signature/reverb.{p12,p7b,cer}` + keyAlias **`yuyin`** + 两串加密口令;
    动手前把当时的配置与 material 存进 `~/Documents/reverb-signing-recovery-20260929/`(可退)。
  - ✅ **卡口加进 `build-release.sh`**:开跑前 1 秒校验「release 段指向 signature/*」
    「profile 的 bundle-name 等于 app.json5」「profile 的 type 是 release」,不合格就打印修法。
    两个方向都实测过(坏配置三条全中并退出、好配置放行)。
  - ⚠️→✅ **明文口令这条路的终局:回滚不可行,只能重做签名材料。** 回滚带回的 08-15 密文解不开 ——
    解密密钥 `harmony/signature/material/` 在 09-26 12:14 被重写,而 material 是**每个目录一套随机密钥、
    全盘没有旧副本**(与 `~/.ohos/config/material/`、IDE 的 `…/DevEcoStudio26.0/options/data2/material/`
    逐套试解,三套都解不开那两串),于是报 `00303242 … unable to authenticate data`(GCM authTag 不过)。
    **判定方法(比试错快,可复现)**:直接调 DevEco 自己的
    `hvigor-ohos-plugin/src/utils/decipher-util.js` 的 `decryptPwd(path.resolve(storeFile,'..'), 密文)`,
    并拿一份**已知能签成功的配置**当对照(09-26 自动签名那份的 default 段能解出 11 位明文) ——
    对照不过说明是判定实现写错了,不是密文失配。自研复刻版曾把 default 段也判成解不开,就是假阴
    (坑在 `material/fd/0|1|2` 是**子目录**,得读子目录里那个 16 字节文件)。
    **由用户本人**在 DevEco 重做签名材料后出包;代填口令、代改签名文件、代回滚都不做(见 H123 教训 ⑦)。
  - ⬜ 明文口令若确实找不回:只能新 CSR → 平台重发一张发布证书 + Profile。
    **前提**是先在分发平台后台核实没有以旧证书提交/过审的版本(同包名换签名会断已装用户的升级路径,H82 前提)。
  - ℹ️ 私钥与证书本体都完好(`harmony/signature/reverb.*` 自 08-15 未动、Profile 有效期到 2029-08)。
- ✅ **市场包已打出并核对通过**:`dist/reverb.app` 1032 KB(hap 2 359 391 B)+ `reverb-symbol.zip` 616 KB。
  签名这一关的完整经过(自动签名覆盖 → 回滚配置带回旧密文 → material 失配 → 用户重做签名材料后
  又因 material 每层残留两份文件报 `00303121`)记在 **H123**,含可复现的判定方法。
- ✅ 解包核对(硬规矩 1,**两侧都验**,处理量:hap 内 17 个文件 / 解包后 2 357 081 B,
  连 .app 外层共扫 20 个文件 / 4 717 447 B):
  - 目录接口「有」侧:`modules.abc` 里 itunes.apple.com=1、fyyd=3、gpodder=3(均非 0)
  - 「没有」侧:`debugKey` 0 命中(20 个文件全扫)、`RECORD_AUDIO` 0、whisper 相关 0
  - 权限恰好三条:`INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`
  - `BackupExtension`(带 `$profile:backup_config`)+ `FeedUpdateExtension`(workScheduler)都在;
    `backup_config.json` 的 `includes` **8 项**齐全,`allowToBackupRestore=true`
  - 版本一致:`module.json` 与 `pack.info` 都是 1000003 / 1.0.3,`bundleName=com.yuyin.reverb`、
    `debug=false`、`buildMode=release`、`apiReleaseType=Release`
  - 硬规矩 5 复核:五语种关于页在 `resources.index`(75 568 B)里都能搜到播放模式一行
    (简中「顺序」/繁中「順序、單曲循環」/英 sequential / 法 modes de lecture / 西 modos de reproducción)
  - 未覆盖范围:**没有装机实跑**(市场包只解包核对;真机验证按惯例走 debug hap + 临时测试包名),
    签名链有效性依赖 AGC 上传时的校验;`libc++_shared.so`(1.26 MB)与 `libreverb_pcm.so`(58 KB)是
    预期的 native 件,未逐项反编译
- ✅ **debug 签名同日也由用户修好**:`build-profile.json5` 的 default 段现在指向真实存在的 `.p12`,
  profile 绑**正式包名** `com.yuyin.reverb`、`type=debug`;`assembleHap -p product=default -p buildMode=debug`
  的 `SignHap` 跑过(7.7 s),产出 `entry/build/default/outputs/default/entry-default-signed.hap` 3.84 MB。
  **只做到"能签",没有装机**(正式包名可能与设备上已装版本签名不同,覆盖安装要先问用户)。
  修好之后按 H123 教训复验过 release 段:三段材料路径、`keyAlias=yuyin`、profile 绑 `com.yuyin.reverb`
  且 `type=release` 全部未变,两串口令密文仍能解 —— 所以 20:05 那个市场包不必重打。
- ⬜ 分发平台的运营事项(截图重拍、物料包重建、审核提交)按惯例不在此文,记本地运营手册

---

## 二、2026-10-02 三端全局复核(A2)

### A2. 2026-10-02 三端全局复核(**只核不改**,逐条都拿 `文件:行号` 反查过)

起因是两条用户反馈(播放态跨启动,见 H129)之后做的一轮全仓复核:七路并行只读排查 + 逐条反查。
分三级的判据是「会不会让功能不成立 / 政策说的话与包或代码不一致」,不是改动大小。
**编号口径(2026-10-06 写死,免得下一轮又当成漏做或错位)**:A2-1 用表格的 1–5,A2-2 用 6–12,
A2-3 用 11–19 —— **两个小节的号段有重叠**(A2-2#11「macOS 备份导出没有勾选」≠ A2-3#11「批注挂错集」;
A2-2#12「日志四行」≠ A2-3#12「override 被重试吃掉」),所以**引用必须带小节前缀**,单说「#11」没有意义。
这两条后来追加的条目各归了自己该在的小节(批注挂错集是「三端同形的窄窗口」,在 A2-3;日志四行是「三端实现不一致」,在 A2-2)。
**处理进度(2026-10-06 更新)**:A2-1#1/#2(日志与政策对齐,H131)、A2-1#4/#5(政策页两处失真,**两份文本 + 站点全部到位**)
—— ✅ **2026-10-06 已上线**,但过程里挖出两件事,都记进 H144:
① **rsync 的源目录 `/Users/liang/Documents/web/` 是 9-20 的手工快照,比仓库少一整轮改动** ——
按维护者给的那条命令原样跑,线上一行都不会变而退出码是 0。所以上线前必须先把仓库那份
`site/reverb/privacy.html` 覆盖进部署目录(旧的那份已备份到 `/Users/liang/Documents/web-deploy-backups/`)。
② 覆盖前逐字读了新页面,发现**「批注进系统备份」这句对在架的鸿蒙 1.0.3 不成立**(解包实测白名单 8 项、
不含 `notes.json`),照发就是让线上页替旧版本承诺旧版本没做的事 —— 已补「自 1.0.4 起才进入这份白名单」
的限定(`docs/PRIVACY.md` 与 `site/reverb/privacy.html` 两份同步),然后才发。
**验收 = 三方 SHA-256 逐字节相同**:仓库 = 服务器文件 = `curl` 回来的线上页(最终那份 `379e606026e874…` / 17,277 B,前一次 `7c93008c91ae55…`),
线上正文「自 1.0.4 起」三处各命中 1、权限表里 `开机广播` 那一 `<tr>` 命中 0 而「也不申请开机广播」命中 1。
再补一处**页面自己违反自己**的失真:顶部「最后更新」还写着 9-13,而 10-05/10-06 已改过四组正文,
而第十节承诺"如有更新就改这个日期" —— 已改成 2026-10-06 并第二次上线(应用内没有政策快照,同意页是摘要+链接,
所以只有这两处;逐条见 H144 教训 ⑤)。部署流程与主机信息写进了 `docs/STORE-OPS.md` 第四节(不入库那份),#74 结案。
**2026-10-08 被要求「部署网站」时按三方哈希复核过:隐私页无待部署增量**(仓库 = 服务器 = 线上,
`379e606026e874…` / 17,277 B,两个域名均 200;三处政策口径在线上逐条 grep 到),
所以 `CHANGELOG.md` 1.0.4 待办里那条「官网隐私页还有一次重新部署要做」当时已过期,已改口。
**这一轮站点真正的动作在首页,而且方向相反**:`index.html` 线上写「HarmonyOS NEXT 已上架」而仓库仍写「已发布」
(鸿蒙 10-01 过审,线上才是对的)⇒ 这次是**把线上回写进仓库**(哈希与线上/服务器一致的 `3d7a96ab…` / 129,537 B),不是上传。
**规律:「仓库是上游」只规定权威源,不规定时间顺序 —— 手工部署的副本漂移是双向的,
所以第一步永远是取线上哈希 + 读 diff 判方向;三方全等时"执行部署"是一次零字节变化的空动作。**
逐条见 **H144 的 2026-10-08 补记**。1.0.4 若要发布,真正的发布动作是往**公开仓** `revert-cast` 的 Releases
传新资产(首页那个链接已核过是指向它,不是私有的 git remote,别改)、以及鸿蒙在应用市场提交新版本。
A2-2#6/#8(macOS 逐字稿的 version 门与出口不变式,H134)、A2-2#9(鸿蒙睡眠倒计时,H132)、A2-2#12(日志四行两端双向补齐,H142)、A2-3#11/#13(批注那一集 + 备份幂等,H133)、
A2-3#15(macOS 频道缓存走去抖通道,H135)、A2-3#17(macOS 出包验收从"只打印"改成"断言 + 退出码",本机自检 pass=9 fail=0,H136)、
A2-3#16(鸿蒙逐字稿渲染路径的整表回溯换成 O(1) 判据,等价性 fuzz 17,603,485 次 0 不一致,H137)、
A2-3#14(批注的读盘与恢复三端同形归一:倒序 + 负值归 0,H138)**已改掉**;
A2-2#10 与 A2-3#12 是**查过之后判定"不该照原方案改"**(理由写在码旁与 `ARCHITECTURE` 第五节,别再当漏做加回去)。
**剩下的**:A2-1#3(要产品选路线:移出编译树 or 改政策措辞)、~~A2-2#7(macOS 读官方稿 —— 整块功能移植,排在构建机出包之后)~~(**2026-10-25 已随 M10 落地,见三-A2 表**)、
A2-3#18/#19(#16 与 #14 已于 2026-10-06 改掉,见 H137 / H138;#16 改完后**留在原地的两问**——ForEach 是否给不可见行也建 ListItem、macOS 每行读一次计算属性——已挪进三-A2 表;2026-10-07 前者**已经有答案**——`uitest dumpLayout` 在 1400 句稿那一页只数到 15 个稿行节点,`ForEach` 不给不可见行建 `ListItem`,见 H137 验收段与 H149;后者要真机跑 macOS 产物,本机拿不到证据,仍留在表里)。第 1、2 条那种"三行级改动"的估计在真动之后仍然成立。

#### A2-1 政策与包内容不一致(**优先级最高,因为它对应用户读到的那句话**)

| # | 现象 | 证据 | 为什么成立 |
|---|---|---|---|
| 1 | 隐私政策写「日志不记录搜索词」,**Android 与 macOS 两端**都把搜索词原文打进了日志(2026-10-05 修;原记「Android 单端破口、另两端没有」是**漏检得出的错方向**,本行右列写了错法) | `docs/PRIVACY.md:50` ↔ `data/remote/PodcastRepository.kt:44` `search query='$q'`、`:87` `searchEpisodes query='$q'`;macOS 侧是 `PodcastRepository.swift:30/:47` 的 `search \"\(q)\"` | 日志可一键导出/发开发者邮箱 ⇒ 用户主动分享时把自己的检索词带走了。鸿蒙那一端**确实是干净的**(只记命中条数),这一句经过复查才敢留<br>**✅ 2026-10-05 已修,但修的过程中先错了一次,错法值得记**:当时按 `query=` 搜全仓,得到「另两端没有 ⇒ Android 单端破口」——那是**格式偏差造成的漏检**,macOS 写的是 `search \"\(q)\"`,同一个破口换了个形状就搜不出来。修法是两端一起把原文换成**词数**(`queryWords=N`),而不是只修搜到的那一端。<br>**判据教训**:跨端"某一端没有"的结论,词表要按**每一端的书写习惯**给多个形态(单引号 / 转义引号 / 变量名),否则会得出"这是单端破口"这种错到方向上的结论。逐条见 H131 |
| 2 | 同一条政策说「不记录完整 URL」,**macOS 端不成立** | `docs/PRIVACY.md:50` ↔ `macos/.../Data/Log.swift` 里没有任何脱敏函数;整串 URL 落日志的点:`DownloadManager.swift:34`、`RssParser.swift:9/11/20/26/68`、`HTTPClient.swift:18/24/29`、`InboxStore.swift:127`、`PlayerController.swift:381` | 另两端都在**写盘前集中收成 `scheme://host`**:Android `util/Logger.kt:62`(配合 `:52 endpoint()`)、鸿蒙 `util/Logger.ets:55 sanitize`。订阅地址的集合就是收听行为,这条不是形式问题<br>**✅ 2026-10-05 已修**:没有去改那 12 个调用点,而是在 `Log.write` 里加**同一个集中脱敏**(`sanitize()` + `endpoint()`),这样"新加日志的人不需要知道这条规矩",且与另两端同形。**顺带把 error 那半截也过了脱敏** —— `URLError` 的 description 会把失败地址整段带出来,Android 那边早就对堆栈做过这件事。判据:函数从 `Log.swift` **逐字取出**单独编译跑 10 例(URL 带 path/query/fragment、带端口、带 userinfo、IPv6 字面量、大写 scheme、一行两个 URL、`<>` 包裹、非 http 的 scheme 不动、无 URL 的原样)全过,加上整模块中性化到 0 错误的差分与两道阳性对照,逐条见 H131 |
| 3 | 政策说「大陆应用商店版本**不含**离线语音识别」,而鸿蒙 release 包里**有**这套实现 | 解包实测 1.0.3 市场包 `harmony/entry/build/release/outputs/default/entry-default-signed.hap`(**处理量 2,357,035 B / 18 个文件**):`ets/modules.abc`(**741,152 B**)里 `speechRecognizer`×1、`SpeechTranscriber`×2、`PcmReader`×2;`libs/arm64-v8a/libreverb_pcm.so` 57,888 B 也在包里 | `Features.LOCAL_ASR=false`(`playback/…`→`AppContainer.ets:96` 门住实例化)⇒ **运行时永不执行**,但 ArkTS 没有 DCE(硬规矩 2,`docs/ARCHITECTURE.md:237` 与 `harmony/shelved/README.md` 记的正是这条),所以「不含」按硬规矩 1 的解包口径不成立。<br>**需要产品决定**:① 把 `SpeechTranscriber.ets` + `PcmReader.ets` + `cpp/` 那条链移出编译树(照 `shelved/` 的做法,代价是换引擎时要搬回来) ⇒ 政策那句话保持原样;或 ② 不动代码、把政策措辞改成「不会在本机执行识别」。两种都能收敛,不能只做一半 |
| 4 | 政策列了一个**已经不申请**的权限 | `docs/PRIVACY.md:84`(开机广播)↔ `AndroidManifest.xml:24-26` 用 `tools:node="remove"` 显式移除(H120 那轮为避灰色软件启发式做的) | 多声明不危险,但政策页是逐字被读的东西;删该行即可。`site/reverb/privacy.html` 同步 —— **与预载那条一起走一次重新部署**(本就在待办里;**2026-10-06 已随那次部署一起上线**)<br>**✅ 2026-10-06 两份文本已同步改掉**:权限表里那行删除,并在「本应用不申请…」那句后面**点名写明不申请开机广播**(静默删行会让下一个人以为"从来没申请过",而它是显式 `tools:node="remove"` 移除的 —— 那句话同时解释了原因)。**站点已于 2026-10-06 重新部署**(三方 SHA-256 一致,流程与坑见 H144) |
| 5 | 政策把 macOS 的识别写成「内置开源离线识别组件、识别模型随安装包提供」 | `docs/PRIVACY.md:25/:72` ↔ `macos/Sources/Reverb/Data/Transcriber.swift:20-22` 用 Apple `SpeechAnalyzer` / `SpeechTranscriber`,模型由**系统**按需联网下载(`:55 downloadAndInstall`)、不在包内 | 该下载目的地也没进政策第三节清单。macOS 没有同意页也没有 `privacy_url`,而政策页尾(`PRIVACY.md:138`)自称适用三端<br>**✅ 2026-10-06 两份文本已按端拆开写清**:①「内置开源组件、模型随安装包」限定为 **Android 自分发版**;② macOS 单列一条 —— 用系统自带语音识别框架、模型**不在包内、由系统按需下载**;③ 第三节网络表补上「macOS 语音识别语言模型」这一行(注明由系统发起、本应用不指定地址、不附加音频与身份);④ 顺带修了一处**比代码乐观**的旧句:原文「若发布方提供官方逐字稿,本应用会直接请求该文件」对 macOS 不成立(桌面端压根没有 `transcriptUrl`,见 A2-2#7),已改成「Android 与 HarmonyOS 版会直接请求;macOS 版当前只在本机生成」。**站点已于 2026-10-06 重新部署**(见上一行与 H144);另:#3(鸿蒙"不含识别"那句)**没动**,那条要产品先定路线 |

#### A2-2 三端实现不一致 / 会让功能不成立

6. **macOS 的逐字稿缓存没有版本号** —— `TranscriptStore.swift:37` 的 `Cached{localeId, complete, segments}` 既不写也不校验 version,而 Android `TranscriptStore.kt:319` / 鸿蒙 `TranscriptStore.ets:74` 都是 `CACHE_VERSION=2` 且读时比对 ⇒ **硬规矩 11 在 macOS 落空**:改了组行或时间轴算法,用户设备上已生成的旧稿永远不作废,而且没有自救入口。`docs/FEATURES.md:104` 那句「三端同一格式,带 `version`,口径变了自动作废重转」比代码乐观(文档失真)。<br>**✅ 2026-10-06 已补**:新增类外 `enum TranscriptFormat { static let version = 2 }`,`Cached` 加**可选** `version`(v2 之前写出的文件压根没这个键 ⇒ 缺省按 v1 判),读缓存时 `(cached.version ?? 1) < version` 就整份丢弃返回 nil、走手动重转;写缓存带上版本号。校验刻意放在**已有的那个 `Task.detached` 解码块里**(与鸿蒙/Android 同口径:解码 + 校验 + 收敛一趟后台跑完),也因此 `TranscriptFormat` 不能是 `@MainActor` 的成员。三端现在同值同义(都是 2),`docs/FEATURES.md:104` 那句由"比代码乐观"变成"如实"。验收=两份树中性化整模块 typecheck 各 0 错误 + 从源文件逐字抽出该 enum 跑的 10 条断言(含"缺 version 判成 v1 后丢弃")、变异对照有牙齿;**macOS 一帧没跑过**,所以"旧稿真的作废重转"在真机上未验。逐条见 H134(**1.0.8 后:Android / 鸿蒙换引擎升到 3,这一端引擎没换仍是 2**,各自本机比对,不再同号)
7. ~~**macOS 不读发布方的官方逐字稿**~~ **✅ 已补,下面整段保留为当时的决策记录** —— 实测落点是 `88b4ec7 macOS M10`(2026-10-25),`Episode.transcriptUrl` / `transcriptType` 已进模型,`TranscriptStore.runAny` 先官方稿后本机识别,运行读数见本节 ⑧(1.0.6 真机进程 + 本地合成 feed);2026-11-13 补了解析器单测(12 条,`TranscriptFetcherTests.swift`)并订正 `TRANSCRIPT.md` 里「macOS 不成立」的旧警告。原文: `transcriptUrl` 在 `macos/Sources` **零命中**,`Models.swift:18-28` 的 `Episode` 连这个字段都没有,也没有 `TranscriptFetcher` 的对应物 ⇒ `docs/TRANSCRIPT.md:19` 那条「顺序永远是先官方稿、后本机识别」对 macOS 不成立:有现成稿的英文集也要跑几分钟本机识别、发热耗电,而官方稿又准又快。这是**功能缺口**不是文档漂(与 A2-1#5 是同一片地)。<br>**2026-10-05 定路线:这条不是"补一处判断",是整块功能移植** —— 要动 `Episode` 模型 + `RssParser` 的 `podcast:transcript` + 三种格式(Podcast Index JSON / WebVTT / SRT)的 fetcher + 状态机里"官方稿优先、失败回落本机识别" + UI + 五语文案(Android 的对应物是 `data/remote/TranscriptFetcher.kt`,可照搬口径)。**而本机对 macOS 的最强验收只有 typecheck 差分(见 H128/H130),拿不到任何运行证据** —— 三格式解析器这种恰好是最需要拿真实稿子跑一遍的代码。所以排在 #59(在构建机上出包 + 运行验收)之后做,不做"编得过就当验过"的移植
8. **macOS 词级时间没有出口不变式** —— `Transcriber.swift:67-77` 把各 run 的 `audioTimeRange` 直接 append,不排序不钳制;渲染侧用的是「从后往前找第一个 `startMs<=now`」(`TranscriptPage.swift:32`,还有 `:250` 的 while)⇒ **硬规矩 10 的教科书场景**:队尾一个异常小的值就让高亮钉死。Android 有两层(C++ `reverb_asr.cpp:86-103 tidyWords` + `TranscriptLines.kt:109`),鸿蒙走 `TranscriptLines.ets:148 monotonic`,只有 macOS 裸奔。<br>**✅ 2026-10-06 已补,并且刻意放在与另两端同一个位置(数据出口)而不是渲染侧兜底**:同一个 `TranscriptFormat.monotonic` 用在两处 —— 定稿入库那一句夹一次(下限取上一条起点,于是链一次性有序),以及读缓存时整份收敛一次(覆盖旧文件 + 将来官方稿这两条来路)。与 #6 是同一个 enum、同一批改动。**没做"已有序就原样返回"的快路径**,因为这条不在渲染路径上(硬规矩 6 管的是每秒跑两次的代码)。验收同上(10 条断言含词级乱序 / 负值 / 终点早于起点,变异对照改坏钳制后 3 条失败);**真机上"高亮钉死"这个现象本身没能造出来** —— 它取决于 Apple 是否真会给出乱序 `audioTimeRange`,而这正是这条要防的那类不可假定。逐条见 H134
9. **鸿蒙 `sleepRemainingMs` 挂在被整页观察的对象上、睡眠定时期间每秒写** —— 字段 `playback/PlayerController.ets:89`,每秒赋值 `:1206-1214`,而**只有** `view/PlayerPage.ets:439/447` 那颗睡眠 chip 读它。`@Observed` 的观察粒度是对象(H64 那条老账),`@ObjectLink player` 的页面有 8 处(TranscriptPane / Components / PodcastDetailPage / DiscoverPage / PlayerPage / LibraryPage / QueuePage / MiniPlayerBar)⇒ **硬规矩 7**:开了睡眠定时,**当下挂着的那些界面**(播放页 + 迷你条 + 底栏组件)播放中每秒整页重建一次;那 8 处里不在前台的页要不要跟着重建,取决于框架的挂载策略,**这一层没实测**(本机无设备)。`positionMs` 当年正是为这个搬进 `PlaybackClock.ets` 的,这一条是漏网的同类。Android / macOS 同字段同形状(`PlayerScreen.kt:89` 顶层 collect、`PlayerController.swift:65 @Published` + 1Hz Timer),但两端没有 V1 那种"对象级观察 + 整页 build"的放大,危害面不同。<br>**✅ 2026-10-05 已按 `positionMs` 那套现成手法收敛**:数值本体搬进非观察的 `PlaybackClock.sleepRemainingMs`,被观察对象上只留**每秒不变**的 `sleepTimed` 标志位(设时 / 取消 / 到点这三处写);ticker **不再每秒 notify**,只在"到点"那一格通知一次;显示侧新增 `view/SleepCountdownText.ets`,自己按秒轮询、**且只在定时真开着时起表**(照 `SeekBar` 的 `@Watch` 门)。验收只到 `hvigorw assembleHap` BUILD SUCCESSFUL —— **未装机**,所以"挂着的那些页面不再每秒重建"这一条**仍未实测**(判据手法在 H64:静置某页、播放 10 秒数 jank 帧)。<br>**✅ 2026-10-07 装机量过了**,而且用的不是数 jank(H64 那套手法在这里不够用:jank 恒为 0,证明不了"没白重建")—— 临时属性计数器(`.opacity(Probe.op('pp-const'))` + `.saturate(Probe.op('pp-dep', this.<@State>))`,每秒一条 `[Probe]` 进 hilog)实测:定时**关着**时播放页 `pp-*` / `mini-*` 全程缺席(阳性对照 `seek-const=4` 每秒都在),定时**开 15 分钟**时只有 `sleep-const=1 sleep-dep=1` 每秒、`pp-*` 与 `mini-*` 仍是 0 ⇒ **重建只发生在 `SleepCountdownText` 那一个组件,没有扩散到整页**,正是这条想要的结论。探针手法、合成素材的坑与撤除验收见 H149;数字与逐档读数见 H132 验收段。逐条见 H132 |
10. **鸿蒙退出时不释放播放链** —— `entryability/EntryAbility.ets:82-87` 的 `onDestroy` 既不调 `PlayerController.release()`(`:1341` 有完整的 `unbindSourceEvents` / `off('timeUpdate')` / 清 tick·fade·sleep 定时器),也不 destroy `AvSessionBridge` ⇒ 收敛只靠进程死亡。<br>**✅ 2026-10-05 复核结论:这条不是漏做,而是「不该照它改」** —— `release()` 把 `released` 置真而**全仓没有一处复位**,`startEpisode` 开头就因此早退;PlayerController / AvSessionBridge 又是进程级单例,而「ability 销毁」≠「进程死亡」(系统回收 ability 保进程、划卡片后热启动都是),所以放进 `onDestroy` 的后果是**整个 App 再也播不出声**;而销毁时仍在放音恰恰是长时任务要的行为,release 等于"从任务中心划掉就把正在听的这集掐了"。判据与前提已写进那段代码的注释里(要补显式释放得先给 `released` 一条复位入口,并装机验「后台播放中划卡片」+「热启动后再播」两格)。**这条从待修转成"已判定 + 已把判断写码旁"**,不再排队
11. **macOS 的备份导出没有分区勾选** —— `SettingsView.swift:233` 实测写死 `BackupManager.build(env, Set(BackupManager.Section.allCases))`,只有**恢复**侧有勾选 sheet(`:361/:380`)。Android 两个方向都弹 `BackupSectionDialog`,鸿蒙 2026-10-06 把两个方向都补齐了 (见 H141)⇒ 现在是**三端里 macOS 少一半**。差距不大(导出全量不多不少,用户顶多是备份里多带了不想要的分区),而桌面端本机一行运行证据都拿不到(见 AGENTS.md macOS 那节),所以排在 #59 构建机出包之后一并做 —— **要补的是给 macOS 加勾选,不是把另两端删掉**。

12. **设置页「日志」段两端各有各缺**(2026-10-06 核对):Android 有 分享 + 邮件而**没有「导出日志为文件」**(它的 `shareLog` 只把文件交给 `cacheDir/shares` 再分享,用户手上不落一份),鸿蒙有 分享 + 导出而**没有邮件反馈、且开发者邮箱在鸿蒙端任何界面都读不到**(全仓 grep `woooxooom` 只有 Android 的 `SettingsScreen.kt` 与 macOS 的 `SettingsView.swift`)。顺带一条真的坏了:`Files.shareText` 用 `PLAIN_TEXT + content` **内联**整份日志,而 Android 是 `EXTRA_STREAM` **附件** —— 几十 KB 的运行日志走内联会被多数目标截断,连文件名都没了。<br>**✅ 2026-10-06 双向补齐,方向是各加一条而不是把另一端那条删掉**:Android 新增 `logExportLauncher`(`CreateDocument("text/plain")` → `reverb-log.txt`,失败用 `saved_fail` 而不是复用 `backup_failed` —— 那一行不在备份段里,弹「备份失败」会让人以为刚导出的备份坏了);鸿蒙新增 `mailLog()` 行并把 `shareText` 改成**写 `cacheDir/reverb-log.txt` 后按文件 uri 分享**(与 `shareImage` 共用 `fileUri.getUriFromPath` 那条规矩)。两端行的顺序统一为 分享 / 邮件 / 导出 / 清空,`set_share_log`/`set_mail_log`/`log_export`/`log_done` 等 8 键 × 5 语**脚本逐字比对全等**。<br>**一处做不到的差异如实写在界面上**:鸿蒙的 `SharedRecord` 没有收件人字段、面板也不接受"定向到邮件应用"的参数 ⇒ 那行的副标题直接把地址写出来要用户自己填(照抄 Android 那句「通过邮件发给开发者」就是在承诺一件本端做不到的事)。macOS 四行齐全但顺序是 导出/分享/邮件/清空,没动(本机拿不到运行证据,与 #11 同片地一起排 #59)。**但本轮造失败时顺手查出 macOS 那一端是同一族的第三种缺**:`prepareShareLog` / `exportLog` / `mailLog` 三处的写盘都是 `try?`(`SettingsView.swift:294 / :306 / :316`)吞掉错误 —— 失败既不弹提示也不写日志,比 Android 修好之前还安静一档。<br>**✅ 2026-10-07 已补(#118),而补的范围比这句更大**:按「枚举所有落盘点」而不是「枚举有 catch 的地方」重扫三端 —— macOS 实际是**五处**(`exportBackup` / `exportOPML` / `exportLog` / `mailLog` / `prepareShareLog`);同一次扫另抓出两件事:**Android 的 OPML 那一格成功失败都不出声**(它压根没有 catch,所以不在 H142 那轮的清单上),以及更坏的一条 —— **Android 三条导出共用的 `runCatching { openOutputStream(uri)?.use{…} }.isSuccess` 在 `openOutputStream` 返回 null 时照样为 true ⇒ 弹「备份完成」而文件里什么都没有**。三端各补自己缺的那一侧(鸿蒙那一格本是参照端,未动):Android 收进 `writeTextViaSaf`(null 明确 `error`),macOS 加 `Prompt` 枚举 + `writeText(_:to:) async -> Bool`(标题即三端那句短语,所以只给标题不给正文),提示取值与两端**按渲染值逐字对齐**、四套 `.strings` 各 +6 键(共 199 键/套,键集合两两差 0)。代价照旧是运行证据:**macOS 一帧没跑起来,仍排 #59**;而 **Android 这三条的失败分支也没在真机上走过**(SAF 落点在应用沙箱之外,H155 那套 `run-as chmod cache/` 的杠杆不适用),两条缺口都记在 **H157** 与任务 #122,而不是默默留着。<br>验收=✅ Android 两渠道 compile 全绿 + 鸿蒙 `assembleHap` BUILD SUCCESSFUL(WARN 仍是 19 条、无新增)+ 两端 8 键 × 5 语逐字比对;**❌ 一次都没点过**。装机判据(并入 #84/#98 那批):①鸿蒙分享日志 → 面板里应当是**一个 .txt 附件**而不是贴一大段文本,收到的文件能打开且末尾不被截;②鸿蒙邮件行 → 落到邮件应用后主题=「余音 HarmonyOS 日志反馈」、正文带版本行,收件人**空着**(这是本端能力上限,不是 bug);③Android 导出日志 → SAF 里改名后保存,内容与「分享日志」那份一致,空日志时是 `(暂无日志)`;④两端各造一次失败(无邮件应用 / 取消后再断)看提示文案对不对 —— **✅ 2026-10-07 Android 真机跑过,而它查出来的不是"文案对不对",是 Android 根本不出声**:两个入口的 `catch` 里只有 `Logger.e`,失败时面板不弹、界面一个字都不变 ⇒ 补 `onFailed` 参数、写进与导出/备份同一个 AlertDialog;鸿蒙那三条原先统一用 `backup_failed`(「操作未完成」,太泛),现改为 `log_send_failed`(分享 / 邮件)与 `saved_fail`(导出),两端 × 5 语逐字全等(10 组)。**鸿蒙这一格在真机上造不出失败**(沙箱 `cache/` 的 chmod、`hdc file send`、媒体区 `mkdir` 三条杠杆实测全被拒),所以它只到编译级。手法与那条「**目录只读挡不住覆盖写**」的注入陷阱见 **H155**,逐条见 H142 ④

#### A2-3 窄窗口 / 纪律 / 观感(记下来,不当必修)

11. **批注编辑器打开期间换集 ⇒ 那条批注挂到下一集**(三端同形,不是漂移):位置是按下瞬间冻结的(`PlayerScreen.kt:200` / `PlayerPage.ets:543` / `PlayerView.swift:327`),而单集是保存那一刻取的(`PlayerScreen.kt:347` 用重组后的 `episode` / `PlayerPage.ets:665-674` 重取 `player.current` / `PlayerView.swift:455` 用弹层参数)。要成立得"弹层开着的时候恰好自然播完接下一集",概率低但一旦发生就是"我明明写的是上一集那一句"。<br>**✅ 2026-10-05 三端一起把「那一集」也冻在按下瞬间**:Android 新增 `noteEpisode`(与 `noteAtMs` 同句写入,保存路径改读它)、鸿蒙同名字段但**刻意是普通成员而非 `@State`**(这个值不参与渲染,挂成状态等于白添一个重渲触发源,硬规矩 7)、macOS 新增 `@State noteEpisode: Episode?` 并让 popover 内容只认它。验收只到两端编译 + macOS 整树 typecheck 差分 —— **三端都没跑起来验过这条窄窗口本身**(要成立需要"编辑器开着时恰好接下一集",装机时按 `ROADMAP` 批注那六条判据之外的独立一条验:写批注期间让上一集播完,保存后那条挂在**旧集**上)。逐条见 H133
12. **明确跳点的 override 会被装载重试吃掉一次**:消费点在取续播处(`PlayerController.kt:613-616` 转存进 `pendingSeekMs`,所以 Android 重试还在;鸿蒙 `:347` / macOS `PlayerController.swift:364-367` 首轮就清,而 `handleLoadFailure` 的重试不带 override ⇒ 那一轮回落续播)。文档里"不被重试吃掉"这句只对代次早退成立。<br>**✅ 2026-10-05 定的是「改口径」而不是「改代码」**,理由写在 `docs/ARCHITECTURE.md` 第五节那条里:三端行为差别的根不在处理优劣,而在 **Android 压根没有自动重试**(`onPlayerError` 只记日志)⇒ 它的 `pendingSeekMs` 自然活到 STATE_READY;鸿蒙与 macOS 有重试(H 号那批为睡眠唤醒后网络异常加的),要给显式跳点续命就得各加一份"这一集还没落地的跳点"状态,而**改的是播放链最敏感的一段,本机既装不了鸿蒙也跑不了 macOS**,拿不上证据的改动不该动它。代码方案留在原地备查:鸿蒙在 `playEpisode` 取点处加一条「`pendingSeekExplicit` 且 `pendingSeekMs` 对应的还是这一集」的沿用分支(需一个 id 字段判集),macOS 同形。**这条口径本身未实跳验证过**(重试恰好撞上显式跳点的场景没能造出来)
13. **Android 备份恢复对缺 `noteId` 的条目用随机 UUID 兜底**(`BackupManager.kt:162`),鸿蒙是 `${createdAt}-${i}`(`BackupManager.ets:256`)、macOS 是 `legacy-<ts>`(`Models.swift:176`)⇒ 只有 Android 重复恢复同一份备份会把批注**翻倍**(破坏幂等)。前提得是数据里没有 noteId,概率很低,但确定值兜底是免费的。<br>**✅ 2026-10-05 已按鸿蒙那个形态收敛**:`ifBlank { "$createdAt-$i" }`,恢复按 id 去重因此可重复执行。只到 Android 两渠道编译,**没有真的做两次恢复**去验(那条需要一份手工造的、缺 `noteId` 的备份,判据见 H133 的「怎么自己验」)
14. **三端 load / 恢复侧都不夹 `positionMs`、不排序** —— 夹只在 `add`(Android `NoteStore.kt:57` / 鸿蒙 `:78` / macOS `Stores.swift:221-223`),排只在 `addAll`(`:86` / `:106` / `:241`)⇒ 跨端来的越界值照样落盘并显示。另:三端都用 **RSS 元数据时长**夹上限(不是真实播放器时长),这一条是共同设计而非某一端独有。<br>**⚠️ 2026-10-06 先把这条原句改准**:「恢复侧不排序」**不准确** —— 三端 `addAll` 一直都排(A2-4 那条证伪就是靠这点判它误报)。真正一条门都没守的是 **`load()` / `init()`(冷启动读盘)** 和 **系统级备份还原**:后者是把 `notes.json` **整份文件覆盖回来,压根不经过 `addAll`**,而还原后的唯一读取路径就是那个不排序、不夹值的 `load()`。"恢复"这个词把两个入口混成了一个,于是一句正确的证伪替另一句漏掉的盖了章(见 H138 教训 ②)。<br>**✅ 2026-10-06 三端各加一条同口径的 `normalize`,接在读盘与恢复两处**:Android `load()`/`addAll`、鸿蒙 `load()`/`addAll`、macOS `init()`/`addAll`,内容 = 按 `createdAt` 倒序 + `positionMs < 0` 归 0(三端用的都是稳定排序,同一毫秒的两条不打乱先后:Swift `.sorted` 与 JS `sort` 本机各跑一份 200 条同刻样本实测保持,Kotlin `sortedByDescending` 走自然序稳定)。**读盘侧刻意不套 `add` 那条上限夹** —— 那里夹得住是因为手上有播放器实时位置作真值,而读盘时唯一可比的 RSS 时长是自报近似值、常比真实音频短;用近似上限改写用户早写下的那一秒比留着越界值更糟(时间戳自己跳位而用户不知道谁改的),越界值到播放那步由播放器按真实时长夹。**格式一字未动 ⇒ 按硬规矩 11 不需要版本号**。<br>验收=Android 两渠道 compile 全绿 + 鸿蒙 `assembleHap` BUILD SUCCESSFUL + macOS 两份树中性化整模块 typecheck 各 0 错误(39 文件 ×2,中性化点数改前改后都是 14)+ 三道阳性对照各自命中。**❌ 改完当天三端都没跑起来** ⇒ **2026-10-07 Android 真机跑通了**:六条手写 `notes.json`(甲 `createdAt=2000` / 乙一·乙二**同刻** 3000 / 丙 `positionMs=-90000` / 丁缺 `episode` / 戊 `audioUrl` 空)经 `cat` 管道写进 debug 沙箱(`run-as` 读不到 `/sdcard`,只能走 stdin),`force-stop` 后冷启动 ⇒ 批注段四行:乙一 02:03 / 乙二 03:42 / 甲 10:54 / 丙 **00:00**,丁戊不出现 ⇒ **倒序、同刻稳定、负值归 0、无效条目跳过四条一次全中**(末态已逐条删回 `notes.json` 为 `[]`)。**~~鸿蒙侧这条不可注入~~ ⇒ 2026-10-07 已跑通**:原先那句"沙箱对 `hdc shell`(uid=2000)只读"只在 **release 签名包**上成立,debug hap 双向可进 —— 同一份乱序六条 `hdc file send` 写进 `haps/entry/files/notes.json` 冷启动,日志 `批注加载 4 条`、批注段四行与 Android 逐行同字同序(乙一 02:03 / 乙二 03:42 / 甲 10:54 / 丙 00:00),末态推回 `[]` 并复验过仍是 0 条。**macOS 未跑**。系统级还原本身仍未验(需要 `bmgr`/云端环境)。逐条见 H138
15. **macOS 频道缓存落盘在 MainActor 上同步跑** —— `PodcastRepository.swift:5` 是 `@MainActor`,`:116` 调 `feedCache.put` → `FeedCacheStore.swift:93-100` 把整份 ~1-2 MB `JSONEncoder().encode` + `.atomic` 写盘,**无去抖也无线程切换**;刷新"最新"时逐源命中。鸿蒙同类当初是用 `writeJsonDebouncedLazy` 搬走的(H65 那笔账)。<br>**✅ 2026-10-06 已改走仓库里现成的那条通道**:`AppSupport.save(fileName, raw)` —— 它就是为这件事写的(去抖 0.4s + 后台队列编码与写盘 + 退出前 `flushPending()`),`history`/`inbox` 这些 store 早就在用,只有 `FeedCacheStore.persist` 漏在外面没接。于是「刷新最新」那一轮 15 个源 = 15 次 `put`(逐源都过 MainActor,`InboxStore.swift:115` → `PodcastRepository.feed` → `put`)从「主线程编 15 份 1-2 MB」变成「只落最后一份、且不在主线程编」。<br>**顺带修了一条同通道的坑**:`clear()` 原本 `removeItem` 删文件,走去抖后会被 pending 里那份"清空前的快照"在 0.4 秒后原地复活(内存清了、盘上还有 1-2 MB,下次启动全装载回来)⇒ 改成往同一条通道写一份空字典,天然覆盖那份待写。另把 `init` 自建的目录改成与写盘通道同源(`AppSupport.dir`)—— 它原来那条"取不到就回落临时目录"的兜底,在走通道写盘之后正好会造成读写的目录分叉。<br>验收=两份树中性化整模块 typecheck 各 0 错误 + 阳性对照;**"卡一下消失了"没有实测**(本机跑不了 macOS 产物),而且这轮**没做改前/改后的耗时对照**——所以这条给的是"机制挪走了"的证据,不是"快了 X 毫秒"的证据。另:该文件顶原有两句「计入设置页缓存大小」比代码乐观(macOS 设置页只展示日志体积,`sizeBytes()` / `clear()` 当前无调用方),已就地改成如实说明。逐条见 H135
16. **鸿蒙逐字稿当前行是 O(词²)** —— `TranscriptPane.ets:242/245` 每个词各调一次 `spokenIndex(seg)`(每次整句从后往前扫),而这一页在播放可见时 80ms 重建一次(`:88`)。复查时还发现**同一条更重的**:`lines()` 里每个 `ListItem` 各调一次 `currentIndex()`(整张表从后往前扫,一集长稿实测 1345 句)⇒ "这一行是不是当前行"这个布尔量每档被算 (行数 × 句数) 次。<br>**✅ 2026-10-06 渲染侧换成等价的 O(1) 判据**:`isCurrentLine(i)` = 「本行起点已过去 **且** 下一行起点还没到」(表尾没有下一行 ⇒ 最后那句一旦过去就是当前句),词级同形 `isSpokenWord`。`currentIndex()` 留给 `autoScroll` —— 它要的是下标本身(`scrollToIndex` 入参),每档一次整表扫描是必要成本;`spokenIndex()` 再无调用方,删掉。<br>**为什么不是"照 Android 那样在顶层算一次往下传"**:ArkUI 的 `@Builder` 里**不能声明局部变量** —— 实测 `const cur = this.currentIndex();` 直接编译失败(`10905209 Only UI component syntax can be written here`),而存成字段就变成"每个改 `nowMs`、每个换稿的地方都要记得失效它"的缓存问题(`prepare` 是"先清成 [] 再整份装上",两次赋值可能长度相同)。**Android 那边没这层**:它是顶层一次 `remember(segments, nowMs / 100)` 算好传进 `TranscriptList`。<br>验收=①等价性 fuzz(单调数组,含重复时刻/负起点/空表/`now` 落在首尾之外,20 万轮):17,603,485 次逐行判定与旧写法**0 处不一致**;②`hvigorw assembleHap` BUILD SUCCESSFUL。**❌ 未装机、没量过帧率,所以这条的证据只到"渲染路径里的整表扫描去掉了",不到"这一页快了"**(2026-10-07 已补,见下)。<br>**✅ 2026-10-07 真机量过**(临时属性计数器,手法与撤除验收见 H149;素材是一份合成的 1400 句官方 SRT,因为本机 7 源 343 集的 `transcriptUrl` 全空、`Features.LOCAL_ASR=false` 又让第三页压根不出现):这一页开着、播放中静置,`pane-const=12 pane-dep=12` 每秒(**与 80 ms 心跳的 12.5 次/秒对上 ⇒ 重建次数就是心跳次数,一行都没有多**)、`line`(当前行判定)=1/s;手动滚动时 `line` 涨到 6 与 3,而 `pane-const` 仍是 12 ⇒ **代价随可见行数走,不随总句数走**;全程 `jank=0`。⚠️ **没量到的那一半要说清**:`word`(词级高亮那一支)全程为 0 —— SRT 没有时间词标注,`isSpokenWord` 的 Span 分支一次都没被执行,要验它得换 Podcast Index 的 JSON 稿。**另记两条没动的**:见三-A2 的「鸿蒙 `ForEach` 会不会给不可见行也生成组件」(**2026-10-07 已答:不会** —— `uitest dumpLayout` 在 1400 句那一页只数到 15 个稿行节点,首屏 9 个)与「macOS `row()` 每行读一次计算属性」(仍未测,本机跑不了 macOS 产物)。逐条见 H137

17. **`macos/package.sh` 的验收只打印不断言** —— 判据词计数(`:95-98`)与 `minos`/`sdk`/架构(`:106-107`)都只展示,"报非 0 才算数"靠人眼;dmg 文件名写死 `-universal`(`:122`)而 `ARCHS` 是可改的(`:21-22`)⇒ 正是 1.0.2 那个"名字叫 universal、实际单架构"的形状。<br>**✅ 2026-10-06 验收段抽成独立脚本 `macos/verify-bundle.sh`,每条判据改成累计 + 非 0 退出**:`package.sh` 只调用它(`set -e` ⇒ 断言不过直接不出 dmg),dmg 的架构标记改由 `EXPECTED` 推导(多于一个才写 `universal`)。判据形状也做了两处收紧:架构与语言都改成**集合相等**(缺 x86_64 要拦,只期望 arm64 却编出 universal 也要拦),签名从 `codesign -dvv`(只读描述)换成 `codesign --verify`。<br>**为什么单独成文件**:断言写在 `package.sh` 里就永远要走过 `swift build` 才执行得到,而这台开发机走不通(AGENTS.md 那六层)⇒ 它的有效性会一直停在"等下次出包顺便看看"。拆出来之后配 `macos/tools/selftest-verify.sh`(**只依赖 CLT 自带的 clang/lipo/codesign/plutil**,本机可跑):手搭假 bundle 跑正向,再把八类失败形状逐个弄坏 —— 少一个判据词、`.strings` 语法坏、**整套 .lproj 少一门**、单架构冒充 universal、反向(多架构)、缺 `CFBundleVersion`、签完名再改二进制。<br>验收=本机 `pass=9 fail=0`;外加一个**真产物对照**:拿归档的 `dist/余音-Reverb-1.0.2-arm64.dmg` 跑,报 12 条不通过(缺 x86_64 + 11 个词全 0)、版本号与四套 `.strings` 全过、exit 1。<br>写变异的时候**先抓出四条我自己写错的断言**(可执行文件按 `.app` 目录名猜而非读 `CFBundleExecutable`;语言判据覆盖不到"少拷一门";`plutil -extract` 在键缺失时把报错打到 stdout,于是"非空即通过"把报错文本当成了版本号)—— 逐条见 H136。<br>**没跑过的**:"package.sh 全程 + 一个真 universal 包过断言",本机无 xcbuild,这一半要等 #59 在构建机上第一次跑。
18. **Android 渲染形状**(不是缺陷):`PlayerScreen.kt:86` 在顶层作用域 collect `position` ⇒ 播放中整屏 2Hz 重组(无解析,成本可接受);`components/Components.kt:396-399` 每次 `formatPubDate` new 一个 `SimpleDateFormat`。
19. `android/app/build/` 里有 `huaweiRelease` 残留产物(flavor 早已改名 `store`)—— 只在本地 build 目录,不进包;换机重建时按 `docs/LOCAL-ASSETS.md` 走。
20. **macOS 剪藏海报的保存是本族最后一处静默**(H157 那轮枚举时**留下没改**,任务 #121):`ShareCards.swift:238` 的 `saveWithPanel` 仍是
    `try? png.write(to: url)`,而同函数 `renderPNG` 返回 nil 时四个调用方(`FootprintView.swift:42/54`、`PlayerView.swift:376/380`、
    `PodcastDetailView.swift:171`)直接 return —— 于是"点了没反应"在这一格仍然成立。两端同位置都有提示
    (Android `PodcastDetailScreen.kt:146` 用 `share_failed`「分享图片生成失败」)。<br>**✅ 2026-10-07 已改完,但改法与当初预写的不同**:
    原句写的是"复用设置页那轮的 `Prompt` 枚举",实际把 `saveWithPanel` 的返回从 `Void` 换成
    `enum ShareCardOutcome { saved, cancelled, failed }` —— 因为这一格多一个两端没有的结局:**面板弹了而用户按取消**,
    它必须与失败分开(H147 / #99 同一条坑),而 `Prompt` 那套是"调用方自己判成败",承载不了"取消要静默"。<br>
    两条 tap-time 调用点各挂一句 `.alert`(标题即本地化 key):`FootprintView.swift:46/56`、`PlayerView.swift:387/57-59`;
    三处**后台预渲染**(`PodcastDetailView.swift:171`、`FootprintView.swift:61`、`PlayerView.swift:382`)**只写日志、不弹提示**
    —— 那一次渲染不是用户发起的动作,它自带的反馈是"分享按钮没出现"。渲染不出来时**不弹面板**(没有可写内容,弹了等于让用户白选一次)。
    `分享图片生成失败` 补进四套 `.strings`(199→200 键 × 4,`plutil -lint` 全 OK,键集两两 `comm -3` 0 差异),
    五语取值与两端逐字一致(含 en/fr 的弯撇号,按 H156 教训 ④)。<br>
    验收=`bash macos/tools/typecheck-diff.sh`:两棵树各 38 文件 / 同一份中性化各 9 类 / **两边都 0 错误** + 三个改动文件各注入一次阳性对照全部命中。
    ⚠️ **运行时一条也没有**(本机六层不够,见三-A)⇒ "失败会弹、取消不弹"这两条挂在 **#59**;逐条见 **H159**。<br>
    **顺带一条体检发现**:四套 `.strings` 里 `重试` 各出现两次(en 的 94 / 170 行),两处值相同 ⇒ 无影响、且 HEAD 就如此,不是本轮引入 ——
    记下来是因为下次键集体检看到 `dup=1` 会误判成新加的。
21. **「本机对 macOS 的最强验收」从此是脚本,不是手跑**(A2-3#17 的同一族:验收只打印就会漂)。
    `macos/tools/neutralize-sdk13.py` 把 9 类 14+/26-only 依赖的中性化固化下来(**每条规则不命中就 MISS 退出**),
    `macos/tools/typecheck-diff.sh` 强制「两棵树都 0 错误 + 类数相等 + 每个改动文件各注入一次阳性对照 + 打印未覆盖范围」。
    写的时候抓出三条自伤(见 H157):`/dev/stdin` 被回显成类数使"两边相等"恒真、`set -u` + 空数组在 bash 3.2 下炸、
    BSD sed 不认 `\s` 使轮播那三条 modifier 一条没删。**它仍然只证明类型**,运行证据依旧在构建机上(三-A / #59)。

#### A2-4 本轮**证伪**的子代理结论(留在这里,免得下轮又被当证据)

- 「macOS 批注上限独用 RSS 元数据、另两端用真实时长」→ 三端 `add` 都按 `durationSec*1000` 夹(见 A2-3#14)。
- 「批注三端出口都没排序」→ 三端都在 `addAll` 排;但**这句只对应用内手动恢复成立** —— 系统级备份还原是整份覆盖 `notes.json`,不经过 `addAll`,而冷启动的 `load()` 当时也不排序(2026-10-06 补,见 H138 与 A2-3#14);「`EpisodeNote.id` 键名漂移破坏互通」→ Android 序列化成 `noteId`,三端逐字一致。
- 「macOS 批注行的 `playAt` 没挂载」→ `LibraryView.swift:319` 挂着。
- 「鸿蒙 `bgFailed` 永久锁死」→ 全仓源码**无此符号**(只在 build cache 命中)。
- 「Android 恢复会让上/下一集错位」→ `next()/previous()/advanceQueue()` 全走内存 `queue/queueIndex` + `setMediaItem`,不依赖播放器 timeline。
- 「macOS 导出 history 用秒 ⇒ 跨端恢复不一致」→ 单位差异是 H86 记录过的既有事实,**三端解码各自归一**(Android `BackupManager.kt:160/190`、鸿蒙 `BackupManager.ets:253`、macOS `Models.swift:62`),不构成分叉。
- 「备份文件里分区的出现次序是跨端契约」→ 三端都按**键名**读,次序不参与解析;Android 走 `org.json.JSONObject`(HashMap)本来也不保证写出顺序。这句说法在 `BackupManager.swift:7-8` / `BackupManager.ets:12-13` 的注释里写重了。

**这一节的验收方式**:每条都是「读源码 + 行号」级,唯一跑到包内取证的是 A2-1#3(解包 grep,处理量已随结论一起给出)。
**没覆盖的范围**:没跑任何一端的应用、没看 UI、鸿蒙那条没解 `reverb.app`(只有 release hap);`docs/HISTORY.md` 与两份中文关于页文案没有逐字复读。


## 三、3-A 已结历史(拆分为 2026-12-14)

| 项 | 情况 |
|---|---|
| ~~鸿蒙的备份导出/导入~~ | ✅ **2026-08-26 已在真机验通**(含本轮把 stringify/parse 移进子线程的改动)。导出:经系统保存面板落到 Download,**93.37 KB**,日志 `[Backup] 导出 分区=7` + `[Files] 已保存`;恢复:选同一文件 → `恢复订阅 15 条`、`ListenStats 合并 9 个频道(按设备取 max)`、`恢复完成 importedSettings=true`。**重启后计数与恢复前完全一致**(订阅 15→15、历史 22→22、印记 5→5、收听 9→9 个频道)⇒ 合并是幂等的,G-Counter 的性质成立 |
| ~~鸿蒙的冷启动耗时~~ | ✅ **2026-08-26 已量**:启动 → 「本地数据就绪」**132 ms**,其中各 store 同步读盘只占 **24 ms**(15 订阅 / 22 历史 / 100 最新 / 15 频道缓存)。三端齐了:Android 219 ms(`am start -W` 全过程)、macOS 约 53 ms(store 合计)、鸿蒙 132 ms。**结论仍是不改** |
| ~~鸿蒙的「官方逐字稿」路径~~ | ✅ **2026-08-25 已在真机验通**。方法:手机网络到不了 buzzsprout(`curl_code 28`,与 App 无关),改用本机 `http.server` + `hdc rport` 反向端口喂一份合成 feed(真实的 Podcast Index JSON 稿,10245 条词级条目)。结果:第三页出现、文案走「发布方提供了逐字稿」分支、10245 条合成 **1345 可读行**、**逐字高亮生效**(当前词加粗更亮、同句其余 55% 透明)。<br>**顺带发现一处待查 → ✅ 2026-10-07 结案(见 H150)**:同一份稿 Android 侧记录约 1480 行、鸿蒙 1345 行 —— 查下来**不是算法差异,是量的阶段不同**:1480 是 `glueOrphans` 的入口、1345 是出口,实测 pre→post 塌缩比 0%~88.6%,9.1% 属常见区间。两端真码差分 49 组 × 4 模式 **196 份输出逐字节相同**(负控制 8 条各自被检出)。但顺着不变式 `join(words)==text` 查出**两条屏幕可见的移植漂移**并已修:Android 并句时丢了词级空格(逐词卡拉OK读出 `andhe's`)、鸿蒙在无词级时间时凭空造伪词(同一份整句稿两端高亮粒度不同),另有取稿器五条(数组根 / `word`+`start`+`endMs` 键名 / 秒→毫秒截断 / 单段时钟 / VTT 的 `NOTE` 块与 `SPEAKER 01:`、`&nbsp;`)。双端真机跑同一份三形状夹具 feed:**149 / 149 / 3 句,三份落盘缓存逐字节相同**;鸿蒙那条从未真机跑过的逐词高亮分支(H137)这次也第一次跑出来了。`CACHE_VERSION` **没有 +1**,理由与判据写在 H150。 |
| ~~鸿蒙 native 解码只验过 m4a/AAC~~ | ✅ **2026-10-07 先纠正这条本身写错了对象,再把该验的那一半真机跑完**。原文把**两条互不相干的解码路径当成了一条**:<br>① **用户侧播放走系统 `media.AVPlayer`**(`playback/PlayerController.ets:121`,网络源直接 `setMediaSource`/`url`,本地下载走 `fdSrc`),**格式支持是系统的,不经过本仓库任何解码代码**;<br>② 那条 `reverb_pcm.cpp`(`OH_AVDemuxer` + 按 track 报回的 mime 建 `OH_AudioCodec`)是**转写的 PCM 输入侧**,唯一入口 `SpeechTranscriber.ets:118 PcmReader.open`,而 `Features.ets:38 LOCAL_ASR=false` ⇒ 界面上走不到(硬规矩 2:ArkTS 无 DCE,代码仍在包里,但不可达)。**所以"只验过 m4a/AAC"这句原来挂在①上,是把死路径的账记到了活路径头上。**<br>**① 已补验**(夹具与取证口径见 H150 补记):三份 ffmpeg 合成的 12 秒正弦,单集在**鸿蒙真机**播完 —— 24 kHz **单声道 MP3** → `dur=12048`、44.1 kHz 立体声 MP3 → `dur=12042`、22.05 kHz 单声道 AAC → `dur=12000`,三条都 `state=playing` → `state=completed`,**`播放错误` / `装载失败` / `重试耗尽` / `jank` 各 0 次**(app 侧日志处理量 33 行)。**⇒ mp3、单声道、非 44.1 kHz 这三项在播放链路上不再是"没实测"。**<br>**仍未覆盖**:② 那条 native 分支(要先把 `LOCAL_ASR` 打开、而系统识别质量本身不够用,见 H62);其它容器 opus/ogg/flac 没测;`Features.LOCAL_ASR=true` 之后 native 侧对 mp3/单声道/24 kHz 是否同样解得动,也仍是未知——那一次只证明了 AVPlayer。<br>**✅ 2026-11-11:`LOCAL_ASR=true` 已真正打开**,整集转写实测能连续解码 1 小时 51 分的长音频(m4a/AAC);**mp3 / 单声道 / 24 kHz 这三档仍未单独验**(见 `TRANSCRIPT.md` 三) |
| ~~Android 玻璃栏的同构移植~~ | ✅ **2026-09-27 已在真机验通**(Android 16 / 1272×2800 / 密度 476 → 2.975 px/dp)。夹具 `android/tools/glass-shot.sh` 首次跑通,一次出三帧(静止 / 按住 / 拖动中),口径全部用像素量出来:① **拖动全程透镜尺寸恒定** —— 按住帧与拖动帧的高亮连通块**同为 321×152 px**(同一裁剪窗内被截到同一底边),只有中心 x 从 371 走到 597;含整栏 1.06 缩放后为 322×169 px = 107.9×56.8 dp,宽高比 1.90 ≡ `ASPECT`;上沿 y=2596 高出栏顶 13 px,**鼓出栏外没被裁**(栏 143 px = 48.1 dp ✓)。② **静止时栏上没有任何玻璃** —— 静止帧整栏找不到 >38 px 的中性高亮连通块(那块是 音阁 图标的白描边),只剩扁灰底。③ **内容零形变** —— 发现图标静止帧 61×96 px 中心 (386,2671),按住/拖动两帧都是 65×102 px 中心 (371,2670),差值恰好等于整栏 1.06 缩放(636+(386−636)×1.06=371),**按住与拖动两帧完全相同**。<br>夹具第一次跑暴露的三个真问题已修:`wm density` 双行时取到的是 Physical(应取 Override)、dp→px 用整数除法把 2.975 截成 2、按压点按"栏宽四等分"算偏了 33 px。装机门禁见下一行 |
| ~~Android「继续收听」卡片的长按菜单(02489ed)~~ | ✅ **2026-10-07 已在真机验通**(Pixel 3 / Android 16 / `1.0.4-debug`,判据形态与鸿蒙那次 H100 一致:菜单节点直接读,不靠截图)。<br>**先记清上一轮为什么断**:三件事叠在一起 —— 全新安装没有历史、内置引导音频只有 30 秒播完即 `played=true` 被口径排除、机子中途被用户拿去用。这次不造夹具,直接用真实历史里停在中间的三集(进度 8 分钟 / 1:51:36 / 1:55:32),横条当场就有三张卡。<br>**取证写法**:菜单项是文字不是图标,所以 `uiautomator dump` 的 `text` 就够(与 H143 那条「标签读得出」同源);长按用 `input swipe x y x y 800`,与鸿蒙 `uinput -T -d … -i 800 -u` 同量级。结果四条:<br>① **三项文案齐** —— 那一帧 dump 里只有 `下一个播放` / `加入队列` / `标记为已播完` 三条(菜单是独立窗口,页面节点不进来)。<br>② **锚点在手指上** —— 按下 x=225 → 首项左缘 x=258,x=620 → 653;两次按下 y=1000 而首项顶边都是 1061 ⇒ **左缘 = 按点 x + 33px、顶边 = 按点 y + 61px 恒定**,与鸿蒙 H121 的「顶边恒在按点下方 29px」同形(规则可同构,数值各机自量)。按在贴右缘那颗(x=950)时菜单落到 `[675,1061][906,1380]`、整块在屏内 ⇒ H113 那条「贴右缘菜单完整」的鸿蒙判据在 Android 也有对等物。<br>③ **三项各自的效果都取到应用自己的日志 + 落盘态** —— `加入队列` ⇒ `[Player] enqueue id=6aafab73… size=1` 且 `playback_state.json` 的 `upNext` 多出该集;`下一个播放` ⇒ `[Player] playNext id=6a9d6a20… size=2` 且 `upNext` 顺序变成 **[S9E8, S9E9]**(置顶而不是追加);`标记为已播完` ⇒ `[HistoryStore] markPlayed … played=true`,**那张卡当场从横条消失**、另两张原位不动(不跳转、不重启)。<br>④ **可逆性一并验掉** —— 去音阁 · 历史长按同一行,第三项文案**当场是「标记为未播完」**(同一个菜单按 `played` 换向),点下去 `played=false` ⇒ 卡片回到横条原位。所以「删除 = 标记已播完」这个设计不会把用户进度弄丢,注释里那句「从历史『标记未播完』即可复原」是**实测过的**。<br>顺带回归到队列页:两行各带 `上移 / 下移 / 移出队列`,清完之后的空态文案是「队列是空的。长按单集「加入队列」,排着慢慢听」。<br>**没验到的一条(工具边界,如实记)**:`加入队列` 之后那句 Toast「已加入播放队列」**读不到** —— toast 窗口不进 `uiautomator dump`(点完 0.35 秒立刻 dump,只拿回页面节点),`dumpsys notification` 里也没有 toast 段。所以"提示有没有弹出来"仍然只能眼看;而 enqueue 本身已由日志证明生效。<br>**设备状态已还原**:两条队列项各自 `移出队列`(`upNext` 回 0)、`played` 改回 false、正在播那一集与 `listTag` 全程未动(158.家宴 / `dl` / 暂停),`/sdcard` 上的临时 dump 已删。<br>**这次逐字读到 3 个共享键两端的措辞漂移**(`mark_played` / `mark_unplayed` 差一个「为」、fr 是 `lu` 对 `écouté`、`queue_empty` 整句不同),判读与"为什么不在 1.0.4 前改"记在 **H156 的第二条补记** |

## 四、1.0.8 收尾清单(F)

### F. 1.0.8 收尾清单(2026-11-12 从 CHANGELOG 与本文现算)

功能面已齐(章节四端、SenseVoice 两端、逐字稿搜索导出四端、三端桌面组件、局域网同步 + 删除墓碑);
剩下的**不是"还没写",而是"没验、没出包、没对外"**:

| 项 | 现状 | 卡在哪 / 下一步 |
|---|---|---|
| macOS 运行验收(逐字稿搜索导出、局域网面板、桌面组件渲染与按键) | 0 帧 | 运行验收固定在另一台机器,由维护者拍(§三-A);本轮只到编译门 + `swift test` |
| iOS 运行验收(桌面组件上主屏、局域网面板、逐字稿搜索导出) | 模拟器只到"状态文件写入";无图形界面可加卡片/点击 | 需要人点一下,或真机(本机 WDA 装不上) |
| iOS TestFlight 上传 | 未跑 | 免费 Personal Team 拿不到分发描述文件;要 Apple Developer Program 会员 + App Store Connect 记录 |
| 删除墓碑的两机整轮实测 | ✅ **2026-11-13 已真机整轮跑通**(Mate 60 ↔ Pixel 3,debug 包):鸿蒙退订一条 → 同步 → Android `subscriptions.json` 7→6,且 `sync_tombstones.json` 留下对端那条记录(见 `CHANGELOG.md` 同日节) | 无 |
| 四端 1.0.8 发布包 | **2026-11-13 晚四端都已按最终源码重打**(判据见各自 `dist/` 的字节数与 `ls -lT`):Android `reverb.apk` **270,259,537 B @21:24:43 sha256 `7d2b0813…`**(含 ECDH 修复,`aapt2 dump permissions` = **12 项**;解包 4/1/13;`-newer` 0 命中);鸿蒙 `reverb.app` **182,007,692 B @21:30:29 sha256 `7dd43a10…`** + `reverb-symbol.zip` 14,952,613 B(嵌套 hap 内模型+词表 2、native 3;`-newer` 0 命中);macOS `余音-Reverb-1.0.8-universal.dmg` **6,203,997 B @21:34:01 sha256 `8cbc0070…`**(`package.sh` 断言全过;`-newer` 0 命中);iOS 编译门 7 条全过 + 未签名归档 ipa `reverb-ios-1.0.8-2-unsigned.ipa` **2,911,408 B @21:34:40 sha256 `388cbc34…`**(`-newer` 0 命中)。**⚠️ 2026-11-15 targetSdk 37 升级后又重打过 Android 一份**:270,179,532 B @21:04:22 sha256 `9442a1bc…`、权限 13 项(见 H282)—— 发版以这一份为准,其余三端未动 | Android / 鸿蒙 / macOS 可按硬规矩 20 上传;**macOS 那份要改名为 `Reverb.dmg` 再传**(应用内更新按这个名字挑资产,漏传 = macOS 端从此查不到更新);**iOS 的 ipa 没有签名**(免费 Personal Team 拿不到分发描述文件),只能归档与结构校验,TestFlight 仍等会员。⚠️ 每次重打 Android 前先归档 mapping(H204/H205;11-15 重打前那份已归档为 `dist/_backup-1.0.8-preTargetSdk37-20261115/`,含 apk + mapping) |
| `CHANGELOG.md` 1.0.8 整段重写为对外口径 + `docs/RELEASE-NOTES.md` | **2026-11-13:`docs/RELEASE-NOTES.md` 的 1.0.8 段已起草**(标题写「待发布」,只写新增 / 修复 / 说明,不含验收读数);`CHANGELOG.md` 仍是内部账本(硬规矩 19),1.0.8 各节齐全 | 发版当天把标题改成日期、按最终包核一遍措辞(尤其"待发布"三字与版本号),再贴到发布页 |
| 截图整套重拍 + 商店图 / 官网 `shots/` 两条出口 | ✅ **2026-11-15 两端整套重拍完成**:Android master 1080×2160(22:59 落盘)+ 发布图 8 张 1080×1920;鸿蒙 master 1216×2688(23:02–23:06)+ 发布图 8 张(补边色 7 张 `#141E20`、04-library `#151D1F` 单独导);官网 `site/reverb/shots/` 4 张 407×900 同源导出;**两份 kit 已用当前 `dist/` 重建**(Android zip 182,448,728 B / 鸿蒙 201,388,449 B,均 19 条目,三方核验 `diff -r` 零差异)。与 1.0.7 旧批逐张 DIFF(两端各 8/8) | **剩下的是维护者动作**:商店后台上传、官网逐文件 `--dry-run` 部署。口径与读数见 `docs/STORE-OPS.md` §十九 |
| 官网正文 / 隐私页 | 隐私页已同步删除墓碑口径(11-12);**2026-11-15`docs/PRIVACY.md` + `site/reverb/privacy.html` 已补播放交接**(当前集标题/封面/音频地址/位置/播放态,同一条加密连接、不进六分区,不自动接管) | 首页是否需要提这种"接着听",发版前按硬规矩 5 再核一遍 |
| 灵动岛 / Live Activity(iOS) | ✅ **2026-11-15 代码完成、编译门 8 条全过,模拟器系统侧实跑** | 共享契约 `WidgetContract/PlaybackActivity.swift` + 扩展 UI `ReverbWidget/PlaybackLiveActivity.swift` + App 侧 `PlaybackLiveActivityBridge`;锁屏行与灵动岛三形态都被渲染器判 `LIVE`,稳态播放 0 次 update,结束 / 换集各一拍;`Info.plist` 的 `NSSupportsLiveActivities` 已进编译门(第 2b 条)。**未验**:实际观感与按键点按(本机无 Simulator 图形界面)、真机(签名 `No Accounts` 挡住)。复查口:H283、`docs/IOS.md` 同节 |
| 鸿蒙局域网同步 | **2026-11-13 已接入并真机跑通**(Mate 60 ↔ Pixel 3,双向合并 + 删除墓碑) | 自动发现**双向都已成立**(Android 侧补 `MulticastLock` 后 0.7 s 发现鸿蒙、两端面板互相列名,见 H276);手动填地址兜底**已实测**(不带端口 → 默认 47820,见 FEATURES 同日晚节);鸿蒙「连接」按钮永远灰已修(H277);**三端 ECDH 改为每会话临时密钥**(H278,修复后连续两轮 SAS `974 870` → `020 444`) |
| Android 17 `ACCESS_LOCAL_NETWORK` 适配 | ✅ **2026-11-15 已完成**:compileSdk / targetSdk 34 → **37**,工具链 AGP 8.5.2 → **9.5.1**、Gradle wrapper 8.7 → **9.9.1**、Kotlin 1.9.24 → 内建 **2.2.10**(Compose 编译器插件同版本);manifest 加 `ACCESS_LOCAL_NETWORK`,同步入口按 `SDK_INT >= 37` 运行时请求,拒绝弹 `lan_perm_denied`(五语种)。验收见 `docs/TROUBLESHOOTING.md` **H282**(API 37 模拟器拒绝/允许两条路径 + Pixel 3 Android 12 无弹窗 + 授权后与 Pixel 3 配对码 `542 933`);解包 `reverb.apk` **270,179,532 B @21:04:22 sha256 `9442a1bc…`**、`aapt2 dump permissions` = **13 项**、`-newer` 0 命中(**这是 21:04 那轮的读数;交接重打后的当前包见 `CHANGELOG.md` 同版末条**) | 未验:大屏(600dp+)强制可调整性只做了 manifest 核对,**没有平板模拟器实跑**;Android 17 的其它行为变更未逐条评估 |
| 播放进度跨设备交接(P1) | ✅ **2026-11-15 四端代码完成,Android ↔ 鸿蒙真机双向跑通** | 复用同步那条已认证连接(`hello` 带 `live: true`,老版本忽略);1 Hz 状态 + 暂停/跳转/换集补帧;取过去时播放方先暂停并回 `taken`,请求方按 `pos + rtt/2 × rate`(上限整集结束前 1.5 s)seek 起播;**从不自动接管 / 自动播放**;直播流不参与。读数:Android `state=3 position=371601` → 暂停 `375090`;鸿蒙日志 `交接暂停 … at=442778ms` → Android `state=3 position=445799`。附修一个只在鸿蒙出现的刷新问题(H284)。**未验**:macOS / iOS 面板上的交接运行(Apple 侧只过编译) | 研究文档 §6;隐私版本同轮 +1(Android / 鸿蒙 5,macOS / iOS 6) |
| 回滚预案 | **2026-11-13 已落文 `docs/ROLLBACK.md`**(取件处、四渠道分步动作、回滚包验收、数据兼容) | 口径是"用旧代码出更高版本";**真正回滚一次与商店后台上操作仍未演练**,文末 §八 如实列着 |

---





