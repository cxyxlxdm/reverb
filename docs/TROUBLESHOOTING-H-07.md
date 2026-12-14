# 余音 · Reverb 踩坑记录 HH149–HH160(第 07 块)

> 2026-12-14 自 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) 拆出(文档写作规矩 2:单文件 ≤100 KB),
> 原文照抄、未改一字。索引与其余块见 [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md)。
> 原节名「鸿蒙(HarmonyOS NEXT / ArkTS)」是历史遗留(H 号起于鸿蒙侧),条目实际跨端。

### H149. 「这一页重建了几次」在本端**没有现成仪表**:常量参数的属性表达式可以当计数器用,而第一版素材差点把结论带偏

**现象**(2026-10-07 复验 H132 / H137 / H139)。这三条的性能断言都写的是"❌ 未装机",
而真机侧**取不到重建次数**:ArkUI 没有"build 被跑了几次"的钩子,`hilog` 里只有系统侧的
`ProcessJank`(整帧超时),它在这些改动下恒为 0 —— 也就是**"没掉帧"证明不了"没白重建"**,
更糟的是它也不能当反证:一次都没重建时同样是 0。要在渲染路径里加 `Log.i` 计数,
而 `build()` / `@Builder` 体内**不能声明局部变量**(硬规矩 6 那一条),
"在函数顶部加一行"这个从 Kotlin/Swift 带来的习惯形状在本端不存在。

**根因与修法**(三件,按有效性排序):
1. **把计数器挂在属性表达式上,而不是挂在语句里。** 组件根节点写
   `.opacity(Probe.op('pp-const'))` + `.saturate(Probe.op('pp-dep', <该组件自己的 @State>))`:
   `Probe.op` 往一个 `Map<string, number>` 加一、返回 `1`(属性值不变,画面不受影响)。
   每秒 `setInterval` 把 Map 排好序打成一条 `[Probe] sec k=v …` 进 hilog。
2. **真机证实了 V1 的更新模型:一个组件的 `@State` 一变,**它自己所有**属性表达式全部重新求值。**
   所以常量参数那一支就是"这个组件的 build 重跑了 N 次"的仪表;带 `@State` 参数那一支测的是
   "这一条绑定被重新求值"。**两者读数相等 ⇒ 该组件确实在整体重建;只有一支有数 ⇒ 是单条绑定在动。**
   这条模型是先当假设用、再用 `SeekBar` 验出来的(见下"阳性对照"),不是查文档查到的。
3. **取证口固定三步**,顺序不能换:`hilog -r` 清缓冲 → 静置/做手势 N 秒 →
   `hilog -x | tr -d '\r' | grep -a "\[Probe\]"`(`tr -d '\r'` 必须有,否则设备侧 CRLF 让 grep 不匹配),
   `jank` 从同一份缓冲 `grep -ac "jank"`。

**为什么必须有阳性对照**:第一版只在播放页挂常量 `.opacity`,读出来是 **0**,当时几乎被写成
"仪表没用/这一页根本没在渲染"。真原因是**那一档本来就没有重建**。于是给 `SeekBar` 也挂上
(它自己按 250 ms 轮询 `PlaybackClock`,每秒必然 4 次),**所有**窗口里 `seek-const=4` 稳定出现,
包括"整页零重建"那几档 ⇒ 仪表有牙齿,而"0"是一个真读数而不是没跑。
**判据形态因此是:每一档都要同时看到"必然有数的那一支"和"被量的那一支"。**

**合成素材这一支的两个坑**(H137 要靠一份 1345 行量级的稿,而本机拿不到真稿:
7 个订阅源 343 集的 `transcriptUrl` 全空、`Features.LOCAL_ASR=false` 让第三页压根不出现、
sandbox 不可写 —— `hdc shell` 是 uid=2000,`touch` 那个目录直接 Permission denied):
- **搭法**:`python3 -m http.server 9099 --bind 127.0.0.1` 起在 host,`hdc rport tcp:9099 tcp:9099`
  把**设备**的回环端口指过来(`rport` 才是 reverse,`fport` 是正向),设备侧发现页搜索框直接填
  `http://127.0.0.1:9099/feed.xml` 就完成订阅与打开(`[Repo] RSS 直连成功`)。
  音频用真实那集的 `<enclosure>`,只有 `<podcast:transcript>` 指本地 —— 这样"播放中"这个状态是真的。
- **第一版 fixture 是错的,而它给出的数字看起来很正常**:cue 之间漏了空行,`parseCues`
  把"时间行之后的所有非空行"都当正文,于是**整份稿并成一条 cue**、再被按屏宽切成 1400 个
  **共享同一个起点**的行。症状是滚动条钉在最后一行、每行文字里带着下一条的序号与时间戳
  (dump 到的是 `这一句…丁 1393 00:23:12`)。**若直接拿它去量 `line` 的每秒次数,会量到"高亮永远
  不动"那种形状,而得出与真实稿相反的结论。** 补齐 cue 间空行后才得到 `[Transcript] 官方稿解析出 1400 句`。

**验收方式**(本条自身的判据就是"这套手法能不能分别给出 0 和非 0"):
- ✅ 阳性对照:`seek-const=4 seek-dep=4` 在**全部**窗口出现(250 ms × 4 = 每秒 4 次),
  而 `pp-const` 在"播放页 + 播放中 + 无定时"那档稳定缺席 12 秒 ⇒ 一个是真 0、一个是真 4;
- ✅ 三个被量对象各归其位:睡眠定时开着只有 `sleep-*`=1/s(H132)、手势期间只有 `cap-*`=112~119/s
  而 `row-const`=4(H139)、逐字稿页 `pane-const`=12/s 而 `line`=1/s(H137);
- ✅ **控件树独立佐证懒加载**:`uitest dumpLayout` 在 1400 句稿那一页只数到 15 个稿行节点,
  与 `line=1/s` 相互独立地指向同一结论(见 H137 那条被划掉的 ①);
- ✅ 撤除干净:7 个文件的临时改动全部 `git checkout --`、`util/Probe.ets` 删除后重打 debug 包,
  装机包 `ets/modules.abc` **1,598,260 字节**里 `[Probe]` / `seek-const` / `pane-dep` 计数 **0**,
  同时阳性对照 `PlaybackClock`=5、`SleepCountdownText`=6、`TranscriptPane`=6 都在
  (`Probe` 这个词还有 30 处命中,逐条回读后全部是本机既有的 feed 预检功能 `FeedProbeState` /
  `searchProbeLabel`,与本条无关 —— **短词命中必须回读,不能只看计数**);
- ⚠️ **设备末态留有两个合成稿缓存**:`files/transcripts/h137_synth_0001.zh-CN.json`(167,972 B)与
  `…_0002…`(129,437 B)。sandbox 不可写所以删不掉,而它们的 key 是合成 guid,真实源永远不会引用;
  卸载重装即消失。这一点记在这里而不是当作"已清理"。
  > **补记(2026-10-07,H150 装机时验)**:那句"sandbox 不可写"只对**release 签名包**成立。
  > debug hap 的沙箱**双向都进得去**:`hdc file recv <沙箱路径>` 读、`hdc file send <本地> <沙箱路径>` 写
  > (落盘属主仍是应用 uid,应用下次启动就读得到)、`hdc shell rm` 删。
  > 上面那两个合成稿缓存**已经删掉了**;而 H150 那次双端同夹具验收,鸿蒙侧的订阅就是**直接写进沙箱**注入的。
  > ⇒ 顺带解开一条登记在 `CHANGELOG.md` 1.0.4「待办」里的卡点:**备份互通的双向测试不再需要人工搬文件**。
  > 以后要清 / 换 debug 包的数据不必等卸载重装。
  >> **补记的补记(同日,把那条"解开"验到底)**:光有沙箱可写**还解不开**备份互通 —— 恢复走的是
  >> `Files.pickText` → `DocumentViewPicker`,它浏览的是**媒体库 Docs**(`/storage/media/100/local/files/Docs/`),
  >> 不是应用私有沙箱,把文件塞进沙箱选择器看不见。真正的那一步也实测了:
  >> `hdc file send <本地> /storage/media/100/local/files/Docs/` 直接落进去(属主 `20001006`,
  >> 与 2026-08-12 那份由选择器自己写出的 `reverb-backup.json` 同一属主),选择器列表里当场出现,
  >> 选中后应用**真的读到了内容**:日志 `[picker] document select … errorcode is = 0` + 返回 URI,
  >> 且 28,930 行 / 4.0 MB 的 hilog 里 `恢复解析失败` **0 次**(即 JSON 解析成功),界面底部给出
  >> 「无法识别的备份文件」—— 那条内容只有 `{"probe":"send-test"}` 的探针文件正是为了让这一支判据成立:
  >> **文件读不出/解析失败**与**读出但不是备份**在日志上分得开,前者才会打 `恢复解析失败`。探针已删,Docs 目录复原。
  >> 结论修正为:**双向测试的传输侧通了,通的是媒体库那一条路,不是沙箱。**
  >>> **补记的补记的补记(同日,双向真机跑完)**:两个方向各导出一份**只勾「设置」**的备份、交叉恢复、
  >>> 逐键读回落盘值,**28 项断言 0 条 ✗**(Android 导出 14 键 → 鸿蒙 `preferences/reverb_settings`;
  >>> 鸿蒙导出 14 键 → Android `reverb_settings.xml` + `reverb_prefs.xml`)。界面侧也对上了:
  >>> 鸿蒙恢复后当场转深色、字号从「大」变「标准」;Android 恢复后整页转浅色·宣纸、字号「特大」、快进 30 秒,
  >>> 并弹出「恢复完成」。过程里踩到三个**只影响复跑、不影响结论**的操作坑,记下来省后来人一轮:
  >>> ① 鸿蒙选择器顶部的「文档」分类芯片查的是**媒体库索引**,`hdc file send` 推进去的文件不在索引里,
  >>> 点进去是「没有文件」;必须走 **浏览 → 我的手机** 那棵目录树才看得见(本次实测)。
  >>> ② Android 的 SAF 选择器是**宫格**,拿 `uiautomator dump` 的 `text` 与 `bounds` 用 `paste` 横向对齐
  >>> 会**错一格**,第一次交叉恢复因此点到了隔壁同名的 `reverb-backup.json`(本机自己导的那份),
  >>> 恢复出来的值"看着全对"其实是自产自读 —— **那一次不作数**。要按 XML 逐节点取自己那对 bounds。
  >>> 更要紧的是形状:两端 `Download` 里都躺着好几份 `reverb-backup.json`,**测试夹具必须换名或换目录**,
  >>> 否则点错没有任何报错。
  >>> ③ **只读一个 prefs 文件会误判"没落盘"**:Android 的 `category_order` 与 `region_override`
  >>> 在 `reverb_prefs.xml`(CategoryStore / RegionStore 各自 `getSharedPreferences("reverb_prefs")`),
  >>> 不在 `reverb_settings.xml`;而鸿蒙这两个键都在同一份 `preferences/reverb_settings` 里
  >>> (`category_order` 是 JSON 数组字符串,Android 侧是 U+0001 分隔的裸串)。
  >>> 两条**口径**顺带钉死:字号两端**都优先读 `fontScale`**、读不到才退 `fontIndex`
  >>> (`BackupManager.kt:237` / `BackupManager.ets:339` 那段注释),所以一份文件在两台机器上不会恢复出两档;
  >>> `categoryOrder` 是**空数组 = 不动本机**(两端 `save()` 都对空数组早退),
  >>> 于是"我从没排过序"这一状态搬不过去 —— 不是 bug,但交叉恢复时看到本机顺序没变**不要当失败**。

**教训与可复用的规律**:
① **"没有现成仪表"不是"量不了"。** 属性表达式是每个组件必然被跑的口子,把它当计数器就是零侵入的
重建仪表 —— 前提是先证它有牙齿(拿一个已知频率的组件当阳性对照),否则它给的所有 0 都不成立。
② **`jank=0` 在性能类断言里只能当次要证据。** 它证明的是"没卡",不是"没白干活";而这类 bug 的代价
恰恰是 CPU 长期高位而不是掉帧(H64 当时 62 帧、H132 这档全程 0 帧,两者都必须重建为 0)。
③ **合成素材要先验收素材本身**,再拿它验收代码:句数、形状、"高亮会不会动"这三样都要有日志或 dump 佐证。
本条第一版素材并成一条 cue,给出的会是一个**自洽但相反**的答案。
④ **撤除取证装置也要验收**(解包 grep + 阳性对照)。改动没提交不等于没装过机 ——
设备上是那一份包在跑,重装并核对包体才是"干净"的证据。

---
### H150. 「同一份稿两端行数差 9%」查下来是两个真 bug:一条丢了空格、一条凭空造了词 —— 而 9% 本身是**量的阶段不同**

**现象**(2026-10-06 追 ROADMAP 里那条"顺带发现待查":同一份稿 Android 约 1480 行、鸿蒙 1345 行)。
核对两端 `TranscriptLines` 时,顺手把**渲染侧依赖的那条不变式**(`join(words) == text`)也断言了一遍,
于是先撞出来的不是行数问题,而是两条**屏幕可见**的缺陷:

- **Android**:被 `glueOrphans` 并回上一行的那一段,整行文本补了空格、**词级载荷没补**。
  而 `TranscriptPane.karaokeLine` 是**逐条 words 拼接**出整行的(它故意不补空格,依据就是这条不变式),
  于是逐词卡拉OK读出 `…andhe's` 这种粘连。句级稿(没有 words)反而正常 —— 所以它藏在"只有官方 JSON 词级稿
  且恰好触发了并句"这条窄路径上。
- **鸿蒙**:`glueOrphans` 在**两边都没有词级时间**时,会合成两条"伪词"(`[{prev.text}, {glued}]`)。
  同一份整句稿于是鸿蒙按两句跳、Android 整句一亮;而本端 `flush` 的注释里明明写着
  "本来就是整句的稿留了也没用,白占缓存" —— 同一个函数里两套口径。

**根因**(一句):移植时是**按文本逐字对照**的,而一条稿有**两条输出通道**(`text` 与 `words`)。
不变式写在注释里、没写在断言里,于是"看起来一样"就通过了。取稿器(`TranscriptFetcher`)同批查出五条同
性质的漂移:Android 侧不认 `[` 为根的数组稿、不认 `word`/`start`/`endMs` 这三把常见键名、秒→毫秒用截断
(与鸿蒙的 `round` 在 400/900 ms 门限两侧会分家)、单段时钟(`5 --> 9`)被当成合法时间;鸿蒙侧会把 VTT 的
`NOTE` 块里那行"00:00:59.000 --> 00:01:05.000 转场"**凭空解成一条 cue**、`SPEAKER 01:`(下划线可选)漏剥、
`&nbsp;` 原样上屏、`body` 为空时不回落 `text`。

**修法**:Android 并句时把同一个空格折进被并段落的**首词**;鸿蒙在两侧都无词级时间时**不造伪词**
(保持 `words` 为空 ⇒ 序列化时整个键省略,与 Android 的 `words = null` 在**落盘格式**上等价);
取稿器两侧各自补齐缺的那几条。分句算法、常量、行宽判据**一个字没动** —— 因为它们本来就是一致的。

**至于那 9%**:是**阶段错位**,不是算法差异。1480 是 `glueOrphans` 的**输入**(`TranscriptLines.kt` 注释里
记的就是这个数),1345 是鸿蒙 **glue 之后**的输出。把两端各自停在"并句之前"再对,**49 组夹具逐字节全等**;
实测 pre→post 的塌缩比跨 0% ~ 88.6%,常见 9.0% / 10.0% / 1.1% —— 9.1% 毫不异常。

**验收方式**(两层,主机层证"算法",设备层证"真跑通"):
- ✅ **真码差分,不是重写一份等价脚本**:Kotlin 侧原样编译(`kotlin-compiler-embeddable` + JRE 17)、
  ArkTS 侧原样由 Node 24 `--experimental-strip-types` 跑(只把 `import` 换成 `export type`)。
  49 组夹具 × 4 种模式(merge spaced / merge 不 spaced / split / 停在 glue 之前)= **196 份输出逐字节相同**;
  分句口径单列比对(`text + startMs + endMs`)也全等。
- ✅ **负控制 8 条**:把 `target`、`ORPHAN_CHARS`、`GLUE_GAP_MS`、`CJK_CHARS`、`MAX_GAP_MS`、
  split 的 `target*3/2` 各自单独弄坏一次,**每一条都必须被差分报出来** —— 否则那个"全等"不成立。
  (`ORPHAN_CHARS` 这一轮已换成 `GLUE_OVERHANG`,见 H280;这条记录描述的是当时的常量名。)
- ✅ **不变式**:两端各 12,690 行,`join(words) == text` 违例 **0**(修之前 Android 侧报 440 处)。
- ✅ **双端真机同一份夹具 feed**(三集,分别打这三条形状):数组根 + `word`/`start`(秒)/`endMs`(毫秒)、
  标准 `segments`/`body`/`startTime`、带 `NOTE`/`STYLE`/假时钟/`<v>`/`SPEAKER 01:`/`&nbsp;` 的 VTT。
  Android `Reverb/Transcript: 官方稿 149 句 / 149 句 / 3 句`,鸿蒙 `[Transcript] 官方稿解析出 149 / 149 / 3 句`;
  **两边落盘的三份缓存逐字节相同**(42,077 / 42,077 / 272 字节,A1 与 md5 一致),
  且 A1(数组根)与 A2(标准)在**同一端**也逐字节相同 —— 键名与单位别名收敛到同一条路。
- ✅ 顺带把**鸿蒙那条从未真机跑过的逐词高亮分支**(H137 的 `word`/Span 路径)第一次跑出来了:
  A1 的稿带词级时间,截图上 `rammatic` 单词级加粗、同句其余透明。
- ⚠️ **没验的**:macOS 端**没有** `mergeWords`/`glueOrphans`(官方稿移植本身还没做,见 #75),
  所以这次是**两端**核对而不是三端;真机那份 VTT 稿只有 3 行,`split` 切长 cue 的路径在设备上没走到
  (由主机差分覆盖);Android 正式包(含真实用户数据)全程未碰,夹具只进 `.debug`。

**关于 `CACHE_VERSION` 没有 +1**(硬规矩 11 的例外,写清楚理由):那条规矩的原文是"**时间轴/口径**变了要作废",
而这次改的是 ① words 载荷里缺的一个空格 ② 无词级时间时多造的两条伪词 ③ 秒→毫秒的截断与四舍五入(≤1 ms)。
②③ 不改变任何一行的起点与句序;① 确实会让**已缓存**的官方词级稿继续显示成粘连。
权衡是:+1 会让**所有**默认渠道用户把已转好的 whisper 稿**整集重转**(57 MB 模型、每集几分钟 CPU),
而不重转的代价是一处排版粘连,且**用户有自救入口**(设置页「清除缓存」把逐字稿算进去了)。
判据记在这里:**如果这类修复只影响排版、且缓存有用户可见的清除入口,就不 +1**;
影响时间轴或高亮正确性的,仍然必须 +1(H60/H134 那两次都是这么做的)。

**教训与可复用的规律**:
① **"两端数字不同"先怀疑量的不是同一个阶段**,再怀疑算法。这次 1480/1345 是"函数入口 vs 函数出口",
而真正的 bug 在另一条通道上 —— 如果一开始就照着 9% 去调常量,会**改坏本来正确的分句**去追一个不存在的差。
② **一条数据有两条输出通道时,不变式要在每条通道上分别断言。** 逐字对照 `text` 通过不等于等价;
`words` 才是渲染侧真正读的那一份。把不变式写成一行断言跑一遍,比读十遍代码便宜。
③ **跨端等价的便宜证明是"落盘产物逐字节相同"**,不是"看起来一样"。缓存文件是两端共有的出口,
`cmp` 一次顶得上逐字段核对;顺带还证明了序列化口径(`words` 省略 vs `null`)也是互通的。
④ **合成夹具要按"旧代码必须失败"来设计形状**(A1 就是给"Android 不认数组根"准备的),
否则一份能过的稿只能证明"两边都没坏"。
⑤ **改完必须回到真机跑一次真码**。这次主机差分先给过 440 处违例,而那是**修复前**的旧输出目录没重跑 ——
差分装置的"陈旧产物"和扫描装置的"没跑成"是同一类假阴性(见 `zero-hit` 那套准则)。

**补记(2026-10-07,同一套夹具手法第二次用出去,量的是播放链路 —— 顺带纠正一条把死路径记到活路径头上的文档)**。
起点是 ROADMAP 那一行「鸿蒙 native 解码只验过 m4a/AAC」。读码读出来的是**两条互不相干的解码路径被写成了一条**:
用户侧播放走系统 `media.AVPlayer`(`PlayerController.ets:121`),格式支持是**系统的**,本仓库一行解码代码都不经过;
而 `reverb_pcm.cpp`(`OH_AVDemuxer` + 按 track 报回的 mime 建解码器)只服务于**转写的 PCM 输入**,唯一入口是
`SpeechTranscriber.ets:118 PcmReader.open`,上面压着 `Features.ets:38 LOCAL_ASR=false` ⇒ 界面走不到(硬规矩 2:
ArkTS 无 DCE,代码确实在包里,但不可达)。**所以那一行原本把死路径的账记在了活路径头上。**

跑的三份是 ffmpeg 合成的 12 秒正弦,同一份 feed、同一个 `http.server` + `hdc rport` 通道(和上面那套一模一样),
从发现页搜索框粘地址(**这次连订阅都不点**,直接从搜索结果进频道页点单集):

| 单集 | 形状 | AVPlayer 报回的 duration |
|---|---|---|
| MP3 单声道 24 kHz | `-ac 1 -ar 24000` | `dur=12048` |
| MP3 立体声 44.1 kHz | `-ac 2 -ar 44100` | `dur=12042` |
| AAC 单声道 22.05 kHz | `-ac 1 -ar 22050 -c:a aac` | `dur=12000` |

**判据形态是两行成对,不是一行**:`[Player] state=playing` 只证明状态机走到了播放,**证明不了它解出了时间轴**
(时长取不到时界面照样能"播放中")。成对的那一行是 `[Player] 跳点落空 seek=0 dur=<N>` ——
它本来是给「片尾 8 秒批注点不开」那类判据准备的落空取证(见 H133 与代码注释),而 `resume=0` 的单集必然走到这一支,
于是**它免费充当了"AVPlayer 报回的时长"这一个出口**。三条各 12 秒、误差 ≤48 ms,三条都
`state=playing` → `state=completed`,**`播放错误` / `装载失败` / `重试耗尽` / `jank` 各 0**。
处理量:app 侧日志(tag `A0E0B0/com.yuyin.reverb/Reverb`)**33 行**,其中 `state=playing`=3、
`state=completed`=3、`state=prepared`=3。**顺带白捡一条证据**:三集是**顺序自动续播**连着播完的
(每次 `completed` 之后立刻是下一集的 `播放`,队尾才 `AudioSession 已撤销` + `长时任务已释放`)——
鸿蒙的自动续播第一次有了跨三集的日志链,而不只是跨一集。

**收尾才是这条最值钱的部分:合成夹具会在用户数据里留三处痕,而"看得见的地方"清不干净。**
界面上它不出现在「继续收听」(12 秒且已播完 ⇒ 被那条 filter 挡掉),但 `history.json` 多了 3 条、
`listen_stats.json` 多了 1 个频道、`feed_cache.json` 多了 1 个键。**沙箱的真实路径是
`/data/app/el2/100/base/<包名>/haps/entry/files/`**,不是文档里随手写的 `files/` ——
按后者去 `ls` 只能看到一个 `hiappevent` 目录,差点据此得出"数据不在沙箱"。清法是
`aa force-stop` → `hdc file recv` 三个文件 → 本地按 `codec_` 前缀过滤 → `hdc file send` 回去
(属主仍是 20020217,应用下次启动直接读到)→ 重启读回:history 18→**15**、stats 10→**9**、
feed_cache 那个键**没了**、界面里 `CODEC` / `MP3` / `AAC` 文本节点 **0**。
同批把 `S9E7` 的 `positionMs` 写回**取证前的 171299 ms**(那集是用户自己听到一半的,我这轮让它多跑了 100 秒),
设备末态 = 初态:暂停在那一集、`rport` 已 `fport rm`、本机 `http.server` 已停。

**教训**:① **文档里"某条路径没验过"这类话,动手前要先验它说的是哪条路径** —— 这一行如果照着原文去补 native
那半边,投入是一个开关 + 一条不可达分支,而真正没验的(用户天天在播的 mp3)会继续挂着"没实测"。
② **取证优先找"项目里已有的、为别的用途写的日志行"**。`跳点落空` 那行不是为了这次加的,
而它恰好把要的量打印了出来 —— 省掉一次改码 + 重装(硬规矩 12)。
③ **合成夹具要预先规划"退出时的三处落盘"**(历史 / 统计 / 频道缓存),并在动手前记下将被改动的用户数据的**原值**;
只删夹具不还原原值,设备末态就不是初态。
### H151. 出包脚本把「验不了」当成「没签名」:退出码 0、最后一行 ✗,而**上一版发布物已经被删掉了**

**现象**(2026-10-07 重打 1.0.4 三个包)。在后台 shell 里跑 `android/build-release.sh`(不带 `ANDROID_HOME`),
Gradle 构建成功、脚本**退出码 0**,可 `dist/` 里变成这样:`reverb.apk` **没了**,多出一个 63 MB 的
`reverb-unsigned.apk`,日志最后一行是 `✗ 未签名 —— dist/reverb-unsigned.apk 不能发布`。
若只看退出码,这一条会被当成"包已就绪";若只看最后一行,会以为**签名材料坏了** —— 而 `keystore.properties`
与 `.jks` 都好着,把 SDK 路径给对之后重跑,同一个构建直接判成 `✓ 已签名:CN=Yuyin Reverb`。

**根因**。三层,每一层单独看都"合理":
1. **SDK 解析只认 `ANDROID_HOME` 和默认路径 `$HOME/Library/Android/sdk`**,而本机 SDK 在
   `/usr/local/share/android-commandlinetools` —— 它记在 `local.properties` 的 `sdk.dir` 里,而脚本没读那份文件。
   默认路径不存在,于是 `SDK` 是一个**指向空目录的字符串**而不是空值,后面所有 `$SDK/build-tools/*/xxx` 都拼不出东西。
2. **`IS_SIGNED` 的初值就是 0,而"找不到 apksigner"也只是没进 `if`** ——
   「产物没签名」和「判定产物所需的工具没找到」被写成了**同一个布尔**。这是一条通用形状的坑:
   工具路径解析失败 → glob 得空串 → 判定的布尔保持默认值 → 一个正常的构建被判成失败产物。
   同一根因还有第二处静默:`aapt2` 同样取空,于是连「产物包名对不对」那一步都被跳过(日志里那行"校验通过"根本没出现)。
3. **清理排在判定之前**。`rm -f "$DIST/$OUT_APK" …` 紧跟在构建之后、离签名判定约 50 行,
   所以任何后续失败都变成**净损失**:旧包已删、新包按"未签名"落盘、退出码还是 0。

为什么一直没撞到:交互 shell 的 rc 里设过 `ANDROID_HOME`(装机那一侧早就知道这台机器的 SDK 不在默认位置),
而 Gradle 自己会读 `local.properties`,所以"构建能不能跑"这一半永远是好的 ——
**只有脚本里那条自己拼路径的 shell 变量走了另一套解析**,而它只在"产物已经建好之后"才被发现没用。

**修法**(四处,都在 `android/build-release.sh`):
① SDK 解析顺序改成 **`local.properties` 的 `sdk.dir` → `ANDROID_HOME` → 默认**,与 Gradle 口径一致;
   解析完**当场断言** `[ -d "$SDK/build-tools" ]`,不成立就 exit 1 并把那个路径原样打出来。
② 「未签名」那条尾巴改成**有 `keystore.properties` 却验不了 = 硬失败(exit 1)**;
   真的缺 keystore 时仍按原口径产出 `-unsigned.apk` 并在开头警示(那是用户/CI 环境的事实,不是工具问题)。
③ `rm -f` 旧产物**挪到签名结果判出来之后** —— 失败时旧包原地保留。
④ 顺带不再依赖 `[ -n "$APKSIGNER" ] && …` 那条静默短路(走到那儿已经保证找得到)。

**验收**:
- 正向:`env -u ANDROID_HOME ./build-release.sh` → `✓ 已签名:CN=Yuyin Reverb, OU=Reverb, O=Reverb, …`,
  `dist/reverb.apk` 重新出现。**这条命令就是原来失败的那条**,所以它同时是修复的证明。
- 变异 1(断言①有牙齿):scratch 目录放一份 `local.properties`,其 `sdk.dir` 指向一个存在但没有 `build-tools` 的目录
  → `✗ 找不到 Android SDK 的 build-tools:/tmp/…/fake-sdk/build-tools` + **exit 1**。
- 变异 2(断言②有牙齿,两个方向各跑一次):`build-tools` 存在而其中无 `apksigner` 时,
  `SIGNED_EXPECTED=1` → **exit 1**;把它改成 `0`(真没 keystore)→ **exit 0** 且走到未签名分支。
  也就是说"缺工具"和"缺材料"现在报的是**两件不同的事**,不再共用一个出口。
- **仍没改的一处如实留着**:`aapt2` 那条依然是 `[ -n "$AAPT" ] &&` 的静默跳过。上面两条断言已经把
  `build-tools` 目录钉住,所以它撞不到的窗口很窄,但严格说它还属于同一类"测不了就当过"。

**教训与可复用的规律**:
① **出包脚本里每个"判定"都要能把「否」和「测不了」分开。** 这两者最常见的合流点就是
「工具路径解析失败 → glob 得空串 → 布尔保持初值」。空串要单独挡掉,不许它变成 false 的一种。
② **破坏性清理排在所有判定之后。** 一行 `rm` 和"这一版能不能发布"的判定隔了 50 行,中间任何一步失败都让
这条命令变成净损失 —— 判据不只是"退出码对不对",还包括**失败之后手上还剩什么**。
③ **「退出码 0 + 最后一行带 ✗」在日志里会被读成成功。** 失败必须 exit 1,这和硬规矩 1 的
「包里有/没有都必须可验证」是同一族:声明成功和声明失败都得是可验证的,不能只打印。
④ **本机知识要写在它适用的每一处。** "这台机器的 Android SDK 不在默认位置"此前只记在装机那一步
(`adb` / `run-as` 要手给 `ANDROID_HOME`),而**出包脚本同样依赖它**。同一条约束的两个用途,
写成一个用途就等于另一个没写。

---
### H152. 鸿蒙 `workScheduler.stopWork` 五种参数形状全部 401:关掉「订阅更新提醒」之后,那个 6 小时一次的联网检查照旧在跑

**现象**(2026-10-07 真机,SDK 6.0.2(22))。设置里把「订阅更新提醒」从开拨到关,日志:

```
[Update] 取消失败 BussinessError 401: Parameter error. The workinfo condition cannot be empty.
```

要紧的是:**这一条与"恢复备份"那条路径无关**,冷启动后手指点一下开关就能复现。
后果是用户看得见的 —— 他明确关掉了提醒,而任务还在册,系统仍会在条件满足时拉起
`FeedUpdateExtension` 遍历订阅、发通知。也就是说界面上那个开关**只改了显示**。

**根因**。客户端原生层建不出匹配条件,与 `@ohos.resourceschedule.workScheduler.d.ts` 上
`stopWork(work: WorkInfo)` 的说法不符。临时探针(`obtainAllWorks()` 前后各数一次)实测:

| # | 调用形状 | 结果 | 之后在册任务数 |
|---|---|---|---|
| A | `stopWork({workId, bundleName, abilityName}, true)` | 401 | 1 |
| B | 同 A,再加 `isPersisted: true`(注册时也是 true) | 401 | 1 |
| C | 同 A 但 `needCancel = false` | 401 | 1 |
| E | 注册时带 `parameters:{wk:'upd'}`,停止时带**同一份** | 401 | 1 |
| F | 注册时不带、停止时带 `parameters` | 401 | 1 |
| D | `stopAndClearWorks()` | **无错** | **0** |

原生层每次都是同一串:

```
[UnwrapWantParams:123] parameters not set.        (E 那一次是 Property size=1,即 parameters 确实解析到了)
[GetWorkInfo:276]      Set none conditions, so fail to init WorkInfo.
[HandleParamErr:616]   errCode = 9700406  →  ETS 层看到的就是 401
```

**所以那条"条件"不是从 workId / bundleName / abilityName / isPersisted 建的** ——
E 那一行尤其说明问题:parameters 明明解析成功(`Property size=1`),条件仍是空。
也就是说这不是"我参数写错了",而是**这条接口在本机不可用**。

**修法**(两处,都在 `harmony/entry/src/main/ets/update/UpdateNotifier.ets`):
① `cancel()` 改用 `stopAndClearWorks()`。代价写进注释:它不带条件、清的是**本应用全部**延迟任务,
   所以它成立的前提是"本端只注册这一个 work"(全仓 grep 过,`startWork` 只有这一处;
   `obtainAllWorks` 实测也只有 1001 一个)。前提同时写在 `schedule()` 上方 —— 破坏它的人会去加第二个任务,
   他不会读 `cancel()`。
② `schedule()` 不再把重复注册报成失败:同一 workId 再注册,系统抛 9700005
   「The work has been already added」,任务原样在册(实测),这是**已在册**不是坏了。
   恢复一份"提醒=开"的备份正好撞这条,原先会打一行「注册失败」。

**验收**(2026-10-07 真机,删掉探针之后的正式构建):
- 用户路径:手指拨开关关 → `[Update] 已取消订阅更新检查`,无 401。
- 恢复路径:`[Backup] 恢复完成 importedSettings=true` → 6ms 后 `已注册订阅更新检查(6 小时)`,
  prefs 里 `updates_enabled` 变 true;再恢复一份 false 的 → `已取消`,prefs 回 false。
- 「任务真的被摘掉」这一条是**在带只读探针的验证构建上**量的:注册后 77 秒取消,
  `取消后在册任务数=0`。正式构建删掉了那一行日志(它只读、不影响行为),
  所以正式构建上的可观察量是"已取消 + 不再出现 401"。
- 已在册分支:同一份 ue_true 连恢复两次,第二次打 `订阅更新检查已在册,无需重复注册`,
  同一毫秒的原生层确实是 `HandleErrCode errCode = 970000501`。
- **没覆盖**:Android 侧的 `WorkManager.cancelUniqueWork(UPDATE_WORK)`(`ReverbApp.kt:155`)本轮没重跑 ——
  不同 API、不同栈,这条 401 不迁移过去,但"关掉之后任务是否真的不在了"在 Android 上同样只有实跑才知道。

**教训与可复用的规律**:
① **"API 有这个签名"不等于"这个签名在设备上能用"。** 判据只能是**状态本身变了没有**:
   注册/取消这类功能,验收要包含一次"取消之后回头看一眼它还在不在",
   而不是"cancel() 没抛异常" —— 它抛了,而 catch 只把消息写进日志,于是失效了三个月没人知道。
② **静默 catch 会把功能失效降级成一行 W。** 这里 `Log.w('Update', '取消失败 …')` 一直在那儿,
   但没有任何一条判据去看它。能数出来的东西就去数一次(探针是只读的,加一行、验完删掉)。
③ **只在"全应用只有一个 X"前提下成立的接口,前提要写在制造 X 的那一侧**,不是写在消费它的那一侧。

---
### H153. ArkUI 的 `Toggle.onChange` 对**程序化赋值**同样回调:恢复一份备份会弹系统授权框,还把你刚导入的值改回去

**现象**(2026-10-07 真机,鸿蒙)。拿一份只含 `{"version":1,"settings":{"updatesEnabled":true}}` 的
备份(48 字节)恢复到"提醒=关"的本机上,点「恢复」之后:

```
04:27:36.935  [Backup] 恢复完成 importedSettings=true
04:27:36.943  [Update] 已注册订阅更新检查(6 小时)
              ← 42ms 后 **系统通知授权框弹出**
   (答"不允许") [Update] 通知授权失败 Notification disabled
              [Update] 取消失败 BussinessError 401 …(见 H152)
```

而设置页里那颗开关最后**显示成关**,prefs 也被回写成 false。
两件事同时错了:① 一个"导入数据"的动作弹出了与它毫无关系的系统授权框;
② 它把用户刚导进来的那个值撤销了。

**根因**。`SettingsPage.switchRow` 写的是
`Toggle({ isOn: onOf() }).onChange((v) => { onChange(v); })`。
ArkUI 的 Toggle **不区分**"手指拨动"与"父组件重渲时 `isOn` 变了",两种都回调 onChange。
于是 `applyRoot` 把 `settings.updatesEnabled` 从 false 改到 true(它是 `@Observed` 字段,设置页正看着它)
→ 重渲 → Toggle 的 isOn 由 false 变 true → **回调 onChange(true)** → 走进用户路径上的
`toggleUpdates(true)` → `requestAuth` → 弹框;答"不允许"又 `setUpdatesEnabled(false)`
→ 再一次程序化回调 → `cancel()` → 撞上 H152 那个 401。

这就是**硬规矩 9**("不要用程序化操作也会触发的信号识别用户操作")在控件回调层的形态。
之前踩的是 `isScrollInProgress`,这次是 `onChange` —— 同一族,换了个来源。

**修法**(不加状态位、不删功能,`harmony/entry/src/main/ets/view/SettingsPage.ets` 的 `switchRow`):
`onChange` 里挡一道 `if (v === onOf()) return;`。判据是**时序**而不是标志位:
手指按下时 store 还是旧值(两者不等 ⇒ 是用户);
程序化赋值时 store 已经是新值、正是它触发的这次重渲(两者相等 ⇒ 不是用户)。
Android 侧 Compose 的 `Switch(checked = …)` 赋值不回调,没有这个坑 ——
所以本端补这一道是**对齐行为**,不是分叉。
同文件里的备份分区勾选框(`ToggleType.Checkbox`)不受影响:它 `hitTestBehavior(None)`、根本没有 onChange。

**验收**(2026-10-07 真机):
- **负向(级联消失)**:恢复 ue_true → `恢复完成` → `已注册`,整段日志里
  `requestEnableNotification` / `Notification disabled` **一次都没有**(`grep -c` = 0),
  prefs 停在 true,开关显示开。
- **正向(用户操作没被挡掉)**:手指拨同一颗开关 → 仍然走到 `requestAuth`
  (这台机器的 Ans 侧报 `bundleName not in allowList`,系统拒绝给 debug 包弹框,与本条无关),
  说明 onChange 依旧响应用户;而这一次授权被拒之后**没有再触发 cancel()**
  —— 修复前同一条路径紧跟着一行 `取消失败 401`。
- 恢复后开关的显示与 prefs 一致(修复前会被回写成导入前的值)。

**教训与可复用的规律**:
① 在 ArkUI 里,**控件回调默认不是"用户操作"的证据**。凡是 onChange 上挂了副作用
   (系统弹窗、网络、排任务、写盘),都要问一句"这个值有没有可能被代码改出来"。
② 判别"用户 vs 程序"优先用**已有数据源做等值比较**,不要新增 `suppress` 标志位 ——
   标志位要管复位,漏一次就把之后所有真实操作吞掉,比原 bug 更难查。
③ 这一类的复现成本极低(一份 48 字节的 JSON 就够),但**只有真机看得见**:
   编译、类型检查、逻辑走读全过。凡是"导入 / 恢复 / 默认值回填"会改到界面正在显示的字段,
   都该进装机验收清单。
### H154. ForEach 的键值只写 id,那一行**从被迭代数组里取的所有字段**就整场冻结 —— 而同行的 `isPlaying` 照常动

**现象**(2026-10-07 真机,鸿蒙)。两处,同一个形状:

1. **音阁 · 历史**:长按某一集 →「标记已播完」。store 写盘成功(`history.json` 里 `played:true`),
   但**这一行原地不动** —— 标题不转灰、对勾不出现;切到别的分段再切回来还是不动,
   **只有杀进程重开才对**。
2. **发现页「继续收听」卡的进度条**:把 E7 从 3.57% 拖到 79.6%(进度每 5 秒落盘一次),
   卡上那根条子**停在 12 px**;切去音阁再切回发现,仍是 12 px。

而**同一行里的 `isPlaying` 是好的**:迷你条按播放,历史行封面上那个 ▶ 立刻变成 ⏸。
于是症状长得像"个别字段坏了" —— 这是本条最容易误判的地方。

**根因**。ArkUI V1 的 ForEach 按**键值**决定要不要重跑 itemGenerator:数组整个换了新的、
键没变 ⇒ 不重跑 ⇒ 那个子组件的所有入参一律停在**创建那一刻**。

- `played: h.played`、`positionMs: h.positionMs` 取的是**迭代项自己的字段**,
  唯一的刷新通道就是 itemGenerator 重跑 ⇒ 冻结。
- `isPlaying: this.player.isPlaying` 取的是**另一个 `@Observed` 对象**(`@ObjectLink PlayerController`),
  走属性级订阅那条路,与 ForEach 的键值判断无关 ⇒ 会动。

规律:**从被迭代的那个数组里取的字段,改了不会就地刷新;从别的被观察对象取的会。**

**为什么全端 12 个 ForEach 只中这两个**。其余五个单集列表(最新 / 收藏 / 下载 / 搜索结果 /
频道详情页)的 `played` 写的是 `this.history.isPlayed(e.id)` —— 读的是**另一个 store**,
不是它正在迭代的那个数组,天然走通。只有历史页拿 `history.history` 当数据源、
又显示同一份数据里的 `played`;「继续收听」同理(迭代 `continueEntries()`,显示其中的 `positionMs`)。

**修法**:键值把"这一行会显示的、还会变的量"包进去。

- 历史:`(h) => \`${h.episode.id}|${h.played ? 1 : 0}\`` —— 只有被点的那一行重建一次。
- 继续收听:`(h) => \`${h.episode.id}|${Math.round(h.positionMs / h.durationMs * 100)}\``。
  **按 1% 取整**而不是直接放 `positionMs`:进度每 5 秒一跳,键每跳一次就重建一次卡片
  (硬规矩 7 的反面),而那根条子本来就只有 1% 的分辨率 —— 90 分钟的集取整后约一分钟重建一次。
- 顺带拆掉一处同源的隐患:历史页 `onTogglePlayed` 原先写 `!h.played`,那个 `h` 是
  **生成这一行那一刻的快照**;改成回 store 问一次 `!this.history.isPlayed(h.episode.id)`
  (一次点击问一次,不在渲染路径上)。搜索结果那一处早就是这么写的。
- **没有**改成"历史页也从 store 读 `played`"来绕:值仍然来自同一个数组,同样不刷新,
  还给每一行多加一次整表扫描(≤100 行 × O(n),渲染路径不做解析 —— 硬规矩 6)。

**验收**(同一台机、同一份数据,改前改后各跑一遍):

- 改前:E5 `played` false→true,`history.json` 已变,截图上那一行标题的最亮像素
  253.1 → 253.1(一位没变),对勾没出现。
- 改后:同一行 true→false 当场掉回白字无对勾,再 false→true 对勾当场回来;
  长按菜单的文案也跟着翻(`标记未播完` ⇄ `标记已播完`,它读的是同一个 @Prop)。
- 卡片:E7 停在 79.6%,绿条从改前 12 px 变成 **350 px**(轨道 418 px)。

**教训与可复用的规律**:
① 鸿蒙端**每个 ForEach 都要问一句:这一行显示的量里,有没有"从迭代项身上取、以后还会变"的?**
   有就必须进键值。**id 唯一 ≠ id 够用**。
② 别只按"界面刷新了没有"下结论 —— 同一行里有的字段动、有的不动,恰好指出两者依赖的**来源不同**。
   看到这种"半刷新"就该去数每个参数读的是哪个对象,而不是去给那个坏字段单加一个补丁。
③ 这类问题编译、类型检查、走读全过,而且 `@ObjectLink` **确实**通知了页面(页面级重渲发生了)——
   "页面重渲了"不等于"每一行都重算了",这两件事在 ArkUI V1 里是分开的。
④ Android 同形状**不成立**:Compose 的 `items(..., key = { it.episode.id })` 里键只管身份与状态恢复,
   内容 lambda 会带着新元素重跑,所以那份写法是对的。**别拿 Android 的写法反推鸿蒙没问题。**
### H155 「点了没反应」有两个来源:状态没接上,和错误被吞进 logcat —— 而注入失败时「把目录改成只读」挡不住覆盖写

**现象**:设置页「日志」段,把 `cache/shares/` 做成写不进去之后点「分享日志」,
面板不弹、界面**一个字都不变**;唯一的证据是 logcat 里多了一行
`E Reverb/Settings: share log failed`。「发送日志到开发者邮箱」同样。
也就是说:**帮用户排查偶发问题的那两个入口,自己出问题时不告警**。
鸿蒙同两条一直在失败时写 `this.hint`,但写的是 `backup_failed`(本端值「操作未完成」,太泛),
而 `log_export` 那一条也接在同一个键上 —— 于是这一格是**双向都缺**:
Android 缺「出声」,鸿蒙缺「说清楚是哪件事失败」。

**根因**:
① `catch (e) { Logger.e(...) }` 这一形状放在**用户主动按下的行**上,等于把错误吞进只有开发者能看见的通道。
   与 H141「点了不动」同族:那条是 UI 状态没接上,这条是错误没接上,用户侧症状是同一个词。
② **这个分支从未被执行过**。上一轮只跑了成功路径,于是失败分支写什么都不会暴露。
   这也是 H142 那条「核对方向」的变体:只跑 happy path 等于没验错误路径。
③ 文案错配是**键名复用**的产物:鸿蒙这三条一直用备份段的 `backup_failed`(值「操作未完成」,太泛),
   而现成的 `share_failed`(两端值「分享图片生成失败」,讲的是剪藏海报)看名字比它更像"分享失败"。
   **键名对上不等于语境对上**,这条规律 H142 已经记过一次(那次是 `backup_failed` 被拿去做导出日志的提示)。

**修法**(两侧都是**补齐缺的那一侧**,没有把另一侧改回静默):
- Android `shareLog` / `mailLog` 各加一个 `onFailed: (String) -> Unit` 参数,catch 里调
  `onFailed(context.getString(R.string.log_send_failed))`;调用侧写进 `backupMsg`,于是弹出的是
  与导出/备份**同一个** AlertDialog(能被 `uiautomator dump` 抓到;`Toast` 抓不到,这个选择是为了可取证)。
- 两端各新增 `log_send_failed`(5 语);鸿蒙另补 `saved_fail`(5 语,Android 早有),
  把 `shareLog`/`mailLog` 的提示换成 `log_send_failed`、`exportLog` 的换成 `saved_fail`——
  后者是和 Android 的 `logExportLauncher`(失败用 `saved_fail`)拿齐。
- **鸿蒙这一格不可注入**,不是没找方法:`hdc shell chmod` 进不了应用沙箱的 `cache/`、
  `hdc file send` 写 `cache/` 被拒、`mkdir` 到媒体区 `Docs/` 也被拒(三条杠杆均实测拒绝)。
  所以鸿蒙侧只能停在「编译级 + 与 Android 同键同值」,**这里记录而不是声称验过**。

**验收**:
- ✅ Android `:app:compileDefaultReleaseKotlin` + `:app:compileStoreReleaseKotlin` 全绿;鸿蒙 `assembleHap` BUILD SUCCESSFUL。
- ✅ `log_send_failed` + `saved_fail` × 5 语种 × 两端共 **10 组**脚本逐字全等(含 fr 的弯引号 `d’envoyer`;
  Android 那边写的是直引号时要 `\'` 转义,改成弯引号后两边才能直接比)。
- ✅ **Android 真机造失败(两个入口各一次)**:`run-as <debug 包> chmod 500 cache/shares` →
  点「分享日志」弹出「日志发送失败」+ 「知道了」(`uiautomator dump` 抓到两个节点,截图同存);
  关掉后点「发送日志到开发者邮箱」弹同一句。logcat 两行时间戳对得上两次点击:
  `07:26:47.542 share log failed` → `07:27:05.480 mail log failed`。
- ✅ **正向对照**:恢复后再点同一行 → 面板弹出、里面是 `reverb-log.txt`(81,908 B),无失败提示
  (没有这一步,前面那个提示可能只证明了"注入把自己写死了")。
- **⚠️ 本条最值钱的是一次注入失败**:第一次只 `chmod 500 cache/shares` 就点了,**面板照样弹了**。
  原因是目录 owner 的 `r-x` 挡的是**创建/删除条目**,而 `shares/reverb-log.txt` 还在那里(`-rw-------` owner=app),
  打开它只需要**文件自身的写权限**,`O_TRUNC` 覆盖写完全成功。
  所以「把目录做成只读」这句话有两个可操作含义,注入前必须先清点**目标路径上的文件在不在**:
  正确做法是 `chmod 700 → rm 那个文件 → chmod 500`,并且用 `ls -l` 确认它**不在**才算注入了创建失败。
- ✅ **设备末态**:`cache/shares` 用 `rmdir` 后由应用重建(`drwx--S---`,与故障前逐字相同 ——
  toybox 的 `chmod 2700`/`g+s` 在 run-as 下不落 setgid,只能重建);文件删干净;
  `/sdcard/Download/` 下那个注入用的**目录**与 `reverb-log (1).txt` 已删;
  `files/` 六个数据文件 md5 与装机前全等,变了的三个(history / popular_cache / profileInstalled)是应用自己写的,
  `notes.json` 仍不存在。

**教训与可复用的规律**:
① **清点所有 `catch` 里只打日志的地方,再问一句:这里的触发者是用户还是后台？**
   用户主动按下的行,失败必须落到用户看得见的通道;logcat 不是提示。
② **注入"创建失败"要连"目标是否已存在"一起清点**;文件权限管覆盖写、目录权限管增删,
   这两件事在 POSIX 里是分开的,只改目录的注入对已存在的文件无效。
③ **造失败必须带一次恢复后的正向对照**,否则"看到失败提示"证明不了成功路径还活着。
④ 提示方式的选择会决定这条判据**能不能自动取证**:`Toast` 不进无障碍树、`uiautomator dump` 抓不到,
   而页内 AlertDialog 抓得到 —— 这一点决定了验收能不能离开人眼(与 H143「取证手段决定看见什么」同族)。
### H156. 解包验收里两个「0」都不是 0:一个是命令根本没跑,一个是判据词写错了形态 —— 后者顺带抓出同一键在两端渲染出不同的字

**现象**(2026-10-07,H155 之后复跑 1.0.4 三包的解包验收)。同一次扫描里两个地方报了 0,两个都不成立:

1. `aapt2 dump permissions <apk> | grep -c RECORD_AUDIO` 对**两个渠道都报 0**,于是"自分发有录音权限、商店渠道没有"
   这条判据被读成"两侧都没有"。
2. 鸿蒙 `resources.index` 里搜 `l'enregistrement`(法语「保存失败」那串的一部分)报 0,而 Android `resources.arsc`
   同一键报 1。

**根因**。两条机制不同,但是同一个形状 —— **"没有命中"和"没扫成"在输出上是同一个东西**。

1. 第一条:**本机 `aapt2` 不在 PATH**(PATH 里只有 platform-tools 的 `adb`;SDK 在
   `/usr/local/share/android-commandlinetools`,只记在 `android/local.properties` 的 `sdk.dir`)。
   命令习惯性带了 `2>/dev/null`,`command not found` 被吞掉,下游 `grep -c` 对着**空 stdin** 打出 `0`。
   这一条与 H151 同族(工具解析失败 → 判定保持默认值),区别在于 H151 发生在脚本里、这条发生在**手跑的验收命令**里,
   而 **AGENTS.md 硬规矩 1 的原文照抄就会踩到**(那里写的就是裸 `aapt2`)。
2. 第二条:**判据词本身的字面形态写错了**。Android 那条既有串在 XML 里是 `l\'enregistrement`(反斜杠转义,
   渲染出**直撇号**),而上一轮给鸿蒙新加的同一键用了**弯撇号** `l’enregistrement`。拿直撇号去搜鸿蒙当然得 0。
   这里的 0 是"扫成了,但扫的不是那个东西",而它反过来暴露了一条真实漂移:
   **同一个键在两端渲染出不同的字**。上一轮逐键读过一遍源码的核对没看出来。

**修法**。

- 期望 0 的判据必须**先看命令自己的退出码和处理量**:改成按 `sdk.dir` 取绝对路径、检查 `$?`,并把权限清单**整份打出来**
  数过行数(default 9 条 / store 7 条 + 1 枚 AndroidX 自带的 `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`)再报那个 0。
  这条已补进 **AGENTS.md 硬规矩 1**,因为原文就是这个会踩的形状。
- 漂移改的是**我这轮新加的那一份**(鸿蒙 → 直撇号)。三条理由:Android 那条是既有值;两端 fr 里直撇号都是多数写法
  (Android 59 处 vs 弯的 29,鸿蒙 51 vs 38);改鸿蒙只需重打鸿蒙一个端。
  改完按**渲染值**比对(`\'` 反转义之后)两个新键 × 五语种共十组,不一致 **0 处**;鸿蒙 07:36 重打后按直撇号形态搜得到。

**验收**:

- 三包(07:29 两渠道 + 07:36 鸿蒙)判据逐条复跑,处理量先打印:`reverb.apk` 64,954,732 B / 168 条目 / dex 6,393,976 B /
  `resources.arsc` 440,608 B;`reverb-store.apk` 3,526,803 B / 165 条目 / dex 6,379,544 B / arsc 436,388 B;
  `reverb.app` 1,090,825 B → `entry-default.hap` 解出 17 个文件 2,431,662 B(`modules.abc` 806,360 B、
  `resources.index` 84,888 B)。逐条数字与结论记在 ROADMAP 门 5 的「第五次/第六次出包」段。
- **`RECORD_AUDIO` 这一次是双侧都验**的:default 报 1(而不是重跑一遍看它非 0),store 报 0,且两边的清单都打印出来了 ——
  "期望非 0"与"期望为 0"两侧各自有证据,这是硬规矩 1 那句"声明有/没有都必须可验证"的本意。
- 同一次扫描里第三条**短词命中要回读**的例子:`p12` 在 `modules.abc` 报 1,回读上下文是混淆后的标识符 `p126` 的
  前三个字符(同一片里 `d126`/`e126`/`f126`/`r126`/`v126` 连排),不是签名材料路径 —— 判为子串误报。

**教训与可复用的规律**:

① **验收命令里不要出现 `2>/dev/null`。** 它把"命令不存在"和"没命中"合成同一个输出。宁可让 stderr 的噪音进来,
   也不要把一个没跑成的命令读成一个干净的结论。
② **凡期望为 0,先打印处理量**(命令退出码 + 被扫的字节数/条目数)。手跑的场合最容易漏 —— 脚本至少有断言兜着。
③ **搜不到先怀疑判据,再怀疑内容。** 排查顺序固定成三条:(a)判据词的**字面形态**(直/弯撇号、直/弯引号、XML 转义)、
   (b)**编码形态**(中文走 `LC_ALL=C grep -a` 搜原始字节,弯撇号是多字节)、(c)目标文件对不对。
   顺序反过来就是"资源没打进包"这类错误结论的来源。
④ **跨端字符串核对的口径是"渲染值",不是源文件字节。** Android 的 `\'` 与鸿蒙 JSON 的 `'` 是同一个字符的两种写法:
   只有反转义之后再比,才既不会把"同字不同写法"误报成漂移,也不会把"同键不同字"像这次一样漏掉。
⑤ 这一条是硬规矩 1 与硬规矩 5 的**交点**:文案一致性只有解包能验到底,而解包能不能信,取决于第 ② 条有没有跑。

**补记(同一天,把教训 ④ 当判据跑了一遍)**:那条「按渲染值比」的口径本身可以扫全库 ——
两端各 244 个共享键 × 五语种 = **1220 组**,把 Android 侧的反斜杠转义与 XML 实体还原之后再比,结果分三层:

| 层 | 组数 | 处置 |
|---|---|---|
| 值全等 | 1031 | 不动 |
| **同一句话、只差标点形态**(直/弯撇号) | **6** | **已全部对齐**(见下) |
| 措辞本身就不同(各端 UI / 渠道不同) | 183 | **本轮不动**,记在这里而不是"没有" |

那 6 条是:`transcript_fetching`(en + fr)、`transcript_preparing_audio`、`transcript_prompt_official`、
`channel_share`、`share_failed`。**方向选的是「只动鸿蒙一侧」**:同一键两端总有一边是既有值,
改动另一条就等于只重打一个端 —— Android 那两个包因此继续有效,不必为六个标点重出 65 MB 的发布包。
逐条按 Android 的值改(en 的 `publisher's` → 直撇号;fr 的 `Partager l’émission`/`créer l’image` → 弯撇号,
其余三条 → 直撇号)。改完复跑同一个脚本:**纯形态漂移 0 条**。

**验收方式不是"看文件改了"**:鸿蒙第七次重打(07:43)之后在 `resources.index` 上**新旧两种形态都搜** ——
六条各「新形态 1 次 / 旧形态 **0** 次」。后半截是负控制,它证明打出来的确实是改后的码;
只报"新形态在"的话,一份新旧都有的包也能过。顺带复跑上一轮那两个新键:
`日志发送失败` / `保存失败` / `日誌發送失敗` / `儲存失敗` 各 1 次,`Échec de l’enregistrement`(弯)**0**、
`Échec de l'enregistrement`(直)**1** —— 与 07:36 那次改口的方向一致。

**那 183 条不是遗留 bug 的理由要写清**:两端 UI 与渠道范围本来就不同(鸿蒙有电台分支、Android 有
双渠道与语音识别入口;若干条是句子结构不同而非同句改写)。所以这一层的正确处置是**逐条读**而不是
按数清 —— 它属于文案体检,不属于发布判据。**这次没读,记在这里而不是"没有问题"**;
下次真要做,判据口径已经是现成的(反转义后比,再按「是否同句」分层)。

**补记二(同日,读到第一批 3 个键 —— 而且分层口径被这次读数推翻了一半)**。
起点不是"去做文案体检",是 Android 长按菜单取证时**顺手逐字读到了菜单项本身**
(见 `docs/ROADMAP.md` 三-A 那一行),于是把这三个共享键两端 × 五语全读了一遍:

| 键 | Android | 鸿蒙 | 判读 |
|---|---|---|---|
| `mark_played` / `mark_unplayed`(zh-Hans / zh-TW) | 标记**为**已播完 / 標記**為**已播完 | 标记已播完 / 標記已播完 | 同句,只差一个「为」。菜单是动作项,「标记为 X」更完整 ⇒ **该改鸿蒙** |
| `mark_played` / `mark_unplayed`(fr) | Marquer comme **lu** / non **lu** | Marquer comme **écouté** / non **écouté** | **这条是 Android 那份差** —— 这是播客不是书,`lu` 是"读过"。en/es 两侧本来就同值(`played`/`escuchado`)。⇒ **该改 Android**,这也是本批唯一一条 deficient 端是 Android 的 |
| `queue_empty`(五语整句不同) | 「队列是空的。长按单集「加入队列」，排着慢慢听」 | 「队列是空的。在单集上长按「加入队列」**,即可排进这里」 | 同句改写,不算功能差;但**它顺带暴露了分层口径的漏洞(见下)** |

**被推翻的那半条口径**:上面写的是「先按同句与否分三层」,而 `queue_empty` 恰好**同时**落在两层 ——
它是同句改写(→ 归"措辞不同"层),可它的中文里还夹着 ASCII 半角逗号(→ 该归"纯形态漂移"层)。
按原口径,一条只要被判进"措辞不同"就**不再比标点**了,于是形态缺陷会藏在措辞层里静默通过。
**正确顺序是:先做形态归一(全角/半角、直/弯撇号),再按是否同句分层。**

顺着这条把形态那一层单独扫了一遍(判据:含 CJK 的串里出现 `, : ; ? !` 且不含 `%s`/`%d`/长数字,
排除误报后逐条回读),两端各自的条数差出一个量级:

| | zh-Hans | zh-TW |
|---|---|---|
| Android | **6** / 336 条 | **6** / 336 条(与简体同键) |
| 鸿蒙 | **18** / 333 条 | **18** / 333 条 |

鸿蒙那 18 条里最该改的是 **`privacy_consent_asr`(隐私同意页正文)** —— 合规文案里的中文标点
是最被人逐字读的一处;其余是空态与二次确认那类(`load_failed`、`discover_empty`、`empty_inbox*`、
`search_placeholder`、`confirm_clear_cache`、`set_word_highlight_sub`…)。Android 那 6 条同族
(`save_confirm_msg`、`log_clear_confirm`、`set_transcription_sub`、`transcript_running/failed/none`)。

**处置:这一批不动码,排进 1.0.4 之后。** 理由是发布判据而不是技术判断:这批全是标点与措辞,
**没有任何功能或行为差异**,而按既定口径(硬规矩 1 + 出包门第 5 行)改了就要两端三包各重打一次并复跑
整套解包判据 —— 为二十几个逗号把已经九次验收过的 1.0.4 发布包再走一遍不值,而且这一版正卡在上传前。
**清单与判据口径已经在这条里了,1.0.5 那一批按表逐条改、按同一脚本复跑(改后期望值:两端各 0 条)即可。**
### H157 「备份完成」可以是假的:把口径从「枚举 catch」换成「枚举落盘点」,抓出来的不是静默而是**主动报错成功** —— 而 `openOutputStream` 失败时返回 null、不抛异常

**现象**(2026-10-07)。起点是补掉 H155 留下的那一格(macOS 设置页三处 `try?` 静默)。为了不再靠记忆漏项,
这轮把清点口径换成**「所有落盘 / 跨进程写入的调用点」**,一次扫出三层,越往后越严重:

1. **macOS** 四条写盘(导出备份 / 导出 OPML / 导出日志 / 邮件附件)清一色
   `try? … data(using: .utf8)?.write(to:)` —— 失败**既不弹提示也不写日志**,比 Android 修好之前还安静一档。
2. **Android 的 OPML 导出整行没有成败**:回调里 `exportOpml(context, container, uri)` 返回 `Unit`,
   成功失败都不出声;而**鸿蒙同一格一直是两条提示都有**(`backup_done` / `backup_failed`)。
   H142 判据④(「失败必须出声」)那轮**清点的是「有 catch 的地方」**,这一行压根没有 catch,于是整行被跳过。
3. **最坏的一条**:Android 三条导出(备份 / OPML / 日志)共用同一个形状
   `runCatching { contentResolver.openOutputStream(uri)?.use { it.write(…) } }.isSuccess`,
   而 `ContentResolver.openOutputStream` 的**契约是打不开就返回 null、不抛异常** ⇒ null 分支让
   `runCatching` 照样 success、`isSuccess` 照样 true ⇒ **界面弹「备份完成」,用户手上那个文件里什么都没有**。
4. 顺带一处失真:macOS 本页原有的「无法恢复备份」弹窗**四套 `.strings` 一条都没译**,
   于是在英文系统上那一句仍然显示简体。

**根因**:

① **`try?`、`runCatching{}.isSuccess`、`?.use{}` 这三种形状都能吃掉错误,而且语法完全合规。**
   它们把「有没有出错」压成一个 Bool / Optional,而"没出错"与"根本没执行那次写"在它们眼里是同一个值。
② **返回 null 是 API 契约,不是异常路径。** `runCatching{}.isSuccess` 只在「这件事失败=抛异常」时才是成败判据。
   凡拿它判成败,必须先问一句:**它失败时是抛,还是返回 null / 空 / -1 / false?**
   `openOutputStream` 属于后者(同族写法:`.getOrNull()` 之后直接当成功用、`getDrawable`、0 尺寸的 `createBitmap`)。
③ **清点口径决定漏项。** 按「catch 里只打日志」清点(H155 那轮)会漏掉「压根没有 catch」的行。
   全集应该是**所有落盘点** —— 这次两处新缺口都不是从报错里发现的,是从枚举里发现的。
④ **假成功比静默更坏一档**:静默是"用户不知道成了没有",假成功是"用户以为成了"。
   前者损失一次点击,后者损失那份数据(用户会认为已经有备份了,真出事时才想起没有)。

**修法**(三端各补自己缺的那一侧,**没有**把任何一端改回静默):

- **Android** `SettingsScreen.kt`:三条导出收进一个
  `writeTextViaSaf(context, uri, build) -> Boolean`,其中 null 分支**明确 `error("openOutputStream 返回 null(目标不可写):$uri")`**,
  `onFailure` 进 `Logger.e`;OPML 行接进 `backupMsg`(成功 `backup_done` / 失败 `backup_failed` —— 与「完整备份」
  同段同键,不像 `log_export` 那样换成 `saved_fail`,因为它就在备份段里)。`backupMsg` 的声明**上移到
  `exportLauncher` 之前**(Kotlin 的 lambda 只能捕获已声明的局部变量;原先它排在下面,是因为那时只有备份那两条引用它)。
  生成文本(备份 JSON / OPML / 整份日志)也一并放进 `Dispatchers.IO`,调用方只拿一个 Bool。
- **macOS** `SettingsView.swift`:加 `private enum Prompt { none / sendFailed / saveFailed / backupFailed }`
  + 一个**只给标题**的 `.alert`(标题即三端那句短语,不新增双端没有的正文);写盘统一走
  `writeText(_:to:) async -> Bool`(IO 仍在 `Task.detached` 里,只有 Bool 回主线程驱动提示)。
  五个调用点分别接:`exportBackup` / `exportOPML` → `backupFailed`、`exportLog` → `saveFailed`、
  `mailLog` → `sendFailed` **且写不出附件就不起草这封邮件**(否则发出去的是一封挂着不存在/上一次内容的附件)、
  `prepareShareLog` → **不弹提示**,改成撤掉分享入口(`shareLogURL = nil`),因为它由 `.onAppear` 与「清空日志」
  自动调用,那一刻用户并没有点「发送」,弹「日志发送失败」反而莫名其妙。
- **提示标题为什么做成枚举而不是 String**:SwiftUI 的 `.alert(_ title:)` 要 `LocalizedStringKey`
  (StaticString 形态)才会查表,**运行期拼出来的 `String` 不会被本地化** —— 直接 `alert(promptText)`
  得到的就是"代码看着对、英文系统还是中文"。
- **文案口径**:三条与两端同名提示**按渲染值逐字对齐**。`备份失败` 取的是 Android 的措辞(鸿蒙同位置是更泛的
  `操作未完成`,那边自己的注释也嫌它泛 —— 这是已知的双端措辞差异,本轮不动任何一端)。
  四套 `.strings` 各 +6 键。en/fr 的 `日志发送失败` 里是**弯撇号**,因为那两个端的渲染值就是弯的,而这两个文件
  其余部分一律直撇号:**这是 H156 教训 ④「比渲染值、不比源文件字节」在这里的正确产物**,
  并把理由写进 `.strings` 的注释里,免得下一个人顺手把它"统一"回直的。
- **鸿蒙一行没改**:这一格它本来就是两条提示都有,它是这轮的**参照端**。

**验收**:

- ✅ Android 两渠道重打(08:20 / 08:21)。本轮上游只碰 `android/` 与 `macos/`(`git status --short` 为证)
  ⇒ **鸿蒙 07:43 那份仍是当前包**,没有为一条 macOS 的改动去重打 65 MB 之外的第三个端。
  处理量先摆出来:`reverb.apk` 64,954,732 B / 168 条目 / dex 6,392,564 B / `resources.arsc` 440,608 B;
  `reverb-store.apk` 3,526,803 B / 165 条目 / dex 6,377,744 B / arsc 436,388 B。
- 判据**两侧都跑**(不只验"删掉的那一侧"):`aapt2 dump badging` 两渠道都是 `versionCode='5' versionName='1.0.4'`;
  `lib/` + `whisper-model` default **2** / store **0**;**`RECORD_AUDIO` default 1 / store 0**,
  且两边权限清单整份打印并数过行数(default 10 条 `uses-permission` / store 8 条,差的两条正是
  `RECORD_AUDIO` + `MODIFY_AUDIO_SETTINGS`);目录接口 URL 两侧都非 0(按行计 `itunes.apple.com`=1 / `fyyd`=3 / `gpodder`=3);
  `apksigner` v2+v3 true、DN `CN=Yuyin Reverb`、`META-INF` 三件齐=3(v1 false 是 minSdk≥24 的既定口径)。
  **`aapt2` / `apksigner` 全部按 `local.properties` 的 `sdk.dir` 取绝对路径并看退出码** —— 这是 H156 那条坑的固定写法。
- **本轮新加的字面量按串验在两个包里**:`writeTextViaSaf` / `openOutputStream` / `目标不可写` 在 default 与 store
  各 1 次(中文走 `LC_ALL=C grep -a` 搜 dex 原始字节,`strings` 看不见)。同一次 dex 反而**变小**
  (default 6,393,976 → 6,392,564 B):三段重复的写盘合成一个 helper。⚠️ 但**体积不当判据**(H154 定的那条),
  这轮的判据是那三条串。
- ✅ macOS 资源侧:四套 `.strings` `plutil -lint` 全 OK、各 **199 键**、两两 `comm -3` **键集合差 0**、
  新增 6 键每套各 1 条;那条长句的**键**与代码里 `Text("…")` 的串逐字一致(脚本比过)—— 不一致就等于没译。
  zh-Hant 的六个**值**回读过,无简体独有字。
- ✅ macOS 代码侧:`bash tools/typecheck-diff.sh` —— base(HEAD)38 文件 / 309,051 B 与
  mod(工作区)38 文件 / 311,791 B **各中性化 9 类、各 0 错误**,阳性对照在唯一改动文件注入语义错并被报出
  (`SettingsView.swift:459:48: cannot convert value of type 'String' to specified type 'Int'`),撤净后回 0。
  **天花板如实写:这只证明类型没变多,一帧都没跑起来。**
- ⚠️ **没做的三条,记在这里而不是"验过了"**:
  ①**Android 这三条的失败分支一次都没在真机上走过** —— H155 那套 `run-as … chmod cache/` 的杠杆对 SAF 目标
  不适用(用户选的落点在应用沙箱之外),而本仓库**没有任何测试源集**(`android/app/src` 下只有 `main/default/store`),
  写 instrumentation 测试等于新引入一整套测试依赖,不在本轮范围。三条候选注入杠杆记在任务里,没做到之前
  这条判据只到「编译 + 串在包里」。
  **【当天稍晚闭合,见 H158】** 手法是「冻结本进程 → 让 SAF 落点在写之前变成同名目录 → 唤醒」,
  两条候选杠杆(chmod / unlink)都实测无效、原因记在 H158;**命中的是 throw 臂,`return null` 那条臂至今没有证据。**
  ②macOS 没有任何运行证据(出包固定在另一台机器,见 AGENTS.md「macOS」与三-A)。
  ③片尾还剩一处同族静默**本轮没动**:`ShareCards.saveWithPanel:238` 的 `try? png.write(to:)`,
  以及同函数 `renderPNG` 返回 nil 时四个调用方(`FootprintView.swift:42/54`、`PlayerView.swift:376/380`、
  `PodcastDetailView.swift:171`)直接 return —— 两端同位置都有提示(`share_failed`「分享图片生成失败」)。任务 #121。
  **【当天 10:0x 闭合,见 H159】** 这一格比那五处更糟:函数**返回 `Void`**,所以"调用方如实报错"这条修法根本无从下手,
  先改返回形状(`ShareCardOutcome`)。行号在这一条里已漂(改前坐标),且"四个调用方"实际是
  `renderPNG` 三处 + `saveWithPanel` 两处共五个点 —— 逐格以 H159 的清单为准。

**为什么顺手把这轮的验收固化成脚本**(`macos/tools/neutralize-sdk13.py` + `typecheck-diff.sh`):

AGENTS.md 里「本机对 macOS 改动的最强验收 = 整模块 typecheck 差分」自 2026-10-01 修正判据(H128)之后
**一直是手跑的**:要在 /tmp 的 scratch 树里中性化 9 类 14+/26-only 依赖(双参 `onChange` ×4、轮播那四个 modifier、
`focusEffectDisabled`、`themedSheet` 的 `@MainActor`、`SettingsLink`、`MainActor.assumeIsolated` ×4、
`nonisolated(unsafe)`(语法级,连解析都过不了)、整个 `@available(macOS 26)` 的 `Transcriber`、
`TranscriptStore.run` 那 68 行),再让两棵树各跑到 0,再逐个注入阳性对照。
**手跑的 0 别人复现不了**,而"复现不了的 0"正是 H156 处理的那一类问题(「没有命中」与「没扫成」输出相同)。
于是固化成:中性化**每条规则不命中就 MISS 退出**(否则那个 0 可能只是漏改)、两棵树类数必须相等、
两棵树都必须 0 错误、每个改动文件各注入一次、最后打印未覆盖范围。
**牙齿在写的时候就抓出三条自伤**:`classes_for` 把 `/dev/stdin` 这个路径本身回显成类数,使"两边相等"恒真;
`set -u` + 空数组展开在 macOS bash 3.2 下直接炸;BSD sed 不认 `\s`,轮播那三条 modifier **一条都没删掉**
(改成 `[[:space:]]*`,然后整个折进 python 保证可复现)。

**教训与可复用的规律**:

① **清点「会静默的地方」的口径是"所有落盘 / 跨进程写入的调用点",不是"所有 catch"。**
   没有 catch 的行(回调直接返回 Unit)同样吞掉成败,而它按 catch 清点时是**隐形**的。
② **用 `runCatching{}.isSuccess` / `try?` 判成败之前,先查那个 API 失败时是抛还是返回 null/空。**
   "框架不抛"是契约的一部分,而 `runCatching` 对 null 完全无感。凡是 `?.use{}` 后面接 `.isSuccess` 的写法都该重审一遍。
③ **凡是弹「完成」的分支,必须拿出"确实写了"的证据**(非 null 的流 + 写入不抛,二者都要)。
   假成功比静默更坏一档 —— 它不是"没说",是"说错了"。
④ **移植一条提示时,先确认这一端的呈现载体能不能本地化。** SwiftUI 的 alert 标题要 `LocalizedStringKey`;
   这与硬规矩 5 是同一件事的两半:键加了,还得保证查得到表(查表失败在中文系统上完全没有症状)。
⑤ **一条需要人记住九个步骤的判据,迟早会变成"手跑的、别人复现不了的 0"。** 把验收固化成脚本的成本很低,
   收益是它能被第三个人逐字复现;**而且写脚本的过程本身会逼你把每条规则的命中数摆出来** —— 这次的三条哑火就是这么发现的。
⑥ 这一轮三端**各缺一块、缺的是同一族**:macOS 缺出声、Android 缺一整行(没有 catch 因而不在清单上)、
   鸿蒙那一格是参照端。所以"对齐双端"的正确动作是**逐格问"这一格谁缺"**,而不是假定缺的总在桌面端。

---
### H158 SAF 的 mime 会参与**文件名**:导出出来的是一份 `.opml.xml`,而这一行的副标题写着「可导入其他播客 App」—— 附「在 user build 上造一次真·写失败」的可复现手法

**现象**(2026-10-07)。起因不是找 bug,是给 H157 欠的那条「失败分支没在真机上走过」补取证。
装上 debug 包跑「导出订阅(OPML)」,页面如期弹出 `备份完成`(这一行的提示本轮才补上),
但落盘产物是 `Download/reverb-subscriptions.opml.xml` —— **双后缀**。
同一格鸿蒙是 `Files.saveText('reverb-subscriptions.opml', …)`,落的是干净的 `.opml`。
两端**界面**完全一致(标题、副标题、提示都对),差别只在**产物名**;而产物名正是那一行
副标题承诺的那件事会被文件过滤器漏掉的形态。**这条差异在只看界面的任何一轮里都不可能被发现。**

**根因** `ActivityResultContracts.CreateDocument(mimeType)` 的 mime **不只是过滤器**:
MediaProvider 在 insert 时会查 `MimeTypeMap` 里该 mime 的注册扩展名,显示名不以它结尾就追加。
这里传的是 `application/xml` ⇒ 注册扩展名 `xml` ⇒ `reverb-subscriptions.opml` 不以 `.xml` 结尾 ⇒ 追加成 `.opml.xml`。
同段另外两行不受影响纯属巧合:`application/json` / `text/plain` 的注册扩展名(`json` / `txt`)本来就在名字结尾。

**修法** 只改那一行的 mime 为 `text/x-opml`(注释写码旁边)。选它的理由是**两种情形都收敛到同一个结果**:
Android 认得它 ⇒ 注册扩展名正是 `opml`,追加是空操作;不认得 ⇒ 压根没有可扩展名。
「导入订阅」的过滤器本来就是 `*/*`,与导出 mime 无关,不用一起动。

**验收**(真机 Pixel 3 / `com.yuyin.reverb.android.debug`,时间戳是设备钟)
- ✅ 改后导出:`Download/reverb-subscriptions.opml`,364 B,头三段是 `<?xml …?>` / `<opml version="2.0">` / 两条 `<outline … xmlUrl="…">`,弹 `备份完成`。
- ✅ 同轮复跑另外两行,证明改动范围只有这一行:`reverb-backup.json` 68,006 B、`reverb-log.txt` 85,288 B,名字都没被补后缀。
- ✅ **H157 欠的失败分支走通了**,而且前两次尝试都**没造成失败**,这本身是结论:
  ① `adb shell chmod 444 <落点>` —— 命令**执行成功但无效**,回读仍是 `-rw-rw----`(FUSE 不接受 shell 改权限);
     而这是 production build,`adb root` 直接被拒(`adbd cannot run as root in production builds`),`ro.debuggable=0`。
  ② `run-as <本包> kill -STOP <pid>` 冻住进程 → SAF 保存(新文件 0 B)→ `rm` 掉它 → `kill -CONT` 唤醒 ——
     **UI 仍报成功**:MediaProvider 按 `_data` 路径把文件**重开了一份**(落盘出现同名 364 B 文件)。unlink 不是杠杆。
  ③ 把 ② 的 `rm` 换成 `rm && mkdir 同名目录` ⇒ `openOutputStream` **抛**
     `java.io.FileNotFoundException: Failed to open for writing: … open failed: EISDIR (Is a directory)`,
     栈顶到 `SettingsScreen.kt:539`(即 `writeTextViaSaf`)。UI 弹 **`备份失败`**,目录没被写进任何字节。
- ✅ 异常全文是从**应用自己的导出**里拉的:`Logger` 只把消息镜像到 logcat(`E/Reverb/Settings: SAF 写入失败`),
  栈进日志文件;跑一遍「导出日志」把那 85 KB 拉到主机上 grep,才看到 EISDIR 那一行。
- ⚠️ **`return null` 那条臂仍然没有真机证据。** ③ 走的是 provider 抛异常的路径;
  `?: error("openOutputStream 返回 null(目标不可写):…")` 与它同在一条 `runCatching` 里、提示与日志完全相同,
  但要专门造出"provider 不抛而是返回 null"在 user build 上没有可复现的杠杆。
  **两条臂都编进去了,真机只验到一条,就按一句写。**
- 设备还原:测试期间在 `Download/` 生成的 6 个产物(含那个同名目录)全部删净,回到动手前的空目录;应用数据(2 个订阅)未动。

**教训与可复用的规律**

① **「弹了成功提示」不等于「产物对」**。这一行的成败本轮刚修好,它错的是**名字**。
   凡是「导出 / 保存到用户选的位置」这类格子,判据要落到 `adb shell ls -l` 的**完整文件名与字节数**上,
   不能停在界面弹了对的话 —— 后者这轮已经证明能给出一份不可用的文件名还写着「备份完成」。
② **SAF 的 mime 参与文件名生成,不只是过滤器。** 给 `CreateDocument` 传 mime 之前先问一遍
   `MimeTypeMap` 会为它补什么后缀。鸿蒙侧没有这个机制,所以这个漂移是**平台机制差异**而非谁写错,
   也正因此它只能靠比产物发现,靠读两端代码读不出来(两边代码看起来都"对")。
③ **跨端一致性要比落盘产物,不是比界面。** 界面一致而产物不一致的格子,`docs/FEATURES.md` 的矩阵也照不出来。
④ **在 user build 上造"授予之后、写之前"的时间窗 = 冻结自己的进程。**
   `run-as <自己的 debug 包> kill -STOP <pid>` 能冻住自己,而 SAF 的 ActivityResult 是排队送达的,
   于是"用户在系统选择器里点了保存"与"应用开始写"之间被拉开一个可以从主机操作的窗口(`STAT` 回读 `T` 确认冻住)。
   任何需要"在 URI 授予之后改外部状态"的取证都能用这一形状。
   **但 unlink 不够 —— provider 会重开文件;要把那个路径换成一个"同名的、不可写的东西"(目录)。**
⑤ **应用自己的日志导出可以当取证通道**:失败现场不需要 root,只要把提示分支的日志落进文件、
   再用同一轮里另一个已验通的导出行取出来。这比截 logcat 强,因为**用户手上拿到的就是这一份**。

---
### H159 macOS 的「保存海报 / 保存剪藏」返回 `Void`:三条失败臂不仅静默,调用方压根拿不到成败 —— 而这一格两端本来是有声的

**现象**

- 在「听觉足迹」页按「保存」、或在播放页按「保存剪藏」:面板弹出、选好位置、点「存储」,然后**屏幕上什么都没有发生**
  —— 没有文件、没有提示。这一条比 H157 的 macOS 五处更糟:那五处至少知道自己是 `try?`,这里函数**返回 `Void`**。
- 另一半症状更隐蔽,而且形状不同:`renderPNG` 返回 nil 时,「分享」按钮**直接不出现**
  (`FootprintView` 与 `PlayerView` 都写成 `if let posterURL { ShareLink(…) } else { 占位图标 }`)。
  用户看到的是"这颗按钮今天没了",不是"生成失败"。
- 同一件事在 Android 与鸿蒙是**有声的**:`share_failed`「分享图片生成失败」,五套语言齐全。
  所以这不是"三端一致地静默",而是 macOS 单独缺的一格 —— 修法只能是往缺的那端**补**,不是把两端删掉。

**根因**

`ShareCards.swift` 里这两个函数是整条链上唯一知道成败的地方,而它们的签名把成败信息丢掉了。
`saveWithPanel` 的三条失败臂形态还各不相同:两个 `guard … else { return }`(渲染不出来 / PNG 编码不出来)
加一句 `try? png.write(to:)`(写不出去)。`try?` 那一处正是最坏的一格 ——
**面板已经点完、位置已经选好、用户已经明确表达了要存**,只有最后一步失败,而界面一句也不说。

`renderPNG` 是同一个洞的浅版:它返回 `URL?`,调用方拿到 nil 就 `return`,原先**连日志都没有**,
所以连"事后取证"的通道也是断的(H158 教训 ⑤ 那条通道在这里不存在)。

**修法**

1. 返回形状改成能表达三种结局的枚举,而不是布尔、更不是 `Void`:
   `enum ShareCardOutcome { case saved, cancelled, failed }`。
   **取消与失败必须分开** —— 这是本仓库第三次撞到同一形状(H147 / #99:鸿蒙 `Files.saveText` 返回 `boolean`,
   于是"按了取消"被渲染成「操作未完成」)。返回 `Void` 比返回 `boolean` 更糟:它连"成功/没成功"都不回传。
2. 渲染不出来就**不弹面板** —— 没有可写的内容,弹面板等于让用户白选一次位置。
3. 六条臂各写一条 `Log.e`(`saveWithPanel` 三条 + `renderPNG` 三条,含 `error:` 参数),
   把"用户不看提示也能取证"这条路补上。
4. **只有用户刚按的那一下才出声**:`FootprintView` 的保存按钮与 `PlayerView.saveMoment` 各挂一个 `.alert`
   (标题即本地化 key,与设置页那三条同形:只给标题不给正文)。
   三处后台预渲染的调用方(`PodcastDetailView.swift:171`、`FootprintView.swift:61`、`PlayerView.swift:382`)
   **只写日志、不弹提示**:那一次渲染不是用户发起的动作,突然弹一句「生成失败」是在报告一件用户没做的事,
   而它可见的症状(分享按钮不出现)已经是这一格自带的反馈。这个取舍是**提示密度由调用点决定**,
   所以决定权必须留在调用方 —— 也就是第 1 条为什么改签名而不是在函数里弹框。

**验收**

- 文案:`分享图片生成失败` 一个键 × 四套 `.strings`,199 → 200 键 × 4 全中(macOS 只有 4 套 lproj,
  **简中是基础语言、键名即原文**,见硬规矩 5 —— 所以这里数的是 4 个文件、核对的是 5 个语种)。
  四套 `plutil -lint` 全 OK;四套键集两两 `comm -3` **0 行差异**。
- 五语取值与 Android / 鸿蒙**逐字**对照:`分享图片生成失败` / `分享圖片產生失敗` /
  `Couldn’t create the share image` / `Impossible de créer l’image à partager` /
  `No se pudo crear la imagen para compartir`。en 与 fr 是**弯撇号**(两端渲染值就是弯的),
  按 H156 教训 ④ 照抄渲染值,而不是照抄本文件其余部分的直撇号风格。
- 代码:`bash macos/tools/typecheck-diff.sh` —— base(HEAD)与 mod(工作区)各 38 个 swift 文件 /
  311,791 与 314,475 字节,同一份中性化脚本各 9 类,**两棵树都 0 错误**;
  阳性对照对本轮三个改动文件各注入一次,各自都被报出
  (`FootprintView.swift:90` / `PlayerView.swift:519` / `ShareCards.swift:275`),撤净后回 0。
- 顺带一条体检发现:四套 `.strings` 里 `重试` **各出现两次**(en 的 94 / 170 行),两处值相同 ⇒ 无实际影响,
  且 **HEAD 版本同样如此**,不是本轮引入。记在这里是因为"键集体检"要连重复一起数,
  否则下一个人看到 `dup=1` 会误以为是新加的。
- ⚠️ **这一格的运行时行为一条证据也没有。** 本机跑不了 macOS 的出包与实跑(AGENTS.md「macOS」一节那六层实测),
  所以「失败时真的弹出来了」「取消时不弹」两条都只到类型层面。它与 H157 那五处设置页提示同待遇,
  一并挂在任务 #59 / `docs/ROADMAP.md` 三-A 的构建机清单上。H157 收尾段那条 ③(本轮没动 `ShareCards.saveWithPanel`)
  到此闭合。

**教训与可复用的规律**

① **返回 `Void` 的写盘函数不可能"如实"。** 想加提示,第一步是把签名改成能承载结局的形状
   (枚举 / `Result`),而不是在函数内部偷偷弹框 —— 后者会把"要不要提示"的决定权从调用方拿走,
   而这一轮恰恰需要区分"tap-time 要提示 / 预渲染不提示"。
② **"取消 / 失败 / 成功"三态是这一族的固定形状**,不是本格的特殊要求。同一件事本仓库已在三处各发明一次
   (鸿蒙 `SavedResult{cancelled, ok}`、macOS 本轮的 `ShareCardOutcome`)。下次再加保存路径直接沿用三态,别再返回布尔。
③ **"分享按钮不见了"本身就是一种静默**:它把一个错误降级成了界面缺件,用户不会把它报成"保存失败",
   而是报成"按钮没了"。所以补提示要连带把 nil 的来源写进日志,否则从报告文字对不到代码分支。
④ 三端同族清点的判据词是**"所有落盘 / 跨进程写入的调用点"**(H157 教训 ①),而"缺的那一格在哪个端"每轮都可能换
   —— H157 那轮是 macOS 与 Android 各缺一块,这一轮补的还是 macOS。**不能假定缺的总在桌面端,
   也不能假定补过一次就补完了**:`ShareCards` 在设置页那五处的同一轮清点里就被列出来过、又被排在下一轮才做(任务 #121)。

---
### H160 两端 × {fr, es} 真机通读:一处「只去点、没去逗号」留下的尾巴、一处同端两个词名,而进度条念出来是原始毫秒

**现象**(先给处理量 —— 没有分母的 0 与没有分母的命中都不算结论)

| 端 | 取证形态 | 处理量 |
|---|---|---|
| 鸿蒙 | `uitest dumpLayout` 逐页落盘 + `snapshot_display` 截图 | **83 份 dump / 13,958 个节点**,`text` 非空 2,221 条逐条读过 |
| Android | `uiautomator dump` 逐页落盘 + `screencap` | **63 份 dump / 931,816 B**,`text` 非空 947 条、`content-desc` 非空 257 条 |

两端各把应用语言切到 Français / Español,走查 音阁(四个分段)→ 发现 → 播放页 → 队列 → 逐字稿 → 足迹 →
频道页 → 设置(全多层)→ 关于页(五段长文)→ 备份对话框 → 语言弹层 → 许可页。跑出来四类东西:

1. **真渲染缺陷 1 条,Android 独有、两个调用点**:倍速标签在 fr/es 界面上渲染成 **`1,×`**。
   dump 原文里这个形状命中 **11 次**(播放页 chip 与设置行都有),正常形态 `1×` 只出现 2 次。
2. **同端两个词名 1 条,两端各 1 处**:fr 关于页的功能清单把「印记」的单位写成 `tampons`,
   而同一语种其余各处都叫 `sceau`(页面标题另有 `Empreinte d'écoute`,那一处是对的)。
3. **无障碍读数缺陷 1 条,鸿蒙**:播放页进度条节点在 dump 里的 `text` 是 **`101300.000000`**
   (6 次命中,单位毫秒),而界面上同一时刻写的是 `01:41` —— ArkUI 的 `Slider` 不设 `accessibilityText`
   时,**直接把 value 的原始数字当可读文本**。
4. **两条"看着像缺陷其实不是"**(结案见下),另有**两处登记不改**(许可页中文硬编码、隐私页只有一语)。

**根因**

① `1,×`:`"%.2f".format(...)` 走**设备默认 locale**,法/西里小数点渲染成逗号(`1.0` → `1,00`);
而去尾零那行写的是 `.trimEnd('0').trimEnd('.')` —— 第二个 `trimEnd` **只认 `.`**,逗号留下了,拼上 `×` 就是 `1,×`。
中文/英文环境里分隔符本来就是 `.`,**所以这条在开发机上永远看不见**。
② `tampons` / `sceaux`:同一语种里"页面名"和"单位名"各有过一版译文,统一单位那一次动了逐项列表的 6 处,
漏了关于页那一段 —— 它是**一整段长文**,逐项 review 的视线根本不过它。
③ 进度条不是 bug 而是**平台默认值**:控件把裸 value 交给读屏,而这里的 value 有量纲(毫秒),
默认值必然没信息。

**修法**

- `PlayerScreen.kt` 的 `formatSpeed` 与 `SettingsScreen.kt` 的 `speedLabel` 两处都改成
  `.trimEnd('0').trimEnd('.', ',')`。**为什么不干脆强改成 `.`**:非整数倍速在法/西本来就该写 `1,25`,
  强改点号是把另一个错修对;要去的只是"小数部分被摘掉之后悬挂的那一个分隔符"。
- fr 关于页 `tampons` → `sceaux`,两端各一处(`android/.../values-fr/strings.xml`、`harmony/.../fr_FR/element/string.json`)。
- 鸿蒙 `SeekBar.ets` 给 `Slider` 加 `.accessibilityText(\`${formatTime(当前)} / ${formatTime(总长)}\`)`,
  与进度条下方那行文本**逐字一致**;不新增五语键(纯数字时间各语言都读得通,理由同 `DateParse.formatCachedAt`)。

**验收**

- ✅ **`1,×` 做了主机端复算**:把两处逻辑等价地写成 Java(同一个 `String.format` 底座),
  处理量 **4 locale × 5 个倍速 = 20 组**。fr/es 下 `1.0` → 改前 `1,` / 改后 `1`,`2.0` 同理;
  `1.25` → 改前改后都是 `1,25`(分隔符没被强改);**zh/en 下改前改后逐字节相同** —— 这一列是阴性对照,
  证明修法只咬住出问题的语种。
- ✅ Android `compileDefaultDebugKotlin` + `compileStoreDebugKotlin` 全绿。
  ❌ **没有重新装机复验**(要覆盖安装,按硬规矩 12 得先问;本轮设备已还原并息屏)。
- ✅ fr 词名:两端 `tampon` 计数**改前 1 / 改后 0**;资源解析体检照旧 —— Android fr 336 键、鸿蒙 fr 333 键,无缺键无重复键。
- ❌ **进度条那条改完仍然只能实听**:`uitest dumpLayout` **整条通道没有无障碍字段**
  (本轮 83 份 dump、13,958 个节点里 `description` 非空 **0 个**,而同批 `text` 非空 2,221 个 —— 后者是阳性对照,
  证明不是解析写错)。这是 H143 根因 ③ 的推广,详见其 2026-10-08 补记。
  Android 对照侧同样取证不到:`android.widget.SeekBar` 节点 `content-desc` 是**空串**,dump 的 XML 里也不含 range 信息。
  **先前注释里那句"Android 交给 RangeInfo、念百分比"是没测过的推断,已按实测删掉。**

**两条结案:看着像缺陷、其实不是**

- **fr/es 界面里出现非本地格式的日期**:两端在同一位置的形态**彼此一致**,是"数字日期不参与本地化"的既有口径,不是漏翻。
- **西语有两个名字**:页面叫 `Huella de escucha`、单位叫 `sellos`。三端都是"页面名 + 单位名"两套,
  是设计而不是漂移(判据:另一端的同一位置同形 → 漂移;三端同形 → 设计)。

**两处登记不改**

- **许可页有中文硬编码**:`LicensesScreen.kt:34-35` 写的是 `whisper.cpp(离线语音识别)` /
  `Whisper 模型 ggml-base-q5_1(OpenAI)`,而 `Lib.name` 是 `String` 字面量、不走资源。
  **它只在 default 渠道出现**(`AsrFactory.HAS_ENGINE` 是编译期常量,store 渠道那一支被 R8 连字符串一起删,
  理由就写在 :30-33 的注释里),所以影响面是"自分发用户的 fr/es 界面里混进两行中文"。
  改法是把那两条拆成资源键 × 五语;这一版卡在上传前 ⇒ 排到 1.0.5。
  **补记(同一天,2026-10-08):这一条没有排到 1.0.5,当天就改了并随之重打三包(第十次)** ——
  动手才发现它比登记时估计的贵:把字面量搬进资源**改变了「包里没有」这件事的证明方式**(资源不参与 R8 的 DCE,
  store 渠道必须另加空串覆盖),这些写在 **H161**;登记时那句"改了就要两端三包重打"确实兑现了。
  同一轮还顺手把 H160 未覆盖范围里那条**跨端小数分隔符漂移**一起对齐了(也记在 H161)。
- **`site/reverb/privacy.html` 只有一份简体中文**:实测 `<html lang="zh-CN">`、`hreflang` **0 个**;
  而**五语的 `privacy_url` 指向的都是它**(两端 10 处命中逐条读过,URL 完全相同)
  ⇒ fr/es 用户从同意页与关于页点开的隐私政策是中文。这条是**对外承诺面**不是界面串,
  不改的原因是它属于**站点工程 + 部署**(三个副本与 rsync 那条坑见 H144),不在装机窗口内。

**这一轮的五个工具坑**(每一个都能单独造出假结论)

| 坑 | 症状 | 修法 |
|---|---|---|
| `snapshot_display -f xxx.png` | 该工具**只接 .jpeg**;给 .png 静默失败,`file recv` 拉回来的是**上一张**图 ⇒ "截图证明这页长这样"证明的其实是上一页 | 后缀固定 `.jpeg`,并用大小/mtime 当场确认是新图 |
| `hdc file send <本地> <沙箱路径>` | 只能**覆盖沙箱里已存在**的文件,新建一律 `Permission denied`(shell uid 2000 不在应用 gid 里) | 还原基线走"逐个覆盖已有文件 + 每个 md5 复核";要新建得换 `run-as`(Android)或媒体库目录(见 #88 那轮) |
| `uiautomator dump` 失败 | 失败时**不覆盖**设备上那份旧文件,脚本连读三次都是同一个语言弹层,看起来像"页面没变" | dump 前 `rm -f`、拉回后校验 XML 头、失败重试(本轮 4 次) |
| 改应用语言 | activity recreate 期间 `mCurrentFocus … EXITING`,`dump` 持续 `ERROR: null root node` | 每次改语言后 `am force-stop` + `am start` 再取证 |
| 按坐标盲点 | 两次落到意料外的页(一次进许可页、一次回桌面) | 每次点击后先 dump 确认页面身份再继续 —— 本轮正是因此误采到 es/fr 许可页,才发现上面那条中文硬编码 |

**教训与可复用的规律**

① **"去尾零"这类修剪,分隔符要按 locale 枚举,不能只写 `.`。**
判据词:任何 `trimEnd('.')` / `removeSuffix(".")` 作用在 `String.format` 的结果上,都要同时问逗号怎么办。
② **非默认语种必须真机切一次,而"切一次"的正确形态是逐页落 dump 再读串,不是肉眼看两屏。**
本轮三条缺陷里的两条(`1,×`、`tampons`)只在串比对里冒出来 —— 截图 review 会让它们划过去。
③ **"这个端读不到无障碍信息"要说清是工具读不到、还是应用没给。** 这次差点把"参数没生效"当结论去回滚:
正确做法是先证明**通道本身有没有那个字段**(整轮 13,958 节点 0 个非空 `description`,而 `text` 有 2,221 个非空
⇒ 缺的是 description 这条通道,不是我的改动),再谈改动有没有效。
④ **同语种"页面名 vs 单位名"两套词可以,同语种同一角色两个词才是缺陷。**
判据是拿一个概念的**全部出现位置**数一遍(`sceau` 几处、`tampon` 几处),而不是只看新写的那一处。
⑤ **对外承诺面的语种覆盖要用 URL 反查,不能用界面正查。** 从 fr/es 界面看不出隐私政策的语言问题
(链接渲染完全正常);只有把资源里的 URL 拿出来、和站点文件的 `<html lang>` 对一遍才暴露。

**未覆盖范围**(写了才算扫过)

- `1,×` 的修法与 fr 词名改动**没装机复验、也没重打包** —— `android/dist/` 里那两个 1.0.4 包**早于本轮修复**,
  要等下一次重打才带上。
- 截断/溢出:逐页读过 dump 串的完整性,并对最险的三处(印记页标题、印记页副提示、音阁分段条)回读了截图;
  **没做像素级溢出测量**,窄屏 × 最大字号那一档没覆盖。
- **需要母语者判断的两条,机器给不出结论**:`genre_truecrime` 法文写作 `True Crime`(Apple 用 *Histoires vraies*)、
  `region_short_auto` 西文写作 `Auto`。已登记,本轮不动。
- **两端在 fr/es 下小数分隔符不一致**:鸿蒙 `${speed}×` 是裸数字拼接,恒为 `1.25×`;Android 走 locale,`1,25×`。
  这是**跨端漂移、不是本端缺陷**(各自内部都自洽),要在鸿蒙侧引入 locale 才能对齐 ⇒ 只登记(ROADMAP D 节)。
- macOS 端本轮**一屏都没看**(本机跑不了构建,AGENTS.md macOS 一节六层实测)。
- **读屏一次都没实听过**,上面第 3 条改动的判据至今是空的。
- 设备遗留:鸿蒙机上装的是**含本轮改动的 debug hap**(与在架 1.0.3 不同码);Android 侧 6 个数据文件已还原并 md5 校验,
  **`popular_cache.json` 是唯一没能回到 walk 前状态的**(81,350 → 93,176 B)—— 它是榜单缓存、不含用户数据,
  重刷一次即再生;其余(应用语言回「跟随系统 / Système」、prefs md5 全等、无残留临时文件、两台都息屏)已核对。
