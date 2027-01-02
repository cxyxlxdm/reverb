# 余音 · Reverb 踩坑与性能优化记录

> 开发过程中遇到的 **bug** 与 **性能问题** 全量归档,含**现场 / 根因 / 解法 / 涉及文件 / 教训**。
> 供日后查阅与复盘,避免重复踩坑。

## 维护约定(重要)

- **何时更新**:每解决一个 bug 或性能问题,**提交前把它补进本文件**(和代码改动同一次提交)。
- **写什么**:
  - **现场**——可复现的表现(用户看到 / 触发条件)。
  - **根因**——真正的原因,而非表面症状。
  - **解法**——关键改动、涉及文件与行为;有取舍要写清。
  - **教训 / 规律**——可迁移到别处的经验(能写就写)。
- **分平台**:分 `通用`、`Android`、`macOS`、`鸿蒙` 四节。**日后再新增平台(如 iOS / Windows),照此追加一节**,并把跨端共性问题沉淀到「通用」。
- **编号**:每节内递增编号(G/A/M…),新问题**追加到对应小节末尾**,不复用旧号。
- **不虚构**:只记真实发生并已定位的问题;假 bug(误操作 / 环境问题)也值得记,但要标注清楚。

---

## 通用(跨端共性)

### G1. 列表无谓闪动:不稳定排序触发 diff 重排

- **现场**:「最新」列表每次刷新后条目上下跳动 / 闪烁,内容其实没变。
- **根因**:按 `pubDate` 排序,但**相同日期的条目相对次序不定**(unstable sort)。上层用「内容相等」去重驱动 UI(Kotlin `StateFlow` 的 `distinctUntilChanged`、SwiftUI 的列表 diff)。内容一样但**顺序抖动**,被判定为「变了」→ 重新发射 / 重排 → 肉眼可见的闪动。
- **解法**:排序追加**稳定次级键**(`id`),形成全序:
  - Android:`sortedWith(compareByDescending<Episode> { parsePubMillis(it.pubDate) }.thenBy { it.id })`(`InboxStore.kt`)
  - macOS:同理,主键日期、次键 id。
- **教训 / 规律**:凡是驱动 diff 的列表,排序必须是**确定的全序**。别让「看不见的次序抖动」变成「看得见的闪动」。

### G2. 收件箱刷新范式:原子替换 + 失败不清空

- **现场**:多源增量刷新时列表反复重排;某个源抓取失败会把**已有内容清空**成白屏。
- **根因**:逐源「边拉边发」导致中间态频繁变动;失败分支直接写入空列表。
- **解法**(Android / macOS 的 `InboxStore` 同一套思路):
  - 有缓存时**不逐源刷 UI**,全部合并完成后**一次原子替换**:`if (latest.isNotEmpty() || !hasCache) value = latest`。
  - **失败不写空**——保留旧内容,宁可陈旧也不白屏。
  - **冷启动(无缓存)才逐源刷**,让用户尽快看到第一批内容。
- **教训 / 规律**:异步聚合多个数据源时,把「过程」和「结果」分开——过程别频繁抖动 UI,结果一次性落定;失败是「保持现状」,不是「清空」。

### G3. 累计计数器 + 备份「合并」= 重复统计(设计缺陷)

- **现场**:新增「按频道累计收听时长」后,备份/恢复走的是全局「合并语义」。若把累计时长也按合并=**相加**处理:第一次跨设备恢复能正确把两台时长加起来,但**同一份备份重复恢复就会反复累加**,数字越滚越大。
- **根因**:**累计计数器天生不满足幂等**。`订阅/收藏/印记` 是集合(按 id 去重,合并幂等),`历史` 是按 `updatedAt` 取新者(幂等),但「累计时长」是个单调增长的标量——两个标量无论取和还是取新,都无法同时满足「跨设备要汇总」与「重复恢复不重复计」这两个要求。取和会重复计;取 max 又会把另一台**自己新听的内容丢掉**。
- **解法**:改为**按设备分账**(等价 **G-Counter CRDT**)。
  - 每个频道不再存一个总数,而存 `perDevice: {设备ID → 毫秒}`;设备ID 是首次生成后固定的安装标识(macOS 存 `UserDefaults["device_id"]`,Android 存 `reverb_settings` 的 `device_id`)。
  - **本机只累加自己名下那一格**;展示值 `listenedMs` = **各设备之和**。
  - 备份恢复的合并规则 = **按设备逐格取 max**(`ListenStatsStore.merge`),**绝不跨设备相加**。
  - 旧格式(扁平 `listenedMs`)兼容:本地文件迁移时归入本机名下;来自旧备份的扁平值归入稳定的伪设备键 `legacy:<频道键>`,避免与本机数相加出错。
- **为什么同时满足三条**:不同设备是不同的格子,故跨设备恢复**自然汇总**;同一设备的两个数值只是**同一个单调计数器的两次读数**,取 max = 取较新读数,既**不重复计**也**不丢数据**——某台自己新听的时长记在它自己的格子里,别人的备份里那格更旧,max 会保留本地较大值。
- **验证**(推演已跑通,六例全过):A=10h、B 全新 → 恢复得 15h(B 又听 5h 新内容)→ **重复恢复仍 15h** → A 再听 3h 后恢复得 18h → 反向恢复两机均 18h → 再双向重复恢复稳定不变。
- **教训 / 规律**:**要合并的数据,先问它是不是幂等的**。集合用「按 id 并集」、状态用「按时间戳取新」、**计数器必须按来源分账再求和(CRDT 思路)**——把一个全局标量拆成「每来源一格」,合并就从「危险的相加」变成「安全的逐格取 max」。同理适用于任何未来要跨设备同步的累计量(播放次数、下载流量等)。

### G4. 分账下的「历史估算种子」仍会跨设备翻倍

- **现场**:G3 的分账修好后仍有一个漏洞——首启用历史估算的种子若**记在本机格**:A、B 两台都从**同一份历史**(历史本身也在备份里、会被合并)各自种子 10h,互相恢复后按设备相加 = **20h**,而真实只有 10h。选择性恢复(只勾「历史」不勾「收听时长」)会稳定触发。
- **根因**:种子不是「本设备的独立贡献」,而是**对同一份共享数据的估算**。把估算记进"本设备"这一格,就被 G3 的「不同设备相加」规则当成了独立贡献。
- **解法**:种子改记到**所有设备共用的固定格** `seed`(macOS `ListenStatsStore.seedKey` / Android `SEED_KEY`),合并时对该格取 max ⇒ 取较大的估算值,不再翻倍;真实播放仍各记在自己设备格里,该加的照加。
- **验证**:修复前两机种子互相恢复 = 20h(✗);修复后 = 10h(✓);且「种子 10h + B 新听 5h + A 新听 3h = 18h」、重复恢复稳定 18h。
- **取舍**:两台设备在启用本功能**之前**听的是**完全不同**的旧内容时,取 max 会偏保守(少算)。宁可少算估算值,也不虚增。
- **教训 / 规律**:分账 CRDT 里,**"格子"的语义必须是"独立贡献源"**。任何"对共享数据的推算/估算"都该放进一个共享格并用 max 收敛,而不是伪装成某个设备的贡献。

---

### G5. 判据换了口径,而**所有说出旧口径的句子**都没跟着换:功能对了,文案在说谎

- **现场**:下载闸门的判据从「bearer 是不是 Wi-Fi」换成「这条链路是不是计费」之后,代码是对的,
  但界面上弹给用户的仍然是那句「当前不是 Wi-Fi,请在 Wi-Fi 下下载」,而用户**正连着 Wi-Fi**(一个限量热点)。
  同时 `docs/PRIVACY.md` 与官网 `reverb/privacy.html` 里那句网络用途说明写的还是「判断当前是否为 Wi-Fi」。
  ⇒ 三处(实现 / 提示 / 对外政策)里只有实现改了。
- **根因**:一次「改判据」被当成**纯逻辑改动**来做,review 范围就是那个函数。但这条判据同时是
  **一句用户可见的承诺**和**一条对监管的申报**,它的自然语言表达散落在提示文案、设置项副标题、
  关于页、隐私政策、商店文案里 —— 那些文件不含被改的标识符,**按符号搜代码搜不到它们**。
- **解法**:改完判据后,把**旧口径的那个词**当搜索键,而不是把新代码里的函数名当搜索键。
  本轮扫的是 `wifi` 的大小写各形态 × 三端源码 × 五套语言资源 × `docs/` × `site/`,逐条读命中,分三类处置:
  ① 真表示「必须连路由器」的(不改);② 说的是「不花流量」的(改口);
  ③ 键名与标识符(`allowCellular`、五语 `download_wifi_required` 的 key)—— **值改、键不改**,
  键是存盘与跨端互通的标识,改名会让用户设备上已存的那一格静默失效。
- **验证**:文案侧只能真机读屏(五语各弹一次拦截提示才算验过);政策侧 `docs/PRIVACY.md` 与
  `site/reverb/privacy.html` 是两份文件,改一份必留另一份漂移,**且 privacy.html 一改就产生待部署增量 —— 部署单独问用户**。
- **教训与可复用规律**:**判据不只在代码里存在,它同时是一句话。** 凡是"把 A 判成 B"这类改动,
  验收清单必须多一条:「用**旧口径的词** grep 全仓(含文档与站点),逐条确认那句话还成立」。
  否则修好的是 bug,留下的是说谎的界面和一份与实现不一致的对外申报 —— 后者在合规上更重。
- **补记(2026-10-09,见 H166)**:这条规律在同一次改动上**兑现了第二次**:闸门判据从「按计费」退回
  「只有蜂窝才拦」之后,那句已改成「按用量计费」的五语文案、权限用途串、`docs/PRIVACY.md` 与官网隐私页
  **又变成了一次新的说谎**,按上面的清单重扫一遍才逐条改口。⇒ 这条不是"改过一次就完"的检查,
  **判据每翻一次就要重跑一次**;而 `grep` 的键要用**当前那句文案的词**,不是当初那个函数名。

### G6. macOS / iOS 哔哩哔哩短信登录停在验证页或发送失败

- **现象**：获取验证或发送失败，已经使用的滑块仍留在页面上。iOS 滚动面板还可能把网页压至零高度。
- **根因**：两端共用了带多余 web 层级的验证地址，用国家记录 ID 1 代替区号 86，并丢弃了验证完成时返回的 challenge。macOS 首次更新还会重复加载。仅凭 86005 无法判定服务端拒绝的具体原因。
- **修法**：获取验证用 captcha?source=main-fe，发送和登录用 web 下的接口及 main_web。原生保留 token，仅消费一次主框架返回的完整结果。失败回到手机号页，发送成功后才开始倒计时。两端共享消息处理器，验证区有最小高度。
- **教训与可复用的规律**：离线模拟初始值和回调值不同的情形，分别核对两次表单。接口没返回发送凭据就不能提示成功，不自动重发，不展示服务端原文。模拟测试不代表真实短信送达。

---

## Android

### A1. 下拉刷新灰色圆圈常驻不消失 / 上滑后无法再下拉

- **现场**:「最新」tab 下拉刷新,灰色 loading 圆圈**不消失、常驻**在顶部;而且**先往上滑一下,就再也拉不动**。
- **根因**:
  1. 刷新容器最外层 `Box` **缺 `.clipToBounds()`**——静止态的 `PullToRefreshContainer` 指示器越界露在顶部(同项目「发现」页 `DiscoverScreen` 有这层裁剪,`InboxScreen` 漏了)。**这是圆圈常驻的根因。**
  2. 指示器结束依赖 `fetch.await()`,要等**整套多源刷新(~8s)全部完成**才 `endRefresh()`,期间圆圈一直转。
  3. 增量发布时列表 collapse 会**推动下拉偏移量**,导致上滑后手势状态错乱。
- **解法**(`ui/screens/InboxScreen.kt`、`data/local/InboxStore.kt`):
  - `Box` 加 `.clipToBounds()`(裁掉静止态越界露出的指示器)。
  - **刷新与指示器解耦**:`rememberCoroutineScope` 里 `launch` 后台刷新,**不等全量完成**;`delay(600)` 后立即 `pullState.endRefresh()` 收起圆圈。
  - 增量发布加 `hasCache` 守卫,有缓存就不再逐源 collapse。
- **教训 / 规律**:遇到「同一交互在别处正常、这里不对」,**优先照抄本项目已工作的实现**(这里就是「发现」页的下拉刷新),比从头调快得多。指示器的显隐**不该和数据加载时长强耦合**。

### A2. 「改了却连最新都没了」——debug/release 双包混淆(假 bug)

- **现场**:装上新 release 包后,「最新」列表空了,一度以为是回归 bug。
- **根因**:手机上**同时并存**旧的 `com.yuyin.reverb.debug`(debug 带 `.debug` 后缀)与 release `com.yuyin.reverb`——**它们是两个独立可安装的应用**。用户打开的是**旧的 debug 包**,自然看不到新改动。
- **解法**:确认「正在装 / 正在打开」的是同一个 `applicationId`;用 `adb` 明确重装 release 包并打开它。
- **教训 / 规律**:排障第一步先确认**「在测的就是刚构建的那个包」**。Android 的 `applicationId` 后缀(debug/release)会造成同机多个同名图标,极易张冠李戴。

### A3. 想做「无外框图标」在某国产定制 ROM 上三条路都走不通(实测记录)

- **目标**:去掉图标外层的圆角矩形,让水墨声波徽标直接落在壁纸上。
- **实测环境**:某国产定制 ROM,Android 16,densityDpi 560(机型与 ROM 身份见本地 `docs/STORE-OPS.md` 第九节)。
- **三次尝试与结果**:
  1. `adaptive-icon` + 背景用「填了 `#00000000` 的 vector」→ 启动器把它合成成**纯黑圆角方块**,比自带的水墨渐变底更难看。
  2. `adaptive-icon` + 背景用 `@android:color/transparent`(真正的透明色)→ **同样是纯黑圆角方块**。
  3. 去掉 adaptive、改走 **legacy 透明 PNG**(mipmap-*/ic_launcher.png)→ 确实**无框了**,但启动器对 legacy 图标施加了固定内缩(legacy icon treatment),把图案压进内圈;即使把内容铺满画布 98%、并把像素尺寸翻倍到 384px,**仍明显小于同屏其它图标**,且放大后偏软。
- **结论**:该启动器环境下拿不到"既无框又与别人等大"的效果,**保留深色水墨底版**(也与 macOS / 鸿蒙三端统一)。无外框素材保留在 `ic_launcher_foreground_nobg.xml`,原生 Pixel 启动器一类环境可用,`ic_launcher.xml` 注释里写了切换方法。
- **一处判断失误(记下来提醒自己)**:我一度断言"这套 ROM 会给所有图标强加底色",并想拿 Play 商店/微信/X 当证据。**这是错的** —— 微信与 X 本身就是不透明方形图标,判断不了;而同屏的 **Google 图标是完全无框的彩色 G**,直接推翻了该断言。为什么 Google 能无框、我们不能,我**没有查清**(可能与系统内置图标包或它的图标资源形态有关),不做猜测。
- **教训 / 规律**:拿"看起来正常"的样本当反例前,先确认**该样本本身是否具备区分力**(不透明方形图标对"是否强加底色"这个问题零信息量)。以及:平台观感类结论必须落到具体机型 + 启动器,不能一概而论。

> 备注:A1 之外,「最新」在覆盖安装后的「长时间 loading + 闪动」由 A1(指示器解耦)+ G1(稳定排序)共同解决,非独立问题。

### A4. 频道详情页下拉灰圆常驻页首:标准容器 + clipToBounds 就够,别急着另起炉灶

- **现场**:频道详情页(PodcastDetailScreen)加下拉刷新后,页首常驻一枚灰圆,刷新结束也不消失。「发现」页同样的容器却没有残留,收件箱页(A1)加裁剪就能治。
- **根因**:material3 1.2 的 `PullToRefreshContainer` 把 48dp 的指示器圆**无条件常驻合成**,静止态仅靠 `graphicsLayer.translationY = verticalOffset - 容器高度` 把圆挪到**内容 Box 顶边之上**。它没有隐藏动画(`endRefresh()` 是瞬间归零,容器里也没有任何 LaunchedEffect/Animatable,这一点是反编译 aar 确认的)。详情页内容 Box 之上是顶栏(返回/分享按钮),越界部分直接画进顶栏区域,Box 没有裁剪 → 常驻。
- **走过的弯路**:当时断言「详情页残留在界内裁不掉」(**未验证的误判**),据此自绘了一套指示器——「不拖不刷就不挂进树」,derivedStateOf/graphicsLayer/Canvas 延迟读取做到拖动全程零重组。残留确实没了,但观感与系统组件不一致,真机一验即被否。
- **解法**(真机验证):与发现页/收件箱完全同款——标准 `PullToRefreshContainer` + 内容 Box 加 `clipToBounds()`。残留在 Box 顶边**之外**,裁剪即消失;越界画进顶栏这件事本身就是可裁的,当初想复杂了。
- **教训 / 规律**:
  1. A1 写过「同一交互别处正常、这里不对,先照抄已工作的实现」——这次没照抄,多走了一圈返工。
  2. 「能不能裁」是个几何问题:残留画在参照 Box 顶边之外,就一定能被 `clipToBounds` 裁掉。**未验证的论断(「界内裁不掉」)写进方案,是这次返工的直接根因。**
  3. 自绘系统组件之前先问一句:观感要不要跟系统一致?要,就别自绘——复刻官方组件的动效细节(箭头跟手、缓动)成本远高于套一次裁剪。
  4. 反编译 aar 看实现(`javap` 即可)仍然值得:无条件常驻合成、无隐藏动画这两个事实后来都派上了用场,错的不是排查,是排查完的选择。

### A5. 封面画着播放键，点击却进入频道

单集封面的点击处理先于父行消费手势，原来用频道跳转替换了播放。将频道跳转移到节目名，封面和标题使用同一播放回调，子按钮同时接长按。真机另发现节目名的最小触摸区会向上扩展，标题只依赖父行时，点标题下半行也会进频道。把标题和节目名设为同级点击区，分别检查文字上沿、中央与下沿。检查追更、收藏、历史和详情的播放与暂停、读屏标签、长按菜单和多选态，防止触发两次或穿透选择。

### A6. 设置页看不到检查更新，Play 包仍保留站外更新文案

公共搜索枚举引用了 `R.string.set_check_update`，过滤可见性无法消除资源引用。Play 包验收实际报「残留站外更新：set_check_update」。改由 direct 和 play 源集分别提供资源编号和无入口标记。重新生成 AAB，以原验收脚本检查资源与可执行代码。

### A7. 搜索超时、无结果与直链失败显示同一提示

目录实现把网络异常与合法的空列表都返回为 `emptyList()`。现在首屏检索以 null 表示无法取得有效响应；任何来源有结果，先展示结果。全部失败才提示重试。直链与关键词分路，RSS 与直播探测都未命中后允许编辑原地址。用 `SearchResultTest` 复核状态，用超时和空响应分别验证输入保留。

### A8. 拒绝麦克风后提示一闪即逝

先前点麦克风先收键盘，失败只显示 Toast。现在录音成功后才收键盘，拒绝后保留原输入并显示系统设置入口。系统权限仍是判断依据，拒绝标记只防重复申请。验收时拒绝两次点按中的第一次，第二次应显示说明，再提交原词。

### A9. 节目详情加载或失败只剩空白，加载成功又丢封面

只传 feed 地址会丢失上页已显示的资料。导航项带上标题、作者和封面地址，遵守三方图片开关并限制预览只读缓存。测试 RSS 故意省略作者和图片，还能发现第二次丢失：加载成功后也要用预览补齐空字段，只补显示，不修改数据源。

### A10. 中文界面混入西语月份，跨年日期偏一天

单集行曾读取进程默认语言。iTunes 还在解析前截断时间，遇到跨时区日期无法换算。应用界面以当前 Configuration 为准，来源保留原始时间，日期解析和排序共用 PublicationDate。用 PublicationDateTest 检查默认语言与界面语言相反、跨年、带冒号和无冒号的偏移及非法日期。

### A11. 追更刷新失败后部分单集消失，或看到「暂无单集」

旧逻辑把失败、超时和有效空源都转成空列表，一档成功便覆盖整份缓存。InboxStore 现在按订阅地址替换成功项，保留失败项。用 InboxRefreshTest 检查失败项重试、备用源地址、成功空源及全离线。装机复测时令一个测试源超时，确认重试请求只发往该源，再断开全部测试源冷启动，检查缓存和成功时间。

### A12. 广播电台手动重连无响应，或取消后重新响起

手动重连曾清空电台标识，定时任务校验当前台时直接退出。重新连接要保留当前标识。取消时移除延时任务、停下正在准备的播放器，忽略随后到达的旧错误，直到主动播放。验收用本地电台连续返回 404，重连中取消后改回 200，等待超过最后一次退避时间应无请求，点播放后才重新连接。切回播客核对跳秒与进度。

### A13. 停止投放失败后，播放页误显示本机播放

原先无论 DLNA Stop 是否成功都回到空闲状态。现在等待期间禁用重复停止，失败保留接收设备，允许重试或另找设备。用本地接收端依次返回 500 和 200，检查第一次不能显示已停止，第二次按本机实际播放状态提示。点「完成」和返回键均不发 Stop。

### A14. 恢复时把订阅清单当作损坏的备份

文件选择器允许任意后缀。恢复入口先检查 JSON 的分区类型和版本，再尝试识别 OPML 的根节点、正文与订阅地址。复测用改名为 .json 的 OPML，切换到导入页后仍须确认数量才允许联网。错选、重选、取消时，订阅、历史和下载清单应保持原样。普通 XML 或分区类型全错的 JSON 应提示重新选择。

---

## macOS

### 一、Bug

#### M1. 「最新」tab 每次切换都重载 + 条目跳动

- **现场**:每次切到「最新」分段都**重新加载**,列表条目上下跳。
- **根因**:切换即无条件重拉;叠加 G1 的不稳定排序。
- **解法**(`Data/InboxStore.swift`):加 `refreshIfStale` + `loadedSignature`(内容签名相同则不重新发射),避免切走切回反复重拉;配合 G1 稳定排序、G2 原子替换 / 不清空。

#### M2. 冷启动封面空白

- **现场**:冷启动时部分封面加载不出来,留白。
- **根因**:`AsyncImage` **偶发加载失败且不重试**(冷启动网络栈未热)。
- **解法**(`UI/Theme.swift`):自建 `RemoteImage`——走 `URLSession.shared` 的内存 / 磁盘缓存(重开即命中),失败按 **0.4s 退避重试至多 3 次**;`.task(id: url)` 换集时**先清空旧图**,避免残留上一集封面。
- **教训 / 规律**:系统 `AsyncImage` 没有重试策略,对弱网 / 冷启动不友好;需要稳态封面就自建带缓存+重试的加载器。

#### M3. 首次启动出现蓝色焦点环

- **现场**:首启时某控件被自动聚焦,出现一圈蓝色键盘焦点环。
- **根因**:macOS 默认给首个可聚焦控件加焦点环。
- **解法**(`UI/Theme.swift`):`.focusEffectDisabled()`(macOS 14+)封装为 `noFocusRing()`,按需施加。

#### M4. 睡眠唤醒后播放加载失败、静默卡死

- **现场**:合盖唤醒后点播放,加载失败且**无任何反馈**,一直卡住。
- **根因**:唤醒后网络栈短暂异常,`AVPlayerItem` 进入 `.failed` 状态却无处理,静默卡死。
- **解法**(`Playback/PlayerController.swift`):观察 `item.publisher(for: \.status)`,`.failed` 时**自动重试 3 次(退避 0.8s)**;仍失败给出**可见提示 + 手动「重试」按钮**。
- **教训 / 规律**:网络类加载一定要观察失败态并给用户出口,别让失败变成「转圈到天荒地老」。

#### M5. shownote 简介丢失换行、糊成一坨

- **现场**:播放页「简介」把所有换行 / 段落丢掉,连成一大段。
- **根因**:`Fmt.plainText` 把**所有 `\s+`(含 `\n`)collapse 成单个空格**,连段落结构一起抹平。
- **解法**(`UI/Theme.swift` 的 `Fmt.plainText`):**先**把 `<br>` 与块级标签(`p/div/li/ul/ol/h1-6/tr/blockquote/section`)转成 `\n`,**再**去其余标签;之后只压缩行内空白 `[ \t]+`、`" *\n *"→"\n"`、`\n{3,}→\n\n`,**保留换行结构**。
- **教训 / 规律**:清洗 HTML 文本时,「去标签」和「压空白」的**顺序**很关键——先把结构性标签转成换行,再压空白,别一上来 `\s+→空格` 把段落也吃掉。

#### M6. 播放页不出现「转录」页

- **现场**:播放页轮播里没有「转录」页。
- **根因**:`transcriptionEnabled` 设置项默认 `false`,用户没手动开。
- **解法**(`Data/Stores.swift` `SettingsStore`):默认值改为 `true`(init 读取 + didSet 落 UserDefaults 一并配好)。

#### M7. 中/英手动切换导致缓存失效、反复重转

- **现场**:转录页带「中文 / English」手动切换;**中→英→中**每次都重新下载语言模型、重跑转录,**完全没缓存**。
- **根因**:手动 toggle 改变 `localeId` → **改变缓存 key** → 每次都 miss;而一段音频通常**只有一种语言**,本就不该让用户手动切。
- **解法**(`UI/TranscriptPage.swift`、`Data/TranscriptStore.swift`):**去掉手动切换**,转录语言**固定按应用界面语言映射**(`zh-Hans→zh-CN` 等),缓存 key 稳定;每单集 × 每语言一份 JSON 缓存,命中**秒显**、不重转。
- **教训 / 规律**:缓存 key 要绑定**稳定、语义正确**的维度。别把「本不该由用户频繁改的东西」做成开关,既是坏设计也毁缓存。

#### M8. Swift 6 并发告警(NSLock / 捕获可变 buffer)

- **现场**:`TranscriptStore` 用 `NSLock` + 闭包捕获可变 buffer,触发 Swift 6 并发告警。
- **根因**:跨并发闭包共享可变状态。
- **解法**:`Transcriber` 改为 **`AsyncThrowingStream`**,在 **MainActor 上顺序消费**事件,天然无锁、顺序有保证,告警消失。
- **教训 / 规律**:Swift 6 下,与其用锁保护共享可变状态,不如用 `AsyncStream` + 单一 actor 顺序消费,把并发「串行化」掉。

#### M9. `onChange(of:initial:_:)` 在旧系统不可用

- **现场**:编译报新版 `onChange` 签名不可用。
- **根因**:该签名要求 macOS 14+。
- **解法**:用 `@available(macOS 14, *)` 门控 `TranscriptPage`(其容器本就从 14+ 实例化)。

#### M10. 新增 `@Published` 属性忘了在 `init` 初始化

- **现场**:编译错误——存储属性未初始化。
- **根因**:`SettingsStore` 加了 `transcriptionEnabled` 但 `init` 里漏了赋值。
- **解法**:`init` 补 `transcriptionEnabled = d.object(forKey: "transcription_enabled") as? Bool ?? true`。
- **教训 / 规律**:给非可选存储属性的 class 加成员,**别忘了 init 里配一行**;Swift 不会自动给非可选属性兜默认值。

#### M11. SourceKit 跨文件「Cannot find type」误报

- **现场**:编辑器 / 诊断持续报 `AppEnvironment` / `Episode` / `TranscribedSegment` 等**找不到类型**,跨文件飘红,但实际能编译。
- **根因**:SwiftPM 单 target 下 **SourceKit 索引的假阳性**(同 target 内跨文件类型解析偶发失效)。
- **解法**:**以 `swift build -c release` 为准**——只要 `Build complete!` 且 0 error / 0 warning,就是真没问题,忽略这类飘红。
- **教训 / 规律**:编辑器诊断 ≠ 编译结果。命令行构建才是唯一事实来源,别被 IDE 飘红带偏去「修」不存在的问题。

#### M12. 词级卡拉OK仍「一段一段」高亮

- **现场**:开启词级同步后,播放时高亮**还是整句一起亮**,没有逐字推进的打字机感。
- **根因**:
  1. 播放进度 `positionMs` 由 `AVPlayer` 的 periodic time observer **每 0.5s 才更新一次**(`PlayerController.swift:60`)——天然「半秒一跳」。
  2. 词级高亮**只作用于当前整句**;而**中文一句常是单个 run**(无空格分词),导致 `words` 为 `nil` 或整句是一坨,视觉上=整句高亮。
- **解法**(`UI/TranscriptPage.swift` 的 `KaraokeLine`):
  - 用 `TimelineView(.animation)` 在两次进度采样间**逐帧外推**平滑毫秒(`anchorMs + 已过时间 × 倍速`,**封顶到本句 `endMs`** 防抢跑)。
  - 预铺**「每字符时间线」**:有词级时间→按每个词的 `[start,end]` 线性分摊到词内字符;**无词级时间(老缓存 / 整句)→整句 `[start,end]` 均分到字符**——因此老缓存也能逐字亮。
  - **只有当前一行**逐帧刷新,其余行静态;暂停时按锚点静态显示。
- **取舍**:逐字节奏是**按时间线性推**,非逐音素对齐;整句均分时匀速铺字,语速起伏处会略快略慢,但整体跟随对。
- **教训 / 规律**:粗粒度的时间源(0.5s 采样)可以在客户端**逐帧外推**成平滑动画;缺细粒度数据(词级时间)时,用**线性插值兜底**也能得到连续观感。

### 二、性能

#### P1. 进入播放详情页卡 + 横滑卡:高频 TimelineView 常驻叠加

- **现场**:点进播放详情页明显卡顿,左右横滑也卡。
- **根因**:两个高频 `TimelineView` **同时常驻**——
  - `InkWave` 水墨波纹(`Canvas` + `.blur(radius:6)`,30fps;**blur 每帧强制离屏合成**,很贵);
  - `KaraokeLine` 当前句(60fps),而且**转录页在后台不可见时仍在空跑**;
  - 三页轮播常驻,**横滑时三页一起渲染**;
  - 剪藏 PNG(`ImageRenderer` 主线程同步)在 `.task` 里**阻塞开场动画**。
- **解法**(`UI/PlayerView.swift`、`UI/TranscriptPage.swift`):
  - **按当前页门控高频动画**:波纹仅在**第 0 页可见且播放时**流动(帧率 30→24fps);卡拉OK逐帧刷新仅在**转录页 `active` 且播放时**启用,否则静态显示。
  - 剪藏 PNG 渲染**延后 0.35s**,让开场 / 横滑动画先跑完再渲染。
- **教训 / 规律**:**不可见的动画必须停**;同一时刻尽量**只跑一个高频 `TimelineView`**;**动画层上叠 blur 极贵**(每帧离屏合成),能避则避、能降频则降频;主线程同步渲染(`ImageRenderer`)要延后,别挡首帧。

#### P2. 横滑仍卡 + 开场卡一两秒:shownote 长文本全量布局

- **现场**:P1 之后横滑仍有顿挫;点进详情页要**卡一两秒**才弹出。
- **根因**:
  1. `Fmt.plainText(ep.description)` 那串**正则写在 `body` 里,每次渲染都重跑**,横滑反复触发。
  2. `.fixedSize(horizontal:false, vertical:true)` 迫使**整段长简介一次性全量布局**(TextKit 同步排完所有行);分页 `LazyHStack` **预建相邻的简介页**时就触发这次全量排版 → 开场 1-2s 卡顿。
- **解法**(`UI/PlayerView.swift` 的 `showNotePage`):
  - 解析移到 `.task(id: ep.id)` **按集缓存**(`noteParagraphs`/`noteForEpisode`),不随横滑重跑正则。
  - 长文**按段落拆进 `LazyVStack`**,**只对可见段落布局**,去掉 `fixedSize`。
- **取舍**:跨段落的连续框选会**断在段边界**(段内正常),换来长文流畅滚动与秒开。
- **教训 / 规律**:**昂贵的纯计算(正则 / 解析)别放在 `body`**,移到 `.task`/`onChange` 按 key 缓存;**超长文本用 `Lazy` 容器分块**,避免 `fixedSize` 触发一次性全量布局。

---

## iOS

### I1 迷你播放条的重试键被读成播放或暂停

加载失败时，图标和点击已切到重试，辅助名称仍只跟随播放状态，第二行继续显示节目名。现在 `MiniPlayer.swift` 用同一个失败状态决定提示、读屏和动作。`PlayerController.swift` 识别底层 URL 错误，未知原因保留中性提示，过期的播放器回调和自动重试不影响当前集。

回归时先让模拟器连接未监听的本地音频地址，确认标题仍在、提示「无法连接音频源」、按钮读作「重新加载音频」。在原地址提供可播放的测试音频，点重试，检查提示恢复为节目名、按钮切换为暂停。错误分类另见 `AudioLoadFailureTests`。

---

### I2 待播行的留白点不到

模拟器上点短标题待播行的正中间，辅助树能找到按钮，播放器却没有收到点播事件。SwiftUI 的普通按钮样式没有覆盖行尾的透明占位。`QueueView.swift` 为标签设置整行矩形点击区。回归时点行中央，检查弹层收起、手动项开始播放，播完后接回预告的下一集。

### I3 搜索不刷新，逐字稿追加时又跳回首个匹配

原先只监听了稿件变化。读取已缓存的全文后输入关键词不会触发查找，流式追加反而每次重置光标。现在关键词改变才定位第一处，新增内容只刷新范围并限制光标上界。用已有全文搜索两个匹配项，再切回阅读检查滚动位置。

### I4 清理历史后冷启动又出现上一集（Android 与 iOS）

启动时预载会调用播放入口，原实现无条件调用 history.record，清理过的单集会在没有播放的情况下重新出现。暂停预载只读取位置，真正开始播放后才重新记入历史。独立保留的进度也要避开普通续播对开头几秒的过滤。用三集 3、6、9 秒的记录清理、重启和逐集预载，检查历史仍为空、三处进度都正确。

### I5 同步发生退订，结果却显示零变化（iOS 与 macOS）

过去在应用删除记录后才取基线，又只统计总条数的正增长，单独退订、增删相抵和原地更新都会漏报。先记录本机快照，再合并并按键比较。回归时分别测试只退订、增删相抵并有更新、重复键导致计数不可靠。

### I6. 隐私说明还在屏幕上，播放恢复可能已经请求旧地址

仅让 `PrivacyGate` 包裹 `RootView` 仍会在启动时创建整个环境。重新征求同意时，旧的续播状态和订阅后台任务可能先于选择生效。改为同意后创建环境，启动期单独注册系统回调。用模拟器放入本地测试地址的续播记录，检查展开说明和滚动时服务端保持零请求，同意后才收到请求。此测试覆盖指定地址，不代表全机抓包。

### I7. 切集返回后暂停的单集自动播放

替换 AVPlayerItem 会沿用原有速率，跳回正确时间后音频还会继续。Apple 共用播放层在暂停预载前停止原项目和淡入，恢复实际位置时跳过 RSS 时长估算的片尾保护。复测可先暂停快进到 45 秒，回退 5 秒，手动切入队首，再返回。等待后仍应停在 40 秒，队首和后续预告不变。

### I8. 首次写批注弹出空白页

在 iPhone SE 模拟器冷启动后立即从播放页打开写批注，独立的展示开关先触发了弹层，弹层闭包读到的单集仍为空。改为一次捕获单集和毫秒位置，以同一个可选值驱动 `sheet(item:)`。回归检查首次弹层标题、保存后快进再写一条，以及两条记录的单集和落笔时间。

### I9. 音乐搜索收起键盘后回到风格列表

iOS 先点 Jazz 再手动删去末尾字母并补回，点放大镜后搜索标题消失。输入框结束编辑时重复写回相同文字，触发了取消任务并重置结果的逻辑。绑定层忽略这种回写，实际编辑仍会取消旧任务。复测时手输相同词应保留结果标题且不选中风格，再输入别的词后点 Jazz，标题和输入框都应切回 Jazz。

### I10. 电台搜索清空后还在加载，或提交后又显示热门

在慢网络下搜索台名，立刻清空输入框。旧任务取消后若只清结果，加载标记仍会占住列表。另一个复现方式是一次输入台名和回车，延后的 onChange 会取消刚提交的任务。现在由输入绑定在实际改词时同步取消、清空状态，返回的旧请求也检查取消标记。验收时快速提交应显示搜索区，清空后应立即回到热门，等旧请求结束也不能跳回搜索。

### I11. 发送方退出后看不到交接结束提示

控制器结束连接时同时清空在线标志和写入提示，原界面只在在线时展示提示。现在离线提示独立保留。对端暂停或收听直播时收起接手按钮，关闭面板后迟到的回复不能起播。检查显示进度时注意时钟偏差的方向，对端当前时间等于本机时间加偏差，外推量和播放位置均用毫秒。

### I12. 灵动岛展开后进度条下出现两排时间

带时间区间的系统进度条会生成默认时间标签。保留下方的定制读数时，把进度条的标签和当前值设为空，播放时使用同一时间区间推算，暂停后显示静态数值。展开态左右再留出圆角空间。验收时从主屏长按实时活动，检查展开后只有一排计时。模拟器的普通截图可能缺少灵动岛，使用 XCUIScreen 截图检查系统合成结果。

### I13. 点搜索框只弹出键盘，最近搜索没有出现

在 iPhone SE 模拟器写入三条搜索记录。普通点击手势可能被输入框自身的编辑手势抢走，此时键盘出现，主动搜索标记仍为假。让点击手势与编辑手势同时识别，VoiceOver 激活输入框时也处理焦点变化。单条删除要按包含关键词的按钮名称验收。清空确认在部分系统上显示成气泡，点气泡外取消。

---

## H 编号条目(跨端坑;2026-12-14 拆块)

> 原节名「鸿蒙(HarmonyOS NEXT / ArkTS)」——H 号起于鸿蒙侧,条目实际跨端,节名是历史遗留。
> 环境:DevEco Studio 6.0.2、SDK HarmonyOS 6.0.2(API 22);真机 BRA-AL00 / HarmonyOS 6.1.0.135(API 24)。
> 330 条 H 条目按单文件 ≤100 KB 拆成 [`TROUBLESHOOTING-H-01.md`](TROUBLESHOOTING-H-01.md) 起的若干块,**原文照抄、未改一字**;
> 本文件只留索引。引用形如「见 H211」时,先在这张表里查到块号,再去块文件里读原文。
> **新增 H 条目**(维护约定:追加到对应小节末尾):追加到**最大块号文件的末尾**;该文件超过 95 KB 时新开一块
> (`TROUBLESHOOTING-H-<n+1>.md`,头部格式照抄上一块)并在本表登记一行。G / A / M 三节仍在本文件内追加。

| 编号 | 块 | 标题 |
|---|---|---|
| H1 | [H-01](TROUBLESHOOTING-H-01.md) | hvigor 报「工程结构与配置需升级」 |
| H2 | [H-01](TROUBLESHOOTING-H-01.md) | ArkTS 只编译「可达」文件,未引用的模块完全不参与类型检查 |
| H3 | [H-01](TROUBLESHOOTING-H-01.md) | 页头压住状态栏(全屏布局下安全区避让失效) |
| H4 | [H-01](TROUBLESHOOTING-H-01.md) | 长时任务报 9800005「bgMode is invalid」,后台播放会被回收 |
| H5 | [H-01](TROUBLESHOOTING-H-01.md) | 迷你播放条在全屏详情页消失 |
| H6 | [H-01](TROUBLESHOOTING-H-01.md) | @Builder 的值参数是一次性的,状态变化后不重新求值 |
| H7 | [H-01](TROUBLESHOOTING-H-01.md) | 被重入拒绝的刷新把 loading 提前关掉 |
| H8 | [H-01](TROUBLESHOOTING-H-01.md) | 频道详情页白屏:navDestination builder 里写了多个并列 if |
| H9 | [H-01](TROUBLESHOOTING-H-01.md) | 锁屏卡片进度显示 --:--(已结案 —— 数字本就在 H17 修好,余下那种 --:--  |
| H10 | [H-01](TROUBLESHOOTING-H-01.md) | AVPlayer 不接受普通文件路径,本地播放必须走 fdSrc |
| H11 | [H-01](TROUBLESHOOTING-H-01.md) | 下载失败会残留半截可播文件(顺手修掉的既有缺陷) |
| H12 | [H-01](TROUBLESHOOTING-H-01.md) | 存相册:createAsset 要受限权限;showAssetsCreationDialog |
| H13 | [H-01](TROUBLESHOOTING-H-01.md) | 缓存命中后忘了继续后台刷新(注释与代码不一致) |
| H14 | [H-01](TROUBLESHOOTING-H-01.md) | 两个已废弃 API 与 5 处未处理异常(0 警告收尾) |
| H15 | [H-01](TROUBLESHOOTING-H-01.md) | i18n 的求值时机:模块级常量会在 L.init() 之前求值 |
| H16 | [H-01](TROUBLESHOOTING-H-01.md) | workScheduler 周期任务需要配套的 ExtensionAbility |
| H17 | [H-01](TROUBLESHOOTING-H-01.md) | 锁屏时间数字 --:--:updateTime 要 epoch 毫秒(本条曾给出错误结论,已 |
| H18 | [H-01](TROUBLESHOOTING-H-01.md) | i18n 全界面显示键名:主进程从未调用 L.init()(H15 的遗留) |
| H19 | [H-01](TROUBLESHOOTING-H-01.md) | 语言切换只有小半个界面变:@Builder 值参数一次性(H6)+ 页面不观察语言 |
| H20 | [H-01](TROUBLESHOOTING-H-01.md) | 设置项弹出菜单贴着屏幕左侧,选项越多位置越离谱 |
| H21 | [H-01](TROUBLESHOOTING-H-01.md) | 息屏低功耗态下锁屏卡片显示 --:--(不是 bug) |
| H22 | [H-01](TROUBLESHOOTING-H-01.md) | 自家导出的 OPML 自家导不回来:字符串抠属性漏了反转义与单引号 |
| H23 | [H-01](TROUBLESHOOTING-H-01.md) | 恢复备份后被踢回发现页、「已恢复」提示看不见:同值 setter 也触发了整树重建 |
| H24 | [H-01](TROUBLESHOOTING-H-01.md) | 导出的日志时间戳是 UTC 且不带日期,和用户手机上的时间差 8 小时 |
| H25 | [H-01](TROUBLESHOOTING-H-01.md) | 单选圆圈左边被削掉一道直边:Circle().stroke() 的描边越界后被裁 |
| H26 | [H-01](TROUBLESHOOTING-H-01.md) | 「配色点了没反应」:页面读的是未被观察的裸对象,主题/字号看着正常纯属偶然 |
| H27 | [H-01](TROUBLESHOOTING-H-01.md) | 全 App 排查「改了不刷新」:四处真缺陷 + 两处「偶然正确」 |
| H28 | [H-01](TROUBLESHOOTING-H-01.md) | 两个进程写同一份 preferences:后写的整份盖掉先写的(预防性修复) |
| H29 | [H-01](TROUBLESHOOTING-H-01.md) | @Builder 一次性值参数,把动态文本"往下挪一层"照样失效 |
| H30 | [H-01](TROUBLESHOOTING-H-01.md) | 从 Android strings.xml 搬文案:XML 实体与 Android 转义会原 |
| H31 | [H-01](TROUBLESHOOTING-H-01.md) | 静态"未使用资源"分析会漏掉拼 key 的动态取串(差点删掉 31 个在用的键) |
| H32 | [H-01](TROUBLESHOOTING-H-01.md) | 迷你播放条跑到底部 tab 栏下面:它是 Tabs 的兄弟节点,而 Tabs 自带的 bar |
| H33 | [H-01](TROUBLESHOOTING-H-01.md) | 半模态的 onClick(置 true) 与 bindSheet($$state) 挂同一节 |
| H34 | [H-01](TROUBLESHOOTING-H-01.md) | 分享私有目录里的文件必须用 fileUri.getUriFromPath(),拼裸 file |
| H35 | [H-01](TROUBLESHOOTING-H-01.md) | 可滚动内容导不出完整长图:按 id 截屏只能拿到一屏,要用离屏渲染 |
| H36 | [H-01](TROUBLESHOOTING-H-01.md) | 沉浸式全屏下状态栏图标不跟主题:深色底上一片黑,几乎看不见 |
| H37 | [H-01](TROUBLESHOOTING-H-01.md) | 顶栏图标间距看着不齐:字形墨迹 ≠ 字形盒,且图标等比缩放会同步放大内部留白 |
| H38 | [H-01](TROUBLESHOOTING-H-01.md) | 横滑换页时 chips 高亮慢一拍:Swiper.onChange 在动画结束后才回调 |
| H39 | [H-01](TROUBLESHOOTING-H-01.md) | 换了 startIcon.png 却不生效:改错了层级 + 资源编译走缓存(两个坑叠在一起) |
| H40 | [H-01](TROUBLESHOOTING-H-01.md) | 首次发布开混淆:不要照抄 SDK 模板,并且必须真机冒烟 |
| H41 | [H-01](TROUBLESHOOTING-H-01.md) | 榜单快照生成器的两个静默陷阱:抓空即覆盖、"连不上"被判成"死链" |
| H42 | [H-01](TROUBLESHOOTING-H-01.md) | HOME=... 不能给 macOS App 做数据隔离(Application Suppo |
| H43 | [H-01](TROUBLESHOOTING-H-01.md) | 一次外部复核判不通过四连:一个 @Builder 值参数 + 一处渲染路径解析,牵出卡死/高 |
| H44 | [H-01](TROUBLESHOOTING-H-01.md) | 渠道报「获取 SSID」不是自己的代码:AndroidX 库调 getActiveNetwo |
| H45 | [H-01](TROUBLESHOOTING-H-01.md) | Android 字符串资源里的裸撇号会让资源编译失败,而报错信息完全不指向它 |
| H46 | [H-01](TROUBLESHOOTING-H-01.md) | 合规删减要做到"包里没有",而不是"界面上点不到" |
| H47 | [H-01](TROUBLESHOOTING-H-01.md) | 写死在安装包里的 URL:域名没定就别打包 |
| H48 | [H-01](TROUBLESHOOTING-H-01.md) | 鸿蒙资源占位符 %s 传 number 会抛异常,后果是界面上直接显示键名 |
| H49 | [H-01](TROUBLESHOOTING-H-01.md) | 鸿蒙默认放行明文 http(与 Android 相反),但仍要真机验一遍 |
| H50 | [H-01](TROUBLESHOOTING-H-01.md) | ArkUI 里 width('100%') 配横向 margin,右侧留白会整个丢掉 |
| H51 | [H-01](TROUBLESHOOTING-H-01.md) | 跨端对齐要分清「可读性常量」与「平台外壳」,两者判据相反 |
| H52 | [H-01](TROUBLESHOOTING-H-01.md) | 长按菜单弹在屏幕边上而不是手指上:两端各有一个"锚点不是手指"的默认行为 |
| H53 | [H-01](TROUBLESHOOTING-H-01.md) | ArkUI 的 bindContextMenu:点外部关菜单时,那一下点击会同时派发给下面的 |
| H54 | [H-01](TROUBLESHOOTING-H-01.md) | 编译期常量在鸿蒙上删不掉代码:同一套合规门控,Android 达标、鸿蒙不达标 |
| H55 | [H-01](TROUBLESHOOTING-H-01.md) | 手机上跑 whisper 到底多快:先量,再决定内置哪个模型 |
| H56 | [H-01](TROUBLESHOOTING-H-01.md) | whisper 的 detect_language 不是「顺便自动判断语言」,是「只判断、不 |
| H57 | [H-01](TROUBLESHOOTING-H-01.md) | whisper 转中文默认出繁体,而且给了提示词之后句子会变得很长 |
| H58 | [H-02](TROUBLESHOOTING-H-02.md) | whisper 的 token 会把一个汉字劈成两半,半个字符交给 NewStringUTF |
| H59 | [H-02](TROUBLESHOOTING-H-02.md) | flash_attn 默认开着,会静默关掉 whisper 的词级时间戳 |
| H60 | [H-02](TROUBLESHOOTING-H-02.md) | 逐字高亮"跟语音完全对不上,而且根本不跟着走" —— 三个独立缺陷叠在一起 |
| H61 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙接 native 模块(NAPI)的四个卡点 |
| H62 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙系统语音识别(Core Speech Kit)真机实测:不足以做播客转写 |
| H63 | [H-02](TROUBLESHOOTING-H-02.md) | 签名口令进了 43 个历史提交 —— 而泄露它的是构建缓存,不是配置文件本身 |
| H64 | [H-02](TROUBLESHOOTING-H-02.md) | 「下拉刷新的 loading 很卡」之一:高频状态挂在被观察对象上 = 整页重建 |
| H65 | [H-02](TROUBLESHOOTING-H-02.md) | 「下拉刷新的 loading 很卡」之二:RSS 解析占住 UI 线程近两秒,而 jank  |
| H66 | [H-02](TROUBLESHOOTING-H-02.md) | 三端扫一遍「UI 线程上的耗时操作」——同一类毛病,三端各犯一种 |
| H67 | [H-02](TROUBLESHOOTING-H-02.md) | 发布前审计:当时商店渠道的设置页写着「热门榜」,而那两个渠道恰恰没有榜单 |
| H68 | [H-02](TROUBLESHOOTING-H-02.md) | 第二次历史清理:个人身份信息,以及「指纹不是机密」这个论证的边界 |
| H69 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙播放页的频道名点不动 —— 缺的不是一个跳转,是订阅这件事的唯一入口 |
| H70 | [H-02](TROUBLESHOOTING-H-02.md) | 商店渠道恢复内容目录:合规删减不是一个整体,期望值也会翻转 |
| H71 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙「自动地区」写死成美国:设置显示自动,不等于代码真的读了设备 |
| H72 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙播放卡顿与错误提示闪烁:失败处理本身形成了 AVPlayer 重试风暴 |
| H73 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙迷你播放条头像点不动:回调接好了,命中区仍可能只覆盖一小块 |
| H74 | [H-02](TROUBLESHOOTING-H-02.md) | 首页是中国榜、电台仍会跨区:地区快照与无来源缓存是两条独立泄漏路径 |
| H75 | [H-02](TROUBLESHOOTING-H-02.md) | 渠道启发式标签 a.gray.BulimiaTGen.f:先建立证据链,不要按病毒名乱删功能 |
| H76 | [H-02](TROUBLESHOOTING-H-02.md) | 没有开发者后端,不等于隐私标签可以全否 |
| H77 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙设置开关点完立即回弹:ArkUI Builder 的布尔入参是快照 |
| H78 | [H-02](TROUBLESHOOTING-H-02.md) | “仅在 Wi-Fi 下载”能保存却不生效:设置项必须接到执行入口 |
| H79 | [H-02](TROUBLESHOOTING-H-02.md) | 鸿蒙目录里的 RSS 真机不可达:线下全量探测后按精确 feed 剔除 |
| H80 | [H-02](TROUBLESHOOTING-H-02.md) | 已设 SHARE_MODE 仍被判停止后台音乐:进程内中断单元不等于跨应用 AudioSes |
| H81 | [H-02](TROUBLESHOOTING-H-02.md) | 搜索结果仍能进入 84 秒转圈:榜单黑名单覆盖不了长尾,null 回落还把超时请求了两遍 |
| H82 | [H-02](TROUBLESHOOTING-H-02.md) | 商店反复标「风险应用」:代码特征收敛做完仍报,根因在签名证书的引擎信誉 —— 但换证书只有一 |
| H83 | [H-02](TROUBLESHOOTING-H-02.md) | 熄屏静置十几分钟后自动开播:AVSession 的 play/pause 都接了 toggl |
| H84 | [H-02](TROUBLESHOOTING-H-02.md) | 从「禁止系统云备份」翻转为「精确白名单启用」:约束没破,变的是数据去向的归属方 —— 系统备 |
| H85 | [H-02](TROUBLESHOOTING-H-02.md) | 解包 grep 中文报 0 但串明明在:macOS 自带的 BSD grep 对二进制内容的 |
| H86 | [H-02](TROUBLESHOOTING-H-02.md) | 恢复备份「没任何效果」:Swift 合成解码里默认值≠可选键,一个缺键毒死整份备份;时间戳单 |
| H87 | [H-02](TROUBLESHOOTING-H-02.md) | 恢复备份弹窗选项区首开整块空白:isPresented 弹窗首帧拿到的是旧状态快照,数据要随 |
| H88 | [H-02](TROUBLESHOOTING-H-02.md) | 顶部分类胶囊拖动不联动:Swiper currentOffset 实测是带符号位移,方向按  |
| H89 | [H-02](TROUBLESHOOTING-H-02.md) | 点击切页胶囊不动而拖动正常:ArkTS @Watch 的回调参数是属性名字符串,不是新值 |
| H90 | [H-02](TROUBLESHOOTING-H-02.md) | 玻璃分类条下缘透出半个静止圆:m3 1.2 的 PullToRefresh 指示器静止态也画 |
| H91 | [H-02](TROUBLESHOOTING-H-02.md) | 玻璃移植装机验收的六处修正:两处坐标/归属语义坑 + 四处间距几何 |
| H92 | [H-02](TROUBLESHOOTING-H-02.md) | 玻璃条纵向中央的白线:半透明材质会把身后的渲染缺陷显形 —— 这次是高程阴影的网格化接缝 |
| H93 | [H-02](TROUBLESHOOTING-H-02.md) | 横滑换页后选中 chip 留在屏幕外:reveal 的触发点挂在布局回调上,而横滑根本不产生 |
| H94 | [H-02](TROUBLESHOOTING-H-02.md) | 底部导航横滑换 tab,两个方向的松手阈值不对称:槽位判定用了胶囊左缘,左缘与中心差半个胶囊 |
| H95 | [H-03](TROUBLESHOOTING-H-03.md) | 批量重写提交历史的三处静默失败:规则自我追加、量词只管最后一个字符、以及一次超限的 git  |
| H96 | [H-03](TROUBLESHOOTING-H-03.md) | 底部玻璃「放大镜」装机三连改:折射带画不成折射、倍率被胶囊高度卡死、以及把「太弱」误判成「坏 |
| H97 | [H-03](TROUBLESHOOTING-H-03.md) | 玻璃胶囊「按下时文字变形」:把「触碰时要放大」实现成了「常驻放大」,连带三处结构错 |
| H98 | [H-03](TROUBLESHOOTING-H-03.md) | 底部玻璃「软体透镜」六轮返工:常驻/瞬时、白贴纸、形状不变量拆成两个常量、以及宽度里混进了拖 |
| H99 | [H-03](TROUBLESHOOTING-H-03.md) | 玻璃折射:这个 SDK 没有 shader 宿主,于是逐像素退化成 N 次仿射 —— 以及为 |
| H100 | [H-03](TROUBLESHOOTING-H-03.md) | 长按菜单「怎么都不弹」:同一节点上的 .gesture() 会抢走 bindContextM |
| H101 | [H-03](TROUBLESHOOTING-H-03.md) | 「标记已播完」在鸿蒙没有回程:撤销开关只在发现页搜索结果里,历史页漏了 |
| H102 | [H-03](TROUBLESHOOTING-H-03.md) | 悬浮玻璃分类条的让位量:占位高度 ≠ 条的高度,而 Android 早就多给了 8dp |
| H103 | [H-03](TROUBLESHOOTING-H-03.md) | 差点为了「Android 拿不到背影像素」去升 Compose 1.7:前提是错的,而且真阻 |
| H104 | [H-03](TROUBLESHOOTING-H-03.md) | 夹具第一次上真机:最先坏的是夹具自己,而 0.62 这类「装机实测值」根本不可移植 |
| H105 | [H-03](TROUBLESHOOTING-H-03.md) | 松手回跳:绘制端读了两个位置源;而「点击发涩」是弹簧被打断后从零初速重启 |
| H106 | [H-03](TROUBLESHOOTING-H-03.md) | 分段条「按内容收口」的第一版:量了再 setState 改宽,每次进页闪一下通栏 |
| H107 | [H-03](TROUBLESHOOTING-H-03.md) | 透镜里"多出来的一颗椭圆":不是阴影画歪了,是半透明玻璃把底下那层的轮廓透了出来 |
| H108 | [H-03](TROUBLESHOOTING-H-03.md) | 「点 tab 切换一卡一卡」报了三次才找对:卡的不是渲染,是 NavHost 缺省那 700 |
| H109 | [H-03](TROUBLESHOOTING-H-03.md) | 「长按透镜相对底部 tab 容器置底」:几何实测是居中的,病在栏往下甩的那条投影 |
| H110 | [H-03](TROUBLESHOOTING-H-03.md) | 换一台手机,真机取证夹具整轮作废:四处「静悄悄」的失效 |
| H111 | [H-03](TROUBLESHOOTING-H-03.md) | 鸿蒙分段条:按钮收进条里之后压在最后一颗 chip 上 —— 顺带把「量了再缩条宽」整条路删 |
| H112 | [H-03](TROUBLESHOOTING-H-03.md) | 鸿蒙订阅宫格:GridItem 没有 span —— 一个占位只吃掉一格,首行于是整排右移并 |
| H113 | [H-03](TROUBLESHOOTING-H-03.md) | 鸿蒙长按菜单阈值改不动:bindContextMenu 的 ResponseType 重载不 |
| H114 | [H-03](TROUBLESHOOTING-H-03.md) | 删除下载没有二次确认 —— 两端各漏一处,而且漏法不同;确认框本身是三份拷贝 |
| H115 | [H-03](TROUBLESHOOTING-H-03.md) | 列表播放按钮首次点击图标不变 —— 默认模式恰好是「播放三角」,而暂停态只在冷启后第一次有意 |
| H116 | [H-04](TROUBLESHOOTING-H-04.md) | dumpLayout 的 bounds 是裁剪后的可见框 —— 把视口截断读成"被压缩",三 |
| H117 | [H-04](TROUBLESHOOTING-H-04.md) | 换 tab 卡顿的第三份报告才对:卡的不是转场,是 NavHost 把切走那一页 dispo |
| H118 | [H-04](TROUBLESHOOTING-H-04.md) | 那颗「列表播放按钮」一颗扛两件事 —— 三轮图标口径都救不了,最后是把职责拆掉 |
| H119 | [H-04](TROUBLESHOOTING-H-04.md) | 播放模式「全局一份」被实测推翻:模式属于「这一列怎么播」,不属于"我怎么听" |
| H120 | [H-04](TROUBLESHOOTING-H-04.md) | a.gray.BulimiaTGen.f 跨证书持续误报:判定挂在云端包名信誉,换证书洗不掉 |
| H121 | [H-04](TROUBLESHOOTING-H-04.md) | bindContextMenu(isShown, …) 的 options.offset 是 |
| H122 | [H-04](TROUBLESHOOTING-H-04.md) | 鸿蒙的底部栏与顶部分段条「明显偏大」,而两端数值一模一样 —— 偏大来自这台机器 1vp ≈ |
| H123 | [H-04](TROUBLESHOOTING-H-04.md) | DevEco 的「自动生成签名」把 build-profile 的 release 段一起覆 |
| H124 | [H-04](TROUBLESHOOTING-H-04.md) | 把「播放模式」移植到 macOS,才发现桌面端压根没有"列表播完接下一集"这条分支 |
| H125 | [H-05](TROUBLESHOOTING-H-05.md) | 后台自动续集时长时任务被自己先放开再重申:换集的 0.8~1.2 秒空窗里,系统随时能掐掉播 |
| H126 | [H-05](TROUBLESHOOTING-H-05.md) | 鸿蒙「跟随系统」的深色模式要重进应用才生效:深浅色只在启动那一刻读过一次快照 |
| H127 | [H-05](TROUBLESHOOTING-H-05.md) | 批注落盘把「批注自己的 id」和「Episode.id」摊进同一个对象 —— 症状是"点了没 |
| H128 | [H-05](TROUBLESHOOTING-H-05.md) | macOS 那套「基线差分 typecheck」有一条覆盖洞:第一个报错的文件之后,其余文件 |
| H129 | [H-05](TROUBLESHOOTING-H-05.md) | 「加入队列的节目下次打开 App 就消失了」——根因不是一个字段没存,而是播放态压根没有跨启 |
| H130 | [H-05](TROUBLESHOOTING-H-05.md) | macOS 整模块 typecheck 的"错误集与基线相同"是一个假通过:编译器在第一个错 |
| H131 | [H-05](TROUBLESHOOTING-H-05.md) | 「日志不记录搜索词、完整 URL」这句已发布的政策,在两端不成立 —— 而当时那条"只有 A |
| H132 | [H-05](TROUBLESHOOTING-H-05.md) | 睡眠倒计时把整页拖成每秒重建:positionMs 搬走了,同类的其余字段一个都没清点 |
| H133 | [H-05](TROUBLESHOOTING-H-05.md) | 「冻结那一秒」只冻结了一半:批注挂在下一集上,而界面里的时间戳看着还是对的 |
| H134 | [H-05](TROUBLESHOOTING-H-05.md) | macOS 的逐字稿缓存既没有版本号也不夹时间轴 —— 硬规矩 10/11 在桌面端同时落空 |
| H135 | [H-05](TROUBLESHOOTING-H-05.md) | macOS 频道缓存把整份 1-2 MB 在主线程编了 15 遍 —— 而去抖通道仓库里早就 |
| H136 | [H-05](TROUBLESHOOTING-H-05.md) | 出包脚本的验收段「只打印不断言」;把它改成断言之后,自检先抓出三条断言自己的错 |
| H137 | [H-05](TROUBLESHOOTING-H-05.md) | 逐字稿的「当前句」在渲染路径里被每一行各回溯整张表一遍;而 @Builder 压根不能声明局 |
| H138 | [H-06](TROUBLESHOOTING-H-06.md) | 批注的不变式只写在 add 里,而 notes.json 有四个写入方 —— 读盘与系统级还 |
| H139 | [H-06](TROUBLESHOOTING-H-06.md) | ArkTS 的 private 成员一旦出现在组件构造参数里,传值被静默丢弃 —— 编译只给 |
| H140 | [H-06](TROUBLESHOOTING-H-06.md) | 跨端备份的契约只管到键名,管不到值域与本地编码 —— settings 分区两端各存各的,恢 |
| H141 | [H-06](TROUBLESHOOTING-H-06.md) | 「点一下才亮」的框不能做成 @Builder —— 打开期间还要变的弹层必须下沉成子组件(顺 |
| H142 | [H-06](TROUBLESHOOTING-H-06.md) | 日志段的"缺"是互补的:单向核对(Android→鸿蒙)永远看不见鸿蒙独有的那一条 |
| H143 | [H-06](TROUBLESHOOTING-H-06.md) | 无障碍标注的缺口只长在「图标型可点控件」上,而唯一的自动取证手段恰好看不见这一类节点 |
| H144 | [H-06](TROUBLESHOOTING-H-06.md) | 政策页「已改完」和「线上生效」之间隔着第三个副本,而那个副本比仓库旧十六天 |
| H145 | [H-06](TROUBLESHOOTING-H-06.md) | 播放页「上一集/下一集」按不动:一个布尔当 @Builder 值参,冻结的不只是颜色,还有  |
| H146 | [H-06](TROUBLESHOOTING-H-06.md) | 「跟随系统」点了没反应:一个只在冷启动生效的系统设置,被我当成当场生效的 API 用了 |
| H147 | [H-06](TROUBLESHOOTING-H-06.md) | 保存侧的「取消」原先被折成失败提示;SavedResult 与 PickedText 形态不 |
| H148 | [H-06](TROUBLESHOOTING-H-06.md) | 设置页「当前日志」比它自己分享出去的文件大 2.4 倍 —— 一个"每字符×3"的估算,载荷 |
| H149 | [H-07](TROUBLESHOOTING-H-07.md) | 「这一页重建了几次」在本端没有现成仪表:常量参数的属性表达式可以当计数器用,而第一版素材差点 |
| H150 | [H-07](TROUBLESHOOTING-H-07.md) | 「同一份稿两端行数差 9%」查下来是两个真 bug:一条丢了空格、一条凭空造了词 —— 而  |
| H151 | [H-07](TROUBLESHOOTING-H-07.md) | 出包脚本把「验不了」当成「没签名」:退出码 0、最后一行 ✗,而上一版发布物已经被删掉了 |
| H152 | [H-07](TROUBLESHOOTING-H-07.md) | 鸿蒙 workScheduler.stopWork 五种参数形状全部 401:关掉「订阅更新 |
| H153 | [H-07](TROUBLESHOOTING-H-07.md) | ArkUI 的 Toggle.onChange 对程序化赋值同样回调:恢复一份备份会弹系统授 |
| H154 | [H-07](TROUBLESHOOTING-H-07.md) | ForEach 的键值只写 id,那一行从被迭代数组里取的所有字段就整场冻结 —— 而同行的 |
| H155 | [H-07](TROUBLESHOOTING-H-07.md) | 「点了没反应」有两个来源:状态没接上,和错误被吞进 logcat —— 而注入失败时「把目录 |
| H156 | [H-07](TROUBLESHOOTING-H-07.md) | 解包验收里两个「0」都不是 0:一个是命令根本没跑,一个是判据词写错了形态 —— 后者顺带抓 |
| H157 | [H-07](TROUBLESHOOTING-H-07.md) | 「备份完成」可以是假的:把口径从「枚举 catch」换成「枚举落盘点」,抓出来的不是静默而是 |
| H158 | [H-07](TROUBLESHOOTING-H-07.md) | SAF 的 mime 会参与文件名:导出出来的是一份 .opml.xml,而这一行的副标题写 |
| H159 | [H-07](TROUBLESHOOTING-H-07.md) | macOS 的「保存海报 / 保存剪藏」返回 Void:三条失败臂不仅静默,调用方压根拿不到 |
| H160 | [H-07](TROUBLESHOOTING-H-07.md) | 两端 × {fr, es} 真机通读:一处「只去点、没去逗号」留下的尾巴、一处同端两个词名, |
| H161 | [H-08](TROUBLESHOOTING-H-08.md) | 把界面上的中文字面量搬进资源,改变了「包里没有」的证明方式:R8 删得掉 dex 里的串,删 |
| H162 | [H-08](TROUBLESHOOTING-H-08.md) | 用户报「连着 Wi-Fi 却弹『当前不是 Wi-Fi』」:三个解释在代码里分不出来,所以先补 |
| H163 | [H-08](TROUBLESHOOTING-H-08.md) | 底部栏从 2 格加到 3 格:「两格对称」在这两个文件里被当成了常量,写死的地方不止一处 |
| H164 | [H-08](TROUBLESHOOTING-H-08.md) | 音阁段尾那颗「清空」按序号判断:往中间插一段就会让它指到批注段,而清空历史没有二次确认 |
| H165 | [H-08](TROUBLESHOOTING-H-08.md) | 真机取证时把用户的播放历史清掉了:坐标是从上一次 dump 里抄的,而分段条会随选中项横向滚 |
| H166 | [H-08](TROUBLESHOOTING-H-08.md) | 把「与另一端同口径」写进代码之前,先在那台设备上把信号取出来看过:鸿蒙的 NOT_METER |
| H167 | [H-08](TROUBLESHOOTING-H-08.md) | 真机自动取证的四种"看起来是 0 其实不是 0":弹窗遮挡、同名两颗、造不出进程死亡、截图不 |
| H168 | [H-08](TROUBLESHOOTING-H-08.md) | 把「最新」的截断拆掉时才发现:那两道截断一直在替排序垫付成本;拆掉之后一轮是百万次 Simp |
| H169 | [H-08](TROUBLESHOOTING-H-08.md) | Android 的关于页有两份:改了主 flavor 的五语,store 渠道那份覆盖不会跟 |
| H170 | [H-08](TROUBLESHOOTING-H-08.md) | 「清除缓存」清不干净:在途那次写盘会把自己那一份复活 —— 两端各有一道,补法不同 |
| H171 | [H-08](TROUBLESHOOTING-H-08.md) | 新写的法语串里一个裸撇号让 aapt 报 Can not extract resource  |
| H172 | [H-08](TROUBLESHOOTING-H-08.md) | 底部栏「矮」和「靠下」都不是数值调错:两条各自有一个已失效的上游判据在撑着 |
| H173 | [H-08](TROUBLESHOOTING-H-08.md) | 播放条一显示,三个 tab 就全部点不动:那层「只为定位而存在」的容器把整条栏的点击吞了 |
| H174 | [H-08](TROUBLESHOOTING-H-08.md) | 底部栏是一块白磨砂压在水墨界面上:系统材质读的是「应用生效深浅态」,不是我们的 Scheme |
| H175 | [H-08](TROUBLESHOOTING-H-08.md) | 一段注释里的 barFloatingStyle 让构建报出 251 条离奇错误 —— Mar |
| H176 | [H-08](TROUBLESHOOTING-H-08.md) | 悬浮栏的 barWidth 给 '100%' 之后,barSideMargin 那 23vp |
| H177 | [H-08](TROUBLESHOOTING-H-08.md) | 「contentEndOffset 没生效」是取证取错了:手势根本没注入成功 + 单次 du |
| H178 | [H-09](TROUBLESHOOTING-H-09.md) | 「切走之后光晕跳回发现」查了一圈,判据本身不成立:IMMERSIVE 材质上量到的"左端一团 |
| H179 | [H-09](TROUBLESHOOTING-H-09.md) | 观感改动连着两轮被读成「没变化」,第三轮才发现要改的元素根本不是我以为的那个 —— 两条都得 |
| H180 | [H-09](TROUBLESHOOTING-H-09.md) | 播放条「一划就闪退」:欠阻尼弹簧那 0.5% 的过冲,把喂给 padding 的 Dp 变成 |
| H181 | [H-09](TROUBLESHOOTING-H-09.md) | 播放条「怎么划都不动」是两个各自独立的错叠在一起:滚动增量符号反了 + align 被 An |
| H182 | [H-09](TROUBLESHOOTING-H-09.md) | 解包验收的数字错了两成:grep -c 在 dex 里数的是"行",不是命中——而且复跑时发 |
| H183 | [H-09](TROUBLESHOOTING-H-09.md) | 鸿蒙「一路滑到底,播放条刚收进去就自己弹回来」:边界回弹同样走 onDidScroll,而且 |
| H184 | [H-09](TROUBLESHOOTING-H-09.md) | 频道页底部「一小段不透明」:不是播放条的锅,是页面外壳自己把底部避让区铺成了一块与内容同色的 |
| H185 | [H-09](TROUBLESHOOTING-H-09.md) | 给「整行已经可点」的列表行再加第二个点击目标:子节点的 clickable 会把父行的长按吞 |
| H186 | [H-09](TROUBLESHOOTING-H-09.md) | 批量入口的成本要按「最坏那一列」估:全选一列 1994 集,逐条 enqueue 把主线程占 |
| H187 | [H-09](TROUBLESHOOTING-H-09.md) | 鸿蒙:onClick 不跨节点冒泡 —— 子节点挂了它,父行的 onClick 就拿不到那一 |
| H188 | [H-09](TROUBLESHOOTING-H-09.md) | 浮条结构上必然与内容分支平级,于是拿不到 when (val s = state) 里那个  |
| H189 | [H-09](TROUBLESHOOTING-H-09.md) | 「标记已播完」在两端频道页长按菜单不一致:Android 多接了一颗,而它点了确实生效、只是 |
| H190 | [H-09](TROUBLESHOOTING-H-09.md) | 悬浮条的图标触控带盖住了它下面那一行(误按成「全选」),而单帧 dump 会读不到浮条(误判 |
| H191 | [H-09](TROUBLESHOOTING-H-09.md) | 把 Android 的撇号写法抄进鸿蒙的 JSON 资源:非法那型会被构建挡下(但提示指错方 |
| H192 | [H-09](TROUBLESHOOTING-H-09.md) | 浏览列那颗「标记已播完」的主要失效方式不是"看不见",而是根本没写:三端 markPlaye |
| H193 | [H-09](TROUBLESHOOTING-H-09.md) | 解包验收的三种假信号:词形两端不同 → 交叉 grep 报假 0;grep -c 单文件是裸 |
| H194 | [H-09](TROUBLESHOOTING-H-09.md) | 鸿蒙底栏"点了没反应"不是坐标算错,是软键盘把窗口缩了 —— 上一屏留下的输入框会让存下来的 |
| H195 | [H-09](TROUBLESHOOTING-H-09.md) | 装机验收看到"改了没生效",有一半是屏幕上跑的不是刚装的那个包 —— debug 与 rel |
| H196 | [H-10](TROUBLESHOOTING-H-10.md) | 注释里点名的常量压根不存在:浮条与播放条之间的缝一直是 0,而注释读起来像早就留好了 |
| H197 | [H-10](TROUBLESHOOTING-H-10.md) | 两端公式一模一样、缝却差四成:inset 是系统给的量,不是设计量 —— 频道页悬浮胶囊要钳 |
| H198 | [H-10](TROUBLESHOOTING-H-10.md) | 手抄另一端的系统符号:墨迹点阵给的是骨架,粗细与大小必须回到渲染上判 |
| H199 | [H-10](TROUBLESHOOTING-H-10.md) | 应用内更新第一次跑完整流程:失败两样,而第一样不是根因 —— h2 前奏只是掩住了「这条链路 |
| H200 | [H-10](TROUBLESHOOTING-H-10.md) | 「报毒」的真根因在包外面:备案登记的签名公钥 ≠ 打包用的证书 —— 之前那棵搜索树整个在错 |
| H201 | [H-10](TROUBLESHOOTING-H-10.md) | 同意页上出现八个星号: 在 Android 资源里就是两个星号,而 <b> 被 string |
| H202 | [H-10](TROUBLESHOOTING-H-10.md) | 解包验收的三种"假读数":权限名在二进制里 grep 恒为 0、http:// 的落点在 a |
| H203 | [H-10](TROUBLESHOOTING-H-10.md) | 权威文档把私有代码仓写成"GitHub 上公开" —— "要小心泄露"的谨慎假设,倒推成了" |
| H204 | [H-10](TROUBLESHOOTING-H-10.md) | 清 /dist/ 备份时把在架版本的包与符号包当"作废素材"删了 —— 因为 kit zip |
| H205 | [H-10](TROUBLESHOOTING-H-10.md) | 两个 flavor 合并成一份包:合并只能取一侧的功能面,而「取完整版」会把两条敏感权限带进 |
| H206 | [H-10](TROUBLESHOOTING-H-10.md) | 复扫报了九个「0 命中」,而真值是十七个:参数没被拆词,命令拿一整串路径当文件名去 open |
| H207 | [H-10](TROUBLESHOOTING-H-10.md) | 合并后最后一处过期口径不在 docs/ 里,而在官网首页的一行 figcaption:词表没 |
| H208 | [H-10](TROUBLESHOOTING-H-10.md) | 换机后按「构建 → 签名 → 出包」全局跑一遍:双端包全绿,而 macOS 卡在一层全新的门 |
| H209 | [H-11](TROUBLESHOOTING-H-11.md) | macOS 的 universal 包第一次在本机跑通,验收却报「9 个判据词 0 命中 — |
| H210 | [H-11](TROUBLESHOOTING-H-11.md) | 关于页五语通读回来的是「十六整条、一条没截断」,而真问题是少了一整个功能:Android 那 |
| H211 | [H-11](TROUBLESHOOTING-H-11.md) | 缓存那批验收跑成了「四条全绿」,而路上有四次读数是假的:一种新的恒 0、一个错标的对照、一个 |
| H212 | [H-11](TROUBLESHOOTING-H-11.md) | 三条会拉几十 MB 的路径里只两条有蜂窝闸门,而那两份拷贝在「读网络失败往哪边倒」上是相反的 |
| H213 | [H-11](TROUBLESHOOTING-H-11.md) | 逐字稿缓存的撞名不能靠"换成长哈希文件名"来修 —— 那会把用户的全部旧稿一次作废重转 |
| H214 | [H-11](TROUBLESHOOTING-H-11.md) | 「读失败就当没有」和「截断原文件直接写」放在一起,任何一次崩溃都会把空态永久写成你的数据 |
| H215 | [H-11](TROUBLESHOOTING-H-11.md) | 只进页面算一次的数字,拿它当"当前磁盘占用"读,会读到一个永远不变的假值 |
| H216 | [H-11](TROUBLESHOOTING-H-11.md) | 本机(新机)出鸿蒙 release 包:BuildNativeWithNinja 必炸 op |
| H217 | [H-11](TROUBLESHOOTING-H-11.md) | 「界面挂了一条提示」的证据不能是 uiautomator 的 text= —— 它给的是语义 |
| H218 | [H-11](TROUBLESHOOTING-H-11.md) | 视频站的两个接口要的是相反的身份:搜索认「手机浏览器」,取流认「不是 Android」 |
| H219 | [H-11](TROUBLESHOOTING-H-11.md) | 「不带任何头也能播」证明不了头是对的 —— 有一类节点什么都不查 |
| H220 | [H-11](TROUBLESHOOTING-H-11.md) | Media3 1.3.1 默认不发 UA,而工厂设的 UA 会覆盖 DataSpec 自带的 |
| H221 | [H-11](TROUBLESHOOTING-H-11.md) | 鸿蒙播放器报 CONTAINER_ERR 时,先怀疑 HTTP 403 —— 它不会告诉你" |
| H222 | [H-11](TROUBLESHOOTING-H-11.md) | 视频直链约两小时失效:把直链存下来,第二天打开就是「播到一半断」 |
| H223 | [H-11](TROUBLESHOOTING-H-11.md) | macOS:同一份音频存成 .m4s 缓存命中反而必然失败 —— AVFoundation  |
| H224 | [H-11](TROUBLESHOOTING-H-11.md) | Android 搜索框的 placeholder 自己折成两行,光标看着像"两行居中" —— |
| H225 | [H-11](TROUBLESHOOTING-H-11.md) | macOS:URLSession.data(for:) 建出来的任务不回调 URLSessi |
| H226 | [H-11](TROUBLESHOOTING-H-11.md) | 多 P 视频的"时长"在搜索接口里是整条视频的总和,而播放单元是单个 P —— 结果是历史里 |
| H227 | [H-11](TROUBLESHOOTING-H-11.md) | 鸿蒙两处与 Android 的口径漂移:目录闸只写在注释里、起播回落会把请求头丢掉 |
| H228 | [H-11](TROUBLESHOOTING-H-11.md) | 时长更正只改了「正在播的那一份」,队列里那一份还是旧数 —— 快照里 current 112 |
| H229 | [H-11](TROUBLESHOOTING-H-11.md) | 鸿蒙搜索提示的末尾两个字被省略号吃掉 —— TextInput 里 placeholder  |
| H230 | [H-11](TROUBLESHOOTING-H-11.md) | GitHub Releases 会把资产文件名里的非 ASCII 字符删掉 —— 余音-Re |
| H231 | [H-11](TROUBLESHOOTING-H-11.md) | 充电专属视频搜得到、点了却永远播不了(播放条还会切过去) |
| H232 | [H-12](TROUBLESHOOTING-H-12.md) | 切到播不了的一集:播放条与播放页都切走了,耳朵里还是原来那一集 |
| H233 | [H-12](TROUBLESHOOTING-H-12.md) | B 站视频「点击全都播不了」:一次 14 毫秒的传输层秒拒,被"失败不重试"放大成永久死路 |
| H234 | [H-12](TROUBLESHOOTING-H-12.md) | 同版本号重出包:已装 1.0.6 的设备永远不会被提示 —— 而设置里连一个「检查更新」的入 |
| H235 | [H-12](TROUBLESHOOTING-H-12.md) | 断网冷启动后,设置页「检查更新」永远停在「正在检查…」—— 之后点了也白点 |
| H236 | [H-12](TROUBLESHOOTING-H-12.md) | 装了「最新包」还是「这一集播不了」—— view 被风控回 HTTP 412,而它现在要 b |
| H237 | [H-12](TROUBLESHOOTING-H-12.md) | 鸿蒙的 Http.probeCode 探不了直播流 —— request() 要等整个响应体 |
| H238 | [H-12](TROUBLESHOOTING-H-12.md) | HLS 直播在 Android 上有 60 秒时长 —— 界面据此恢复进度条,「直播中」变成 |
| H239 | [H-12](TROUBLESHOOTING-H-12.md) | 鸿蒙的 AVPlayer 对直播拒绝设倍速,而拒绝是走 error 事件的 —— 重试循环里 |
| H240 | [H-12](TROUBLESHOOTING-H-12.md) | iOS 工程四套 .strings 全报 input not found,紧跟一个没有任何参 |
| H241 | [H-12](TROUBLESHOOTING-H-12.md) | B 站关键词搜索掺进与关键词无关的推荐条目 —— 接口是模糊匹配,出口没有相关度闸 |
| H242 | [H-12](TROUBLESHOOTING-H-12.md) | 低饱和主题下,iOS 的行内按钮与 Form 行读成「禁用」 |
| H243 | [H-12](TROUBLESHOOTING-H-12.md) | iOS 播放页的下载钮是唯一一颗无字圆钮;而且删除确认会删到下一集 |
| H244 | [H-12](TROUBLESHOOTING-H-12.md) | iOS 有 20 处中文字面量没有本地化键 —— 四语用户看到的是简中 |
| H245 | [H-12](TROUBLESHOOTING-H-12.md) | iOS 五处交互与另三端不等价(睡眠倒计时 / 倍速显示 / 直播与目录互斥 / 换区不刷新 |
| H246 | [H-12](TROUBLESHOOTING-H-12.md) | 改了翻译却没进 iOS 包 —— 本地化有两份副本;StateView 又用 String  |
| H247 | [H-12](TROUBLESHOOTING-H-12.md) | iOS 冷启动恢复成暂停态时,播放页总时长 0:00 且滑杆满格 |
| H248 | [H-12](TROUBLESHOOTING-H-12.md) | 双击底部 tab 回顶:三端底栏都只上报"换了哪一格",而且"新内容进来看不见" |
| H249 | [H-12](TROUBLESHOOTING-H-12.md) | 桌面卡片点开没反应:回调"没被调用"的真相是它所在的视图根本没建 —— 本机卡在隐私同意门后 |
| H250 | [H-12](TROUBLESHOOTING-H-12.md) | App 与卡片扩展之间没有"通用共享目录" —— macOS ad-hoc 签名用不了 Ap |
| H251 | [H-12](TROUBLESHOOTING-H-12.md) | plutil -extract 把键名里的点当 key path 分隔符 —— 带点的 en |
| H252 | [H-12](TROUBLESHOOTING-H-12.md) | 全默认值的 public struct 已经自动合成 init() —— 再在 extens |
| H253 | [H-12](TROUBLESHOOTING-H-12.md) | 私有订阅源要的是 HTTP Basic 认证 —— 口令只发给"源自己",重试门槛是"两种编 |
| H254 | [H-13](TROUBLESHOOTING-H-13.md) | 同一个播放条在频道 / 队列页比 tab 页矮一档 —— "两态各抬一点"不会消掉页面之间的 |
| H255 | [H-13](TROUBLESHOOTING-H-13.md) | macOS 关掉窗口后点 Dock 图标叫不回来 —— SwiftUI 的 WindowGr |
| H256 | [H-13](TROUBLESHOOTING-H-13.md) | iOS 发现页粘 RSS / 视频链接一律「没有找到」—— looksLikeStream  |
| H257 | [H-13](TROUBLESHOOTING-H-13.md) | 设置里切语言必现「余音没有响应」—— recreate() 和弹窗的窗口在同一帧里被拆 |
| H258 | [H-13](TROUBLESHOOTING-H-13.md) | sherpa-onnx 在 debug 能识别、release 一加载模型就抛 Unsati |
| H259 | [H-13](TROUBLESHOOTING-H-13.md) | 给 Episode 加了字段,搜得到、也播得了,冷启动后新功能入口却消失 —— 每一份扁平快 |
| H260 | [H-13](TROUBLESHOOTING-H-13.md) | iOS 新加一个共享层源文件,编译在视图层报一串 Binding<Subject> —— 它 |
| H261 | [H-13](TROUBLESHOOTING-H-13.md) | Apple 局域网同步落地:CryptoKit 的 Data 切片会 trap;iOS 设置 |
| H262 | [H-13](TROUBLESHOOTING-H-13.md) | 一条 file:// 的 enclosure 让 Android 每次恢复播放都崩一次 —— |
| H263 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙导出逐字稿:分享卡与「另存为」的文件名是按钮文案,不是集名 |
| H264 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙转写整集音频下载失败:「response data exceeds the maximu |
| H265 | [H-13](TROUBLESHOOTING-H-13.md) | 同一网段却「附近没有设备」:AP 只放行一个方向的组播,而 NSD 的解析槽位一卡就不再回来 |
| H266 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙服务卡片既没有封面也没有播放键:四条独立的坑叠在同一张卡上 |
| H267 | [H-13](TROUBLESHOOTING-H-13.md) | 卡片进度像定住了、点播放整张卡"在动"、上一集下一集点不动 |
| H268 | [H-13](TROUBLESHOOTING-H-13.md) | 点桌面卡片先进首页、再跳播放页 |
| H269 | [H-13](TROUBLESHOOTING-H-13.md) | 从卡片进的播放页「返回先回首页」、按键仍整卡动、「继续收听」小字没意义 |
| H270 | [H-13](TROUBLESHOOTING-H-13.md) | @MainActor 类型的默认参数编译不过,而「构建成功」的通知是假的:管道吃掉了退出码 |
| H271 | [H-13](TROUBLESHOOTING-H-13.md) | Android 桌面小组件在 5 列桌面上最宽只能拉到 4 列:maxResizeWidth |
| H272 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙 release 闸门偶发报「最终包里没有模型」: grep -q 提前关管道 + pi |
| H273 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙局域网同步发起方一律报 build context fail.:HKDF 的 spec  |
| H274 | [H-13](TROUBLESHOOTING-H-13.md) | Android 资源串的裸撇号:XML 合法 ≠ aapt2 合法,我自己的校验脚本给了假通 |
| H275 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙同步面板「取消 / 一致,开始同步」点不动:点击区只有文字那一行(46 px) |
| H276 | [H-13](TROUBLESHOOTING-H-13.md) | Android 同网段永远发现不了鸿蒙:mdnssd 收不到组播,一把 MulticastL |
| H277 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙同步面板的「连接」永远灰:状态被当 @Builder 按值参数传了一次 |
| H278 | [H-13](TROUBLESHOOTING-H-13.md) | 配对码每轮都一样:长期身份密钥被当成了会话密钥,注释与文档却在写"每次临时 ECDH" |
| H279 | [H-13](TROUBLESHOOTING-H-13.md) | 鸿蒙同步面板「行距太挤、完成态标题居中」+ Android「关闭」是主色而鸿蒙是灰 |
| H280 | [H-14](TROUBLESHOOTING-H-14.md) | 逐字稿每段「一行铺满、下一行一个字」:尺子 24 字是从没量过的估值,比真机容量多 1 |
| H281 | [H-14](TROUBLESHOOTING-H-14.md) | 尺子改对之后还剩三种「一行铺满 + 下一行几个字」:先加后判、按首条锁宽、上限算错了那一侧 |
| H282 | [H-14](TROUBLESHOOTING-H-14.md) | targetSdk 升到 37(Android 17):平台目录带小版本、AGP 必须 9. |
| H283 | [H-14](TROUBLESHOOTING-H-14.md) | iOS 实时活动「什么都不发生」的三种真相:缺申报键、调用顺序、毫秒混秒 |
| H284 | [H-14](TROUBLESHOOTING-H-14.md) | 鸿蒙交接那一行字停在上一次的形态 —— @Builder 按值收参,build() 重跑了而 |
| H285 | [H-14](TROUBLESHOOTING-H-14.md) | Android 播放条消散「变成稀疏的大方块」—— 矩阵量的是让位盒、画布原点在另一个空间、 |
| H286 | [H-14](TROUBLESHOOTING-H-14.md) | macOS 设置页按钮下的说明文字被截成一行(省略号)—— Button 标签默认按单行排版 |
| H287 | [H-14](TROUBLESHOOTING-H-14.md) | macOS「检查更新」报失败 —— 先把 403 限额、TLS 瞬时失败与"根本没跑到"分开 |
| H288 | [H-14](TROUBLESHOOTING-H-14.md) | 鸿蒙 Symbol 图标用 Image 画会静默空白 —— sys.symbol. 只能由  |
| H289 | [H-14](TROUBLESHOOTING-H-14.md) | macOS「检查更新」总是失败 —— 把「检测」从有配额的 REST 接口挪到 Atom 流 |
| H290 | [H-14](TROUBLESHOOTING-H-14.md) | macOS 设置窗拉不动、局域网同步面板默认高度只有 170 —— SwiftUI 的 Sc |
| H291 | [H-14](TROUBLESHOOTING-H-14.md) | 用启动参数验收功能开关,四项全给 NO 界面却全开 —— NSArgumentDomain  |
| H292 | [H-14](TROUBLESHOOTING-H-14.md) | 从旧版恢复资源时删掉已有麦克风用途文案,资源编译先炸 —— $string:perm_mic |
| H293 | [H-14](TROUBLESHOOTING-H-14.md) | 恢复旧版容器时删掉搜索历史接线,ArkUI 编译报 custom component 缺属性 |
| H294 | [H-14](TROUBLESHOOTING-H-14.md) | 功能开关标题与说明直接显示键名 —— 四键在五语种里缺失 |
| H295 | [H-14](TROUBLESHOOTING-H-14.md) | 把"隐藏完整电台"误做成"删代码删清单" —— 界面门控与包体裁剪是两种需求 |
| H296 | [H-14](TROUBLESHOOTING-H-14.md) | Android 只隐藏电台区块仍会后台拉热门 —— 界面门控必须同时管住 ViewModel |
| H297 | [H-14](TROUBLESHOOTING-H-14.md) | 把上游预编译库里的 /home/runner/ 当成本机路径 —— 审计词必须能指回构建来源 |
| H298 | [H-14](TROUBLESHOOTING-H-14.md) | Skill 返回正文中的审计脚本被调用参数替换 —— 标称"逐字执行"的脚本已经失真 |
| H299 | [H-14](TROUBLESHOOTING-H-14.md) | 语音搜索离开页面、弹层覆盖或应用失活后仍在录音 —— 生命周期信号要独立于 UI 重建 |
| H300 | [H-14](TROUBLESHOOTING-H-14.md) | GitHub Releases 拒绝 .app 扩展名 —— 发布容器格式不能照搬本地文件名 |
| H301 | [H-14](TROUBLESHOOTING-H-14.md) | GitHub Release 大资产上传会因边缘路由与协议不同差一个数量级 —— 先探路再传 |
| H302 | [H-14](TROUBLESHOOTING-H-14.md) | 公开分发仓仓名手误: revert-cast → reverb-cast,旧地址靠重定向续用 |
| H303 | [H-14](TROUBLESHOOTING-H-14.md) | 运行时开关关闭后,旧异步回包仍会写缓存或重新起播 —— 门控必须贯穿请求代次 |
| H304 | [H-14](TROUBLESHOOTING-H-14.md) | 鸿蒙地区已经落盘,当前发现页却仍显示旧地区榜单 —— 留在栈里的页面不会重跑 aboutTo |
| H305 | [H-14](TROUBLESHOOTING-H-14.md) | 鸿蒙开启三方内容后地区请求已是美国,设置行却仍显示中国大陆 —— 选项数组与选中下标必须同代 |
| H306 | [H-14](TROUBLESHOOTING-H-14.md) | 同版本重打的包被自更新按「重出包」判回旧资产 —— 口径改回 versionCode 相同就 |
| H307 | [H-14](TROUBLESHOOTING-H-14.md) | 音阁订阅首行有一列比别的宽 36% —— 封面 intrinsic size 不能进布局,网 |
| H308 | [H-14](TROUBLESHOOTING-H-14.md) | 小宇宙 feed 被 CDN IP 白名单拦成 HTML,客户端却报 111 号解析错 —— |
| H309 | [H-14](TROUBLESHOOTING-H-14.md) | 直播起播几秒就停 —— 1.25× 让 CoreMedia 提前报 DidPlayToThe |
| H310 | [H-15](TROUBLESHOOTING-H-15.md) | 发现页搜索框点一下就失焦 —— 搜索条与正文分支挂在同一视图,分支切换把它整段换掉 |
| H311 | [H-15](TROUBLESHOOTING-H-15.md) | 小宇宙 feed 被 IP ACL 拦截后没有替代源 —— 国内厂商源太封闭,改用 Appl |
| H312 | [H-15](TROUBLESHOOTING-H-15.md) | 华为两次驳回同一版:运行时开关挡不住「包里有」——商店包要按编译期剥离重做 |
| H313 | [H-15](TROUBLESHOOTING-H-15.md) | 装包报 packageInfo is null —— 不是包坏了,是没下完 |
| H314 | [H-15](TROUBLESHOOTING-H-15.md) | 不再向商店提交包后,为审核做的渠道拆分与内容隐藏就成了纯负担 |
| H315 | [H-15](TROUBLESHOOTING-H-15.md) | 播客更新日期英文显示,用户看不懂(issue reverb-cast#1) |
| H316 | [H-15](TROUBLESHOOTING-H-15.md) | macOS 冷启动直接落在「最近搜索」而不是推荐首页 |
| H317 | [H-15](TROUBLESHOOTING-H-15.md) | 第三方转接源把被剔除的 21 档节目内置回来 |
| H318 | [H-15](TROUBLESHOOTING-H-15.md) | 内置精选能播了,从「每日热门」点进去还是"数据源暂不可用" |
| H319 | [H-15](TROUBLESHOOTING-H-15.md) | 1.1.0 release 包检查更新永远说"已是最新版本" |
| H320 | [H-15](TROUBLESHOOTING-H-15.md) | 时雨集 / 洪晃播客等小宇宙源无法看列表与播放 |
| H321 | [H-15](TROUBLESHOOTING-H-15.md) | 两个版本号完全相同的 1.1.1(8)，内容不同（macOS 装错那份 = 换源缺失） |
| H322 | [H-15](TROUBLESHOOTING-H-15.md) | macOS 横向 ScrollView 不响应鼠标滚轮与拖动（继续收听滑不动） |
| H323 | [H-15](TROUBLESHOOTING-H-15.md) | 「独树不成林」显示「数据源暂不可用」——源没挂,是当时网络整体不通 |
| H324 | [H-15](TROUBLESHOOTING-H-15.md) | macOS 选了分类,标签还是「分类 科技」两截并排 |
| H325 | [H-15](TROUBLESHOOTING-H-15.md) | 逐字稿翻译的两个坑:minimalIdentifier 折简繁、translationTas |
| H326 | [H-15](TROUBLESHOOTING-H-15.md) | 语音模型按需下载：判据方向反转、老用户不重下、233 MB 文件怎么挪 |
| H327 | [H-15](TROUBLESHOOTING-H-15.md) | 上传 239 MB release 资产：gh release create 会 unexp |
| H328 | [H-15](TROUBLESHOOTING-H-15.md) | 逐字稿页的图标看着"溢出到第二行"——其实是页内那一排，顶栏本身已经占满 |
| H329 | [H-15](TROUBLESHOOTING-H-15.md) | 「鼓腹而游」从榜单/iTunes 点进去还是"数据源暂不可用"——它是 H318 漏掉的节目 |
| H330 | [H-15](TROUBLESHOOTING-H-15.md) | 鼓腹而游不是孤例：榜单未登记的 xyzfm 源是共性缺口 |
| H331 | [H-15](TROUBLESHOOTING-H-15.md) | 鸿蒙商店档目录开关测试的前提错误 |
| H332 | [H-15](TROUBLESHOOTING-H-15.md) | 音乐页返回箭头偏移，在线弹窗重复导航与播放控件 |
| H333 | [H-15](TROUBLESHOOTING-H-15.md) | 音乐播放条打开播客待播，登录提示不更新 |
| H334 | [H-15](TROUBLESHOOTING-H-15.md) | 音乐切页卡顿，鸿蒙点风格后回到分类或收藏不刷新 |
| H335 | [H-15](TROUBLESHOOTING-H-15.md) | 横滑音乐页时下划线滞后，输入歌单名时键盘遮挡完成按钮 |
| H336 | [H-15](TROUBLESHOOTING-H-15.md) | 鸿蒙发布检查在同一个 HAP 上间歇性漏报 ModelStore |
| H337 | [H-15](TROUBLESHOOTING-H-15.md) | 镜像发布中 releases.json 短暂返回 404 |
| H338 | [H-15](TROUBLESHOOTING-H-15.md) | 冷启动音乐页标题正确但内容停在在线 |
| H339 | [H-15](TROUBLESHOOTING-H-15.md) | 让 iOS 临时入口就地展开播放器 |
| H340 | [H-15](TROUBLESHOOTING-H-15.md) | 在 Android 页面重建后恢复导航草稿与撤销历史 |
| H341 | [H-15](TROUBLESHOOTING-H-15.md) | 在 macOS 主窗口内展开播放器并适配小窗口 |
| H342 | [H-15](TROUBLESHOOTING-H-15.md) | 让 macOS 印谱与导出预览在设置窗口内逐层打开 |
| H343 | [H-15](TROUBLESHOOTING-H-15.md) | 为 iOS 空白追更提供直达发现的操作 |
| H344 | [H-15](TROUBLESHOOTING-H-15.md) | 苹果双端打开播放列表时定位当前曲目 |
| H345 | [H-15](TROUBLESHOOTING-H-15.md) | 在 macOS 首屏展示完整海报和二维码并支持点击放大 |
| H346 | [H-15](TROUBLESHOOTING-H-15.md) | 提高 iOS 音乐搜索提示在浅色与深色下的对比度 |
| H347 | [H-15](TROUBLESHOOTING-H-15.md) | 让 Android 与 iOS 固定入口双击时只滚动当前列表 |
| H348 | [H-15](TROUBLESHOOTING-H-15.md) | 让鸿蒙音乐首页、榜单、歌单和歌词跟随应用字号 |
| H349 | [H-15](TROUBLESHOOTING-H-15.md) | 为 Android 当前歌曲补充可操作的读屏播放状态 |
| H350 | [H-15](TROUBLESHOOTING-H-15.md) | 统一鸿蒙关闭、下滑与系统返回的导航替换层级 |
| H351 | [H-15](TROUBLESHOOTING-H-15.md) | 让 Android 导航编辑器按实测文字宽度排版 |
| H352 | [H-15](TROUBLESHOOTING-H-15.md) | 让 macOS 播放器唱片与操作控件跟随应用主题 |
| H353 | [H-15](TROUBLESHOOTING-H-15.md) | 统一四端快捷打开并把全局重置移到导航编辑器 |
| H354 | [H-15](TROUBLESHOOTING-H-15.md) | 鸿蒙播放器、滚动条与临时入口 |
| H355 | [H-15](TROUBLESHOOTING-H-15.md) | 鸿蒙音阁区分收听时长与听觉足迹 |
| H356 | [H-15](TROUBLESHOOTING-H-15.md) | 鸿蒙设置入口、搜索与快捷面板 |
| H357 | [H-15](TROUBLESHOOTING-H-15.md) | 关闭与撤销期间切歌的队列位置 |
| H358 | [H-15](TROUBLESHOOTING-H-15.md) | 页头字号和从服务卡片关闭播放的返回路径 |
| H359 | [H-15](TROUBLESHOOTING-H-15.md) | 快捷入口的图标、返回键与停用确认 |
| H360 | [H-15](TROUBLESHOOTING-H-15.md) | 暂停状态撤销后进度先归零 |
| H361 | [H-15](TROUBLESHOOTING-H-15.md) | 鸿蒙时间筛选的控件颜色 |
| H362 | [H-15](TROUBLESHOOTING-H-15.md) | macOS 打开 DMG 后未替换应用，手动检查仍显示已是最新 |
| H363 | [H-15](TROUBLESHOOTING-H-15.md) | Mac 的 App 列表出现多个带禁止标志的 Reverb |
| H364 | [H-15](TROUBLESHOOTING-H-15.md) | Android 切换一级页时标题大小和左边距变化 |
| H365 | [H-15](TROUBLESHOOTING-H-15.md) | iOS 音乐标题偏小、macOS 音阁窗口标题横移 |
| H366 | [H-15](TROUBLESHOOTING-H-15.md) | 鸿蒙固定音乐等模块仍显示二级标题，其他首页保留空副标题 |
| H367 | [H-15](TROUBLESHOOTING-H-15.md) | Windows 和 Linux 桌面自动化取到音频但播放时间不动 |
| H368 | [H-15](TROUBLESHOOTING-H-15.md) | Windows 小屏幕任务栏遮挡播放进度 |
| H369 | [H-15](TROUBLESHOOTING-H-15.md) | Windows 11 ARM 开始菜单抢占桌面测试焦点 |
| H370 | [H-15](TROUBLESHOOTING-H-15.md) | Windows 和 Linux 桌面预览读取大 RSS 失败 |
| H371 | [H-15](TROUBLESHOOTING-H-15.md) | 桌面预览备份的电台与印记无法和 Mac 互通 |
| H372 | [H-15](TROUBLESHOOTING-H-15.md) | 桌面预览离线时更新检查过于频繁 |
| H373 | [H-15](TROUBLESHOOTING-H-15.md) | 桌面预览升版误改 WebView2 版本与新窗口初始化类型错误 |
| H374 | [H-15](TROUBLESHOOTING-H-15.md) | 无输出设备的云机无法创建 Windows 音频输出，Linux 首读进度可能为零 |
| H375 | [H-15](TROUBLESHOOTING-H-15.md) | 用真实媒体时钟验证歌词和连播 |
| H376 | [H-15](TROUBLESHOOTING-H-15.md) | 手机确认后网易云仍未登录，B 站投稿返回 412 |
| H377 | [H-15](TROUBLESHOOTING-H-15.md) | 切歌后音频继续但歌词浮层消失 |
| H378 | [H-15](TROUBLESHOOTING-H-15.md) | 桌面设置窗打不开、播放器入场尺寸漂移 |
