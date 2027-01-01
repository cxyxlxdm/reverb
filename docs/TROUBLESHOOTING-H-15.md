# 余音 · Reverb 踩坑记录 H310 起(第 15 块)

> 2026-12-14 自 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) 拆出(文档写作规矩 2:单文件 ≤100 KB),
> 原文照抄、未改一字。索引与其余块见 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md)。
> 原节名「鸿蒙(HarmonyOS NEXT / ArkTS)」是历史遗留(H 号起于鸿蒙侧),条目实际跨端。

### H310. 发现页搜索框点一下就失焦 —— 搜索条与正文分支挂在同一视图,分支切换把它整段换掉

**现象**(PDF 实测 macOS 1.1.0(7);iOS 同构)。点顶部搜索框出现一次明显刷新,占位文案不动、
光标不出现,键入无反应;同进程电台页搜索框完全正常。无障碍树在点击前后从元素 2~47 整体变成
74~107,说明从搜索框到「每日热门」整段被替换。

**根因**。`DiscoverView.body` 里 `Group { if isSearchActive / else if showingHistory / else popularContent }`
与 `.safeAreaInset(edge:.top) { searchBar }` 挂在同一视图。点击 → `.focused($searchFocused)` →
`showingHistory` 翻转 → 分支切换 → inset 里的 TextField 被销毁重建,`@FocusState` 随之失效。
PDF 猜的是榜单刷新导致,实际与榜单无关;电台页正常是因为它用系统 `.searchable`,输入框由工具栏持有。
Android / 鸿蒙的搜索框本来就在分支之外,没有这个缺陷。

**修法**(macOS / iOS)。把搜索条拆成独立 `SearchBarView`,固定为外层容器的第一个子视图;
正文三分支放到第二个子视图里切换。`@FocusState` 由不会被重建的父视图持有,经
`FocusState.Binding` 接给输入框;不加变化的 `.id()`、不把输入框放进 if/else。清空与提交路径保留。

**验收**。判据是点击后光标立即出现、连打 20 字符不丢、中文候选正常、输入时「继续收听」/「每日热门」
不重排、电台页搜索框保持正常。仓库没有 UI 测试,这些需要在出包机器上手工过;本轮只过编译门。

**教训 / 可复用的规律**。
① 「控件坏了」先查视图身份:句柄立刻失效 + 整段 AX 编号变化,指向的是重建而不是输入法或权限。
② `.safeAreaInset` / 修饰器挂在同一视图上时,里面内容会随视图 body 的分支切换一起重建。
③ 高频状态隔离(鸿蒙 H64 那种)适用于榜单;焦点问题则是「低频但会换分支」的状态同样能毁掉控件。
### H311. 小宇宙 feed 被 IP ACL 拦截后没有替代源 —— 国内厂商源太封闭,改用 Apple 目录里同节目的其他公开 feed

**现象**。不在小宇宙白名单的网络下打开「忽左忽右」等频道,即使 H307 的拦截识别生效,
也只是显示「数据源暂不可用」,依旧看不到单集。实测 `feed.xyzfm.space/cv4bkgpuglwp`
302 → `other-qiniu.jellow.site` 的 HTML 页;本机缓存也没有这些源。

**根因**。Apple Podcasts 只是**目录索引**,它的 `feedUrl` 由播客作者自己提交 —— 大量中文节目
在 Apple 目录里只有一个小宇宙条目,而小宇宙的 feed 有 IP ACL,换个网络就被拦。之前的实现只认
Apple 返回的第一条 feedUrl,没有任何「同一节目的多个候选源 + 失败换源」机制。
需要说清楚边界:**Apple 不是 RSS 托管方**,它不提供"非国内厂商的 RSS",
公开 `itunes.apple.com/search` 用全名搜「忽左忽右」甚至搜不到(返回 1 条不相干的),
用缩写或作者名才出现两条 —— 一条小宇宙(被拦)、一条喜马拉雅(可访问)。
Apple Podcasts App 用的是内部 `amp-api`(裸请求 401),那条路不能走(零后端 + 不接三方 SDK)。
fyyd / gpodder 对这类中文节目基本没有覆盖。所以"全部换成非国内厂商源"在中文播客上无源可用,
本次口径是**可达优先、小宇宙垫底**:其它源在前,小宇宙留作最后兜底。

**修法**(四端)。
1) `gen-seed.py --enrich` 构建期给种子清单里的小宇宙源补 `altFeeds`:用作者名/节目名搜 Apple
   目录,收集同名条目的 feedUrl,按可达性排序、小宇宙永远垫底(`--selftest` 验优先级断言)。
   实测 32 条小宇宙源里只有 2 条在 Apple 有第二个不同 host 的条目
   (忽左忽右 → 喜马拉雅、自我进化论 → bojilab),其余本就没有替代源,这是 Apple 目录的覆盖上限。
2) 四端 `Podcast` 加 `altFeeds` 字段(旧缓存/备份解码为空,保持兼容);三端种子清单随包带候选,
   鸿蒙单独打一份 `rawfile/feed_alternates.json`(只有映射、无内容元数据,不构成可浏览目录)。
3) 四端 `PodcastRepository.feed()` 在主源被判平台拦截时按 altFeeds 逐个重试;网络失败/解析失败/
   401 都不换源;换源成功按主 URL 记账缓存,下次进详情页仍秒开。
4) 官网 `recommended.opml` 优先输出可达源,不再把已知会被拦的小宇宙地址写进推荐清单。

**验收**。2026-11-28 本机实测:`PodcastRepository.feed(小宇宙 URL)` 返回喜马拉雅源的 584 集
「忽左忽右」,全链路打通。单测:macOS +3(Codable 兼容/往返/种子断言)、Android +2(PodcastJson
往返/旧数据兼容)、Python `--selftest`;三端全量 macOS 119 / Android 136 / 鸿蒙 88 全绿。

**教训 / 可复用的规律**。
① 「换源」的前提是构建期就得把候选找齐 —— 运行时单看 Apple 返回的第一条,选中哪个源靠运气。
② 目录索引 ≠ RSS 托管方:Apple 不替作者托管 feed,想绕开某个托管商要先确认目录里有没有别的条目。
③ 限流(429/403)会让"没找到替代源"和"没查到"混淆 —— enrich 不重试、可重复跑、已补全的跳过,
   避免把限流误判成结论。
④ 主源被拦才换源,别把网络抖动/401 也拿去换 —— 那会把凭据问题和可用性问题搅在一起。
### H312. 华为两次驳回同一版:运行时开关挡不住「包里有」——商店包要按编译期剥离重做

**现象**。2026-11-24 与 12-02,华为对 1.1.0 给出同一类拒因(审核指南 9.5):
「应用含有知名播客、CCTV 电台等内容,但未提供相关授权证明」。第一次的处理是
**运行时默认关闭 + 用户可手动开启**(1.1.0 的「三方内容」与「完整直播电台」两个开关),
第二次驳回说明这条不成立 —— 审核看的是**包里有没有**,不是默认开没开。
同时两条功能问题:①「发现-每日热门-详情:当前网络无法访问该频道」;
②「电台-播放电台-投播至:没有可以投播的设备」。

**根因**。
- 开关是运行时状态,清单、种子、目录接口全在包里;审核员一旦打开开关(或换一版默认值),
  内容就回来了。合规上要能"证明包里没有",只有**不打包**这一条路(硬规矩 1)。
- ① 是 H308/H311 那条:小宇宙 feed 被 CDN 拦成 HTML,详情页只剩一句笼统错误。
  已在 `feat/1.1.1` 修掉(拦截识别 + 候选源换源),本轮只是把它合进 1.1.0。
- ② 是投播入口的**空态**:鸿蒙挂的是系统 `AVCastPicker`,面板归系统画;Android 是自研 DLNA,
  但"没设备"的弹层同样是个死胡同。测试环境没有接收端,这个入口必然空转。
  鸿蒙公开 API 里没有"附近有哪些投播设备"的查询(`getAllCastDisplays` 只回**已投出**的
  虚拟屏,没设备时恒为空),所以"没设备就不显示"在鸿蒙上做不到。

**修法**(2026-12-02)。
1. **Android 重新分流**:`productFlavors` 恢复 `full` / `store` 两个渠道,
   `BuildConfig.CATALOG` / `SELF_UPDATE` / `CAST` 三个常量按渠道取值;
   两份内置清单从 `src/main/assets` 挪到 `src/full/assets` —— store 包里根本不存在。
   `build-release.sh` 加 `--store`,并在出包后**双向**解包判据:store 必须 0 命中、full 必须命中。
2. **商店包的功能面**:电台页改成「搜索 + 我的电台 + 收藏」(能收藏、能编辑、能播放,
   但没有热门、精选与「完整直播电台」开关);首页没有分类榜单与随机电台,首屏是订阅引导;
   设置页隐藏「完整电台」「三方内容」「投放」「检查更新」四项(它们在该包里没有作用面)。
3. **关键词检索不再受 `CATALOG` 限制**(Android / 鸿蒙同改)。这是口径修正:被禁的是
   **下拉可见**的内置内容,用户自己敲进去的那一句是被允许的入口。原先商店包只收 URL。
4. **鸿蒙同口径**:`Features.CATALOG=false`、删 `rawfile/radio_stations.json`、
   功能开关里去掉三项;播放页去掉 `AVCastPicker`(维护者拍板:投播仍可从系统控制中心的
   播控卡片发起,那是系统的入口,空态不归本应用)。
5. **投播入口**:Android 商店包 `CAST=false` 整颗不出现;完整包不变。
6. **自更新只在完整包,而且是结构性的**:`SelfUpdate` 的四处引用(冷启动、设置页那一行、
   `SelfUpdateHost` 弹窗)全部收进 `if (BuildConfig.SELF_UPDATE)`,并新增
   `src/store/AndroidManifest.xml` 摘掉 `UpdateDownloadService` 与
   `REQUEST_INSTALL_PACKAGES`。只加常量不加清单时,商店包里仍能搜到 `api.github.com`
   (实测 1 处)—— 两半都做才等于"没有"。

**验收**。Android `compileStoreReleaseKotlin` / `compileFullReleaseKotlin` exit 0;
两渠道各 136 条单测全绿(0 failure / 0 error);`./build-release.sh --store` 与
`./build-release.sh` 都出包并签名,解包判据:`reverb-store.apk` 内
`assets/seed_podcasts.json` / `assets/radio_stations.json` 均 0 命中,
`reverb.apk` 均命中;store 包的 dex 里已搜不到 `marketingtools`(Apple Charts 被 R8 剔掉)。
鸿蒙 debug HAP `BUILD SUCCESSFUL`,包内无 `radio_stations.json`。
商店包 dex 对 `api.github.com` / `SelfUpdate` / `UpdateDownloadService` / `REQUEST_INSTALL_PACKAGES`
全部 0 命中,`aapt2 dump permissions` 也读不到安装权限;完整包仍有(3 处 / 7 处)。
**未验**:真机界面(本轮没有设备在手)、华为复审结果。

**release 资产替换**(2026-12-02)。本机到 `uploads.github.com` 的长连接这次更糟:整包在
~3.4 s 处被重置(HTTP/2 与 HTTP/1.1、走代理与直连、沙箱内外都一样),连 2 MB 探针都过不去,
只有 1 MB 能稳定 201。于是按 H301 那条老路重走一遍:切 258 个 1 MB 分片 → 逐段传成资产
(258/258,大小逐片核对)→ 一次性 `workflow_dispatch` 在 runner 上拼回、校验
`size=270355732` / `sha256=3278da2a…`、上传正式 `reverb.apk`、删掉分片 → 删工作流文件。
`gh release upload --clobber` 会**先删后传**,第一次失败时把在架的 `reverb.apk` 删掉了 ——
靠事先留档的旧字节(270,327,060 B / `575b6c57…`,与 release digest 一致)才没有丢东西。

**补记(同日,换鸿蒙包时找到真凶)**。同一台机器、同一条链路,`curl --http1.1` 一次就把
181,896,658 B 传完(33.8 s,201,digest 与本地一致);默认 HTTP/2 则在 6 s 处报
`curl: (16) Error in the HTTP2 framing layer`。所以那一夜的「~3.4 s 必断」不是带宽也不是
代理,是 **HTTP/2 framing 在大 body 上的失败**。今后替换 release 资产的顺序改成:
① `curl --http1.1 --data-binary @file` 直传 → ② 失败再退到分片 + 一次性 workflow。
先用 `--http1.1` 这一步成本几乎为零,分片那条路留作兜底,别再默认走它。

**教训 / 可复用的规律**。
① 「默认关闭」不是合规证据,「不在包里」才是。凡是拿得出解包判据的,就别拿开关当交付。
② 渠道差异要落在**编译期常量 + 资产位置**两处;只改常量不改资产位置,包里仍然有那份文件。
③ 同一份文档里"合并"与"分流"会同时存在 —— 写清楚日期与触发事件,别只留结论,
   否则下一个人会以为其中一处是笔误(本轮 FEATURES / AGENTS / build.gradle 都按这个写法改)。
④ 系统组件(投播面板)的空态不归应用控制时,正确做法是**不给入口**,而不是改文案。

---
### H313. 装包报 `packageInfo is null` —— 不是包坏了,是没下完

**症状**。维护者从 `reverb-cast` 的 `1.1.0` 下载 `reverb.apk`(270,355,732 B)去装,安装器
弹 `packageInfo is null`(等价于「解析包失败」)。第一反应会怀疑:是不是这轮重新打的包签名坏了 /
AGP 升级把 manifest 编坏了 / compileSdk 37 太新。

**结论:包没问题,文件被截断了。** 排查顺序应当是「先量字节,再谈兼容性」——
这一步只要一条 `ls -l`,却最容易被跳过。

**实测证据(2026-12-03 上午)**。

- 远端 `reverb.apk` 的 asset `size=270355732`、`digest=sha256:3278da2a…`,与本地
  `shasum -a 256` 逐字一致 ⇒ 上传那份是完整的。
- 本机 `gh release download` 15 秒后报 `unexpected EOF`,**只拿到 58,522,229 B(21.6%)**;
  改用 `curl -L --http1.1 -C -` 断点续传,**反复 5 次**才补齐(中途多次
  `SSL_ERROR_SYSCALL` / `transfer closed with 204934420 bytes remaining`),补齐后哈希与本地一致。
- 把完整包 `head -c 58522229` 截一段再喂给工具链,复现出安装器那一类报错:
  `aapt2 dump badging` → `failed opening zip: Invalid file`;
  `apksigner verify` → `ApkFormatException: Malformed APK: not a ZIP archive`。
  这正是 `PackageManager.getPackageArchiveInfo()` 返回 `null` 的成因。

**包本身的体检(两份都过了)**。

| 判据 | `reverb.apk` | `reverb-harmony-1.1.0.app.zip` |
|---|---|---|
| 外层 zip CRC | 147 条目全 OK | 1 条目 OK |
| 签名 | v2 ✅ / v3 ✅(v1 不适用,minSdk 26) | `hap-sign-tool verify-app` → **success**,Digest verify true |
| 签名 profile | — | `type=release`、`app-distribution-type=app_gallery` |
| zipalign | `-c -v 4` → Verification successful | — |
| 版本 | `versionCode=11` / `1.1.0` / 包名 `com.yuyin.reverb.android` | `versionCode=1000010` / `1.1.0` / `com.yuyin.reverb` |
| 旧工具可读 | build-tools 34 的 `aapt2` 也读得出 | — |

**处置**。README 与 release 正文都加了一节「安装提示 `packageInfo is null` 怎么办」,
给出「先量字节 → 再断点续传补齐」的两步,并附可直接粘的 `until` 循环:

```bash
until [ "$(wc -c < reverb.apk)" -ge 270355732 ]; do
  curl -L --http1.1 -C - -o reverb.apk \
    https://github.com/cxyxlxdm/reverb-cast/releases/download/1.1.0/reverb.apk
done
```

**教训**。
① 分发包的「能不能下完」是交付质量的一部分,不是用户自己的事。270 MB 单文件在国内直连
GitHub 基本必断,`gh release download` 自己都不会续传 —— 报错文案却把矛头指向「包坏了」。
② 判断包坏没坏,**先比字节数与哈希,再做任何工具链检查**。顺序反了会把时间花在
「是不是 AGP / compileSdk 的锅」上。
③ 大包下载失败的症状与「签名损坏」「manifest 编坏」高度相似(都是解析期报错),
但只有前者能用「大小不对」一眼区分。

---
### H314. 不再向商店提交包后,为审核做的渠道拆分与内容隐藏就成了纯负担

**现象**。2026-12-04 维护者决定四端只走 GitHub Releases,不再提交任何应用商店、不再走
TestFlight。回头看 12-02 为华为审核做的两件事都失去了意义:Android 的 `full` / `store`
两个 flavor(+ 鸿蒙 `Features.CATALOG=false`),以及 1.1.0 引入的两个"默认关"运行时开关
(三方内容、完整直播电台)—— 后者是第一次驳回时的妥协,前者是第二次驳回时的妥协。

**处置**。
① 代码层把 H312 涉及的 33 个代码文件恢复到拆分前(`8ee42d1^`),删掉 `src/full/` 与
`src/store/`,两份 json 回 `src/main/assets/`,鸿蒙 `radio_stations.json` 回 rawfile;
`build.gradle` 只剩一份 `defaultConfig`,`build-release.sh` 不再收渠道参数。
② 两个开关默认值 false→true(键不变),老用户已存值仍沿用;地区选择不再被"三方内容"
开关改写(开启时强制美国、港澳台回落的那套逻辑删除),四端一致跟随设备。
③ 文档 `docs/FEATURES.md` 的「渠道差异」整节重写为"四端无差异";CHANGELOG 记口径。
**验收**。Android `compileReleaseKotlin` + `testDebugUnitTest` 全绿;解包确认只有一份
`reverb.apk`,`src/full` / `src/store` 不存在。

**教训**。合规改造要当成"有到期日"的技术债登记 —— 一旦分发口径变更,编译期 split + 默认
关开关 + 地区强制回落这一串耦合要能一次性拆干净,否则留着就是"没人敢动"的死代码。回滚时
按文件粒度 `git checkout <before> -- <files>` 比 `git revert` 更稳:后者会把同提交里的
namecache 大文件也一起回滚,而那份是另一批同步的产物、与渠道无关。
### H315. 播客更新日期英文显示,用户看不懂(issue reverb-cast#1)

**现象**。GitHub issue #1:用户截图里单集更新日期是英文 `Fri, 21 Aug 2026`,
"我这种小学生看着真费劲",希望中文年月日,给个开关也可以。

**根因**。四端格式不统一:Android 用 `SimpleDateFormat("EEE, dd MMM yyyy", Locale.ENGLISH)`;
鸿蒙手写 `WEEKDAY_NAMES/MONTH_NAMES` 拼英文;macOS / iOS 虽然源码写的是
`NSLocalizedString("yyyy年M月d日")`,但英文 lproj 里这个 key 被译成 `"MMM d, yyyy"`,
英文系统下就是 issue 截图那样。

**处置(两轮)**。第一轮按 issue 字面诉求把四端统一成固定字面格式 `yyyy年M月d日`,
不跟随语言。用户随即补充"**如果切换为英文,要自动转换成英文日期**",于是第二轮改成
**跟随界面语言**:中文 `2026年8月21日`、英文 `Aug 21, 2026`、法西各自本地化月份。
- 苹果端各 lproj 早有这个 key 的本地化值(en=`MMM d, yyyy` / fr·es=`d MMM yyyy` /
  zh-Hant=`yyyy年M月d日`),恢复 `NSLocalizedString` + `Locale.autoupdatingCurrent` 即可 ——
  应用内 `AppleLanguages` 切换同时改写选中 lproj 与 locale,格式串与月份名自动同步。
- Android 用 `Locale.getDefault()`:应用内语言由 `LocaleUtil` 写进 default(见 SettingsStore.language),
  按 `locale.language` 选 zh / en / fr·es 三种格式串。
- 鸿蒙读 `i18n.System.getAppPreferredLanguage()`(应用内切换当场写入,见 SettingsStore.applyLanguage),
  本地化月份名另备英/法/西三张表;新增可注入语言的 `formatPubDateWithLang` 供单测覆盖四分支。
- 开关不做:格式随界面语言自动切换,再给开关只是把简单问题复杂化。解析失败仍退回原始串前 16 字符。
**验收**。Android 编译+单测、macOS 120 项、鸿蒙 89 项全绿;iOS 编译门通过。鸿蒙
`DateParse.test.ets` 由旧断言"定死英文缩写→固定中文"再改为四语言分支逐条断言。

**教训**。多语言 key 的**默认值**也是一种"配置":`NSLocalizedString("yyyy年M月d日")` 看着像
中文,实际英文 lproj 覆盖后不是。但这不是"key 有 bug",而是需求先被理解成"固定中文"、
后来才明确"跟随语言"—— 先做固定字面格式反而把已有的本地化能力拆掉了。遇到"看不懂/要中文"
这类反馈,先确认是"默认界面语言不对"还是"格式不该跟随语言",两者改法完全相反。
### H316. macOS 冷启动直接落在「最近搜索」而不是推荐首页

**现象**。用户反馈 macOS 版打开后默认显示搜索历史页,期望是推荐首页。

**根因**。代码里 `RootView.section` 默认就是 `.discover`,`DiscoverView` 的正文三分支是
`isSearchActive ? 搜索结果 : showingHistory ? 最近搜索 : 榜单`,而
`showingHistory = searchFocused && 空查询 && 历史非空`。没有任何代码在启动时写
`searchFocused = true` —— 是 macOS SwiftUI 在窗口成为 key window 时把首个 `TextField`
**自动聚焦**,于是条件成立、冷启动直接落到历史页。代码层找不到"凶手",因为它是系统行为。

**处置**。加一道"用户主动激活"闸门:`DiscoverView` 新增 `@State searchActivated`,
`showingHistory` 额外要求它为真;`SearchBarView` 新增 `onActivate` 回调,由 TextField 的
`.onTapGesture` 触发(点击手势与编辑并行,不拦光标定位)。清除搜索时一并复位。
iOS 同构实现同改,保持苹果两端一致。

**教训**。SwiftUI 的 `@FocusState` 初值不一定等于"用户没交互过"—— 系统自动聚焦与用户点击
在值上无法区分。凡是"聚焦才显示"的面板,都要另设一个显式的"用户交互过"状态,否则
首启一定被系统自动聚焦带偏。
### H317. 第三方转接源把被剔除的 21 档节目内置回来

**现象**。H314 第一轮按"小宇宙 RSS 不再启用"处理时,只找到 9 档喜马拉雅公开 RSS,
其余 21 档(岩中花述、谭立人、独树不成林、罗永浩的十字路口、张小珺、42章经、
十字路口Crossing、投资ABC、起朱楼宴宾客、跨海电波、难得正经、姜思达、西西弗高速、
大罗小罗聊热点、灰度纪年、摸鱼早报、睡前短资讯、小小新问、商业早8点、跨国串门儿计划、
果壳时间)从种子清单剔除。用户随后明确:不再分发应用商店、没有审核约束,
"能内置就内置,第一要素是保证可以正常播放,其他都不重要"。

**根因**。第一轮把"没有小宇宙以外的公开源"等同于"找不到可用源",漏掉了第三方转接:
Apple 目录里这些节目的 `feedUrl` 指向 `feed.xyzfm.space/<hash>`,直连会 302 到 HTML 拦截页;
但 GetPodcast 有公开的 `https://cgi.getpodcast.xyz/cgi/parse?url=<feedUrl>` 接口,
能把 hash 换成标准 RSS `https://rssgen.podwise.ai/rss/xyz/<24hex-id>`。

**处置**。
① 用该接口批量转换 30 档原本只有小宇宙 feed 的节目:9 档保留已验证的喜马拉雅 XML,
21 档改用 Podwise 转接 feed。
② 逐条实测:feed 200 + XML;每档 11~15 集;首条 enclosure 指向 `media.xyzcdn.net`;
普通 UA 带 `Range: bytes=0-1023` 全部返回 206, Content-Range 显示完整文件大小
(不是蜻蜓那种 25KB 试听片段)。岩中花述最新 2026-11-24,罗永浩最大 254MB。
③ `XIAOYUZHOU_REPLACEMENTS` 从 9 项扩到 30 项,`enrich()` 不再丢节目,
`--selftest` 断言"覆盖 ≥30 + 不含小宇宙直链 + 岩中花述走 rssgen.podwise.ai"。
④ 以 H314 之前的清单为模板,把 21 档按原榜单位置插回;四端种子 + 官网 OPML 同步。
⑤ `sync.sh` 补上鸿蒙 `rawfile/seed_podcasts.json` —— `SeedCatalog.ets` 本来就按这个名字读,
只是 H314 没拷进去;补完四端首屏都有兜底清单。
⑥ `feed_alternates.json` 为空映射(替代表已全部可达),保留兼容旧缓存的换源路径。

**验收**。`gen-seed.py --selftest` 通过;`sync.sh --check` 四端副本一致;
OPML 15 条含岩中花述、灰度纪年、罗永浩的十字路口、独树不成林。

**同意页收尾**。这两个地址属于"新增/变更网络访问地址",按仓库硬规矩四端
`PRIVACY_VERSION` +1(Android / 鸿蒙 7 → 8,macOS / iOS 8 → 9);同意页"联网时"段
写明默认开启的三方内容开关与转接源,Android / macOS 的"应用内更新"段改成镜像主路、
GitHub 兜底。Android / 鸿蒙五语种与 macOS / iOS 四语种 `.strings` 同步改完;
官网 `privacy.html` 已单文件部署并四方 SHA-256 验收。`docs/PRIVACY.md` 与官网页面
先于本次同意页改动完成,版本号提升后才把用户侧文案追齐。

**教训**。"非某平台源"和"不可播放"是两件事。用户要的是能播,不是来源洁癖;
直接 feed 被拦时,先找第三方转接/聚合,再决定是否真的无解。另一个坑是校验音频不能只看
HTTP 200——蜻蜓的 enclosure 也 200,但只有 25KB,必须看 `Content-Range` 总长度。
### H318. 内置精选能播了,从「每日热门」点进去还是"数据源暂不可用"

**现象**。H317 之后从「内置精选 · 推荐」点岩中花述能正常加载 15 集、能播;
但同一条节目从「每日热门」(Apple 榜单)点进去仍然失败,Android / iOS 都一样。
iOS 用户反馈"岩中花述还是播不了"时,第一反应是转接源挂了 —— 实际转接源好好的。

**根因**。种子里那些节目的 `feedUrl` 已经被 `enrich()` 换成转接源,但
**Apple 榜单 / iTunes 搜索返回的 `feedUrl` 仍是 `feed.xyzfm.space/<hash>`**。
换源逻辑 `altFeeds(for:)` 按 URL **精确相等**匹配,两个地址不同就查不到替代源,
于是主源(小宇宙)被 ACL 拦成 HTML 拦截页后无源可换,直接落 `unavailable`。

两个入口走的是两条不同的地址,这才是关键 —— 同一个节目,两条路一条通一条不通。

**处置**。
① 种子条目录入原始地址作别名:`enrich()` 替换时写 `aliases: [原始 xyzfm 地址]`;
   `gen-seed.py --aliases` 用 iTunes `lookup?id=...` 按 id 反查补齐(幂等,已补 31 条)。
② 四端 `altFeeds(for:)` 支持两种命中:主 feedUrl 相等,或传入地址命中别名
   (命中别名时返回该节目的替换源)。别名**不是候选源** —— 返回值统一过滤
   `feed.xyzfm.space`,否则只是把"被拦"再试一次,白等一个超时。
③ `sync.sh` 把别名一并写进鸿蒙的 `feed_alternates.json`(29 条),
   鸿蒙 `SeedCatalog.ets` 走同一套过滤;Android / macOS / iOS 在各自 `SeedCatalog` 里做。
④ 新增单测:岩中花述原始地址必须反查到 `rssgen.podwise.ai/...`、候选里不得出现小宇宙、
   从替换源本身进来不得反向给出候选。

**验收**。macOS `swift test` 123 项通过(含新增 3 项);Android `gradlew test` 通过;
鸿蒙 `assembleHap` BUILD SUCCESSFUL。映射实测:
`feed.xyzfm.space/hwen8wf69c6g` → `rssgen.podwise.ai/rss/xyz/625635587bfca4e73e990703`;
`feed.xyzfm.space/cv4bkgpuglwp`(忽左忽右)→ `www.ximalaya.com/album/12817863.xml`。

**真机验收(iPhone 16 Pro,1.1.0 build 6)**。从「每日热门」点岩中花述,日志逐行对上:

```
18:31:38.994 [RSS] fetch https://feed.xyzfm.space
18:31:39.274 [W] 源被平台限制 code=200 mime=text/html final=https://other-qiniu.jellow.site
18:31:39.280 [W] feed 备用源 #0 被平台限制
18:31:39.280 [RSS] fetch https://rssgen.podwise.ai
18:31:41.166 [I] fetch "岩中花述" → 15 单集 (1885ms)
18:31:41.166 [I] feed 主源被拦,换用备用源 #1 成功 episodes=15
```

随后 `AVPlayerItem readyToPlay`、`AudioCache cache done bytes=108296876`(108 MB 完整音频,
不是试听片段)、进度 0.1→0.4 递增,自动续播下一集也正常。第二次进入时命中平台级熔断
(`fetch 平台级拦截熔断中 https://feed.xyzfm.space (1ms)`),连那一次 302 都省了。

**教训**。"同一节目"在系统里可能对应多个地址,凡是按 URL 建索引的地方都要问一句:
这个键从别的入口进来会不会不一样?内置清单和线上榜单是两个数据源,
只修其中一条路的映射,另一条路会以"看起来完全没修"的方式失败。
### H319. 1.1.0 release 包检查更新永远说"已是最新版本"

**现象**。用户自己的手机装的是 1.1.0 release,启动自动检查与设置页手动检查都报
"已是最新版本";而同一版本号的本地开发包能正常发现 1.1.1。

**根因**。两包写死的更新地址不同。1.1.0 release 是 12-04 14:59 发的,早于
`7ceb602`(15:18,仓库名改 `revert-cast` → `reverb`)和
`25baebe`(15:54,更新主路改自有镜像),包里仍指向
`api.github.com/repos/cxyxlxdm/revert-cast/releases`。这个旧名重定向到已归档的
`cxyxlxdm/reverb-cast`,那里最新就是 1.1.0 —— 它当然查不到 1.1.1。
从旧包 dex 里可以直接搜到 `https://github.com/cxyxlxdm/revert-cast`。

**处置**。不能改已装客户端的地址,只能把"旧地址"这一路也平移到新版本:
在旧仓补 1.1.1 兼容发布,资产用主仓同一份 `reverb.apk`(SHA-256 一致),
发布说明指向主仓与 `https://cxyxl.cn/reverb/download.html`。
标题必须是纯 `1.1.1` —— 旧包在 GitHub API 403 时走 Atom 回退,
`parseAtomTags()` 只认 `^\d+(\.\d+)*$` 的 `<title>`,带中文后缀的标题会被跳过。
旧仓操作完立刻改回归档状态。

**验收**。真机重装 1.1.0 release 后:自动检查先命中"以后再说"留下的跳过键
(`update skipped key=1.1.1@b23c595e…`),手动检查
`update available remote=1.1.1 local=1.1.0(11) size=270359828 manual=true`,
弹窗出现"发现新版本 1.1.1 / 新版本已下载完成(约 258 MB)"。

**教训**。分发地址改了之后,**已发出去的包不会跟着改**。兼容不是"让旧仓自己成为第二套真相",
而是把旧地址当成一条转发通道:资产逐字节相同、说明指向新地址、每次发版同步平移。
否则旧用户在自己的设置页里会看到"永远没有更新",而我们这边看到的是"明明能检测到"。
### H320. 时雨集 / 洪晃播客等小宇宙源无法看列表与播放

**现象**。Apple 榜单与关键词搜索给出的 `feedUrl` 是 `feed.xyzfm.space/<短码>`；真机上这些地址
被平台换成 `text/html`（鸿蒙日志还能看到最终落到 `other-qiniu.jellow.site`），于是频道页空白、
搜索页只剩无关结果。H311/H314 曾在随包种子里逐档补 `aliases`，只覆盖了内置精选那几档；
时雨集、洪晃播客这类从榜单/搜索进来的节目不在清单里，补一档解决一档不是方案。

**根因**。小宇宙拦截是**通类**的，而换源表是**逐档**的。更小的坑是入口分叉：Android 与 Swift
的搜索页粘贴 URL 分支直接调 `rss.fetch`，绕开了 `feed()` 里唯一的平台拦截换源分支；鸿蒙
搜索本来走 `feed()`，所以只有前两端多一层缺口。

**处置**。四端统一新增 `FeedAliasResolver`：仅在主源返回平台拦截后，向公开接口
`cgi.getpodcast.xyz/cgi/parse?url=...` 送那一个公开 feed 地址，带浏览器 UA 与
`Referer: https://getpodcast.xyz/`（默认客户端 UA 会被 Cloudflare 挡掉）；返回值必须满足
`https://rssgen.podwise.ai/rss/xyz/...` 白名单才追加为候选，并缓存成功结果。任何失败都只是
"没有这个候选"，原有种子备用源与缓存兜底不动。Android / Swift 的搜索直链改走 `feed()`，
三条入口收敛到同一条换源链。隐私政策与四端同意页补 `cgi.getpodcast.xyz`；同意版本
Android / 鸿蒙 `8→9`、macOS / iOS 共享层 `9→10`。

**验收**。Swift 128 项、Android 全量单测与 release 编译、鸿蒙 91 项单测与 debug 编译全绿；
`tools/check-l10n.py` PASS。Pixel 3 debug 包与时雨集 / 洪晃播客原始地址：
`[Alias] xyz feed 自动换址` → `[Rss] parse ok episodes=15` → `search via RSS ok`，
洪晃频道页列出 15 集，点第一集 `state READY dur=1654900` 且音频缓存完成。
华为真机同样两档都命中换址并解析出 15 集。iOS 工程需把新增 Swift 文件加入 `project.pbxproj`
（显式文件清单），编译用 `OTHER_SWIFT_FLAGS=-disable-sandbox` 规避本机宏插件沙箱。

**边界**。解析服务只收到公开 feed 地址，不带账号、标识符、订阅列表或收听内容；白名单
保证接口若哪天返回别的 host 就宁可放弃。换址不是把 `rssgen` 当作新主源——服务端地址仍是
用户原有的小宇宙地址，缓存键与订阅凭据也都按原地址记账。
### H321. 两个版本号完全相同的 1.1.1(8)，内容不同（macOS 装错那份 = 换源缺失）

**现象**。macOS 用户反复「从官网下载、覆盖安装」，版本号显示 `1.1.1(8)` 没错，但小宇宙源依旧
听不了、检查更新永远「已是最新」。同一版本号却拿不到修复。

**根因**。1.1.1 在 12-04 首发、12-05 因 H320 换源**同版本重发**，两次产物版本号都是
`1.1.1 build 8`，但字节不同：

| 版本 | dmg SHA-256 | `cgi.getpodcast.xyz` | 换源 |
|---|---|---|---|
| 首发 12-04 | `013fa91c…`（6,885,655 B） | 0 次 | 无 |
| 重发 12-05 | `cc787182…`（6,892,307 B） | 4 次 | 有 |
| 重发 12-07（build 9） | `c583d775…`（6,908,181 B） | 4 次 | 有 + 横滑修复 |
| 重发 12-07（build 10） | `f68534bb…`（6,909,417 B） | 4 次 | 有 + 横滑 + 文案/去重提示修复 |

装到首发版时：换源代码根本不在包里 → 节目听不了；而远端版本号也是 1.1.1 → `isNewer` 恒 false
→ 检查更新永远「已是最新」，用户拿不到重发版。这是「同版本重发」与「按版本名判新旧」叠加出的死结
（macOS `SelfUpdate` 明确不检测同版本重发，见源码顶部注释）。

**判据**。解包看二进制：`strings Reverb.app/Contents/MacOS/Reverb | grep -c cgi.getpodcast.xyz`
——0 是首发版，4 是 12-05 之后的重发版；`grep -c HScrollRow` —— 0 是 12-07 之前，2 是 12-07 版
（横滑箭头）。或比对 dmg 字节数 6,885,655 / 6,892,307 / 6,908,181。

**处置**。让用户装最新那份（`f68534bb…`，build 10）。**彻底解法已经落地（12-07）**：
不改版本名，改发布页 tag 的段数 —— 镜像 `releases.json` 里这条写 `tag_name: "1.1.1.1"`
（build 10 起 `1.1.1.2`），而 `Info.plist` 仍是 `CFBundleShortVersionString = 1.1.1`。
`isNewer` 逐段比数字、缺段补 0，比较到第四段就是 `1 > 0`，**连没升级过的旧客户端也能识别**，
不需要改更新代码。映射写在 `tools/mirror-latest.py` 的 `TAG_OVERRIDES`，只作用于客户端读的
`releases.json`；`manifest.json` 保留原 tag，官网下载页仍显示 `1.1.1`。回归测试见
`SelfUpdateParseTests.testFourSegmentTagBeatsSameTripleVersion`。

**四段 tag 的重复提示**。安装后版本名不变，`isNewer` 仍判有更新。build 10 曾用 `update_installed_tag` 阻止同一包再次提示，后来改为只限制自动打开，见 H362。

⚠️ 仍然成立的一条：**同版本重发必须同时改 build 号**（本轮 9 → 10），否则「关于」里分不出装的是哪一次构建。
### H322. macOS 横向 ScrollView 不响应鼠标滚轮与拖动（继续收听滑不动）

**现象**。macOS 上「继续收听」横向卡片，用鼠标滚轮滚不动、按住拖动也滑不动；触控板双指横滑可以。
安卓是触摸屏，无此问题——所以这是 macOS 独有。

**根因**。SwiftUI 的 `ScrollView(.horizontal)` 在 macOS 上：滚轮只滚垂直方向，不会转成横向；
鼠标拖动本就不是桌面滚动方式（那是 iOS 触摸手势）。桌面上没有横向滚动入口，用户只能干看着。

**处置**。新增 `UI/HScrollRow.swift`：在系统 `ScrollView` 外套一层，两侧加左右箭头（点一下翻一屏），
滚动仍由系统负责、触控板横滑照常。继续收听改用它（`pageSize: 3`）。箭头只在 `items.count > pageSize`
时出现——只有一张卡时本就无需滑动。

**边界**。仅 macOS target 编译（iOS 有自己的 UI 目录，不共用 `UI/`）。Swift 128 项测试全绿。
### H323. 「独树不成林」显示「数据源暂不可用」——源没挂,是当时网络整体不通

**现象**。用户反馈「独树不成林」点进去加载不出节目,空态是「数据源暂不可用」。
这是 1.1.2 开工第一天要确认的第一件事:又是 H317/H318 那种转接源失效吗?

**查证**。三条独立证据,结论一致:

1. **公网侧源是活的**。取 `https://rssgen.podwise.ai/rss/xyz/64acd33c7a3d479103fbd32d`
   是合法 RSS 2.0,频道「独树不成林」,**15 集**,`lastBuildDate` 是当天 12:57。
2. **应用自己的日志**（`~/Library/Application Support/Reverb/Logs/reverb.log`,20:52 那一段）:
   ```
   [D] [RSS] fetch https://rssgen.podwise.ai
   [E] [HTTP] 传输失败 https://rssgen.podwise.ai
       ↳ NSURLErrorDomain -1001 请求超时
   [W] [RSS] fetch 空数据 https://rssgen.podwise.ai (21001ms)
   ```
   **同一次启动里** `rss.marketingtools.apple.com`、`api.fyyd.de`、`radio-browser` 也全部超时。
   一个源挂了不会连 Apple 榜单一起挂 —— 是当时这台机器的网络不通。
3. **界面文案的来源**。详情页的 `sourceUnavailable` 取的是 `feedStatus(feedUrl) == .unavailable`。
   从榜单点进去时 `podcast.feedUrl` 还是 `feed.xyzfm.space/...`,那一路 302 到 HTML 拦截页
   (`.unavailable`),而备用源 podwise 是超时(`.failed`) —— 于是页面显示「数据源暂不可用」。
   **文案说的是"主源被拦",不是"这一档的源坏了"**。

**处置**。不改源、不改代码:换网络或重试即可。真正值得记的是下面两条排查口径。

**教训**。

1. **本机沙箱出网是域名白名单,`curl` 打不通不能当证据**。本轮实测:`baidu.com` 200,
   `github.com` / `google.com` / `r.jina.ai` / `check-host.net` 全部
   `SSL_ERROR_SYSCALL`;同 IP 换 SNI 立刻握手成功(拿到的是 apple.com 的证书,说明是
   按 SNI 拦截的透明代理)。所以「我这里 curl 不通」只说明沙箱不放行,与用户网络无关。
   定性要靠**应用自己的日志**与**公网侧取回的内容**两头对齐。
2. **`.unavailable` 与 `.failed` 在界面上是同一句话**。前者是"平台拦截页",后者是"网络失败",
   用户看到的都是「数据源暂不可用」。这次恰好两者同时发生,更容易误判。若以后要再细分,
   得先给两端加一档文案(五语),不是改一处字符串。
### H324. macOS 选了分类,标签还是「分类 科技」两截并排

**现象**。发现页右上角的分类下拉,选完「科技」之后显示的是「分类 科技」,看起来像没选中。

**根因**。`categoryMenu` 的 label 是 `Text("分类")` + `Text(selected.name)` 两段并排:
「分类」是固定前缀,所选分类名只是接在后面,从来没有"替换"过。1.1.1 之前一直是这个形状,
只是分类少、用户没在意。

**处置**。标签位只放当前分类名,前面留一个 `line.3.horizontal.decrease` 图标表示"这是筛选器";
「分类」两个字退到 `.help()` 与 `.accessibilityLabel("分类：科技")`。iOS 没有这个下拉
(它用的是胶囊条),不用改。

**教训**。占位词 + 值并排的写法,在"值就是用户的选择结果"时会被读成"没生效"。
标签位该放**结果**,把"这是什么控件"交给图标与无障碍标签。
### H325. 逐字稿翻译的两个坑:`minimalIdentifier` 折简繁、`translationTask` 不重跑

**现象**。1.1.2 第一版翻译单测红了 5 条:中文稿判出来的标签是 `zh` / `zh-TW` 而不是
`zh-Hans` / `zh-Hant`;缓存文件名断言也跟着红。

**根因 1**。`Locale.Language.minimalIdentifier` 不是"原样返回构造时的标识":
`zh-Hans → zh`、`zh-Hant → zh-TW`、`en-US → en`。拿它当缓存键,简繁两种稿会得到两个
形状不一致的键;拿它判"是不是中文"又得再写一次前缀匹配。`maximalIdentifier` 也不行
(`zh-Hans-CN`,带地区,换个地区就换了缓存键)。
**修法**:`TranscriptTranslation.tag(_:)` 只出 `zh-Hans` / `zh-Hant` / `en` 三个值,
缓存键、摘要、方向判断全走它。

**根因 2**。同一对语言第二次点「翻译」(上次失败或被取消)不会重跑:`.translationTask`
的 configuration 在 `==` 上没变,SwiftUI 认为任务没变。**修法**:重试前
`configuration.invalidate()` 抬一次版本号。

**另一条必须知道的**:`prepareTranslation()` 是唯一能触发"下载语言包"确认的入口,而它只能
从 `.translationTask` 给的会话里调 —— 命令行、后台任务都替代不了。所以「翻译功能有没有
真的能用」这件事,单测与编译门都证明不了,必须在 GUI 里点一次。本机 `en ↔ zh-Hans`
的 `LanguageAvailability.status` 是 `supported`(未安装)。

**2026-12-09 补**:系统下载弹窗已经截图确认(见 `05-翻译语言包下载提示.png`)——
标题 `Download Languages to Translate`,列出 `English (US)` 与 `Chinese (Mandarin, Simplified)`,
各有 `Download`,底部 `Done`,说明「下载的语言在所有 App 里可用、在 System Settings 管理」。
做法是编译一个最小 SwiftUI 探针,在 `.translationTask` 里直接 `prepareTranslation()`,
不依赖鼠标点击(本机 System Events / AX 权限被拒,CGEvent 只能移光标不能触发 SwiftUI 点击)。
**注意这只是系统弹窗的证据,不是从余音的翻译按钮点出来的**;译文本身仍需在真机 GUI 里
点一次 Download 后再点翻译验证。探针与临时改动都已清掉,产物未受影响。

**2026-12-19 补(从余音自己的翻译按钮走通,1.1.7 正式包 / macOS 27)**:本机辅助功能授权已在,
CGEvent 点击可用。注入 80 句英文转写稿 → 深链开播放面板 → 点第三个分页圆点进转写页 → 点工具栏
翻译图标:系统弹「下载语言以翻译」(标题/两行/两个「下载」/「完成」,与 12-09 探针截图同一形态),
弹窗挂在**余音进程自己的 AX 树**里(三个按钮 `1263,424` / `1263,480` / `1273,599`,各 50×24),
CGEvent 能点。点第一行「下载」后两行同时开始下载;`defaults read com.apple.translationd` 的
`InstalledLocales` 从空变成 `(zh_CN, en_US)`,资源在
`/System/Library/AssetsV2/com_apple_MobileAsset_UAF_Translation_Assets` 约 815 MB。下载完成后
`prepareTranslation()` 自动返回,`18:26:23` 点下 → `18:29:20` `[Translate] 翻译完成 80 句`
(约 177 s,绝大部分是语言包下载);第二行对照、显示/收起、缓存落盘、重启 `命中译文缓存 80 句` 全部正常。
详见 `docs/ON-DEVICE-TRANSLATION.md` 7.9 与 `docs/MACOS-GAPS.md` §6.5。**iOS 真机 2026-12-19 也走通了**
(同一份共享代码、同一个流程,用户手动点按钮与系统弹窗:20 句英文稿全译出、缓存落盘,
`docs/ON-DEVICE-TRANSLATION.md` 7.9.1、`docs/IOS.md` §5.1)。

---
### H326. 语音模型按需下载：判据方向反转、老用户不重下、233 MB 文件怎么挪

**症状 / 诉求**：安装包 258 MB（鸿蒙 173 MB），其中 228 MB 是从来不转录的人也每次更新都要重下的模型。1.1.2 要求把语音识别模型与翻译模型都做成按需下载。

**结论**：模型移出包，落点**不变**（`filesDir/sensevoice/`），所以老用户零下载。翻译模型在 macOS / iOS 本来就是系统下载、包里零字节；Android / 鸿蒙没有翻译功能，没有可搬的模型。

**坑 1：判据方向反转，别照旧文档验包。**
旧口径是「解包 grep 到模型 = 对」，新口径**反过来**：`assets/sensevoice` / `rawfile/sensevoice` 必须 **0 命中**，而下载器必须在包里。下载器不能查类名（R8 / ArkTS 编译会改），查的是日志 tag `ModelStore` 这个字符串常量：
```bash
unzip -l dist/reverb.apk | grep -c 'assets/sensevoice'                    # 0
unzip -p dist/reverb.apk 'classes*.dex' | grep -ac 'ModelStore'           # > 0
```
实测 APK 31,018,466 B（旧 258 MB）、鸿蒙 `dist/reverb.app` 16,207 KB（旧 173 MB），两端判据都过。`AGENTS.md` 的命令已同步改掉——**照旧那节验会把正确的包判成失败**。

**坑 2：模型文件必须真的从构建树里移走。**
`build-asr.sh` 原先下载到 `app/src/main/assets/sensevoice/`，而 `noCompress 'onnx'` 让它一分不压地进包。只改代码不改脚本，包体一点不会变小。现在脚本下载到 `.asr-cache/models/` 并**主动删掉** assets/rawfile 里的旧目录；`build-release.sh` 见到残留直接 `exit 1`。本机迁移用的是 `mv` 而不是重下（沙箱出网是域名白名单，hf-mirror 打不通）。

**坑 3：只信文件大小会给坏模型开门。**
旧代码按大小判断就绪；1.1.2 改成「大小 + sha256」双判据，并把验过的结果记在一个小标记文件里（含 mtime）。这样老用户第一次用只多花 1~2 s 校验，之后每次都走快路径。校验不过就**删掉重下**，不在坏 `.part` 上续传——续上去只会得到一个 sha 永远不对的死循环。

**坑 4：ArkTS 的枚举带不了负载。**
Android 把 `AsrEngine.Stage` 从 `enum` 改成 `sealed interface` 才带上 `DownloadingModel(done, total)`；鸿蒙的 `TranscriptState` 仍是数字枚举，只能加一个 `DownloadingModel` 标记，进度放在 `TranscriptStore.modelDone/modelTotal` 两个 `@Observed` 字段里。两端界面文案一致，实现形态不同，这是语言限制不是漏改。

**坑 5：`Promise<boolean>` 永远为真。**
鸿蒙 `ModelStore.ensure()` 里写 `if (this.verified(false))` 被 ArkTS 编译期直接判死：`verified` 是 async，返回的是 `Promise<boolean>`，这个条件恒真。补 `await` 才过。ArkTS 这类检查比 Kotlin 严，跨平台照抄实现时要逐行看 `await`。

**已补（2026-12-09）**：两个源都已上传并核验，见下面 H327。

**Android 真机已验（2026-12-09，Pixel 3 / Android 12，1.1.2-debug）**：装 1.1.2 debug 包覆盖旧 debug，隐私版本升到 11 弹出同意页；同意后逐项实测：

| 项 | 结果 |
| --- | --- |
| 老用户迁移 | 本地模型仍在 → 点「生成逐字稿」直接进识别，**无下载**，日志只有 `模型已加载`，并产出中文逐字稿 |
| 首次下载 | 清掉 `files/sensevoice/` 后点按钮 → UI 显示「正在下载语音模型 13%(30.3 MB / 228.5 MB)」+ 说明文字；下载完自动转写并出稿 |
| 断点续传 | 下载到 176,144,112 B 时 `am force-stop` → `.part` 保留；重进再点，UI 从 **82%(187.4 MB)** 继续，最终文件落地 |
| 落地校验 | 设备端 `sha256sum` 两文件与 `ModelCatalog` 逐字一致：模型 `c71f0ce0…cd51`、词表 `f449eb28…a1dc` |
| 删除 / 重下 | 设置页「离线语音模型 已下载 228.5 MB」→ 删除确认（提示"已生成逐字稿不受影响"）→ 变「未下载 下载」→ 点下载恢复；两次 sha 都对 |
| 闸门 | 飞行模式 + 关 Wi-Fi 后，音频下载报「关闭后蜂窝网络也允许下载与缓存」+ 重试；语音搜索触发模型时日志 `模型下载被计费链路拦下`，均**不静默跑流量** |
| 语音搜索 | 点麦克风录音 → 结束 → 走同一个 `ModelStore`（离线时被闸门拦下，日志有 `Reverb/ModelStore`），确认不是只有逐字稿页会触发 |

设备网络与设置已恢复到测试前状态（Wi-Fi 开、飞行模式关、逐字稿开关开、模型已下载）。

**仍未验**：① **鸿蒙真机**：本机没有 `hdc`、也没有连接设备，H326 的六步只验了 Android；② **Apple 翻译语言包**：`en ↔ zh-Hans` 状态仍是 `supported`（未安装），必须在 GUI 里点一次系统下载；③ **真实蜂窝计量网络**：Pixel 3 无 SIM（`mDataRegState=OUT_OF_SERVICE`），只能飞行模式 / 无网络覆盖同一 `CellularGate` 分支，没能插 SIM 实测计量蜂窝。设计、体积账、代码地图与验收清单见 `docs/ON-DEMAND-ASSETS.md`。

---
### H327. 上传 239 MB release 资产：`gh release create` 会 `unexpected EOF`，改用 curl + HTTP/1.1

**现象**。用 `gh release create models-v1 ... model.int8.onnx tokens.txt` 一次上传两个资产，
小文件传完之前大文件先报：
```
Post "https://uploads.github.com/repos/.../assets?name=model.int8.onnx": unexpected EOF
```
约 2 分钟后断开；release 本身也没有创建成功（`gh release view` 报 not found），小文件得重传。

**绕法**（已实测成功，2026-12-09）：

1. 先用小文件建 release：`gh release create models-v1 ... tokens.txt` —— 这一步正常；
2. 取数字 ID（GraphQL 的 `id` 不是上传 URL 要的）：
   `gh api repos/cxyxlxdm/reverb/releases/tags/models-v1 --jq '.id'`；
3. 大文件用 curl 直传，**显式 `--http1.1`**：
   ```bash
   TOKEN=$(gh auth token)
   curl --http1.1 --fail-with-body -X POST \
     -H "Authorization: Bearer $TOKEN" \
     -H "Accept: application/vnd.github+json" \
     -H "Content-Type: application/octet-stream" \
     --data-binary @model.int8.onnx \
     "https://uploads.github.com/repos/cxyxlxdm/reverb/releases/<数字ID>/assets?name=model.int8.onnx"
   ```

**为什么**：默认 HTTP/2 的大 body 走当前出网代理会在 framing 层断掉，裸 `curl` 报
`(16) Error in the HTTP2 framing layer`；降到 HTTP/1.1 后 43 s 传完。`gh` 没有关 HTTP/2
的开关，所以这一步只能绕开它。

**验收**：`gh release view ... --json assets` 返回两个资产的 `size` 与 `digest`，与
`ModelCatalog` 里的字节数 / sha256 逐字一致；直链 `curl -L -H 'Range: bytes=1000-'`
返回 `206 Partial Content`，断点续传可用。主镜像 `cxyxl.cn` 侧 `Accept-Ranges: bytes`、
两个 `Content-Length` 也对。
### H328. 逐字稿页的图标看着"溢出到第二行"——其实是页内那一排，顶栏本身已经占满

**症状**。用户反馈 Android 转录页的搜索和分享按钮跑到第二行，要求收进顶栏同一行并折叠。

**根因**。代码里 `TranscriptToolbar` 的常态分支本来就是 `Row(fillMaxWidth, Arrangement.End)`
里两颗图标，Compose 的 `Row` 不会换行，所以不存在真正的折行。用户看到的"第二行"是这排图标
**自己单独占了一行**、浮在播放页顶栏下面；而顶栏右侧已有投播 / 队列 / 倍速 / 睡眠 / 收藏五个
控件，Pixel 3（1080×2160 / 393dp）真机量下来几乎占满 345dp 可用宽度，再直接加两颗 38dp
图标必然挤出屏幕。

**修法**。把搜索、导出搬进顶栏，同时把投播、队列从顶栏移走，收进新加的 `⋮`：
一换一，顶栏宽度不增加。`⋮` 里按顺序是待播 / 投放 / 纯文本 / Markdown，全部复用已有五语
字符串，不新增未翻译的键。搜索展开状态从 `TranscriptPane` 提到 `PlayerScreen`，由顶栏与页内
输入条共用；顶栏那颗图标在展开时变成关闭键。

**验收**。debug 包（独立 applicationId `.debug`，可与正式包共存）装 Pixel 3，用历史里
`xmly_track_1039736346` 那条已缓存逐字稿的稿子进第三页：顶栏从左到右收起 / 搜索 /
1× / 睡眠 / 收藏 / ⋮ 全部同排、无挤压；`⋮` 四项齐全；点搜索后顶栏变关闭键、页内出现输入条并聚焦。
验证完卸载 debug 包，正式包恢复原页面与暂停状态。142 项单测全绿。

**2026-12-10 晚补做端到端**：把 debug 包重新装上，给内置引导音频（id `reverb://guide-intro`，
缓存文件名 `reverb___guide_intro`）注入一份测试稿，逐条验了两颗按钮的实际功能而不是只看位置：
顶栏搜索输入 `REVERBALPHA` → 命中 `1 / 1` 且正文高亮；`⋮` → 纯文本 → 系统分享面板出现
`余音使用引导.txt`；`⋮` → Markdown → 面板出现 `余音使用引导.md`。截图 12–14 号。

**2026-12-11 修正：⋮ 归位到最右端**。首版把 `⋮` 放在搜索与倍速之间，用户一眼指出"三个点
肯定放最右边"。Material 的溢出菜单是顶栏的末尾锚点，夹在中间既反直觉也和其他页不一致。
把它整块移到收藏按钮之后，顺序变成收起 / 搜索 / 1× / 睡眠 / 收藏 / ⋮，控件数不变、宽度不变。
Pixel 3 重装 debug 包复验：六控件同排无挤压，`⋮` 从右端弹出，四项仍是待播 / 投放 /
纯文本 / Markdown。截图 15–16 号。编译 exit 0。

**2026-12-11 完整验收（提交前）**。静态：release 编译门 exit 0、142 项单测全绿、
`build-release.sh` 出包 exit 0，解包审计模型 0 命中 / 下载器在包里 / 30 MB。
真机：Pixel 3 装带修复的 debug 包逐页走查——四个 tab 可达；第一页顶栏是收起 / 投播 /
队列 / 1× / 睡眠 / 收藏；第三页有稿时换成收起 / 搜索 / 1× / 睡眠 / 收藏 / ⋮，
无稿时不出现搜索 / ⋮（显示"生成逐字稿"空状态）；搜索展开顶栏变关闭键、输入框聚焦、
键盘弹出，搜 `lululemon` 显示 `1 / 5` 且正文高亮；⋮ 四项从右端弹出；txt/md 导出
分享面板文件名正确；设置页离线模型 228.5 MB 与清除缓存入口正常。

**同轮发现并修掉的边界**：搜索态早先只在切集时重置。现补 `LaunchedEffect(current?.id,
pagerState.currentPage)`，滑离第三页也收掉搜索与菜单，避免键盘不收、滑回来凭空展开。
真机尝试复现时发现搜索展开时横滑会被输入条 / 正文列表吃掉、页本身翻不动，所以该边界
在 UI 上不可达；修复无害，作为防御保留。

**设备已复原**：测试逐字稿从 debug 包缓存删除，播放暂停，回到发现页。截图 17–22 号。

**教训**。收到"按钮换行了"这类描述时，先确认那一端用的是 `Row` 还是 `FlowRow`，再决定是修
布局还是改信息架构；这一例是后者。另外顶栏加控件前先在真机上量可用宽度，别只看图标数量。
溢出菜单这类有强惯例的控件，位置按规范来，不要按"就近塞进空位"来。
### H329. 「鼓腹而游」从榜单/iTunes 点进去还是"数据源暂不可用"——它是 H318 漏掉的节目

**现象**。用户反馈「鼓腹而游」数据源还是不可用。全仓 `grep 鼓腹` 零命中——它既不在
种子清单的 `XIAOYUZHOU_REPLACEMENTS`，也不在 `MANUAL_PODCASTS`，所以 H318 那套别名
反查对它完全没生效。

**根因**。Apple 中国区 iTunes 里这档节目(id `1525513899`，JustPod 出品)的 `feedUrl`
是 `https://feed.xyzfm.space/vhe8xbavy8f8`——小宇宙 IP ACL 源。本机实测该地址返回
`text/html` 拦截页(不是 RSS)，H318 的"主源被平台限制"判定就会命中；但因为没有别名
映射，`altFeeds(for:)` 查不到任何替代源，直接落 `unavailable`。
另外它不在 Apple 榜单前 40(`gen-seed.py` 的 `FETCH_LIMIT`)，所以连自动 `enrich()` 替换
都不会发生在它身上——两条路都没覆盖到。

**处置**(与 H318 同构，两处都补)：
① `gen-seed.py` 的 `XIAOYUZHOU_REPLACEMENTS` 加 `"鼓腹而游"` → Podwise 转接源，
   覆盖"若它进入榜单被 enrich 时"的替换路径；
② `MANUAL_PODCASTS["cn:1324"]` 加手工条目(id 1525513899)，`feedUrl` 用转接源，
   `aliases` 记下原始 xyzfm 地址——这是覆盖当前场景的关键：sync.sh 会把别名写进
   鸿蒙 `feed_alternates.json`，四端 `SeedCatalog` 也能从 seed 的 aliases 反查。

**选源依据**(2026-12-11 实测，按脚本第七节的验收口径)：
- 原源 `feed.xyzfm.space/vhe8xbavy8f8` → 200 但 `text/html` 拦截页 ✗
- 喜马拉雅专辑 `album/47378023.xml` → 204 空 ✗
- Podwise 转接 `rssgen.podwise.ai/rss/xyz/5f2162169504bbdb772facc3` → 200 XML、
  channel 标题「鼓腹而游」、15 条 item 全带 `media.xyzcdn.net` enclosure、
  首条音频 `Range: bytes=0-100` 返回 **206** ✓
  (注意 id 用**小宇宙 podcast id** `5f2162169504bbdb772facc3`，不是 xyzfm 短 hash，
  也不是 iTunes id；用后两者分别得到 000 与 500。)

**验收**。四端换源映射针对性验证：`feed.xyzfm.space/vhe8xbavy8f8` 在 shared /
Android / macOS / iOS 的 seed aliases 与鸿蒙 `feed_alternates.json` 里全部反查到
Podwise 源(5/5 OK)；`gen-seed.py --selftest` 通过(别名 31→32)；Android 142 项单测全绿。
`sync.sh` 分发后四端副本一致。

**教训**。"某节目数据源不可用"类反馈，先查它在不在 `XIAOYUZHOU_REPLACEMENTS` 和
`MANUAL_PODCASTS`——H318 的机制只对登记过的节目生效，新节目要手工补登记。
另外 Podwise 转接源的 id 是小宇宙 podcast id(24 位 hex)，与 Apple id / xyzfm 短 hash
都不同，选源时要从节目小宇宙页 URL 里取。
### H330. 鼓腹而游不是孤例：榜单未登记的 xyzfm 源是共性缺口

**追问**。用户问"是不是只有鼓腹而游受影响，有没有共性问题"。答案是**不是孤例，但也不是
大面积失效**——种子清单本身干净：145 条，主源 `feed.xyzfm.space` 0 命中，32 条 aliases
兜底。缺口在"榜单里有、清单没登记"的节目：它们的 `feedUrl` 直接继承自 Apple lookup
的小宇宙拦截地址。

**普查口径与读数**。抓 Apple 中国区综合 + 新闻 / 商业 / 科技 / 文化 / 知识多分类榜单
(`limit=40`)，lookup 后去重 200 个节目，筛出主源仍是 xyzfm 且未在种子登记的节目：
**43 个**。把这 43 个短码逐一喂给 H320 的通类换址接口
`https://cgi.getpodcast.xyz/cgi/parse?url=https://feed.xyzfm.space/<short>`：
**40 个返回 `code:0` 并给出 Podwise RSS，3 个失败**。加上鼓腹而游(此前已知接口也失败，
但不在榜单前 40 里)，共 4 个例外短码：

| 节目 | Apple id | xyzfm 短码 | 接口 |
|---|---|---|---|
| 鼓腹而游 | 1525513899 | `vhe8xbavy8f8` | `code:-1 无法解析链接` |
| 科技早8点 | 1872051855 | `3kwtwbl9bjpm` | `code:-1 无法解析链接` |
| NoteBookLM的自我思考 | 1811972474 | `n4axfbahfq84` | `code:-1 无法解析链接` |
| TIANYU2FM — 对谈未知领域 | 1525369049 | `m3rxnd7cqa86` | `code:-1 无法解析链接` |

**关键技巧：从小宇宙 ID 反查可播源**。接口查不到时，不要去搜"某节目 RSS"——直接抓
Apple 节目页 `https://podcasts.apple.com/cn/podcast/id<Apple id>`，页面里嵌着该节目单集
的音频直链 `https://dts-api.xiaoyuzhoufm.com/track/<podcastId>/...`。中间那段 24 位 hex
就是小宇宙 podcast id，而 Podwise 的转接路径用的正是同一组 id：
`https://rssgen.podwise.ai/rss/xyz/<podcastId>`。三个例外的 id 分别反查为
`6974dcfecc1b94e8e864d34c` / `6811f40a6b45dee62db6b477` / `5f22729f9504bbdb77253e46`。

**排除的候选**：科技早8点的喜马拉雅 `album/115845138.xml` 返回 204 空；TIANYU2FM 的
`album/40320716.xml` 虽是 200 XML / 176 条 enclosure，但音频落在 `jt.ximalaya.com`，
带 Range / UA / Referer 一律 403——注意**种子里已有的喜马拉雅源同样 403**，这条不能单独
用来否定喜马拉雅源，但既然有能 206 的 Podwise 源就没有理由改用 403 的那条。NoteBookLM
的 Spotify 页接口也解析失败。

**处置**。三节目同样两处都补：`XIAOYUZHOU_REPLACEMENTS` 加标题映射(覆盖榜单 enrich 路径)，
`MANUAL_PODCASTS["cn:1318"]` 加两条、`["cn:1324"]` 加一条(覆盖搜索/iTunes 点入路径)，
`aliases` 记下原 xyzfm 地址。2026-12-14 实测：三份 RSS 均 200 `application/rss+xml`、
channel 标题与 Apple 一致、各 15 条 item 带 `media.xyzcdn.net` enclosure、首条音频
`Range: bytes=0-1023` 返回 206 `audio/mp4`。

**边界要说清**：这次补的是"接口解析失败的例外"，**不是**给全部 43 个节目做静态登记。
另外 40 个靠 H320 运行时通类换址就能救活，不需要进包；接口本身挂掉的风险由
`docs/ON-DEVICE-TRANSLATION.md` 之外的换源链路现状决定，不在这轮改动内。

### H331. 鸿蒙商店档的目录测试前提错误

**现象**：构建成功，测试报告中「关闭再开启后旧目录代次不得复活」失败。

**根因**：用例假定运行时开关可以开启目录。商店档的 `Features.CATALOG=false` 使目录始终关闭。

**修法**：商店档验证偏好开关来回切换后仍拿不到目录令牌，完整档保留原来的新旧代次断言。未更改产品逻辑。

**教训**：按实际构建档位设置断言，并核对 test_result.txt 的失败和错误数。

### H332. 音乐页返回箭头偏移，在线弹窗重复导航与播放控件

**现象**　Android 音乐页的返回箭头比其他音阁二级页靠右。空曲库同时出现导入、在线入口和风格列表。打开在线音乐又出现一套导航、搜索按钮和播放控件，难以判断当前来源与返回位置。

**根因**　音乐页把正文边距施加到了公共顶栏。在线弹窗自行维护浏览和播放两套视图，来源切换按钮显示另一家的名称，两个来源共用查询状态。全屏播放器还会让 Android 主页面离开组合树，单靠页面内的 remember 无法保留结果。

**修法**　Android 的 `MusicLibrary.kt` 把边距移入正文，`OnlineMusicPanel.kt` 与 Apple 的 `MusicLibraryView.swift`、`OnlineMusicView.swift` 将本地、在线放在同一页的不同页签。来源菜单显示当前选择，每个来源独立保留查询和结果。搜索框内提交，清空回到风格选择。Android 用导航栈中的 ViewModel 暂存列表，离开音乐时清空。鸿蒙 `MusicLibrary.ets` 沿用音阁顶栏和离线入口。

**教训**　统一顶栏要对照实际触控位置。验收搜索时还要滚动结果、打开完整播放器再返回、往返切换来源。Pixel 3 实测从网易云 Jazz 列表第 6 行进入本地静音样本的播放页，返回、切到 Audius 搜索 Piano 再切回，仍停在 Jazz 第 6 行。

### H333. 音乐播放条打开播客待播，登录提示不更新

**现象**　播放音乐时，迷你播放条的队列按钮仍指向播客待播。网易云分类下方无论是否登录都显示同一段说明。

**根因**　迷你条默认绑定播客待播，音乐连播使用另一份上下文队列。账号按钮观察了登录状态，分类下的说明使用固定文案。

**修法**　播放音乐时将播放条与完整播放页的列表入口指向音乐队列，其他内容保持原行为。Android 的 OnlineMusicPanel 和 Apple 的 MusicAccountHint 直接观察已有登录态。音乐收藏和历史单独保存，使用播放器实际起播事件，避免将点选失败的歌曲记进历史。

**教训**　验证入口时要检查列表的具体内容。Pixel 3 用独立调试包播放本地静音样本，验证播放列表切歌、重启恢复历史及清空后保留收藏。分别在已登录实例和未登录测试包核对提示，无需退出用户账号。

### H334. 音乐切页卡顿，鸿蒙点风格后回到分类或收藏不刷新

**现象**　Android 点击首尾页会经过中间页，相邻切换时也有慢帧。鸿蒙接入 Audius 时，第一次点风格后请求完成，页面却仍显示分类。点爱心后收藏页有时保持空白，重进才出现。

**根因**　Android 在页面外层读取当前索引，翻页时重建页头和部分内容。Apple 在界面线程扫描文件，渲染时反复从文件名创建曲目。鸿蒙输入框会把程序写入的风格再次上报为编辑操作，旧逻辑因此把刚发出的请求作废。预加载的列表构建器按值接收筛选结果，观察不到后续收藏变化。

**修法**　Android 缓存相邻内容，页头单独观察当前页。首尾页直达，相邻点击过渡缩至 160 毫秒。Apple 后台扫描并保留曲目数组。鸿蒙异步列目录、索引文件名，在列表内读取可观察状态，输入框只在文字实际改变时取消旧搜索。

**教训**　切页性能应同时检查帧耗时和切页后内容。Pixel 3 独立调试包空库，前两个页签往返 4 次，每次点击间隔约 650 毫秒。用 `dumpsys gfxinfo` 清零后分轮读取，优化前 136 帧中 16 帧卡顿，P95 为 44 毫秒。交换页序并优化后，两轮分别为 351 帧和 350 帧，均有 4 帧卡顿，P95 均为 9 毫秒。页序和动画时长都发生变化，数据只代表这一场景。

鸿蒙真机在常规签名调试包检查默认关闭、开启后首次点 Jazz 和华语、横滑、收藏即刻刷新、关闭后隐藏及重新开启后恢复。播放器另用临时调试副本将地址指向本机静音样本服务，独立保存测试记录。返回桌面后第一段自然结束，自动切到第二段，系统媒体会话更新，两段均回报 16039 毫秒完成。恢复常规包后复查 Jazz 搜索。真实 Audius 音频、锁屏按键及弱网下的连续播放仍待验收。

### H335. 横滑音乐页时下划线滞后，输入歌单名时键盘遮挡完成按钮

**现象**　横滑时音乐页已经移动，标题下划线仍在原位。鸿蒙半屏歌单弹窗输入名称时，软键盘盖住底部的「完成」。

**根因**　原来每个标题各画一条线，按整数页码切换显隐，缺少滑动中间值。鸿蒙弹窗默认避让模式只保证输入框可见。

**修法**　测量标题中心后，只画一条线并按实际页面位置插值。Android 在绘制时读取 Pager 的当前页和偏移，鸿蒙通过 Swiper.onContentDidScroll 获取相对位置，Apple 通过滚动内容的几何位置驱动下划线。鸿蒙输入框获得焦点时展开弹窗，使用 RESIZE_ONLY 给键盘留出高度。

**教训**　检查中途截图和松手后的落点，覆盖两页、三页及不等宽标题。Android、鸿蒙真机和 iOS 模拟器使用独立测试曲库验证多选、关闭不保存、新建并一次保存、重新打开核对勾选及数量。鸿蒙输入重名歌单需显示已有歌单提示，键盘展开时仍可点「完成」。macOS 另用独立曲库和两段静音样本验证多选、取消、重名提示、新建与已有歌单一起保存、重启后勾选及数量、取消移除和收藏保留。

**macOS 补验**　在 macOS 27.0.1，系统把键盘焦点放在「在线」时，切页后仍可能有蓝框。三个页签复用 `noFocusRing()`（macOS 14 起生效），保留按钮和选中语义。横滚时 `.hidden` 仍可显示滚动条，部分滚动序列会停在两页之间，或让 `scrollPosition` 保留上一个标题。分页容器仅对横轴使用 `.never`，实际位移停止 160 ms 后按最近整页校准标题、菜单和内容。验收时用系统滚动事件检查中途帧、短滑回弹和双向切换，逐一核对下划线、标题颜色与来源菜单。

### H336. 鸿蒙发布检查在同一个 HAP 上间歇性漏报 ModelStore

**现场**　鸿蒙 release 编译和签名成功，打包脚本报找不到下载器。固定这一份 HAP，直接读取 ets/modules.abc 有 5 处 ModelStore 字节串。把所有条目送给系统 grep，在 C.UTF-8 下重复 20 次，其中 11 次报 0。指定 LC_ALL=C 后对照 20 次全部命中。

**根因**　旧脚本用当前区域设置处理二进制管道，结果随读取分块变化。把所有资源混在一起查还可能让资源里的同名文本冒充代码。

**解法**　harmony/build-release.sh 单独解出非空的 ets/modules.abc，按字节匹配固定标记。调试 HAP 和发布 APP 都可能不含 debugKey。发布签名在外层 APP，另用 SDK 的 verify-app 验签，逐字节比对包内 profile 与发布配置。提取失败、读取错误和缺少标记分别报错。

**复验**　运行 `python3 harmony/tools/test-release-markers.py`。含非 UTF-8 字节的正常样本应通过。仅资源含标记、缺代码、空代码、调试签名均应失败。再对实际签名包执行发布检查。代码标记只能证明产物含该标记，首次下载仍需在设备上验收。

### H337. 镜像发布中 releases.json 短暂返回 404

**现场**　1.2.0 镜像同步时，公网轮询曾收到一次 404。稍后同一路径能正常读取，六个下载文件与发布包一致。

**根因**　镜像任务按下载根目录所有条目清理历史版本，旧 manifest.json 与 releases.json 也被删除，随后才逐份上传新清单。上传中断会延长不可用时间。

**修复**　同一时刻只执行一个镜像任务。先上传两份清单，在目标目录内分别暂存并校验 SHA-256，全部通过再逐文件原子替换。最后仅回收超出保留范围的三段或四段数字版本目录。两个文件分别切换，切换之间可能短暂显示不同版本，旧版本资源在两份清单替换完成前保留。

**复验**　运行 `python3 tools/test-mirror-publish.py`，在临时目录验证成功切换、第二份清单损坏和无可用版本，核对普通文件、非版本目录、链接都保留。下次正式同步时连续读取两份清单并复核下载摘要。

### H338. 冷启动音乐页标题正确但内容停在在线

以我的音乐作为入口时，iPhone 模拟器首次布局的 scrollPosition 已有值，实际内容仍在第 0 页。让 ScrollViewReader 在视图就绪后无动画定位一次，后续仍按实际滚动更新下划线。用隔离布局重启，核对高亮、来源菜单、下划线和收藏列表。Mac 同样用原生窗口检查首页和切换场景后的列表。

### H339. 让 iOS 临时入口就地展开播放器

- **现场**　临时打开音乐后，播放器要等关页才出现。
- **根因**　根视图已有临时面板时仍由它呈现全屏播放器。
- **解法**　把播放器绑定传入页面，临时面板独立呈现并接收卡片跳转。
- **规律**　用未固定音乐的双入口布局验证展开后收起仍回原页。

### H340. 在 Android 页面重建后恢复导航草稿与撤销历史

- **现场**　系统重建页面，刚排好的导航丢了。
- **根因**　草稿、基准版本和历史只存在当前组合。
- **解法**　用可恢复状态保存入口标识、原布局和最近三十步历史，版本冲突时禁用保存并提供重载。
- **规律**　重建后既检查新增入口也要再撤销一次。

### H341. 在 macOS 主窗口内展开播放器并适配小窗口

- **现场**　展开播放器，主窗口向上跳了 116 点。
- **根因**　系统为高于可用区域的播放面板挪动主窗口。
- **解法**　播放条与卡片共同使用窗口内浮层，矮窗口缩小封面和留白，长内容可滚动。
- **规律**　贴底验证主窗口原点与尺寸，同时检查控件可见性。

### H342. 让 macOS 印谱与导出预览在设置窗口内逐层打开

- **现场**　打开印谱、导出预览，设置窗连跳两次。
- **根因**　两张固定高度的附属面板叠加时会挪动宿主窗口。
- **解法**　复用设置导航，导出页独立生成月历并约束在可用空间，保留选月与原生返回。
- **规律**　验证连续进三层的原点、尺寸和异步渲染完成后的布局。

### H343. 为 iOS 空白追更提供直达发现的操作

- **现场**　追更空白页指向一个看不见的「发现」。
- **根因**　空态假定底栏总有发现，仍展示空列表的工具。
- **解法**　按当前布局切换或临时打开发现，无订阅时收起无效操作。
- **规律**　用只保留追更和音阁的配置验证打开与返回。

### H344. 苹果双端打开播放列表时定位当前曲目

- **现场**　听到第 77 首，播放列表还从第 1 首打开。
- **根因**　播放队列复用普通曲目目录，始终从顶部开始。
- **解法**　为队列单独记录首次定位和当前行可见性，浏览到远处时提供定位按钮。
- **规律**　用九十首队列第七十七首检查两端首屏，切歌后不主动抢滚动。

### H345. 在 macOS 首屏展示完整海报和二维码并支持点击放大

- **现场**　分享前看不全二维码与海报底边。
- **根因**　预览按宽度撑开且加载前后窗口尺寸不同。
- **解法**　限制面板高度，加载时预留相同尺寸，默认等比适配，点击可滚动查看大图。
- **规律**　小窗检查预览四边与保存按钮，独立核对导出渲染尺寸。

### H346. 提高 iOS 音乐搜索提示在浅色与深色下的对比度

- **现场**　搜索提示太淡，粘贴链接的能力容易被忽略。
- **根因**　空搜索框沿用较淡的系统占位色，粘贴链接能力难以发现。
- **解法**　提示字用跟随界面变化的主文字颜色并调整透明度，保留独立搜索标签和回车提交。
- **规律**　浅色和深色分别取样，确认可读性同时检查空框与实际输入的区分。

### H347. 让 Android 与 iOS 固定入口双击时只滚动当前列表

- **现场**　把音乐固定到底栏，双击却不能像追更一样回顶。
- **根因**　回顶信号只覆盖传统首页或指向子页不存在的锚点。
- **解法**　Android 给当前模块分发无重放事件，iOS 分入口计数，横向分页只让可见纵向列表响应。
- **规律**　固定音乐后滚到列表中段，双击恢复第一项且保持本地标签。

### H348. 让鸿蒙音乐首页、榜单、歌单和歌词跟随应用字号

- **现场**　应用内调大字号，音乐内容没跟上。
- **根因**　各入口没有传入字号系数且正文和操作使用固定大小。
- **解法**　从音阁、独立榜单、固定歌单及播放器传入应用字号，允许标题和列表操作增高。
- **规律**　逐个检查独立入口与编辑面板，图标和触点尺寸不随文字缩小。

### H349. 为 Android 当前歌曲补充可操作的读屏播放状态

- **现场**　读屏用户难以确认哪一首正在播。
- **根因**　仅给当前行绘制图标，选中语义还可能抑制再次点击。
- **解法**　在可点击的曲目按钮上标注正在播放或已暂停，收藏和更多保留独立节点。
- **规律**　同时检查合并语义树里的状态描述和点击动作。

### H350. 统一鸿蒙关闭、下滑与系统返回的导航替换层级

- **现场**　替换导航入口时，关闭和下滑指向不同层级。
- **根因**　面板关闭回调绕过候选状态直接判断丢弃。
- **解法**　所有关闭请求先退出替换选择，编辑首页再检查草稿，增加返回分支测试。
- **规律**　满五项时覆盖未修改、改动和撤销回初始值。

### H351. 让 Android 导航编辑器按实测文字宽度排版

- **现场**　大字号遇到长文案，启动页名称被保存按钮挤掉。
- **根因**　固定双列和同排按钮无法容纳放大后的长标签。
- **解法**　按最长标签选择等宽一列或两列，底部操作自然换行。
- **规律**　在同一小屏上对照中文、法语与西班牙语的启动页和保存位置。

### H352. 让 macOS 播放器唱片与操作控件跟随应用主题

- **现场**　青瓷主题的播放器里，唱片中心是系统蓝。
- **根因**　缺封面唱片使用系统默认强调色，播放键读取应用主题。
- **解法**　显式传入主题色并稍微减淡唱片中心，统一浮层强调色。
- **规律**　同一首无封面曲目在青瓷与绯红之间切换，检查播放键和唱片一起变色。

### H353. 统一四端快捷打开并把全局重置移到导航编辑器

- **现场**　「全部入口」里还放了重置布局。
- **根因**　临时页面选择与全局重置混放，跨端名称不一致。
- **解法**　快捷打开只展示目的地，重置位于编辑页底部，确认时列明三个场景并校验版本。
- **规律**　核对各语言提示，检查取消后草稿保留且未触发重置。

### H354. 鸿蒙播放器、滚动条与临时入口

- **现象**　迷你条误触关闭，更多圆点折行，分享和时间筛选面板关闭键重叠，音乐页出现滚动条，音阁双击不回顶，临时音乐首页没有播放条。
- **根因**　文字代替图标，系统弹层和内容各画关闭操作，部分滚动容器使用默认样式。音阁菜单未注册滚动控制器，临时路由只挂了页面内容。
- **修法**　长按标题或从更多关闭，六秒内可撤销，新的起播优先。竖向圆点独立绘制，关闭重复按钮与滚动指示，补齐菜单回顶及临时页播放器。
- **规律**　用特大字号和有在播单集的状态，从固定入口、临时入口和音阁逐个进入，确认末行可见、控件可点，返回后进度不变。

### H355. 鸿蒙音阁区分收听时长与听觉足迹

- **现象**　两个统计入口外观相似，空足迹显示裸数字，菜单缺少数量和跳转提示。
- **根因**　两个入口使用同一颜色和固定双列结构，菜单只绘制图标与名称。
- **修法**　按 Android 的画布路径绘制水纹和远山，按字号及可用宽度折列。数量从已有下载、手动待播与批注列表读取。
- **规律**　同时验证未收听、有记录、无印记、多位数和窄屏下两张卡的点击区域。

### H356. 鸿蒙设置入口、搜索与快捷面板

- **现象**　首页一次性列出所有设置，功能开关藏在弹窗，快捷打开挤成一列。登录指引仍指向旧入口。
- **根因**　鸿蒙沿用早期平铺页面，多个开关和导航场景各自管理，介绍文字没有跟随入口变动。
- **修法**　设置按收听、偏好、数据和支持分组。搜索和首页进入同一套子页，匹配时检查商店版可用项。关闭模块前先计算场景影响，确认后才提交。快捷面板按两列显示，收起后再跳转。同步五种语言的指引。
- **规律**　同时核对首页、搜索、快捷面板和帮助文字。检查取消停用、剩单入口回退、固定歌单和隐藏的电台项目。真机另验系统返回、字号及搜索键盘。

### H357. 关闭与撤销期间切歌的队列位置

- **现象**　切歌解析尚未结束就关闭时，恢复的游标可能与实际音频不一致，随机顺序也可能改变。
- **根因**　请求换歌与实际切换音源有时间差。队列游标先更新，原播放项仍在响。指定起点也可能留到下一次请求。
- **修法**　按当前播放项复制队列与随机顺序，找不到时仅保留当前项。指定起点只归属原单集，恢复前复查模块权限和播放代次。
- **规律**　同时测试解析中关闭、切走后撤销、随机队列和单项回退。原队列后续变化不能污染快照。

### H358. 页头字号和从服务卡片关闭播放的返回路径

- **现象**　部分鸿蒙主标题偏小，统计卡可能保留旧值。从服务卡片进入再关闭播放会直接退出，无法点击撤销。
- **根因**　页面单独覆盖了标题字号，统计卡传递一次性字符串。明确停止播放和普通返回共用了退出路径。
- **修法**　主标题共用 24 的字号，卡片在绘制时读取数值，菜单随当前语言刷新。明确关闭播放器时退到应用内显示撤销。
- **规律**　分别验证普通进入与服务卡片进入，并区分返回和关闭播放器。切换语言、累计收听或新增印记后检查数值和读屏描述。

### H359. 快捷入口的图标、返回键与停用确认

- **现象**　真机上音阁、音乐和待播的图标相同或近似。快捷打开下载后只有齿轮。停用模块时场景数 0 单独折行。
- **根因**　不同模块共用同一音符列表图标，临时页沿用固定页顶栏。确认框把数字拼到长句末尾。
- **修法**　统一使用耳机、圆形音符、待播列表三个图标。按入口来源决定显示齿轮还是返回。受影响场景数量为正时单列一行，同时统一关闭播放器文案。
- **规律**　用相同的通勤场景检查底栏、快捷打开和导航编辑器，再从临时页面进播放页和返回。检查无关联场景时取消停用仍保留原选项。

### H360. 暂停状态撤销后进度先归零

- **现象**　真机关闭节目再撤销，加载期间先显示 00:00。暂停状态的进度线有时需要重新进入才更新。
- **根因**　播放器在准备新音源时归零，时间和时长异步返回。界面只在播放状态改变时补采进度。
- **修法**　加载时按原有续播规则预览目标位置和节目元数据时长，音源准备完成后展示实际进度。时长和待跳转位置变化时补采，计时和历史继续使用播放时钟。
- **规律**　测试暂停与播放两种状态，在加载中打开详情并等待就绪，核对时间和迷你条。真机暂停在 11:28 时撤销，加载中和就绪后均显示 11:28。

### H361. 鸿蒙时间筛选的控件颜色

- **现象**　真机上加减按钮、滑杆仍为系统蓝色，与主题和播放页不一致。
- **根因**　弹层仅覆盖面板底色和清除按钮，未配置内部控件的状态色。
- **修法**　按钮和滑杆、离线开关使用当前主题，补充分钟单位和 44vp 加减热区。
- **规律**　真机验证 18 → 19 → 18 分钟及关闭面板，检查选中、未选中和明暗主题的对比度。

### H362. macOS 打开 DMG 后未替换应用，手动检查仍显示已是最新

- **现象**　运行版本为 1.2.0，官网清单提供 1.2.3。设置页反复检查都显示已是最新，日志中有 `update already installed tag=1.2.3 local=1.2.0`。
- **根因**　旧版在请求 Finder 打开 DMG 之前写入 `update_installed_tag`。打开失败或用户未拖动替换应用时，下次检查仍把这个标记当作安装成功的依据。
- **修法**　`SelfUpdate` 忽略旧标记。手动检查比较运行中应用的版本名和远端标签。只有系统接受打开请求后才写入 `update_opened_tag` 并退出。这个标签与「以后再说」都只让启动检查跳过对应版本，避免反复打开同一个包。打开失败时应用保持运行，设置页提示重试。
- **教训与可复用的规律**　安装包已下载、系统接受打开请求、应用完成替换是三个不同的状态。验收时保留旧应用，分别带着和去掉旧标记检查同一份清单。再验证打开失败、同一标签手动重试、四段标签与下一版自动提示，见 `SelfUpdateDecisionTests`。四段标签无法单凭版本名确认同版本换包，手动检查仍会提供对应包。

### H363. Mac 的 App 列表出现多个带禁止标志的 Reverb

- **现象**　搜索 Reverb 同时列出正式安装版、重复的 Mac 构建副本，以及无法启动的 `reverb-unsigned`、`harmony-release-signed` 等图标。
- **根因**　鸿蒙的签名包、iOS 的真机应用和 Mac 程序都以 `.app` 结尾。构建输出和备份一直留在磁盘上，取消注册后系统仍可能重新登记。单独检查 Spotlight 文件搜索会漏掉启动服务登记的条目。
- **修法**　Mac 上的鸿蒙脚本先校验签名、描述文件和包内容，再将签名包与未签名包分别装进 ZIP，回读比对后更新 dist。退出时清理 hvigor 中间包。装机和发布按需解包，具体命令见 README。Mac 直接在临时目录组装 DMG。iOS 默认编译验收与 IPA 解包验收使用临时目录，保留签名归档、IPA 和显式指定的编译输出。
- **教训与可复用的规律**　把临时文件的清理放在退出路径上。重跑全量、快速和失败构建，核对旧发布物的摘要，检查输出目录与系统启动注册。用 `python3 harmony/tools/test-release-package.py` 回归装机参数、解包失败与兼容模式。历史备份也要包进 ZIP，上传时取出原始签名文件。

### H364. Android 切换一级页时标题大小和左边距变化

- **现象**　通勤布局里追更最大，音乐次之，发现和音阁最小。发现的标题与金线还向左错开了 4dp。部分音阁入口固定到底栏后，仍沿用二级页的标题。
- **根因**　共用的 ScreenHeader 允许每页覆盖字号和边距。追更用默认的 28sp，音乐传 26sp，发现和音阁传 24sp。部分独立顶栏还自行设置了上下和左右间距。固定模块曾把设置回调当作返回回调传入，导致页面无法直接判断层级。
- **修法**　一级标题只取主题的 headlineSmall，统一字重、行高和金线。模块根页不传返回回调，音阁子页传真实的返回操作。收听时长、听觉足迹和队列共用 TopBar，搜索页与二级页共用 BackBarRow。无昵称的音乐账号使用图标按钮，避免纯图标仍留出文字按钮的宽度。
- **教训**　单独看每页都很难发现跳动。运行简体中文 Debug 版，切至默认通勤布局，在一级页执行 `python3 android/tools/check-tab-headers.py`。脚本依次点击四个底部入口，比对两个全宽汉字的屏幕边界。标准和特大字号各跑一遍，另在睡前布局检查设置键与标题下方金线的对齐。

### H365. iOS 音乐标题偏小、macOS 音阁窗口标题横移

- **现象**　iOS 通勤布局中的音乐使用居中小标题，设置按钮跟着换边。直播电台依赖系统默认显示模式。Mac 切到音阁时，窗口标题向右移动。固定歌单还会在窗口标题下重复显示名称。
- **根因**　iOS 的音阁子页固定为标签后仍强制使用 inline。Mac 把侧栏开关插进了标题左侧的导航区域。共享歌单视图自行绘制了一行名称。
- **修法**　iOS 在标签根部统一指定 inlineLarge，音阁推入的子页与临时弹出的页面使用 inline。固定歌单由系统显示名称，固定操作移入工具栏。Mac 把侧栏开关放进右侧操作区，并限制隐藏页面贡献的工具栏按钮。
- **教训**　先用通勤布局比较四页的标题位置，再测自定义布局里的歌单、下载和直播电台。Mac 检查窗口标题与中间分段选择器两个位置，iOS 另测放大字体。

### H366. 鸿蒙固定音乐等模块仍显示二级标题，其他首页保留空副标题

- **现象**　通勤布局的音乐页多了一颗设置键，缺少金线，标题较小且偏右。发现、追更、音阁标题下各有一行空白。部分子页分享、清空按钮与返回键的中心不在同一条线上。
- **根因**　TopBar 在固定模块中只替换返回图标，未改变二级栏的文字样式和位置。ScreenHeader 在没有副标题时仍渲染不换行空格。部分操作放在整条顶栏外面，未共享顶栏内边距。
- **修法**　固定模块通过同一套 ScreenHeader 显示一级标题，底栏移除音阁后才补设置入口。去除空行，金线随标题起点移动。搜索栏和返回栏共用高度及边距，分享和清空进入栏内操作区。
- **教训**　真机比较一级页文字框的左、上、下边界。右侧有按钮时标题控件会变窄，应另查金线和操作图标位置。从音阁进入子页再返回，确认二级标题与返回路径保持不变。

### H367. 桌面预览自动化能取回音频，播放时间却不动

- **现象**　Windows WebView2 已收到 WAV 的 206 响应，Linux WebKitGTK 也能恢复历史，但自动测试报播放或续播超时。
- **根因**　脚本触发的 click 缺少用户手势。捕获 play() 的拒绝原因才发现两个引擎的媒体策略都可能拒绝播放。
- **修法**　测试将焦点放到真实播放键，宿主用系统 Enter 激活，保留正式媒体策略。测试服务器实现字节范围请求，二次启动仍从磁盘恢复进度。
- **教训**　分开检查响应、媒体时间推进和实际出声。无声 WAV 能验证前两项，不能代替声卡和耳机验收。

### H368. Windows 小屏幕首次启动时任务栏遮挡播放进度

- **现象**　Windows Server 的 1024 × 768 桌面上，窗口测试通过，截图却看不到完整的播放条。
- **根因**　预设客户区高度没有扣除标题栏、窗口边框和系统任务栏。
- **修法**　首次显示时按所在显示器的 WorkingArea 限制整个窗口的边界，再居中。
- **教训**　播放断言之外检查完整桌面截图，避免只截 WebView 漏掉外层窗口遮挡。

### H369. Windows 11 ARM 测试窗口收不到回车

- **现象**　RSS 已加载，标题停在 TEST-ENTER，播放器没有请求音频。
- **根因**　桌面截图里开始菜单处于前台，页面元素的焦点没有带来系统键盘焦点。
- **修法**　仅在 GitHub 测试机上定位测试进程自己的标题栏，检查窗口所属进程与前台句柄再发按键。
- **教训**　保留初始失败时的整屏截图，区分宿主窗口焦点和页面焦点。

### H370. Windows 和 Linux 预览版无法读取较大的日更播客源

- **现象**　2027-01-01 实测《声动早咖啡》返回 HTTP 200，RSS 有 10,923,174 字节，按 8 MiB 限制取回时被截断。
- **根因**　原先只用短样例验收，没有覆盖日更节目多年积累的单集说明。
- **修法**　两端响应上限调至 16 MiB，解码优先使用 Uint8Array.fromBase64，保留逐字节回退。测试生成 11 MiB 的 RSS，检查取回、跨进程传递、解析和过滤。
- **教训**　区分网络响应、完整解析和最终展示条数。即使只展示 200 集也需要读完整个 XML。

**H369 复测补记**　另一台 Windows 11 ARM 测试机的系统隐私选择页遮住整个桌面。保持系统选择不变，外部调试端口连接被拒后，改用独立测试配置下的进程内 WebView2 接口激活焦点按钮、截取页面。Windows x64 和 Linux 仍通过桌面按键验收。

### H371. 桌面预览备份的电台与印记无法和 Mac 互通

- **现象**　Windows 与 Linux 使用同一份代码自验备份能通过，但电台字段会使 Mac 解码失败，印记在 Mac 上不可见。
- **根因**　Swift 的 StationList 以单值数组编码，预览版误用了结构体属性名作外层键。Mac 以单集 GUID 和单字印记建立联系，预览版只写了自己的时间点和标签。
- **修法**　备份按数组写电台，读取也接受早期嵌套格式。保留 RSS GUID，输出 Mac 可读的印记和桌面时间点。找不到音频的印记保留只读。用 Models.swift 和 Station.swift 解码样例再编码，回读验证电台、印记、历史和批注。
- **教训**　跨端测试应至少经过一次另一端的实际编解码器。只测同实现往返，读写两边的同一错误会互相掩盖。

### H372. 桌面预览每日检查更新在离线时可能每分钟重试

- **现象**　复查定时任务时发现，一旦 GitHub 暂时不可用，开启每日检查的设备会在下一次分钟定时器触发时重复请求。
- **根因**　只在成功解析发布列表后记录检查时间，失败后到期条件依然成立。
- **修法**　请求前记录尝试时间，手动检查绕过每日限制。模拟断网，首次失败后连续触发 50 次定时器均未新增请求，手动重试及次日检查各发出一次。
- **教训**　检查失败和无新版都应覆盖定时器的下一轮。验收时直接数请求。

### H373. 桌面预览升版后 Windows 还原依赖和编译先后失败

- **现象**　Windows x64 和 ARM64 先报 NU1102，修复后又报 CS0246。Ubuntu 构建正常。
- **根因**　批量替换版本时，WebView2 的 `1.0.4022.49` 也被改成了不存在的 `1.0.5022.49`。新建应用内网页时误用了 `WebView2CreationProperties` 类型。
- **修法**　保留应用版本 `0.5.0-preview`，恢复原依赖，沿用主窗口的 `CoreWebView2CreationProperties`。两种 Windows 架构重新还原、编译，通过窗口与临时会话测试。
- **教训**　升版时只改项目的 Version 元素，单独检查依赖差异。还原通过后继续跑完整编译和窗口测试。

### H374. 云桌面解码成功仍可能没有音频输出

- **现象**　Windows x64 和 ARM64 打开随包引导音频均报 `SourceNotSupported-C00D36FA`。Ubuntu ARM64 进入播放态后首次采样位置仍为零。
- **根因**　Windows 两台云机枚举到的输出设备数均为零。[Windows SDK](https://github.com/microsoft/win32metadata/blob/main/generation/WinSDK/RecompiledIdlHeaders/um/Mferror.h) 将该错误定义为 `MF_E_CANNOT_CREATE_SINK`。Linux 播放状态和时钟开始推进存在时间差。
- **修法**　Windows 额外使用系统 Media Foundation 解码同一份 M4A，断言输出包含实际 PCM 数据。仅在无输出设备并遇到指定错误码时单独记录输出限制。有音频端点的测试轮询真实位置，再暂停、跳转并检查结束事件。
- **教训**　云桌面的音频解码、进度推进和扬声器出声需要分开记录。系统报告进入播放态后还要观察时间变化。

### H375. 用真实媒体时钟验证歌词和连播

- **现象**　无输出设备的 Windows 云机能将引导音频解码成 PCM，直接在新测试窗口里静音打开 M4A 时，两种架构均等不到第二句高亮。Mac 离线预览使用 Chrome 虚拟时间快进也可能在解码完成前超时。
- **复测**　在临时解包目录保存系统解码的 WAV，先触发测试窗口按钮，再由静音媒体元素播放。用真实播放位置检查暂停、点句跳转、下一句高亮，跳至尾段后等自然结束并检查下一段。Mac 预览改用实际经过时间，Linux 直接检查 GStreamer 时钟。
- **范围**　测试从同一份引导音频读取两次，歌词和授权结果由测试注入。无声卡分支只覆盖系统解码和界面行为，不能据此判断 Windows 原生音频输出、平台账号权限或线上歌词是否可用。测试脚本和解码后的 WAV 均不入包。

### H376. 手机确认后网易云仍未登录，B 站投稿返回 412

- **网易云**　Ubuntu ARM64 实测扫码状态从 801 到 802 后返回 8821，未获得会话或账号信息。申请二维码和轮询共用该次登录的临时标识。收到 8821 后停止轮询，显示官网验证入口。用户在官网完成登录并主动选择保存后，宿主先验证账号，再写入系统凭据库。
- **真实账号复测**　Ubuntu 本机虚拟机中，网易云官网验证和哔哩哔哩直接扫码均通过。进程退出后用独立进程从临时 GNOME 钥匙串读取会话、复查账号，再启动客户端检查登录记录。检查结束清除凭据。播放测试使用随包引导语音和样例时间轴，范围同 H375。不要把登录二维码、个人信息或凭据写入日志或 CI。
- **投稿**　同一公开投稿查询在 Mac 上曾返回 30 项，在 Ubuntu 仍可复现连续 412，翻页也观察到平台返回 -352。只在仍停留于该页时有限重试，尊重 Retry-After 和平台的明确拒绝。成功页短时缓存。不能把登录成功或模拟测试通过当作线上投稿恢复。

### H377. 切歌后音频继续但歌词浮层消失

- **现象**　播放器改为窗口内浮层后，两种架构的 Ubuntu 与 Windows 均能自然进入第二段，但检查第二句高亮超时，此时媒体时钟已超过 11 秒。
- **根因**　切换音频与用户结束播放共用清理函数。旧音频释放时关闭了浮层，下一段仍有声音时钟，界面已经退回列表。只检查曲目标识和歌词页签变量会漏报。
- **修法**　切歌只释放媒体，保留浮层并按新条目重建时间轴。测试先检查浮层尺寸、关闭后原页面仍在，再等待自然连播，确认第二段歌词页可见且对应行随真实媒体时钟高亮。

### H378. 桌面设置窗打不开、播放器入场尺寸漂移

- **现象**　Windows 两种架构首次打开设置时都报 `TEST-FAIL preferences singleton`。GTK 能打开，但账号入口可能触发错误的回调。新增入场动画后，两个 Ubuntu 和 Windows ARM64 还报过 `TEST-FAIL continuous player-overlay`。
- **原因**　哔哩哔哩账号入口和功能开关共用键。按键索引时开关覆盖了入口，WinForms 按开关读取按钮缺少的布尔值。播放器首帧缩放也把测得的宽度从 440 缩小了。
- **处理**　动作键单独加前缀，检查全表唯一，再在隔离资料中打开两次，操作系统控件并重开核对。播放器只做透明度与纵向位移，保留首帧 440 的断言。无标准区域标识的 Linux 会话回退到语言默认目录。系统主题监听放在界面初始化中，让 Swift 与 Node 回环测试能独立加载设置逻辑。
