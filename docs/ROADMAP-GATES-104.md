# ROADMAP-GATES-104 — 1.0.4 发版门原文(照抄,未改一字)

> 拆自 [`ROADMAP.md`](ROADMAP.md),2026-12-14(文档写作规矩 2)。引用门号/判据时到这份找;
> 这一轮的「现状」结论已并进 ROADMAP 与 CHANGELOG,这里只作验收判据的存档。

### 1.0.4(目标:**Android + 鸿蒙双端上架**,2026-10-06 用户定)

本版不是"攒一批改动起个名",而是**两端都要出正式包并交到分发渠道**:Android 走商店渠道(华为应用商店 + 自分发 apk),鸿蒙走应用市场。
由此,下面五道门**全过才有包**,顺序不按"哪个先做完"而按"哪道门会挡死后面所有步"。

> ⚠️ **本节里点名的 `*/dist/_backup-1.0.4-pre*/` 备份目录已在 2026-10-18 的清理整批删掉**
> (`android/dist/` 只剩 `_backup-1.0.4-preRebuild-1015/`,鸿蒙那批全没了)。
> 因此文中「**它同时就是下面所有数字的负对照包**」这类句子**现在只是当时的记录,不再是可复跑的判据**:
> 那些 new=1 / old=0 的对比确实在 10-07 ~ 10-10 跑过,今天已经造不出旧那一侧。
> 清理判据、事故与现存清单见 `docs/TROUBLESHOOTING.md` H204 与本地 `docs/STORE-OPS.md` 十三。

| # | 门 | 现状与判据 |
|---|---|---|
| 1 | **Android 的 1.0.2 拒因必须先解**(=#62) | 商店在架版本停在 1.0.1,1.0.2 因 `a.gray.BulimiaTGen.f`「风险应用」**误报**被拒(H120),此后 Android 整体暂停上架。**这条不解决,1.0.4 传上去撞的是同一堵墙** —— 与本版代码改动无关,属前置。**2026-10-10 路线重排**:「申诉」撤出(腾讯无可跟进的人工通道,用户口径)、「买 CA 代码签名证书」出局(Android 信任根里没有颁发者字段可被采信 + H120 跨证书实测)⇒ 剩下唯一手段是**候选包名判别测试包**(需要用户出包 + 装机 + 覆盖一个云端重扫周期)。**⚠️ 2026-10-10 两条追加口径**:①**跑判别之前冻结 store 包内容** —— 这个实验的全部效力来自"只有包名变了",顺手改包面特征会让结果无从归因(见 H120 教训 ⑥);②`AndroidManifest.xml:37` 的全局明文开关**不是等价改写** —— 按域白名单只能列已知域,而「按 URL 订阅」把 `http://` 当合法输入,默认拒绝明文等于关掉这条功能路径,要单独拍板(H120 后续第 3 条已按实测更正)。**不需要拍板的那一半已做**:内置清单 9 条 + 官网 OPML 3 条明文源升 https 并逐个实拉到 RSS 验过(这两家 host 的 14 个 feed 共 9,041 条 enclosure 全是 https);清单只进 default 渠道与被测的 store 包无关,但 **default 渠道的 1.0.4 包要重打**、OPML 的**线上那份还没重新部署**。**另一条不依赖厂商的路:自分发渠道不经审核,1.0.4 现在就能发**。⚠️ **2026-10-17 整行的前提解除**:真根因是**备案登记的签名公钥 ≠ 打包证书**(在包外面),换掉备案侧公钥后商店侧与腾讯管家都干净 ⇒ **H200**;为它设计的**候选包名判别测试包不必再做**。本行里仍然成立的只有两句:全局明文开关**不是等价改写**(属产品取舍)、自分发渠道不经审核 |
| 2 | **装机复验批次必须跑**(=#84/#85/#60/#61/#66/#67/#98) | 本版的改动里**绝大多数只过到编译**:备份分区勾选框(H141 六条)、日志四行与文件附件(H142 四条)、播放态跨启动补验(H129)、批注(H127/H133)、跟随系统深色(H126,市场审核提的那条 **1.0.4 必修**)、睡眠倒计时收敛(H132)、分类排序手势(H139 那批)、**无障碍标注实听三条**(H143:主播放键随状态念「播放」/「暂停」、已下载的图标念「已下载,点击删除」、快退键念「快退 15 秒」而不是「15」)。**【2026-10-07:Android 那一半已从"只能实听"变成"工具读得到",见 H143 补记】** 三条在 Pixel 3 的 `1.0.4-debug` 上用 `uiautomator dump` 的 `content-desc` 逐条读到 —— 暂停↔播放随状态**在同一坐标当场换名**、已下载↔下载两态各读到 `已下载，点击删除` 与 `下载`、把设置里快退改到 15 秒之后标签跟着变 `快退 15 秒`(所以它是按秒数重算的,不是写死)。顺手还取到收藏键随点击当场换名、队列页上移/下移/移出队列三条 —— **判据边界也写清了**:`uiautomator` 的层级取自 AccessibilityNodeInfo,所以标签读得出; 而 H129 补记那条「禁用态读不出」仍然成立,两件事不可互推。鸿蒙那三条**仍然只能实听**,而且判据在 2026-10-08 又收紧了一档(见 H143 补记):**不是「`SymbolGlyph` 这类节点恒空」,而是 `uitest dumpLayout` 整条通道没有无障碍字段** —— 本轮 83 份鸿蒙 dump、13,958 个节点里 `description` 非空 **0 个**,而同批 `text` 非空 2,221 个(所以不是解析失败,是通道就没有)。**由此新增一条同族判据:播放页进度条**。ArkUI 的 `Slider` 不设 `accessibilityText` 时把 **value 原始数字**念出来,真机 dump 里是 `101300.000000` 而界面上写 `01:41`;已加「当前 / 总长」两个格式化时间的标签,**但这条加完同样只能实听**。并且不要再拿"Android 念百分比"当对照 —— 那是没测过的推断:Android 的 `android.widget.SeekBar` 节点 `content-desc` 是**空串**、dump 里也不含 range 信息,**两端这一寸都只能实听**。macOS 那一格未动。<br>**Android 用 debug 包(正式包名里是真实用户数据,**要换签名才能装时先按硬规矩 12 备份**),鸿蒙装机前先 `bm dump` 认对面是 debug 还是 release。**装机不用问**(2026-10-16 用户改口,授权与 release 备份步骤见硬规矩 12)。<br>**已跑完的两条(2026-10-06)**:跟随系统深色 **H126**(②③④ 过,① 只到两段拼接,原始形状本机造不出来 —— 逐条与缺口见该条补记)、长时任务空窗 **H125**(播中切集两个方向各 736 / 723 ms 窗口内零 `[Background]` 行,负控制是同会话明确暂停那跳系统侧照打 `onContinuousTaskStop`)。另:播放态跨启动同日补上 **③**(冷启恢复后点迷你条:`AudioSession 已激活 → state=playing` 实测 38 / 30 ms,且**全程零条 `播放 … 源=网络`** = 没重下单、预载直接出声)、**⑥ 双向**(H145)、**⑧ 电台分支**(冷启读到 `cur=- ctx=0@0 upNext=0`、零条 `restore cur=`、迷你条节点 0)。**同日 H141 六条全部走完**(`BackupSectionDialog` 8 行连点两轮圈都当场跟着变 / 全不勾那颗 `opacity` 1.0→0.38 且点了无面板无日志 / `导出 分区=2` 与勾选数一致 / 只含两分区的旧备份其恢复框 `rows=2` 且「批注」不出现 / **取消的两条路各自都静默**:返回键有 `[Files] 用户取消保存` 无提示、✕ 连日志都没有也无日志,因为 promise 压根不 resolve / fr 与 es 各装一次语言后 8 行、行距 183px、末行完整露出且离按钮 26px 无裁切)⇒ 这一批里**唯一一条"改了交互形状、必须装机才验得到"的**已落地。**装机的同一轮里撞到并修掉两条**:(a)**H146**「语言」弹层点「跟随系统」当场不生效、冷启动也不生效 —— 根因是 `setAppPreferredLanguage('default')` 按 SDK 说明**只在冷启动生效**,而本端切语言靠 `loadContent` 当场重画;修法是当场把系统语言解析成具体标签、持久化仍存空串。(诊断期间差点被一次**假冷启动**骗过去:`aa force-stop -b <包>` 报 10104002 根本没杀进程,判据只能是杀前后 `pidof` 的 PID 变没变。)(b)**#99** `Files.saveText` 返回 `boolean`,于是导出备份 / OPML / 日志三处把「按了取消」渲染成「操作未完成」,与 Android 那四个 `if (uri != null)` 的静默口径不一致 ⇒ 改成 `SavedResult{cancelled, ok}`,已在真机双向验过(取消无提示、成功出现「已导出备份」)。<br>**同日又跑完三项**:(c)**H142 ①** —— 鸿蒙分享日志的面板里是一张**文件卡片**「Reverb log, 2.08 KB」而不是内联文本块(⚠️ 收到的那一端本机没有可用接收目标,所以"末尾不被截"这一半仍是推断,本端能证明的只有"交出去的是文件 uri");**② 只验到卡片层**(标题/描述实测「余音 HarmonyOS 日志反馈, 请描述你遇到的问题…」),**落进邮件应用之后的两条判据在本机不可验** —— 系统邮件应用里没有已登录账号,点它直接进「账户登录」页,**没有登录任何账号、没填凭据**,原路退出;分享面板按 ✕ **既无提示也无日志**(promise 压根不 resolve,与 H147 的**保存侧**必须由 `cancelled` 区分是两回事)。(d)**H148** —— 同一次同屏对照里发现设置页「当前日志 **9 KB**」而分享卡片是 3.73 KB:`sizeBytes()` 写的是「每字符 × 3」(按中文估),而日志行**以 ASCII 为主** ⇒ 2.4 倍高估;改成按 `dump()` 的真实 UTF-8 字节并算入行间 `\n`,装机后「**2 KB**」↔ 卡片「**2.08 KB**」。**判据是两个数一致,不是数字变小了**。(e)**分类排序的长按拖动四条真机走完**(慢速 `uitest uiInput drag`、velocity 200 足以同时满足 `LongPressGesture{500ms}` + `PanGesture`):首行下移一行、再拖第二行上移两行 ⇒ 草稿过半才换位且两次都对;「完成」→ `[Category] 保存顺序 19 项` + chip 行当场变序;**冷启动**(force-stop 后 `pidof` 由空到新 PID)读到 `[Category] 自定义顺序 19 项`、chip 序保持;「取消」那一路**丢弃草稿**(拖完点取消,chip 仍是旧序)。设备末态已把 chip 拖回默认(推荐/新闻/商业/…)。(f)**播放态 ⑤ 的后半(播完自动接同一列的下一集)鸿蒙真机等完了一整次**:同一列内 `ctx=5@0 → 5@1`、队列代际 1→2,不是跨列也不是电台分支;顺带量到另一条形态 —— 从批注行 `playAt` 起的播放(`ctx=1@0`)播完**不续列**,只释放 AudioSession 与长时任务,这正是设计要的。(g)**批注的备份/恢复闭环(判据 ⑤)鸿蒙真机走完**:分区框只勾「批注」→ 导出 → `Download/reverb-backup.json` 2.19 KB → 在批注段用垃圾桶删掉那条(确认框里带被删原文,`[Store] 删批注 … total=0`,段内落到空态)→ 恢复备份 → **「恢复数据」对话框里只列出「批注」一个分区**,`[Backup] 恢复完成 importedSettings=false` ⇒ 文件确实只含勾选的那一份,而恢复侧的分区清单是**从文件内容推出来的**(不是照抄导出侧的 8 行)→ 那条批注回来,文字 / 时间戳 / 所属集与删除前逐项一致,条数 1 → **再恢复一次同一个文件,条数仍是 1**(合并幂等,没有翻倍)。(h)**H138 的读盘归一在 Android 真机跑通了(2026-10-07)**:六条手写 `notes.json`(甲 `createdAt=2000` / 乙一·乙二**同刻** 3000 / 丙 `positionMs=-90000` / 丁缺 `episode` / 戊 `audioUrl` 空)经 `cat` 管道进 `adb shell "run-as <debug 包> sh -c 'cat > files/notes.json'"` 写进沙箱(**`run-as` 读不到 `/sdcard`,只能走 stdin**),`force-stop` 后冷启动 ⇒ 批注段四行:乙一 02:03 / 乙二 03:42 / 甲 10:54 / 丙 **00:00**,丁戊不出现 ⇒ 倒序、同刻稳定、负值归 0、无效条目跳过四条一次全中。**同一天把「鸿蒙侧不可取证」那句更正掉了**:应用自己的沙箱文件 `hdc shell cat` 可读(`/data/app/el2/100/base/<bundle>/haps/entry/files/`,写不可),于是两端各取一份真机写出的 `notes.json` 逐键比对:外层 5 键 + `episode` 内层 11 键**同序**、同为紧凑无空格 JSON ⇒ 三端格式互通这条从推定变成实测;唯一差异是 id 生成式(UUID vs `now-random`),合并只按全等去重故不影响。~~**鸿蒙侧这条仍不可注入**(沙箱只读、Download 那份应用读不到)~~ ⇒ **2026-10-07 更正:可以注入**。那句"沙箱只读"是在 release 签名包上试出来的,对 **debug hap 不成立** —— `hdc file send` 能直接写进应用沙箱(落盘属主仍是应用 uid,下次启动就读得到),同一手法在 H150 的双端同夹具验收里已经用来注入鸿蒙侧的订阅数据了。所以这六条夹具在鸿蒙侧复现同一张表**不再有工具缺口** —— 且**同日(2026-10-07)真的跑完了**:`hdc file send` 把乱序六条写进 `haps/entry/files/notes.json` → 冷启动 ⇒ 日志 `[Store] 批注加载 4 条`、批注段四行「乙一 02:03 / 乙二 03:42 / 甲 10:54 / 丙 00:00」**与 Android 那张表逐行同字同序**,删掉乙一之后盘上 `h138-ding`/`h138-wu` 计数归 0(整份重写带走被跳过的条目,两端行为一致)。末态 `notes.json` 推回 recv 的那份 `[]`(2 B),重启后日志仍是 `批注加载 0 条`。逐条见 H138 验收。**macOS 未跑。**<br>**设备末态如实记录**:主题与语言已回到用户原配置(跟随系统 + 深色·水墨);测试批注「装机验收批注甲」验完已删除,**批注段现在是空的**(同日为了取字节又恢复过一次、读完再删,末态仍是空)；Android debug 侧那六条 H138 测试批注也已逐条删净;同日 H133⑦ 那套 ENDED 夹具同样收干净 —— 测试批注走行内图标 + 二次确认(确认框正文带原句)删除,日志 `NoteStore remove … total=0`、`files/tail_probe.wav`(1,440,044 B)已 rm、`favorites.json` / `history.json` / `playback_state.json` / `listen_stats.json` 四份按 md5 逐字节还原到夹具之前那份快照(`history.json` 冷启动时被应用自己重写了一次,唯一差异是一个 `updatedAt` 时间戳,11 条内容与顺序全同)、收藏列的播放模式点回**随机播放**(`play_mode_map` 的 `fav=2`,与改动前同值)。⚠️ **`notes.json` 的末态是"文件不存在"而不是 `[]`** —— 这是有意:该文件先前由 `cat >` 注入过,权限落成 `666`(同目录其余都是 `600`),而批注正文是用户文本,不该 world-readable,所以删掉让应用下次写入时按自己的 `600` 重建;`Download/reverb-backup.json` 是**只含批注分区**的那一份(2.19 KB,且里面那条批注已删,恢复它不会带回任何东西)—— 覆盖掉了上一轮那份含 8 分区的测试文件;Android debug 侧为 H142 ③ 落的 `/sdcard/Download/reverb-log.txt`、`还142.txt` 与 `cache/shares/reverb-log.txt` 三份测试文件已删净(两处 `ls` 均 `total 0`,MediaStore 行随之消失),但**它的日志缓冲被「清空日志」清成了 0 B** —— 这是那条空分支判据的必经动作、不可逆,9-27 起那 8,538 行已在清空前 pull 存档。**H142 ④ 这一轮又在这台机上落了三份,同样已清**:注入用的 `/sdcard/Download/reverb-log.txt`(那一次它是个**目录**)、SAF 撞名自动改名的 `reverb-log (1).txt`(76,336 B)、正向对照重新生成的 `cache/shares/reverb-log.txt`(81,908 B);`cache/shares` 本身是 `rmdir` 之后由应用重建的,末态 `drwx--S---` 与故障前逐字相同;`files/` 六个数据文件 md5 与装机前全等(变的三份 history / popular_cache / profileInstalled 都是应用自己写的),`notes.json` 仍不存在。鸿蒙侧:H149 那套临时探针所在的**带仪表 debug 包已被干净包替掉**(4,038,933 B、解包核对过 `[Probe]`=0),真机上一集(岩中花述 S9E9)播到中途后暂停,迷你条在;⚠️ **两个合成稿缓存曾记为"删不掉",2026-10-07 已删**:原先那句"sandbox 不可写"只对 **release 签名包**成立 —— debug hap 的沙箱**双向都进得去**(`hdc file recv` 读、`hdc file send` 写、`hdc shell rm` 删,落盘属主仍是应用 uid),`files/transcripts/h137_synth_0001.zh-CN.json`(167,972 B)与 `…_0002…`(129,437 B)已用后者清掉,复验过目录里不再存在(见 H149 补记)。**这一条的教训是"删不掉"这个结论本身当时是错的**:它来自在 release 包上试了一次 permission denied 就外推到了 debug 包;<br>另外**「沙箱可写 ⇒ 备份互通不必人工搬文件」这句也被推翻过一次**:恢复走的是 `DocumentViewPicker`,它看的是**媒体库 Docs** 而不是私有沙箱,塞进沙箱选择器看不见;真正通的那一步是 `hdc file send` 进 `/storage/media/100/local/files/Docs/`(见下面 (i) 那段);<br>**剩余待跑**:H143/#92 读屏三条(**只能人耳判**,`dumpLayout` 对 `SymbolGlyph.description` 恒空)。**H133⑦(编辑器开着跨集)两端都已于 2026-10-07 验到 `ENDED` 自动续播那一瞬间** —— 鸿蒙靠把剩余时间压到 9~20 秒真等片尾;Android 先跑了一次媒体键手动换集(那一次**还没**跑到那一寸),随后用离线夹具补上:90 秒合成 WAV 走 `file://` 播、夹具列表放收藏列、下一集故意指向一个不存在的文件 ⇒ 自动续播立刻 `onPlayerError code=2001` → `state IDLE`,于是"编辑器开着而 `current` 已换"这一格从一闪而过撑成 48 秒的稳定窗口。判据是盘上那两个数(`episode.id` 仍是甲、`positionMs` 仍是开弹层那一刻的 36679,而保存发生在换集之后 48 秒)。手法逐条记在 **H133 的补记**。<br>**(i)H140 的跨端恢复 ✅ 已于 2026-10-07 双向真机跑完,28 项断言 0 条 ✗**(原判据 = Android 导出 → 鸿蒙恢复,逐项核对深色态/字号档/语言/仅 Wi-Fi/更新提醒/分类顺序,反向再跑一遍 —— 两侧都跑了:Android 导出 14 键 → 鸿蒙 `preferences/reverb_settings`,鸿蒙导出 14 键 → Android `reverb_settings.xml` + `reverb_prefs.xml`;界面侧当场生效:鸿蒙转深色,Android 整页转浅色·宣纸 + 字号「特大」+ 快进 30 秒并弹「恢复完成」)。<br>**这条为什么此前挂"未真机"、又是怎么解开的**:(a)**两端原本设置完全相同**,直接交叉恢复验不出东西 —— 所以先把每端各挑 ≥2 个键改成与对方不同的值,再拿对方的导出恢复,然后**逐键**核对(本端自产自读永远测不出"导出少写了一个键")。(b)**阻塞点不在工具而在选路**:恢复走 `Files.pickText` → `DocumentViewPicker`,它浏览的是**媒体库 Docs**(`/storage/media/100/local/files/Docs/`),不是应用私有沙箱 —— 把文件塞进沙箱选择器看不见;而 `hdc file send <本地> /storage/media/100/local/files/Docs/` 直接落得进去(属主 `20001006`,与选择器自己写出的那份同一属主),选中后应用**真的读到了内容**(日志 `[picker] document select … errorcode is = 0` + 返回 URI,28,930 行 hilog 里 `恢复解析失败` **0 次**;内容只有 `{"probe":"send-test"}` 的探针文件走的是「无法识别的备份文件」那一支 —— **文件读不出/解析失败**与**读出但不是备份**在日志上分得开)。<br>**三个操作坑 + 两条口径记在 H149 的第三层补记里**,择要:① 选择器顶部「文档」芯片查的是**媒体库索引**,hdc 推进去的文件它看不见,必须走 浏览 → 我的手机 那棵目录树;② SAF 宫格视图的 `dump` 里 text/bounds 会**错一格**(第一次交叉恢复因此点到了同名旧文件,那一次不作数 —— 夹具必须换名或换目录);③ **Android 有两个 prefs 文件**(`reverb_settings.xml` 存大部分设置,`category_order`/`region_override` 在 `reverb_prefs.xml`),鸿蒙只有一个,核对时别只看一处;④ 字号**两端都优先 `fontScale`、下标 `fontIndex` 回落**,所以一份文件不会在两台机器上落出两档;⑤ `categoryOrder: []` 在两端都是**「不动本机顺序」的有意语义**,不是失败。<br>**这一批里"帧率/重建次数"那三条已于 2026-10-07 全部量完(H132 睡眠倒计时、H137 逐字稿渲染路径、H139 分类胶囊跟手)**,用的不是数 jank(它们身上 jank 恒为 0,而"没掉帧"证明不了"没白重建"),是临时属性计数器:组件根节点挂 `.opacity(Probe.op('x-const'))` + `.saturate(Probe.op('x-dep', this.<@State>))`,每秒把计数打一条 `[Probe]` 进 hilog,`SeekBar` 那一支(自己 250 ms 轮询,必然 4/s)当阳性对照。**结论三条**:定时开着时**只有** `SleepCountdownText` 每秒重建 1 次、播放页与迷你条 0 次(H132);逐字稿页重建次数=心跳的 12/s、"当前行"判定 1/s(滚动时 3~6/s)、**且 1400 句稿那一页只数到 15 个稿行节点 ⇒ `ForEach` 不给不可见行建 `ListItem`,原先那条"要不要换 `LazyForEach`"的结构性疑问据此关掉**(H137 + 三-A2 那一行);慢速横滑切分类时**只有胶囊**逐帧重建 112~119/s、整行 `ChipsRow` 只在手势首尾各 4 次(H139)。**探针已从工作区与装机包里撤干净**(7 个文件 `git checkout --`、`util/Probe.ets` 删除、重装后 `modules.abc` 1,598,260 B 里 `[Probe]`=0 且三条阳性对照都在),手法、合成素材被推翻的第一版、以及**设备末态留有两个合成稿缓存**(见下)都记在 **H149**。<br>**H142 ③(Android 导出日志)已于 2026-10-07 真机跑完**:满日志时导出的 696,817 B / 8,538 行与分享那份 `cmp` 逐字节相同(首行 9-27、末行是刚刚那条 `[Backup] export`,整份无截断);清空后「当前日志 0 B」,再导出得 14 B、内容就是 `(暂无日志)`,与同一时刻分享侧那份 md5 全等 ⇒ 空分支两侧同源。顺带记一条取证陷阱:这台机器的中文 Gboard 会把 `input text` 的 ASCII 标点折成全角、把字母串当拼音组字,所以改名实测落盘成 `还142.txt`(扩展名是 SAF DocumentsUI 按 MIME 补的,不是应用加的)。<br>**#98 已跑完并结案(2026-10-07)**:它圈定的三条 #43 / #47 / #49 全部在 Pixel 3 debug 包上真机验过(#47 于 2026-10-05,#43 与 #49 于 2026-10-07,逐条见上面那两行),夹具与 prefs 残留已清。<br>**「恢复后按 `updatesEnabled` 重排提醒任务」(#89)也已真机走完,而它是这一批里唯一一条"接上就跑出两个真 bug"的**:关掉提醒根本没关掉任何东西(H152:`stopWork` 五种参数形状在本机 SDK 全部 401,现改 `stopAndClearWorks()`,并写明"全应用只注册这一个 work"这条前提),恢复备份会弹系统通知授权框并把刚导入的值改回去(H153:`Toggle.onChange` 对程序化赋值同样回调,现按等值判断挡掉)。逐条取证与"没覆盖"(Android 的 `cancelUniqueWork` 本轮没重跑)记在下面「手动备份 settings 分区跨端互通」那一行。**这批改动晚于上一次出的那份 1.0.4 包 ⇒ 鸿蒙已在 2026-10-07 05:03 按新码重打并复跑解包验收(判据见下面门 5 那一行的第三次出包段),同日 06:32 又因 H154 第四次重出(判据见同一行末尾);Android 两渠道这轮没有源码改动,`android/dist` 那两份仍是有效的 1.0.4 包。**<br>**H157 之后这批又添两条"只到编译"**(2026-10-07 08:2x,判据与缺口都写在 H157):①**Android 三条导出(备份 / OPML / 日志)的失败分支一次都没在真机上走过** —— 这轮把「`openOutputStream` 返回 null 也算成功」改成如实报错,而 H155 那套 `run-as chmod cache/` 的杠杆对 SAF 落点(应用沙箱之外)不适用,三条候选注入杠杆与"为什么不写成测试"记在任务 **#122**;②**macOS 设置页那五处新提示没有任何运行证据**(本机六层不够),它与 #121(剪藏海报同族静默)一起排 **#59**。Android 那两个包已按新码 08:20 / 08:21 第八次重打并复跑解包验收 ⇒ 上面那句"Android 这轮没有源码改动"只对 05:03 那一次成立,**当前 Android 的两份是 08:2x 那两份**。<br>**同日 09:1x:上面 ① 已闭合,而且闭合的方式顺手抓出一条新的真缺陷**(H158)。三条导出的失败分支**在 Pixel 3 上真走通了**(`chmod` 与 `unlink` 两条杠杆实测都不造成失败,原因是 FUSE 不理 shell 改权限、MediaProvider 会把 unlink 掉的文件重开;可用的是第三条:`run-as` 冻住自己进程 → 把 SAF 落点换成同名目录 → 唤醒 ⇒ `openOutputStream` 抛 `EISDIR` ⇒ 弹「备份失败」+ 日志带整段栈)。⚠️ **命中的是 throw 臂,`openOutputStream` 返回 null 那条臂仍无证据,不写成"两条都验过"**。而取证过程中量到**导出文件名本身是错的**:OPML 那一行落盘成 `reverb-subscriptions.opml.xml`(mime `application/xml` 让 MediaProvider 按注册扩展名补了后缀),鸿蒙同格是干净的 `.opml` ⇒ mime 已改 `text/x-opml`,三条导出各验一份产物(`.opml` 364 B / `reverb-backup.json` 68,006 B / `reverb-log.txt` 85,288 B)。**这条改动晚于 08:20 那两份包 ⇒ Android 需要第九次重打才带得上它**,判据见门 5 末尾。② 那句(macOS 五处新提示无运行证据)不动,仍与 #121 一起排 **#59**。<br>**同日 10:0x:#121 的代码已改完,它从"待办的代码"变成"待取运行证据的第三条"**(H159)。`saveWithPanel` 的返回从 `Void` 换成 `ShareCardOutcome{saved, cancelled, failed}`,两条 tap-time 调用点各挂一句 `.alert`(标题即本地化 key),`分享图片生成失败` 补进四套 `.strings`(199→200 键 × 4,五语取值与两端逐字一致含弯撇号);三处**后台预渲染**调用点只写日志、不弹提示(那一次渲染不是用户发起的动作,它自带的反馈是"分享按钮没出现")。验收 = `typecheck-diff.sh` 两棵树各 38 文件 / 中性化各 9 类 / **都 0 错误** + 三个改动文件各注入一次阳性对照全中。**"失败会弹、取消不弹"这两条本机无从取证** ⇒ 与设置页那五处、出包本身一起挂在 **#59**(macOS 不挡双端上架,但 1.0.4 的 macOS 说明要提到它)。 |
| 3 | **代码待办清账** | 排得进本版的:#97 文档失真(以代码为准)。**#97 已于 2026-10-06 收尾**,八处全部逐条拿代码行号或解包结果改口,并把 A2 的**编号口径写死**(A2-1 用 1–5、A2-2 用 6–12、A2-3 用 11–19,号段重叠 ⇒ 引用必须带小节前缀)。同一轮把政策页那两处失真**真的发到了线上**:过程里挖出两件不该漏的事 —— ① `rsync` 的源目录 `/Users/liang/Documents/web/` 是 9-20 的旧快照,**原样执行那条命令一个字节都不会变而退出码是 0**;② 新版页面里「批注进系统备份」这句对在架的鸿蒙 1.0.3 不成立(解包实测白名单 8 项、不含 `notes.json`),上线前补了「自 1.0.4 起」的限定。两条与验收方法(三方 SHA-256 一致)都记在 **H144**,部署流程补进本地运营手册第四节。**#92 鸿蒙无障碍标签已于 2026-10-06 补齐**(2 处原有 → 30 处,新增 28 处;Android 反向补 3 处,含一处硬编码中文 `contentDescription = "设置"`),文案 15 个新键 × 5 语种与 Android 逐字比对全等 —— 但**鸿蒙端读屏一次没听过**,`uitest dumpLayout` 对 `SymbolGlyph` 的 `description` 恒空,本端没有任何自动化证据,所以它的三条判据挂在第 2 道门一起走(见 H143)。**【2026-10-07 更正这一格的取证形态】** Android 那三条已经从"只能实听"变成"工具读得到" —— `uiautomator dump` 的层级取自 AccessibilityNodeInfo,`content-desc` 逐条读到并随状态/设置当场变(见 H143 补记);鸿蒙那三条仍是实听,两件事**不可互推**,别因为 Android 取到了就把本端也写成"已验"。**#93 已于 2026-10-06 结案,且结案方式是"它不是 bug"** —— H9 那句「仍未解决」早被后面的 **H17**(`updateTime` 用 epoch 毫秒后,亮屏锁屏实测 `14:48 / 45:47` 并按真实速度推进)与 **H21**(息屏约 30 秒后系统切低功耗卡片 UI,只留进度条、不显示数字,应用侧无从干预)推翻,却原地留了一百多条,于是任务清单一直把它挂成"待修的真 bug";本轮差点据此往 `AvSessionBridge.sync` 里加"把时长也写进 `AVPlaybackState.duration`",查证后**已回退**。H9 已改成指向这两条并记下教训:**排查任何"已知问题"之前,除了 grep 症状词,还要顺着同一症状的更大编号再读一遍。** **#95 同日结案,方式是"决定不做"** —— 三端读点全是按 tag 取值(没有任何一处把"表里有这个键"当成"还在订阅"),清它只省几字节,代价是丢掉"重新订阅接上原模式";判据与理由补进 H119 那条残留,两端代码注释也各写成"这是决定,不是待办"。 排不进来的如实写进 1.0.4 说明或留下个版本:**#96 Android 玻璃折射**(API 33 挡住,鸿蒙那一层在低版本本来就没有)、**macOS 全部**(#59 出包、A2-2#7 官方稿、#11 导出勾选 —— macOS 没有"上架"这一步,不挡双端)、#94 逐字稿行数差(要先定位是分句口径还是解析漏,属分析项) |
| 4 | **版本号两处 + CHANGELOG 定稿** —— ✅ 2026-10-07 已做 | Android `app/build.gradle` → `versionCode 5 / 1.0.4`、鸿蒙 `AppScope/app.json5` → `1000004 / 1.0.4`(macOS 的 `Info.plist` 早已占 1.0.4 / build 2)。**bump 的时机**:原话是"装机复验之前不动版本号,否则验的是 1.0.3、发的是 1.0.4 就脱钩"—— 第 2 道门在 10-06/10-07 两批真机里已跑完主体(H126/H125/H129/H138/H141/H145/H148 + 分类排序 + #43/#49),剩下的几条是**实听与窄窗口类**(H143 读屏三条只能人耳,H142④ 那一格窄窗口 —— H133⑦ 后来也于同日两端验完,见第 2 道门;H140 双向恢复已于同日跑完,帧率那三条亦已量完,见上一段),它们要的是"在装了本分支代码的机上量",而 debug 包与 release 包在这几条上没有差别 ⇒ 先 bump 再出包不算脱钩,如实记在这里。**CHANGELOG 的 1.0.4 节同批改口**:六处「只过到编译/一次都没点过/尚未真机」按实证改成真话(批注两端真机 + 落盘字节逐键比对、Android 渐隐像素对照、鸿蒙分类排序四条 + 字形、鸿蒙分区框六条、鸿蒙日志分享是文件卡片),**两处仍是未验的如实留着**(macOS 全部、H142④;H140 双向恢复与 H133⑦ 同日已从这几处里划掉)。同日又补一处改口:Android「导出日志」从"仍未跑"改成实测(与分享那份逐字节相同、空日志时是 `(暂无日志)`)。`CHANGELOG.md` 是对外版本说明的唯一上游(硬规矩 19),发布文案由它派生、只留本地 |
| 5 | **出包 + 解包验收** —— ✅ 2026-10-07 三包全出、判据全绿(**H150 之后重出过一次;鸿蒙又因 H152 / H153 在 05:03 第三次重出,再因 H154 在 06:32 第四次重出,判据见本行末尾**) | 处理量先摆出来:Android `reverb.apk` 168 条目 / dex 6,393,296 B、`reverb-store.apk` 165 条目 / dex 6,378,480 B;鸿蒙 `reverb.app` 3 文件 / 内含 `entry-default.hap` 17 条目(`modules.abc` 806,000 B + `resources.index` 84,508 B)。<br>⚠️ **这组数字是第二次出包的**。第一版三包打在 00:57–01:00,而 H150 的代码提交在 03:19 —— **包比代码旧**。判据不是"看起来差不多":新包里能 grep 到 H150 才有的 `&nbsp;`(Android dex 与 `modules.abc` 各 1 处,鸿蒙 abc 也 1 处),dex 比旧包大 1,156 B、abc 大 372 B。**结论写死一条规矩:dist 里的包必须在**最后一个代码提交之后**重打,否则上传的是没修的码。**<br>顺带在这一步撞到并修掉一条出包脚本的静默失败(**H151**):后台 shell 没有 `ANDROID_HOME` 时,脚本的 SDK 解析落到一个不存在的默认路径 → 找不到 `apksigner` → **把"验不了"当成"没签名"**,于是退出码 0、`dist/reverb.apk` 已被自己 `rm` 掉、只剩一个 `-unsigned.apk`。修法是 SDK 解析改读 `local.properties` 的 `sdk.dir`(与 Gradle 同口径)+ 当场断言 `build-tools` 存在 + "有 keystore 却验不了"改成 exit 1 + `rm` 挪到判定之后;两条断言各自都用变异验过有牙齿。<br>**Android 两渠道**:`aapt2 dump badging` 都是 `versionCode='5' versionName='1.0.4'` ✅;`lib/` 与 `whisper-model` default 各 1(`libreverb_asr.so` + 57 MB 模型)、**store 两侧都 0** ✅;`RECORD_AUDIO` default 在、**store 0** ✅(store 权限行数 9 条,含 `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` 那枚 AndroidX 自带的,与 1.0.2 那份备份包同形);目录接口 URL **两侧都非 0** 且与 1.0.3 逐项同数(`itunes.apple.com`=1 / `fyyd`=3 / `gpodder`=3)✅;签名 v2+v3 true、v1 按既定口径判(`apksigner` 报 false 是因 minSdk≥24 平台不采用,`META-INF/REVERB.SF`+`RSA`+`MANIFEST.MF` 三件齐=3)✅;签名者 DN `CN=Yuyin Reverb`(不是调试证书)✅。<br>**鸿蒙**:包版本 1000004 / 1.0.4、`app.debug=false` ✅;权限**恰好三条**(`INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`)✅;`libs/` 里只有自研 `libreverb_pcm.so`(57,888 B)+ `libc++_shared.so`,**无任何识别模型** ✅;`debugKey` 在 `modules.abc` 与 `resources.index` 两侧都 **0** ✅;目录 URL 非 0(abc 1/3/3)✅;**`backup_config.json` 的 includes 从 8 项变 9 项、`notes.json` 已在白名单里** —— 这条是政策页「自 1.0.4 起批注进入系统备份」那句的落地凭证(H144 里承诺的那半)。<br>⚠️ **一条如实留下的告警**:release 构建新增三条 `The 'fill' API is supported since SDK 26.0.0`(本端 compatible 是 6.0.2(22)),位置在 `SettingsPage.ets:347/390/748` 的 `Circle().fill(...)`(主题配色对话框的色点 + 开关圆点 + 关于页那颗)。已在真机当场截图核对**四颗色点全部画出来了**(青瓷/黛蓝/绯红/竹青,选中的还是青瓷没被改动),所以这台机器上不构成故障;**但更旧系统的运行时行为本机无从验证**,记在这里而不是"告警=无害"<br>**✅ 2026-10-07 05:03 第三次出包(只重打鸿蒙)**:上游是 H152 / H153 两条改动。**Android 两渠道这轮没有源码改动**(`git log fdf41d2..HEAD -- android/` 为空)⇒ 04:01 / 04:05 那两份仍是当前包。<br>处理量:`reverb.app` 1,090,628 B(3 条目)→ 内含 `entry-default.hap` 2,433,340 B / 解出 17 个文件 2,431,030 B(`modules.abc` 806,108 B,比上一份大 108 B;`resources.index` 84,508 B 不变)。<br>判据逐条都跑了 grep:包版本 **1000004 / 1.0.4**(`pack.info` 与 `module.json` 两处一致)、`app.debug=false`;**权限是集合相等**而不只是"数到三条"(`INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`,缺 0 项、多 0 项);`debugKey` 0 次、`whisper` 与 `models/` 各 0 次;`libs/` 仍只有 `libreverb_pcm.so` 57,888 B + `libc++_shared.so`;`backup_config.json` 的 includes 仍 9 项且含 `notes.json`。<br>**"新码真的在包里"按串验,不按体积猜**:`modules.abc` 里 `stopAndClearWorks` 1 次、`already added` 1 次(H152 的两支各一),而失效的那条 `stopWork` **0 次** —— 这条是负控制,它要是还在就说明打的是旧码。目录 URL 按 `grep -oa` **逐次**计 = `itunes.apple.com` 4 / `fyyd` 4 / `gpodder` 3(⚠️ 与上面第二次那组 1/3/3 **不是同一算法**:那次按 `grep -c` 数命中行数,而 abc 里这些串都在同一行 ⇒ 两组数不可互相当差分读)。<br>顺带一条会漂的记号:上面那条 `fill` 告警的位置因本次加注释从 `SettingsPage.ets:347/390/748` 变成 **347 / 390 / 766**,同三处、条数不变。<br>**仍未跑**:release 包**没有装机跑过**(它是上传市场用的签名包;本机装的是同码 debug 包,运行时证据全部来自 debug 包,见 H152 / H153 的验收段)。被覆盖的上一份留在 `harmony/dist/_backup-1.0.4-preH152-20261007-0502/`(dist 不入库,仅本机可见)<br>**✅ 2026-10-07 06:32 第四次出包(只重打鸿蒙,上游是 H154)**:同样先 `git status` 确认工作区干净、脚本自带清缓存。**这一包的"新码在场"不能用串证** —— H154 改的两处都是表达式(`ForEach` 的键值、以及把 `!h.played` 换成回 store 问一次),**没有引入任何新字符串常量**:实测新旧 `modules.abc` 的**可打印字符串集合逐条相等**(各 6,625 条,新增 0 / 消失 0)。所以判据换成**符号包差分** —— `reverb-symbol.zip` 里 `entry-sourceMaps.map` 的 74 个编译单元逐个解 VLQ 映射并数段数:**只有 `DiscoverPage.ets` 12,186 → 12,201 与 `LibraryPage.ets` 7,421 → 7,452 这两条变了**,其余 72 条一条不差;`resources.index`(sha256 相同)、`module.json`、`pack.info` **逐字节相同**(本条不动资源与配置),而 `ets/modules.abc` 从 806,108 → 806,320 B。<br>处理量:`reverb.app` 1,090,751 B(3 条目)→ `entry-default.hap` 2,433,552 B / 解出 17 个文件。**其余判据全复跑**:版本 1000004 / 1.0.4(`pack.info` 与 `module.json` 两处一致)、`releaseType Release`、`debug=false`;权限**集合相等**(三条,缺 0 多 0);`debugKey` / `whisper` / `models/` / `libreverb_asr` 在 abc 与 `resources.index` 两侧各 **0**;`libs/` 仍只有 `libreverb_pcm.so` 57,888 B + `libc++_shared.so`;`backup_config.json` includes 仍 9 项且含 `notes.json`;目录 URL 按逐次计 `itunes.apple.com` 4 / `fyyd` 4 / `gpodder` 3。<br>**上一轮三条串证的回归检查也跑了**(确认第四次重打没把已修的码打回去):`stopAndClearWorks` 1、`&nbsp;` 1、`pendingSeekExplicit` 1,失效的 `stopWork` 仍 0。<br>**顺带记一条比数体积更硬的口径**:一份包里"改了哪几个源文件"是可以直接从符号包读出来的 —— 以后凡是**改表达式而无新串**的改动,判据就用 source map 段数差分,不要用字节差。<br>**这一轮的一条副产品**:解包时顺手对比了两端系统备份白名单 —— Android 10 项(7 个 file + 3 个 sharedpref)、鸿蒙 9 项(7 个 file + 2 个 preferences),差的那一项是 Android 独有的第二个 prefs 文件(`reverb_prefs.xml`,H140 已记);**两端的 `playback_state.json` 都不在白名单里**,这是对称的(会话态不是用户内容),不算漂移。被覆盖的上一份留在 `harmony/dist/_backup-1.0.4-preH154-20261007-0640/`<br>**✅ 2026-10-07 07:29 第五次出包(H155 之后,三包全部重打 + 07:36 鸿蒙第六次)**:上游是「日志失败要出声」那一条 —— Android 两条调用点接进 `backupMsg` 弹层、两端各加 `log_send_failed`(新键)与 `saved_fail`(鸿蒙新加)的五语串。<br>**处理量先摆出来**:Android `reverb.apk` 64,954,732 B / 168 条目 / dex 6,393,976 B / `resources.arsc` 440,608 B;`reverb-store.apk` 3,526,803 B / 165 条目 / dex 6,379,544 B / arsc 436,388 B。鸿蒙 `reverb.app` 1,090,825 B / 3 条目 → `entry-default.hap` 解出 17 个文件 2,431,662 B(`modules.abc` 806,360 B、`resources.index` 84,888 B)。<br>**判据逐条(两侧都跑了,不只验"删掉的那侧")**:版本 Android `versionCode='5' versionName='1.0.4'` 两渠道一致 ✅、鸿蒙 `pack.info` 与 `module.json` 两处 1000004 / 1.0.4 ✅;native+模型 default 各 1 / store 各 0 ✅;**`RECORD_AUDIO` default 1 / store 0** ✅;目录接口 URL 两侧都非 0(dex 按行计 1/3/3、abc 按次计 4/4/3)✅;鸿蒙权限**集合相等**(三条,缺 0 多 0)、`debugKey` / `signCert` / `storeFile` / `keyAlias` 在 2,431,662 B 处理量上各 **0** ✅。<br>**本轮新增的判据词按串验在包里**:两渠道 `resources.arsc` 与鸿蒙 `resources.index` 里,`日志发送失败`/`保存失败` 两条各 1 次,且**五语十组(两键 × 五语种)在每个包里都各 1 次**。<br>⚠️ **这一轮差点把 `RECORD_AUDIO` 判反**:本机 `aapt2` **不在 PATH**(只有 `adb` 在),写成 `aapt2 dump … 2>/dev/null` 再接 `grep -c` 时命令根本没跑,`grep -c` 对空 stdin 报 0,于是**两个渠道都被读成「没有录音权限」,而自分发那份实际有**。改法是按 `sdk.dir` 取绝对路径 + 先看退出码 + 把权限清单整份打出来数过行数(default 9 条 / store 7 条 + 1 枚 AndroidX 自带 permission)再谈那个 0。这条已经写进 AGENTS.md 硬规矩 1,免得下一个人照着原文再踩一次;完整的现象/根因/排查顺序记在 **H156**。<br>⚠️ **一处「0」是判据自己写错**:鸿蒙 `resources.index` 里搜 `l'enregistrement`(直撇号)报 0 —— 回读源文件才看出我这轮新写的 fr 那份用的是**弯撇号** `l’enregistrement`,而 Android 既有的同名键是 `l\'enregistrement`(渲染成直撇号)。**同一键两端渲染出不同字**,是解包 grep 抓出来的、上一轮逐键读源码没看出来。改的是**我这轮新加的那一份**(鸿蒙改直撇号,与 Android 既有值和两端 fr 的多数写法一致)⇒ 只有鸿蒙需要第六次重打(07:36,1,090,825 B);改后十组按**渲染值**逐字节比对(`\'` 反转义后比),不一致 0 处。<br>**一条子串误报记录**:`p12` 在 `modules.abc` 报 1,回读上下文是混淆后的标识符 `p126` 的前三个字符(同一片里 `d126`/`e126`/`f126`/`r126`/`v126` 连排),不是签名材料路径 —— 短词命中必须回读,这条也在技能的反例清单里。<br>**未覆盖**:macOS 无包(本机六层不够,见三-A);鸿蒙 release 签名包**仍未装机跑过**,运行时证据全部来自同码 debug 包;Android 差分别名 `reverb-mapping.txt` 42,307,333 B / `reverb-store-mapping.txt` 42,233,179 B 同在 dist。**dist 全部不入库**,被覆盖的上一份分别在 `*/dist/_backup-1.0.4-preH155-20261007-0724/` 与 `harmony/dist/_backup-1.0.4-preFr-0735/`。<br>**✅ 2026-10-07 07:43 第七次出包(只重打鸿蒙,上游是「两端共享键按渲染值扫出的 6 条纯形态漂移」)**:把 H156 教训 ④ 当判据跑了一遍 —— 两端各 244 个共享键 × 五语种 = 1220 组,Android 侧先把反斜杠转义与 XML 实体还原再比,分三层:值全等 1031 / **同一句只差直弯撇号 6** / 措辞本就不同 183。**只改鸿蒙那一侧**(同一键总有一边是既有值,动另一边就等于只重打一个端 ⇒ Android 那两个包继续有效,不必为六个标点重出 65 MB 的发布包)。改后复跑同一个脚本:**纯形态漂移 0 条**。处理量 `reverb.app` 1,090,814 B → hap 解出 17 个文件 2,431,658 B(`resources.index` 84,888 B、`modules.abc` 806,360 B)。<br>**这一轮的验收写法是「新旧双向」**:六条各在 `resources.index` 里搜两种形态 —— 新 **1** 次、旧 **0** 次;后半截是负控制(只报"新的在",一份新旧都有的包也能过)。上一轮那两个新键一并回归:`日志发送失败`/`保存失败`/`日誌發送失敗`/`儲存失敗` 各 1 次,弯撇号那版 `Échec de l’enregistrement` **0**、直撇号版 **1**;版本 1000004 / 1.0.4、权限**集合相等**(三条)、`debugKey`/`signCert`/`storeFile`/`keyAlias` 各 0、目录 URL 逐次计 4/4/3。<br>**那 183 条措辞不同本轮未读**,理由与"下次怎么读"写进 H156 的补记(它是文案体检,不是发布判据;两端 UI 与渠道范围本就不同)。被覆盖的上一份留在 `harmony/dist/_backup-1.0.4-preFormSweep-0743/`。<br>**✅ 2026-10-07 08:20/08:21 第八次出包(只重打 Android 两渠道,上游是 H157 的 Android 那一侧)**:`git status --short` 为证,这一轮只碰 `android/` 与 `macos/` ⇒ **鸿蒙 07:43 那份仍是当前包**,不必为一条 Android/桌面的改动重打第三个端。<br>处理量:`reverb.apk` 64,954,732 B / 168 条目 / dex 6,392,564 B / `resources.arsc` 440,608 B;`reverb-store.apk` 3,526,803 B / 165 条目 / dex 6,377,744 B / arsc 436,388 B(两份都被 md5 与 07:29 那备份区分:体积相同、md5 不同)。<br>**判据逐条(两侧都跑)**:两渠道 `versionCode='5' versionName='1.0.4'` ✅;`lib/`+`whisper-model` default **2** / store **0** ✅;**`RECORD_AUDIO` default 1 / store 0** ✅(权限清单整份打印并数过:default 10 条 `uses-permission` / store 8 条,差的两条正是 `RECORD_AUDIO` + `MODIFY_AUDIO_SETTINGS`);目录接口 URL 两侧都非 0(按行计 1/3/3)✅;`apksigner` v2+v3 true、DN `CN=Yuyin Reverb`、`META-INF` 三件齐(v1 false 是 minSdk≥24 的既定口径)✅。`aapt2` / `apksigner` 均按 `sdk.dir` 绝对路径跑并看退出码(H156 的固定写法)。<br>**这一轮的"新码在包里"按三条串验**:`writeTextViaSaf` / `openOutputStream` / `目标不可写` 在两渠道各 1 次(中文走 `LC_ALL=C grep -a` 搜 dex 原始字节)。⚠️ 同一次 dex 反而**小了**(default 6,393,976 → 6,392,564 B)—— 三段重复写盘合成一个 helper;**但体积不当判据**(H154 定的那条),这条要写下来免得下一个人把"变小"读成"少打了东西"。<br>**一条流程上的自我纠正**(必须留在这行,因为它影响这一轮所有数字的可信度):第一次给两个渠道重打时**并发**跑了两个后台任务,两者写同一批 `/tmp/h157/*.log` 与 `android/dist/`,重复的那个已立刻杀掉。日志有可能交错 ⇒ **这一轮的结论一律按产物本身判**(`unzip -l`、按全路径 `aapt2 dump` + 退出码 + 整份权限清单、dex 按串),而不是按日志尾部那行 `exit=0`。教训与 H155「注入要清点目标是否已存在」同族:**并行跑的判据必须是彼此无关的产物,不能是共享的中间文件。**<br>**第八次当时「仍未跑」的那条已于同日 09:1x 跑掉**:Android 这三条导出的**失败分支**在 Pixel 3 的 debug 包上真造出来一次(`run-as` 冻住本进程 → 把 SAF 落点换成同名目录 → 唤醒 ⇒ `openOutputStream` 抛 `EISDIR` ⇒ 弹「备份失败」+ 日志带整段栈);另两条候选杠杆(chmod / unlink)**实测不造成失败**,原因与手法记在 H158。⚠️ **命中的是 throw 臂,`返回 null` 那条臂仍无证据** —— 在 user build 上没有可复现的杠杆,这条按一句留着而不是"两条都验过"。同一轮量出并修掉一条新缺陷:OPML 那行落盘成 `.opml.xml`(mime 让 MediaProvider 补了后缀),已改 `text/x-opml`。**这条改动晚于 08:20/08:21 那两份包 ⇒ 下面有第九次重打。** macOS 侧本轮只到 typecheck 差分(新脚本 `macos/tools/typecheck-diff.sh`:base 38 文件 / 309,051 B 与 mod 38 / 311,791 B 各中性化 9 类、各 **0 错误**,阳性对照在 `SettingsView.swift:459:48` 报出,撤净回 0)—— **一帧都没跑起来**,实跑仍排 #59。<br>**✅ 2026-10-07 09:14/09:15 第九次出包(只重打 Android 两渠道,上游是 H158 的 mime 改动)**:**串行跑的**(default → store 在同一条命令里先后跑,各自独立日志文件)—— 这是上一轮那条「并发跑两个后台任务、共享 `/tmp` 日志与 `dist/`」的自我纠正落成流程,不再有中间文件互踩。<br>处理量:`reverb.apk` 64,954,732 B / 168 条目 / **单个** `classes.dex` 6,392,560 B / `resources.arsc` 440,608 B;`reverb-store.apk` 3,526,803 B / 165 / 6,377,744 B / 436,388 B。<br>**"新码在包里"按串验,并配一条负控制**:两渠道 dex 里 `text/x-opml` 各 **1**、`application/xml` 各 **0**(后者不在就是打在旧码上);H157 那三条回归串 `writeTextViaSaf` / `openOutputStream` / `目标不可写` 各 1(中文走 `LC_ALL=C grep -a`)。<br>**其余判据逐条复跑**:两渠道 `versionCode='5' versionName='1.0.4'` ✅;`lib/`+`whisper-model` default **2** / store **0** ✅;**`RECORD_AUDIO` default 1 / store 0**,`MODIFY_AUDIO_SETTINGS` 同向 ✅(清单整份打印并数过:default 10 条 / store 8 条 `uses-permission`,与第八次同数);目录接口 URL 按行计两侧 1/3/3 ✅;`apksigner verify` 退出码 0、v2+v3 true、v1 false(minSdk≥24 既定口径)、DN `CN=Yuyin Reverb` ✅。<br>⚠️ **一条判据写法上的坑,数错了才发现**:`unzip -l` 的条目名整条丢给 `grep -c 'META-INF/'` 报的是 **71**,而第八次记的是 **3** —— 那 68 条差额是 Kotlin/AndroidX 自己带进 `META-INF/` 的文件(含 `services` 等子目录)。**签名三件必须按名锚着数** —— 只看 `META-INF` 一层下的 `MANIFEST.MF` / `REVERB.SF` / `REVERB.RSA`,两渠道各 **3** 条齐;否则这条判据会在某一次被读成"多了一堆签名文件"。与 H156 同族:**判据词的写法本身会漂,数出来的差异要先怀疑算法再怀疑产物。**<br>⚠️ **另一条"数字变了但语义没变"**:`resources.arsc` 大小与第八次逐字节同(440,608 / 436,388),而 **md5 变了**;`aapt2 dump resources` 两版**逐行全等**(6,211 / 6,188 行,`diff` 输出 0 行)⇒ 差的是容器写出的排布,不是资源语义。结论按 dump 判,不按 md5 判。<br>本次 dex 从 6,392,564 → 6,392,560 B(改的是一根字符串,短 4 字节,方向对得上)—— **仍然按串判,体积只作旁证**(H154 那条)。<br>**未覆盖**:鸿蒙 07:43 那份仍是当前包(本轮只碰 `android/` 与 `docs/`、`CHANGELOG.md`);同日 10:25 的 H159 **只碰 `macos/` 与文档** ⇒ 两端包都不必第十次重打 —— 判据是 `git show --name-only` 的顶层目录清单,不是"看着像没动"。这条也顺带说明"dist 必须晚于最后一个代码提交"该怎么读:**比的是同一端的源码**,不是整个 HEAD (macOS 在 10:25 之后确实比两端包新,而它本来就没有包)。macOS 无包;Android **release 签名包没有装机跑过** —— 这一轮的运行时证据全部来自同码 debug 包 `com.yuyin.reverb.android.debug`,因为正式包名里是真实用户数据(硬规矩 12);差分别名 `reverb-mapping.txt` / `reverb-store-mapping.txt` 同在 dist,`*/dist/` 全部不入库,被覆盖的上一份留在 `android/dist/_backup-1.0.4-preH158-0912/`。<br>**2026-10-08 又重打一次(Android 两渠道 10:04 / 10:05 = 第十次;鸿蒙 10:01)**,因为 H160(倍速 `1,×`、fr 词名、进度条 `accessibilityText`)与 H161(许可页/数据来源五语化 + store 覆盖空串、鸿蒙倍速按 locale)这两批改动**都不在 10-07 那三份里**。本轮新增的解包判据三条:① store 的 `whisper` 裸词 **arsc 0 / dex 0**,而 default 同一时点 **11 / 4** —— 这一对同时证明"覆盖生效"和"文案确实进了 default 的资源";② `resources.arsc` 里 fr 的 `reconnaissance vocale` 与 `Le flux RSS` 各 1(新串真的进包,不是只在源码里);③ 鸿蒙 `modules.abc` 里 `NumberFmt` 命中 1、`resources.index` 里五套新串各 1。**处理量**:default 168 条目 / `resources.arsc` 443,324 B、store 165 条目 / 438,480 B、鸿蒙 hap 17 条目 / `modules.abc` 808,444 B + `resources.index` 85,803 B;`aapt2` 两条 dump **退出码都是 0**(权限行数 default 12 / store 10,先数行数再谈那个 0)。**仍未做的一步:真机取串** —— 两台机器装的都是本轮之前的包。 **被覆盖的上一份(10-07 09:14 / 09:15 与 07:43 的鸿蒙三件)留在两端的 `dist/_backup-1.0.4-preLicenses-1000/`**。<br>⛔ **本行到第十次为止**:此后 11–14 次出包各在本节下方另起一段(第十二 / 十三 / 十四次在「2026-10-09 / 2026-10-10」那三段里)。**当前 dist 里的三份 = 第十三次(2026-10-10 09:26–09:29 三包)+ 第十四次(同日 09:37,只 store,上游 H169)**,逐条「命令 + 期望值 + 处理量」见下面「2026-10-10 第三批」那一段末尾的门 5。 |

> 1.0.3 的对外说明**不回改**(已发布的是既成事实);1.0.4 的 CHANGELOG 里那些「只过到编译、一次都没点过」的句子,
> 在第 2 道门跑完之前**不能删** —— 它们是给下一个接手的人看的验收状态,不是免责装饰。

**【2026-10-08 门 2 / 门 5 各补一段】**

- **门 2 · 本轮(2026-10-08)那批改动已双端真机复验完**,逐条结论与手法在 **H161 的补记**,择要:
  ① **许可页与数据来源五语化** —— 鸿蒙在 zh / fr / es 三种界面语言下各读一次层级表,三条新键全部是当地语言、
  **没有一条漏成键名**(`L.s` 失败回落的形状正是键名,所以"没看到键名"本身就是证据);
  Android 默认渠道 fr / es 读到 `whisper.cpp (reconnaissance vocale…)` / `(reconocimiento de voz…)`,中文渠道 8 行全在。
  ② **一条取证边界写死**:`src_publisher_rss` / `src_site_opml` 那两条在 **Android 任何渠道都上不了屏**
  (渲染它们的分支条件是 `BuildConfig.CATALOG == false`,而两个渠道的 CATALOG 都是 true)⇒
  **这两行的设备证据只能来自鸿蒙**,Android 侧证据只到资源层(五套各一份、与鸿蒙按渲染值逐字相同)。
  ③ **商店渠道两层都不提离线识别**已装机对上:store 那份切 fr / es 各读一次,依赖列表 **6 行**、
  whisper 那两行不在、也没留空行(默认渠道同一时刻 8 行);源码侧 `src/store/res` 五套覆盖**未覆盖计数 0**。
  ④ **倍速小数分隔符**:鸿蒙三处调用点(设置页默认倍速 / 倍速列表 / 播放页 chip 与弹层)在 fr、es 均读到
  `0,8× 1,25× 1,5× 1,75× 2×` 且**整数那格是 `1×`**,切回中文立即回到点 —— 顺带把「格式化实例按 tag 缓存会失效」
  这条从源码层抬到设备层。⑤ **fr/es 通读那三处修复**里,工具能读的两条已读(`1×` 无逗号尾巴、印记单位
  两端各为 `sceaux` / `sellos`),**第三条(读屏念进度条)两端仍只能实听**:本轮当场复现了为什么 ——
  同一屏里 `Slider` 节点 text 是 `87688.000000`、它两侧的两个 Text 是 `01:27` / `04:42`,而**整份 dump 137 个节点
  `description` 非空 0 个**(同批 text 非空 15 个,所以不是解析失败,是通道没有这个字段)。
  **门 2 剩下的仍然只有 H143/#92 那三条实听 + 这一寸。**
  设备末态:Android 默认 debug + 语言「跟随系统」;鸿蒙 `app_language` 空串、主题与语言回到原配置;
  两台机器的 release 签名包都没动过。⚠️ 一条过程如实记:取证中途曾临时往 `NumberFmt` 塞过一个探针,
  **它从未装进机器**(那一次 `assembleHap` 没产出新 hap,设备上一路都是 10:53 那份),源码当场回退、工作区干净。
- **门 5 · 「包必须晚于最后一个代码提交」这条判据要精确化**,本轮正好撞上一个需要解释的反例:
  `dist/` 三份的 mtime(鸿蒙 10:01 / Android 10:04、10:05)**早于**把这批改动落进 git 的那条提交(10:43),
  按字面读法要重打第十一次。实测两侧都不是问题:最后一次**源码**改动是 09:57:19 < 三份包,
  而包里读得出只有新码才有的东西 —— 默认渠道 `resources.arsc` 里 `lic_whisper` 五套齐全(含 fr 的
  `reconnaissance vocale`)而**它的 dex 里 `whisper.cpp` 是 0**(旧写法必然落在 dex),商店渠道**整个键不存在**。
  ⇒ **准确表述是"包必须晚于最后一次源码改动";提交时间只是它的一个代理信号,两边顺序反了时按串判、不按 `git log` 时间判。**
  据此本轮**没有重打**,并把门 5 整条解包判据复跑一遍(全绿):Android 两渠道 versionCode 5 / 1.0.4、
  `RECORD_AUDIO` 1 / 0、store 无 `lib/` 无识别模型、签名 v2+v3 且 DN `CN=Yuyin Reverb`;
  鸿蒙 1000004 / 1.0.4、`debug=false`、权限三条**集合相等**、`backup_config` includes 9 项含 `notes.json`、
  `debugKey` / `whisper` / `libreverb_asr` / `models/` 四个落点各 0,上一轮三条串证(`stopAndClearWorks` 1、
  `&nbsp;` 1、`pendingSeekExplicit` 1)各自仍在,失效的 `stopWork` 仍 0。
  **另记一条计数口径**:门 5 与 H161 原先写的 `whisper`「11 / 4」用同一条命令复现不出来
  (`LC_ALL=C grep -oa whisper` 按出现次数实测 arsc 12 / dex 1;那个 `4` 只在数 `WhisperEngine` 时出现)。
  定性结论两侧都更硬(商店渠道 arsc 与 dex 双侧 0),**从这条起判据一律写成「命令 + 期望值 + 处理量」**,
  只写数字会在下一次复跑时被读成回归。

**【2026-10-08 第二批:三格「追更」+「待播」段 + 下载闸门 —— 门 2 已于 2026-10-09 双端跑完,跑出两条真 bug】**

- **门 2 · 本批改动双端真机复验已于 2026-10-09 跑完**(两台机器装的都是与当前源码同码的 debug 产物)。逐条结果:
  ① **底部三格**的拇指命中 —— 鸿蒙实测等分 `[131,2497][449,2634]` / `[449…][767…]` / `[767…][1085…]`、
  Android(Pixel 3)分界 382 / 698,**三格各自点中且落到正确页面**;判据按 H165 那条纪律走:**每次点击前重新 dump 取矩形**。
  ② **追更页**的起播与长按「加入队列」都跑到(判据是应用自己的日志 `playQueue count=… tag='inbox'` /
  `enqueue id=…` 与落盘 `playback_state.json` 的 `upNext`,不靠界面看起来对)。
  ③ **音阁六个分段逐段点右端那颗动作** —— 订阅(排列切换)/ 收藏 / 下载 / 待播(清空)/ 历史(清空)/ 批注,
  六段各当场读出变化;「这一段没内容就不摆动作」也读到(清空之后那颗随之消失)。
  ④ **两处「清空」各自都先弹确认**,取消与确认两个分支都验:取消 ⇒ 队列 2 行 / 历史 1 条 / 队列页 1 行**都不动**,
  确认 ⇒ 清空并落到空态。**取证的坑记在 H167**:弹框打开时 `dumpLayout` 只含遮罩那一支的节点,
  所以"列表 0 条"必须同批断言分段 chips 仍在;同名串「清空」一屏出现两颗(条上 + 框里),按矩形 y 区分。
  ⑤ **下载闸门** —— 连着 Wi-Fi 点下载**放行并落盘**(两条各下完 33,678 KB / 108 MB),这就是用户报的那条 bug 的正解;
  根因、判据与代价见 **H166**。**⚠️ 这一条只验了放行侧**:「真蜂窝下确实被拦」在本机造不出(无 SIM),
  仍是未验项,已同步记在三-A。
  ⑥ **`selectedTab` 旧值恢复**这一条**本机不可强制取证** —— 三条办法(`am kill`、`kill`、`always_finish_activities=1`)
  实测都造不出进程死亡,所以只能给代码级结论:它走 `rememberSaveable` 的 instance state、**不落盘**,
  与"冷启动落在第 2 格"那条纸面担心不是同一条路径(冷启动读的是持久化的那一格)。如实记在 H167。
- **跑出来并已修的两条**:(a)**闸门误拦**(H166 —— 本端 `networkCap` 压根不上报 `NOT_METERED`,
  判据退回「只有蜂窝才拦」,并**第二次**把五语 Toast / 权限用途串 / 隐私页 / 站点 privacy.html 的句子改口,见 G5 补记);
  (b)**清空无二次确认 + 段序号是隐式契约**(H164/H165 —— 两端待播与队列页各补确认框、
  六段序号收成具名常量 `SEG_*`;H165 那条「动作应绑本段自己的数据」**仍未做**,已登记)。
- **门 5 · 本批已重打并复跑解包验收(2026-10-08 22:10–22:12;重打前的三份已备份到
  `android/dist/_backup-1.0.4-preIA-2210/` 与 `harmony/dist/_backup-1.0.4-preIA-2210/`)**。
  ⚠️ **下面这一整段数字描述的是 10-08 那一份包**,闸门文案在 10-09 又翻了一次 ⇒ **当前包在下面「2026-10-09 第十二次出包」那一段**。
  逐条按「命令 + 期望值 + 处理量」记,便于第三人复现:
  - **Android 两渠道**(`aapt dump badging` / `aapt2 dump permissions` / `apksigner verify --verbose`):
    versionCode 5 / versionName 1.0.4 × 两渠道;包名 `com.yuyin.reverb.android`;
    v2 + v3 均 true,v1 false;证书 DN `CN=Yuyin Reverb, OU=Reverb, O=Reverb, …`。
    **权限侧先打印清单再数**(H156:aapt2 不在 PATH,命令没跑与没命中长得一样):
    default 权限清单 **12 行**、`RECORD_AUDIO` **1**;store **10 行**、`RECORD_AUDIO` **0**;两次 `aapt2` 退出码都是 **0**。
    native/模型:`unzip -l … | grep -c ' lib/'` 与 `grep -c whisper-model` —— default **1 / 1**,store **0 / 0**。
    解包串(处理量:arsc 444,224 / 438,904 B;classes.dex 6,399,180 / 6,384,972 B;命令 `LC_ALL=C grep -oa <串> <文件> | wc -l`,
    **按出现次数**而不是行数):`itunes.apple.com` arsc **5** / dex **1**(两侧都非 0,目录接口在店里真的带);
    `whisper.cpp` default arsc **10** / store arsc **0**;`lic_whisper` default **2** / store **0**。
  - **本批新加的三条串证**(两侧都验,含"声明没有也要验"那一侧):
    `追更` 与 `待播` 在新包 default arsc **3 / 3**、store arsc **1 / 1**(非 0 ⇒ 三格与待播段真的进包),
    而**重打前那两份同一条命令读到 0 / 0** —— 负对照成立,这个非 0 才算数。
    `Updates` / `Up next` 两渠道均非 0。
  - **鸿蒙**(`unzip -p reverb.app '*.hap'` 再解 hap):versionCode **1000004** / versionName **1.0.4** / `debug` **false**;
    `requestPermissions` 恰三条**集合相等**(`INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`);
    `backup_config` includes **9 项**且含 `notes.json`;`debugKey` / `whisper` / `libreverb_asr` / `models/`
    在 `resources.index`(86,513 B)与 `ets/modules.abc`(819,980 B)两个落点各 **0**;
    新图标 `resources/base/media/ic_tab_feed.svg` 在包内。
  - **闸门改口的两侧(10-08 那一份的读数,口径已于 10-09 再翻一次)**:当时新句五语各 **1**
    (`当前网络按用量计费` / `目前網路按用量計費` / `This network is metered` / `Réseau facturé` /
    `Red con límite de datos`),旧句 `当前不是 Wi-Fi` 与 `目前不是 Wi-Fi` 各 0(旧包里 `当前不是 Wi-Fi` 是 1)。
    ⚠️ **10-09 装机跑出「计费」这一句也是假的**(本端连着 Wi-Fi 也不上报 `NOT_METERED`,见 H166),
    判据退回「只有蜂窝才拦」⇒ **上面这五句现在是应当为 0 的那一侧**,按蜂窝的新句才是应为 1 的一侧。
    ⇒ 这就是 G5 补记那条「判据每翻一次,句子要重跑一遍 grep」的实际后果:**上一轮的"新句"会变成这一轮的旧句**。
  - **新码在不在包里 = 按串判**(与上一轮同一条规律):`nearestSlot` / `FeedPage` / `slotCx`
    在新包 `modules.abc` 各 **2**,在重打前那份**全 0**。
  - 上一轮的三条串证仍在(`stopAndClearWorks` 1、`&nbsp;` 1、`pendingSeekExplicit` 1)。
  - **未覆盖范围**(照规矩明说):arsc/dex 里只扫了上面点名的串,不是全量词表;
    `resources.index` 的中文靠 `LC_ALL=C grep -a` 搜原始字节(`strings` 看不见);
    hap 内 18 个条目没有逐个解出;签名链只验到 scheme 与 DN,没在线校验证书有效期。
- **✅ 2026-10-09 23:38–23:43 第十二次出包(三包全重打,上游是闸门第二次改口 + 两端确认框 + `SEG_*` 常量)**:
  **串行跑的**(default → store → 鸿蒙 release 在同一条命令里先后跑,各自独立日志,见上面那条流程自我纠正),
  三段退出码 **0 / 0 / 0**;被覆盖的上一份(10-08 那三件)在 `android/dist/_backup-1.0.4-preGateWording-2337/`
  与 `harmony/dist/_backup-1.0.4-preGateWording-2337/`(dist 不入库)。**它同时就是下面所有数字的负对照包**。
  逐条按「命令 + 期望值 + 处理量」记:
  - **处理量**:`reverb.apk` 64,958,828 B / **168 条目** / `classes.dex` 6,404,192 B / `resources.arsc` 445,060 B;
    `reverb-store.apk` 3,534,995 B / **165** / 6,389,056 B / 439,740 B。
    鸿蒙 `reverb.app` 1,098,179 B → `entry-default.hap` 2,454,032 B / **解出 18 个文件**
    (`ets/modules.abc` 823,872 B、`resources.index` 87,015 B);负对照旧包 1,096,610 B / abc 819,980 B。
  - **版本与包名**:`aapt dump badging` 退出码 **0**,两渠道都 `versionCode='5' versionName='1.0.4'`、
    `package: name='com.yuyin.reverb.android'`;鸿蒙 `module.json` 1000004 / 1.0.4 / **`"debug":false`**,
    `pack.info` 的 `summary.app.version` 同值(两处一致)。
  - **权限(先整份打印并数行数,再谈那个 0 —— H156)**:default `aapt2 dump permissions` 退出码 **0**、
    清单 **12 行**(stderr 0 行)、`RECORD_AUDIO` **1** / `MODIFY_AUDIO_SETTINGS` **1**;
    store **0** / 清单 **10 行** / 两者各 **0**。
  - **native 与模型**:`unzip -l | grep -c ' lib/'` 与 `grep -c whisper-model` —— default **1 / 1**,store **0 / 0** ✅。
  - **目录接口 URL(两侧都非 0,"声明有"同样要验)**:命令 `LC_ALL=C grep -oa <串> <文件> | wc -l`(**按出现次数**);
    arsc `itunes.apple.com` / `fyyd` / `gpodder` = **5 / 10 / 10**(两渠道同数),dex = **4 / 5 / 4**(两渠道同数)。
    ⚠️ 这里与 10-08 记的"dex 1"不可互比:**那一个是按行数**,同一条 URL 在 dex 里同处一行 ⇒
    这正是 ROADMAP 上面那条「判据一律写成命令 + 期望值」的原因。
  - **签名**:`apksigner verify --verbose` 退出码 0,两渠道 **v2 true / v3 true / v1 false**(minSdk≥24 的既定口径)、
    v3.1 与 v4 false;`META-INF` 签名三件**按名锚着数**各 **3**(不写 `grep -c 'META-INF/'`,那会把库自己带进去的
    71 条一并数进来,见第九次出包那条);证书 DN `CN=Yuyin Reverb, OU=Reverb, O=Reverb, L=Hangzhou, ST=Zhejiang, C=CN`。
  - **⭐ 本轮的核心判据 = 闸门文案第二次改口的两侧**(`resources.index`,新包 vs `_backup-…-preGateWording-2337` 那份):
    | 侧 | 串 | 新包 | 旧包 |
    |---|---|---|---|
    | 应为 1(按蜂窝说话) | `当前是蜂窝网络` | **1** | 0 |
    | | `目前為行動網路` | **1** | 0 |
    | | `on a cellular network` | **2**(Toast + 权限用途各一) | 0 |
    | | `données mobiles` / `datos móviles` | **3 / 3** | 1 / 1 |
    | 应为 0(上一轮的"新句") | `按用量计费` / `按用量計費` | **0 / 0** | 1 / 1 |
    | | `is metered` / `facturé` / `límite de datos` | **0 / 0 / 0** | 1 / 2 / 1 |
    | 回归(更早那句) | `当前不是 Wi-Fi` / `目前不是 Wi-Fi` | **0 / 0** | 0 / 0 |
    ⚠️ **两条如实标注**:① fr / es 那两条旧包里就是 1 —— 设置里「蜂窝下载」副标题同一片区域也在说 `données móviles`,
    **所以它们单独不能当判据**,判据落在上表前三行(新 1 / 旧 0)与"计费侧归零"那两行;
    ② `facturé` 旧包 2 而不是 1(旧值两处用到该词),期望写的是 **0**,不是"变小"。
  - **本轮最硬的"新码在包里"证据是一条日志串,不是文案串**:`modules.abc` 里 **`判定=蜂窝` 新 1 / 旧 0**,
    而 **`判定=计费` 新 0 / 旧 1** —— 这一对同时证明改的是**拦截那一支的代码**,而不只是注释与文案。
    同一行的 `闸门拦下` 与 `bearer=` 两侧各 1(回归,说明日志本身没被删)。
    Android 两渠道 dex 里 `blocked by cellular` 各 **1**、`isActiveNetworkMetered` 各 **1**(本端实现本轮未动 ⇒ 这是回归检查)。
  - **`SEG_*` 段序号常量在包里读不到(abc 命中 0)**,这是预期的:标识符不落串,属 H154 那类"改表达式而无新串"的改动,
    **所以它不进判据**,别把那个 0 读成"没打进去"。
  - **三格与待播的串证(非 0 即进包)**:`追更` 鸿蒙 index **4** / default arsc **3** / store arsc **1**;
    `待播` **8 / 5 / 3**;`Updates` **2 / 2 / 1**;`Up next` **2 / 1 / 1**。
    `nearestSlot` / `FeedPage` / `slotCx` 在 abc = **2 / 6 / 2**(三格命中判定与追更页真的在)。
  - **新键 `confirm_clear_queue` 五语两侧都验**:鸿蒙 `resources.index` 五个取值各 **1**;
    Android 两渠道 `resources.arsc` 各 **5**(每渠道五语齐);**旧包里同一条命令读到 0** ⇒ 负对照成立。
  - **应为 0 的落点复跑**:鸿蒙 `debugKey` / `whisper` / `libreverb_asr` / `models/` 在 abc 与 index **两个落点各 0**;
    `signCert` / `storeFile` / `keyAlias` 各 0;`libs/` 只有 `libreverb_pcm.so` 57,888 B + `libc++_shared.so` 1,262,504 B
    (**无任何识别模型**);store 的 `whisper.cpp` arsc **0** / dex **0**、`lic_whisper` **0**,default 对应 **10 / 2**。
  - **鸿蒙权限与备份白名单**:`requestPermissions` **集合相等**(恰 `INTERNET` / `GET_NETWORK_INFO` /
    `KEEP_BACKGROUND_RUNNING`,缺 0 多 0);`backup_config.json` includes **9 项**且含 `notes.json`;
    新图标 `resources/base/media/ic_tab_feed.svg` 在包内(hap 共 18 个文件)。
  - **一条会漂的记号再记一次**:release 构建那三条 `The 'fill' API is supported since SDK 26.0.0` 的位置
    又因加注释从 `SettingsPage.ets:347/390/766` 变成 **349 / 392 / 775** —— 同三处、条数不变。
  - **未覆盖范围**(照规矩明说):macOS 无包(本机六层不够,见三-A);**release 签名包没有装机跑过**,
    运行时证据全部来自同码 debug 包(硬规矩 12);arsc / dex / abc 里只扫了上面点名的串,不是全量词表;
    **真蜂窝下的拦截分支无证据**(该机无 SIM);`hap` 内 18 个条目没有逐个解出内容比对;证书有效期未在线校验
    (**2026-10-10 已补:有效期从包内读到,在线状态仍未查 —— 见下面「提审前的独立复跑」**)。
- **站点这一条已闭环(2026-10-09 23:48 部署)**:`site/reverb/privacy.html` 那句在本轮被改了两次
  (先「是否按用量计费」,装机证明计费信号取不到之后又改成「读取当前**网络类型**…(Android 侧还据此判断是否计费)」)
  ⇒ **第一次于当天 08:14 上线,第二次于 23:48 上线**。方向判定按流程第 0 步跑:先 `curl` 取线上哈希
  (`de72936195e2cb71…` / 17,342 B)与仓库比,再读 diff 确认**线上那份是上一版口径、仓库这份才对**,
  所以方向是 仓库 → 线上(不是倒灌)。部署 = 拷贝目录旧那份先 `cp -p` 到
  `/Users/liang/Documents/web-deploy-backups/privacy.html.20261009-234824.pre-deploy` → `--dry-run` → 只传那一个文件。
  **验收 = 四方 SHA-256 一致**(`182f0db066b6a088…`,仓库 = 服务器 = `cxyxl.cn` = `www.cxyxl.cn`,17,398 B,两处 HTTP 200),
  加内容判据(按出现次数):`网络类型` **2**、`Android 侧还据此判断该网络是否按用量计费` **1**、
  上一版那句 `是否按用量计费，以支持` 与 `限量热点也算计费网络` **各 0** —— 删掉的那一侧同样验了。
  ⚠️ **2026-10-24 换机补记(这一条与下面「三、部署」两处同批适用)**:本节里所有
  `/Users/liang/Documents/web/` 与 `web-deploy-backups/` 都是**旧机落点**,新机不存在这些目录 ——
  它们是**历史记录**,不是待执行的现役命令。**下一次部署前先重新确认两件事**:
  部署目录在新机的实际路径、以及 `rsync`/`ssh` 那把凭据是否随 `~/.ssh/` 一起带过来了
  (10-24 只核过 `github_key` 在、`git ls-remote` 通,**部署凭据未在新机验证**)。
  ⚠️ **同日下午这条要加一个限定**:装完 Xcode 之后 `/usr/bin/git` 被许可提示挡住,那句"通"现在是
  **「用 `/Library/Developer/CommandLineTools/usr/bin/git` 才通」**(私钥没问题,被挡的是 git 这个入口);
  顺带本节所有 `rsync` / `ssh` / `python3` 形态的命令同样要等许可同意才谈得上跑。逐层背景见 H208(修法 3-①、教训 10)。
- **【2026-10-10 第三批:「追更」去掉截断 = 全部订阅频道的全部单集 —— 代码 + 文案 + 双端构建 + 门 2 双端真机 + 门 5 解包验收(第十三 / 第十四次出包)全部已跑】**
  来自用户提的意见:「这一页目前只是新关注的或最近更新的,并不是所有已关注频道的节目……
  **所有订阅的节目都能在这个页面管理,全部能往下翻**」。先按指令核过 **ROADMAP / 三-A / D 节:这条从未规划过**,
  不是 2.0 项,所以按"本轮执行"处理,不是"先记录"。
  - **成本判断的三个实测数字(2026-10-09 用当前 20 个订阅的 feed 量的)**:合计 **7,464 集 / ≈48.6 MB XML**,
    单源中位数 ~200,最大 **2,828**(All Ears English)与 **1,053**(声动早咖啡)⇒ "有没有上千集的"答案是**有**。
    **而网络与解析成本一字未变** —— `repo.feed()` 一直是整份下载 + 整份解析 RSS,旧的"每源 12 集"只限制
    解析完留下多少。真正新增的只有三项,各自处理了:
    ① **排序里的重复解析** —— 比较器里调 `parsePubMillis` 在全量下是"十万次比较 × 每次 new `SimpleDateFormat`",
    改成**每集解析一次 + 比较器只查 `id → 毫秒` 键表**(两端同构,硬规矩 6 的「调用次数 × 每次成本」);
    ② **落盘体量** —— 改成**内存全量 / 落盘 300 条**(`persistMax` / `PERSIST_MAX`),
    因为两端 `load()` 都在主线程同步读这一份 JSON。⚠️ **这里原先写的"单集约 7 KB ⇒ 全量落盘几十 MB ⇒ 300 条 ≈ 2 MB"
    是拿 macOS 旧包那份 747 KB / 100 条推的,装机把它否掉了**:真机 `inbox.json` 逐条量出来
    单条 min 628 / 中位 811 / max 1,554 B(鸿蒙 300 条那份 **333,160 B**)、
    min 678 / 中位 1,354 / max **9,143 B**(Android 300 条那份 **741,253 B**;另一档 160 条那份中位 3,611 B)
    ⇒ 300 条实测 **0.33–0.74 MB**,按中位外推到七千集才是 **6–27 MB** 这一档(H65 的形状仍在,只是倍数没写那么大);
    而**冷启动实测没变慢**(Android `am start -W` 160 条 2,564 / 300 条 2,291 / 回到 160 条 2,283 ms;
    鸿蒙 `[Inbox] 加载 300 条` 落在启动后 16 ms 内)⇒ "首帧若变慢先降到 100"降级为观察项。
    ③ **渲染规模** —— **不需要新工具**:两端列表都只求值可见行(Android `LazyColumn`;鸿蒙
    `List` + `ForEach` 有 H137 的真机否证 —— 1,400 句稿的逐字稿页 `uitest dumpLayout` 只数到 **15 个稿行节点**),
    所以这一端**没有**引入 0 先例的 `LazyForEach`,依据写在 `FeedPage.ets` 注释里。
  - **顺带确认"不会被撑爆"的两处**:`PlaybackStateStore` 两端都是「以当前集为中心 `CONTEXT_HALF=40` 窗口 +
    `UP_NEXT_CAP=300`」⇒ 传全量列表当队列不写全量;历史表两端 `max=100` ⇒ 行内 `isPlayed` 判断是 O(≤100),可接受。
  - **发现页首屏那一节收成 20 条**(`HOME_LATEST_MAX`),读的还是同一个 store。理由不是性能而是可达性:
    全量会把那一节下面的「导入更多」行顶到几千行以外。⚠️ **这一节在 `!CATALOG` 分支里而两端当前渠道 CATALOG 恒 `true`**
    (鸿蒙 `Features.ets:19`,Android `build.gradle:69/88`)⇒ **今天的包里它不渲染**,所以"用户可见"这句要收窄成
    "**降级渠道**才可见的变化";它已写进 CHANGELOG 与 `InboxScreen.kt` / `FeedScreen` 的两处「不是同一份列表」说明。
  - **鸿蒙的形状约束**:首屏那一截写成方法 `homeEpisodes()` 而不是局部变量 —— `@Builder` / `build()` 体内
    不能声明局部变量(H137 实测 `10905209`)。
  - **文案 30 条值已改口并逐条回读**:关于页 `about_p_features` 的追更那条 + 两个空态串
    (Android `inbox_empty_no_subs` / `inbox_empty_no_updates`,鸿蒙 `empty_inbox_nosubs` / `empty_inbox`)× 五语 × 两端。
    **旧措辞在 `android/app/src/main/res` 与 `harmony/entry/src/main/resources` 两个目录复扫 0 命中**
    (处理量:逐文件 grep,非 `strings`)。鸿蒙 `base` / `zh_TW` 是**半角逗号**,批量替换第一次就因此漏了 4 条。
    ⚠️ **但这一轮当时漏了第三个目录:`android/app/src/store/res`。** 上面那两条扫描路径只覆盖主 flavor,
    而商店渠道的关于页是**另一份物理文件**(source set 覆盖),于是 store 那份五语到解包验收才被抓出来仍是旧形状
    —— **见 H169**,已于同日第十四次出包修掉(下面门 5 末段)。
  - **双端构建已过**:Android `./gradlew :app:compileDefaultReleaseKotlin :app:compileStoreReleaseKotlin -q` **exit 0**;
    鸿蒙 `assembleHap --mode module -p product=default -p buildMode=debug` **BUILD SUCCESSFUL in 22 s**。
  - **门 2 · 装机判据(✅ 2026-10-10 双端真机跑过,装机是用户批准的两台都装)**
    判据按「命令 + 期望值 + 读数」逐条落:
    - 鸿蒙 `hdc shell hilog | grep '刷新完成'`(**流式**,一次性 dump 里 8,253 行只捞到 1 条 `Reverb`)
      ⇒ 期望 `得到 N 条` 是订阅集数之和而不是 100 / 12 ⇒ **读数 `源=1 得到 390 条 落盘 300 条 末次合并=0ms 总=657ms`**;
      同一 feed `curl` = 1,040,671 B / **390 个 `<item>`** ⇒ 390 就是全量(旧口径只会有 12)。
    - Android `adb logcat | grep 'Reverb/InboxStore'`(tag 是 `Reverb/<模块>`,写 `-s Reverb` 会 0 命中)
      ⇒ **同机差分**:装本轮包**之前**那份包在同一台、同一批订阅上跑到 `episodes=24`(旧口径 12×2),
      装完跑到 `episodes=160 persisted=160 parse=93ms sort=1ms`,而 `curl` 两源 = **73 + 87 = 160**;
      再挂第三个源(390 集)成 3 订阅 ⇒ `episodes=550 persisted=300 parse=261ms sort=3ms`
      ⇒ **内存侧 = 三源之和、落盘侧 = 封顶 300,两侧同时成立**。
      键表形状也对上了:`sort` 1→3 ms 几乎不随 N 涨,`parse` 93→261 ms 随 N 线性。
      (⚠️ 如实:第一次改夹具那一轮日志读到 `subs=2`,重做一遍才是 `subs=3`,没复现第二次,不登记成 bug 但不算已解释。)
    - **追更页能翻到底** ✅:Android 160 条那一栏 swipe 29 次到底 = `自我进化论｜No.1 …` `Thu, 30 Jan 2020`;
      550 条那一栏到底 = `女孩子的潜台词到底是什么` `Tue, 18 Dec 2018`(三源里最早的一集);
      鸿蒙 390 条那一栏到底同一集(`uitest dumpLayout` 末屏 `y=2117 … / Tue, 18 Dec 2018`)。
    - **冷启动秒开** ✅:读数见上一条 ② 的 `am start -W` 三份 + 鸿蒙 `[Inbox] 加载 300 条`(启动后 16 ms)。
    - ❌ **发现页首屏那一节恰好 20 条 —— 装机取不到,原因不是漏改而是这一格在当前渠道不渲染**:
      那一节在 `!Features.CATALOG` / `!BuildConfig.CATALOG` 分支里,而两端今天所有渠道 CATALOG 恒 `true`
      (鸿蒙 `Features.ets:19`,Android `build.gradle:69/88`)⇒ **20 条这一刀只有降级渠道用得到,
      只能靠代码与编译,判据本身已按 G5 同步改掉**(本节末第③条同此)。
    - ⚠️ 一条弱证据留着别当判据:Android `dumpsys gfxinfo` 在追更页 swipe 全程 **1,128 帧 / Janky 7.36% /
      95th 36 ms**,但取证窗口混着 `uiautomator dump` 自身的停顿 ⇒ 只能说没出现新的长卡顿。
    - **夹具已还原**:第三个订阅是沙箱写 `subscriptions.json` 造的(输入法把 URL 转成拼音,搜索框走不通),
      测完写回原文件并**按 md5 证明与动手前逐字节一致**(1,782 B / 2 条),再冷启读到 `subs=2 / episodes=160`。
  - **门 5 · ✅ 第十三次重打(2026-10-10 09:25–09:29,三包全重打)+ 整套解包验收复跑(全绿)**,
    **紧接着 ✅ 第十四次出包(同日 09:37,只重打 store 一个包)—— 上游是这次验收抓出来的 H169**。
    三段串行构建退出码 **0 / 0 / 0**(default → store → 鸿蒙 release,各自独立日志);
    被覆盖的上一份(10-09 23:38 那三件)在 `android/dist/_backup-1.0.4-preInboxFull-0925/` 与
    `harmony/dist/_backup-1.0.4-preInboxFull-0925/`(dist 不入库)。**它同时就是下面所有数字的负对照包。**
    ⚠️ 第十四次之前 store 又落了一次备份:`android/dist/_backup-1.0.4-preStoreAbout-1010/`。
    ⚠️ **这一段的时间戳本轮改过一次,改法是量而不是回忆**:先前写的是「第十四次 = 10:36」,
    `ls -lT dist/reverb-store.apk` 实测 **09:37:52**(备份目录建于 09:36:58,里面那份是 09:29:13 的第十三次 store)。
    ⇒ 凡写「第 N 次出包在 HH:MM」,HH:MM 必须从 `ls -lT` 抄,不要按当时的印象补 —— 这条数字本身不当判据
    (判据是 arsc 与串),但**它会影响下一个人怎么读时间线**(包比码旧还是码比包旧,靠的就是这一列)。
    **逐条按「命令 + 期望值 + 处理量」记;命令一律 `LC_ALL=C grep -oa <串> <文件> | wc -l`(按出现次数,中文搜原始字节)。**

    ### 第十三次(三包):处理量
    - `reverb.apk` **64,958,828 B / 168 条目** / `classes.dex` 6,405,060 B / `resources.arsc` 445,256 B
      (负对照旧包同字节数 64,958,828 B,md5 `cd3af9f2…` vs 旧 `cca980d3…` ⇒ **字节数相同而内容不同,判"是不是新包"只看 md5**)
    - `reverb-store.apk` **3,534,995 B / 165** / dex 6,390,276 B / arsc 439,804 B(旧包同样 3,534,995 B)
    - 鸿蒙 `reverb.app` **1,098,727 B**(md5 `ac8025e4…` / 旧 `6265d40a…`)→ `entry-default.hap` **2,454,922 B / 解出 18 个文件**
      (`ets/modules.abc` 824,612 B、`resources.index` 87,165 B;负对照旧包 1,098,179 B / abc 823,872 B / index 87,015 B)
    - **版本与包名**:`aapt dump badging` 退出码 **0**(stderr 0 行),两渠道都 `versionCode='5' versionName='1.0.4'`、
      `package: name='com.yuyin.reverb.android'`;鸿蒙 `module.json` 的 `app.version` = **1000004 / 1.0.4 / `"debug":false`**,
      `pack.info` 的 `summary.app.version` = `{code:1000004,name:"1.0.4"}`(两处一致)。

    ### 权限 / 产物 / 签名(两渠道 + 鸿蒙)
    - **权限(先整份打印并数行数,再谈那个 0 —— H156)**:default `aapt2 dump permissions` 退出码 **0**、清单 **12 行**、
      `RECORD_AUDIO` **1**;store **0** / 清单 **10 行** / `RECORD_AUDIO` **0**,且**新旧两份清单逐字节 diff 相同**;
      鸿蒙 `module.json` 的 `requestPermissions` **3 项**且与旧包**集合相等**
      (恰 `INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`,缺 0 多 0)。
    - ⚠️ **一条"看着像泄漏其实不是"的分类(第十四次复跑时读出来的)**:store 的 `classes.dex` 里 `RECORD_AUDIO` 命中 **1**(旧包同样 1),
      上下文是 `android.permission.READ_MEDIA_VIDEO\0android.permission.RECORD_AUDIO\0…` 一串**权限名常量表**,
      来自 main 源码集、被 R8 保留的字符串常量。**manifest 里没有 ⇒ 装机不会申请**;判据按"权限清单 = 0"走,别把 dex 这一处读成渠道隔离失败。
    - **native 与模型**:`unzip -l | grep -icE 'lib/\|whisper-model'` —— default **2**(`lib/arm64-v8a/libreverb_asr.so` 1,679,264 B +
      `assets/whisper-model.bin` 59,707,625 B),store **0** ✅;
      鸿蒙 `libs/` 只有 `libreverb_pcm.so` 57,888 B + `libc++_shared.so` 1,262,504 B(**无任何识别模型**)。
    - **目录接口 URL("声明有"同样要验,非 0 即进包)**:default 与 store **同数** ——
      arsc `itunes.apple.com` / `fyyd` / `gpodder` = **5 / 10 / 10**,dex = **4 / 5 / 4**。
    - **签名**:`apksigner verify --verbose` 退出码 **0**,两渠道 **v2 true / v3 true / v1 false**(v3.1 与 v4 false,minSdk≥24 的既定口径);
      `META-INF` 签名三件**按名锚着数**各 **3**(`MANIFEST.MF` / `REVERB.SF` / `REVERB.RSA`;不写 `grep -c 'META-INF/'`,那会把库自带的 71 条一起数进来);
      证书 DN `CN=Yuyin Reverb, OU=Reverb, O=Reverb, L=Hangzhou, ST=Zhejiang, C=CN`。

    ### ⭐ 本轮核心判据 = 两处文案改口的两侧 + 一条新日志串
    **负对照包 = `_backup-1.0.4-preInboxFull-0925`(= 第十二次那份)。**
    〔⚠️ 该目录 10-18 已随 dist 清理删除 —— 下面这张 new/old 表是当时跑出来的结论,**现在复跑不了**,见本节开头注记与 H204〕
    - **Android `resources.arsc`(default)**:

      | 侧 | 串 | new | old |
      |---|---|---|---|
      | 应为 1 | `播过的单集全在这一栏` | **1** | 0 |
      | | `every episode from the shows you follow` | **1** | 0 |
      | | `这些频道还没有可播的单集`(空态二) | **1** | 0 |
      | 应为 0 | `暂无最新内容`(空态二旧句) | **0** | 1 |
      | | `新一期就会汇到这里`(空态一旧句) | **0** | 1 |
      | 回归(上一轮已改) | `待播、历史、批注六栏管理` | **1** | 1 |
      ⚠️ `订阅、最新、收藏、下载` 这一条在**两份 default 包里都是 0** —— 主 flavor 的旧形状早在 10-08 那轮(第十二次)就改掉了,
      **它只有 store 那份还留着 ⇒ 这个 0/0 正是 H169 的入口**(见下面第十四次那一段)。
    - **Android `classes.dex`(default)——本轮最硬的"新码在包里"证据**:
      **`persisted=` 新 1 / 旧 0**、**`parse=` 新 1 / 旧 0**、**`sort=` 新 1 / 旧 0**
      ⇒ 这三条是「内存全量 + 落盘有界」那行新日志的字段,**只有真改了代码才会出现**;
      同处 `refresh done` / `blocked by cellular` / `isActiveNetworkMetered` 两侧各 **1**(回归,说明日志与闸门都没被删)。
    - **鸿蒙 `resources.index`**:关于页追更那条**五语各 new=1 / old=0**
      (`播过的单集全在这一栏` / `播過的單集全在這一欄` / `every episode from the shows you follow` /
      `tous les épisodes de vos émissions suivies` / `todos los episodios de tus programas seguidos`),
      空态一的新句同样**五语各 1 / 旧 0**(`这里汇总它们播过的全部单集` 等五条;
      旧的 en `Subscribe to shows to see their latest` 侧 **new 0 / old 1**);
      旧句 `订阅频道的新单集` **new 0 / old 1** ⇒ 两侧都验。
    - **鸿蒙 `modules.abc`**:**`末次合并` 新 1 / 旧 0**(本轮新日志那一行的字段,同 Android 的 `parse=` 一个地位);
      `落盘` **3 / 2**(新增一处 = 刷新完成那行,旧的两处是落盘相关的其它日志,不是"变少");
      `得到` / `刷新完成` / `闸门拦下` / `判定=蜂窝` / `bearer=` **各 1 / 1**(回归)。
    - **三格与待播(非 0 即进包,本轮未动 ⇒ 回归检查)**:`追更` abc **2** / index **4**;`待播` index **8**;
      `Updates` abc **4** / index **2**;`Up next` index **2**;
      `nearestSlot` / `FeedPage` / `slotCx` 在 abc = **2 / 6 / 2**;新图标 `resources/base/media/ic_tab_feed.svg` 在包内(hap 共 18 个文件)。
    - **`confirm_clear_queue` 五语取值两侧都验(它是第十二次那轮引入的,这一轮只算回归)**:
      鸿蒙 index 五个取值各 **1**;Android **default arsc 各 1 / store arsc 各 1**;**负对照包同一条命令也是 1**
      ⇒ **如实写成回归,不写成本轮判据**(本轮那份负对照已经含有确认框,所以"旧包 0"这一侧在本轮不成立)。
    - **应为 0 的落点复跑**:鸿蒙 `debugKey` / `whisper` / `libreverb_asr` / `models/` 在 **abc 与 index 两个落点各 0**;
      `signCert` / `storeFile` / `keyAlias` 各 **0**;store 的 `whisper.cpp` arsc **0** / dex **0**、`lic_whisper` arsc **0**
      (default 对应 **arsc 10 / 2**),store 的 `classes.dex` 里 `whisper-model` **0**(default **1**)。

    ### ✅ 第十四次:只重打 store 一个包(H169 —— store 关于页五语漏改,不是代码改动)
    - **为什么可以只打一个包**:本轮五个文件全在 `android/app/src/store/` 下,不进 default flavor 的编译树。
      判据不是"我说它不影响",而是 `find android/app/src harmony/entry/src -type f \( -name '*.kt' -o -name '*.xml' -o -name '*.ets' -o -name '*.json*' \) -newer android/dist/reverb.apk`
      列出的**恰好只有这 5 个文件**。
    - **新包与旧包字节数相同(3,534,995 B)而 md5 不同**(`6de60003…` vs `631e8e0f…`);
      真凭据在里面那一层:`resources.arsc` **439,804 → 440,704 B(+900 B)**,与"五份文案各加一栏"的方向一致。
    - **成对判据(处理量:新 arsc 440,704 B / 旧 439,804 B;包内条目 165)**:
      **15 条新串全部 new=1 / old=0** —— 三处各五语:
      ① 「追更」栏 `播过的单集全在这一栏` / `播過的單集全在這一欄` / `every episode from the shows you follow` /
      `tous les épisodes de vos émissions suivies` / `todos los episodios de tus programas seguidos`;
      ② 六栏句 `订阅、收藏、下载、待播、历史、批注六栏管理` / `訂閱、收藏、下載、待播、歷史、批註六欄管理` /
      `six shelves — subscriptions, up next` / `abonnements, à suivre, favoris, téléchargements` /
      `suscripciones, a continuación, favoritos`;
      ③ 「播放模式」句 `播放模式（顺序 / 单曲循环 / 随机）` / `播放模式（順序 / 單曲循環 / 隨機）` /
      `play modes (sequential` / `modes de lecture (séquentiel` / `modos de reproducción (secuencial`。
      **7 条旧串全部 new=0 / old=1** —— `订阅、最新` / `訂閱、最新` / `subscriptions, latest` / `abonnements, nouveautés` /
      `suscripciones, novedades` / `分栏管理` / `分欄管理` ⇒ **两侧都验,负对照成立**。
      ⚠️ **判据词的写法本轮纠过一次(复跑时才发现)**:上面②最初记的是**半句** `six shelves` / `à suivre` / `a continuación`,
      复跑时 `a continuación` 报 **new=2 / old=1** —— 回读 `cat -v` 出的上下文是既有那一条
      **`Reproducir a continuación`**(别的键),即**短串被前缀吃掉**。换成整句锚定的②之后 15/15 全对。
      与 H155 的 `p12`、H156 的行/次口径同族:**命中数要先怀疑判据词的写法,再怀疑产物。**
    - **其余 store 判据同轮复跑**:目录接口 URL **5 / 10 / 10**(arsc)、**4 / 5 / 4**(dex);`lib/`+`whisper-model` **0**;
      `whisper.cpp` **0** / `lic_whisper` **0**;权限清单 `aapt2` 退出码 **0 / 10 行 / stderr 0 行**且与旧包**逐字节相同**;
      `apksigner verify` 退出码 **0**、v2/v3 true;`META-INF` 三件 **3**;
      成本与闸门日志串 **new=old 各 1**(`persisted=` `parse=` `sort=` `refresh done` `blocked by cellular` `isActiveNetworkMetered`)
      ⇒ **本轮只动文案,代码没变的结论有独立证据**。
    - ⚠️ **这一份没有装机读过**:两渠道**同包名**,装 store 变体会覆盖用户机上那份 default debug(硬规矩 12);
      「哪一份 flavor 的覆盖生效」由 arsc 直接证明(新串在 store 包里、旧串不在),比截图更贴这一问;
      **store 关于页五语的渲染折行与排版仍是未验路径**。

    ### ✅ 提审前的独立复跑(2026-10-10,只复验、**不重打包**)
    - **为什么不重打**:两条 `find` 各自跑过 ——
      `-newer android/dist/reverb.apk` 只列出 `android/app/src/store/res/` 下那 5 个文件(第十四次已把它们打进新 store 包),
      `-newer harmony/dist/reverb.app` 对鸿蒙源码**为空**,`-newer android/dist/reverb-store.apk`(最晚那份)**整体为空**。
      ⇒ 判据仍然是「包必须晚于最后一次**源码**改动」,不是「晚于提交」。
    - **这一轮不复用上一次的记录,每条命令自己跑一遍**(处理量:default dex 6,405,060 B / arsc 445,256 B;
      store dex 6,390,276 B / arsc 440,704 B;鸿蒙 abc 824,612 B / index 87,165 B;hap 18 个条目 / 2,454,922 B)。
      结果与上面两段记录的数字**逐条相同**:default dex 三条 `persisted=` `parse=` `sort=` **1 / 0**;
      store arsc 15 条新串 **1 / 0**、7 条旧串 **0 / 1**;鸿蒙 abc `末次合并` **1 / 0**、`判定=蜂窝` 1 / 1、`判定=计费` 0 / 0;
      鸿蒙 index 关于页五语 **1 / 0**、旧句 **0 / 1**;清空确认五语取值各 **1 / 1**(回归)。
      期望 0 的落点同样自己数过:鸿蒙 `debugKey` / `whisper` / `libreverb_asr` / `models/` / `signCert` / `storeFile` /
      `keyAlias` / `material/` 在 abc 与 index **各 0**;store 的 `whisper` 在 arsc 与 dex **各 0**(区分大小写)。
    - **补上三项一直在"未覆盖"里的取证**:
      ① **签名连续性**:`keytool -printcert -jarfile` 读到两个 1.0.4 渠道与 **1.0.2 归档那两个包同一串
      SHA-256**(`9C:BC:97:E4:…:E4:4E`)⇒ 老用户是覆盖升级,不是换签名;证书 Owner `CN=Yuyin Reverb, OU=Reverb, O=Reverb, L=Hangzhou, ST=Zhejiang, C=CN`,
      scheme **v2 true / v3 true / v1 false**(v3.1、v4、SourceStamp 全 false),`apksigner verify` 退出码 0。
      ② **证书有效期从包里读出来**:2026-09-05 → 2054-01-21(SHA384withRSA)⇒ **"未在线校验"现在只指在线的
      CRL / 平台侧状态没查**,不再是"连有效期都不知道"。
      ③ **鸿蒙 release 侧的三个标记**:`module.json` 的 `app` = `versionCode 1000004` / `versionName 1.0.4` /
      **`debug=false`、`buildMode=release`、`apiReleaseType=Release`**,权限**集合相等**(三条,缺 0 多 0)、
      `backgroundModes=['audioPlayback']`、`backup_config.json` includes 9 项含 `notes.json`。
    - ⚠️ **两条自己踩到的口径纠正**:`aapt dump badging` 接 `| grep` 之后 `$?` 是 **grep 的退出码**,
      所以"退出码 0"必须**去掉管道单独取一次**(本轮就是这么补验的);
      `grep -oa whisper` **加 `-i` 会把 default 从 12 / 1 变成 16 / 6**(多出来的是 R8 保留的 `WhisperEngine` 类名),
      渠道差异那句的命令**必须写死成区分大小写**。两条与 H155 / H156 同族。
    - **仍未覆盖**:release 包没装机跑过;真蜂窝拦截无证据(该机无 SIM);hap 18 条目未逐个解出比对;
      store 关于页五语未装机通读(#149);证书**在线**状态未校验。

    ### 未覆盖范围(照规矩明说)
    - macOS 无包(本机六层不够,见三-A);**release 签名包没有装机跑过**,运行时证据全部来自同码 debug 包(硬规矩 12)。
    - arsc / dex / abc / index 里**只扫了上面点名的串,不是全量词表**;鸿蒙 hap 的 18 个条目没有逐个解出内容比对。
    - **真蜂窝下的拦截分支无证据**(该机无 SIM),五语拦截 Toast 同样没取到。
    - 证书的**在线状态 / CRL** 未校验(有效期已从包里读到:2026-09-05 → 2054-01-21,见上面「提审前的独立复跑」②)。
    - **会漂的记号再记一次**:release 构建那三条 `The 'fill' API is supported since SDK 26.0.0` 的行号
      会随注释增删继续漂(上一轮是 `SettingsPage.ets` 349 / 392 / 775)⇒ **按条数与文件认,不按行号认**。
  - **本轮读出来、刻意不在本轮做的三条(如实登记)**:
    ① **`markPlayed` 对"没在收听历史里的单集"两端都静默 no-op** —— 旧截断下这一列几乎都是有进度的新集,
    全量之后没播过的集是常态,于是 Android 那颗"标记已播完"点下去没反应;鸿蒙追更页压根没有这颗按钮。**未改**。
    ② **macOS 的 inbox 仍是每源 12 / 全局 100**(`macos/Sources/Reverb/Data/InboxStore.swift` 的
    `perFeedCap=12` / `maxCount=100`,已 grep 确认还在)⇒ **三端在这条上漂移**,本机出不了包也跑不了产物(三-A 六层),
    所以不改并提交"验不了的改动"。③ **发现页首屏 100→20 这一刀在当前渠道不渲染** —— 那一节挂在
    `!Features.CATALOG` / `!BuildConfig.CATALOG` 分支里,两端今天所有渠道 CATALOG 恒 `true`
    (鸿蒙 `Features.ets:19`,Android `build.gradle:69/88`)⇒ 只有降级渠道用得到,
    收口方式因此从"装机看过"改成"代码 + 编译",装机判据本身已按 G5 同步改掉(见上面门 2 的 ❌ 那条)。

