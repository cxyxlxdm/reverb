# 余音 · Reverb 踩坑记录 HH232–HH253(第 12 块)

> 2026-12-14 自 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) 拆出(文档写作规矩 2:单文件 ≤100 KB),
> 原文照抄、未改一字。索引与其余块见 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md)。
> 原节名「鸿蒙(HarmonyOS NEXT / ArkTS)」是历史遗留(H 号起于鸿蒙侧),条目实际跨端。

### H232. 切到播不了的一集:播放条与播放页都切走了,耳朵里还是原来那一集

**现象**(2026-10-31,用户报告):正在听一集播客,去点一条播不了的视频来源单集(充电专属,
或任何解析失败的条目)—— 底部播放条、播放详情页的标题/封面/进度**全部换成了新的一集**,
但声音还是原来那一集在放。界面与耳朵各说各话,用户读到的是「播放器坏了」。
H231 只在**搜索出口**挡掉了已知必败的充电视频;凡是漏过那道闸的条目(粘贴链接、
历史/待播里已有的旧条目、网络抖动导致解析失败)都还会走到这里。

**根因**:三端播放器都是**先提交、后解析**。`playEpisode` 一进来就 `_current = episode` /
`current = episode`、记历史、写播放态快照、把队列指针指过去,然后才 `await` 视频源的直链解析;
解析失败只是 `return`,前一步的提交**没有回滚**。于是:
① 播放条与播放页读的是 `current` ⇒ 显示新的一集;
② 播放器里装的还是上一集的 item ⇒ 声音是旧的一集;
③ 失败提示没有正确的落点 —— Android / macOS 的 `playbackError` 按「当前这一集」挂,
而现在"当前这一集"恰恰是那集错的,提示即便弹出来也解释不了"为什么声音没变"(H231 那轮看到的
「切条 + 报错」就是它的旧形态)。

**修法**(三端同构,2026-10-31):**先解析、后提交**。
- `playEpisode` 只做三件事:算代次、查本地件、需要时解析直链。解析失败就**什么都不提交**,
  只走一条一次性提示;解析成功才进 `commitAndPlay`(切 `current`、记历史、写快照、装 item)。
- 代次判据改用**独立计数器**(Android `playSeq` / 鸿蒙 `loadGeneration` / macOS `playGeneration`):
  提交被推迟之后 `current` 在解析期间还是上一集,原先那条 `current?.id == episode.id` 会把
  **每一次**解析结果都判成作废。`close()` 也顺手把计数器加一,作废在途的解析。
- 电台的退出(Android `stopRadio`)从入口挪进 `commitAndPlay`:解析失败时正在放的电台不该被关掉。
- 提示通道按端各用各的(桌面没有 Toast,鸿蒙的 `showToast` 在 UIContext 上而数据层只有
  AbilityContext):Android `Toast`、鸿蒙 `onPlayRefused` 回调(外壳 `Index.ets` 接到 toast,
  与 `onStateChanged` 一样按身份比较在 `aboutToDisappear` 摘掉)、macOS `PlayerController.notice`
  + `RootView` 顶部 `TopToast`。文案统一为「这一集暂时播不了」(五语)。
  判据用"用户是否主动点播"(`autoplay`):冷启动恢复失败不弹 —— 那时用户什么都没做。
- 附带收益:解析失败的条目**不再进历史、不再写进播放态快照**(提交推迟到成功之后)。

**实测**(2026-10-31,同日在 Android 与鸿蒙真机上各跑通两条路径;macOS 只过编译门):
- **Android**(Pixel 3,debug 包覆盖安装,数据保留;历史里放了一条充电专属与一条普通视频条目)。
  充电视频那条:`play id=…充电专属…` → `view skip charging bvid=…` → `resolve failed, keep current id=…`
  → `unplayable id=… user=true`;SystemUI 弹了 Toast(截图为「这一集暂时播不了」,播放条仍停在正在放的那一集),
  `media_session` 一直是 `state=3`、位置从 71s 走到 94.5s,打开播放详情页仍是原来那一集、进度 3:56 → 4:13。
  普通视频那条(回归):`view ok` → `resolve candidates=3` → `probe ok #0 code=206` → `落盘播放态 cur=…`
  → `source stream seekTo=45000` → `READY dur=212308`,条子切换、正常出声。
  附带的读到的副作用:失败那条在 `history.json` 里的 `positionMs` 保持原值,没被写;正在放的那条一直在走。
- **鸿蒙**(Mate 60,debug hap 覆盖安装):成功路径 `[UI] 播放 "【官方 MV】…"` → `view ok parts=1`
  → `resolve candidates=3 ttlMin=115` → `probe ok #0 code=206` → `解析直链成功 … duration=213s`
  → `落盘播放态 cur=bilibili:search:BV1GJ411x7h7` → `state=playing`,播放条切到新的一集。
  失败路径(`svc wifi disable` 断网后点另一条 B 站单集):`view failed bvid=…` → `解析直链失败,保持当前一集`
  → `播不了,保持当前一集 … title="字幕君交流场所"`,**没有** `解析直链成功` / `落盘播放态 cur=<新一集>` /
  `源=网络` 这三行;同一帧截到 toast「这一集暂时播不了」、播放条仍在 MV 上;再进播放详情页仍是 MV、
  进度 02:08/03:32 且在播(暂停键形态)。取证要点:鸿蒙 toast 是系统浮层,`uitest dumpLayout` 里没有它,
  只能在点完 0.6 秒内 `snapshot_display` 截到(晚了就散了)。
- **macOS**:只过 `swift build -c release`(exit 0),本轮没有可跑产物的验收环境,未验运行形态。

**残余与边界**:
- 队列上下文(`playQueue` 里的列表、下标、`activeListTag`、电台退出)仍在解析之前落定:
  失败后「下一集」排的是新列表,而 `current` 还是旧的一集。条子与播放页是对的,这一层没动 ——
  要彻底"什么都不发生",得让 `playQueue` 也等解析,影响面大,本轮不碰。
- Android `controller == null` 的 `pending` 分支仍在提交后才解析(冷启动极窄窗口),没有改。
- Android 的 Toast 对 `uiautomator dump` 不可见:取证只能用 logcat 里那行
  `unplayable id=… user=true` + 播放条截图,别指望 dump 里有那条文案(与 H133 同一条取证口径)。
- macOS 的顶部提示没做真窗口验收(本轮没有可跑产物的环境);鸿蒙 toast 已在真机截到(见上)。
- 鸿蒙的失败夹具是**断网**(`svc wifi disable`),不是充电视频:充电视频在搜索出口就被 H231 挡掉了,
  从界面点不到。两条失败走的是同一个 `resolve == null` 出口,但「充电」这一档在鸿蒙侧没有单独取证。

**教训与可复用的规律**:
① **「把 current 指过去」是对外承诺,必须与「能出声」同时生效。** 任何"之后还可能失败"的
   异步门路(解析直链、取流、鉴权),状态提交都要放在成功之后;失败路径要能原样退回。
② **代次判据不要寄生于会被提交推迟的状态。** 用 `current.id` 当"这次起播还是不是最新"的
   判据,在提交被推迟的那一刻就失效了 —— 它会一直等于旧集。代次用一个独立的只增计数器。
③ **失败提示要挂在用户动作上,不能挂在当前集上。** 不提交就没有"当前集"可挂;
   `playbackError` 那种按 id 过滤的提示,只能表达"正在播的这一集出错了",表达不了
   "你刚点的那一集起不来"。两者是两个语义,别硬合并。
④ 同一类"界面换了、实际没换"的 bug,H231 是在**搜索出口**挡已知必败项,H232 是在**播放入口**
   修提交顺序;出口与入口是两道互补的闸,只修一道总会从另一道漏出来。

---
### H233. B 站视频「点击全都播不了」:一次 14 毫秒的传输层秒拒,被"失败不重试"放大成永久死路

**现象**(2026-10-31,用户报告):来自 B 站的视频,点哪一条都是「这一集暂时播不了」,完全无法播放。
提示本身是 H232 那轮加的(解析失败不切条、只给一句一次性提示),所以症状读起来像"上一轮的修复改坏了"。

**取证**(鸿蒙 Mate 60 的 hilog,现役缓冲 + 轮转的 `/data/log/hilog/hilog.<n>.<时间>.gz`):
处理量先摆出来 —— 逐份解出来共扫 **49,616 行**(14,333 / 12,189 / 8,152 / 10,438 / 4,504),
判据是 `[Bilibili] view failed` 与 `[Http] … 阶段=请求异常`。命中 **2 次**失败,都在同一份
(`hilog.968`,08:25–08:53)、都是**同一个 bvid**;同一份之后的 `hilog.970` 里
`view ok` 4 次、`解析直链成功` 2 次、`state=playing` 3 次 ⇒ **失败之后 B 站播放是好的**,不是持续状态。
两行失败长这样:`[Http] host=https://api.bilibili.com 阶段=请求异常 耗时=14ms`(另一条 17ms),
紧邻的系统记录是 `NETSTACK05 netstack_chr_report.cpp` / `wifi_manager_service/WifiDeviceServiceImpl`。

**根因**(两件事叠在一起,缺一件都不成立):
1. `x/web-interface/view` 那一次请求被网络栈**在传输层秒拒**(14/17ms,连不上/连接被重置这一档,
   不是超时、也不是接口回业务错)。这类抖动是瞬时的:同一个 bvid 随后单独请求回
   `code=0 title='字幕君交流场所' cid=62131 pages=1`,健康。
2. **三端在"解析失败"这条路上一次都不重试**(H232 之后更是"失败即放弃、保持当前一集")。
   于是瞬时抖动被放大成"点什么都没反应" —— 用户连点若干条,每条都只撞到一次秒拒。
3. 附带一条**让上面两点本来就读不出来**的缺陷:鸿蒙 `Http.text` 把 Promise 的 reject 原因整个丢掉了,
   只留 `阶段=请求异常 耗时=…`。"DNS 挂了""连接被秒拒""TLS 失败"在日志里是同一句话 ——
   与 H225 那轮"探针只回 boolean"是同一个毛病,只是这次在 JSON 请求那一层。

另记一条**不同因**的失败,免得下次又被当成同一个 bug:Android 侧 11:31 那条是**充电专属**视频被队列
自动续播(`view skip charging bvid=BV1Drxv6HEZ1` → `resolve failed, keep current`)。H231 那道闸只在
**搜索出口**,已经躺在队列/历史里的旧条目照样会走到解析失败 —— 那是永久死路,不是本条。

**修法**(三端同构,2026-10-31):API 层加**一次**"快失败重试",并把失败原因落到日志。
- 三端 `BilibiliSource.getJson` 改成最多两次请求,**只对快于 `RETRY_FAST_MS`(3s)的失败补一次**,
  间隔 400ms。两条边界写死在判据里:
  **慢失败不补**(真超时再等一轮 = 把"点了没反应"的等待翻倍);
  **`code != 0` 的业务错不补**(充电、-404、风控都是确定性失败,重试只是白等)。
  总等待上限仍是"一次超时 + 一次超时"量级,由调用方的代次判据兜住(H232)。
- 鸿蒙 `Http.text` 的 `.catch` 与 `probeCode` 的 catch 不再丢弃 `BusinessError`,
  失败日志变成 `阶段=请求异常 耗时=… code=… msg=…`;探活失败同样打码。
- Android 侧 `getJson` 因此要变 `suspend`,连带 `fetchCandidates` / `isCharging`(它在
  `coroutineScope` 里被 `async {}` 调)一起改 —— 编译门第一次就是被这条链挡下的。

**实测**(三端分三次做,判据是同两条:成功链 + 「快失败要补」的阳性对照):

**① 鸿蒙**(2026-10-31,Mate 60,debug hap 覆盖安装、数据保留):
- **正向**(点一条**没缓存过**的 B 站单集,12:39:21):`view ok parts=1` → `resolve candidates=3 ttlMin=115`
  → `probe ok #0 code=206` → `解析直链成功 id=bilibili:search:BV1NGfoBmEpp duration=115s`
  → `播放 "微型增高架是陷阱？" 源=网络 resume=0ms` → `state=prepared` → `state=playing`,无 `播不了`。
  自动续播那一路同日也通(12:24:23,`BV1T24y1L7Fn duration=933s` → `源=网络` → `state=playing`)。
  ⚠️ 取证时踩到一个"看着像验过其实没验"的坑:最近听过的 B 站单集**整集缓存已在本地**,
  点它们走的是 `源=本地`、根本不解析(`播放 "…" 源=本地`)—— 用它当正向判据会读出一个假的通。
  必须挑一条没缓存的,或看日志里那行是不是 `源=网络`。
- **阳性对照**(证明重试分支真的会跑):临时把 `BilibiliSource.API` 指到 `http://127.0.0.1:9/x`
  出一版 debug 包,在搜索框粘贴一条 B 站链接(粘链接走 `resolveInput` → `view`,不需要网络就能进到失败出口):
  ```
  12:34:57.114 [Http] host=http://127.0.0.1 阶段=请求异常 耗时=24ms code=2300007 msg=Failed to connect to the server
  12:34:57.114 [Bilibili] retry after fast failure elapsed=24ms endpoint=http://127.0.0.1
  12:34:57.524 [Http] host=http://127.0.0.1 阶段=请求异常 耗时=9ms code=2300007 msg=Failed to connect to the server
  12:34:57.524 [Bilibili] view failed bvid=BV1GJ411x7h7
  ```
  两次请求、中间隔 410ms ⇒ 重试确实跑了一次;`code=2300007 msg=…` 进日志 ⇒ 新加的诊断确实可读。
  随后**改回真实 API、重打、重装**,再跑上面那条正向 —— 代码里不留夹具。
- **Android**(2026-10-31 补,Pixel 3 真机,`com.yuyin.reverb.android.debug` 覆盖安装 ——
  debug 变体带 `.debug` 后缀,与在架那份并排装,**不动 `dist/`、不卸载、不涉及备份**):
  - **正向**:在搜索结果的 19 条 B 站单集里挑**没缓存过**的两条点下去,整条链都在:
    `view ok mid=… parts=1` → `resolve candidates=3 ttlMin=102` → `probe ok #0 code=206` →
    `落盘播放态` → `source stream` → `READY dur=789973`(BV1D7411a77v;后台整集落盘
    `bytes=31507977`),第二条 `READY dur=958293` / `bytes=38220276`(BV1hE411v7K4)。无 `播不了`。
  - **阳性对照**:`svc wifi disable; svc data disable`(`dumpsys connectivity` 读到
    `Active default network: none`)后点一条 ——
    `http error` → **`retry after fast failure elapsed=7ms endpoint=https://api.bilibili.com`** →
    第二次 `http error` → `view failed bvid=BV19z4y1d77r` → `resolve failed, keep current` →
    `unplayable … user=true`。**恰好两次请求、中间补了一次**,且 H232 的"失败不切条"仍然成立。
  - ⚠️ 两条取证坑记一下:①`adb logcat -s Reverb` 读出来是 **0 行**假阴性 —— `Logger` 镜像到
    logcat 的 tag 是 `Reverb/<分类>` 不是 `Reverb`,要用 `logcat -d | grep -a 'Reverb/'`
    (本轮先打印处理量 42 行再报命中);②`adb shell input text` 粘 B 站链接会被中文拼音输入法吃掉
    (打进去成了「安州牧」),但歪掉的关键词照样搜出真实 B 站结果,反而更像正常用户路径。
- **macOS**(2026-10-31 补,主机端探针:把产品源码 `Models/Log/HTTPClient/BilibiliSource` +
  `Theme.swift` 里切出的 `Fmt` 那一节编成临时可执行文件,形状照 `macos/tools/cache-probe/run.sh`;
  探针只调 `BilibiliSource.view()`,不绕开任何一层判据):
  - **正向**(真实网络、真实接口):`view ok parts=1` → `case end view=ok episodes=1
    title=【官方 MV】Never Gonna Give You Up - Rick Astley`,exit 0。
  - **阳性对照(快失败要补)**:把**编译进 /tmp 那份拷贝**的 `api` 常量指向 `http://127.0.0.1:9/x`
    (产品源码与工作区全程未改):
    ```
    [E] [HTTP] 传输失败 http://127.0.0.1  (NSURLErrorDomain Code=-1004 Could not connect)
    [W] [Bilibili] retry after fast failure elapsed=16ms endpoint=http://127.0.0.1
    [E] [HTTP] 传输失败 http://127.0.0.1
    [W] [Bilibili] view failed bvid=BV1GJ411x7h7
    ```
    13:28:15.507 → 13:28:15.936,间隔 429ms ⇒ 补的那一次真的跑了。
  - **另一头也要证**(慢失败**不该**补):把同一常量指向 `http://10.255.255.1:80/x`(不可路由,
    等满 10s 超时)。结果**只有一行** `传输失败 … The request timed out.`、**没有** `retry` 行,
    `real 10.02` 秒 ⇒ 一次尝试就放手,没有把等待翻倍。这一条是把 `retryFast` 阈值本身验了,
    光看快失败那组证不到。
  - **夹具没进产品源码**:改完之后 `git diff --exit-code -- macos/Sources` 干净、全仓
    `git status --porcelain` 0 条;复扫按 H206 写法(清单落盘 + `xargs … < list`,不用 BSD 没有的 `-a`),
    处理量 **48 个文件 / 555,624 字节**,`127.0.0.1` / `10.255.255.1` / `9/x` 各 **0 命中**,
    同一形状的阳性对照 `api.bilibili.com` **3 个文件命中** ⇒ 扫描确实跑过。探针已清理。
  - ⚠️ 这一轮 macOS 验的是**接口层重试分支**,**不是**整条播放链在桌面上跑起来:探针进不去
    `PlayerController`(它拖整个 UI 层),所以 macOS 的「点一条 B 站单集真的出声」仍属
    `docs/ROADMAP.md` 三-A 的运行验收缺口(#59),别把这两件事混着报。

**残余与边界**:
- 重试只在**接口层**(`getJson`)。CDN 探活(`probe`)与播放器取流本身仍按原口径:探活是逐个候选轮询,
  不是对同一个地址重试。
- 瞬时抖动的窗口从"一次"变成"两次",不是无限重试。连续两次快失败仍然是一句 `播不了` ——
  但现在日志里有码,能判断该不该继续加档。
- 队列/历史里已有的**充电专属**条目仍会走到解析失败(上面那条不同因的失败),本轮不扩范围。
- 装机取证把用户的播放上下文换成了搜索结果(当前集 = 一条 B 站单集),历史里多了几条 B 站播放记录 ——
  这是测试副作用,不是产品行为。

**教训与可复用的规律**:
① **「失败不重试」和「失败要告诉用户」是两件事,别用后者给前者开路。** H232 取消重试是为了让提示
   落在正确的时机,但它顺手把**瞬时**失败与**永久**失败压成同一个用户可见结果 —— 文案写着"暂时播不了",
   代码却一次都不试。凡是"用户点了才发生"的一次性动作,传输层失败至少要补一次。
② **重试预算按耗时分档,不按次数。** 快失败(几十毫秒)补一次几乎免费;慢失败本身就是超时,
   补一次等于把无响应时间翻倍。写成一个常量阈值(`RETRY_FAST_MS`)比"重试 N 次"更贴近用户读到的东西。
③ **失败原因要在最靠近网络栈那一层落出来。** 中间层把 reject 折成 `null` 之后,上层无论打多少日志
   都只能打"失败了"。H225 给探活补状态码、这一条给 JSON 请求补 `code/msg`,是同一件事的两层。
④ **断言"修好了"之前先造一个必然失败的夹具。** 没有那次"API 指到死端口"的对照,
   `retry after fast failure` 这行在真机上从没被跑到过 —— "重试已生效"就只是读代码读出来的信念。
⑤ **本地缓存会让"验证播放"变成验证缓存。** 判据要盯 `源=网络` 那一个字,而不是"有没有出声"。
### H234. 同版本号重出包:已装 1.0.6 的设备**永远不会被提示** —— 而设置里连一个「检查更新」的入口都没有

**现象**(2026-10-31,用户提出「设置里加一条检查更新」时发现的另一半):1.0.6 这一天里重打过三次
(H231 付费视频过滤 / H232 失败不切条 / H233 接口补试),版本号一个字没动。结果是
**已经装着 1.0.6 的设备,应用内更新对它说「没有新版」**——那三刀对老用户等于没发。
而用户想自救也没有出口:检测只在冷启动静默跑一次,设置页**没有任何一行能主动查**。

**根因**(三条,第一条是判据本身,后两条是让它更脆的上下游):
1. **检测只有版本名一维**(`isNewer(rel.tag, BuildConfig.VERSION_NAME)`)。它隐含一个假设:
   「每次对外发东西必升版本号」。而这个仓库的版本号是**三处手改、没有单一来源**
   (AGENTS「版本号一共三处」),同版本重出包在实践中反复发生(H204 的 mapping、H209 的重打、
   H230 的资产替换都是),所以这个假设早就破了,只是破得没人报警。
2. 检测读 `releases/**latest**`,而那个指针靠「发版时手动把 latest 移过来」才指向对的那一版 ——
   同版本重出包时**指针本来就不动**;哪次手滑没移,检测就永远问一版旧的。
   而且 `latest` 一次只返回一份 release,**拿不到「上一版」的字节信息**,想加摘要兜底都没有材料。
3. **`versionCode` 这条最初想要的判据在这个项目里拿不到**(用户原话是「根据 versionCode 更新」):
   公开分发仓 `revert-cast` 至今 6 个 tag **全部指向同一个 commit**,tag 与 release 里只有版本名,
   没有任何机器可读的 versionCode。要用它就得改发版流程(把版本号写进 tag 或 release body),
   而不是改这一段代码 —— 于是这条被明确否掉,换成下面那个不需要改发版流程的判据。

**修法**(2026-10-31,只动 `update/` 与设置页,不动发版流程):
- **端点换成 release 列表**:`/repos/cxyxlxdm/revert-cast/releases?per_page=20`。一次调用带回每个
  release 的 tag / 资产名 / 字节数 / `digest`,**本地排序选最高**,不再依赖 `latest` 指针;
  draft 与 prerelease 在解析里滤掉,滤完的口径与 `latest` 完全一致。
  未带 token 是**每 IP 每小时 60 次**,所以「一次调用、不翻页」是硬约束:自动那轮仍只占 1 次/冷启动。
- **加第二条判据 `isRepublished`**:「版本名相同、但发布页那份字节 ≠ 本机这一份」也算有更新。
  本机那份读 `applicationInfo.sourceDir` 算 sha256(安装不改包体,与发布物同源同字节),
  与 GitHub 资产自带的 `digest` 一比就够 —— **不需要自建后端,与「零后端」约束不冲突**。
  四道闸按序不可调(前两道是为了省下那次 65 MB 哈希):① `!BuildConfig.DEBUG`;
  ② 版本名**逐字**相等(不是 `isNewer` 那种数字段相等 —— 带 `-debug` 后缀时数字段相等而字节必然不同);
  ③ 发布页那条真给了 `digest`;④ 本机算得出 sha256(算不出按「不比它新」处理)。
- **哈希要缓存**:按「版本名 + `lastUpdateTime`」缓存,覆盖安装/升级自动失效,不需要清理入口。
  ⚠️ 前提是**没有 split APK**(`sourceDir` 只是 base);哪天启用 App Bundle 分发,这个判据要连 splits 一起哈希,
  否则商店侧会**稳定**假提示(现在是稳定提示一次,见下面残余)。
- **静音键与缓存文件名都带上摘要**:`muteKey() = tag + "@" + sha256.take(12)`,落盘文件名后缀 `-sha8`。
  于是「以后再说」只对**那一份字节**静音 —— 同一版本名后来重出包(摘要变了)会重新问一次;
  而 `checkOnce` 里那条「文件已存在直接给安装」也不会把旧字节再递一次。
- **设置页新增「检查更新」一行**:`SelfUpdate.checkNow()` 与自动那轮**共用同一条** `checkOnce(manual=true)`,
  只差三件事 —— 不受 `started`(进程内只自动跑一次)限制、不受「已跳过」静音限制、结果必须有可见落点。
  反馈不做弹窗:`Checking / UpToDate / CheckFailed / Downloading` 渲染成**那一行的副标题**
  (检查中那一条左端加 16dp 转圈),需要用户决定的状态仍由 `SelfUpdateHost` 的 `AlertDialog` 承担。
  弹窗标题按 `republished` 分两串:「发现新版本 %1$s」/「这个版本重新发布过安装包 %1$s」。
  ⚠️ 未初始化时 `checkNow` **只记一行日志、不动**:`appCtx`/`prefs`/`client` 都在 `start()` 里落地,
  用 `lateinit` 直接抛就是崩,而唯一能点这一行的界面必然在同意隐私之后才出现。

**实测**(2026-10-31,能跑的都跑了;判据一律先打印处理量):
- **编译门**:`./gradlew :app:compileReleaseKotlin -q` **exit 0**(日志 0 字节)。
  ⚠️ 第一次读错过:`… -q 2>&1 | tail -40; echo "exit=$?"` 取的是 `tail` 的退出码,恒 0。
- **装机**(Pixel 3,`com.yuyin.reverb.android.debug` 覆盖安装,`.debug` 后缀与在架那份并排,**不碰 `dist/`、不卸载、不涉及备份**):
  设置页那一行标题「检查更新」+ 副标题「到 GitHub 查一次有没有新的安装包；蜂窝网络会先问一句再下载」都上屏;
  点一下 → 副标题变**「已是最新版本 1.0.6」**。这一条同时是**两道闸的负控制**:
  本机版本名是 `1.0.6-debug`、发布页是 `1.0.6`,数字段相等而逐字不等 ⇒ 没有判成「重出包」、没有假弹窗。
- **日志**(`files/logs/reverb.log`,经 `run-as` 读;logcat 那侧 `-s Update` 与 `grep Reverb` 都是**假 0**,
  镜像 tag 是 `Reverb/Update` 带斜杠):`update check up-to-date local=1.0.6-debug remote=1.0.6`
  出现在 15:58:38 / 15:59:05(冷启动自动那轮)与 16:00:01(**点了没启动**,即手动那一轮);
  而 10-30 那几行仍是 `remote=1.0.5` —— **列表接口把答案从旧版纠正到了 1.0.6**,这正是换端点要解决的问题。
  ⚠️ `adb install` 对构建产物那个名 `Reverb(余音).apk` **exit 1 且不回原因**(括号),拷成 `/tmp/rv-debug.apk` 就装上了。
- **解包 grep**(新 debug 包 12 个 dex vs 在架 `dist/reverb.apk` 1 个 dex,`LC_ALL=C grep -ach` 求和;
  处理量与命令自检先打印,自检 8 条非 0):
  新判据词 `releases?per_page=20` **1/0**、`local apk hashed bytes` **1/0**、
  `update check no usable release` **1/0**、`manual update check before init` **1/0**、
  `update check got nothing manual=` **1/0**、`republished=` **2/0**、`update skipped key=` **1/0**;
  阳性对照 `browser_download_url` **1/1**、`update check up-to-date` **1/1**(旧包里也有这两条 ⇒ 证明扫的是同一套 dex、判据本身不是恒 0)。
  `resources.arsc` 里中文串:检查更新 **1**、已是最新版本 **1**、重新发布过安装包 **1**、正在检查 **1**、
  副标题整串 **2**(五语文件各一份 → arsc 里两套中文),对照「发现新版本」**1**。
  ⚠️ 这批数字第一次全是 0,两个假 0 来源都是老熟人:① `xargs -a`(BSD 没有这选项,命令根本没跑,H206);
  ② 多文件 `grep -c` 输出是 `file:count`,`awk '{s+=$1}'` 加的是文件名 ⇒ 加 `-h` 才是计数。

**没做完的**(三条都需要界面在前台,当时被维护者自己在用的手机挡住,已如实记为未验):
① 断网点「检查更新」→ 副标题「检查失败,看看网络之后再试一次」;
② 临时把版本名降一格 → 弹窗「发现新版本」并走完整下载(H198 验过旧代码那条,新判据这条未跑);
③ **release 签名重打** → digest 兜底那条「重新发布过安装包 1.0.6」的提示 +
 点「以后再说」后自动轮不再问、手动轮仍问。这一条只能真机跑,而且是唯一能证明 `isRepublished`
 真的会亮起来的判据 —— **现在它只有"该灭的时候灭了"的证据(上面那条负控制),没有"该亮的时候亮了"的证据**。

**残余与边界**:
- **商店装的 1.0.6 会被问一次**:大陆市场在架那份与 GitHub 那份**字节不同**(签名/构建时间),
  版本名又相同 ⇒ `isRepublished` 判真、提示一次。处置是点「以后再说」,静音键带摘要 ⇒ 只问这一次。
  ⚠️ 这条不是 bug 是**已知代价**,但如果哪天在架那份与 GitHub 那份**逐字相同**了,它就该归 0,那时要重跑这条判据。
- **`isRepublished` 救不了在野的这一版**:它自己也在重打后的包里。当前 GitHub 上那份 1.0.6(不带这段代码)
  的用户,面对再一次同版本重出包**仍然不会被告知** —— 只有 1.0.7(版本名真的升了)或装了带这段代码的那一份之后,
  这条兜底才开始生效。**所以它防的是下一次,不是这一次。**
- **本轮代码没进任何 `dist/` 包**:`find android/app/src … -newer android/dist/reverb.apk` = **8 个文件**
  (5 份 strings.xml + `SettingsScreen.kt` + `SelfUpdate.kt` + `SelfUpdateUi.kt`)。
  重打与替换 GitHub 资产**没有做**(需要拍板:H204/H205 那条「在架那份的 mapping 本地只此一份」要先归档,
  而且 1.0.6 这一天已经重出过三次)。
- **自述口径待拍板**:`privacy_consent_update`(五语)与官网 `privacy.html` 那句写的是
  「本版本启动时会…问一次」—— 现在有第二条**用户主动发起**的询问路径,那句话不再完整;
  静音那句「此后同一版本不会再问」也要改成「同一版本的那一份字节」。**改动涉及已部署的隐私页与 PRIVACY_VERSION,交维护者拍,不擅自翻。**
- WorkManager 那轮**每 6 小时**的订阅巡检与本功能无关,没有把它挪到定时器上读 GitHub(那会立刻吃满 60 次/小时限额)。

**教训 / 规律**:
① **「版本号必升」是一个假设,不是一个机制。** 任何按版本名做的判据(更新检测、缓存键、备份兼容、
   `CACHE_VERSION`)在被写下来的那一刻都要问一句「同一版本名重出一份不同字节时,它还成立吗」。
   本仓库的答案是「不成立」,而且**流程没有任何一处会拦你**。
② **判据要能用发布物自带的元数据闭合。** GitHub 每个资产的 `digest` 就是现成的 sha256 ——
   它比"求维护者升版本号"更可靠,因为它不需要任何人的自律,也不需要自建后端(与四条约束里的「零后端」不冲突:
   读的是**公开接口的公开字段**,不携带任何用户标识)。
③ **不要依赖人工维护的指针。** `releases/latest` 的语义是「维护者认为哪版是最新」,把它放在关键路径上
   就是放了一个手滑点;列表接口 + 本地排序把判断收回自己手里,成本还更低(一次调用拿到全部材料的摘要)。
④ **兜底判据必须自带"只问一次"的落点。** 假提示的代价比漏提示小,但骚扰是真实的:
   静音键带上**摘要**(而不是裸版本名)是「重出包要再问」与「同一份字节不重复问」两条同时成立的最小写法。
   同理,落盘缓存文件名也要带摘要前缀,否则"文件已存在就直装"会把旧字节当新包再递一次。
⑤ **新判据要同时验"该灭"和"该亮"。** 这一轮只拿到「该灭」(debug 变体、版本名逐字不等都没触发假提示);
   「该亮」仍要靠一次 release 签名重打的真机取证。**只有负控制的判据不能算验过。**
### H235. 断网冷启动后,设置页「检查更新」永远停在「正在检查…」—— 之后点了也白点

**现象**:断网(`svc wifi disable && svc data disable`)冷启动,应用内更新那轮自动检测照例静默失败
(logcat `update check got nothing manual=false`)。但设置页「检查更新」那一行的副标题从此停在
**「正在检查…」**并带转圈,网络恢复也不会走;这时点这一行**没有任何反应** —— logcat 里连
`manual=true` 都不出现,点击被整个吞掉。杀进程重启才能恢复。

**根因**:`SelfUpdate.checkOnce` 的 `rel == null` 分支只在 `manual = true` 时把状态落到 `CheckFailed`,
**自动轮(manual = false)失败后状态被留在 `Checking`**。而 `checkNow` 的防重入闸写的是
「state is Checking 或 Downloading 就直接 return」—— 那道闸挡的是"真有活儿在跑"的两种状态,
却被一个没有落点的失败分支永久占住,于是之后所有手动点击都撞死在闸上。
对照组就在同一个函数里:up-to-date 分支明确写了 `if (manual) UpToDate else Idle`,
失败分支漏掉的正是这**对称的另一半**。

**修法**:失败分支两条路都给落点 ——
`_state.value = if (manual) UpdateState.CheckFailed else UpdateState.Idle`。
"自动轮静默"的含义是**回到进入前的状态**(不弹窗、行回到默认副标题),不是停在一个中间态。
验收:断网冷启动 → 行显示默认副标题(不再是「正在检查…」)→ 点「检查更新」→ 副标题换成
「检查失败,看看网络之后再试一次」+ logcat `got nothing manual=true`(本次判据①的既定断言)。

**教训 / 规律**:
① **"静默"的正确形状是回到进入前的状态,不是停在一个中间态。** 凡带防重入闸的状态机,
   每个分支都必须有明确的落点,否则那个闸会在失败路径上反过来堵死正门 ——
   闸本身没有错,错的是有分支不退场。
② **对称分支要成对检查**:同一个函数里 `if (manual) A else B` 出现过一次,就要看另一条
   提前 return 的分支是不是也覆盖了 else 侧。这里 up-to-date 分支写对了,失败分支漏了,
   编译器与 R8 都不会替你发现(状态停在合法值上)。
③ **界面读数与日志的时间差是这类 bug 的现场指纹**:日志 17:47:19 就说"查完了",
   界面 17:5x 还在转圈 —— 状态机里必有分支没写落点。先读状态再动手,别先怀疑网络。

---
### H236. 装了「最新包」还是「这一集播不了」—— `view` 被风控回 HTTP 412,而它现在**要 `buvid3`**;更反直觉的是搜索带上 Cookie 反而零条

**现象**:2026-10-31,用户装了 `dist/reverb.apk` 里那一份(第四次同版本重出包)之后点开 B 站视频,
界面仍然只有一句「这一集暂时播不了」。这不是「装到旧包」:包里 `versionCode=7`、`lastUpdateTime`
是当天 18:33,logcat 里还能看到 H233 新加的 `retry after fast failure` 那行 —— **新代码确实在跑,
但播不了仍然存在**。日志的指纹很干净:一段时间里 `view failed bvid=…` 与 `http 412` **成对出现 45 次**,
`view ok` 只有 1 次;同一条 bvid 在 18:33:39 失败、18:33:44 又成功 —— 视频没坏,是接口在被风控。

**根因**:B 站把 `x/web-interface/view` 纳入了「不带匿名标识就别看」的口径,而本端从 10-28 起
就相信一句当时正确的结论:「这个接口族不需要 Cookie」。10-28 那次是对着当时的出口测的,
结论没错,只是**它带了个没写出来的前提(时间 + 出口 + 客户端)**。
2026-10-31 在**同一台手机、同一个出口**上做的受控实验(只改请求头):

| 请求头 | `view` |
|---|---|
| Chrome UA,无 Cookie | 412 |
| iPhone UA,无 Cookie | 412 |
| 两者任一 + `buvid3`/`buvid4` | 200 |

UA 不是变量,**Cookie 是**。`x/frontend/finger/spi` 自己**不拦匿名请求**(实测 200),
`x/player/playurl` 也不拦 —— 被单独盯上的只有 `view`。

**修法**(三端同构):

1. `ensureCookie()`:进程内取一次 `x/frontend/finger/spi`,把下发的 `b_3`/`b_4` 拼成
   `buvid3=…; buvid4=…` 存在**内存**里(不落盘:重启换一个没有任何副作用,落盘只会在用户设备上
   白留一个标识)。搜索一进来就是 20 条并发的 `isCharging`,所以用一次性的 single-flight 守卫
   (Android `synchronized`、鸿蒙 `Promise` 缓存、macOS `Task` 缓存),否则会同时发 20 次 spi。
2. `getJson(url, withCookie = false)`,**只有两条 `view` 调用点传 `true`**。

**⚠️ 修法里最反直觉的一段:第一版是"所有请求一律带 Cookie",结果搜索当场坏了。**
同一台手机、同一个出口、`iPhone UA + Referer` 不变,只把 Cookie 加上:

| 客户端 | 搜索(带 Cookie) | 搜索(不带) |
|---|---|---|
| 应用(OkHttp) | `code=0` + `v_voucher` + **零条** | 17~20 条,正常 |
| 设备 `curl` | 20 条 | 20 条 |
| 设备 Chrome | 20 条 | 20 条 |

也就是说,**同一个 Cookie 对 `view` 是解药、对搜索是毒药**,而且毒不毒还取决于客户端指纹 ——
所以在 curl/Chrome 上做的那一轮「带上也没事」**不能**用来给 App 背书。
最终判据只能是端点:见 `getJson` 的 `withCookie` 参数与 `ensureCookie` 的注释。

**验收**(真机、同一出口 124.90.145.233、debug 包):

```
view ok mid=7481602 parts=44          ← 不再 412
resolve candidates=3 ttlMin=115
probe ok #0 code=206
state READY dur=944319                 ← 15:44 的那一集
dumpsys media_session: state=PLAYING(3), position=15514   ← 真的在走
search count=17                        ← 关键词搜索恢复(不再 v_voucher)
```

**教训 / 规律**:
① **「不需要 Cookie」是一个带前提的结论,不是接口的性质。** 同类句子(「不需要签名」「不需要 Referer」)
   写进注释时必须把观测时间、出口、客户端一起写进去;10-28 那句在 10-31 就只对了一半。
② **风控是按端点分别判的,别推成通则。** 同一条链上并存三种形态:`view` 不带 Cookie → **412**
   (硬拦)、搜索带 Cookie → **200 + `v_voucher` + 零条**(软拦)、`spi`/`playurl` 什么都不管。
   软拦最危险,因为它在界面上长得像「没搜到」。
③ **用户问「你到底修了吗」时,先把"装的是哪份包"证掉再谈根因**:版本号 + 包里有没有这次的新代码
   的特征日志行。这次两样都指向"新包在跑" ⇒ 是真 bug 没修完,不是用户装错。反过来,没这一步
   就去解释"可能是旧包",等于把排查方向带偏。
④ **对照实验必须同一台设备、同一个出口、只改一个变量;并且客户端本身也是变量。**
   这次三个客户端(OkHttp / curl / Chrome)在同一组请求头下读数不同,恰恰是定位
   「Cookie 只该给哪个端点」的那把尺子。
### H237. 鸿蒙的 `Http.probeCode` 探不了直播流 —— `request()` 要等整个响应体收完,而流永远收不完

**现象**:实现 1.0.7 的直播流(A 档)时,鸿蒙侧第一版照抄现成的 `Http.probeCode`
(`net/Http.ets:118`)去探「这条地址是不是音频流」。同一个电台地址在 Android 与 macOS 上
一两秒内出结果,鸿蒙上却要一直等到 `readTimeout`(8 秒)才拿到一个 `0` —— 既不报错也不给响应头,
界面上看起来像「这家电台的地址不通」。而同一个地址在设备浏览器里打开立刻出声。

**根因**:`Http.probeCode` 用的是 `http.HttpRequest.request()`,它 resolve 出来的是
`HttpResponse` —— 那份响应体必须装进 `result` 才轮得到构造这个对象。SDK 的
`@ohos.net.http.d.ts` 在 `request()` 的 NOTE 里把这条口径写死了:该 API 只能接收小于 5 MB 的数据
(API 23 起 50 MB),超过就得改用 `requestInStream`。**无限长的音频流永远到不了「收完」那一刻**,
所以那个 promise 永不 settle —— 响应头明明早就到了,它也不给你。`readTimeout` 到点只是把它记成失败。
同一个函数在探普通网页/短响应时完全正常,换到直播流就恒失败:**差别不在网络,在 API 的形状**
(request 是「拿全文」,不是「拿头」)。

**修法**(`net/LiveStream.ets`):

1. 改成 `requestInStream` + `req.on('headersReceive', …)`。这个事件在**响应头到达时**回调,
   不等响应体;拿到就把连接 `destroy()` 掉,不必把整路音频拖下来(与另外两端的
   `call.cancel()` / `completionHandler(.cancel)` 同一个动作,只是名字不同)。
2. `requestInStream` 的 promise 也只在**流结束**时才给状态码,所以它 resolve 出来的 `code`
   不能当判据 —— 收到响应头那一刻码还是 `0`。判定只靠响应头三信号(audio/HLS/icy);
   `code === 0` 一律**不否决**,否则每一条正常的直播流都会被判死。
3. 再加一条硬 `setTimeout`(8 秒)兜底:事件不回调、promise 也不 resolve 的坏情况,
   不能把搜索的转圈永远转下去。`settled` 守卫保证「头先到」与「超时先到」只有一次生效。

**验收**:编译门 `hvigorw assembleHap --mode module -p product=default -p buildMode=debug`
BUILD SUCCESSFUL;真机(iPhone/Android 之外的鸿蒙机)未验 —— 这一轮只到编译门,见 `ROADMAP.md`。

**教训 / 规律**:
① **「能拿到状态码」不等于「能拿到响应头」。** 三端各有一层 API 是「等响应体收完才返回」的
   (鸿蒙 `request()`、macOS `data(for:)`、Android 的同步 `execute()`)—— 对着普通响应它们都好使,
   对着无限流一律卡死。要头就得换**流式**那一层:鸿蒙 `requestInStream` + `headersReceive`、
   macOS `dataTask` + delegate(H225)、Android `enqueue` + 回调里 cancel。
② **同一个函数的适用范围要按「响应会不会结束」划,不是按「HTTP 码多少」划。** 探测类代码尤其容易
   在这里失守:它本来只关心头,却用了「取全文」的 API。
③ **超时兜底要独立于事件。** 依赖被调用方的回调来结束等待,遇到「它既不回调也不报错」就永远转圈;
   硬超时 + `settled` 判重是这类探头的标准形状(与 macOS 的 `HTTP.probeCode`、鸿蒙的 `redirectProbe` 同构)。
### H238. HLS 直播在 Android 上**有 60 秒时长** —— 界面据此恢复进度条,「直播中」变成一条走不完的 01:00

**现象**:1.0.7 的直播流(A 档)在 Pixel 3 上装机验证时,HLS 电台
(`http://ngcdn001.cnr.cn/live/zgzs/index.m3u8`)点进去能出声,但播放页**底部出现进度条**,
读数一路 `00:33 / 01:00` 往上走,快进/快退与「上一集/下一集」也回到可按状态;
而同一版 App 里粘一条**直出 MP3**(`https://lhttp.qtfm.cn/live/4915/64k.mp3`)是正常的「直播中」。
两端同一个 `isLive` 标记、同一条界面闸门,只有 HLS 这一路错。

**根因**:界面闸门写的是 `isLive && duration <= 0`。直出 MP3 给的是 `C.TIME_UNSET`
(logcat `state READY dur=-9223372036854775807`),闸门成立;而 **HLS 直播的"时长"是播放列表窗口的长度**,
Media3 报的是**有限的** `60032`(logcat `state READY dur=60032`)。于是 `duration <= 0` 不成立,
闸门放开,界面按普通单集渲染出进度条与跳转 —— 那 60 秒不是节目长度,是滑动窗口,
进度条永远走不完、拖到任何位置都还是直播。

**修法**(`playback/PlayerController.kt` + `ui/screens/PlayerScreen.kt`):

1. 门面加一条 `liveStream: StateFlow<Boolean>`,值取 `player.isCurrentMediaItemLive` ——
   **这是播放器自己对"这是不是直播"的判定**,HLS 的 `#EXT-X-ENDLIST`、切片的滚动与否它都知道,
   比我们按 mime 猜可靠。在 `onPlaybackStateChanged`、`syncOnce()` 与 500ms tick 三处同步
   (与既有的 `duration` 同源、同频)。
2. 界面闸门改成 `isLive && (duration <= 0 || liveStream)`;`PlayerScreen` 里所有
   「按时间轴才成立」的东西(进度条、快进快退、上一/下一集、逐字稿页)统一改读这一个变量。
3. **倍速控件也一起收起**(见 H239 的第二半):直播是线性源,倍速只会让它偏离直播边缘。

**验收**(Pixel 3 / 1.0.7 release 包,`adb install -r` 覆盖装):

- 修前:进度条 `00:33 / 01:00`(截图即用户看到的那一屏);
- 修后:HLS 与直出 MP3 两种形状进播放页都是**「直播中」+ 无任何时间读数**,
  dump 里 `上一集/下一集` 的父节点 `enabled="false"`(仍在原位,只是按不动);
  播放全程 `Reverb/Player` 日志 5 行,`HistoryStore` / `ListenStats` / `AudioCache` **0 行**(阳性对照:同一次抓取里 Player 有 5 行)。
- 阴性对照:粘一个普通网页地址(`https://www.example.com/`),**没有**「直播流」结果,
  落到关键词搜索的空结果 —— 判据不会把网页当流。

**教训 / 规律**:
① **「时长有限」不等于「不是直播」。** HLS 直播天然有一个有限时长(窗口长度),
   拿 `duration` 当直播判据在直出流上成立、在 HLS 上必然失守。能问播放器的就问播放器。
② **`C.TIME_UNSET` 不是 0,是 `Long.MIN_VALUE + 1`。** 判"时长未知"要写 `<= 0`,
   写 `== 0` 会把直出流判成有长度。同一条在本端与鸿蒙侧都适用(鸿蒙的 `durationMs` 直接是 0,
   macOS 的 `durationMs` 也是 0),三端各自的口径要在注释里写死。
③ **闸门写成 `A && B` 之后,`B` 的取值来源也要跟着进代码注释。** 这一条之所以能被真机抓到,
   是因为验证时**两种流形状各跑了一遍**;只验直出 MP3 的话它到现在还是绿的。
### H239. 鸿蒙的 AVPlayer 对直播**拒绝设倍速**,而拒绝是走 `error` 事件的 —— 重试循环里每秒报一次错

**现象**:同一轮直播流验证,鸿蒙侧点进 HLS 电台后能出声,但日志里每 0.8 秒刷一次
`[Player] 播放错误 generation=<n> Operate Not Permit: The stream is live stream, not support rate`,
紧跟 `[Player] 加载失败,自动重试 1/3`;`generation` 一路涨到 45(每一代都 `prepared → playing → 报错 → 重试`)。
界面上声音断断续续,而 Android 同一路流毫无此现象。

**根因**:`PlayerController.applyRate` 在播放态无条件 `p.setPlaybackRate(rate)`,
而 **AVPlayer 不接受直播流的倍速**。关键在于**它不是抛异常**:调用本身"成功"返回,
失败经 `AVPlayer.on('error')` 异步回来;而本端的 error 处理把任何错误都当成"这一集播不了"⇒
`加载失败,自动重试` ⇒ 重新 `prepare` ⇒ `state=playing` 后 `applyRate` 又发一次 ⇒ 再报错。
**同一个确定性拒绝被当成可重试故障,于是变成死循环。**

**修法**:

1. `applyRate` 在 `current.isLive === true && durationMs <= 0` 时**直接 return**,不发这条命令
   (与界面闸门同一个判据,见 H238)。注释里写清"错误是走事件回来的,`try/catch` 拦不住"。
2. **倍速控件在直播时收起 —— 三端都收**(`PlayerPage.ets` 的 `speedChip`、Android `PlayerScreen.kt` 的
   `SpeedChip`、macOS `PlayerView.swift` 的倍速 `Menu`)。只挡后端不挡界面的话,用户点 1.5×
   会看到标签变成 1.5× 而声音不变,那是界面在说假话;三端统一收起,口径与「不能快进或回看」一致。

**验收**(鸿蒙真机 / debug hap 覆盖装,`install-device.sh`):

- 修前:hilog 里 `播放错误 … not support rate` + `加载失败,自动重试` 成对刷屏,generation 涨到 45;
- 修后:新一轮进程(pid 15081)`generation=1` → `state=prepared` → `state=playing`,
  **之后再无 `播放错误` / `加载失败` 行**;播放页 dump 里 `直播中` 在、`Slider` 0 个、`1×` 文本 0 个、`睡眠` 仍在;
  全程 `HistoryStore` / `ListenStats` / `AudioCache` 只有启动时那 6 行加载日志,播放期间 0 行(阳性对照:同一抓取 `[Player]` 14 行)。
- Android 侧同批改完后重新出包、覆盖装、同一路 HLS 复验:`直播中`、无时间读数、`1×` 文本消失。

**教训 / 规律**:
① **"没抛异常"不等于"被接受"。** 平台把拒绝分成两路(同步抛 / 异步事件)时,只看 `try/catch`
   等于只看了一半。凡是对"能力边界"发命令(倍速、倍率、音轨、清晰度切换),都要在 error 事件里
   按错误语义分类,而不是一律重试。
② **重试前先问"这个错会自己好吗"。** 确定性拒绝(不支持的能力)重试一万次还是同一个结果;
   本端这次把它当成网络抖动,代价是一条无限循环 + 每秒一条错误日志。错误分类比重试次数重要。
③ **后端挡了一层,界面还得挡一层。** 用户看不到日志,只看得到控件;控件能点、点了没效果,
   比控件不在更糟。这一点与 H238 的界面闸门是同一条规律的两个面。
### H240. iOS 工程四套 `.strings` 全报 `input not found`,紧跟一个**没有任何参数的** `Ld __preview.dylib failed`

**现象**:新建 iOS target 后第一次 `xcodebuild build`,四条 `CopyStringsFile`
(分别对应 en / es / fr / zh-Hant)全部报
`error: ... unexpected input file .../en.lproj/Localizable.strings` /
`Build input file cannot be found`,而文件明明在 `ios/Localization/en.lproj/` 下。
同一份日志的**末尾**还有一条更扎眼的 `Ld .../__preview.dylib failed`,退出码非 0,
但**看不到任何 `undefined symbol` / 架构 / 参数** —— 看起来像链接器坏了。

**根因**:`ios/Reverb.xcodeproj/project.pbxproj` 是手写的,四个
`PBXFileReference` 的 `path` 写成了 `<lang>.lproj/Localizable.strings`。
pbxproj 里的相对路径**相对于所在 group**,而这个工程把本地化目录放在 `ios/Localization/` 下;
少写 `Localization/` 这一层,Xcode 就去 `ios/en.lproj/...` 找,自然找不到。
`CopyStringsFile` 失败后,Xcode 并行构建里的其余任务被**取消**;
`__preview.dylib` 那条链接任务正好在同类并行批里,取消被记成 `Ld ... failed` ——
**它不是独立故障,也没有自己的诊断信息**。

**修法**:把四条路径补全成 `Localization/<lang>.lproj/Localizable.strings`
(`PBXFileReference.path`,以及 `PBXVariantGroup` 的引用路径保持一致)。重新 build:

- `xcodebuild ... build` exit 0;
- 包里出现 **4 套** `.lproj`,每套 `Localizable.strings` 非空、`plutil -lint` 过
  (条数以构建时文件的实际内容为准,别把某个快照数字写进判据);
- 那条 `Ld __preview.dylib failed` 一并消失 —— 因为上游不再取消它。

**教训 / 规律**:
① **pbxproj 的 `path` 是相对 group 的,不是相对 `.xcodeproj` 的。** 手写工程文件时,
   本地化、资源、共享源码三者最容易各用一套基准;落盘前拿 `xcodebuild -showBuildSettings`
   与构建日志里的**绝对路径**反查一遍,比盯着 `path = ...` 猜快。
② **并行构建里"没有参数的链接失败"先别查链接器。** Xcode 会把被取消的任务记成失败,
   而取消的根因在**同一次构建的别处**。先扫整份日志里第一条 `error:`,再决定查哪个阶段;
   只看最后一条会把一次路径写错误判成工具链问题。
③ **"编译过了"不等于"资源进包了"。** 资源复制失败在增量构建里可能被缓存掩盖,
   判据要落在产物上:`ls *.lproj` + 每套 `plutil -lint` + 条数(与硬规矩 1 同一做法)。
   `ios/build-ios.sh` 的验收段已经把这三条写成硬断言。
### H241. B 站关键词搜索掺进**与关键词无关**的推荐条目 —— 接口是模糊匹配,出口没有相关度闸

**现象**:按关键词搜「单集」时,视频来源那一路会夹进明显不相干的条目。
2026-11-04 用真实接口逐条读标题量过:「学习资料」20 条里只有 9 条标题与词有关
(还混进擦边/junk),「美食教程」8/20、「播客」13/20 —— 于是列表里既有想找的教程,
也有完全无关的搬运与推荐。用户看到的说法是「搜索结果掺杂了推荐流的内容」。

**根因**:`x/web-interface/wbi/search/type?search_type=video&keyword=…` 是**模糊匹配**,
标题、简介、标签任一命中都算,返回里**没有任何字段**能分辨「这条是推荐塞进来的」
(实测没有 `rec_reason` / `is_intervene` 之类标记,`v_voucher` 只在被软拦时出现)。
所以问题不在请求参数,而在**出口没做相关度判断** —— 直接把接口给的 20 条原样并进单集列表。

**修法**:借鉴 `github.com/houliabc/bilibili-search-purify` 的**严格标题匹配**,
只借这一条思路,不接它的词表(那份脚本的「擦边 / 标题党 / 烂梗」黑名单是主观判断,
换个领域就误伤,也不可验收)。三端同一规则:

1. 关键词与标题都先规范化:小写、去停用词(的/了/怎么/如何…)、去空白/标点/符号;
2. 标题含**整个关键词**即保留;关键词 ≥2 字时,**任意 2 字连续片段**命中也算
   (照顾「学习资料」这类词被标题拆开写的情况);
3. **全被滤空时退回原列表** —— 语义搜索宁可留杂音也不白屏;
4. 日志只加计数 `dropped_irrelevant=N`(搜索词本身仍按 H131 只记词数),不加条目标题。

运行验收(2026-11-04,iOS 模拟器跑的是与 macOS 共用的 Swift 实现):
「学习资料」17 条候选 → `count=6 dropped_irrelevant=11`;「洛天依」20 → 19、丢 1;
「podcast」`count=14 dropped_irrelevant=2 dropped_charge=1`(充电过滤另计)。
Android 真机(「AI」)`count=18`,说明这条路在真机上照常走通。

**教训 / 规律**:
① **参考项目的价值往往是"一条判断",不是"一份词表"。** 先分清它哪部分是可复验的规则、
   哪部分是作者口味;只搬前者,后者一进仓库就会变成没人敢改的魔法字符串。
② **过滤要放在数据出口,并且必须有无结果的退路。** 相关度判断永远可能错杀;
   滤空时退回原列表,让「优化」最坏只等于「没优化」,不会变成白屏。
③ **中文关键词没法用 `adb shell input text` 输入**(只支持 ASCII;Gboard 的拼音候选条
   也不吃 shell 注入的点击),所以中文查询的运行验收走 iOS 模拟器:
   Debug 启动参数 `-search <关键词>`(只在 `#if DEBUG` 里,`Release` 包不存在)。
   Android 侧只能用 ASCII 关键词证明链路通,别把「没跑中文」写成「跑过了」。
④ **iOS 上别在 `.task` 里直接改 `.searchable` 的绑定**:搜索框挂载时会把绑定复位成空串,
   连带 `onChange` 把已提交的查询清掉 —— 表现是「搜索跑了,界面却退回榜单页」。
   修法是等 `.searchable` 挂上再赋值,并让复位那一轮不清 `submittedQuery`(见
   `ios/Reverb/UI/DiscoverView.swift` 的 `-search` 钩子)。
### H242. 低饱和主题下,iOS 的行内按钮与 `Form` 行读成「禁用」

**现象**:2026-11-04 模拟器截图里,设置页「听觉足迹」那一行的标题与副标题都是青瓷色
(主题 accent),而播放页底部四颗动作胶囊的说明字也偏灰绿 —— 看起来像整行「不可点」。
Android / 鸿蒙同一位置都是正文黑 + 次要灰,只有 iOS 这样。

**根因**:SwiftUI 的层级样式**在 tint 上下文里按 tint 解析**。
`Form` 里的 `Button` 标签、以及任何被 tint 的容器里,`.primary` / `.secondary` 不再是
系统的标签色 / 次要色,而是 **accent 的实色与降透明度版本**。本应用允许用户自选低饱和配色
(青瓷、黛蓝等),这些颜色作为整行正文时对比度不足,读起来就是「禁用态」。
`.foregroundStyle(.primary)` 也救不回来 —— 它同样在那个 tint 上下文里解析。

**修法**:

1. **要「像普通可进入行」的按钮**,加 `.buttonStyle(.plain)`,让标签按默认前景色画;
   设置页「听觉足迹」就是这么修的(`ios/Reverb/UI/SettingsView.swift`);
2. **单纯要次要色的小字**,写 `Color.secondary` 而不是 `.secondary` —— 前者是固定语义色,
   不参与 tint 解析(播放页动作胶囊的说明字,`ios/Reverb/UI/PlayerView.swift`)。

**教训 / 规律**:
① **`.primary` / `.secondary` 不是「黑色 / 灰色」,是「当前上下文的前景层级」。**
   带 tint 的容器里它跟随 tint,所以低饱和主题下会同时失去层次和可读性。
   跨端对齐观感时,这一层不能靠「Android 那边 `onSurface` 就是黑」来类推。
② **同一条症状可能有两种起因**:按钮默认样式(tint)与层级样式(解析)。修完要看截图,
   不能只看代码里已经没有 `.secondary`。
③ 这类问题**编译器与 lint 都不会报**,唯一判据是**在真主题下截图看**。
   本轮就是把设置页与播放页在青瓷主题下逐张对比另三端才发现。
### H243. iOS 播放页的下载钮是唯一一颗无字圆钮;而且删除确认会删到下一集

**现象**:两件事叠在同一块区域,2026-11-04 模拟器截图发现。
① 播放页动作区有五颗胶囊(剪藏 / 加入待播 / 频道 / 定时 …),下载那颗却是个 36pt 的**圆形图标钮**,
夹在中间像漏排版的碎件;而且它没有「下载中 / 已下载」的形态,已下载后再点仍然打开发起,
由下载层静默忽略 —— 用户点了「没反应」。
② 删除离线文件要过一次确认框;而确认框开着的时候**播放器会自动续播到下一集**,
确认后删掉的是「当前这一集」的下载,不是按下按钮那一集。

**根因**:
① 下载钮是 iOS 界面骨架第一版单独画的,后面四颗胶囊是后加的,两者没合并成同一组件;
   状态判断写在按钮外面(只看 `downloads.contains`),所以「下载中」根本画不出来。
② 确认动作是**异步的**,而删除目标是**读实时值**(`player.current` / 当前行),中间隔了一段时间。

**修法**:
① 统一成 `downloadPill(_:)`:与其余四颗同一个 `pill` 底座,三种状态(下载 / 下载中 / 已下载)
   各自给字给图标;已下载那一下进确认框,不再静默。
   动作区也从一行 `HStack` 改成 `LazyVGrid(.adaptive(minimum: 100))`,窄屏(SE)不再把末尾那颗挤出屏幕。
② **按下时冻结目标 id**(`pendingDeleteDownload`),确认框只认这个 id;播放器续播不影响。
   同一份冻结也用在剪藏上(`clipEpisode` / `clipPosMs`):生成海报要等封面取回,
   用实时值会把「此刻」渲染成下一集或往后跑几秒。

**教训 / 规律**:
① **同一块区域里的同类控件必须同形。** 五颗里四颗是带字胶囊、一颗是圆钮,
   用户读到的是「这里少画了字」;把状态收进同一颗胶囊还顺带解决了「没反应」。
② **窄屏先算宽度再排版**:320pt 减左右 24 内边距,四颗 100pt 最小宽的胶囊放不下一行 ——
   该类问题用自适应网格,不要靠缩小字号或截断。
③ **任何「确认后再执行」的破坏性动作都要冻结目标**,尤其是这个 App 的播放器会在无操作时
   自动续播。列表里删除下载、剪藏海报是同一类,规则一次写清:`按下那一刻的值`。
### H244. iOS 有 20 处中文字面量没有本地化键 —— 四语用户看到的是简中

**现象**:把 iOS 界面文案与 `Localization/{en,es,fr,zh-Hant}.lproj` 逐条对了一遍,
**第一轮**发现 20 处串**(逐字稿 / 剪藏 / 多选 / 退出多选 / 下一集播放 / 更多 / 移除 /
删除离线文件 / 已下载 / 全部播放 / 已保存到相册 / 分享频道 / 切换订阅排列 /
关闭播放器 / 电台 / 正在生成… / 一条长隐私说明 / 许可页开头 / 设置页转录说明 …)**
在四份 `.strings` 里都没有键。补完后做**反向扫描**(从 Swift 源码抽出中文字面量回头查键),
又抓到 8 处:待播空态、逐字稿的「正在读取… / 需要 iOS 26」、设置分区「提醒」、
导入失败提示「无法读取文件」、电台菜单「下一集」、剪藏预览标题、关于页的 iOS 自述段。它们多是 iOS 端后加的按钮与设置项,
当时只写了简中默认串(本端的简中就是代码里的原文),忘了同批补四语。
于是切到英 / 法 / 西 / 繁中时,这些按钮仍是中文。另有一处更隐蔽:
关于页「播放」那条讲的是 iOS 的能力,而 macOS 同位置那条键里含「系统媒体键」,
直接复用会把 iOS 不可能有的功能写进去 —— 两边需要**各自的键**。

**根因**:本端没有「漏翻译」的编译期检查。键缺失时 `NSLocalizedString` /
`String(localized:)` 只是回落到原文,不报错;而原文恰好是简中,所以只有非简中用户能看见。
再加上简中不单独占一套 `.lproj`(键名即简中),新增串时「改代码」就已经能跑,
很容易漏掉另外四份文件。

**修法**:四处都补上 20 个键(注释 `/* iOS 界面零散文案(此前只有简中,四语补齐) */`),
关于页「播放」那一条改成 iOS 自己的键。验收四条:

1. `plutil -lint` 四份文件都过;
2. 四份键集合**两两相等**(missing / extra 都是 0),条数由脚本现算、不写进文档;
3. `zh-Hant` 扫简体独有字(如「节目 / 页 / 视 / 简 / 机」),命中为 0;
4. 反向扫:从 `ios/Reverb/**` 里抽所有中文字面量,逐个查四份 `.strings` 有没有键,
   剩下的只允许品牌字 `余` 这类例外。

**教训 / 规律**:
① **「回落到原文」是本地化最隐蔽的失败形态**:它不报错、界面也不空白,
   只有懂另一门语言的人才看得出来。所以验收方式只能是对**键集合**做集合运算,
   不能靠肉眼翻界面。
② **别复用键名相近的另一端文案。** macOS 的「播放」支持系统媒体键,iOS 没有;
   共用一条键会让一侧写出不存在的能力(与硬规矩 5「自述会过期」同一个根)。
③ 繁中那份**必须单独扫简体字**。本轮又抓到一条(`节目笔记` 那条键的译文里混了简体),
  说明「翻过一遍」不等于「写对了」。
### H245. iOS 五处交互与另三端不等价(睡眠倒计时 / 倍速显示 / 直播与目录互斥 / 换区不刷新 / 迷你条入口)

**现象**:逐项对比 Android / 鸿蒙 / macOS 后,在 iOS 找到五处「功能都在、但行为不是同一个」:

| 位置 | iOS 原行为 | 另三端 |
|---|---|---|
| 睡眠定时 | 只换图标,看不出剩余时间 | 按钮字就是倒计时(`Fmt.clock`),否则「本集结束」 |
| 倍速菜单 | `%.2g` 把 1.25 印成 `1.2×`、1.75 印成 `1.8×` | 与设置页同口径,选哪档显示哪档 |
| 发现页搜索 | 直播流与目录搜索两条路**同时跑**,直播那块被结果挡在后面 | 识别成直播后不再发目录请求(互斥) |
| 设置换地区 | 榜单不重载,原地留着上一地区的缓存 | 重载(缓存键带 region) |
| 迷你播放条 | 封面点了只展开播放页;没有队列入口与关闭;队列只能在播放页里开 | 封面进频道页、队列与关闭都在底条上 |

**根因**:iOS 界面是在一套骨架完成后按端补齐的,「补齐」按清单勾条目,没按行为逐条对;
两处是复用旧画法(睡眠图标、`%.2g`),两处是数据流没接(换区、搜索互斥),
一处是**嵌套按钮吃掉了内层点击**(`NavigationLink` 放进 `Button` 的 label 里,命中被外层先拿走)。

**修法**:
① 睡眠胶囊文字就是状态:`剩余倒计时 > 本集结束 > 睡眠定时`;
② 倍速用 `%g`,与设置页同一个格式化入口;
③ `search` 里两条分支明确互斥:识别为直播就 `return`,不再发目录请求;
④ `settings.regionOverride` 加 `onChange` 重新拉榜单;
⑤ 迷你条把封面与标题拆成**兄弟**:封面是 `NavigationLink`,标题区是 `Button`;
   队列前、关闭在后,位次与 Android 底条一致;队列用 `sheet` 打开 `QueueView`。

**教训 / 规律**:
① **对齐功能要按「行为」对,不按「控件存在」对。** 本轮最容易漏的正是「按钮在、点了不对」
   (睡眠只看图标、倍速四舍五入、换区不刷新)。
② **嵌套可点击区域是 iOS 的结构性坑**:外层 `Button` / `onTapGesture` 会吞掉内层命中。
   同一行有两种语义时,把它们放成兄弟并各自 `contentShape`。
③ **自动续播会改变「当前集」**:所有依赖当前集的显示(倒计时、下载删除、剪藏)都要
   在进入那一步时冻结取值(同 H243)。
### H246. 改了翻译却没进 iOS 包 —— 本地化有两份副本;`StateView` 又用 `String` 绕过查表

**现象**:2026-11-04 补完四语文案、iOS 编译门全绿之后,把模拟器切到英文启动:
设置页「Sound Footprints」的副标题、字号的当前值 `标准`、书库空态「还没有订阅任何节目」仍是中文,
而同一页的 Theme / Accent color 等旧文案已经是英文。看起来像"新加的键没进包"。

**根因:两层,互不相干**:

1. **iOS 读的是另一份 `.strings` 副本。** 工程里 `Localizable.strings` 的路径写作
   `Localization/<lang>.lproj/...`,而 pbxproj 的 path 相对**所在 group**;
   这个 group 的基址是 `ios/`,所以实际文件是 `ios/Localization/…`,不是 `macos/Localization/…`。
   两份副本长期独立存在,本轮所有翻译都只写进了桌面那份 ⇒ iOS 包里的内容没变。
2. **`StateView.text` 声明成 `String`。** `Text(String)` 走的是**逐字**初始化,
   不查 `Localizable.strings`;所以即便键在表里(如「还没有订阅任何节目」= "No subscriptions yet"),
   所有空态文案在英文界面下依然显示中文。这个类型是界面骨架期留下的,后面所有调用点都跟着绕过了本地化。

**修法**:

1. 把 `macos/Localization` 独有的 35 个键合并进 `ios/Localization` 四份文件;
   两份各自的平台专属键(**iOS 关于页的两条自述** vs **macOS 的「系统媒体键」**)**不互相覆盖**,
   只做"缺哪条补哪条";
2. `StateView.text` 改成 `LocalizedStringKey` —— 带插值的
   `"没有找到「\(query)」"` 会按 `%@` 键解析,不需要额外处理;
3. 重装模拟器后以 `-AppleLanguages (en)` 启动,逐页截图核对。

**验收时踩到的第二个坑**:`.strings` 打进 app 后是**二进制 plist**。
`grep '键名' Reverb.app/en.lproj/Localizable.strings` 恒为 0(文件头是 `bplist00`),
必须 `plutil -p` 才看得到键值 —— 这和硬规矩 1 的「命令没跑成也报 0」同形。

**教训 / 规律**:
① **「改了翻译没生效」先确认目标端读的是哪个文件**,再怀疑缓存。pbxproj 的路径相对 group,
   一个工程里出现 `ios/Localization` 与 `macos/Localization` 两份同名文件时,很容易只改对侧。
② **组件参数的类型决定它走不走本地化**:`String` / `Text(verbatim:)` 绕过查表,
   `LocalizedStringKey` 才查。共享组件(空态、提示条)一次写错,所有调用点一起失效 ——
   本轮就是靠「非中文语言下截图」才看见。
③ **本地化的验收语言不能是简中。** 键缺失只会回落成原文,而原文恰好是简中;
   只有切到 en / fr / es / 繁中才暴露问题(与 H244 同一条)。
④ 二进制产物查文本先看文件头:`.strings` 是 bplist、`resources.arsc` 要按原始字节搜,
   「grep 0 命中」在两侧都不等于「没有」。

**同日补记:权限弹窗说明是另一套文件,而且不会自己进包。**
`NSPhotoLibraryAddUsageDescription` / `NSSpeechRecognitionUsageDescription` 的本地化在每套
`.lproj/InfoPlist.strings`,与 `Localizable.strings` 是两个变体组。iOS target 的资源是**显式引用**
(只有 `ios/Reverb/**` 是 synchronized root group),所以四个文件写好了、`plutil -lint` 也过了,
**只要 pbxproj 里没有对应的 `PBXVariantGroup` + Resources 条目,包里就一份都不会有** ——
权限弹窗照旧显示 `Info.plist` 里的简中基准,英文界面下也就是一句中文。
判据不再靠人眼:`build-ios.sh` 验收段要求每套 `.lproj` 都有 `InfoPlist.strings`、两个键都非空;
阳性对照是抽掉 `en` 那份重跑 —— 编译期就报 `CopyStringsFile` 缺文件(说明引用是真的),
包级判据则用删掉 bundle 里那份副本的复制目录验过,报「en.lproj 里缺 InfoPlist.strings」并 exit 1。
### H247. iOS 冷启动恢复成暂停态时,播放页总时长 0:00 且滑杆满格

**现象**:2026-11-04 真机上冷启动 App,直接开一集上次听过的 B 站单集(恢复成**暂停**态),
播放页显示 `0:11 / 0:00`,进度滑杆停在最右端(满格)。点播放后立刻恢复正常的总时长。

**根因**:`seekBar` 的总时长直接取 `player.durationMs`,而这个量**只由 tick 填**
(AVPlayer 的 `item.duration` 要等条目加载完成后才报)。冷启动恢复是暂停态,不 tick,
所以第一次渲染时它是 0;显示成 `0:00` 是表象,真正变形的是滑杆的 range:
`0...Double(max(1, 0))` 把范围压成 `0...1`,而当前位置是 11 秒(11000 > 1)⇒ 滑块被判为满格。
`max(1, …)` 这层兜底只防了"range 非法导致崩溃",没防"值越界导致显示错误"。

**修法**:总时长在**没有播放器读数时退到条目自带时长**
`totalMs = player.durationMs > 0 ? player.durationMs : max(0, ep.durationSec * 1000)`,
显示与滑杆 range 都用它;播放器真正报出时长之后仍以播放器为准(直播/变长流的时长会变)。
同一条路上「直播中」的判据(`isLive && durationMs <= 0`)不动 —— 它是"是否已知时长"的分支,不是兜底。

**验收**:重装后冷启动、同一集、仍为暂停态,截图读数 `0:11 / 26:23`(条目 1583 秒),
滑杆停在 11 秒处;设备数据 `history.json` 里该集 `durationMs=0`,与根因吻合。

**教训 / 规律**:
① **「未知」用 0 当哨兵时,不能让它进任何 UI 计算。** 先在数据出口把 0 换成已知的替代值
(条目时长),再进显示与 range;`max(1, x)` 只挡崩溃,不挡显示错。
② **编译门与热启动都覆盖不到"冷启动恢复态"**:这条路径只在 App 被系统杀掉后重开时才出现,
真机验收清单里要把「杀进程 → 重开 → 直接进播放页」单列一条。
③ 同形态可以在其它端自查:凡是"播放器/引擎未就绪时该字段为 0"的量(时长、码率、缓冲区间),
都要问一句"它进过 range 或除法吗"。
### H248. 双击底部 tab 回顶:三端底栏都**只上报"换了哪一格"**,而且"新内容进来看不见"

**现象**:2026-11-09 提出两件事 ——
① 列表向下滑很远之后,没有任何"快速回顶"的手段,希望**双击底部 tab** 就回到顶部;
② 「追更」在后台巡检 / 下拉刷新拿到新的一集之后,列表仍停在**上次打开的位置**,
新内容被顶到视口上方,看起来像"没更新"。

**根因**(两条,彼此独立):
① **底栏的事件源不够。** Android 自绘 `GlassNavBar` 只在"选中格变了"时调 `onSelect`;
鸿蒙 `HdsTabs.onChange` 同样只在切换时触发;iOS 的 `TabView` 也只有 `selection` 绑定。
也就是说"点当前这一颗 tab"在三端**根本不会产生任何回调** —— 不是监听写漏了,是系统/自绘层
都没有给这一路事件。双击因此没有落点。
② **列表的滚动位置是"跟着页面活着"的。** Android 的 `LazyListState` / 鸿蒙的 `Scroller` /
iOS 的 `ScrollView` 位置在切换 tab 之后都还在;而追更只往**头部**插新条目,
`LazyColumn` / `List` / `LazyVStack` 都会尽量保持可见内容不动(这是列表该有的行为)
⇒ 新头一条被顶到视口外,用户读到的仍然是上次那一屏。

**修法**:
- **每格一个计数器**(Android `discoverTopToken` / `feedTopToken` / `libraryTopToken`,
  鸿蒙三个 `@State` + `@Prop @Watch`,iOS 三个 `@State` 传入子视图):底栏识别双击后只 `+1` 对应那一格。
- **底栏取原始点击**:Android 在栏的 tap 手势里自己做 380ms 双击窗(因为 `onSelect` 不含"重复点同一格");
  鸿蒙接 `HdsTabs.onTabBarClick`(@since 6.0.0(20),点已选中的也触发),用 `Date.now()` 判 380ms;
  iOS 用零尺寸 `UIViewRepresentable` 在窗口里找到 `UITabBar`,装一个 `numberOfTapsRequired = 2` 的
  `UITapGestureRecognizer`(系统自己按双击间隔判时)。
- **每一列滚自己的容器**:音阁六段各有 `Scroller` / `LazyListState` / `ScrollView`,
  由各页按 `this.seg` 分发 —— 不能共用一个滚动状态,也不能靠"滚到第 0 项"这种全局动作。
  iOS 侧订阅段有宫格/列表两种容器,只滚当前挂载的那一个。
- **追更自动回顶**:判据是**头一条的 id 变了**(不是条数、不是"刷新完成"),且旧值为空时不滚(首次装配)。
  Android 用 `LaunchedEffect(episodes.firstOrNull()?.id)`;iOS 用 `.onChange(of: items.first?.id)`,
  并在 `onAppear` 里补一次"离开时头 id 与现在不同"的检查(见教训③);
  **鸿蒙必须用 `@ObjectLink @Watch` 盯 store 本身**(头 id 一份、订阅集一份),不能写在刷新方法末尾 ——
  页签内容常驻,除了本页自己刷,没有别的"重新进来"时机(装机才发现,见教训⑧)。

**验收**:三端编译门全过(Android `:app:compileReleaseKotlin`、鸿蒙 `assembleHap`、iOS `./build-ios.sh` 六条断言)。
iOS 在模拟器里读了日志 `[TabBar] 双击回顶探针已挂上 items=4` —— 探针确实找到了 `UITabBar`;
追更页注入一档订阅后列表正常渲染。
⚠️ **"双击真的回顶了"这一步在模拟器上做不到**:这台机器的 Xcode 27 不带 `Simulator.app`,
`simctl` 也没有触摸注入 ⇒ 需要**手指在真机(或有界面的模拟器)上点两下**才能补验。

**Android 真机已补验(2026-11-09,Pixel 3 / 1080×2160)**:用 `:app:assembleRelease` 出同证书包
(`adb install -r` 覆盖装,数据没丢),`adb shell input` 逐条点过 ——
发现页分类列表、发现搜索「单集」「节目」两段、追更、音阁历史段,五处**双击当前 tab 都回到顶部**;
**单击**已选中 tab 不跳(双击窗不误伤单击);追更**头一条真变了**时自动回顶
(临时退订 声动早咖啡 → 头部换成 05 Nov 的条目、列表从 9 月中旬位置回到第 0 项;
随后重新订阅,数据已复原),头一条不变时切走再回**不跳**。
音阁待播段当时是空的(无内容可滚);订阅宫格只有 7 个订阅、一屏放得下;订阅/收藏/下载/批注
与独立队列页同样未逐段点过。

**鸿蒙真机已补验(2026-11-09,Mate 60 / 1216×2688,debug hap 覆盖装、数据保留)**:
发现页分类列、发现搜索「节目」「单集」两段、追更、音阁历史段,五处**双击当前 tab 都回到顶部**
(鼠标双击 `uinput -M -b` 与两下手势点击都试过;两下手势间隔实测约 281ms,在 380ms 窗内);
**单击**已选中 tab 不跳。⚠️ **收束态要先把球展开**:播放中向下滚会让底栏收成"球 + 播放条",
三个 tab 此时点不到(设计如此,见 ROADMAP A6),**点球展开后再双击**是正确姿势 ——
这一条验收时要先说清,否则会误判成"双击没生效"。
追更**头一条真变了**时自动回顶:在夹具源里加一条 pubDate 更晚的单集,追更滑到 2026-09 深处,
再从频道页退订一档订阅(触发重聚合)→ 返回时列表已在第 0 项、头条是那条新单集;
**头一条不变**时(重订回同一档)刷新完成后列表**留在原位**。追更的退订/重订均已复原。

⚠️ **这一轮抓到并修掉两个"与 Android/iOS 不同形"的缺口**(原实现只在 `refreshInbox` 末尾比头 id):
① 退订/新订之后追更**不会重聚合** —— 列表里继续摆着已退订那一档的单集,直到手动下拉;
② 别处改了同一个 InboxStore 时**不回顶** —— 因为鸿蒙的页签内容常驻,`aboutToAppear` 只跑一次。
修法是 `@Watch` 盯 `subscriptions`(变了就 `refreshIfStale`)与 `inbox`(头 id 变了就 `scrollEdge(Top)`),
与 Android 的 `LaunchedEffect(subs)` / `LaunchedEffect(head)` 一一对应。改完复验:
退订后头条换成新单集且回顶、重订后那一档的单集回来、双击与单击两条都还成立。

**教训 / 规律**:
① **"能点到"不等于"能收到"。** 容器只上报"状态变了"时,"状态没变的那次操作"就是没有事件源的 ——
   这类需求要先问一句"我想要的这次点击,现有回调会不会触发?",再决定是加事件还是改形态。
② **回顶的令牌必须按"格 / 段"分开。** 一份共享计数器 + 各列各自消费,等于让屏外那些列也收到指令:
   Android 的 `animateScrollToItem` 在未挂载的 state 上会**挂起等待布局**,鸿蒙的 `scrollEdge`
   对未绑定到界面的 `Scroller` 是**静默空操作**,iOS 的 `proxy.scrollTo` 找不到锚点也无声 ——
   三种失败方式都不可见,只有"按格分发"能让"点了没反应"变成"不可能发生"。
③ **屏外的回顶不算数。** iOS 的 `TabView` 在切走的那个 tab 上 `scrollTo` 不生效(视图不在屏上),
   而"人在别的 tab 时追更刷新了"恰恰是最常见的一种情形 ⇒ 需要 `onAppear` 时按头 id 再对一次。
   Android / 鸿蒙的页面是常驻组合的,没有这一层。
④ **iOS 的 `List` 不能插零高锚点**:插一行 `Color.clear.frame(height: 0)` 会变成一条**可见的空行**
   (列表行不是自由布局),所以待播段的回顶改成 `scrollTo(第一条的 id)`;`ScrollView` 那五段才用锚点。
⑤ **iOS 的探针要关 `delaysTouchesEnded`。** 只关 `cancelsTouchesInView` 时,两击手势在"等第二下"的
   那段时间会把 `touchesEnded` 扣住 ⇒ 每次单击切格都慢半拍;两个都关才是"单击照常、双击额外多一次回调"。
⑥ **点的是哪一格用等分算,别去认私有类名。** `UITabBar` 的格子宽度 = `bounds.width / items.count`;
   按 `subviews` 里 `UITabBarButton` 的 frame 命中要匹配私有类名,系统改名就静默失效。
⑦ **`adb shell input tap` 的坐标别按截图目测。** 验收时按 1080 宽的截图量出"节目"chip 中心在
   (433, 570),连点三次都没反应 —— `uiautomator dump` 读到的真实可点区是 `[312,580][558,712]`,
   570 落在 chip 上方的空隙里。**tap 点要么取 dumper 的 bounds 中心,要么连点两下确认不是"点空了"**;
   把"没反应"先归因给代码,会白查一轮(这次差点把搜索分段的回顶判成没生效)。
⑧ **页签常驻就没有"重新进来"的时机,响应式判据必须挂在 store 上。** Android / iOS 的页面在切回来时
   会重跑 effect / `.task` / `onAppear`,所以"订阅集变了就重聚合""头 id 变了就回顶"写在刷新路径里也够;
   鸿蒙的 `TabContent` 建好就常驻、`aboutToAppear` 只跑一次,写在刷新方法末尾等于**只有本页自己
   发起的那次刷新才算数**。装机表现是:退订一档后回到追更,那一档的单集还在、列表也不动。
   判据该问的是"**还有谁会改这个 store**",而不是"我会在什么时候刷新"。
   顺带记一个观测:鸿蒙的 `@Watch` 对一次赋值**回调了两次**(同一毫秒内两次 `refreshInbox`),
   靠 `InboxStore` 自带的 `busy` 防重入挡掉了第二次,没有出现重复请求 —— 但别把防重入当可选项。
### H249. 桌面卡片点开没反应:回调"没被调用"的真相是**它所在的视图根本没建** —— 本机卡在隐私同意门后面

**现象**:2026-11-09 给 macOS 加「继续收听」WidgetKit 卡片。点卡片、或手动
`open 'reverb://player?id=…'`,App 没有任何反应:播放页不出,`.onOpenURL` 里新加的那行日志
一次都没打印。系统看起来像"根本没把 URL 投给这个进程"。

**排查(先把环境排除掉)**:在同样的**锁屏**状态下(本机解锁归维护者,取证时屏幕锁着)搭了三个最小探针:
AppKit 代理版(`application(_:open:)`)、最小 SwiftUI 版(`.onOpenURL`)、挂 `.onReceive` 版。
三个**都收得到** URL ⇒ 系统投递、锁屏、scheme 注册这几层都没问题,问题在本 app。

**根因**:**`RootView` 在这次运行里压根没被构建。** 本机 UserDefaults 里存着 `privacy_version = 3`,
而代码当前要求 `4`(`Data/Stores.swift:382`,同意页正文改版时抬的),于是
`PrivacyGate` 一直显示同意页 —— 它**只在同意之后**才构建 `RootView`(M11 的设计:
未同意时连发现页的联网 `.task` 都不该发出去)。挂在 `RootView` 上的 `.onOpenURL` / `.onAppear` / `.onReceive`
一个都不存在,自然一个都不会跑。**这不是接线坏了,是宿主对象不存在。**

决定性证据:把接收点挪到 `NSApplicationDelegateAdaptor` 的 `application(_:open:)` 之后,
**同意门还挡着的时候**,日志就打出了 `[DeepLink] 系统投递 scheme=reverb host=player` ——
代理不依赖任何视图,URL 确实一直在到达进程。

**修法**:
- 接收点提前到 AppKit 代理(`ReverbApp.swift` 的 `AppDelegate`),URL 交给
  `DeepLinkInbox`(`@MainActor` 单例)缓冲;
- `RootView` 用 `.onReceive(DeepLinkInbox.shared.$arrival…)` 消费,**并在 `.onAppear` 里
  `takePending()`** —— 冷启动 / 同意门未过时 URL 可能先到,视图后建,这一步是"先到后订"的兜底。

**同日 iOS 同形补洞**:iOS 的卡片深链原先只挂 `RootView.onOpenURL`,同一道同意门一样会把它吞掉。
修法不是加代理,而是把 `.onOpenURL` 挂到**同意门外面**的外层视图(`ReverbApp` 的 `PrivacyGate { … }` 上),
收到就 `DeepLinkInbox.shared.post`;`RootView` 就绪后由 `onReceive` / `onAppear` 取走。
缓冲那只类两端同形,只有接收点不同(桌面在 AppKit 代理,移动端在 SwiftUI 外层视图)。

**顺带一个不是 bug 的坑**:刚在 `/tmp` 编出来的 ad-hoc 探针,`open 'xxxprobe://…'` 报
`kLSApplicationNotFoundErr` —— LaunchServices 还没把它登记成那个 scheme 的处理者。
用 `open -a /tmp/X.app '<url>'` 直接指定 App 即可,别据此判断"URL 投递不可用"。

**教训 / 规律**:
① **"回调没执行"先问"回调所在的对象存在吗"。** 隐私同意门、登录门、空态替换这类
   "整棵视图树不建"的设计,会让挂在树上的所有回调(包括深链、埋点、`onAppear` 初始化)一起静默失效。
   这类症状最像"系统没投递",其实是"没人接收"。
② **URL 的"到达"和"消费"是两层。** 到达属于进程(代理可证),消费属于界面。
   把接收放在进程层、把缓冲放在中间,冷启动和门未过这两种时序才不需要各自特判。
③ **锁屏不挡 URL 投递。** 三个探针都在锁屏状态下收到;取证阶段可以放心用日志验投递,
   不要用"屏幕锁着"当作跳过投递验证的理由(它挡的是"看到界面")。

---
### H250. App 与卡片扩展之间没有"通用共享目录" —— macOS ad-hoc 签名用不了 App Group,只能走普通目录 + 沙盒只读例外

**现象**:「继续收听」卡片要读到 App 里的"上次听到哪一集"。iOS 用 App Group 天然可解
(模拟器 ad-hoc 安装不校验 entitlement,2026-11-09 实测能写出状态);macOS 这条路走不通,
而 iOS 的**真机 / TestFlight** 上,免费 Personal Team 的 profile 预计也不含 App Groups 能力(签名结果未实测)。

**根因**:
- 卡片扩展是**独立进程 + 沙盒**,读不到 App 的容器;两边必须有一个共同的落点。
- **macOS 的 App Group 名要求带 Team 前缀**,而本端是 ad-hoc 签名(没有 Team ID),
  组容器建不出来;iOS 的模拟器虽然**不校验**这项 entitlement(实测可写),但真机签名走的是
  provisioning profile,免费团队预计拿不到 App Groups 能力(未实测)。
- 沙盒扩展里 **`NSHomeDirectory()` 返回的是容器路径**,不是用户家目录 —— 拿它拼
  `~/Library/Application Support/...` 会落到扩展自己的容器里,与 App 写的不是同一处。

**修法**:共享契约 `macos/Sources/WidgetContract/WidgetState.swift` 按平台分叉:
- **iOS**:`FileManager.containerURL(forSecurityApplicationGroupIdentifier: "group.com.yuyin.reverb")`;
- **macOS**:`getpwuid(getuid())` 现取真实家目录,写
  `~/Library/Application Support/Reverb/widget/widget_state.json`;扩展 entitlements 只给
  `com.apple.security.temporary-exception.files.home-relative-path.read-only`
  = `["/Library/Application Support/Reverb/widget/"]`(相对家目录、只读、路径要精确匹配)。
- 读不到容器时 App **不写、只记一行**,卡片退回空态:
  `没有 App Group 容器,卡片只能显示空态(免费团队签名没有这项能力)` —— 宁可见到明确的空态,
  也不要崩溃或静默白块。

**教训 / 规律**:
① **同一个"跨进程共享状态"的需求,在四种签名/分发模型下没有同一种解。** 定契约时把
   "容器从哪来"作为平台差异显式写在一个文件里(`containerURL`),别让两侧各自猜路径。
② **沙盒里的"家目录"是容器。** 取用户家目录走 `getpwuid`,取 App 数据走容器 API,
   两个函数的返回值在沙盒进程里不是同一个东西。
③ **`temporary-exception` 是权宜之计,不是设计。** 它被 Apple 明确不推荐;哪天 macOS
   改成 Developer ID + Team 签名,应立刻换回 App Group,别让这条例外沉淀成"架构"。
④ **降级路径要可观测。** 缺能力时那行日志是"为什么卡片是空的"的唯一线索;
   没有它,用户与开发者都只会看到一张什么都不画的卡。

---
### H251. `plutil -extract` 把**键名里的点**当 key path 分隔符 —— 带点的 entitlements 键断言全被自己拦成失败

**现象**:2026-11-09 给 `verify-bundle.sh` 加卡片扩展断言,第一次跑 `selftest-verify.sh`
就有 2 条**正向用例失败**:签名里明明有 `com.apple.security.app-sandbox`,断言却说读不到。

**根因**:`plutil -extract com.apple.security.app-sandbox raw` 里的点被当成**键路径分隔符**
(先找 `com` → `apple` → …),于是报 `No value at that key path`;而 entitlements 的键名
**本身就带点**。这不是签名没进去,是判据的取法错了。

**修法**:用 `plutil -p` 的稳定文本形状 + `grep -F`:
```bash
plutil -p "$ENT" | grep -q -F '"com.apple.security.app-sandbox" => true'
plutil -convert xml1 -o - "$ENT" | grep -q -F -- "/Library/Application Support/Reverb/widget"
```
**同一个断言里的姊妹坑**:扩展的 `.strings` 编译后是**二进制 plist、键是 UTF-16**,
`grep 继续收听` 对字节搜恒为 0;中文键只能 `plutil -extract "继续收听" raw` 取。

**教训 / 规律**:
① **断言脚本必须自己有变异测试。** 这两条如果只跑一次"看起来失败",很容易被当成
   "包没打好"去改打包脚本;是 `tools/selftest-verify.sh` 的阳性对照先把出错的那一侧钉在了判据上。
② **工具的语法会悄悄改变语义。** 点号在 shell 里是普通字符,在 plutil 里是路径分隔符;
   判据里出现"带点的标识符"时要先问"这个工具怎么解释它"。
③ **二进制 plist 不要拿字节 grep 当判据。** 编译后的资源/entitlements 用 plutil 取,
   与 H209 那条"9~15 字节字面量被拆成立即数、整词 grep 恒 0"是同一类错误的不同来源。

---
### H252. 全默认值的 public struct 已经**自动合成** `init()` —— 再在 extension 里补一个 public 版就是重名

**现象**:`WidgetState` 的每个字段都有默认值,但跨模块构造需要公开的无参构造器。
把 `public init() {}` 写进 `extension WidgetState { … }` 后编译报:
```
error: invalid redeclaration of synthesized 'init()'
```

**根因**:存储属性全有默认值时,编译器会在**类型体**里合成一个 `init()`(public struct 的
合成成员/默认构造器是 internal,所以跨模块又必须自己公开一份)。在 extension 里声明同签名,
不会"替换"那份合成品,而是**与它重名**。

**修法**:`public init() {}` 写进**类型体**;`init(from decoder:)` 留在 extension。
两个方向都实测过(8 行最小复现):
- 类型体里显式写了 `init()`,编译器不再合成,正常;
- 反过来把任何自定义 `init` 写进类型体,**合成的 `init()` 会消失**(`S()` 直接报
  `missing argument for parameter 'from'`)—— 所以"哪个 init 放哪"不是风格,决定 API 有没有。

**教训 / 规律**:
① **"extension 里补一个"不适用于初始化器去重。** 合成成员(init / == / Codable)在
   类型体;扩展只做协议实现,不要拿它当"补默认值"的地方。
② **遇到这种报错先写最小复现,别在大文件里猜。** 八行 struct 一跑,
   "合成 vs 显式"的规则当场清楚;在大文件里改来改去只会把错误挪个位置。
③ **跨模块的 public struct 要显式公开构造器。** 合成的默认/成员构造器是 internal,
   编译在本模块里过、被扩展 target 调用时才失败 —— 这类"换个 target 才炸"的错,
   在共享契约文件里尤其常见。

---
### H253. 私有订阅源要的是 HTTP Basic 认证 —— 口令只发给"源自己",重试门槛是"两种编码真的不同"

**现象**:用户反馈一部分 RSS 订阅"是加密的,需要验证用户名和密码才能收听",并提到 AntennaPod 支持。
把同样的地址粘进搜索框,本应用只得到 401(或频道进不去、播放无声),界面上**没有任何地方能输入账号密码**,
而普通源照常工作。自建 WordPress 会员站、有声书服务器、私人托管都属于这一类 ——
它和"URL 里带 token 的私密源"(Patreon 那种)不是一回事:后者 token 就在地址里,粘贴订阅本来就能用。

**根因**:两层。
1. 应用从不发 `Authorization: Basic …`,只把 URL 当公开地址 GET;服务器回 401,而 401 被归进
   "网络/解析失败",于是既不提示要凭据,也没有输入口。
2. 即使输入了口令,Basic 的字符集在 RFC 7617 里**没有规定**(默认 ISO-8859-1,现实里 UTF-8 服务器同样常见)。
   中文口令与 `é` / `ß` 这类字符在两种编码下字节不同;只按一种发,另一种服务器永远解不开。

**修法**(四端同一口径,文件同名/同职责):
- 凭据模型 `FeedCredential`:`header(utf8:)` 生成 Basic 头;`needsUtf8` 只表示"含 Latin-1 表示不了的字符",
  **重试门槛是 `encodingDiffers`**(两次编码出来的头真的不同才值得发第二发)。
- 账本 `FeedAuthStore`(`feed_auth.json`):`get/save/forget/headerFor/headerForUrl`;**只存本机**,
  不进 `BackupManager` 的任何导出段,也不在系统备份白名单里;日志只经 `Logger.endpoint` 记主机。
- `splitUrl`:粘贴的地址**可以带 userinfo**(`https://user:pass@host/feed.xml`),但落库 / 落盘 / 进日志之前
  必须剥掉 —— 否则口令会跟着订阅列表、备份 JSON、频道字段一路走。
- `RssParser`:先按 ISO 发;401 且 `encodingDiffers` 时再按 UTF-8 发一次;两次都 401 → 交界面挑战。
  纯 ASCII 不重试(两次头完全一样,重试等于重放同一个请求)。
- 401 挑战:仓库只发**干净的** `feedUrl`;发现页与频道详情页各自认领,且**只认自己那一个源**
  (`cleanUrl(输入) == feedUrl`);保存后**只有真正读到内容才落盘**,失败的那对不覆盖已有的。
- 音频 / 下载 / 官方逐字稿:经 `headerForUrl` 按**主机**取头 —— 同主机或互为父子域才带;同主机上存了多对
  不同凭据时**一个都不带**(不猜)。第三方 CDN 上的音频因此不带口令,这是有意的取舍。
- 退订时 `forget` 清掉该源凭据(三端都接在退订路径上)。

**已知边界**(四条,都是"暂时不带"而不是"坏了"):
1. **封面图请求不带认证** —— 私有源的台标会回落到占位图。
2. 音频在**不同主机**的 CDN 上时不带凭据(跨源带口令既没有依据,也等于泄露)。
3. **跨主机 302 重定向时的头转发未断言**:播放器由系统 / ExoPlayer 跟跳,是否把 `Authorization` 带过去随平台而定。
4. `http://` 明文源上传的就是明文口令 —— 不阻止(局域网自建源常见),但文档与隐私页必须写清。

**验收**:
- 夹具:`127.0.0.1:8765` 全站 Basic(不填 / 填错都 401;feed、音频、逐字稿同一对凭据);
  `127.0.0.1:8766` **只认 UTF-8 头**,专做重试的阳性对照。
- Apple 共享层探针(直接编译 `macos/Sources/Reverb/Data` 那份源码)对两个夹具跑真实请求:
  **pass=56 fail=0**,含「401 不写频道缓存」「404 不发挑战」「纯 ASCII 不重试」「中文凭据两次头不同」
  「粘贴带凭据的地址能搜到且记的是干净 URL」「退订清凭据」。
- 编译门:Android `:app:compileReleaseKotlin`、鸿蒙 `assembleHap`、iOS `build-ios.sh` 全过。
- **没做的**:三端 401 弹框的**点击流程一帧没跑**(本机无鸿蒙设备,Android / iOS 也没装这一版);
  Apple 探针只覆盖共享层,不覆盖 SwiftUI / Compose / ArkUI 的弹框接线。

**教训 / 规律**:
① **"哪些调用点要带凭据"是一条安全边界,不是功能细节。** 一律带 = 把口令交给任意音频 CDN;
   要按主机收敛,并在**一个函数**里判定(`headerForUrl`),别在每个调用点各写一遍。
② **重试门槛要比较"结果是否真的不同",不是比较"是否含特殊字符"。** `needsUtf8` 与 `encodingDiffers`
   在 `é` 上分道扬镳;拿前者当门槛,UTF-8 服务器上的口令永远试不到第二发。
③ **URL 里的 userinfo 有四个出口要堵**:持久字段、备份 JSON、日志、分享 / 小组件快照。`splitUrl` 是唯一入口,
   它返回的是**已经剥干净**的 URL —— 后来者不要在别的路径再解析原串。
④ **401 是"要凭据",不是"网络坏了"。** 把它归进通用失败,界面就永远长不出输入框;
   与 AntennaPod 对齐时最该抄的是这条分流,而不是某个字段名。
⑤ **"存了凭据还 401"必须能重新输入。** 否则服务器换口令后用户只能卸载重装 —— 挑战里带 `failed`,
   输入框显示"用户名或密码不对"并预填用户名。
⑥ **夹具要两台而不是一台。** 只跑 ISO 服务器,`encodingDiffers` 那条分支永远不执行;
   只跑 UTF-8 服务器,又看不出"纯 ASCII 不重试"。两种各一台,那 56 条断言才都落在真实路径上。
