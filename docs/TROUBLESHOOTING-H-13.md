# 余音 · Reverb 踩坑记录 HH254–HH279(第 13 块)

> 2026-12-14 自 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) 拆出(文档写作规矩 2:单文件 ≤100 KB),
> 原文照抄、未改一字。索引与其余块见 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md)。
> 原节名「鸿蒙(HarmonyOS NEXT / ArkTS)」是历史遗留(H 号起于鸿蒙侧),条目实际跨端。

### H254. 同一个播放条在频道 / 队列页比 tab 页矮一档 —— "两态各抬一点"不会消掉页面之间的高度差

**现象**(2026-11-09,Android 真机复看)。按"底部 tab 和播放条都太矮"把栏 52→56、
播放条两态各 +4(展开 48 / 收束 56)之后,用户紧接着报「频道页的播放条还是矮,需要每个页面的播放条保持一致」。
装机量(Pixel 3 / 440dpi,density 2.75):
tab 页滚动收束后胶囊 **154px = 56dp**、未滚动展开态 **132px = 48dp**;
频道详情页与待播队列页恒 **132px = 48dp**,和 tab 页收束态差 22px(8dp)。

**根因**。[`MiniPlayer`] 有两个几何常量:展开 [MINI_H]、收束 [MINI_H_COLLAPSED](= 栏高)。
频道详情 / 待播队列这两页没有玻璃栏可落,`collapseIntoBar` 与 `collapsed` 都留默认 ⇒ **永远只渲染展开态**;
tab 页一旦滚动就切到收束态。于是"同一个组件"在两类页面上一高一矮。上一轮的动作是"两态各 +4dp" ——
**差值原样保留,只是两边都长高了**,所以用户看到的仍然是矮的那一档。这一维(页面 × 状态)当时没被算进来。

**修法**。取消"展开比收束矮"这一档:`MINI_H = GLASS_BAR_H`(56),`MINI_H_COLLAPSED` 单留(语义是
"收束必须与栏等高")。封面两态同为 40dp(56 − 上下各 8),于是:
- 所有页面、两个状态只有 **一个块高 56dp**;
- 收束 morph 只剩球槽(0 → 56 + 8 外缝)、整块落点 `lift` 与栏淡出,块高本身不再插值;
- 副产物:原先"封面尺寸在两态间瞬移"的已知代价消失(只剩圆角 8dp ↔ 圆的瞬切)。

**验收**。同证书 release 包覆盖安装(数据保留),像素竖扫 x=700 量胶囊色带:
tab 页展开 **155px**、收束 **155px**、频道页 **155px**、待播页 **155px**(均 ≈56dp);
点球展开 / 滚动收束往返正常,`logcat -b crash` 零条。

**教训 / 规律**。
① 一个组件有 N 个状态、而某些页面**只呈现其中一个状态**时,状态之间的尺寸差就是**页面之间**的尺寸差。
   一致性要按"页面 × 状态"的笛卡尔积检查,不能只把两个状态逐对调平。
② "各 +4dp"这类对称加高只平移不消除差值。改尺寸前先问一句:**这个差是刻意的吗?**
   若是,写清哪一页为什么只停在矮档;若不是,就直接归零。
③ 量胶囊要量**能看见的那一层**:`uiautomator` 的 clickable bounds 会被最小触控目标扩大到 48dp
   (封面 40dp 也报 132px),高度只能靠像素扫描;而频道 / 队列页的底边是 `手势区 + 8dp`、
   tab 栏是 `手势区 + 6dp`,**不能拿绝对 y 直接比**,要按屏底反算。

**鸿蒙侧同构(2026-11-09 同日)**。本端是同一形状的另一个实例,常量名不同:`MINI_H` 48 / `MINI_H_COLLAPSED`
56,`Index.ets` 里也只有两处宿主 —— tab 外壳(可收束)与频道详情页(**没有 tab 栏,永不收束**、恒用组件默认
`collapsed=false`)。于是频道页恒 48vp,tab 页滚动后被拖到 56vp,用户看到的仍是"两页不一样高"。
修法与 Android 同一条:`MINI_H` 改成 `TAB_BAR_H`(56),封面 34/40 → **40/40**,展开态纵向 padding 7 → **8**
(8 + 40 + 8 = 56);`MINI_RADIUS` 与收束态圆角并成一个数(28),`Index.tabMiniRect` 不再按态取高度。
收束 morph 只剩球槽 0→56 与整块下沉 64(= 栏 56 + 缝 8),块高本身不再插值。
- **验收**:Mate 60(1216×2688,3.25px/vp)debug hap 覆盖安装(`hdc` 在 NEXT 上只认调试签名,见 AGENTS.md),
  `uitest dumpLayout` 实测 tab 页展开 `[74,2207][1142,2389]`、收束胶囊 `[282,2415][1142,2597]`、
  频道详情页 `[74,2428][1142,2610]` —— **三处高均 182px = 56vp**;封面 130px = 40vp、球与胶囊外缝
  26px = 8vp、tab 栏同 182px;3 轮展开 / 收束后 `pidof` 不变、无 faultlog。
- ⚠️ 本端不踩教训 ③ 那半:鸿蒙 `dumpLayout` 给的是**布局层 bounds**(封面就是 130px,没有触控目标外扩),
  所以这里可以直接读节点高度;但"三处都要量"和"按页面 × 状态检查"这两条与 Android 完全一样。
- ⚠️ `barReserve`(页面让位量)跟着多 8vp。它按**展开态恒定**,与收不收束无关 —— 统一后展开与收束同高,
  这条口径反而更顺:不再需要解释"为什么收束了还让着播放条的位置"。

---
### H255. macOS 关掉窗口后点 Dock 图标叫不回来 —— SwiftUI 的 `WindowGroup` 不会替你重建最后一扇窗

**现象**(2026-11-09,`macos` 本地构建;当时临时版本号写的是 1.0.8 build 5,后已退回 1.0.7 build 4)。
点左上角红点关掉主窗口后,进程仍在 Dock 里,但再点 Dock 图标
没有任何反应;从 Finder 再打开一次也一样。`osascript … activate` 之后 AX 里仍是 **0 扇窗**,
只能 ⌘Q 退出再重开。启动阶段不存在这个问题:关了窗再 ⌘Q、重新打开,主窗照常出来。

**根因**。红点关的是窗口不是进程(macOS 标准行为),把窗口叫回来靠
`NSApplicationDelegate.applicationShouldHandleReopen(_:hasVisibleWindows:)`。本工程的 `AppDelegate`
只实现了深链的 `application(_:open:)`,没实现这一条;而 SwiftUI 的 `WindowGroup` 在最后一扇窗关闭后
**不会自己重建窗口**,也不会代为处理 reopen ⇒ 系统把事件交给 app,却没有东西负责把窗口摆回来。

**修法**(`macos/Sources/Reverb/ReverbApp.swift`)。
1. `AppDelegate.applicationShouldHandleReopen`:无可见窗口时按代价从小到大做 ——
   最小化的窗口先 `deminiaturize`;窗口对象还在 `NSApp.windows` 里就 `makeKeyAndOrderFront`;
   都找不到才用 `openWindow(id: "main")` 让 SwiftUI 重建。最后 `activate(ignoringOtherApps:)`。
2. `WindowGroup` 补 `id: "main"`,内容上挂一个零尺寸的 `WindowReopenBridge`,在窗口**还活着**时把
   `@Environment(\.openWindow)` 存进 `WindowReopener.shared`。不能改成在 `WindowGroup` 内容上挂
   `.onReceive` 监听重建通知:关掉最后一扇窗后内容视图已销毁,那条监听也跟着没了 —— 而它恰恰只在
   "没有可见窗口"时才被需要。
3. 有意不覆盖的一种情形:只开着设置窗口、主窗已关时点 Dock,仍按 macOS 常规只激活 app,不强行拉出主窗。
   `hasVisibleWindows` 是"有没有可见窗口"的语义,不是"用户眼前有没有主界面"。

**验收**(本机,真实 `.app`;`swift build -c release` 后把新二进制换进 `build/Reverb.app` 并 ad-hoc 签名)。
- 修复前:关闭主窗 → AX 窗口数 0 → `activate` 后仍 0。
- 修复后:关闭 → 点 Dock 图标(`AXPress` Dock 的 `UI element "Reverb"`)→ 窗口回来
  (`count of windows` = 1),日志 `[Window] Dock 重开主窗口 ok`;最小化 → 点 Dock 同样恢复;
  先关主窗、再开一次设置窗并关掉,点 Dock 回来的是**主窗**而不是设置窗。连点/重复切换多次均稳定。
- ⚠️ 本轮**没有**重打 `macos/dist/` 里的 dmg(发布物只在该次 release 构建时替换);上面跑的是
  `build/Reverb.app`,不是 `dist/` 里的发布包。

**教训 / 可复用的规律**。
① **加日志时要打"入口参数",不要只打成功路径。** 第一版只在成功分支写日志,`guard` 提前返回时
   一行都不留,取证时看起来像"回调根本没被调用",差点把方向带到"SwiftUI 吞了这个事件"。
   先记录 `hasVisibleWindows` 与 `NSApp.windows` 的数量/可见/最小化三态,再决定走哪条分支。
② **关窗、最小化、全屏是三条不同的路径,不能用一个 `hasVisibleWindows` 概括。** 最小化的窗口在 AX
   里数不到,但仍在 `NSApp.windows` 里;`isVisible` / `isMiniaturized` 要分开读。
③ **SwiftUI 的 `openWindow` 是 environment 值,窗口没了就拿不到。** 要"窗口关掉后还能开窗",必须在
   窗口存活期间把它缓存下来;这与会随视图销毁的 `.onReceive` 是两回事。
④ **别按 AX 按钮序号猜红绿灯**:实测 `button 1` 关闭、`button 2` **全屏**、`button 3` 才最小化。
   按"1 关 / 2 最小化 / 3 缩放"的旧印象操作,会把窗口送进全屏再退出,看起来像"窗口被关掉了"。
### H256. iOS 发现页粘 RSS / 视频链接一律「没有找到」—— `looksLikeStream` 只是便宜预判,早退把另外两条路一起吞了

**现象**(2026-11-10,iOS 模拟器 iPhone 17 / iOS 27.2,1.0.7)。
发现页搜索框粘贴一个需要 HTTP Basic 认证的 RSS 地址(或一条 B 站视频链接),页面停在
初始空态文案「没有找到」;同一个地址在 Android / macOS 上分别能进「需要认证」弹窗、出搜索结果。
同一轮还并发一个纯界面问题:识别成直播流时,结果行并排出现**两颗一模一样的「直播」角标**。

**根因**。`runSearch` 先问 `LiveStream.looksLikeStream(q)`,而它只看 URL 形状 ——
**任何 http(s) 都算候选**(它只配用来省一次探针网络请求,真正的判据在 `LiveStream.resolve`
的 Content-Type / HLS 检查里)。早先为了让"粘流地址"时不混出目录结果,这一支在启动探针后
直接 `return`,于是 `repository.search(...)` 根本没发出去。探针随后判定它不是流
(或发现需要认证),`liveEpisode` 落空 —— 屏幕上只剩空态文案,401 挑战也就永远挂不出来。
Android(`ViewModels.kt`)与 macOS(`DiscoverView.runSearch`)都是**并行发、不早退**,
探针结果只在状态仍是 Loading / Empty 时才覆盖;iOS 这一处与另外两端漂了,而且旧注释还写着
"与 Android 同一条" —— 注释替漂移站了台。
第二颗角标的来源:`RoomyEpisodeRow` 自己会在 `episode.isLive` 时画强调色「直播」,
调用点又额外传了 `sourceTag: "直播"`。

**修法**(`ios/Reverb/UI/DiscoverView.swift`)。
1. 去掉早退:探针与 `repository.search` / `searchEpisodes` 并行;探针结果只写 `liveEpisode`
   (为 nil 就什么都不做),目录结果照常落地。
2. 直播结果行改 `sourceTag: nil`,「直播」这颗角标交给 `isLive` 统一画。

**验收**(模拟器 + 真网络 + 本机 Basic 认证夹具 `127.0.0.1:8765`,夹具形状见 `docs/IOS.md` 当日记录)。
- 修复前:`-search http://127.0.0.1:8765/feed.xml` → 屏上只有「没有找到」,日志里没有 `[Repo] search`。
- 修复后:
  - 同一地址弹出认证框,日志里先有 `[Repo] search queryWords=…`,
    再有 `[Repo] feed 需要认证 feed=… failed=false`;
  - 以 `http://reverb:secret@127.0.0.1:8765/feed.xml` 粘贴 → `[FeedAuth] save feed=…`,
    杀掉重开 → `[FeedAuth] 装载 1 条源凭据` 且 `[RSS] fetch "私有源验收" → 1 单集`
    (服务端记录先 401 后 200)⇒ 凭据跨启动留存;
  - 反例对照:`https://www.example.com/`(同样是 http(s),既不是流也不是 RSS)→ 仍走完目录检索
    并落在「没有找到」,没有卡在直播态;
  - 正样本:`-search <HLS 地址>` → `[Live] 直播流确认 … hls=true`,结果行只剩一颗「直播」;
  - 回归:`-search 罗翔说刑法` 出 17 条 B 站视频行、`dropped_irrelevant=2`;`学习资料` 为
    `count=8 dropped_irrelevant=9`(读数随对方搜索结果浮动,判据是 `dropped_irrelevant` 非 0 + 行内「B 站」角标)。
- `./build-ios.sh`(Release 编译门)exit 0、七条判据全过 —— 这一轮加的 `-search-episodes` 与
  自动滚动都在 `#if DEBUG` 里,没进 Release。

**教训 / 可复用的规律**。
① **"便宜预判"只配决定要不要发探针,不配决定要不要发别的请求。** 基于 URL 形状的分支必须
   能同时通向多种结果形态;要做"互斥",靠结果落地时的优先级判断,不是分支里的 `return`。
② **三端同一条逻辑的漂移往往只发生在一端,而且注释会替漂移站台。** 注释里点了对面的文件名,
   改之前就按那个文件读一遍;这次 Android 那边确实是不早退的。
③ **模拟器没有触摸注入不等于验不了交互路径。** "启动参数 + 内联凭据 + 本机夹具"三段拼起来
   就能脚本化跑完整条 401 流程,取证全靠日志切片的行偏移。
④ **同一个语义出现两颗一样的角标,先查组件自己画了什么,再查调用点传了什么** —— 这次的重复
   不是布局问题,是两处都在画。
### H257. 设置里切语言必现「余音没有响应」—— `recreate()` 和弹窗的窗口在同一帧里被拆

**现象**(2026-11-11,Pixel 3 / Android 12)。设置 → 语言 → 任选一种,界面立刻失去响应,
约 5 秒后系统弹「余音没有响应」(等待/关闭)。点「等待」或点屏幕后,应用会按新语言正常恢复 ——
所以它看起来像"卡了一下",而不是崩溃。logcat 只有一条线索:
`am_anr … Input dispatching timed out (Application does not have a focused window)`,
CPU 占用只有 2.6%(不是死循环)。**1.0.7 的 release 包同样复现**,与 1.0.8 换 ASR 引擎无关。

**根因**。`Dlg.LANGUAGE` 的 `onPick` 在同一个回调里做了三件事:`setLanguage(...)`、
`dlg = Dlg.NONE`、`(context as? Activity)?.recreate()`。前两件只改状态,第三件**同步**销毁
并重建 Activity —— 而这时 `AlertDialog` 自己的窗口还挂着。Activity 先被 `performDestroy`,
弹窗窗口成了没有主人的窗口,焦点既没交还给新 Activity 的窗口、也没跟着弹窗一起消失;
系统 5 秒等不到一个可行焦的窗口,就判 ANR。逐条时间线(修复前):
`17:17:58.705 wm_on_paused_called → .732 wm_on_destroy_called → .762 wm_on_create_called → .878 wm_on_resume_called`
之后**整整 13 秒没有任何焦点事件**,`17:18:12 am_anr`。同一台机器上另一次切换(17:21:46)
却侥幸没触发 —— 那次 logcat 多了 `Input channel object '…' was disposed without first being
removed with the input manager!`,说明弹窗窗口的移除抢在 Activity 销毁之前被处理掉了。
**这是个竞态:窗口移除走的是另一条异步路径,谁先到谁赢。** 所以"我切了好几次没事"不能当验收。

**修法**(`android/.../ui/screens/SettingsScreen.kt`)。点击回调只记录意图,不重建:
`settings.setLanguage(...); dlg = Dlg.NONE; languageRecreate = true`;再用
`LaunchedEffect(languageRecreate)` 等**两帧**再 `recreate()` ——
第一帧让重组把 `ChoiceDialog` 摘掉(它的窗口在这一帧 dismiss),第二帧让 WindowManager
把移除命令处理完,然后才销毁 Activity。`withFrameNanos` 而不是固定 `delay`,
不依赖机器速度。

**验收**(debug 包,`adb logcat -c` 后逐次切换,每次等 8 秒再读)。
- 修复前:1.0.7 release 与 1.0.8 debug 各复现 ≥1 次(见上面的时间线)。
- 修复后:简体 → Français → 简体 → English → 简体 连切 4 次,每次都有
  `ActivityThread: Schedule relaunch activity`,**无一条 `am_anr` / `focused window`**,
  每次截图确认界面语言已生效、设置页可继续操作。
- 阳性对照就是修复前的代码本身:同一台机器、同一条路径(设置 → 语言 → 简体中文),
  两次里有一次在 14 秒后落 `am_anr`、另一次侥幸通过 —— 这正是"竞态"该有的样子。

**教训 / 可复用的规律**。
① **"重建 Activity"是销毁类动作,不能放在对话框的点击回调里做。** 对话框有自己独立的窗口,
   任何"立刻销毁宿主"的调用都要等这个窗口撤掉之后再发 —— 通用形状是"先关它,下一帧再动"。
② **ANR 不一定是主线程在算。** 先看 `am_anr` 的 reason:`Input dispatching timed out
   (Application does not have a focused window)` 指的是窗口/焦点问题,这时去查 CPU 或堆栈
   只会南辕北辙。
③ **竞态型 bug 的"没复现"没有判别力。** 验收要取**每次**的日志时间线,不是"我这几次都好的"。
   这次的两次对照(一次 ANR、一次侥幸通过)恰好给出根因的形状。
### H258. sherpa-onnx 在 debug 能识别、release 一加载模型就抛 `UnsatisfiedLinkError` —— JNI 按名字注册,R8 把名字改了

**现象**(2026-11-11,Android release 签名包,Pixel 3 / Android 12)。装 debug 包时语音识别一切正常;
换成 `dist/reverb.apk` 后,一进逐字稿第三页点「开始转写」,日志立刻停在模型加载,
异常是 `UnsatisfiedLinkError: No implementation found for
com.k2fsa.sherpa.onnx.OfflineRecognizer.newFromFile`,界面显示「引擎不可用」。
同一份源码、同一个模型,只有构建类型不同。

**根因**。sherpa-onnx 的 native 库在 `JNI_OnLoad` 里用 `RegisterNatives`
**按类名与方法名**注册 native 方法,而它 AAR 自带的 `proguard.txt` 是空的。
release 构建开 `minifyEnabled`,R8 把 `com.k2fsa.sherpa.onnx.**` 的类名与方法名换掉,
`RegisterNatives` 找不到目标,`newFromFile` 就没有实现。
debug 不混淆,所以**这个问题在 debug 包里永远看不见** —— 它不属于"代码写错了",属于打包配置。

**修法**(`android/app/proguard-rules.pro`)。加一条 keep:
`-keep class com.k2fsa.sherpa.onnx.** { *; }`,再加 `-dontwarn` 压掉静态分析的缺类告警。
判断"要 keep 哪些"的依据不是试错,而是**上游 JNI 是否按名字查**:
按 `RegisterNatives` / `GetMethodID` 查的,名字就是 ABI 的一部分,不能混淆。

**验收**。同一台机器、同一段 13:47 的音频、同一个模型:
- 修前 release:加载模型即失败,零句产出;
- 修后 release:模型从 assets 拷到 `filesDir`(228 MB)、recognizer 加载成功、
  32 个块全部识别、`转写结束 ok=true 已出 188 句`,与 debug 包的 188 行逐行一致;
- 阳性对照是修前那份 release 包本身(不是"再造一个错"),它确实报出上面那条 `UnsatisfiedLinkError`。

**教训 / 可复用的规律**。
① **"debug 过了"不能当 release 的验收**,尤其当依赖里有 native 库 / 反射 / 序列化时 ——
   这三类都靠"名字"工作,而 R8 改的正是名字。发布包必须装机跑一遍真实路径。
② 接一个新 AAR 时,先看它自己带没带 `proguard.txt`;空的就自己按 JNI 的注册方式补 keep,
   别等 release 崩了再试。
③ 同类问题的症状常是 `UnsatisfiedLinkError` / `ClassNotFoundException` / 字段为 null,
   三者都指向"名字对不上",而不是算法或数据。
### H259. 给 `Episode` 加了字段,搜得到、也播得了,冷启动后新功能入口却消失 —— 每一份扁平快照都只拷它列出的字段

**现象**(2026-11-11,章节功能移植)。发布方给了 `podcast:chapters` 的单集,
搜索 / 发现 / 播放都正常,章节入口也在;重启 App(或从历史 / 收藏 / 下载 / 待播里
重新打开这一集)之后入口不见了,标题、音频、封面等老字段一切正常。
Android 与鸿蒙都复现;苹果两端的播放态快照 `StoredEpisode` 是同一个形状。

**根因**。四端持久化都不是"把 `Episode` 整个序列化",而是每个落点各自一份扁平 DTO,
`init(_ episode:)` 逐字段拷贝、`var episode` 再逐字段还原;`Codable` 的
`init(from:)` 用 `decodeIfPresent ?? ""` 兜底。新加的 `chaptersUrl` / `chaptersType`
只在 RSS 解析里写了,这些 DTO 一处都没列 —— 于是**编译通过、运行不报错、旧文件也读得进**,
新字段永远回到默认值。这不是序列化失败,是**静默丢弃**:失败还会报错,丢弃连日志都没有。
苹果这一处同时发现 `transcriptUrl` / `transcriptType` 早就漏了(逐字稿入口也有同一个洞)。

**修法**。把字段补进每一份 DTO 的五处:字段声明、`CodingKeys`、`init(_:)` 拷贝、
`init(from:)` 默认值、`var episode` 还原;苹果同时补上此前漏掉的两个逐字稿字段。
单测从"只测读入"改成**测写出 + 往返**:构造 `Episode` → 写出 → 读回 → 断言字段相等;
再断言老 JSON(没有该键)读出来是空串而不是崩溃。

**验收**。Android(Pixel 3)与鸿蒙(Mate 60)都做了冷启动重开:入口还在、章表还能跳;
阳性对照是修前那版解析 —— 同一个节目冷启动后入口消失。
苹果侧单测覆盖写出与往返;快照冷启动重开的实跑这轮没做(iOS 模拟器用的是内置引导音频,
不经过播放态快照),别把单测通过当成实跑过。

**教训 / 可复用的规律**。
① 加一个"随 Episode 走"的字段,先数清**它会被谁拷一遍** —— 搜索 / 历史 / 下载 / 收藏 /
   待播 / 播放态 / 备份,每端都是一串 DTO,不是一个序列化入口。
② 判据不是"编译过了",也不是"刚搜到的那一集有";是**冷启动之后入口还在**。
   新字段的测试必须覆盖写出,只测读入永远发现不了这个洞。
③ `decodeIfPresent ?? ""` 这种"宽容"是必需的(旧文件要能读),但它同时把
   "新字段写不出去"藏得干干净净 —— 宽容只该用在读入方向,写出方向要有断言。
### H260. iOS 新加一个共享层源文件,编译在视图层报一串 `Binding<Subject>` —— 它没进 pbxproj

**现象**(2026-11-11,iOS)。macOS 侧 `swift test`、`swift build` 都过;
`cd ios && ./build-ios.sh` 报 `PlayerView.swift` 里 `env.chapters` 相关的
"referencing subscript 'subscript(dynamicMember:)' requires wrapper
'EnvironmentObject<AppEnvironment>.Wrapper'" 与 "cannot call value of non-function type
'Binding<Subject>'",还有一行 `PlayerView.swift:296` 的调用错。错误全部指在视图文件里,
不在新加的那两个文件上。

**根因**。iOS 工程对共享层是**显式文件引用**(`PBXFileReference` 的
`path = "../macos/Sources/Reverb/Data/…"`),不是 macOS 那样由 SwiftPM 扫目录。
新加的 `ChapterStore.swift` / `ChaptersFetcher.swift` 只存在于文件系统里,
没进 `PBXBuildFile` / `PBXFileReference` / Sources 构建阶段 ⇒ `AppEnvironment.chapters`
的类型根本不存在,`ObservableObject` 的 `objectWillChange` 转发没展开,
SwiftUI 把整个表达式退化成 dynamicMember 下标,错误从那几行级联出来。

**修法**。三处一起加:PBXBuildFile(带唯一 UUID)、PBXFileReference(路径相对 `ios/`
指到 `../macos/Sources/Reverb/Data/…`)、`PBXSourcesBuildPhase` 的 files 列表;
顺手把 group children 也补上,便于在 Xcode 里看见。改完 `plutil -lint` 校验工程文件,
再重跑 `./build-ios.sh`。

**验收**。`plutil -lint` 通过;编译门重跑 exit 0,七条判据(版本 / 后台音频 / 本地化集合 /
内置物料 / 图标 / widget / arm64)全过。阳性对照就是修前那次真实失败,不是臆造:
两份文件在文件系统里、编译就报上面那串错;加进 pbxproj 后同一份源码不再报。

**教训 / 可复用的规律**。
① **报错位置在视图层,不等于错在视图层。** 共享层新增文件后先查工程文件有没有引用它,
   再读那串"看起来像 SwiftUI 用法错"的报错 —— `Binding<Subject>` / `EnvironmentObject.Wrapper`
   这类错误经常是"依赖类型不存在"的下游症状。
② macOS 用 SwiftPM(目录自动发现)而 iOS 用显式 pbxproj,同一份源码两套构建入口;
   **"macOS 编过了"永远不能替代 iOS 编译门**(反过来也一样,见 `docs/IOS.md` 的共享层口径)。
③ 新增共享文件的标准动作固定为:写文件 → 加 pbxproj 三处 → `plutil -lint` → 两端编译门;
   漏一步就会在另一端以完全不相干的形式报出来。
### H261. Apple 局域网同步落地:CryptoKit 的 Data 切片会 trap;iOS 设置页 body 会被类型检查判死

**现象**(2026-11-11,Apple 端)。
① 用 CryptoKit 做 AES-GCM 解密,喂一份被篡改过的密文。按常理应该 `throw`,
   实际是 **SIGTRAP / EXC_BREAKPOINT(signal 5)**,崩溃点在
   `AES.GCM.SealedBox(nonce:ciphertext:tag:)` 或随后的 `AES.GCM.open`。
   单测里把 `SealedBox(...).ciphertext` 直接下标改一个字节,同样 trap。
② 给 `ios/Reverb/UI/SettingsView.swift` 加一段 `Section` 与一个 `.sheet` 之后,
   `./build-ios.sh` 报 `the compiler is unable to type-check this expression in reasonable time`,
   报错行却落在与本次改动无关的旧 `Text("我们如何处理你的数据")` 上。

**根因**。
① CryptoKit 返回的 `Data` 不保证**零基、连续**;`prefix` / `suffix` 得到的是
   `Data.SubSequence` 视图。`SealedBox` 与 `Data` 的下标变异都假定零基,
   起点不是 0 时第一次访问就越界,trap 而不是抛错。这是平台行为,不是参数写错。
② SwiftUI 的 `body` 是一个巨型泛型表达式,类型检查成本随 modifier 链和 ViewBuilder
   嵌套增长。iOS 设置页本来就贴着上限,再加一层 `Label { VStack { … } }` 和一个
   带闭包的 sheet 就越过阈值;编译器会挑链里最复杂的**旧**表达式报错,所以行号误导。

**修法**。
① 交给 CryptoKit 的字节先复制成独立、零基的 `Data`(`Data(nonce)` / `Data(ct)`),
   不要传切片;测试里改字节走 `[UInt8]` 往返再 `Data(bytes)`。
② 新分区抽成独立的 computed property(`lanSection`),新 sheet 抽成 `ViewModifier`
   (`LanSyncSheetModifier`),`body` 里只留一次简单调用。以后往这个 body 加东西照此形状。
③ 跨端共用 UI 文件(`LanSyncView.swift`)与数据层一样要在 `ios/Reverb.xcodeproj` 里
   显式登记,否则报 `cannot find 'LanSyncSheet' in scope` —— 与 H260 同源。

**验收**。修后 `swift test` 全绿(含 9 条 KAT + 5 条 loopback);`cd ios && ./build-ios.sh`
exit 0、七条判据全过;`swift build -c release` exit 0。阳性对照是修前真实崩溃与真实编译失败,
不是臆造。

**教训 / 可复用的规律**。
① Apple 平台的"加密失败"不一定以 `throw` 出现;先检查输入是不是零基连续 `Data`,
   再怀疑密钥或协议。
② 类型检查超时的报错行号**不指向错处**。看到 "reasonable time" 先找最近新加的
   ViewBuilder 嵌套与 modifier,而不是去改它指的那一行。
③ 三端里 Android 用 Gradle 自动扫源码、macOS 用 SwiftPM 扫目录、iOS 用显式 pbxproj
   且共享 UI 也要登记 —— "一端编过"依旧不能替代另一端的编译门。
### H262. 一条 `file://` 的 enclosure 让 Android 每次恢复播放都崩一次 —— 而它在后台线程里

**现象**(2026-11-11,Android,进程 `com.yuyin.reverb.android.debug`)。
装上测试包后,每次冷启动、进到「正在播放」的恢复路径就整个进程消失,日志里:

```
FATAL EXCEPTION: DefaultDispatcher-worker-7
java.lang.IllegalArgumentException: Expected URL scheme 'http' or 'https' but was 'file'
    at okhttp3.Request$Builder.url(Request.kt:184)
    at com.yuyin.reverb.playback.AudioCacheManager.fetch(AudioCacheManager.kt:164)
    at com.yuyin.reverb.playback.AudioCacheManager$cache$1$1.invokeSuspend(AudioCacheManager.kt:123)
```

看起来像"播放器崩了",实际栈里一行播放器都没有。第二次复现时清掉
`run-as … rm -f files/playback_state.json` 才停 —— 因为上一次崩溃前那个 `file://`
地址已经被写进恢复状态,重启又照它走一遍,形状很像"修了等于没修"。

**根因**。
`AudioCacheManager.cache()` 直接拿 `Episode.audioUrl` 去建 OkHttp 请求。
`episode.audioUrl` 是 **RSS 里发布方给的原文**(enclosure 的 `url` 属性),
我们没有、也不该假定它是 http(s):本地夹具、协议相对地址、写错的绝对路径都会出现。
而 OkHttp 的 `Request.Builder().url(String)` 对非 http(s) scheme **抛
`IllegalArgumentException`,不是返回失败**;这一抛又发生在
`Dispatchers.IO` 的协程里没有被 try 包住的段落,于是未捕获异常直接把进程带走 ——
用户看到的是"打开就闪退",栈里却找不到界面代码。

**修法**。在 `cache()` 的入口按 scheme 挡一道,挡掉的只记一条 warn 并返回:

```kotlin
if (!url.startsWith("http://", ignoreCase = true) && !url.startsWith("https://", ignoreCase = true)) {
    Logger.w(TAG, "cache skipped: non-http url id=$id")
    return
}
```

缓存只是"离线优先"的加速层,拿不到就回落到流式播放(选源次序照旧:
下载 → 缓存 → 流式),所以跳过不改变可播性。恢复状态里那条坏地址同理:
下一次成功播放会把 `playback_state.json` 覆写成真地址,不需要用户清数据。

**验收**。修后同一份含 `file://` enclosure 的夹具**冷启动不再闪退**,
`logcat` 里出现 `cache skipped: non-http url id=…` 且后续进入正常播放。
这只是"不再崩"的判据;那集的音频本身仍然不可播(发布方给的就是坏地址),这是预期。

**教训 / 可复用的规律**。
① **第三方数据进网络层之前先验 scheme,而不是先 try/catch 整段。** 抛异常的地方在
   库内部,`try` 只能兜住"这一集不缓存",挡在入口才能让日志说清是"地址不合格"
   还是"真的网络失败" —— 两者排障路径完全不同。
② **`Dispatchers.IO` 不等于"异常会被吞"。** 没有 `CoroutineExceptionHandler` 的
   `launch` 会把未捕获异常交给默认处理器,`FATAL EXCEPTION` 照样杀进程;
   "后台线程崩了"和"前台崩了"在用户眼里都是同一次闪退。
③ **持久化的坏输入会让修复看起来无效。** 先崩一次就把它写进状态文件,重启再读回来 ——
   复现时若只改代码不清那行状态,结论会是"改了没用"。遇到"按旧数据复发"的崩溃,
   先问一句:这次喂进去的输入,是代码造的,还是上次崩溃留下的?
④ 与 H154 同源:选源次序里的每一层都要能"安静地失败",否则一个边缘输入就能让
   整条链路不可用。
### H263. 鸿蒙导出逐字稿:分享卡与「另存为」的文件名是按钮文案,不是集名

**现象**(2026-11-11,鸿蒙真机,导出逐字稿)。
面板弹出来了、文件也写对了,但分享卡片上的标题是**「导出逐字稿」**,
点「另存为」默认文件名是同名的 `.txt`。同一份逐字稿在 Android 上叫的是**集名**。

**根因**。
`Files.shareText(ctx, title, fileName, text, description)` 的第一个参数在鸿蒙侧
同时兼任两件事:`systemShare.SharedRecord.title`(分享卡片的标题)与
「另存为」的**默认文件名**。第一版把 `L.s('transcript_export')` 传了进去 ——
那是按钮文案,不是内容的名字。Android 那边对应的是 `EXTRA_SUBJECT = episode.title`
且落盘文件就叫集名,所以两端对"同一份文件"给出了两个名字。

**修法**。第一个参数改成 `e.title`;落盘名仍走 `TranscriptExport.fileName(e, format)`:

```ts
if (!await Files.shareText(ctx, e.title, name, text, '')) { … }
```

**验收**。真机重装后再导一次,分享卡片标题变成集名
(`Action on copycat podcasts`);从沙箱 `haps/entry/cache/` 取回两份文件,
`.txt` 4891 B / 94 行、`.md` 5078 B / 95 行,与分享卡上显示的大小一致。

**教训 / 可复用的规律**。
① **跨端移植一个"分享"按钮,参数名对不上不算移植完成** —— 要逐个参数问"它在
   本端是什么语义":`title` 在本端不是文案位,是**内容标识**,和 Android 的
   `EXTRA_SUBJECT` 是同一件事。
② 这类错**编译期与单测都抓不到**(都只关心文本内容),只有真机点一次分享、
   看一眼卡片标题才会露出来 —— 属于 H154 那一族"包比码新/界面没实跑"的验收缺口。
③ 验收时顺手从**沙箱**取回写出的文件核对字节与行数,比只看面板显示可靠:
   公共目录在鸿蒙上是 `Permission denied`,别在那里卡住(本轮踩过)。
### H264. 鸿蒙转写整集音频下载失败:「response data exceeds the maximum limit」不是服务端拒绝

**现象**(2026-11-11 21:53,鸿蒙真机,转写一集未下载的播客,音频约 70 MB)。
点了「本机转写」,状态停在 `DownloadingAudio`,十几秒后直接 `Failed`。
应用侧日志只有一句 `[SenseVoice] 音频下载失败:Failed to write the received data to the disk or application`;
系统日志里紧跟着 `NETSTACK … response data exceeds the maximum limit` 与
`libcurl CURLcode result 23`(写盘失败)。**同一集在 Android 上能正常下**(它走 OkHttp 流式落盘)。

**根因**。
`http.request(url, { expectDataType: http.HttpDataType.ARRAY_BUFFER })` 是**整包进内存**的形态:
响应体先被完整收集到内存里再交回来。这条路上有大小上限(70 MB 这一集已经越线),
而错误文案两头都不像"包太大"—— 一句说写盘失败(curl 23),一句说超限(把方向指向服务端),
所以第一轮很容易误判成"这集的 CDN 拒了"或"磁盘满了"。

**修法**。
改用**流式**接口,边收边写文件,内存里始终只有一个个 chunk
(`harmony/entry/src/main/ets/playback/asr/SenseVoiceTranscriber.ets` 的 `downloadToCache`):

```ts
this.req = http.createHttp();
req.on('dataReceive', (chunk: ArrayBuffer) => { chain = chain.then(() => fs.write(fd, chunk)); });
const code = await req.requestInStream(url, { method: http.RequestMethod.GET, … });
await chain;                       // dataReceive 是异步回调,必须串成一条链再关文件
```

要点四条:
① **写盘必须串行化** —— `fs.write` 是异步的,回调直接并发调用会让后一个 chunk 抢在前一个前面落盘;
② 先写 `<名字>.part`,全部成功后再 `fs.rename` 成正式名 —— 失败只清临时文件,缓存里不会留半截音频;
③ 取消(切集/退出)要 `req.destroy()`,否则那几十 MB 会继续下完才停;
④ `finally` 里 `req.off('dataReceive')` 再 `destroy()`,避免持有已关的 fd。

**验收**。真机重装后再转(另一集 1 小时 51 分、108,296,876 B 的音频):日志
`[SenseVoice] 待转写音频就绪 103 MB`,随后 `首次拷贝模型 228 MB` →
`模型已加载 lang=zh threads=4 用时=2654ms`,再按 26 秒一块出字(每块 1.4–2.2 秒,约 18 倍实时)。
沙箱 `haps/entry/cache/` 里能看到那份 `asr-<hash>-1.audio`,转完的稿落在
`haps/entry/files/transcripts/<hash>.zh-CN.json`。

**教训 / 可复用的规律**。
① **「这个网络库能下大文件」要按 API 逐个确认,不能按平台下结论**(与硬规矩 17 同族):
   同一个 `@ohos.net.http` 里,`request()` 收进内存、`requestInStream()` 流式落盘,
   能力边界完全不同。
② 错误文案里出现**两种互相矛盾的原因**(写盘失败 / 响应超限)时,不要挑一种顺着查 ——
   先把**处理量**打出来(这次是响应体字节数),矛盾通常来自同一条路径上的两个阶段。
③ 这类错**单测与编译门都抓不到**(mock 的响应永远只有几 KB);判据只能是
   真机下载一集真实的长音频 —— 与 H154「包比码新」、H257 那次 ANR 一样,
   属于"只有实跑才现形"的那一族。
### H265. 同一网段却「附近没有设备」:AP 只放行一个方向的组播,而 NSD 的解析槽位一卡就不再回来

**现象**。2026-11-12,Android 真机(Pixel 3,`192.168.6.228`)与这台 Mac(`192.168.6.153`)
都接到 H3C 路由器(`-5G`)的**同一网段**,两边「局域网同步」面板都打开,Android 的
「附近的设备」永远是空的;Mac 侧的 `dns-sd -B _reverb._tcp local.` 却**当场就能列出**手机的
`Reverb-841efc1b`,`dns-sd -L` 也解析得出 `Android.local.:47820` 与 `nm=Pixel\ 3`。
抓包看得到 Mac 的组播应答(491 B / 246 B,PTR 指向探针与手机)确实被发到了组播组,
但 Android 的 `NsdService` 日志里一条 `SERVICE_FOUND` 都没有。手动输入地址则两个方向都能连、
能配对、能合并 —— 坏的只有发现。

Wi-Fi 关掉再开之后,08:53:49 那一刻四个服务(探针、两个测试服务、一个残留)一次全出现,
几分钟后又变成空的。那天同时留下了第二条线索:08:55:13 重新打开面板时,**队列里每一项
都立刻** `解析 … 失败 code=3`(`FAILURE_ALREADY_ACTIVE`),面板从此再也发现不到任何东西,
直到杀进程。

**根因(两层叠加)**。

① **AP 的组播转发只通一个方向**(环境,不是代码):手机发出的组播查询能到 Mac,
Mac 回给组播组的应答到不了手机。AP 的 IGMP snooping / 组播转发表老化是常见成因,
Wi-Fi 重连会把那张表重建,所以"重连后好一阵、几分钟后又坏"完全对得上。
这条只能靠换网络或绕开组播应答,应用侧没有开关可修。

② **系统 NSD 的 `resolveService` 没有取消接口**(代码缺陷):服务条目在缓存里消失、
或者应答丢包时,回调就是不来。实测挂过 **80 秒以上**;它占着系统**全局**的解析槽位,
之后每一次 `resolveService` 都立即回调 `FAILURE_ALREADY_ACTIVE`(code=3)。
旧实现只有"串行队列",没有超时,于是一次卡死 = 面板永久空表 —— 两条叠加后
"发现"看起来像彻底坏了,而真正坏的那一半(①)反而只是"时有时无"。

**修法**。

1. `LanSyncDiscovery` 给每次解析挂 **2.5 秒超时**(健康 LAN 上通常 <300 ms),超时就跳过该项;
   待解析队列按服务名去重;每次尝试有 token,迟到的回调因 token 不符被丢弃;
   `FAILURE_ALREADY_ACTIVE` 不再原地重试,而是退 1 秒再继续 —— 既不空转,也不放弃整队。
2. 新增一条**不依赖组播应答**的发现通道:`MdnsCodec` + `LanQuDiscovery`。
   从临时端口向 `224.0.0.251:5353` 发一条 **QU**(unicast-response,类字段最高位 `0x8000`)
   的 PTR 查询,应答方按 RFC 6762 把 PTR/SRV/TXT/A **单播回给查询方** —— 不经过 AP 的
   组播转发。只发查询、只收单播,所以不开 `MulticastLock`、不加任何权限。
   两条路径的结果在控制器里取并集,谁也不清空谁。
3. 控制器 `start()` 是异步铺开的,补 `runToken`:对话框在它铺完之前被关掉时,
   半路拿到的 `ServerSocket` / 广播由它自己收掉(否则下一次打开会被自己占着的端口顶到
   0 端口,`EADDRINUSE` 实测出现过一次)。

**验收(2026-11-12,同一 H3C 网段,当前 debug 包)**。

| 项 | 读数 |
|---|---|
| QU 发现 | 面板打开后 **3 秒**,日志 `QU 发现 1 台:cxyxl的Mac Mini@192.168.6.153:47820`;同时段 NSD **0** 条 |
| Android 发起 | 点列表里那台 → 两屏配对码 `199763` → 手机 `restore` 快照 **3 160 B**,探针 `APPLY remote snapshot bytes=3160`(`subscriptions 1 / history 2 / listenStats 2`),两端 `added …=0`(内容本就一致) |
| Apple 发起 | 探针连手机**广播出来的实际端口** `39937`,配对码同为 `199763`,合并结果同上,探针 `SENT snapshot bytes=2488` |
| Mac 侧发现 | `dns-sd -B` 列出 `Reverb-841efc1b`;`dns-sd -L` 给出 `Android.local.:39937` 与 `nm=Pixel\ 3` |
| 端口回落 | 首轮 `bind 47820` 撞到上一个进程的残留(`EADDRINUSE`),回落随机端口后**广播的是实际端口**;关掉面板再打开即恢复 47820 |

**教训 / 可复用的规律**。

① **"发现不到"要分三层读**:查询出不去 / 应答回不来 / 系统 API 自己卡死。
   抓包只能证明前两层;第三层要看系统服务自己的日志(`NsdService`),不能只看应用日志。
② **没有取消接口的系统 API,必须自己挂超时**。而且这类 API 的失败常常是**全局**的
   —— 一次卡死会污染之后所有调用,症状从"慢"变成"全坏"。判据是"失败码是不是同一个"(这里是 code=3)。
③ **QU 是绕过"组播应答被丢"的最短路径**:RFC 6762 允许查询方要求单播应答,
   应答方不需要知道网络拓扑;但它**没有任何认证**,安全仍然只靠六位配对码那一步人眼比对。
④ **广播里的端口必须是实际 bound 的端口**,不能写死默认值 —— 回落端口是常态而不是意外。
⑤ QU 应答方(Apple `mDNSResponder`)会把四类记录塞进一个 211 B 的包,并用压缩指针
   复用名字;**名字压缩指针只能向前跳**,解析器必须带跳数与回跳保护,否则坏包能让它原地打转。
### H266. 鸿蒙服务卡片既没有封面也没有播放键:四条独立的坑叠在同一张卡上

**现象**。2026-11-12,用户报「鸿蒙的桌面组件没有展示图片,也没有播放等操作交互按钮,
印象里桌面组件应该也有基础的播放功能,类似应用内的播放条」。真机(Mate 60 / HarmonyOS NEXT)
复现:2×2 卡片的封面位置是一张兜底图,标题 / 频道名 / 进度 / 时间都在;整张卡只有
「点一下打开播放页」一个行为,没有播放 / 暂停 / 上一集 / 下一集。

**根因(五条,各自独立,叠在一起看起来像"卡片做坏了")**。

① **封面给了裸资源名**。builder 送的是 `art = 'art'`,卡片写 `Image('art')` ——
   卡片渲染在桌面进程/卡片渲染进程里,只认 `memory://<formImages 键>` 或 `$r` 资源;
   裸字符串被当成资源路径去解析,解析不到就什么也不画,且**不报错**。
   同一个坑的第二面:键名恒定,系统的 Image 按传进去的字符串判断要不要重绘,
   所以即便图出来了,换集之后也永远停在旧的那张。

② **卡片没有「此刻在播吗」这一位**。它不能塞进 `playback_state.json` ——
   那份是与 Android 共用的 `VERSION 1` 格式,加一个另两端不认识的字段等于让共享格式分叉。

③ **控制键从来没有实现过**。`postCardAction` 的 `router` 只能打开界面;
   「只动播放态、不弹界面」要用 `call`,并在 `UIAbility.onCreate` 里 `this.callee.on(...)` 注册。
   这里还有一个类型坑:`CalleeCallback` 是 `(indata: rpc.MessageSequence) => rpc.Parcelable`,
   返回 `MessageSequence` 直接编译失败(`missing marshalling/unmarshalling`)。

④ **`@Builder` 的参数是按值快照的**。把 `this.playing ? pause_fill : play_fill`
   当参数传进 `filledButton(...)`,状态翻成 true 之后**时间文字跟着变了、图标还停在 ▶** ——
   数据到位、`build()` 也重跑了,不刷新的只是那个按值参数。

⑤ **点击冒泡**:键放进可点击的父节点(封面 / 文字块)时,点键会连「打开播放页」一起触发。

**修法**。

1. `WidgetFormBuilder`:封面走 `formImages`,值取 `memory://art_<毫秒>_<序号>`
   (**前缀不能省;键随封面变化更换,同一张复用 —— 见 H267 的修正**);本地没有缓存就不带 `formImages`、退回应用图标,
   同时请 UI 进程的 `ArtworkCache.ensure` 去补一份(扩展进程没 init 过缓存,那里是 no-op)。
2. 新增 `WidgetRuntime`(`widget_state.json`,只有 `playing` 一位):UI 进程的
   `PlayerController.refreshWidget` 写(值没变不落盘),UI 与 FormExtension 两个进程的
   builder 都读。进程被强杀留下的 `true` 由下次冷启动 `restoreFromState → notify` 纠回 false。
3. `WidgetRoute` 新增 `ACTION_TOGGLE / ACTION_PREV / ACTION_NEXT`;卡片用 `call` 发动作,
   `EntryAbility` 注册三个 callee。冷启动先等 `player.current` 落下来(最多 10 秒 × 500ms),
   没有会话态则用 `WidgetFormData.continueEpisode()` 从历史里那一条起播 —— 不能让它变成
   一个点空的按钮。
4. 播放 / 暂停图标在 builder **内部**读 `this.playing`(`iconOf(method)`),不再当参数传。
5. 点击分层:封面与文字块各自挂 `router`,含播放键的那一层没有父级 `onClick`。

**验收(2026-11-12,Mate 60 / HarmonyOS NEXT,debug 覆盖安装,数据保留)**。

| 项 | 读数 |
|---|---|
| 封面 | 2×2 / 2×4 / 4×4 三档都显示当前集封面;`widget_state.json` 16 B(`{"playing":true}`) |
| 播放键 | 点键:日志 `卡片动作 widgetToggle → 已交给播放器` → `卡片播放态 → 播放中`,约 1 秒后 `构建卡片 dim=4*4 playing=true`,图标翻成暂停;**全程停在桌面,没有拉起 App 界面** |
| 暂停 | 再点一次:`卡片播放态 → 暂停`,图标翻回 ▶,时间从 `51:48` 走到 `52:01` |
| 上下集 | `widgetNext` / `widgetPrev` 两条日志都到达;当时上下文只有一集,所以画面不变(没有越界动作) |
| 冷启动 | `aa force-stop` 后点卡片播放键:进程重建 → `restore cur='…'` 预载 → `卡片播放态 → 播放中`,卡片翻面,界面仍在桌面 |
| 判断数据还是 UI | 临时把状态写进时间行(得到 `▶ 51:48 / 1:20:44`):证明数据已到、只有图标没重绘 —— 这条把「数据没送」与「UI 没刷新」分开,根因④就是这么定下来的 |
| 单元测试 | `hvigorw test` 45 条,0 失败 |

**教训 / 可复用的规律**。

① 卡片图片只有 `memory://<formImages 键>` 一条路,而且**换图必须换键**。
   两个条件缺一个都只表现为「图不出来 / 不更新」,不报错 —— 所以验收必须看截图,
   不能看"构建成功"。
   ⚠️ **这一条的边界在同日被 H267 收窄**:键只在封面变化时换,同一张要复用 ——
   "每次更新都换键"会每 5 秒重解码一次封面,表现为按一下键整张卡闪一下。
② **`@Builder` 的参数是按值快照**:随状态变化的图标、颜色不要当参数传,在 builder 内部读
   `this.xxx`。便宜的判据:让同一份状态也出现在一个普通 Text 上 —— 它变了而图标没变,就是这一条。
③ 卡片上的「后台动作」用 `call` + `callee`,不要用 `router` 一把打开界面;
   `CalleeCallback` 返回 `rpc.Parcelable`,不是 `MessageSequence`。
④ 卡片进程读不到 App 的 `AppStorage`,也拿不到 UI 进程的单例。跨进程的数据只有两种给法:
   落一份极小的文件,或者随 `formBindingData` 一起送过去。
⑤ 卡片的点击**没有拦截**这回事,分层是唯一的办法(与工程里迷你播放条覆盖层同一口径)。
### H267. 卡片进度像定住了、点播放整张卡"在动"、上一集下一集点不动

**现象**。2026-11-12,用户在同一张鸿蒙服务卡片上连报三条:
① 「桌面组件进度不会随播放改变」—— 时间行隔很久才跳一次,进度条几乎看不出在走;
② 「点击播放按钮,整个组件都在动」—— 按下去的瞬间整张卡缩一下、封面像重新加载;
③ 「点击上一首下一首没反应」。

**根因(三条,彼此独立)**。

① **推送节奏太稀,百分比取整又太粗**。卡片原本 20 秒推一次;而 `percent` 取整到 1%,
   一集 80 分钟的节目 1% ≈ 48 秒 —— 于是进度条 48 秒才动一格,时间戳 20 秒才跳一次,
   看上去就是"定住了"。数据链路本身是通的(对照 `history.json` 的进度差不超过一个推送周期),
   坏的是**节奏与精度不匹配**。

② **整张卡"在动"有两层,别混成一条**。
   - 平台层:Form Kit 卡片按下时系统会做**整卡按压缩放**。sceneboard 日志每次都打
     `FormItemRelativeEvent-<formId> --> onTouch down start` → `formItemComponentLongPress
     zoom out, scale: 0.95` → 约 96 ms 后 `zoom in, endScale: undefined`。
     拿系统「备忘录」卡片(id 1065058108)点一下,同样有这条日志 —— **所有 Form Kit 卡都这样**;
     而已知的原生「小艺建议」卡不打印它(它不是 Form Kit),所以不是渲染异常。
     试图关掉这条路走不通:`sceneAnimationParams.disabledDesktopBehaviors` 的枚举
     (`SWIPE_DESKTOP / PULL_DOWN_SEARCH / LONG_CLICK / DRAG`)注明"仅对系统应用生效",
     `triggerTypes` 只有 `shake`。**第三方应用没有关掉这层回弹的开关。**
   - 我们自己那层:上一轮为了让换集后封面刷新,把 `memory://` 的**键每次更新都换**
     (`art_<毫秒>_<序号>`)。代价是每次推送、每次按键触发的更新都会重新塞一份 `formImages`,
     系统按新键重新解码封面 —— 视觉上就是封面闪一下、整块内容重排一次。
     同一张封面**键不变**,系统才会复用;换集时必须变。修法是按封面 URL 缓存键
     (`WidgetFormBuilder.keyFor`),`artUrl` 没变就沿用旧键。

③ **「上一集 / 下一集」没有可走的队列**。播放页的 `play(e)` 按设计就是 `playQueue([e], 0)`
   —— 单集上下文;卡片从历史里起播时也只装载了这一集。`prevQueueIndex() / nextQueueIndex()`
   在长度为 1 的队列上返回 -1,于是两个键**被点到了、也被处理了,但什么也没发生**
   (日志里 `widgetPrev` / `widgetNext → 已交给播放器` 都在,所以不是点击没命中)。
   真机落地证据:`playback_state.json` 的 `context.length = 1`、`listTag` 空、`upNext` 空。

**修法**。

1. 卡片推送节流 `20_000 → 5_000` ms(`WidgetUpdater.MIN_MS`),播放器 ticker 每 10 tick
   (500 ms × 10)推一次,并**错开落盘的那一半相位**(落盘在 `ticks % 10 === 0`,
   推卡片在 `=== 5`):同一 tick 推会读到刚排队还没写下去的那一份,卡片永远落后一跳。
2. `percent` 改成保留一位小数(`Math.round(pos * 1000 / dur) / 10`)。
   5 秒的节奏下,80 分钟的节目进度条约 4 秒走 0.1%,肉眼已经连续。
3. `WidgetFormBuilder` 的图片键按 `artUrl` 复用;只有换集换封面时才换键。
4. `PlayerController.expandContextFromFeed(e)`:**只读本地频道缓存**
   (`FeedCacheStore.get(feedUrl)`),把单集上下文补成同一个节目的整列,
   再按 id 找回当前下标、随机模式重建随机表。在 `next()` / `previous()` 懒补,
   并在 `restoreFromState` 补一次 —— 那是最容易"补齐并落盘"的时机,导航键的可用态也跟着对。
   不联网、不覆盖已有的多集上下文;缓存里没有这一列就保持原样(按键仍旧无动作,但不会更糟)。
   `AppContainer` 注入 `bindFeedEpisodes`,只读缓存、不触发请求。

**验收(2026-11-12,Mate 60 / HarmonyOS NEXT,debug 覆盖安装,数据保留)**。

| 项 | 读数 |
|---|---|
| 进度 | 同一张 4×4 卡,间隔 8 秒两张截图:`1:06:45 / 1:20:44` → `1:06:55 / 1:20:44`,进度条可见前移 |
| 播放键 | `widgetToggle → 已交给播放器` → `state=paused` → `卡片播放态 → 暂停`;图标翻回 ▶,封面不重建 |
| 切换上下文 | 冷启动日志 `[Player] 上下文补全 ctx=50@1 feed='https://feed.xyzfm.space'`,随后 `restore cur='83. …' ctx=50@1`;落盘 42 条(±40 窗口)、`contextIndex=1` |
| 下一集 | 卡片点 ▶\| :`widgetNext` → `[Player] 播放 "82. 中国好美护，为何还没在欧洲火起来？" generation=2` |
| 上一集 | 卡片点 \|◀ :`widgetPrev` → `[Player] 播放 "83. 打造一个社群品牌，先让一部分人特别爱你"` `resume=4000486ms`(回到原来位置) |
| 单元测试 | `hvigorw test` 45 条,`Failure: 0, Error: 0` |
| **未覆盖** | 按下瞬间系统整卡 0.95 缩放仍在(第三方无开关);2×2 / 2×4 两档的上下集只走了代码路径,没上桌面逐档复验;空态(无历史)下按键隐藏仍未验 |

**教训 / 可复用的规律**。

① **刷新节奏要与可感知的变化配对**:时间行按秒读,推送就必须到秒级;百分比按 1% 展示,
   推送间隔就得让 1% 的那一步看起来像在走。只改一头(更密的推送 / 更细的百分比)都救不回来。
② **"整个组件在动"先拆成"平台的"和"我们的"**。判断法:同一张封面、连续两次更新各截一帧,
   两张图里封面区域应当逐像素一致;不一致说明我们换了图片键(或重排了布局),一致而按下仍缩,
   那是平台按压回弹 —— **这条改不动,别把它当自己的 bug 去修**,写进文档交代清楚即可。
   本条的证据链要同时有"我们的卡"和"系统另一种卡":备忘录卡同样缩、非 Form Kit 的原生卡不缩,
   才能排除"渲染异常"。
③ **数据 bug 的症状会延迟**:单集上下文下起播、暂停、封面全正常,只有按上下集才暴露。
   验收不能只看"键看起来是亮的",要落到重启后的 `playback_state.json` 里数 `context` 长度。
④ **`restoreFromState` 里 `this.current` 还是 null**(要到最后的 `startEpisode` 才赋值)。
   任何"按当前集补全"的钩子都必须显式传入那一集,否则会静默跳过 —— 第一版就是这么白补的。
⑤ 补上下文是**读本地缓存**的动作,不是"顺手刷一下 RSS":一次按键不该产生网络请求与等待,
   多集上下文也永远不替换(用户点开列表选的那一列就是答案)。
### H268. 点桌面卡片先进首页、再跳播放页

**现象**。2026-11-12,用户报「点击桌面组件,不是直接跳进去播放详情页,而是先进首页,再跳转播放详情页」。
冷启动(应用没在跑)最明显:点卡片后先看到一整套首页,再滑进播放页;热启动稍轻但同样能看出首页那一帧。

**根因(两条)**。

① **首页被画出来了才导航**。`openPlayerIfRequested` 在 `aboutToAppear` 里跑,而 `Navigation` 还没挂好,
   `pushPathByName` 会被丢掉,所以原代码 `setTimeout(..., 100)`;这 100ms 里首页已经上屏。
   而且 push **带动画**,首页会在下层滑走 —— 一眼就看出"先有首页"。

② **冷启动时意图被静默吞掉**。日志实测(`[State] 启动读回播放态` → `[Player] restore …` 之后):
   `player.current` 仍是 null —— `startEpisode` 走 Promise 链异步装载,`current` 要到里面才赋值。
   原代码 `if (this.player.current === null) return;` 于是直接放弃;而且它**先把 `widgetOpen` 清成 0**,
   这一格意图就永久丢了。用户看到的就是"停在首页"。

**修法**。

1. **判据换成盘上有没有可恢复的会话**(`AppContainer.get().playbackState.snapshot.current`,
   `boot()` 里已同步读回),而不是内存里的 `player.current`;有会话就短期轮询等 `current` 落到手
   (100ms × 最多 30 次),到时再 push。真·空态卡片(盘上也没有)照旧留在首页。
2. **盖住过渡**:`widgetBootCover` 从请求那一刻起盖一层与页面同色的不透明层(吃事件),
   push 后再留 320ms 才揭开;push 用 `pushPathByName('player', null, false)` 取消动画。
3. 意图只在**真正开始导航**时消费(`widgetOpen = 0`),并加 `widgetOpenPending` 防重复。

**验收(2026-11-12,Mate 60 / HarmonyOS NEXT,debug 覆盖安装)**。

| 项 | 读数 |
|---|---|
| 冷启动 | `aa force-stop` 后点卡片封面:`[UI] 卡片要求进播放页 cur=恢复中` → `push 完成 size=1`(约 600ms 后),截图直接是播放页 |
| 过渡帧 | 点完立刻截图拿到的是**系统启动图**(应用图标),不是首页 —— 首页那一帧被盖层挡住,没有被画出来 |
| 热启动 | 应用在后台时点卡片:`cur=已就绪` → 100ms 后 `push 完成 size=1`,截图直接是播放页 |
| 与原行为差异 | 之前:首页 → 滑入播放页;现在:启动图 → 播放页(无滑动转场) |
| **未覆盖** | 空态卡片(盘上没有会话)点封面仍会留在首页,但会先盖 3 秒再揭开(本轮没清历史复现);从播放页再点卡片会再 push 一层,未加"已在播放页就不 push"的判空 |

**教训 / 可复用的规律**。

① **"有没有会话"要问落盘的那份,不要问内存里的 `current`** —— 恢复链路是异步的,
   `restore` 的日志已经打出来、`current` 仍可能是 null。用错判据的后果不是报错,是意图被静默吞掉。
② **需要等组件树就绪的导航,等待期必须有不透明占位**;否则等待本身会把"不该看到的那一页"画出来。
   占位还要配套**取消转场动画**,否则底层页面会在动画里露馅。
③ 一次性意图(卡片点击、外部打开链接)要**消费在真正执行的那一刻**;先清零再检查条件,
   条件不满足时意图就没了 —— 这个形状以后还会遇到。
### H269. 从卡片进的播放页「返回先回首页」、按键仍整卡动、「继续收听」小字没意义

**现象**。2026-11-12,紧接 H268 之后用户又报三条(都是鸿蒙服务卡片):
① 「点击桌面组件,直接跳进去播放详情页,但是返回还是先返回首页,再退出 App,不是直接退出 App」;
② 「点击桌面组件上的播放、上一首、下一首按钮,还是整个卡片都动了」,并给了退路:
   「应该点哪个按钮,哪个按钮动,如果实在实现不了,干脆就都别动」;
③ 「桌面组件上『继续收听』四个字似乎没什么意义」。

**根因(三条,彼此独立)**。

① **返回走的是 NavDestination 的默认 pop**。卡片打开时 `player` 是 **push 在首页之上**的一层
   (`Navigation(this.stack)` 的根内容是首页),系统返回与页内「下折角」都只是 `stack.pop()`
   —— 首页从来没有被销毁,pop 回去当然会露出来,用户得按第二次才退出。
   而且当时不区分"从卡片来"与"应用内展开",后者必须保留 pop 的语义(迷你条展开就该收起)。

② **上一轮只修了我们的一半,另一半仍在**。H267 把 `memory://` 的键改成"同一张封面复用",
   但 `WidgetFormBuilder.build` **仍然每次更新都带一份 `formImages`** —— 系统拿到图片数据
   就会重新读一遍/解码一次。5 秒一推、按一次键也推,于是封面每次都闪。
   平台那层 Form Kit 0.95 按压缩放(见 H267)第三方关不掉,**能改的只有我们自己这一层**:
   同一张封面只送一次图片数据,之后只送同一个 `memory://` 键。

③ **「继续收听」是卡片脸上的固定小字**,与卡片名(桌面卡片中心里的「余音 · 继续收听」)
   重复,内容上也不带信息;2×2 那一档最缺高度,它还占一整行。

**修法**。

1. **返回语义按"用户有没有自己的页面栈"分**:`Index` 记 `playerFromWidget`,从卡片 push 前置真;
   `closePlayer()` 里:卡片来的**且播放页是唯一一层**(`stack.size() <= 1`)→ `exitApp()`;
   否则照旧 pop(从频道详情热启动点卡片、应用内迷你条展开,都不该被丢掉)。
   页内折叠按钮(`onBack`)与系统返回(NavDestination `.onBackPressed`,返回 true = 已消费)
   都走这一扇门。
2. **播放页已在栈顶时不重复入栈**:卡片被连点、或先按迷你条展开再点卡片,
   `getAllPathName()` 末位是 `player` 就只补"从卡片来"的语义,不再 push 一层(H268 的未覆盖项)。
3. **封面数据只交付一次**:`WidgetFormBuilder` 的键由封面 URL 算出来(`keyFor`,djb2 + 长度),
   两个进程、两次启动都得到同一个键;另记本进程 `lastSentKey`,相同键不再附 `formImages`。
   只有"封面换了 / 本进程还没送过 / 表单刚创建(`onAddForm` 传 `forceImage=true`)"才带图片数据。
   `updateForm` 是增量合并,不带 `formImages` 时卡片沿用已解码的那张。
   送图时打一条 `[Widget] 封面数据送出 key=…`,5 秒一次的更新不会刷屏,排障时一眼能数。
4. **删掉卡片脸上的「继续收听」**:`WidgetCard` 的 `labelText` 与两处调用、`ConfigKeys.LABEL`、
   `WidgetFormFields.label`、五语种资源里的 `widget_continue` 一起删(JSON 用严格 `json.load` 验过)。

**验收(2026-11-12,Mate 60 / HarmonyOS NEXT,debug 覆盖安装,数据保留)**。

| 项 | 读数 |
|---|---|
| 冷启动进卡片 | 启动前 `pidof` 为空 → 点封面后 `pid=40185`,截图直接是播放页 |
| 折叠箭头退出 | 点左上「下折角」:`[App] 退出` → `Ability state trtminated`,`pidof` 为空,截图回到桌面(卡片页) |
| 系统返回退出 | 热启动进播放页后按系统返回:同样 `[App] 退出` + 进程被杀 + 桌面截图,**没有经过首页** |
| 应用内返回不变 | 迷你条展开播放页 → 系统返回:回到首页,`pid=40871` 仍存活 |
| 已在播放页再点卡片 | 日志 `卡片要求进播放页,但播放页已在栈顶,不重复入栈`;随后返回直接退出 |
| 封面只送一次 | 冷启动后 `封面数据送出 key=art_16x4a2j_53` 共 **1** 次;播放 9 秒(多次 5 秒推送)再点卡片暂停,仍是 **1** 次 |
| 封面没丢 | 跳过 `formImages` 的连续推送下:时间 `1:15:19` → `1:15:39` → `1:15:59`,封面始终在位;暂停后图标翻 ▶ |
| 「继续收听」 | 2×4 卡面已无这四个字,标题从第一行开始 |
| 单元测试 | `hvigorw test` 45 条,`Failure: 0, Error: 0` |
| **未覆盖** | 2×2 / 4×4 两档只走了代码路径(同两个 builder,删的是一行文本),没有逐个上桌面看;平台 0.95 按压缩放仍在,第三方关不掉;空态卡片未清历史复验 |

**教训 / 可复用的规律**。

① **"返回该退出"看的是栈里有没有用户建的页面,不是冷/热启动标记**。冷启动只是个代理指标,
   热启动同样可能从首页点卡片;而"先按迷你条再点卡片"又会让播放页下面正好压着首页。
   判据写成 `stack.size()`,三种情形就都对了。**同时要把系统返回和页内按钮接到同一个出口**,
   只改其中一条会留下"手势退得对、点按钮退得不对"这种半修状态。
② **平台的动效改不掉,就只保证"我们自己不额外动"**,并用可数的日志证明:
   同一张封面全生命周期只出现一次 `封面数据送出`,比"看起来不闪了"可靠。
③ **稳定键还不够,图片数据也要只送一次**。键不变只是让系统肯复用,但每次都递一份
   `formImages` 仍会触发重读 —— H267 只修了前者,本条补上后者。
④ **卡片脸上的固定小字通常是噪音**:卡片名已经在卡片中心说清"这是什么",
   脸上再写一遍既重复又吃空间;2×2 的每一行都要拿来放标题/频道/进度。
⑤ 删一个字段是**跨层**动作:卡片、数据契约、构建器、五语种资源都要同时删;
   只删界面会留下"永远读不到的死字段",下次改的人还以为它在用。
### H270. `@MainActor` 类型的默认参数编译不过,而「构建成功」的通知是假的:管道吃掉了退出码

**现象**。2026-11-12,给局域网同步补删除墓碑时新写 `Sync/LanSyncTombstones.swift`,
Android 侧编译一次过,macOS `swift build -c release` 却报 **4 条同一形状的错误**:

```
LanSyncTombstones.swift:43:76: error: call to main actor-isolated static method 'nowMs()'
    in a synchronous nonisolated context [#ActorIsolatedCall]
```

43 / 62 / 79 / 91 四处,全部是 `record / merge / ids / snapshot` 的
`now: Double = Self.nowMs()` 默认参数。同时**后台任务的完成通知写着 exit 0**,
输出末尾是 `error: Build failed` —— 两者矛盾,而一开始只 `tail -30`,
真正的诊断行被切掉了,只看见构建命令把 `LanSyncTombstones.swift` 列进了输入。

**根因(两条,彼此独立)**。

① **默认参数表达式在调用侧求值,而调用侧不继承被调类型的主线程隔离。**
   把 `enum` 标成 `@MainActor` 之后,`static func nowMs()` 成了主线程隔离成员;
   默认参数 `= Self.nowMs()` 不被当作"在 `record` 体里执行",编译器按**非隔离上下文**判它,
   于是报 `#ActorIsolatedCall`。函数体里同样调 `nowMs()` 不会报(体是隔离的),
   只有签名里的默认值报 —— 所以错误位置看起来"在类型声明上",容易误以为整个文件隔离配置错了。

② **管道的退出码是最后一个命令的。** 当时的命令是 `swift build ... 2>&1 | tail -30`,
   `$?` 取的是 `tail` 的状态,构建失败也照样 0。**这与 H206 那条「空 stdout 的第三个来源」
   是同一类错误的另一面**:那边是"没跑也算 0",这边是"跑失败了也算 0"。
   本机 shell 是 zsh,`echo ${PIPESTATUS[0]}` 直接输出**空串**(bash 才有),不能拿它兜底。

**修法**。

1. 把时间源标成非隔离:`nonisolated private static func nowMs() -> Double`
   —— 它只读 `Date()`,不碰账本状态,本就不需要主线程。
   (另一条路是去掉四个方法的默认参数、由调用方传时间,但那样每个调用点都要改写,
   而"可注入时间"本来就是给单测留的口子。)
2. 报构建结果**不以管道末尾为准**:要么不带管道跑一次,要么 `grep -c 'error:'` 单独判,
   要么读编译产物的 mtime。文档与提交信息里的"exit 0"必须是**构建命令自己的**退出码。

**验收(2026-11-12)**。修后 `swift build -c release` → `Build complete! (0.14秒)`;
`--product ReverbWidget` 同过;`swift test` 61 条 0 失败(含新增的 2 条归一化判据);
iOS 编译门 7 条全过;Android `:app:testReleaseUnitTest` 80 条 0 失败。

**教训 / 可复用的规律**。

① **`@MainActor` 只该给"真的必须主线程"的东西。** 账本本身是纯数据 + 文件读写,
   标主线程是为了匹配 App 的调用点;一旦这样标了,**所有默认参数、`static let` 初始化里的调用
   都会被当成非隔离**,要么标 `nonisolated`,要么别放在默认参数里。新写这类小工具时,
   先只给它需要隔离的那几个入口函数标 `@MainActor`,而不是整个类型。
② **"通知说成功"不是证据。** 判构建/测试是否通过,只能看那条命令自己的退出码或它打印的结论行;
   带管道的命令要么显式取首个状态(bash 的 `PIPESTATUS`),要么把筛选和判定分成两次运行。
   本仓库已经栽过一次"空输出也算 0"(H156/H206),这是第二次,形状不同、原因是同一个:
   **别让中间那个命令替被验命令发言。**
③ **错误行被 `tail` 切掉时,先按 `error:` 筛一次再谈根因。** 这一次四条错误位置在第 43 行,
   而被截断的那段只剩"编译命令 + 失败"两行,差点被当成"新文件没进 target"。
### H271. Android 桌面小组件在 5 列桌面上最宽只能拉到 4 列:`maxResizeWidth` 被**所有 profile 的最小值**按死

**现象**。2026-11-13,用户反馈「Android 的桌面组件横向似乎无法全屏」。
Pixel 3(Android 12 / API 31,5×5 桌面)上长按卡片进入缩放态,左右两侧都有手柄,
但把右手柄一路拖到屏幕右边,卡片只多出一列就停住;左手柄在 4 列状态下往左拖**完全不动**,
往右拖(缩小)正常。`dumpsys activity top` 里读到的落位是 `cell(1,1) span(4,2)` —— 桌面 5 列,卡片最多 4 列。

**根因**。上限不是 `maxResizeWidth="500dp"` 直接换算出来的,而是 Launcher3
(`LauncherAppWidgetProviderInfo.initSpans`)这样算:

```java
int maxSpanX = idp.numColumns;                       // 5
for (DeviceProfile dp : idp.supportedProfiles) {     // 竖屏 **和横屏** 都在里面
    maxSpanX = Math.min(maxSpanX, getSpanX(localPadding, maxResizeWidth, ...));
}
private int getSpanX(Rect pad, int width, int spacing, float cellWidth) {
    return Math.max(1, (int) Math.ceil((width + pad.left + pad.right + spacing) / (cellWidth + spacing)));
}
```

- 500dp 在 440dpi 下 = **1375px**;
- 本机竖屏 `getCellSize().x` = **201px** → `ceil(1375/201)` = 7,竖屏自己够 7 列;
- 但横屏 cell 是 **≈423px**(2160px 宽、5 列、左右各 8dp 边距) → `ceil(1375/423)` = **4**;
- `supportedProfiles` 取的是**所有方向的最小值**,于是竖屏也被封在 4 列。

`AppWidgetResizeFrame` 用的是同一份 `info.maxSpanX`(`mMaxHSpan`),所以手柄拖到头就停 ——
**不是手势没抓到,是上限本来就是 4**。实测时还踩过一次"拖了没变化"的假象:起点离手柄圆心 50px,
落在触摸区外;手柄的有效触摸半径约 24px,起点要压在圆心附近。

**修法**。`android/app/src/main/res/xml/reverb_widget_info.xml` 把 `maxResizeWidth` 抬到
`1000dp`(横屏 5 列至少需要 `4×423px = 1692px = 615dp`,1000dp 留余量,同时仍被桌面列数封顶)。
`maxResizeHeight` 保持 `500dp`:**竖屏**已够 5 行(`ceil(1375/306)=5`),而工作区实际只容 4 行(第 0 行是日期/天气)。

**验收(2026-11-13,Pixel 3 覆盖安装)**。

- `aapt2 dump xmltree dist/reverb.apk --file res/8_.xml` 读回 `maxResizeWidth=1000.000000dp`
  (发布包里资源路径被缩短成 `res/8_.xml`,不能按原文件名找)。
- 长按卡片 → 左手柄从 `x=256` 拖到 `x=30`:卡片变成 `x≈55..1025`(5 列);
  `dumpsys activity top -a com.google.android.apps.nexuslauncher` 读回 `cell(0,1) span(5,4)`;
  再把下方手柄收回到两行,落位 `cell(0,1) span(5,2)` —— 整宽、2 行,`widget_medium` 排版,封面/标题/进度全部铺满。
- 缩放期间的像素判据:手柄圆心就是卡片边框;本轮用截图里"白点 x 坐标"量跨度,比眼睛看着估准。

**教训 / 可复用的规律**。

① **「dp 上限」是按所有 profile 取最小值的**,而横屏的 cell 比竖屏宽一倍多 ——
   任何"最多几格"的推算都要用**最坏的那个 profile**,不是当前屏幕上看到的那一个。
   同一形状也适用于 `minSpanX`(取最大值)与高度方向。
② **手柄拖不动时先怀疑上限,再怀疑手势。** 判据:左手柄"往左不动、往右能动"= 已在上限;
   两侧都不动 = 手势没落在触摸区(圆心 ±24px)。
③ 验收要用 launcher 自己的落位读数(`dumpsys activity top` 里的 `cell(x,y) span(w,h)`),
   不要用"卡面看起来变宽了":卡片内部有 `padding`,边界差十几像素,截图目测量出来的列数会差一格。
### H272. 鸿蒙 release 闸门偶发报「最终包里没有模型」: `grep -q` 提前关管道 + `pipefail` = 假阴性

**现象**。2026-11-13 给 1.0.8 重打鸿蒙发布包,`build-release.sh` 第一次跑 exit 1,报:

```
✗ 最终包里没有 sensevoice/model.int8.onnx —— 磁盘上有但没被打进 hap,本机转写会在手机上失败。
```

而那份 hap 是**本次刚构建完的**,解包能看到模型:嵌套的 `entry-default.hap` 281,095,376 B,
`resources/rawfile/sensevoice/model.int8.onnx` 239,233,841 B 就在里面。**原样重跑,第二次 exit 0。**

**根因**。闸门当时写成:

```bash
if ! unzip -l "$HAP" 2>/dev/null | grep -q "$f"; then ... exit 1; fi
```

脚本头是 `set -euo pipefail`。`grep -q` **一命中就退出并关掉管道读端**,而 `unzip` 还在继续
往 stdout 写条目清单 —— 写一个已关闭的管道会吃到 **SIGPIPE**,退出码 141;`pipefail` 取管道里
第一个非零状态 ⇒ 整条 `if` 判为"失败" ⇒ 明明找到了,却被报成"没找到"。
模型名在清单里靠近末尾,`grep` 命中的时刻离 `unzip` 写完有多近,决定了这次闪不闪 ——
这就是"第二次又自己过了"的原因。

**实测复现**:同一份 hap 把这行空跑 40 次,**4 次失败(rc=141)**,其余 36 次 0。
比率不高,但发布闸门只要在真跑时闪一次,就会把人带去查一个不存在的打包问题(这次就去查了
`rawfile` 目录层级与 `build-profile` 的 resources 配置,全是白查)。

**修法**。清单先落文件,再对**文件** grep —— 没有管道,就没有这个竞态;
同时把"读不出清单"和"清单里没有"拆成两种报法(`unzip` 自己的退出码单独判):

```bash
HAP_LIST="$BUILD_TMP/hap.list"
if ! unzip -l "$HAP" > "$HAP_LIST" 2>/dev/null; then
  echo "✗ 读不出 hap 的条目清单 —— 这是解包工具或包结构的问题,不是「没有模型」。"
  exit 1
fi
for f in sensevoice/model.int8.onnx sensevoice/tokens.txt; do
  if ! grep -q "$f" "$HAP_LIST"; then
    echo "✗ 最终包里没有 $f —— 磁盘上有但没被打进 hap,本机转写会在手机上失败。"
    exit 1
  fi
done
```

**同类点**:`shared/guide/make-guide.sh` 第 29 行

```bash
say -v '?' | grep -q "^${VOICE} " || { echo "✗ 系统里没有 ${VOICE} 这个语音…"; exit 1; }
```

同一个形状(生产者可能写不完就被关管道)。它排在最前面的 `^Tingting ` 命中得太早、`say -v '?'
的输出也短,至今没闪,但按同一口径改成不经过管道的写法(here-string):检查的是**字符串**而不是流,
`grep` 没有"读端被关"的时机。

**验收(2026-11-13)**。修后 `DEVECO_SDK_HOME=… ./build-release.sh` exit 0,产物
`dist/reverb.app` / `reverb-unsigned.app` / `reverb-symbol.zip` 三件齐;解包核对沿用旧口径
(模型与词表都在嵌套 hap 内、`libs/arm64-v8a` 两个 `.so`、无 `debugKey`)全过。

**教训 / 可复用的规律**。

① **`grep -q` / `head -1` 这类"命中即退出"的消费者,在 `pipefail` 下会制造假阴性。**
   要么把生产者输出落文件再查,要么用 `grep -c`(读完全部输入),要么显式接住 141 并区分
   "命中"与"没命中"。这条与 H206 的「三种空 stdout」、H270 的「管道吃掉退出码」是同一个母题:
   **管道里的每一段都可能替另一段发言,而且两个方向都会错** —— 那边是失败被读成 0,
   这边是成功被读成失败。
② **发布闸门的两类失败必须分开报**:读不出清单(工具/包结构)vs 清单里没有目标文件(打包漏了)。
   合成一句"没有模型",会把一次解包工具问题变成一次假的打包事故,排查方向整个错掉。
③ **"一次失败一次成功"不是偶发环境问题,是竞态。** 见到这种形状,先把那条命令空跑几十次量比率,
   再谈根因;不要归因给"机器忙"。
### H273. 鸿蒙局域网同步发起方一律报 `build context fail.`:HKDF 的 spec 要写**基名**,不是 `createKdf` 那个串

**现象**。2026-11-13 鸿蒙端(Mate 60)第一次真机发起配对的同一秒,界面回「失败 4:build context fail.」,
hilog 里是三行连续的:

```
E C02F0A/com.yuyin.reverb/HCF:     JsKdfGenerateSecret[717]: build context fail.
E A0E0B0/com.yuyin.reverb/Reverb:  [LanSync] 会话异常:build context fail.
W A0E0B0/com.yuyin.reverb/Reverb:  [LanSync] 失败 4:build context fail.
```

Android 那一侧没有报错(它只等到一条断开的连接)。**两端都监听成功、发现也正常**
(`发现 Pixel 3@192.168.6.228:47820`),所以第一反应都在查网络、查权限、查包名。

**根因**。键派生那一段写成了:

```ts
const kdf = cryptoFramework.createKdf('HKDF|SHA256');
const spec: cryptoFramework.HKDFSpec = {
  algName: 'HKDF|SHA256',   // ✗
  key: ikm, salt: salt, info: …, keySize: length
};
```

`createKdf` 要**带摘要的完整名**(`'HKDF|SHA256'`),但 `HKDFSpec.algName` 要的是**基名 `'HKDF'`** ——
与 PBKDF2 的写法一致(`createKdf('PBKDF2|SHA256')` + `algName: 'PBKDF2'`)。
写成完整名时系统在 `HcfKdfCtxBuild` 里建上下文就失败,抛上来的只有一句
`build context fail.` —— **不含字段名,也不会说"algName 不对"**。

**修法**(`harmony/entry/src/main/ets/sync/LanSyncCrypto.ets`):

```ts
const spec: cryptoFramework.HKDFSpec = {
  algName: 'HKDF',   // 只写基名;写成 'HKDF|SHA256' 会在 JsKdfGenerateSecret 里 build context fail.(H273)
  …
};
```

重新 `assembleHap` + `install-device.sh`(覆盖安装,数据保留)。

**验收(2026-11-13 真机)**。改后 Harmony 发起 → Android:
两端六位码一致(`487378`)、两边确认后各报自己的新增条数(鸿蒙 1/0/0/0/2/2,Android 6/1/2/0/17/9);
再跑一轮两端都报「没有新增内容」。同一轮里在鸿蒙退订一条、再同步,
Android 的 `subscriptions.json` 从 7 条降到 6 条且 `sync_tombstones.json` 留下对端那条删除记录 ——
说明这条 `build context fail.` 之后的整条链路(ECDH→HKDF→SAS→AES-GCM→合并)都是通的。

**教训 / 可复用的规律**。

① **同一个算法常常有两个名字:创建时一个、spec 里一个。** 见到 `createXxx('A|B')` 这种形状,
   先确认它的 spec 字段要的是 `A` 还是 `A|B` —— 两件事不是同一个字符串。
② **"build context fail." 这类不含字段名的 native 报错,要在最近一次调用的参数形状上二分**,
   不要去查网络/包名/权限。这一次的错误串里连 `KDF` 都没出现,`HCF` 这个 tag 是唯一线索。
③ **它只能被真机配对抓到**:编译门、单测、面板打开都到不了这一行代码 ——
   面板显示监听成功、地址正常,看上去一切就绪。换端移植加密代码时,**真机握手是唯一验收**。
### H274. Android 资源串的裸撇号:`XML 合法` ≠ `aapt2 合法`,我自己的校验脚本给了假通过

**现象**。2026-11-13 改完全部五语的隐私同意文案后例行体检:
Python 的 XML 解析全过、`plutil -lint`(Apple 侧)全过,于是继续打 debug 包 ——
`./gradlew :app:assembleDebug` 在 `:app:mergeDebugResources` 直接失败:

```
values-en/strings.xml:461:4: Failed to flatten XML for resource 'privacy_consent_lan' with error: Invalid unicode escape sequence in string
values-en/strings.xml:461:4: string/privacy_consent_lan does not contain a valid string resource.
```

而这条串里**没有任何 `\u` 转义**。单跑 `aapt2 compile` 才给出真话:

```
error: unescaped apostrophe in string
"… A deletion record takes precedence over the other device's data: …"
```

**根因**。Android 资源字符串里的**裸撇号**必须写成 `\'`(或整串用双引号包起来);
它是 aapt2 在 flatten 阶段的规则,**XML 本身完全合法** —— XML 解析器不会、也不该管这件事。
报错文案里的 `Invalid unicode escape sequence` 与 `461` 都不是准的:那一行在源文件里是 463
(aapt2 报的是合并后的行号),而"unicode escape"指的是它把 `'` 当成需要转义的字符在解析。

**修法**。把该处改成 `device\'s`,然后**用真正的消费者验**,不是用格式解析器验:

```bash
A2="$SDK/build-tools/36.0.0/aapt2"
for d in values values-en values-es values-fr values-zh-rTW; do
  "$A2" compile "app/src/main/res/$d/strings.xml" -o /tmp/o.zip || echo "✗ $d"
done
```

**验收**。五个语种逐个 `aapt2 compile` 全 0 错误,`:app:assembleDebug` 重建 exit 0,装机后
局域网同步弹窗与新同意页文案都按新版本上屏。

**教训 / 可复用的规律**。

① **校验要用真正的消费者。** XML 解析、"看起来是合法 JSON/XML" 只能证明格式,证明不了资源编译器会接受;
   Android 资源跑 `aapt2 compile`、鸿蒙资源跑严格 `json.load`(它比 restool 更早报行列号)、
   法语那类撇号在 XML 里写 `\'`、在 JSON 里写裸 `'`(硬规矩 5 已记)。
② **aapt2 报的行号是合并后的行号**,按它去 sed 源文件会改错行;用 `grep -n` 按资源名定位。
③ 同一母题:**验收工具本身也会撒谎** —— 与 H272 的 `grep -q` 假阴性、H206 的空 stdout 是同一族。
   一个"全过了"的体检,必须先问一句"它真的检查了这件事吗"。
### H275. 鸿蒙同步面板「取消 / 一致,开始同步」点不动:点击区只有文字那一行(46 px)

**现象**。2026-11-13 用户反馈:鸿蒙「局域网同步」的「取消」「一致,开始同步」点不动,
而同一屏的输入框、设备行都正常。真机上表现为"有时点得动、有时没反应",
越急越点不中 —— 看起来像状态机卡住或按钮没绑定。

**根因**。`onClick` 直接挂在 `Text` 上,**命中区就是文字字形框**。`uitest dumpLayout` 读出来:

```
Text '取消' [589,1671][668,1717]          ← 高 46 px(≈18vp)
Row  '…'   [544,1626][713,1762]           ← 文字所在的行
```

配对态的遮罩是**锁住的**(`locked()` 为真时点外面不关框,见该文件头注),
所以手指落在字的上下几像素就落到遮罩上,表现就是"按了没反应"。
同一屏的输入框和设备行没事,只因为它们的节点本来就比一行字高。

**修法**。按钮收进一个 `@Builder`:`Row{ Text }.padding(上下左右 14vp).onClick(...)`,
行高约 46vp,与 Android 侧 Material `TextButton` 自带的 48dp 基本对齐;
`enabled=false` 时置灰并吞掉点击(手动地址为空时的「连接」)。同一处顺带补了
「点下面的设备即可配对」提示与「连接」置灰(用户反馈的第 3、4 条)。

**验收(真机 Mate 60)**。① 按 `Row` 的下边缘点(离字心 38 px、明显在字形外),
「取消」「关闭」都能生效;② 两端六位码一致后各点一次「一致,开始同步」,两侧都显示「同步完成」。
注意 **`dumpLayout` 报的仍是 `Text` 节点的 46 px** —— padding 在祖先 `Row` 上,
拿这个数当"没修好"的判据会误判;要读 `Row` 的 bounds,或者直接做功能点击。

**教训 / 可复用的规律**。

① **看得见的文字 ≠ 可点范围。** 触摸目标要 ≥48dp,`Text().onClick` 在 ArkUI 里只有一行字高;
   Android 的 `TextButton` 自带内边距,迁过来时容易只搬文字、忘了搬命中区。
② **`uitest` 的 bounds 是节点的,不是父级的。** padding 挂在 `Row` 上时,`Text` 依旧只报字形框;
   判定"没修好"之前先确认读数的是哪一层。
③ 遮罩锁定的弹窗里,"点不动"与"没反应"很难靠现象区分 ——
   先导出布局看点击区高度,再去怀疑状态机。
④ 配对确认是**两端各点一次**:只点一端会看着像卡在核对页,30 秒后报「连接已结束」;
   那不是按钮坏了(协议流程见 `LanSyncSession`)。
### H276. Android 同网段永远发现不了鸿蒙:`mdnssd` 收不到组播,一把 `MulticastLock` 就够

**现象**。2026-11-13,Android(Pixel 3)与鸿蒙(Mate 60)在同一 Wi-Fi(`192.168.6.228` ↔ `.196`),
鸿蒙面板能列出 Pixel,Android 的「附近的设备」永远为空;`LanQuDiscovery` 也只报「QU 发现 0 台」。
两边互相 `ping` 都通,手动填地址配对一切正常 —— 只有"自动发现"坏在一个方向上。

**根因**。Mac 侧抓包(`224.0.0.251:5353`)给出两条事实:
① 鸿蒙对 `_reverb._tcp` 查询的应答是**正常的**(PTR + SRV + TXT + A 齐全),它对组播查询也回单播;
② Android 的 `mdnssd` **既不发查询、也不回应答**,日志里只有自己那条 `SERVICE_FOUND`。
Wi-Fi 驱动在未持有 `WifiManager.MulticastLock` 时会过滤组播帧;系统 NSD 本应自己持这把锁,
但在这台 Pixel 3 上显然没把过滤关掉。QU 通道同样受害:它虽然只收单播,
但查询帧是组播发出的,系统不转发回本机 `mdnssd`,对端也就不知道该给谁单播。

**修法**。`LanSyncDiscovery` 在面板打开期间持一把 `MulticastLock`
(`CHANGE_WIFI_MULTICAST_STATE` 是 normal 权限,无运行时弹窗),`stop()` 里释放;
`setReferenceCounted(false)` 免得重复 acquire 计数。清单条目与理由见 `AndroidManifest.xml`。
锁是**设备级**开关,不是 socket 级 —— 旁证:同一台机器上另一个旧进程(没这行代码)
在锁被持有时也一起看见了鸿蒙。

**验收(2026-11-13,真机)**。① `adb logcat`:`MulticastLock 已持有` 之后 **0.7 秒**
出现 `发现 HUAWEI Mate 60 192.168.6.196:47820`;② 两端面板互列,QU 从「0 台」变成
「1 台:Pixel 3@…」(mdnssd 收到组播帧后开始按标准 DNS-SD 应答);
③ 点对方 → 两端配对码一致 → 各点一次确认 → 两侧都显示「同步完成 / 两端已经一致」;
④ 关掉面板后锁释放,日志里不再有发现记录。

**教训 / 可复用的规律**。

① **"系统 API 负责这件事" ≠ "在这台设备上负责了"。** `NsdManager` 文档上确实会处理组播,
   但驱动过滤是设备/ROM 相关的;判据只能是抓包 + 日志 + 双向列表,不是 API 文档。
② 加一把锁之前先确认**谁会受益**:MulticastLock 是设备级,一旦持有,
   系统 NSD 与自己写的 QU 通道会一起恢复 —— 所以先修锁,别急着再发明一种信标协议。
③ 抓包要**同时看两个方向**:只看到"鸿蒙不回"会误判成鸿蒙的问题;
   看到"Android 压根不问"才指向接收侧过滤。
④ 验收要落到"两端列表 + 实际配对",不能停在"日志里有一条发现" ——
   发现成功但配对失败,和"没发现"是两回事。
### H277. 鸿蒙同步面板的「连接」永远灰:状态被当 @Builder 按值参数传了一次

**现象**。2026-11-13 夜验手动地址兜底:鸿蒙面板的 `TextInput` 里明明有 `192.168.6.228`
(`uitest dumpLayout` 里文字在、光标在),右侧「连接」始终是 38% 透明度的灰、点了没有任何反应;
Android 同场景输入后立刻变亮可点。这不是渲染慢 —— 等十秒再 dump 还是灰的。

**根因**。那颗按钮当时走的是共用 `@Builder actionButton(label, color, enabled, onTap)`,
调用点写 `this.manual.trim().length > 0` 算 `enabled`。ArkUI V1 的 `@Builder` 参数是**按值**的:
第一次进入 `listeningBody` 时 `manual` 还是空串,`enabled` 就在那次求值里冻成 `false`;
之后 `@State manual` 变化只让外层重跑,`@Builder` 的形参不会重新求值 ——
而 `onClick` 里恰好有 `if (enabled) onTap()` 这一层闸,于是"看起来是灰的、点也不响"。
同一族的坑见 H6 / H19 / H27 / H29,这次只是换成了布尔量、症状是"按钮没反应"。

**修法**。把这颗按钮从 `actionButton` 里拿出来,在 `listeningBody` 里直接内联 `Text`,
颜色与点击闸都**当场读 `this.manual`**(`listeningBody` 本身随 `@State` 重跑,读到的是最新值)。
常量态的三颗按钮(取消 / 一致 / 关闭)继续用 `actionButton` —— 它们的 `enabled` 恒 `true`,
不经过状态,也就没有这个问题。代码旁注释见 `LanSyncDialog.ets` 的 `listeningBody`。

**验收(2026-11-13,真机 Mate 60)**。重打 debug hap 覆盖安装后:输入前按钮像素为灰;
用 `uinput -K -t '192.168.6.228'` 逐字符输入后按钮变为主色青,点击立即进入 CONNECTING;
随后与 Pixel 3 完成配对与同步(见 FEATURES「手动地址兜底与临时密钥补验」)。

**教训 / 可复用的规律**。

① **"值传进 @Builder" = 拍一张快照。** 只要参数依赖 `@State`,它就不会跟着变。
   要么在 builder 体内直接读 `this.x`,要么用按引用传参;写在调用点的表达式不算数。
② **别把"状态"和"状态的表现"分两处算。** 颜色读的是最新值、闸门读的是冻结值,
   就会出现"变亮了但点不动"这种更迷惑的形态 —— 这次两者同源,所以现象是"全灰且无反应"。
③ **输入框里有字 ≠ 状态已更新。** `uitest uiInput inputText` 只往输入法通道塞文本,
   不触发 ArkUI 的 `onChange`(2026-11-13 实测,同轮踩到)。真机验这类联动要用
   `uinput -K -t '<text>'` 走键盘驱动,再以按钮颜色 / 可点性作判据。
④ 这类"永远灰"的判据不要用"看起来像灰的"口头描述,拿截图取按钮区域像素或
   `dumpLayout` 的节点属性,改前改后各记一次。
### H278. 配对码每轮都一样:长期身份密钥被当成了会话密钥,注释与文档却在写"每次临时 ECDH"

**现象**。2026-11-13 夜,同一对设备(Pixel 3 ↔ Mate 60)在**不同时间**做了多轮配对,
六位码一直停在 `897 003`(当晚先验手动兜底、再用 release 包复验发现与配对,中间还重启过应用)。
按设计配对码应当是"这一次会话"的证据,每轮都该不同。

**根因**。三端的 `LanSyncIdentity` 都把一对**长期** P-256 密钥写进 `lan_sync.json`
(鸿蒙 / Android / Apple 同构),而 `LanSyncSession.greet` 直接拿这对身份密钥做 ECDH 的 hello。
静态 ECDH ⇒ 共享密钥恒定 ⇒ HKDF 输入恒定 ⇒ SAS 恒定;会话密钥也恒定,
**没有前向保密**。更糟的是代码注释与 ARCHITECTURE / FEATURES 一直写着"每次连接双方临时 ECDH",
文档与实现对不上 —— 这类偏差不会被任何编译门或单测发现,因为每端自己算出来的都"一致"。

**修法(三端同改)**。
- 身份缩到 `{deviceId, name, createdAt}`:`lan_sync.json` 不再有 `publicKey` / `privateKey` 字段;
  旧文件里多出来的字段读时忽略、下次 `persist` 自然消失(身份里没有不可再生的东西)。
- `greet()` 里**现场生成**临时密钥对(鸿蒙 `cryptoFramework`、Android `KeyPairGenerator("EC")`、
  Apple `P256.KeyAgreement.PrivateKey()`),算出共享密钥后不再保留;
  `LanSyncCrypto` 里随之删掉已无人调用的 `encodePrivateKey` / `decodePrivateKey`(三端)。
- 单测同步:`material()` 夹具去掉密钥字段;`LanSyncCryptoTest` 的私钥编解码往返用例删除,
  随机两把钥匙仍可互算共享密钥的用例保留。

**验收(2026-11-13,真机)**。
① 鸿蒙 `hvigorw test`:`Tests run: 45, Failure: 0, Error: 0, Pass: 45`;
   Android `:app:testReleaseUnitTest` 与 `:app:compileReleaseKotlin` exit 0;
   `swift test` 61 条 0 失败;`ios/build-ios.sh` 编译门全过。
② 重打并覆盖安装鸿蒙 hap、重打 Android release 并 `install -r` 后**连续配对两轮**:
   第一轮两端都是 `974 870`,点两次确认后两侧「同步完成 / 两端已经一致」;
   点「再同步一次」再配一轮,两端都是 `020 444`,同样跑完。
   与修复前的 `897 003` 两次读数都不同 —— 这就是"密钥不再跨会话复用"的直接证据。

**教训 / 可复用的规律**。

① **"两端数字一致"证明不了"每次都不一样"。** 一致性判据要跑一次;新鲜性判据必须跨两次
   会话各取一次读数再比。只验一轮,静态密钥和临时密钥长得一模一样。
② **注释/文档写着的安全属性,要回到代码里找它靠什么成立。** 这里三处文档写着"临时 ECDH",
   实现却指向 `identity.privateKey`;review 时 grep 一下"密钥是从哪来的"比读注释有用。
③ **身份(我是谁)与会话密钥(这一次谈什么)必须分开。** 设备 id 要稳定(服务名与去重都靠它),
   密钥要一次性 —— 把两者塞进同一个对象,迟早有人顺手拿来复用。
④ **前向保密不是 ECDH 自带的属性。** ECDH 用长期钥就退化成静态 DH:泄漏一次密钥,
   历史会话全部可解,配对码也失去"这次是新的"的含义。
### H279. 鸿蒙同步面板「行距太挤、完成态标题居中」+ Android「关闭」是主色而鸿蒙是灰

**现象(用户,2026-11-13 装机对比两端)**。同一块「局域网同步」面板:
① 鸿蒙那几行字挤成一团,行与行之间几乎没有缝;
② 「同步完成 / 核对配对码 / 同步失败」这些标题**独自居中**,而正文、按钮都靠左,看着不协调;
③ Android 的「关闭」是主色(青/蓝),鸿蒙是灰。
安卓与 macOS 本来就是整块左对齐,所以这两条都是鸿蒙独有;③ 是 Android 独有。

**根因(三个,互不相干)**。

- **②是 `Column` 的默认对齐,不是标题自己的决定。** ArkUI 的 `Column` 默认 `HorizontalAlign.Center`,
  `Text` 不给宽度时按内容宽度居中;而同一列里的正文行都写了 `.width('100%')`(内容自然左对齐),
  于是只有没写宽的标题、配对码和 IDLE / CONNECTING 那两行 Row 独自居中。
- **①是只搬了字号没搬行高。** Android 侧 Material 3 的 `bodyMedium` 自带 20/14 ≈ 1.43 的行高,
  鸿蒙这边 `fontSize(TypeScale.body)` 只取字号,`Text` 默认行距紧贴字身。`theme/Theme.ets` 里
  早就备着 `LineHeight`(body 1.43 / bodyLarge 1.5 / label 1.33)这张倍率表 —— 这个面板没引它。
- **③是 `TextButton` 的默认色。** Compose 的 `TextButton` 取 `colorScheme.primary`,
  鸿蒙的 `actionButton` 一直取 `onSurfaceVariant`;同样的"次要动作"两端落在两个不同的 token 上。

**修法**。
- 鸿蒙 `LanSyncDialog.ets`:标题 / 配对码 / IDLE / CONNECTING 行统一补 `.width('100%')`;
  `labelLine` / `bodyLine` 与标题、状态文字补 `.lineHeight(字号 × 对应倍率)`(标题用 titleMedium × 1.5,
  正文用 `LineHeight.body`,小字用 `LineHeight.label`)。改法都写在代码旁注释里。
- Android `LanSyncDialog.kt`:抽一个 `val secondary = MaterialTheme.colorScheme.onSurfaceVariant`,
  套到 `lan_cancel` 与三处 `lan_close` 上;**主要动作(一致，开始同步 / 再同步一次 / 重试)仍用主色** ——
  灰化的只是"关闭 / 取消"这一类。

**验收(2026-11-13,真机)**。
① Android `:app:compileReleaseKotlin` exit 0,debug 包`install -r`覆盖安装(数据保留);
   鸿蒙 `assembleHap` BUILD SUCCESSFUL,Mate 60 覆盖安装成功(数据保留)。
② 鸿蒙走完 LISTENING / CONFIRM / FAILED / **DONE** 四个状态截图:标题与配对码与正文同一左边界;
   行距肉眼可见松开(与 Android 并排比对一致);「关闭」为灰、「再同步一次」为主色。
③ Android DONE 态截图:同一行里「关闭」灰、「再同步一次」主色;配对到同步完成
   (logcat `同步完成 peer=HUAWEI Mate 60 added subs=3 favs=1 stamps=2 notes=0 history=81 stats=11`)。

**教训 / 可复用的规律**。

① **ArkUI 里"左对齐"要每行自己声明。** `Column` 默认居中,一个不写 `width('100%')` 的 `Text`
   就是居中 —— 与旁边写了宽的行并排,就是用户说的"不协调"。跨端对齐这类面板时,
   逐个节点看宽度声明,别只看最外层容器。
② **字号对齐 ≠ 排版对齐。** Material 的 type scale 自带 lineHeight,ArkUI 的 `Text` 不带。
   移植字号时把行高一起搬(本仓库的倍率表在 `theme/Theme.ets`),否则一屏多行立刻挤成一坨。
③ **"次要动作"的对齐对象是另一端的语义 token,不是某个颜色值。** 这条不该写成
   `Color(0xFF9E9E9E)` 之类的字面量 —— 换主题 / 深浅色都会失真。两端都该说
   "次要 = onSurfaceVariant",颜色差异才是主题差异。
④ **真机点击坐标按 `dumpLayout` 的点击区算,别按缩略图目测。** Mate 60 物理 1216×2688,
   而贴给人看的截图是缩过的;同一轮里按目测比例点的 (970,1807) 落在按钮下沿之外,
   连点两次都没反应,改成文字行中线 (893,1724) 才生效 —— "点了没反应"先怀疑坐标,再怀疑代码(见 H275)。
