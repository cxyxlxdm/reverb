# 余音 · Reverb 踩坑记录 HH280–HH309(第 14 块)

> 2026-12-14 自 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) 拆出(文档写作规矩 2:单文件 ≤100 KB),
> 原文照抄、未改一字。索引与其余块见 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md)。
> 原节名「鸿蒙(HarmonyOS NEXT / ArkTS)」是历史遗留(H 号起于鸿蒙侧),条目实际跨端。

### H280. 逐字稿每段「一行铺满、下一行一个字」:尺子 24 字是从没量过的估值,比真机容量多 1

**现象(2026-11-13,用户报)**。鸿蒙播放页第三页的逐字稿,几乎每一段都是
「一行铺满 + 下一行孤零零一个字」。同一份稿在 Android 上也能看到同一形状(更严重,溢出几个字)。
断点还常常落在词中间。

**根因(三个,叠在一起)**。

- **① 分段的"目标字数"比一行的真实容量多一点点。** 三端共用 `CJK_CHARS = 24` /
  `WEST_CHARS = 42`,注释写着"按手机屏宽估的" —— **从没在真机上量过**。
  本轮在 Mate 60(1216×2688 px @3.25 ⇒ 374.2 vp;播放页正文左右各 24 ⇒ 326 vp)上量到
  14 vp 字号一行只放得下 **23 个汉字**。而 `mergeWords` 的 flush 条件是 `len >= target`,
  于是 SenseVoice 那份 1,201 句里 **946 句恰好 24 字**,每句都多出 1 个字换行。
- **② 并句没有上限。** `glueOrphans` 的判据是"碎片本身不足 12 字就并回上一行",
  但没限制并完多长:18 字的行并一个 11 字的尾巴就是 29 字,第二行只剩一两个字。
  并句本来只是为了别让「one.」独占一行,不是"越长越好"。
- **③ 鸿蒙逐字稿的字号与另两端不一致**(本端特有,放大①):正文用 `TypeScale.body`(14),
  Android(`bodyLarge` 16sp)与 iOS(`.body` 17pt)都是十几号字,同一把尺子在本端一行放得更少。

**修法**。

- 尺子改成 **18 / 38**(18 对应 360 dp 小屏:正文 312 dp ÷ 每字 16.5 dp ⇒ 18 个;
  西文按 18 × 2.1 折,又按词断开,余量更宽)。三端同一份改动:`TranscriptLines.kt` /
  `TranscriptLines.ets` / `TranscriptLines.swift`。
- `ORPHAN_CHARS = 12` 换成 **`GLUE_OVERHANG = 2`**,判据写成
  `prev.length + glued.length <= targetChars(prev) + GLUE_OVERHANG` —— 并完必须仍放得进一行,
  超出的尾巴宁可自己成行。
- 鸿蒙五处逐字稿文本节点 `body` → `bodyLarge`(16 vp,行高 24 正好 1.5 倍),与另两端对齐。
- **三端缓存版本一起升**(硬规矩 11):缓存里存的是已经切好的句子,尺子变了不会自动重切 ——
  Android 3→4、鸿蒙 3→4、macOS/iOS 2→3。不升就是"换了尺子等于没换"。

**验收**。

- 单测三端同一批判据:尺子是 18/38;24 个单字词切出来每条 ≤ 20 字;18 字行 + 11 字尾巴保持两条。
  Android `:app:testReleaseUnitTest` 全绿、鸿蒙 `hvigorw test` 48 条 0 失败、
  `swift test` 75 条 0 失败。
- 真机判据:换包后打开素材集,第三页回到「生成逐字稿」(v3 旧稿被删,与第三节那条判据同形);
  重新转写 **413,000 ms 出 1,753 句**、落盘 1,662,348 B / `version: 4` / `complete: true`;
  逐条数下来 **1,552 句恰好 18 字**,超过 20 字的只有 6 句(最长 38 —— 都是行首夹了一个英文词、
  于是按西文 38 锁宽的那几条,换两行但第二行有十来个字,不再出现孤字);
  截图两处(开头、滚到中段)每段都是一行,不再有尾字单独换行;冷启动再进第三页秒显、
  日志 0 条「模型已加载」。
- **未验**:Android 真机这次没有重装重转(只过了单测;它的尺子与鸿蒙同一份改动)。

**教训 / 可复用的规律**。

① **"按屏宽估"的数字必须量一次**。24 这个值看起来留了余量(比 23 大),实际正好跨过临界点 ——
   估出来的值若没进过一次真机,它与"随便填"没有区别。目标字数应当比**最窄那台机器**的容量
   **再小两格**,等于容量就是"每次刚好溢出"。
② **合并/拼接类规则一定要有上限**。只判"这一条够不够短"而不判"合起来多长",迟早合出一行放不下的东西。
③ **同一个功能三端的字号要核对,别只抄结构**。鸿蒙这一处只搬了断行算法没搬字号,
   于是"同一把尺子"两端量出的行数不一样 —— 尺子本身是对的,量的人用的是另一把。
④ **缓存的是"已经切好的结果"时,改切法必须升版本**。这一条与 H60(时间轴口径变了要升版本)
   是同一族:用户设备上那份旧稿不会自己重切,界面上看起来"修了等于没修"。
### H281. 尺子改对之后还剩三种「一行铺满 + 下一行几个字」:先加后判、按首条锁宽、上限算错了那一侧

**现象(2026-11-13,用户报「段落显示还是不对」之后继续查)**。H280 把尺子从 24/42 改成 18/38 并重转,
大部分段落正常了,但装到 Android 真机上仍能看见三种残余形状:

- ① 一行 21 个字 —— 尺子是 18,却有一条比它长 3 个字。例:同一段里
  「4分之1。 另外,面对签约运动员姆巴佩引发的争议,」正好 21 字,上屏折两行、第二行只剩几个字;
- ② 中英混排的整条 25 字 —— 汉字明明占多数,却按西文 38 字锁了行宽;
- ③ 单独一条 27 字的 cue 整条进稿 —— 它该被 `split` 切开,却原样留着。

**根因(三个,互不相干)**。

- **① `mergeWords` 是"先加再看长度"。** 旧写法是攒满一条、`len` 已经加上这一条之后才判
  `len >= target` —— 于是一个条目可能是 2~3 个字,每行实际能到 `target + 3`。
  同一处还有第二个来源:`glueOrphans` 允许把碎片并回上一行,上限写的是
  `targetChars(prev.text) + GLUE_OVERHANG`,而 `prev` 常常是「4分之1。」这种五六个字的短条,
  单看它会被判成西文 38 字 ⇒ 上限 40 ⇒ 把 21 字的长行并出来。**上限必须按并完之后的整行算。**
- **② 行宽是按"这一行第一条"锁的。** `mergeWords` 在 `buf` 为空时用 `targetChars(w.text)` 定
  `target`,而首条常是「4分之1。」这种混排小条目:汉字只有 2 个、长度 5,按"汉字是否过半数"
  判就是西文 38。后面接上汉字,同一行就被撑到 25 字。
  `targetChars` 本身也漏了一种情况:只看"汉字是否占一半"会漏掉「元今年 open a i 一度在部分
  收入指标上落后于 anropic 彭」这种 47% 的混排 —— 按 38 个字符切,一行照样放不下。
- **③ `split` 的提前返回放宽到 1.5 倍行宽、切分窗口取到 `target + target / 4`。** 于是 27 字的 cue
  整条进稿。行宽这把尺子的用途就是"每一条都画得进一行",这一条不能有例外。

**修法(三端同一份改动,`TranscriptLines.kt` / `.ets` / `.swift`)**。

- `targetChars` 增加第二条判据:**有汉字且按字宽折算**(`cjk * 2 + 其余`)超过一行西文容量,
  也按中文行宽走;纯西文仍永远是 38(`cjk > 0` 这个前提不能省,否则 40 个字符的英文 cue 会被
  折算成"宽",又按 18 字硬切)。
- 新增 `headWindow`(一行开头攒够 `CJK_CHARS` 个字符),`mergeWords` 用它判行宽 ——
  逐条重判也不行:中文句里夹一个英文词会让行宽一会儿 18 一会儿 38。
- `mergeWords` 改成**先判后加**:`len + 下一条 + 可能的前导空格 > target` 就先 flush;
  标点条目例外,必须黏在上一行尾(中文排版不允许一行以「,」起头)。
- `glueOrphans` 的上限改成按**合并后**的整行判:`merged.length <= targetChars(merged) + GLUE_OVERHANG`。
- `split` 的提前返回收到 `len <= target`,窗口就是一行;宁可硬切,不越一行。
- **最后一道闸 `fitOneLine` / `fitLines`**:flush 完按**整行**重判行宽,超过"自己的行宽 +
  `GLUE_OVERHANG`"就切开。前两道都只能看到"一行开头":引擎一次吐出整句、或一行开头是一长串
  英文时,`headWindow` 那 18 个字符被英文占满,整行汉字占多数的稿照样被判成西文 38 字。
  这一条是**鸿蒙装机后才补的** —— Android 那份稿碰巧没有这种形状,而鸿蒙同一集的 ASR 不吐标点、
  一行的开头正好落在 `open a i` 上(见上面验收里的 38 字那条)。

**验收**。

- 单测三端各补四条:超一行的整条必被切开、中英混排按字宽折算选中文行宽、首条是混排数字时
  行宽仍按中文、行首是长串英文的混排行仍被切开。Android 89 条 0 失败、鸿蒙 54 条
  `Failure: 0, Error: 0`、`swift test` 81 条 0 失败。
  第二条的第一个版本在 Android 与 Swift 上都是**红的**(Swift 报
  `("21") is greater than ("18") - 4分之1。另外,面对签约运动员姆巴佩引发的`),证明它抓得到这个形状。
- Android 真机(清缓存后重转 10:25 那集,`Reverb/SenseVoice: 转写结束 ok=true 已出 211 句`):
  逐行像素带量到段内间距 36~37 px、段落间距 80~81 px,每 3 行一段,
  所有行都是单行高度(40~42 px),没有折行、没有以标点起头的行。
  (同一判据在前一版上量到 34~36 / 78~79 —— 两次都是同一条结论,数值差来自正文行高与截图时进度线位置。)
- 鸿蒙 Mate 60:缓存版本 7 让 v6 旧稿作废(第三页回到「生成逐字稿」),重转后逐段 3 行、
  每行都是单行高度。缓存文件直接读数:185 句、`version: 7`、**最长 20 字**(4 条,都是 18 字正文 +
  2 字并句余量),18 字 146 条;被 `headWindow` 偏判成西文 38 字的那两行已经拆开 ——
  「亿美元今年 open a i」(14)+「anropic 彭」(9)、「价以及 a i 智能体让 open」(17)+
  「open a i 把上市计划推迟到明」(18)。切成四条之后没有一条再超过 20。
- **未验**:Apple 两端这一轮只跑了单测,没有真机截图(macOS 运行验收固定在另一台机器)。

**教训 / 可复用的规律**。

① **"上限"要按被约束的那个对象算**。并句的上限是**并完之后那一行**,不是上一行 ——
   用上一行判,短条会被判成西文 38 字,上限凭空多出两倍。
② **"先加再看"和"先看再加"在边界上是两种算法**。前者每行能多出"一个条目"的长度,
   条目越短、行数越多,溢出越常见。
③ **样本的形状决定判据的形状**。只看首条、只看"汉字是否过半",都是被最常见的样本教出来的规则;
   真机上那几条反例(混排数字开头、47% 汉字)才是判据该覆盖的。
### H282. targetSdk 升到 37(Android 17):平台目录带小版本、AGP 必须 9.x,升完还多一条运行时权限

**现象(2026-11-14 ~ 15)**。

- 只改 `compileSdk/targetSdk = 37` 后构建直接报
  `Failed to find Platform SDK with path: platforms;android-37`,可 SDK Manager 里明明装着 Android 17。
- 决定升工具链之后,报错换了四种:AGP 9 不认 `org.jetbrains.kotlin.android`;
  开了 Compose 却没装 `org.jetbrains.kotlin.plugin.compose`;
  `Could not get unknown property 'applicationVariants'`;`:app:testReleaseUnitTest` **任务不存在**。
- 装上 37 的包之后,同一 Wi-Fi 下的局域网同步「看起来正常、就是发现不到对端」——不崩、不报错,只有超时。

**根因**。

- **API 37 起平台包按小版本目录发布**:实际落盘是 `platforms;android-37.0`(另有 37.1 / 37.2),
  **没有裸 `platforms;android-37`**;AGP 8.5.2 只按 `platforms;android-<大版本数字>` 精确查。
  编译 API 37 的最低 AGP 是 **9.2.0**(官方 release note),所以这不是"补个目录"能绕的。
- **AGP 9 把 Kotlin 内建了**(9.5.1 解析出 KGP **2.2.10**):不再 apply `org.jetbrains.kotlin.android`;
  Compose 编译器插件成为必需,且版本必须与内建 Kotlin 对齐;
  `android.applicationVariants` 与 `kotlinOptions` / `composeOptions` 老 DSL 一并移除。
  单测变体也变了:AGP 9 默认只建 **debug** 单测,`testReleaseUnitTest` 不存在。
- **Android 17 把「本地网络」拆成运行时权限** `ACCESS_LOCAL_NETWORK`(`prot=dangerous`):
  mDNS 组播、局域网扫描与 47820 直连都要它。不申请**不会崩**,只会静默发现不到对端
  —— 这类"没现象"的故障最容易被当成代码 bug 查很久。

**修法**。

- 根 `android/build.gradle`:AGP `9.5.1` + `org.jetbrains.kotlin.plugin.compose` `2.2.10`;
  `android/app/build.gradle` 去掉 `org.jetbrains.kotlin.android`,`compileSdk/targetSdk 37`;
  wrapper 从 8.7 升到 **9.9.1**(AGP 9 要求 Gradle 9.x)。
- 产物改名走新 Variants API:`androidComponents { onVariants(...) { outputs.outputFileName } }`。
  **文件名不是契约** —— `build-release.sh` 用 `find … -name '*.apk'` 取产物。
- `jvmTarget` 不再单独配:沿用 `compileOptions` 的 17;实测产物 class 头 `cafe babe 0000 003d`
  (`0x3d = 61` = Java 17),这条判据比看构建日志硬。
- manifest 加 `ACCESS_LOCAL_NETWORK`;`SettingsScreen` 的同步入口按
  `SDK_INT >= 37 && checkSelfPermission != GRANTED` 先请求,拒绝弹 `lan_perm_denied`(五语种)。
  36 及以下不弹、也不摆"去设置里允许"那句。
- Gradle 发行包:services.gradle.org 实测约 200 KB/s(135 MB 下不完),
  改用腾讯镜像下载后 **sha256 对齐官方** `d8a18a7a841dd5df825d35a685fad6f2d7f12ac0c280e57b67c27b4a520ba228`
  再放进 `~/.gradle/wrapper/dists/` 并补 `*.zip.ok`。
- 单测门从 `:app:testReleaseUnitTest` 改成 **`:app:testDebugUnitTest`**(本仓单测只测纯逻辑,debug 变体等价;
  产物落 `app/build/test-results/testDebugUnitTest/`)。

**验收(2026-11-15 本机)**。

- `:app:compileReleaseKotlin` exit 0;`:app:assembleDebug` BUILD SUCCESSFUL;
  `:app:testDebugUnitTest` **89 条 / 0 失败 / 0 错误**(14 个 XML)。
- API 37 模拟器(`Medium_Phone_API_37.0`,1080×2400):debug 与 release 都装得上;
  `dumpsys package` 显示 `targetSdk=37`、`ACCESS_LOCAL_NETWORK: granted=false`;
  点「局域网同步」弹出系统权限框("Allow Reverb to find, connect to, and determine the relative position of nearby devices?");
  **拒绝** → 应用弹 `lan_perm_denied`,面板不打开;**允许** → `granted=true` 且面板直接打开(`10.0.2.15:47820`)。
- 授权后的直连路径:模拟器到不了宿主 LAN(192.168.6.x 超时,这是 NAT 限制),改用
  `adb -s <Pixel3> forward tcp:47820 tcp:47820` + 在模拟器里输入 `10.0.2.2:47820`,
  两端都显示配对码 **542 933**(Pixel 3 上显示对方名 `sdk_gphone64_arm64`)⇒ 权限放行后 TCP 直连可用。
- Pixel 3(Android 12 / SDK 31):不弹框,点「局域网同步」面板直接打开(旧系统无此权限)。
- 解包审计(`dist/reverb.apk`):13 条 `uses-permission`(新增项在第 9 行)、
  `RECORD_AUDIO|REQUEST_INSTALL_PACKAGES` = 2、lib/model = 4、seed = 1、源名 = 13;
  `versionCode=9 / versionName=1.0.8 / targetSdk=37 / compileSdk=37`;apksigner `CN=Yuyin Reverb`;
  **270,179,532 B**,`ls -lT` = `Nov 15 21:04:22 2026`;`-newer`(括号版)= 0。
- 文案同步:五语种 `privacy_consent_lan` 各加一句「Android 17 起首次打开时系统询问本地网络权限」,
  `python3 tools/check-l10n.py` PASS;`docs/PRIVACY.md` 与 `site/reverb/privacy.html` 权限表同步。
- **未验**:Android 17 的大屏强制可调整性只在 manifest 上核过(本应用没有 `screenOrientation` /
  `resizeableActivity` 锁定,理论上无影响),**没有平板模拟器实跑**;
  16 KB page size 等 Android 17 其它变更未逐条评估。

**教训 / 可复用的规律**。

① **「装了某个 SDK」要按目录实名核,版本号不是目录名**。`sdkmanager` 里写 Android 17,
   落盘是 `android-37.0` —— 先 `ls platforms/` 再谈工具链。
② **工具链大版本要成组核**:Gradle wrapper / AGP / Kotlin / Compose 编译器四者互锁,
   单升一个只会换一种报错;报错文案里那句 "required" 的版本号才是下一跳。
③ **新运行时权限不以崩溃形式出现**。真机表现是「功能静默失效」时,先查权限是否被新系统拆出去了,
   再查网络 —— 这次两者都占了一半(NAT 另说)。
④ **官方下载慢不等于没装好**:镜像件必须 sha256 对齐官方再放进 wrapper 缓存,
   否则下一次构建的问题会出在分发链上,而不是代码里。
### H283. iOS 实时活动「什么都不发生」的三种真相:缺申报键、调用顺序、毫秒混秒

**现象(2026-11-15,模拟器 iPhone 17 / iOS 27.2)**。

- 代码全绿、编译门 exit 0,装上去播起来,锁屏与灵动岛什么都没有;App 日志里连一行
  `[LiveActivity]` 都没有 —— 不是失败,是**静默**。
- 修好之后能起来,但系统日志每 5 秒一条 `SpringBoard … Activity did update`,
  与 `WidgetBridge.flush()` 同频,像是把 5 秒的进度推送当成了 Live Activity 更新。
- 同一轮里,模拟器上**任何**音频都起不来:内置引导音频与远程 mp3 都是
  `AVFoundationErrorDomain Code=-11800 … 未知错误(-12746)`,重试耗尽;`afinfo` 读那份
  m4a 完全正常(141,562 B / 32.53 s)。

**根因**。

- **① 装的是旧包**:`Info.plist` 的 `NSSupportsLiveActivities` 是在这一轮才加的,但模拟器里
  那份是加键之前编的。缺这个键时 `ActivityAuthorizationInfo().areActivitiesEnabled` 直接是
  `false`,我们的 bridge 在第一个 guard 就 return —— **不抛错、不打日志**,于是看起来像"没接上"。
- **② 调用顺序**:`WidgetBridge.flush()` 原先把 `PlaybackLiveActivityBridge.sync(...)` 放在
  「拿得到 App Group 容器吗」那道判据**之后**。模拟器/免费团队签名下容器不存在,
  函数在到达 sync 之前就 return 了。而锁屏 / 灵动岛**根本不用 App Group**(只有主屏卡片要),
  这条顺序把一条不依赖容器的功能绑死在了容器上。
- **③ 毫秒混秒**:判断"用户是不是拖了进度"用的是外推
  `expected = lastPositionMs + dt * speed`,其中 `positionMs` 是**毫秒**、`dt` 是**秒**。
  少乘 1000 之后 `expected` 每拍只前进约 5 ms,而真实进度每拍前进约 5000 ms ⇒
  5 秒一次 flush 的偏移恒等于一拍长度(实测 `drift=4994`),**每拍都被判成 seek**,
  于是每拍都 `update`。这种错不会崩,只会把系统的更新配额当水喝。
- **④ 模拟器媒体栈是会话级的**:那次 `-12746` 不是素材问题(同一份文件在重启后 `readyToPlay`),
  是模拟器这一"会话"里的媒体服务卡死后,连远程流一起拒。换素材、换 URL 都白换。

**修法**。

- `Info.plist` 加 `NSSupportsLiveActivities=true`,并在 `ios/build-ios.sh` 的验收段加第 2b 条断言
  (`plutil -extract … raw` 必须等于 `true`)—— 这条必须在门上拦,因为它**没有任何运行时症状**。
- `flush()` 顺序改成:算 `WidgetState` → `PlaybackLiveActivityBridge.sync` → 容器判据 →
  `writeArt` → 编码落盘。sync 之前不再有任何提前 return。
- 外推改成 `expected = lastPositionMs + dt * speed * 1000`,并把 `dt` 提成局部常量、
  同一份值同时用于判据与(调试时的)日志,避免两处各算一遍。
- 模拟器遇到 `-11800 / -12746`:**先 `xcrun simctl shutdown <udid> && boot && bootstatus -b`**,
  再判断素材/代码。实测重启后同一条 URL、同一份内置音频都 `readyToPlay`。

**验收(2026-11-15,模拟器,无 App Group)**。

- App 日志:`[Widget] 没有 App Group 容器…`(预期)之后仍有 `[LiveActivity] 已开始
  id=… playing=true`;锁屏 / 灵动岛不依赖容器这一点被这一行同时证掉。
- 系统日志:SpringBoard 注册 `ActivityID`,platter target `com.yuyin.reverb`;
  chronod 拉起 `com.yuyin.reverb.widget`;`WidgetRenderer_Activities` 对
  `listItem`(锁屏)、`dynamicIsland-compactLeading`、`-compactMinimal`、`-expanded`
  四份视图都报 `Evaluated inner view with result: LIVE`,expanded 边界 374 × 99.3。
- 稳态播放 25 秒:`Activity did update` = **0 次**;播放结束那一拍 = 1 次(带 `staleDate`);
  换集时 `[LiveActivity] 已结束:换集` + `已开始` 各一条。
- 编译门 8 条全过(第 2b 条就是这次新加的)。
- **未验**:实际观感(本机没有 Simulator 图形界面,`simctl io screenshot` 不合成
  SystemAperture 那层)、按钮点按(需要人点)、真机(`No Accounts` / `No profiles` 挡住)。

**教训 / 可复用的规律**。

① **"没有日志"要先怀疑门与版本,不要先怀疑逻辑**。这次的 ①② 都不是算法错,
   而是"根本没走到";一个功能既然失败时可能静默,就该在入口处留一条能证明"走过了"的日志,
   并把静默失败的条件加进编译门。
② **单位混算不会崩,只会让频控失效**。凡是"外推 + 阈值"的判据,先把两边的单位写出来
   (`ms` / `s` / `rate`),再看阈值数量级是否与一拍长度同量级 —— 本次 `drift≈5000`
   与 5 秒一拍严丝合缝,那就是单位错,而不是播放器乱跳。
③ **模拟器的媒体故障是会话级的**,换素材/换 URL 是无效对照;重启设备本身才是那个变量。
   与 H156 的"命令没跑成"同构:先确认基础设施活着,再谈被测对象。
### H284. 鸿蒙交接那一行字停在上一次的形态 —— `@Builder` 按值收参,`build()` 重跑了而它没重组

**现象(2026-11-15,Mate 60 真机,debug 包)**。

- 双向交接本身都通(Android 播 → 鸿蒙接、鸿蒙播 → Android 接,读数见 `docs/FEATURES.md`
  2026-11-15 那块)。**鸿蒙这一侧唯一不对的是面板上那行提示**。
- 刚打开面板时写「另一台设备还没有在播放任何内容。」;**对方开始播放之后**,
  下面的「在此设备继续」按钮**出现了、也能点**(点下去确实接过去了),
  而上面那行文字**一直还是「……还没有在播放任何内容」**,位置与集名一个都没出现。
- 换一次状态(对方暂停 → 我方接手 → 对方又播放)之后,**这行字终于对了**,
  但停在上一拍的值(显示「正在播放 · 7:34」,而对方实际已经暂停)。
  也就是说:它**会动,但永远慢一个"重建"的节拍**,而且首帧之后的那一步丢得最彻底。

**根因**。

- 那两行文字原先是 `@Builder hintLine(hint: LanPeerHint | null)`,调用处写
  `this.hintLine(this.handoff.peerHint)`。`@ObjectLink` 的更新确实让 `build()` 重跑了
  (否则按钮不会出现——按钮的判断写在 `build()` 里),但 **`@Builder` 的入参是按值传入的**:
  实参在调用那一瞬间求值并拷进 `@Builder` 自己的状态,**后续 `peerHint` 的更新不会传进去**。
  ArkUI 里 `@Builder` 的重组只看它自己的参数是否"变过",而它拿到的永远是最初那份
  —— 于是 `null → 有值` 这一步在 `@Builder` 内部从未发生。
- 与硬规矩 6 那条「`@Builder` 体内不能声明局部变量」是同一族限制的两个面:
  `@Builder` 在本端既不能承接成员表达式的最新值,也不能在体内算中间值,只能吃字面量/`@Prop`。
- 为什么 Android / macOS 没有这个问题:那两端这一行就是普通视图树里的条件分支,
  每次重渲都重新求值,不存在"参数快照"这一层。

**修法**。

- 把 `if (peerHint !== null) { 正在播放/暂停 + 集名 · 位置 } else { 还没有在播放任何内容 }`
  直接**内联进 `build()`**(`harmony/entry/src/main/ets/view/LanSyncDialog.ets:471-493`),
  `@Builder` 取消。高频刷新那层不受影响:整块本来就是独立子组件 `HandoffSection` +
  `@ObjectLink`(硬规矩 7),重渲仍只落在这一块。
- 原位留了一条长注释,写明为什么不能包回 `@Builder`(就在那行 `if` 上面)。

**验收(2026-11-15,真机,双向各一次)**。

- 正向(Android 播 → 鸿蒙接):Android `dumpsys media_session` 由 `state=3 position=371601`
  变 `state=2 position=375090`;鸿蒙面板**1 秒内**出现「另一台设备暂停在这一集 · 6:15」。
- 反向(鸿蒙播 → Android 接):鸿蒙日志 `交接暂停 id=… at=442778ms`(7:22.8),
  Android `state=3 position=445799`(7:25.8)起播;鸿蒙面板随即变成
  「另一台设备正在播放 … · 7:34」+ 可点的按钮,等对方暂停后又变成「暂停在这一集 · 7:22」。
- 「交接期间关掉面板」那一项:对端显示「另一台设备已离开,交接结束。」(`note` 行,走的是 `build()` 里的条件,没受影响)。
- **未验**:macOS / iOS 面板上的交接运行(见 `docs/FEATURES.md` 同一块)。

**教训 / 可复用的规律**。

① **ArkUI 的"会更新"要按"值从哪条路进来"判断**:`@ObjectLink` / `@Prop` 是订阅,
   **`@Builder` 的参数不是**。凡是"这个值每秒在变"的区块,先用普通组件 + 显式订阅,
   别先包 `@Builder` 省那几行 —— 它省下的是代码行,赔进去的是这一类"半更新"。
② **"按钮能点、文字不动"是最省事的定位形状**:同一块界面里两半一个跟着变一个不变,
   说明**数据到了、渲染路径断了**,而不是数据没到。先看那两半的差别(这里:一个在 `build()`,
   一个在 `@Builder`),不要回头查同步逻辑。
③ 与硬规矩 6 归并记忆:**本端 `@Builder` 既不能算、也不接最新值**,它的适用面只有
   纯静态结构。动态块要下沉成组件(硬规矩 7)。

**附带观察(未定位,2026-11-15 同轮)**:Android 侧发现列表里出现过 `172.17.1.1:47820` 一条,
而同一时刻鸿蒙侧发现 Pixel 3 得到的是正确的 `192.168.6.228:47820`。两端配对与交接都走的是
手输/正确地址那条,`172.17.1.1` 没有参与,因此**没有实证影响,也没有根因**;
怀疑与 NSD/mDNS 解析到的接口地址有关(A 记录可能命中了非本机 LAN 网段的那张网卡)。
下次在别的网络里复现时,先 `ip route` / `ifconfig` 记下各接口地址,再判断是不是同一族问题。
### H285. Android 播放条消散「变成稀疏的大方块」—— 矩阵量的是让位盒、画布原点在另一个空间、粒子画满了格子

**现象(2026-11-16,用户报,Pixel 3 真机 release 包录屏确认)**。

- 点播放条上的 X,鸿蒙是整条化成细碎粒子向上散;Android 却是**一把对齐的小方块**,
  数量明显少、单块明显大,而且**第一帧读成"条子换了个质地"**(马赛克墙),不是"散成渣"。
- 同一时刻两端源码里的物理参数(k=2.4、寿命 600–1000ms、70% 上抛)本来是逐字相同的,
  所以第一反应"参数对不上"是错的方向 —— 差的是**矩形、坐标空间与粒子/格距的比例**。

**根因(四层,前两层叠加才最像"大方块")**。

1. **矩形量在了让位盒上。** 粒子层的矩形来自 `onGloballyPositioned { boundsInRoot() }`,
   而它挂的是 `MiniPlayer` **外层**那个带 `padding(bottom = lift)` 的盒子
   (`Components.kt` 的 `lift = (GLASS_BAR_H + MINI_GAP) * (1f − fc)`):展开态下这份矩形 =
   56dp 胶囊 **+** 64dp 让位 ≈ 330px,胶囊本身只有 154px。行数按"矩形高 / 8.5"算,
   于是 step ≈ 39px、单块 32–44px、总数只剩 ~230 —— 数量与尺寸**同时**错,而且数量是平方级地掉。
2. **画布原点与被测矩形不在同一个空间。** 粒子层的 Canvas 挂在带 `statusBarsPadding()` 的容器里,
   `DrawScope` 的原点在那个容器的左上角;而矩形是**根坐标**。差一个状态栏高(Pixel 3 ≈66px),
   整群碎片被整体画低一截 —— 单独看像"从底栏里冒出来",叠在第 1 条上则更难看出是量错了。
3. **首帧空档。** 撒粒子原先写在 `LaunchedEffect(tick)` 里:点 X 那一下同时置 ghost(条子 alpha=0)
   与 `tick++`,而 `LaunchedEffect` 要等这一帧组合 + 布局之后才跑,粒子再等下一帧才画出来 ——
   录屏逐帧读到过"条子没了、什么都没有"的那一帧。
4. **粒子画满了格子(参数漂移)。** 修好 1、2 之后第一版按"11 行 + 出生接近满格(0.82~1.14 × 步长)"
   去调,期望"第一帧看起来还是一条,只是变成了碎屑" —— 装机录屏第一帧正是**铺满的马赛克墙**。
   对照 `harmony/entry/src/main/ets/view/DissolveParticles.ets` 才看清:那边碎片只有 **0.35~0.70 × 步长**
   (封面 0.55~1.0)、出生带 **0~60ms** 延迟、右区 30% 主色、中段**一律** `#8A8D93`。
   **碎片小于格距**,第一帧才读成"一把渣";铺满格子 + 随机延迟则会读出缺块,于是当时又不得不
   删掉延迟去补洞 —— 两个症状是一个原因。

**修法**。

- `ReverbRoot.kt`(`MiniPlayerBar`):新增 `capsule` 状态,用 `capsuleModifier =
  Modifier.onGloballyPositioned { capsule.value = it.boundsInRoot() }` **单独量胶囊本体**
  (`MiniPlayer` 里挂在那个圆角 `Box` 上,新参数名就叫 `capsuleModifier`);
  `onClose` 里 `onDissolveRequest(capsule.value.takeIf { it.width > 0f } ?: bounds.value)` ——
  兜底分支留着,只用在首帧尚未布局的极端情况。
- `DissolveParticles.kt`:Canvas 上加 `onGloballyPositioned { origin = it.positionInRoot() }`,
  绘制时减掉 `origin`;丢粒子从 `LaunchedEffect` 挪进 **`remember(tick, primary)`**(组合期),
  ghost 与粒子同一帧生效。
- 参数**逐字对齐鸿蒙**:`ROWS = 8.5f`、尺寸 `0.35~0.70`(封面 `0.55~1.0`)、随寿命缩到 65%、
  `delayMs = rnd.nextInt(60)`、右区 `tone < 0.3f` 取主色、中段回到 `#8A8D93`。
  早先把中段大部分调成胶囊底色 `#232B2D` 是给"满格铺满"打的压亮度补丁,碎片变小后不再需要。

**验收(2026-11-16,Pixel 3 / `8CBX1LP64`,release 包覆盖安装,开机播放后录屏)**。

- `logcat -s Dissolve`:`spawn 451 shards rect=Rect.fromLTRB(66.0, 1769.0, 1014.0, 1923.0) step=18.117647`
  —— 矩形 = 948×154 的胶囊本体(与 uiautomator 读到的条带 1780–1912 一致),step 18px,451 粒。
  修前同一条命令读到的是 step≈39、~230 粒。
- 录屏(`screenrecord --time-limit 3`,点击落在 0.8s)抽 61 帧(30fps):第 1–20 帧条子在,
  第 21 帧起爆,第 24 帧(≈100ms)全量粒子云、覆盖范围与胶囊等宽(x 70–1010),第 45 帧(≈730ms)
  尾迹将尽;**没有"条子在 / 粒子不在"的空帧**。前两帧只见到十来粒是 0–60ms 出生延迟的正常形状
  (鸿蒙同样),50ms 内铺满。
- ⚠️ 抽帧必须 `ffmpeg -fps_mode cfr -r 30`;`passthrough` 会按 dts 乱序输出,
  看起来像"先没粒子后有粒子"的假故障(本轮踩过一次)。
- **未验**:鸿蒙 / macOS 本轮没有改动(鸿蒙是效果基准,按它对齐);也没有在 120Hz 机型上看过。

**教训 / 可复用的规律**。

① **画布坐标必须与测量坐标在同一空间。** `boundsInRoot()` 出来的矩形只能喂给根坐标里的画布;
   画布只要被 padding / 状态栏内缩包过一层,就得用 `positionInRoot()` 量一次自己再减掉。
   症状不是"没画",而是"整体偏了一截" —— 那比空白更难归因,先怀疑空间不一致。
② **量控件要量它本身,不是它的布局占位盒。** 带让位/动画 padding 的外层盒子会把矩形悄悄放大,
   而"行数 = 高 / 常数"会把这份误差**同时**放大成粒子更大、更少。凡是"用尺寸推参数"的代码,
   矩形都要从被描述的物体本体上取。
③ **复刻另一端的观感,先抄它的稀疏度,别按"第一帧要像原物"去反推。** 粒子层不需要第一帧
   还原条子的形状;粒子小于格距才读成粒子,铺满格子读成换皮。这一轮先按"满格"试,前后改了六次参数,
   最后逐字照抄 `DissolveParticles.ets` 才对齐 —— 参数"看起来一样"不等于一样。
④ **子帧级的空档只能靠录屏逐帧取证。** "闪了一帧空白"在真机上肉眼几乎不可见,但录屏能把它钉成
   确定性缺陷(本仓 H154 的"包比码旧"也是同一类:靠产物/画面取证,不靠日志推断)。

---
### H286. macOS 设置页按钮下的说明文字被截成一行(省略号)—— Button 标签默认按单行排版

**现象**(2026-11-19,用户报「设置页面很多按钮下方的文字都被挡住了」)。
设置窗口里「局域网同步」「清除缓存」「检查更新」「隐私政策」四行按钮,标题下那句 caption 只显示一行,
超出部分变成 `…`。中文下「局域网同步」那句最长、必中;英文 / 法文 / 西班牙文三条副标题在 460 宽下**都会中**。

**根因**。SwiftUI 在 macOS 上把 **Button 标签当单行**排版:标签拿到的高度只有一行,
Text 于是按单行截断(fixedSize 单独加在 Text 上也没用,按钮样式仍然压着高度)。
行高不会为第二行长出来 —— 不是 grouped Form 的裁切,是按钮标签自己的行数上限。

**修法**(`macos/Sources/Reverb/UI/SettingsView.swift`)。
四处 caption 统一挂 `.captionWrap()`(文件内 `private extension View`):
`.lineLimit(nil)` + `.fixedSize(horizontal: false, vertical: true)` + `.multilineTextAlignment(.leading)`。
前两条让文字按理想高度展开、行高跟着长;第三条把 Button 默认的**居中**改回左对齐(只加前两条时第二行是居中的)。
只给按钮标签里的 caption 用 —— 普通行里的说明文字本来就会换行,加了反而多一个约束。

**取证**。当时会话锁屏(`CGSSessionScreenIsLocked=true`):`screencapture` 出全黑帧、`System Events`
数不到任何窗口,屏幕上的验收做不了。改用**离屏渲染**:`NSHostingView` + `bitmapImageRepForCachingDisplay`,
在 460 宽的真实窗口里渲染同一段 `Form(.grouped)` 行 —— 修前 caption 一行 + `…`,修后两行左对齐、行高随之变高。
`swift build` / `swift test`(92 tests)均通过。⚠️ **这条是离屏取证,不是上屏验收**,解锁后应在真窗口里再看一眼。

**教训 / 可复用的规律**。
① **Button 不是普通文字容器。** 多行标签要显式 `lineLimit(nil) + fixedSize(vertical:)`,
   否则 macOS 默认单行,而且**中文短句往往刚好放得下,只有非中文语种会踩**(与 H217 那条同理)。
② 判"文字截没截断"只能看像素:AX/字符串里是全须全尾的,省略号正好吃掉唯一的那几个字。
③ 截屏全黑、AX 0 扇窗时先查 `ioreg -n Root -d1 -a | grep CGSSessionScreenIsLocked` ——
   那是环境阻塞(要本人输密码解锁),不是应用起不来;别在这一步去改代码。

**2026-11-23 复核:上一版修法不够,同一批说明文字在真窗口里仍被裁掉下半截。**
- **现象**:用户报按钮说明「全都被遮挡了下半部分」;同时设置窗**不能放大缩小**,
  且「足迹 / 备份 / 存储 / 离线下载 / 日志 / 更新 / 关于」里有的行像系统按钮、有的行像纯文本。
- **根因**:11-19 只把 `.captionWrap()` 挂在**内层 Text** 上,可 `Button` 的默认样式仍按控件单行高度
  排版标签,行高没有真的跟着长(离屏渲染看得见字,真窗口里仍被压)。另外两个问题是同一处代码的产物:
  `SettingsView` 里写死 `.frame(width: 460, height: 560)` ⇒ 窗口跟着固定;行有的用 `Button`、
  有的用裸 `HStack` ⇒ 两套视觉。
- **修法**(`macos/Sources/Reverb/UI/SettingsView.swift` + `ReverbApp.swift`):
  ① 抽出 `SettingsRow` / `SettingsRowButton`,所有可点行统一 `.buttonStyle(.plain)`,去掉系统按钮底框;
  ② `fixedSize(vertical:)` 改挂在**标题+副标题的 VStack**上,让整行参与行高计算;
  ③ 固定 frame 改成 `minWidth/minHeight/idealWidth/idealHeight + maxWidth/maxHeight .infinity`,
  并在 Settings scene 上挂 `.windowResizability(.contentMinSize)` —— 只锁下限、上限交给窗口;
  ④ 静态行也走 `SettingsRow`,图标宽度、副标题字号与可点行同形;开新层级的行用 chevron,
  不用按钮底框提示可点。
- **取证**:会话仍锁屏(`screencapture` 全黑、`System Events` 数不到窗口),
  用 `NSHostingView` 离屏渲染真实 `SettingsView`,在 460 / 720 两个宽度各出一张图:
  副标题完整、行高随两行说明变高、加宽后内容跟随铺满。`swift build -c release` 与
  `swift test`(104 tests)通过。⚠️ **仍是离屏取证**:解锁后要在真窗口里再拖一次尺寸、看一眼底部两节。

---
### H287. macOS「检查更新」报失败 —— 先把 403 限额、TLS 瞬时失败与"根本没跑到"分开

**现象**(2026-11-19,用户报「检查更新,也提示检查更新失败」)。设置页那一行显示
「检查失败，看看网络之后再试一次」。

**取证**(全部来自用户本机日志与同参数探针,不是推断)。
- 日志里 update 相关的失败只有两类:2026-11-09 22:17 `[HTTP] 状态 403 https://api.github.com`
  紧跟 `update check got nothing manual=false`;2026-11-11 当天一次下载走 `api.github.com`
  报「TLS错误导致安全连接失败」,随后 `github.com` 直链成功。其余历史检查都成功。
- 本机今天用一个**与 App 同参数**(同 UA、`reloadIgnoringLocalCacheData`、20s)的 URLSession 独立探针
  请求同一 URL:200 / 8 条 release / 1.0.8 带 `Reverb.dmg`;`api.github.com` 0.3s 可达。
  **同一时刻 `github.com` 连 15s 无响应** —— 两个域名的可达性方向会随网络变,不能把任何一侧当恒定前提(同 H199)。
- 锁屏状态下 `RootView` 不构建,挂在它 `.task` 上的更新检测不会执行,也点不了按钮 ——
  所以"用户那一次"没法在本机复现;能证明的是:链路会瞬时失败,失败会原样落成“检查失败”。

**修法**(`macos/Sources/Reverb/Update/SelfUpdate.swift`)。
1. 检测改用 `HTTP.fetch`,**只对"传输层没拿到响应"重试一次**(间隔 1.2 秒);
   服务端给了非 2xx 就不再重试 —— 403 是未带 token 的每小时限额,重试只会多占一次。
2. 把状态码打进日志(`update check http <code>`),解析失败与"没有任何带 dmg 的发布"
   也各有一条独立日志,不再只剩一句 `got nothing`。
3. 请求补 `Accept: application/vnd.github+json`,与 Android `SelfUpdate.fetchLatest` 一致。
4. 补单测 `Tests/ReverbTests/SelfUpdateParseTests.swift`:用真实接口形状的夹具钉住
   「跳过 draft / prerelease、跳过只有 apk 的条目、挑带 dmg 的最高版本、`1.0.10 > 1.0.9`」
   与解析失败时的收缩方向。以前这条链路的纯逻辑一条测都没有,挑错条目只会表现为同一句「检查失败」。
   为此 `parseReleases` / `isNewer` 从 `private` 放宽为 internal,并标 `nonisolated`(纯函数,
   不该继承类的 `@MainActor`)。

**没做的 / 没验的**。没加镜像、没加 token、没改自动检测频率(用户 2026-11 已拍板"还用 GitHub")。
**没有**把这次失败判死成某个根因:403 与 TLS 都是瞬时失败,重试只是给瞬时失败第二次机会;
真被墙到连不上时,用户仍会看到「检查失败」,只是日志里能区分是哪一种。

**教训 / 可复用的规律**。
① 一句话读数("检查失败")背后至少三种原因:限额 / 传输失败 / 代码根本没跑到。
   先把它们各自落成一行日志,再谈修 —— 否则下一次仍然只能猜。
② 桌面端"没有更新日志"不等于"检测没执行":锁屏时 SwiftUI 的 `.task` 不跑,日志文件里一条都没有。
③ 本仓库已经三次看到 GitHub 两个域名的可达性**方向相反**(H199 是 `github.com` 超时而 API 可达;
   本轮反过来也会发生)。排障时两侧都要实测,别按上一次的方向类推。

---
### H288. 鸿蒙 Symbol 图标用 `Image` 画会静默空白 —— `sys.symbol.*` 只能由 `SymbolGlyph` 绘制

**现象**(2026-11-22,播放页动作排改造第一版)。四格动作(保存 / 剪藏 / 批注 / 盖章)在真机上只剩四个文字标签,
图标格是空的;构建 BUILD SUCCESSFUL、运行日志里没有任何报错。

**根因**。第一版把图标写成了 `GlyphImage` —— 它内部是 `Image($r(...))`,给 `sys.media` 位图用的;
`sys.symbol.*` 是 Symbol 字体的字形,`Image` 解析不了,渲染为空。Symbol 只能由 `SymbolGlyph`(本项目的 `Glyph`)绘制。
这与 Widgets 顶部那条老账叠在一起:**`sys.symbol.*` 名字写错同样不报错、直接空白**,所以"构建过了"与"图标画出来了"是两件独立的事。

**修法**(`harmony/entry/src/main/ets/view/PlayerPage.ets`)。动作排四格统一走 `Glyph`;
`GlyphImage` 只留给 `sys.media` 位图。新加的 `Sym.note`(`square_and_pencil`)/ `Sym.seal`(`seal`)
先查 SDK 的 `toolchains/id_defined.json`(type=symbol)再写进代码 —— 表里有名只保证它不会被静默丢弃,
不等于真机渲染得出图形。

**教训 / 可复用的规律**。
① 鸿蒙图标有两个来源、组件不能混用:`sys.media.*` → `Image` / `GlyphImage`;`sys.symbol.*` → `SymbolGlyph` / `Glyph`。
   混用的失败形态是**空白且无日志**,没有类型检查能兜住。
② 图标"不显示"时先查组件、再查资源名 —— 两者都静默,顺序反了会白改一轮。
③ 装机验收必须**看图形**:这一轮四个文字标签齐全、四个图标全空,只扫文字很容易误判通过。

---
### H289. macOS「检查更新」总是失败 —— 把「检测」从有配额的 REST 接口挪到 Atom 流,并给两端补断点续传与后台下载

**现象**(2026-11-23,用户报「macOS 的应用内更新也是无效的,检测更新总是失败」,
同一条需求里还要求 Android / macOS 支持后台更新与断点续传)。

**取证**(全部来自本机同参数探针,不是推断)。
- `https://api.github.com/repos/cxyxlxdm/revert-cast/releases?per_page=20` 返回 **403**,
  `x-ratelimit-remaining: 0`。这是未带 token 的**每 IP 每小时 60 次**用尽,不是仓库或代码问题。
  而 H287 那轮修的是「瞬时 403 / TLS 重试一次」—— 对配额用尽无效,重试只会再烧一次额度。
- 同一时刻 `https://github.com/cxyxlxdm/revert-cast/releases.atom` 返回 **200**,能列出全部 tag;
  直链 `.../releases/download/<tag>/Reverb.dmg` 的 **HEAD** 返回 200 与
  `Content-Length: 6622867`(1.0.9 那份,实测值;新版本同形)。
- 对同一直链发 `Range: bytes=1000-`,经 302 到 `release-assets.githubusercontent.com` 后返回
  **206**,`Content-Range: bytes 1000-2023/6622867`,并带 `ETag` —— 续传在三段重定向之后仍然成立。
- Swift 侧独立探针确认 HEAD 的**落地主机**是 `release-assets.githubusercontent.com`,
  与下载请求的最终主机一致。

**根因**。
1. 检测只有 REST 列表一条路。配额一满就 403,用户看不到「限额」,只看到「检查失败」;
   自动检测与手动点击共用这条死路,所以「总是失败」。
2. 下载只有整包重来:网络一断、应用一退出,已下的几十 MB 全丢;
   macOS 那条下载任务虽然不会因为关闭设置页而立刻取消,但没有 App Nap / 空闲睡眠的驻留保证,
   进程退出后也不留任何可续的东西。
3. Android 的下载虽然跑在前台服务里,但同样是整包重来;链路抖一次就把进度清零。

**修法**。
- **检测主路换 Atom**(`macos/Sources/Reverb/Update/SelfUpdate.swift`):
  `fetchViaAtom` 先读 `releases.atom`,解析 `<entry><title>` 里的稳定版本 tag,按数字逐段降序;
  没有新版就直接返回,一次资产探测都不发。有新版才:
  ① 可选地查一次 REST 列表(`fetchAtomMetadata`)拿 sha256 与 API 资产端点,403 / 超时都当**正常降级**;
  ② 拿不到元数据就对直链发 HEAD(`headSize`)取字节数,落地主机仍过 `trustedHosts` 白名单;
  ③ Atom 整条失败才退回原 REST 列表(`fetchViaAPI`)。
  `directDMGURL` 负责拼直链;预发布 / 带后缀的 tag 由 `isStableVersionTag` 挡掉。
- **续传**(两端同一套判据):
  - 分片 `${fileName}.part` + 元数据 `${fileName}.part.json`(`tag / etag / lastModified / total`);
  - 只有「分片 > 0、tag 相同、总量兼容、至少有一个校验器」才带 `Range` + `If-Range`;
  - 206 必须校验 `Content-Range` 的起点**等于当前分片长度**才追加;200 视为远端忽略 Range,
    截断重写;416 丢掉分片与元数据,下次从 0 开始;
  - 失败 / 进程退出**保留**分片;用户明确取消 / 跳过、字节数或 sha256 不符才删;
  - 最后一包校验通过才改名成交付文件,并删掉元数据。
  macOS 用 `URLSessionDataDelegate` 自己管 Range 与重定向;Android 用 OkHttp 的 `Range` 请求头,
  收尾统一算一次整文件 sha256(续传要先读旧分片,边写边算反而更容易错)。
- **后台**:
  - Android 沿用既有前台服务 `UpdateDownloadService` + partial wake lock,下载与进度都不依赖设置页存活;
  - macOS 让会话属于 `SelfUpdate` 的应用级任务,并用
    `ProcessInfo.beginActivity([.userInitiated, .idleSystemSleepDisabled])` 抑制 App Nap 与空闲睡眠;
    `waitsForConnectivity = true` 让链路短暂断开时等待而不是立刻失败。**没有**改用 background
    `URLSession`:它的 downloadTask 与自管 Range 是两套恢复机制,叠在一起无法判断哪份字节算数。

**验收**。
- 纯逻辑:macOS 新增 `UpdateResumeTests`(校验器缺失 / tag 不符 / 总量冲突 / 206 起点 / 416 与 `*` 总量),
  加上 Atom 解析与资产表两条,`swift test` **112 条全过**;Android 新增 Atom 排序、Content-Range
  与版本比较单测,`testDebugUnitTest` **122 条全过**;两端编译门均 exit 0。
- **macOS 集成测试**(`UpdateDownloaderResumeTests`,3 条):用本地 `NWListener` 起一个 Range 服务器,
  驱动真实的 `UpdateDownloader` —— ① 第一次回 200 只发 600000 B 后 FIN,断言 `.part` / `.part.json`
  留下;第二次请求断言 `Range: bytes=600000-` + `If-Range: "resume-test-etag"`,206 接完 1500000 B;
  ② 服务器忽略 Range 回 200,断言分片被截断重写而不是接在旧字节后面;③ 服务器回 416,断言分片与
  元数据都被删掉。三条均过。
- **Android 真机验收**(2026-11-23,Pixel 3 / API 31,debug 包 + 本地 Python Range 服务器 +
  `adb reverse tcp:8765`):第一次响应只发 600000 B 后 `shutdown(SHUT_WR)`,分片 600000 B 与
  `{"tag":"9.9.9-test","etag":"\"resume-test-v1\"",…,"total":1500000}` 落盘;force-stop 重启后
  第二次请求带 `Range: bytes=600000-` 与 `If-Range: "resume-test-v1"`,服务器回 206,
  收尾文件 1500000 B,拉回本机 `shasum -a 256` 与源文件**逐字相同**。另一轮服务器故意忽略 Range
  回 200,最终 sha256 同样相同(截断重写路径)。临时测试入口与 `127.0.0.1` 白名单已全部撤掉。
- 网络形状:上面的 403 / Atom 200 / HEAD 200 / Range 206 都是本机实测,不是文档互证。
- **未做**:没有在真实 GitHub 链路上跑完整 200 MB 级安装包的中断续传;macOS 的 UI 运行验收仍受锁屏限制;
  `dist/` 未重打。

**教训 / 可复用的规律**。
① **有配额的接口不能当唯一检测路**。配额用尽与「仓库没发布」「网络不通」在用户侧是同一句话;
   换一条不占配额、且走另一条网络链路的读法(Atom),比加 token、加重试都更贴近「零后端」的约束。
② **续传的正确性不在「接上了」,在「接的是同一段」**。没有 ETag/Last-Modified 就不续;
   206 必须校验起点;200 / 416 必须能退回整包。少任何一条,坏包会一路走到安装器。
③ 「后台下载」在两端不是同一个东西:Android 是前台服务 + wake lock;macOS 是进程级会话 + 抑制 App Nap。
   桌面进程被退出后没有后台继续,只能下次启动续传 —— 这条边界要写进对外说明,别让用户以为是断点续传的替代。
④ 两套恢复机制不要叠用(background URLSession + 自管 Range),否则失败现场连「哪份字节算数」都判断不了。
### H290. macOS 设置窗拉不动、局域网同步面板默认高度只有 170 —— SwiftUI 的 Scene 级尺寸偏好不是唯一写入者

**现象**(2026-11-23,用户报「macOS 设置窗口还是无法拉伸,局域网同步默认高度太低,需要滚动条上下滚动才能显示」)。
1.1.0 的设置页改过 `.frame(minWidth:idealWidth:maxWidth:)` 并给 `Settings` 场景加了
`.windowResizability(.contentMinSize)`,自述里也写了「设置窗口可以自由放大缩小」——
但用户实测仍然拉不动;局域网同步 Sheet 打开后要在一个几十点高的滚动框里翻找地址与手动输入。

**取证**(AX 读窗口与本机实跑,不是看代码推断)。
- 设置窗:`AXSize` **不可设置**(`sizeSettable=false`),900×588;`styleMask.rawValue = 32771`
  = `titled + closable + fullSizeContentView`,**没有 `.resizable`**。`.windowResizability(.contentMinSize)`
  已经挂在 `Settings` 场景上(`ReverbApp.swift`),被 macOS 27 的 SwiftUI 直接忽略。
- 局域网 Sheet:`AXSheet` 460×**170**,内部唯一的 `AXScrollArea` 420×**30** —— 那 30pt
  就是用户说的"要滚动"的全部高度。
- 探针(SwiftUI 视图挂窗时补 `styleMask.insert(.resizable)`)第一次补上后日志显示
  mask 32771 → 32779 → **又被写回 32771**;点一下主窗口再回设置窗,补丁消失、`sizeSettable` 回到 false。

**根因**。
1. `Settings` 场景的窗口配置不受 Scene 级偏好控制:SwiftUI 在**每次 key/main 切换**时都会把
   `styleMask` 重写成 32771。只在视图挂上窗口那一刻补一次 `.resizable`,会被下一次点击擦掉 ——
   "改过参数"不等于"窗口听你的"。
2. Sheet 只给了宽度没给高度:SwiftUI 的 sheet 按内容"理想高度"压缩,而 LAN 面板是
   `ScrollView + 固定 footer` 的形态,没有高度参照,于是被压到 170,滚动区只剩 30pt。

**修法**。
- `macos/Sources/Reverb/UI/SettingsView.swift` 新增 `SettingsWindowConfigurator`(`NSViewRepresentable`):
  挂窗时补 `.resizable` 并设 `contentMinSize = 460×560`、`maxSize` 交给屏幕;同时对该窗口的
  `styleMask` 加 KVO —— 看到 `.resizable` 被摘掉就在**下一轮 runloop** 再补。补上会触发一次
  KVO(true),判据直接跳过,不会自激。视图摘窗 / deinit 时移除观察。
- `macos/Sources/Reverb/UI/LanSyncView.swift` 的 macOS 分支由 `.frame(width: 460)` 改为
  `.frame(width: 460, height: 560)`:内容多时内部仍可滚,但首屏的地址、附近设备、手动输入、
  底注与「关闭」都在可见区内。

**验收**(临时 .app:`swift build -c release` + ad-hoc 签名,不动 `dist/`;自动化先 `activate`
把 app 置前,否则第一次点击只做激活)。
- 设置窗:`AXSize` `sizeSettable=true`;真拖右角 460×588 → 572×692 → 692×782;
  继续缩小钳在 **460×588 帧**(= 内容 460×560 + 标题栏);切换 key 到主窗口再回来仍能拖;
  ⌘W 关掉再 ⌘, 重开(帧自动恢复)后仍能拖。
- 局域网 Sheet:`AXSheet` 实测 **460×560**,内部滚动区 **420×406**(原 420×30);
  截图里标题、本机名与地址、附近设备、手动输入框、「关闭」全部首屏可见。
- `swift test` **112 条全过**;`swift build -c release` exit 0。**四端 `dist/` 未重打。**

**教训 / 可复用的规律**。
① **Scene 级偏好不是唯一写入者**。`windowResizability` / `defaultSize` 这类修饰符对 `Settings`
   场景不生效,而且 SwiftUI 会在 key/main 切换时重写 `styleMask`。补底层样式必须带
   "复位即补"的监视,只在生命周期回调里补一次等于没补。
② **sheet 的尺寸要看两层证据**:sheet 自身的 size 与**内部滚动区**的 size。只报"sheet 很小"
   说不清内容是被压还是被藏;460×170 / 滚动区 30pt 这一对读数才定位到根因。
③ **"能拉伸"必须真拖一次**。`AXSize` settable、`styleMask` 含 `.resizable`、实际拖动三件事
   都可能分叉;自动化拖拽前先把 app 置前,否则第一次鼠标按下只会激活窗口。
### H291. 用启动参数验收功能开关,四项全给 NO 界面却全开 —— NSArgumentDomain 存的是字符串,`as? Bool` 静默落回默认

**现象**。2026-11-23 iPhone 16 Pro 真机验收 1.1.0 聚合开关(逐字稿 / 电台 / 投放 / 局域网同步)。
Debug 包按 `-transcription_enabled NO -cast_enabled NO -radio_enabled NO -lan_sync_enabled NO`
启动,界面却与默认态一模一样:底栏仍是 5 格(电台在)、播放页仍有 AirPlay 按钮与「逐字稿」。
同一组参数在模拟器上也一样「没反应」。

**取证**。先在 Mac 上写了个 20 行探针(`swift` 直接跑),读 `UserDefaults.standard`:
`-transcription_enabled NO` 落进去后 `object(forKey:)` 是 `Optional(NO)`、类型是 **String**,
`as? Bool` 返回 nil;而 `bool(forKey:)` 返回 false。iOS 侧代码读的恰好是
`d.object(forKey: key) as? Bool ?? true` —— 转换失败被 `?? true` 吞掉,四个开关恒真。

**根因**。命令行启动参数进入的是 **NSArgumentDomain**,该域的值一律按**字符串**存;
`UserDefaults` 只有 `bool(forKey:)` / `integer(forKey:)` 这类方法会做字符串→数值的转换,
手写 `object(forKey:) as? Bool` 不会。`?? true` 又把"类型不匹配"伪装成"用户没设过",
所以参数看起来被接受、实际一行没生效 —— 与 H156 的"命令没跑成,读数却是 0"是同一类静默兜底。

**修法**。共享层 `macos/Sources/Reverb/Data/Stores.swift` 增加 `featureFlag(_:_:)`:
先 `as? Bool`(正常持久化路径),再 `as? String` 走 `(s as NSString).boolValue`(启动参数路径),
两者都没有才回默认 `true`。四个开关的读取全部走它。macOS 与 iOS 共用这份代码,
所以两端验收参数同时恢复。

**验收**(iPhone 16 Pro,Debug 包经 `devicectl` 安装;`CODE_SIGN_ENTITLEMENTS` 指向空 entitlements,
只为绕开免费 Personal Team 签不了 App Group,**仓库签名材料未改**)。
- 默认启动:底栏 5 格,播放页 AirPlay 与「逐字稿」入口在。
- 四项全 NO 启动:底栏 **4 格**(电台消失),播放页 AirPlay 与「逐字稿」均不在,
  只剩 简介 / 待播 / 剪藏 / 下载。
- 去掉参数重启:回到 5 格(参数不落盘,不污染持久化状态)。
- iOS 编译门 `build-ios.sh` 全绿;macOS `swift build -c release` exit 0、`swift test` 112/0。
- **未能上真机验的**:功能开关 sheet 内点按切换、切电台后直播流即时停止、杀进程后开关持久化
  —— 这些要点击注入,本机 WDA 安装反复失败(2026-11-09 起 `host_command_failed`),
  只到模拟器 / 代码路径。局域网行隐藏同理:它在设置列表深处,截图到不了,判据是
  `SettingsView.swift` 的 `if settings.lanSyncEnabled { lanSection }`。

**教训 / 可复用的规律**。
① **NSArgumentDomain 是字符串域**。任何 `as? Bool` / `as? Int` 的形状在启动参数上都恒失败,
   要兼容验收钩子就得显式转换,或统一按 `bool(forKey:)` 的语义读。
② **`?? 默认值` 会把类型不匹配伪装成"没设过"**。凡是靠参数翻面的行为,必须有读数证明参数
   真的生效 —— 本次是同一台真机上"5 格 vs 4 格、有 pill vs 无 pill"的成对截图。
③ 阳性对照:先确认参数**能给界面带来变化**(4 格确实出现了),再谈"关闭后某入口没有"。
   否则"全 NO 没变化"和"参数根本没被读"这两种解释无法区分。
### H292. 从旧版恢复资源时删掉已有麦克风用途文案,资源编译先炸 —— `$string:perm_microphone` undefined

**现象**(2026-11-24)。1.1.0 语音搜索已在 `module.json5` 声明 `ohos.permission.MICROPHONE`,
但恢复电台旧代码时把资源文件也退回旧版,`hvigorw test` 随即在 Resource Pack 阶段失败,
报 `$string:perm_microphone` undefined;ArkTS 类型检查还没开始。

**根因**。`perm_microphone` 在 HEAD 的五语种资源里本来就有,误删它的是"整份资源回退旧版"这个动作,
不是最初只写了权限声明。`tools/check-l10n.py` 只比较各语言之间的键集与用字,某个键在五份文件里
**同时缺失**时仍会通过,所以它抓不到"代码/清单引用了不存在的键"。

**修法**。以 HEAD 资源为基线,只叠加电台相关文案,恢复 `base / zh_TW / en_US / fr_FR / es_ES`
里已有的 `perm_microphone` 与搜索历史/语音搜索键;随后重跑资源体检、单测与 `assembleHap`。

**验收**。`python3 tools/check-l10n.py` exit 0(Harmony 493 键,五份键集相等);鸿蒙单测
`Tests run: 69, Failure: 0, Error: 0`;`assembleHap` 成功并产出 `entry-default-signed.hap`。

**教训 / 可复用的规律**。
① **新增权限 = 声明 + 用途文案 + 同意页自述 + 五语种资源**是一组,不能只改 `module.json5`。
② 跨语言键集相等只证明"五份一样",不证明"代码引用的键存在";资源编译与真实页面冒烟不能省。
③ 纠正局部问题时不要整份回退旧版;先以当前提交为基线,只重新叠加需要的那几处改动。
### H293. 恢复旧版容器时删掉搜索历史接线,ArkUI 编译报 custom component 缺属性

**现象**(2026-11-24)。恢复电台完整代码后跑 `assembleHap`,报
`The property 'searchHistory' in the custom component 'DiscoverPage' is missing`。

**根因**。1.1.0 的 `DiscoverPage` 已把搜索历史改成 `@ObjectLink searchHistory: SearchHistoryStore`,
HEAD 的 `AppContainer` / `Index` 也已有创建、加载与传参;误删接线的是把 `AppContainer` 整份退回到
`84cd47f^`。编辑器只检查页面本身时看不出来,一到组件实例化才暴露。

**修法**。以 HEAD 恢复 `AppContainer` / `Index` 的 1.1.0 接线,只额外叠加电台账本上下文与
`RadioPage` 的 `stations` / `full` 两个 prop。不删除页面的新 prop,也不伪造空 store。

**验收**。`assembleHap` 通过;最终 HAP 覆盖安装后,发现页与电台页均可正常进入。

**教训 / 可复用的规律**。
① 给页面新增 `@ObjectLink` / `@Prop` 时,要同时检查**容器创建、生命周期加载、根页所有权、调用点传参**。
② 编译错误指向"缺属性"时先补数据链,不要把新功能降级成空实现来让编译过去。
③ 与 H292 同源:整份文件回退会顺手删掉同文件里的无关新功能,必须做逐行 diff 复查。
### H294. 功能开关标题与说明直接显示键名 —— 四键在五语种里缺失

**现象**(2026-11-24 真机)。设置页「功能」区与弹层显示 `sec_features`、`set_features`、
`set_features_sub`、`dlg_features_title`,不是中文文案。

**根因**。当时工作树里的鸿蒙五份 `string.json` 缺少这四个键。与 H292 同族:键集体检发现不了
"所有语言都缺同一个键",ArkUI 又把缺失资源回退成键名。HEAD 已有这些键,修复时保留它们并更新
`set_features_sub`,加入「完整直播电台」,而不是另起一套重复键。

**修法**。以 HEAD 资源为基线保留 `sec_features / set_features / set_features_sub / dlg_features_title`,
简体说明写成"关闭不需要的模块:逐字稿、电台、完整直播电台、投播、局域网同步",其余语言按本地语义翻译。

**验收**。最终 HAP 覆盖安装后,真机设置页显示「功能 / 功能开关」与完整说明;弹层标题、五项开关和
「完整直播电台」说明均为中文,上述四个裸键命中数均为 0。

**教训 / 可复用的规律**。
① **资源编译通过 ≠ 页面文案存在**;缺失键常常直到渲染才显形。
② 新增界面区块时,先列 `L.s('…')` 的键清单,再逐语言落资源;真机必须真打开一次该区块。
### H295. 把"隐藏完整电台"误做成"删代码删清单" —— 界面门控与包体裁剪是两种需求

**现象**(2026-11-24)。维护者要求通过开关隐藏我的电台、热门、随包精选与增删改,并允许用户手动开启;
第一次实现却删掉鸿蒙电台管理 UI、`StationStore.seedStations`、`radio_stations.json`,还把
`shared/radio/sync.sh` 改成只分发三端,提交为 `84cd47f`。这既违背"可手动开启",也误删了应保留的数据路径。

**根因**。把"隐藏"按"合规裁剪"处理,混淆了两条判据:运行时开关只决定界面显不显,包体裁剪才决定
资源与代码是否还存在。ArkTS 没有 DCE 这条事实不能反推"用户要隐藏就必须删文件"。

**修法**。从 `84cd47f^` 恢复完整电台代码与随包清单,保留既有账本和备份路径;新增鸿蒙独有
`radio_full_enabled`,默认 `false`,由 `@Prop @Watch` 立即驱动 `RadioPage`。关闭时隐藏全部管理面,
只留搜索与试听;开启时恢复完整 1.0.9 形态。当时另三端不加开关(Android 的同口径实现见 H296)。
用**新提交**纠正,不改写已推送历史。

**验收**。Pura 80 Pro 真机走通默认关闭(只有搜索提示、无标题栏加号)→ 开启(我的 / 热门 / 精选、
CNR/CCTV 条目、添加 / 编辑器 / 删除确认恢复)→ 再次关闭(回到仅搜索);搜索 `jazz` 能返回目录结果。
原「电台」总开关关闭时底栏入口消失,重新开启后恢复。`shared/radio/sync.sh --check` 四端一致;
最终 debug HAP 解包处理 33 个条目,`radio_stations.json` 1 份(3520 B),CNR / CCTV / qtfm / myalicdn
命中数分别为 2 / 2 / 12 / 2,证明代码、账本路径与随包资源都仍在,不能报"包里没有"。

**教训 / 可复用的规律**。
① 需求说"隐藏 / 可开启"时,默认实现必须是**可逆的运行时门控**;只有明确说"移除 / 包里不能有"
   才动代码与资源。
② 纠正已提交的错误实现时,先恢复被误删的能力,再加正确的控制点;不要用回滚整条提交的方式
   把同文件里的无关 1.1.0 工作一起丢掉(H292 / H293 就是这次整份回退带出的回归)。
### H296. Android 只隐藏电台区块仍会后台拉热门 —— 界面门控必须同时管住 ViewModel 副作用

**现象**(2026-11-24)。Android 按鸿蒙口径加上默认关闭的「完整直播电台」后,如果只把列表区块包进
`if (radioFullEnabled)`,关闭时页面看似只剩搜索,进页、清空输入、空词搜索与失败重试仍会调用
`RadioBrowserSource.popular()`;随包精选也仍会读取。用户没有要求热门,网络请求却已经发生。

**根因**。`RadioViewModel` 原来把"输入为空"永远解释为"回到热门",这个语义只写在 UI 调用约定里,
方法本身不知道当前是完整电台还是仅搜索。给 Compose 区块加门控不会改变 ViewModel 的执行路径。

**修法**。`onQueryChange` / `ensureDirectory` / `search` / `retry` 显式接收
`loadPopularOnBlank`,由 `radioFullEnabled` 决定;仅搜索模式遇空词先递增 `requestGen` 作废在途请求,
再落到 `DirectoryState.Idle`,不读热门缓存也不发请求。`seedStations()` 只在开启时调用;
关闭开关同时清掉编辑器与删除目标、重置保存态,编辑器与删除确认也各自加门控。
完整模式仍沿用原来的热门、精选与添加 / 编辑 / 删除逻辑。

**验收**。Android `testDebugUnitTest` 122 条、`compileReleaseKotlin` 与五语种体检通过。API 37 模拟器
实测默认关闭只有搜索框与提示;开启后我的电台、热门、精选、添加 / 编辑器 / 删除确认恢复;
再次关闭后全部管理面消失。关闭态搜索 `CNR` 返回结果且行尾只有试听标记,点第一条出现直播迷你条;
清空后回到提示,`shared_prefs` 的 `radio_full_enabled=false`,此前加入的 `stations.json` 仍有 1 条。
本轮没有实体 Android 手机,运行判据到模拟器为止。

**教训 / 可复用的规律**。
① **隐藏功能不能只包渲染节点**:初始化、空态、重试、缓存读取与在途请求都要按同一个开关分流。
② 空输入在完整模式是"热门",在仅搜索模式是"无操作";把模式作为参数传进状态层,比让 UI 先猜再绕过更稳。
③ 关闭时除了隐藏结果,还要让旧请求代次失效,否则慢响应会把用户已经收起的内容重新填回来。
### H297. 把上游预编译库里的 `/home/runner/` 当成本机路径 —— 审计词必须能指回构建来源

**现象**(2026-11-24)。Android 1.1.0 解包审计时,`/Users/` 已为 0,但两个 native 库里仍有大量
`/home/runner/` 命中,一度被读成"构建机绝对路径没有清零"。

**根因**。本次语音库不是本机编译,而是 `android/tools/build-asr.sh` 下载固定 sha256 的
sherpa-onnx / onnxruntime 预编译 AAR 后解出。`/home/runner/` 是上游 GitHub Actions 的构建路径,
在下载时就存在于二进制里;`/home/` 只能说明"某个 Unix 构建环境",不能说明"本机"。把本机痕迹
判据写成 `/Users/|/home/` 会把上游 CI 与维护者设备混为一谈。

**修法**。本机路径判据只保留 `/Users/`;另列 `/home/runner/` 为上游来源信息,不参与"泄露/未泄露"
判定。核对 AAR sha256 仍等于脚本固定值
`a8d09d1d32f3eb8520482c6d3d43fae674681c5b050385967c70a3c2c9bf0ee7`,不为消除字符串篡改二进制。
同步订正 `docs/LOCAL-ASSETS.md`;本次审计不再沿用 Skill 的 `/Users/|/home/` 旧口径。

**验收**。1.1.0 APK 的 `libonnxruntime.so` 与 `libsherpa-onnx-jni.so` 对 `/Users/` 均为 0;
`/home/runner/` 有命中但能逐串指回上游 sherpa / onnxruntime 路径。功能资源与权限审计仍全部通过。

**教训 / 可复用的规律**。
① 隐私审计词不是越宽越安全;"路径来自哪台机器"要先查构建来源,再看字符串。
② 第三方预编译产物自带的上游构建路径与本机编译嵌入的路径,要分开登记、分开判。
### H298. Skill 返回正文中的审计脚本被调用参数替换 —— 标称"逐字执行"的脚本已经失真

**现象**(2026-11-24)。调用 Android 发布包审计 Skill 后,返回正文里的 `audit_apk.sh` 多处变量、
分支与正则被替换成本次中文参数串;Skill 目录又没有独立的 `scripts/audit_apk.sh` 可读。
若照返回正文执行,脚本会在参数解析阶段失败,得到的不是包审计结果。

**根因**。故障发生在脚本进入 shell 之前:返回内容本身已被参数替换污染,`bash -n` 也救不了一个
语义上已经替换错的脚本。把它归因于 APK 或审计断言,会把工具层故障误判成产物问题。

**修法**。停用被污染的返回正文,按原审计判据在 `/tmp/reverb_audit_110.py` 写独立脚本;先检查语法与
输入路径,再对 1.1.0 APK 跑正向审计,并把 native 期望反转为 zero 跑阴性对照。两者分别得到
exit 0 与 exit 1,才采用这轮读数。

**验收**。正向读到版本 1.1.0(11)、目录 URL、native/model、种子、电台精选、`radio_full_enabled`
与三项权限;阴性对照明确报 native 不符合预期并 exit 1。另核 `/Users/` 为 0、发布证书 DN 正确。

**教训 / 可复用的规律**。
① Skill 要求"逐字复制"时,仍要先检查返回代码是否含调用参数串或异常占位符;不能把" Skill 说原样"
当成脚本完整性的证明。
② 审计工具的失败要与产物失败分开报告;先证明扫描器跑过,再解释它报出的 0 或非 0。
### H299. 语音搜索离开页面、弹层覆盖或应用失活后仍在录音 —— 生命周期信号要独立于 UI 重建

**现象**(2026-11-24 审查)。Android / 鸿蒙切走搜索页后麦克风状态没有稳定取消;Apple 端打开排序、
授权或清空历史弹层后仍可能继续录音。Android 连续点停止还会重入,旧调用恢复后清掉新会话的 Job;
鸿蒙旧 stop 在等待释放采集器期间可能清空新 start 写入的缓冲。

**根因**。录音生命周期被绑在页面组件或单次按钮回调上,而 ArkUI 的 TabContent 常驻、SwiftUI 弹层与
Android 协程取消都不等于"当前可见搜索页可以继续持有会话"。停止流程里先 await 再移交/锁定状态,
又给新会话留下了被旧异步调用改写的窗口。

**修法**。Android 在第一次 await 前把状态锁为 Transcribing,释放录音器并 join 旧 Job,再按 generation
核对会话;鸿蒙先移交本会话缓冲与字节数,releaseCapturer 增加 expected 身份校验,start/readData/catch
都按 session 代次守卫。Apple 用 active + 弹层状态计算 voiceActive,变化即 cancel;iOS 同时监听
scenePhase,macOS 同时监听 didResignActiveNotification,页面消失也取消。鸿蒙根页面把当前 tab 与
导航栈深度合成 active,通过 @Prop @Watch 驱动 DiscoverPage 取消。

**验收**。Android 122 条、鸿蒙 69 条、Apple 112 条单测为 0 失败;四端编译门通过。真机/模拟器侧
离开页面、弹层覆盖与连续停止的点击复测尚未完整重跑,因此不宣称这些交互已在设备上全部验证。

**教训 / 可复用的规律**。
① "组件还在"不等于"页面可见";可见性要由 tab、导航、模态弹层和应用生命周期共同决定。
② 异步停止流程的锁与缓冲移交必须发生在第一次 await 之前,旧调用收尾只能影响自己那一代会话。
### H300. GitHub Releases 拒绝 `.app` 扩展名 —— 发布容器格式不能照搬本地文件名

**现象**(2026-11-24)。向 `revert-cast` 的 1.1.0 草稿上传鸿蒙 `reverb.app` 时,GitHub 返回
`HTTP 422: name has a file extension that is not allowed`;同一批次里的其它资产没有因此上传成功。

**根因**。HarmonyOS 的 `.app` 本身是含 HAP 的 ZIP 容器,但 GitHub Release 资产名有独立扩展名白名单,
不接受 `.app`。本地发布物文件名正确,不代表公开仓可以直接原样接收。

**修法**。不改变正式包内容,用 ZIP 再包一层为 `reverb-harmony-1.1.0.app.zip`,归档内只保留
`reverb.app`;符号包仍单独上传。发布说明明确"解压后得到原始 reverb.app",并同时记录外层与内层 SHA-256。

**验收**。外层归档 181,877,498 B,sha256
`cabbb625fd2254aedad003f0cda2a1367cf8bd1dc646f54e85be5464dedd1740`;
内层 `reverb.app` 仍为 182,064,631 B,sha256
`3debba3cb9691f683caddec7ec49fb0a4f4d2897147690ae2cf38cf657e41cbc`。

**教训 / 可复用的规律**。
① 分发平台的文件名限制是发布契约的一部分;容器改名可以,包体内容与哈希不能因此失真。
② 上传失败要先查平台校验,不要为了通过校验把正式包重新签名或改用 debug 包。
### H301. GitHub Release 大资产上传会因边缘路由与协议不同差一个数量级 —— 先探路再传整包

**现象**(2026-11-24)。270 MB 的 Android APK 多次上传不是立刻报错,就是先快后慢:本地代理 HTTP/1.1
返回 `400 invalid request`,HTTP/2 在数 MB 后重置或长时间无响应;直连 TLS 1.2 能传,但只有约
60–120 KB/s。换到另一个 GitHub 前端后,1 MB 探针能到 350–535 KB/s,长连接又在数十 MB 后降速。

**根因**。Release 资产接口是**单次二进制 POST**,不支持断点续传;`Content-Range` 会被忽略,失败后
已传字节不能拼回下一轮。上传入口的 DNS 只有一个 A 记录,但同一 SNI 可由多个 GitHub 前端承接;
不同前端、HTTP/1.1 与 HTTP/2、直连与本地代理经过的链路质量并不相同。把一次长连接的正常降速误读成
"挂死",反复重试反而丢掉更多进度。

**修法**。先用 1 MB 临时资产探路,再用 32 MiB 临时资产做持续上传;1 MB 成功不能证明长连接稳定。
保留 SNI `uploads.github.com` 与证书校验,只把连接地址换到候选 GitHub 前端。正式上传显式带 `?name=`,
用 HTTP/1.1 + TLS 1.2,清掉自动 `Expect: 100-continue`,开启 `TCP_NODELAY`,再以 `--limit-rate 131072`
从起点平稳发送;`--upload-file` 会带正确的 `Content-Length`。不要改成分块流:Node fetch 的 chunked
请求会被 GitHub 回 `400 Bad Content-Length`。每次收到 201 后立即用 API 核对 name / size / digest,不把
draft 里有条目当成上传完成。测试资产只删自己刚生成的那些,不碰既有发布资产。系统 curl 的
`--speed-limit` 不接受 `32k` 后缀,要写 `32768`;进度输出接 `tr` 时必须开 `pipefail`,否则 curl 的失败会被
管道最后一棒的 0 吞掉。

**验收**。探针阶段实测多个前端都落在 `japaneast`,换 IP 没有拉开质量;HTTP/2 长传会超时,
`Content-Range` 不恢复,Node 固定长度上传也被重置。最终稳定的 HTTP/1.1 paced 配置把 32 MiB 探针
完整传到 201(496.375 s,平均 67,598 B/s);同一配置传正式 APK 仍在约 10% 处被边缘连接重置,
API 确认没有留下半成品资产。于是把 APK 拆成 17 个不超过 16 MiB 的独立 Release 资产,逐段核对
GitHub digest,再由一次性 GitHub Actions 在 runner 上下载验哈希、按序拼回、核对总大小与总 SHA-256,
上传正式 `reverb.apk` 后删除分段。runner 首次在下载含 `ESC` 字节的分段时被 `gh api` 的终端转义
保护拦下,加 `--allow-escape-sequences` 后重跑成功;[run 45380590392](https://github.com/cxyxlxdm/reverb-cast/actions/runs/45380590392)
41 秒完成,`reverb.apk` 为 270,327,060 B / `7c18e84c…da73`,分段与临时工作流均删除。
1.1.0 已发布,五份正式资产 digest、latest 指针与真实 tag 的最终读数回填到 `CHANGELOG.md`。

**教训 / 可复用的规律**。
① 大文件发布先测 1 MB 路由,再用 32 MiB 验证持续吞吐;不要用正式包做协议试验,一次失败就整包重传时尤其如此。
② "没有新增进度日志"不等于"没有传":看进程与连接字节数,区分降速、停滞和协议重置。
③ 官方接口不支持分片续传时,不要用 `Content-Range` 猜补;平台忽略它不是功能支持。
④ 长连接反复重置时,把文件拆成多个可独立验收的平台资产,再用受控计算端拼接;每一段与最终文件
都必须验哈希,不能把"分段都传完"当成"整包已经正确"。
⑤ `gh api` 下载二进制资产会拦截终端转义序列;APK 天然可能含 `ESC`,这不是文件损坏,按提示加
`--allow-escape-sequences` 后仍以 size 与 SHA-256 验收。
### H302. 公开分发仓仓名手误: `revert-cast` → `reverb-cast`,旧地址靠重定向续用

**现象**(2026-11-24)。维护者确认公开分发仓应为 `reverb-cast`,此前文档、Release 链接与应用内
更新地址都写成 `revert-cast`。直接改源码里的地址会让已经发出去的包仍访问旧仓,只改文档又会留下
两套名字。

**根因**。仓名是发布契约的一部分,不只是显示文字。GitHub 为重命名后的旧仓提供 HTTP 重定向,
所以不必为了一个拼写纠正重打四端包;但新发布的文档与新构建必须统一使用正确仓名。

**修法**。用 GitHub API 重命名公开仓,保留仓库 ID、Release、tag 与资产;现行命令和对外链接统一
改成 `reverb-cast`,历史记录保留旧名并注明更正。重命名后分别验证新仓 API、旧仓 API 与旧网页地址,
确认旧地址最终仍落到 `reverb-cast`。仓描述里残留的 `revert-android` 也一并改成四端分发说明。

**验收**。2026-11-24 实测:新仓 `cxyxlxdm/reverb-cast` 为 public;旧 API 返回的 `full_name` 已是
新仓;匿名访问旧仓网页与旧 Release 地址均返回 200 并落到新仓。Release ID `456272074` 已发布,
`releases/latest`、真实 tag `1.1.0` 与五份正式资产均可匿名访问。已发布包源码里的旧更新地址本轮
不重打,继续依赖 GitHub 重定向。
### H303. 运行时开关关闭后,旧异步回包仍会写缓存或重新起播 —— 门控必须贯穿请求代次

**现象**(2026-11-25 静态审查)。「三方内容」开关加入后,入口检查已能挡住同步调用,但快速关闭 / 再开启、
抓首集期间关播放条、连续点下一首、清除封面缓存等路径仍可能让旧任务影响新状态:鸿蒙随机电台的 feed
在途返回后写缓存;旧 provider 的 null 停掉新电台;鸿蒙首集回包不检查 `radioMode`;鸿蒙换地区时重启
provider,把当前正常续播回包误判成旧任务;同一 URL 的普通 feed 后发先至,用旧结果覆盖新目录缓存;
旧封面任务可能在清空目录后 rename 回写。终审还发现:远程推荐 OPML 关闭后仍会逐条拉 RSS 并添加订阅;
Android DLNA 的阻塞 SOAP 不随协程取消,旧带图请求晚到会覆盖无图元数据;鸿蒙 AVSession 的异步
`setAVMetadata` 晚到会恢复封面;桌面卡片强制更新在 busy 时被丢弃,独立扩展进程也可能提交旧策略;
旧封面任务删除目标与 rename 之间隔着 await,会误删重新开启后的新文件。

**根因**。只检查"发起时开关开着"不等于"回包时仍有资格生效"。Promise / 协程跨越了状态变化,单飞键未带
代次时还会复用旧链;仅区分"目录 / 普通"又不能保证同 URL 的提交顺序,晚到的旧成功结果仍会覆盖缓存。
`finally` 与文件清理若不属于某一代,就会清掉新请求的状态或文件。ArkUI 渲染组件消失也不会自动取消
repository 与缓存层已经发出的工作。

**修法**。Android / 鸿蒙目录请求携带代次,每次 await 后与写缓存前复查;鸿蒙把代次纳入 feed 单飞键,
随机电台显式传 token,已有订阅与主动链接仍走无 token 的普通 feed。鸿蒙另按 URL 记录请求代次与已提交
代次,只让较新的成功结果写缓存,最后一个在途请求收尾时才清代次表。两端 PlayerController 记录电台
provider 代次并单飞,旧回包不播放也不停新电台;Android 取消旧 Job,鸿蒙旧 `finally` 只清自己一代的
advancing 标志。鸿蒙首集回包额外检查 `radioMode`,用户关播放条后立即停台;换地区只清导航历史,
不能重启当前 provider。远程推荐导入复用同一目录 token,每次 await 后复查,失效就停止后续 RSS 请求
与订阅写入。Android DLNA 给 SetURI 单独串行并保存当前 OkHttp `Call`,切换策略时显式 `cancel()`,
旧 `CancellationException` 原样抛出;鸿蒙 AVSession 元数据按 Promise 链串行,只有当前代次调用成功
才提交签名。鸿蒙 WidgetUpdater 用 pending / pendingForce 保留 busy 期间的强制刷新;卡片扩展在提交
前后复查策略 revision,变化就释放旧构建并重发。封面清理期间禁止入队,保留活动任务与请求句柄直到
各自收尾,`clearAll()` 先等旧任务结束再列目录;每个任务使用带 jobId 的独立 `.part`,检查代次与
目标替换放在同一同步段,旧任务只删自己的临时文件,不删已有缓存。分享图与相册导出在权限确认或
编码完成后再次核对开关,请求过三方封面的图在关闭后不得交付。

**验收**。本轮为静态审查发现并修复;关闭门控单测、地区测试与完整单测结果回填到 `CHANGELOG.md`。
Android 单测与 release 编译、鸿蒙单测与 debug HAP 编译按最终源码重跑;快速关 / 开、播放条关闭、
换地区续播、同 URL 反序回包、已投会话与卡片冷 / 热启动仍须真机复测,不能以静态修复冒充运行验收。

**教训 / 可复用的规律**。
① 运行时门控是异步状态机,不是入口上的一个 if;代次要贯穿单飞、缓存写入、起播与收尾。
② 旧任务的 `finally` 只能清理自己那一代;否则"修复竞态"本身会制造新的竞态。
③ 取消传输与删除缓存是两件事:临时文件按任务隔离,清理代次前后都检查,并等旧任务收尾,
   才能既不误删新文件,也不让旧下载在清空后重新落盘。
④ 同一资源的并发请求还要保证"提交顺序",不能只把不同用途的请求分开;缓存以最后成功提交的新结果为准。
⑤ 跨进程界面没有共享内存信号,标志文件要带 revision,并且构建前、系统提交后都复查;只在写入时
   换成新值,无法阻止已经进入系统调用链的旧构建晚到。
⑥ 阻塞式网络调用不会因为协程取消自动中断,必须显式保存并取消 `Call`;系统媒体元数据与分享导出
   则要在异步回包、权限回调和编码完成后复查策略,不能只检查动作开始那一刻。
### H304. 鸿蒙地区已经落盘,当前发现页却仍显示旧地区榜单 —— 留在栈里的页面不会重跑 `aboutToAppear`

**现象**(2026-11-26 真机)。开启三方内容后从美国改为中国大陆,设置页显示新值,返回发现页仍是美国节目;
冷启动后同一份持久化设置却能正确请求 `region=cn` 并显示中文榜单。

**根因**。发现页在设置页入栈时不会 `aboutToDisappear`,返回时也不会重跑 `aboutToAppear`;地区只写进
`SettingsStore` / preferences,没有跨组件通知。页面能重绘设置对象,但“重绘”不等于重新执行
`loadCategory`,于是继续展示上一次请求留下的列表。

**修法**。`SettingsStore` 把归一后的地区同步到 `AppStorage`,发现页用 `@StorageLink + @Watch` 接收;
地区变化时递增 `categoryGeneration` 使旧回包失效,并在三方内容开启时按当前分类重新拉榜。关闭态只
递增代次、不发目录请求;启动读取也先同步同一个 key,避免冷启动与热切换走两条路径。

**验收**。鸿蒙单测与 debug HAP 编译通过;真机已覆盖“美国 → 中国大陆 → 美国”热切换,返回发现页后
分别出现中文 / 英文榜单,日志地区一致。纯函数单测不能证明 ArkUI 通知链,因此这条必须保留真机判据。

**教训 / 可复用的规律**。
① 页面留在导航栈里时,`aboutToAppear` 不是“每次可见”回调;跨页设置变化要有独立的观察与动作。
② “对象被观察所以会重绘”只保证 UI 求值,不保证业务副作用重跑;刷新请求必须由状态变化显式触发。
③ 修复热切换时同时使旧请求代次失效,否则新地区请求与旧地区回包会竞争同一份列表。
### H305. 鸿蒙开启三方内容后地区请求已是美国,设置行却仍显示中国大陆 —— 选项数组与选中下标必须同代

**现象**(2026-11-26 真机)。三方内容关闭时选择“中国香港”,开启后榜单请求立即变成 `region=us`,冷启动后
地区也正确持久化为“美国”;但当前设置页的地区行仍短暂 / 持续显示“中国大陆”。

**根因**。`choiceRow` 的 `options: string[]` 是 `@Builder` 值参数,一次构建后不会重新求值;
地区行只把 `selectedOf` 做成了闭包。开启三方内容会同时把选项从 `[自动, 中国大陆, 中国香港, …, 美国, …]`
过滤成 `[中国大陆, 美国, …]`,并让“美国”的下标从旧集合的 4 变成新集合的 1。新下标 1 落到旧数组上,
恰好显示成“中国大陆”。数据与请求是对的,假的是标签。

**修法**。`choiceRow` 的选项也改为 `optionsOf: () => string[]`,显示标签和打开选择器时都按当前状态求值;
所有调用点一并改为闭包。这样选项集合与选中下标永远来自同一代,不只修地区这一处。

**验收**。重新构建 debug HAP,覆盖“关闭态选中国香港 → 开启三方内容”:设置行立即显示“美国”,日志为
`region=us`,冷启动后仍是美国;开启态选择器不含自动 / 香港 / 台湾 / 澳门。另选日本,请求为 `region=jp`
且标签同步。78 条鸿蒙单测全绿;随后重打 release,嵌套 HAP 仍为 1.1.0(1000010) release。

**教训 / 可复用的规律**。
① 动态选项列表与当前选中值是一对状态,任何一侧被快照都会制造“下标对、标签错”的假象。
② ArkUI `@Builder` 的值参数不会自动跟随状态变化;需要动态求值的数组也必须显式包成闭包。
③ 真机看到“请求正确、界面错误”时先查两侧取值是否同代,不要急着改持久化或网络逻辑。
### H306. 同版本重打的包被自更新按「重出包」判回旧资产 —— 口径改回 versionCode 相同就不提示

**现象**(2026-11-27)。安装本机 `android/dist/reverb.apk`(`versionCode=11 / versionName=1.1.0`)后启动,
应用内更新自动提示并下载 GitHub `1.1.0` release 里的 `reverb.apk`,把刚装的新包覆盖回旧字节。
用户预期是:versionCode 一样就不该触发更新。

**现场读数**:
- 本机 dist 包 SHA-256 `100fc44052800f7ed4424fde608c1b62bce7e61e134767755b67c186ece4ff8e`;
  GitHub `1.1.0` 资产 SHA-256 `7c18e84c12ae7399ab920fd59c446fc7424584e96c3aefba227146d39e67da73`
  (270327060 B)。两者字节不同。
- 自更新不看 versionCode(H234 记过当初"读不到"的原因):`isNewer(versionName)` 已是 false 时,
  `isRepublished()` 仍因「版本名相同 + digest 不同」判真,进入下载 —— 这就是覆盖发生的路径。
- 旧仓名 `revert-cast` 会重定向到 `reverb-cast`(H302),不是本条的原因。

**根因**。H234 为「1.0.6 一天重打三次却没有老设备被提示」加的 digest 兜底,与这次的诉求正好相反:
本机重打同版本包时,发布页同 tag 的旧资产反而成了"更该装的那一份"。两个场景不能靠同一条判据兼顾。

**修法**(2026-11-27):
- `checkOnce()` 收敛为一条判据:`newer = isNewer(rel.tag, BuildConfig.VERSION_NAME)`;
  `!newer` 直接回 `UpToDate`(手动)或 `Idle`(自动),日志带上本机 versionCode。
- 删除 `isRepublished()` / `localApkSha256()` / `KEY_LOCAL_DIGEST`,不再读 `sourceDir` 算本机包哈希。
  `Release.republished` 作为历史字段保留且恒为 false,UI 的「重新发布过安装包」文案分支不再触发。
- 摘要保留三处用途:下载完校验字节、落盘文件名后缀、「以后再说」的静音键;
  **不再**参与「是否提示」的判断。
- 等价性依据:发版约定 versionName 递增时 versionCode 同步递增(AGENTS「版本号一共四处」),
  而公开 Release 只有 tag、没有机器可读的 versionCode,所以「同 versionCode」落地为「同版本名」。

**验收**。`./gradlew --offline :app:compileReleaseKotlin :app:testDebugUnitTest -q` exit 0,
134 条单测全绿。本轮按 1.1.0 原版本号重打,产物仍是 `versionCode=11 / versionName=1.1.0`。
**未验**:装新包后冷启动对着真实 GitHub release 的观察(需真机长时间看 24h 内不再出现更新提示);
本条只到代码与单测层。

**release 资产替换**(2026-11-27)。`1.1.0` tag 与其余 5 个资产不动,只把 `reverb.apk` 换成新包:
先用 API 按 asset id 下载旧字节留档(270327060 B、`7c18e84c…`,与本地 dist 那份 `100fc440…`
不是同一份),验 SHA 与 release 记录一致后才执行 `gh release upload 1.1.0 ... --clobber`
(该参数先删后传,失败即丢原件,故必须留档);传完复核远端 `size=270327060`、
`digest=sha256:575b6c57…` 与本地新包一致。release 上没有 mapping 资产,无需同步。

**代价 / 边界**。H234 当初要解决的「同版本重出包要让在野用户知道」从此不再成立 ——
这是维护者明确选的口径反转:**本机重包优先于远端同 tag 资产**。以后要补发同版本修复,
只能升 versionName / versionCode 发新版本;商店侧不受这次改动影响。
**存量用户收不到**:已装旧 1.1.0 的设备同为 `versionCode=11`,按新口径不会提示,
所以这次口径修复只对替换后的**新安装**生效,存量用户要升 1.1.1。
### H307. 音阁订阅首行有一列比别的宽 36% —— 封面 intrinsic size 不能进布局,网格列宽不能带 maximum

**现象**(PDF 报告 macOS 1.1.0 音阁「订阅」)。首行 4 张卡片里,B站视频封面 2000×1125(16:9)
那一格比其余格宽约 36%,从第二行起才等宽。两端代码核查为同构缺陷。

**根因**。`Theme.swift` 的 `SquareArtwork` 用 `.aspectRatio(1, contentMode: .fit)`,
`RemoteImage` 里的 `Image.resizable().aspectRatio(contentMode: .fill)`(macOS)/
`.scaledToFill()`(iOS)又没有 `.clipped()`:fill 按较短边铺满,非方形封面必然溢出,
溢出的像素把 intrinsic size 沿视图树上报。`LibraryView` 网格又用
`GridItem(.adaptive(minimum:cardMin, maximum:cardMax))`,列宽在 [min, max] 区间内按内容挑,
于是首行那张宽封面把自己那列顶到上限。Android(`fillMaxWidth().aspectRatio(1f).clip()`)与
鸿蒙(固定 1fr + `aspectRatio(1).objectFit(Cover).clip(true)`)都没有这条路径。

**修法**。两端 `SquareArtwork` 改为 `.aspectRatio(1, contentMode: .fill)` +
`.frame(maxWidth: .infinity)` + `.clipped()`(在 `clipShape` 之前),`RemoteImage` 的 fill 图片也补
`.clipped()`:宽度取列宽、高度由 1:1 推出,溢出被裁掉,intrinsic size 不再回传布局。
两端 `LibraryView` 订阅网格去掉 `adaptive` 的 `maximum:`,列数由可用宽度与 minimum 决定,
可用宽度再等分给各列 —— 缩放窗口/换屏宽时列数可增减,同一行内始终等宽。
`SquareArtwork` 是共享组件,订阅 / 发现 / 频道等所有用到它的页面一并覆盖,不要各页面另加局部 clipped。
本轮只做视图层的 A 方案,缓存裁方图的 B 方案未做(见 PDF 报告)。

**验收**。macOS `swift test` / `swift build -c release`、iOS 编译门实跑结果见本轮对话报告;
真正的界面判据是订阅与发现网格里 16:9 / 4:3 / 竖图混排时首行与后续行等宽、封面居中裁切不变形,
需在出包那台机器上按实际界面确认(本机只过编译门,没跑 UI)。

**教训 / 可复用的规律**。
① `aspectRatio(... .fill)` / `scaledToFill()` 必须配 `.clipped()`,否则图片按短边铺满的溢出会参与布局。
② 自适应网格一旦给 `maximum:`,列宽就可能跟着内容 intrinsic size 漂;要「等宽 + 等比缩放」就只给 `minimum:`。
③ 同类缺陷先查共享组件,一次改完所有调用页;只在出问题的那一页打补丁必然漏掉别的页。
### H308. 小宇宙 feed 被 CDN IP 白名单拦成 HTML,客户端却报 111 号解析错 —— 拦截判定必须在解析之前

**现象**(PDF 实测 macOS 1.1.0(7),四端代码同构)。点开岩中花述等频道,标题封面正常、单集区显示
「暂无单集」;日志每次点击约 3 次 `NSXMLParserErrorDomain Code=111`。`curl -D-` 看到
`302` + `X-Tengine-Error: denied by IP ACL = not in whitelist`,跟进后是 `200 text/html` 静态拦截页。

**根因**。URLSession / OkHttp / ArkUI HTTP 默认跟随跳转;跟随之后的状态码是 200,抓取层只看
`resp.isSuccessful` / `HttpResult.ok` / `code in 200..299`,于是把 HTML 交给 XML 解析器。
报告另称「频道页既不写也不读 `feed_cache`」,与代码不符 —— 四端早就实现了缓存秒开与失败回落;
真正让 87 集不可见的是 `FeedCacheStore` 每频道只留 60(鸿蒙 50)集,以及解析失败后没有把
「源被限制」与「这个节目没内容」分开。

**修法**(四端)。1) 解析前按状态码 / Content-Type / 正文开头判定 HTML 拦截,日志带 host、
最终状态码、Content-Type、最终 URL;401 优先于拦截判定,别把私有源的 HTML 登录页误判。
2) 对判定为拦截的域名短期熔断(macOS / iOS 5 分钟,Android 1 分钟),普通失败退避 1s / 2s / 4s。
3) 缓存容量放到 120 集。4) 空态拆成「数据源暂不可用」与「该节目暂无内容」;有缓存时继续显示快照。

**验收**。纯函数判据有 JVM / XCTest 单测(HTML 头、RSS / Atom、`octet-stream` 不误伤);
真实拦截恢复要看四个示例频道在受限网络下显示缓存 + 「数据源暂不可用」,普通 RSS 追更不变。
本轮没有接 Apple 目录兜底 —— `amp-api` 是非公开接口且要轮换 JWT,需单独决策。

**教训 / 可复用的规律**。
① 网络跟随重定向后状态码会变成 200,「状态码正常」不等于「拿到的是目标格式」, Content-Type 必须看。
② 空态文案要区分「没有内容」与「没拿到内容」,否则用户会把平台限制当成节目下架。
③ 失败分类只要界面用,别改各层返回类型:按 url 记一次性状态,比把 sealed 类型扩散到所有调用方便宜。
### H309. 直播起播几秒就停 —— 1.25× 让 CoreMedia 提前报 DidPlayToTheEnd,应用按「结束」停掉

**现象**(PDF 实测 macOS,四端代码同构)。CCTV-13 约 5.7s、CNR-3 约 0.1~0.4s、AsiaFM 约 1.5s
后停止,日志「播放结束 → 直播结束,不续播」;系统日志 `qrate = 1.250`,且播完时缓冲里还有 30s。
对照实验只改倍速:1.0× 全部正常。

**根因**。直播 HLS 在 1.25× 下被 CoreMedia 提前判完并发 `DidPlayToTheEnd`。四端虽已隐藏直播倍速
入口(鸿蒙还不把倍速发给直播),但播放器层仍按用户默认倍速设 rate(Android / 苹果端直接写
`setPlaybackSpeed` / `player.rate`),且四端的结束回调都把直播当「结束」停掉,没有自愈。

**修法**(四端)。1) 播放器层直播恒 1×,用户默认倍速偏好不改写,点播不受影响;日志补 rate。
2) 结束回调不再进入结束态:重建 item 回到直播边缘(苹果端 seek 到 seekableRange 末尾减 3 秒),
最多 3 次、退避 1s / 2s / 4s,耗尽后显示「直播中断,点击重连」并给手动重连入口。
3) 不写历史、不标已播、不接下一集;苹果端额外隔离旧 item 迟到的结束通知。
看门狗与完整状态机(P2)本轮没做。

**验收**。纯逻辑单测覆盖不了播放器时序;真正判据是 11 个内置电台各连续播放 30 分钟不中断、
Wi-Fi / 热点切换 10 秒内恢复、锁屏唤醒后仍出声。这些必须装机跑,本轮只过编译门,不算验过。

**教训 / 可复用的规律**。
① 「隐藏入口」不等于「代码层不会走到」:默认倍速仍会在起播路径上写进播放器。
② 直播的「播完」几乎总是断流信号,不该沿用点播的结束语义(记已播 / 接下一集)。
③ 日志没有倍速字段时这类问题极难定位,补日志本身就是修复的一部分。
