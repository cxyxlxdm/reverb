# 更新日志 / Changelog

余音 · Reverb 的版本变更记录,四端(Android / HarmonyOS / macOS / iOS)共用一套版本号节奏。
以用户可见的变化为主,每版末尾附**工程要点**(只影响开发与发布流程的部分)。

**发版时的动作**:在此追加一节。本文件是对外版本说明的**唯一上游**(硬规矩 19):
先定这里,再同步到各分发渠道的本地发布文案(发布资料不入版本控制)。

---

## 未发布

- Android 和 iOS 音阁的订阅改用叠放封面，视频保留播放屏幕。菜单行尾统一显示轻箭头。
- 鸿蒙长批注输入框随正文增长至半屏。离开时在本机保留草稿、单集和原时间，保存或清空后移除。
- Android 在逐字稿顶部标明来源和高亮方式。有词级时间时可临时切换逐词或逐句，旧缓存保留原文。
- 鸿蒙拖动进度时在手指上方预览时间和已加载的章名，起点和终点自动避让。
- iOS 播放页读屏能区分收藏与取消收藏，也会读出当前印记及其含义。
- iOS 播放页的章节入口可整行点按，显示当前章序号，长标题可换行。
- Android 待播可一键移到最前、拖柄排序和撤销移除。更多菜单及辅助操作保留上下移动。
- iOS 的下一集按钮会读出确定的下一集标题，随机播放时省略。播放到末尾时给出原因。
- Android 和鸿蒙追更在向下浏览时保留当前单集的位置，点页头的新增数可回到最新内容。
- Android 节目详情把订阅放在作者名下，长作者名或大字时单独成行。简介收成两行，首屏可直接选集。
- iOS 最近搜索支持读出要删除的词，删除后移到下一条，末行回到搜索框。修复点输入框只弹出键盘的问题。
- Android 发现榜单可直接切换地区或恢复跟随设备。加载中保留旧榜单的地区，节目和来源一起更新。
- Android 发现页固定「全部分类」入口。点分类即可切换，排序支持长按拖动和上移、下移按钮。
- Android 和鸿蒙底栏标签改为 12 号中等字重。选中图标改为实心，长译名换行时底栏随之增高。
- Android 和鸿蒙的底栏、播放条两侧留出一致间距，窄屏自动收窄，Android 图标与点按分界对齐。
- Android 首次试听标出 32 秒和离线可用。听完后自动收起，可在设置的「关于」下找到使用帮助并重听。
- Android 和 iOS 的「已下载」先展开文件大小与移除菜单。选择移除后仍需确认。
- Android 听觉足迹空页说明播放中随时可以盖章，提示和实际按钮共用名称。
- Android 和鸿蒙批注空页直接提示在播放页点「批注」，按钮名称和读屏名称保持一致。
- Mac 单集行用复选框和底色表示多选，用声波表示播放，用「已听完」标出已播完的单集。
- Mac 播放条悬停显示目标时间和可用章节。拖动保留原点，松开跳播，按 Esc 取消。
- Mac 音阁在宽窗显示可折叠侧栏，窄窗使用下拉目录。切换布局保留当前选项。
- Mac 发现、追更、音阁各自保留频道和滚动位置。再次点击当前栏目回到该栏首页。
- Mac 主窗口最小可缩至 760 × 560 点，窄窗将刷新和随心听收进「更多」，短窗缩小播放条。
- iOS 锁屏实时活动扩大播放键，只有能切集时才显示对应按钮。直播隐藏切集和时间轴。
- iOS 灵动岛收起时显示播放进度、波形或暂停状态。点按打开播放页，展开后可直接播放或暂停。移除重复的计时读数。
- iOS 小号「继续收听」组件优先显示两行单集标题和剩余时长，中号保留封面与频道名。最后一分钟按秒显示。
- Android 叠加系统大字和应用字号后，页头、迷你播放条和底部导航随文字增高。长译名换行，追更筛选自动折行。
- Android 逐字稿识别时显示「识别中」。临时句用次正文色和点状下划线，定稿时保留行距与缩进。
- iOS 宣纸使用暖色内容底，纯白采用白底与冷灰分隔线。设置中的主题选择页可预览四种外观。
- iOS 和 macOS 青瓷色随深浅外观变化。频道链接、逐字稿已读词在暗色背景上使用浅青色，订阅按钮保留深色底。
- Android 和鸿蒙的时长与章节时间改用正文色，当前章节用竖线和粗体标明，选中的分类也加粗。
- Android 和鸿蒙把实心按钮底色与强调文字分开，浅色竹青按钮改用深绿配白字，保留原竹青色样。
- iOS 和 macOS 的「同步与接着听」在配对前说明连接条件。对方暂停、收听直播或关闭页面时会显示原因，仅可主动接手正在播放的播客。
- Android 恢复备份时会识别误选的 OPML。确认切换并同意导入后才读取节目，无法识别的文件可重新选择。
- Android 和 iOS 的备份入口先选用途。换手机可迁移资料和设置，离线音频不在备份中。OPML 只交换订阅。
- Android 没有离线文件时显示「暂无下载」，有文件时显示集数和大小。清理只删除确认时列出的音频，待下载链接保留。
- Android 的真实频谱移到「外观与语言 → 播放页外观」。先看静态预览，选择继续才申请录音权限，拒绝后仍可使用默认波形。
- Android 将逐字稿开关明确为「本机转写」，关闭后仍可查看节目原稿。转写语言可独立选普通话、英语、日语、韩语或粤语。
- Android 投放面板的「完成」只收起面板。停止投放后会告诉你手机是否在播放，设备未确认时可以重试。
- iOS 直播电台在「我的电台」为空时可直接添加直播地址。热门和搜索分别提供重试，目录连不上时保留手动添加入口。
- iOS 设置在「第三方服务」显示哔哩哔哩关联状态，和音阁来源页共用账号管理。收听播客无需登录。
- iOS 在线音乐点风格即替换当前关键词，手动编辑清除风格选中状态，结果页标明搜索词。
- iOS 首次添加到歌单时自动聚焦名称，输入同名歌单可直接选用，创建时保留其他勾选。
- iOS 的批注、逐字稿和播放器在一小时后都使用时、分、秒，辅助功能朗读完整单位。
- iOS 对不足一分钟的正时长显示「不足 1 分钟」。频道统计、节目详情和短单集采用相同口径。
- Android 从侧栏点累计收听，可查看总时长及频道明细。详情补充倍速、合并记录及历史估算说明。
- Android 和 iOS 音阁在批注和内容来源之间留出间距，下载、待播和批注有内容时显示数量。
- iOS 盖章后点「查看足迹」，可从播放页直接查看刚留下的印记。
- Android 和 iOS 写批注时标明落笔时间，盖章前显示已有印记。盖章后可在 6 秒内撤销换章并恢复原来的时间和次序。
- iOS 音阁的批注时间码用于回听，点正文即可修改文字。保留原来的时间和删除确认。
- Android 在下载离线语音或翻译模型之前显示用途、下载量和建议预留空间。首次翻译只提示当前方向，可单独重试或移除。
- 鸿蒙逐字稿增加「专注阅读」。进入后隐藏完整控制区，保留标题、播放和进度，退出时保留阅读位置。
- iOS 逐字稿正文支持选字复制。点左侧带播放符号的时间码可跳播，选字期间暂停跟随并禁用跳播。
- Android 点逐字稿跳播时，目标句短暂亮起。连续跳转后仍可一步回到第一次跳转前的位置。
- Android 逐字稿用粗体和左侧短线标出正在听的句子，搜索命中有金色底、下划线和当前序号。
- Android 直播电台连接或重连时可取消，手动重连重新起效。电台不再显示点播进度和跳秒。
- Android 和鸿蒙播放页可在「更多」切换底栏的待播和盖章。鸿蒙把倍速、睡眠移到进度条附近，分享与保存图片共用预览。
- iOS 播放页按屏幕高度调整封面。主播放键滚出可见区域时，底部播放条仍能暂停和继续。
- iOS 在封面下方增加简介和逐字稿入口。从下方工具区再次打开同一集，可继续阅读。
- Android 播放页顶栏集中显示收起、输出设备和更多。倍速、睡眠与收藏移到进度条上方，搜索放进逐字稿。
- Android 播放页可直接点「封面」「简介」「逐字稿」，也可以左右滑动。
- iOS 播客误切集后，6 秒内可点「返回」回到切换前的位置。原先暂停的单集仍保持暂停。
- iOS 音阁和播放器弹层使用同一个待播列表。排序、移除、清空范围一致，清空只影响手动添加的单集。
- Android 待播空页列出节目详情加号和长按两种操作。单集、批量操作及提示统一为「加入待播」。清空仅影响手动添加的单集。
- iOS 直播迷你条可显示两行台名。断流时原位显示重连状态，播放和待播按钮保持不动。
- iOS 和鸿蒙迷你条点封面或单集标题展开播放页，点带箭头的节目名或长按封面进入频道。iOS 长按标题仍可关闭播放器。
- Android 和鸿蒙迷你播放条收起时保留播放或暂停、待播。按钮有独立点击区域，待播始终靠右。
- 鸿蒙追更的近期日期缩短为今天或星期，本年省略年份，时长靠右，读屏仍朗读完整日期。
- Android 和鸿蒙追更支持未听及按节目筛选，点「全部」恢复。新订阅的存档不会算作本次新增。
- Android 追更显示成功数、失败节目和上次成功更新时间。某档暂时无法访问时仍可查看缓存，并能单独重试失败项。
- Android 节目详情页为长标题保留两行，尾部的上、中、下集标记保持可见。点时间右侧的加号可加入待播，下载操作收进更多。
- Android 单集封面的播放和暂停图标改用深色圆底，封面空白或加载失败时只显示一个操作图标。
- Android 单集发布日期跟随界面语言，跨时区按本机日历显示。日期无效时只保留时长。
- Android 节目详情将单集数标为「当前收录」，避免把订阅源列出的部分节目当作全部往期。
- Android 节目详情加载时延续上页标题和允许显示的缓存封面。暂时取不到单集时仍显示节目信息与重试按钮。
- 鸿蒙首页预览最新三集，点「全部更新」进入追更。从两个入口播放都沿用追更的完整队列和播放模式。
- 鸿蒙商店版「粘贴 rss 地址」下说明如何从节目官网复制链接。已有订阅时，继续收听排在最新更新前。
- Android 搜索框下保留语音失败原因，可重新录音、转到设置或继续输入。拒绝后再次点麦克风不再反复弹窗。
- Android 搜索区分无匹配、目录暂时不可用和地址无法解析。保留输入，可清除筛选、重试或编辑地址。
- Android 和 iOS 用「随心听」表示播客连播，「直播电台」表示广播。设置、读屏、隐私说明和关于页同步更新。
- Android 发现页的「随心听」带播放图标，开始后直接显示播客标题、「换一集」和「结束」。
- Android 发现页缩短搜索提示。聚焦后按来源显示链接类型，点「粘贴」可先检查内容再搜索。
- Android 列表内容在底栏上沿渐隐，黑白封面与文字滚动时不再穿过标签。
- iOS 的广播标签、页面标题与设置项统一称为「直播电台」，与 Android 一致。
- **Android 侧栏外观**显示当前偏好和实际配色。点外观可选四种主题，快捷切换后可在侧栏内切回原选择。
- **Android 侧栏**把累计收听、听觉足迹、设置和主题排在一起，点累计收听可直接查看各个节目的收听时长。
- **iPhone 首次使用**选择「暂不同意」可留在本地说明页，随后重读政策或重新选择。关闭再打开仍需同意。
- **iPhone 首次打开**先说明本机数据、联网时机与可选功能，各项服务可展开阅读。重新征求同意时，播放恢复和订阅巡检也会等待你的选择。
- **Android 设置**按收听、偏好、数据和支持分组，右上角可搜索设置。首页直接开关更新提醒、查看倍速和存储占用。播放控制可直接选择六档倍速，下载与存储可分别管理离线文件、缓存、模型和历史。
- **Android 直播电台**合并为一个开关，开启即可搜索、收听和管理广播电台。关闭会保留已保存的电台，不影响播客「随心听」的随机或情境连播。
- **Android 单集列表**点封面或单集标题可播放、暂停，点带箭头的节目名进入节目详情。长按仍可打开单集菜单。
- **Android 与鸿蒙配色**保留青瓷等四套配色的装饰色，加深浅色背景上的文字和实心按钮，改善分类标签与辅助文字的可读性。
- **iPhone 和 Mac 局域网同步**在确认前提示哪些删除会同步。完成后可展开查看本机各类资料的新增、更新和移除数量。
- **Android 管理缓存**按类别显示占用和预计释放空间。逐字稿与译文默认保留，勾选删除时会再次确认。
- **Android 和 iPhone 播放历史**支持只清已听完的单集，清理全部历史时默认保留未听完的续播点。关闭保留会显示将删除的进度数量。
- **Android 备份资料与设置**在选择和完成时列出备份范围。下载只保存链接，恢复后可在「音阁 → 下载」逐集重新获取，不会自动消耗流量下载音频。
- **Android 逐字稿**翻阅时不再自动跳回。点句或按搜索结果跳播，6 秒内可以回到第一次跳转前的位置。
- **iPhone 逐字稿**翻阅旧句、选字和搜索时留在阅读处，点「回到正在听」才重新跟随。修复已生成的稿件输入关键词后搜索结果不更新。
- **Android 分享此刻**先预览，再选「保存图片」或「分享图片」。取消预览不会写入相册。
- **Android 和 iPhone 播放页**将快退、快进移到播放键两侧，按设置显示秒数。切集键移到两端。
- **四端待播**分开显示当前单集、手动待播和后续播放。手动队列播完后可以继续听来源列表，也可选择本集结束后停止。
- **iPhone 播放失败时**，迷你播放条会提示原因，读屏可识别「重新加载音频」。
- **Android 和 iPhone 迷你播放条**将关闭移到长按和播放页「更多」菜单，误关后可撤销。窄屏优先显示标题、播放和待播。
- **空追更页**可直接发现节目或导入订阅（Android），鸿蒙商店版可直接粘贴 RSS 地址。
- **Android 音阁**右上角可直接进入设置。点水纹卡查看收听时长，点远山卡查看听觉足迹。放大字体时两张卡可上下排列。

## 1.1.10（2026-12-26 发布 · 私人曲库与在线音乐）

### 变更

- **iPhone 音阁改为竖排菜单**（iOS 构建 21）。订阅、收藏、下载、待播、历史、批注、哔哩哔哩和音乐各占一行，点整行进入子页，从屏幕左缘右滑即可返回。音乐页内仍可横滑切换「在线」「本地」「我的音乐」。
- **在音阁听音乐**（四端）。打开「音阁 → 音乐」，导入本地音频和同名 LRC 歌词，无需登录即可离线收听。支持按曲名或歌手搜索、顺序播放、单曲循环和随机播放。
- **在线听歌**。四端都支持免登录搜索和播放 Audius 公开曲目。鸿蒙默认关闭，需在「设置 → 功能开关」勾选「在线音乐 · Audius」。Android 关闭「三方内容」时仅显示本地曲库和我的音乐。
- **网易云音乐**（Android、macOS、iOS）。可搜索歌曲、粘贴单曲或歌单完整链接，使用余音播放器收听，支持后台播放与系统切歌。可扫码登录，能否完整播放取决于平台提供的曲目、地区和账号权益。仅有试听片段的歌曲不会按整曲播放。
- **一首歌可同时加入多个歌单**。点爱心收藏，点歌曲右侧的「⋮」查看已有歌单和歌曲数。可勾选、取消勾选或新建歌单，点「完成」一次保存，关闭面板则放弃修改。支持将本地与在线歌曲放进同一个歌单。
- **我的音乐**。集中查看收藏、歌单、当前播放列表和最近播放的 200 首不同歌曲。清空播放历史会保留收藏和歌单。音乐的播放队列和历史与播客分开。
- **横滑切换**。启用在线音乐后，依次显示「在线」「本地」「我的音乐」。页签下划线随页面一起移动，在线来源各自保留搜索内容。macOS 修正了横滑停在半页、标题与内容错位及页签残留蓝框的问题。
- **移除 Spotify 账号关联**（四端）。不再显示相关收藏节目、动态和搜索入口。升级后清理本机保存的旧授权和偏好，不影响普通 RSS 订阅和播客收听记录。

### 隐私与工程要点

- 音乐收藏、歌单和播放历史仅保存在本机，不纳入手动备份和局域网同步。在线歌曲保存来源标识与显示信息，不把临时播放地址写入历史。网易云登录凭据仅保存在本机，不随备份导出。
- 更新五语种隐私说明、官网和功能文档。Android、macOS、iOS 隐私确认版本更新至 20，鸿蒙更新至 18。升级后会再次显示隐私确认页。

---

## 1.1.9（2026-12-23 发布 · B 站内容分页与 Spotify 账号关联）

### 变更

- **B 站账号关联内容扩充**（四端）：
  - 「最新动态」不再只拉第一页：按 `offset` 游标继续翻页直到没有更多，追加时按单集 id 去重，遇到空页停止续页；失败时保留已有列表并显示「重试」，不把失败当成没有更多。
  - 「我的关注」按 `pn` 每页 50 人继续翻页，直到拿满账号的 `total`；UP 主投稿页按 `pn` 每页 30 条续页。
  - 列表底部进入视野自动加载下一页，底部显示加载中 / 没有更多 / 重试；UP 主投稿首次加载失败也显示「重试」，不再误显示为「暂时没有投稿」。
- **新增 Spotify 账号关联**（四端，可选）：
  - 音阁在电台与哔哩哔哩之后新增「Spotify」段；设置 → 账号关联新增「关联 Spotify 账号」。鸿蒙端「Spotify」入口受功能开关 `spotify_enabled` 控制，**默认不勾选**（与哔哩哔哩一致），手动勾选后音阁才显示；其余三端直接显示。
  - 授权走 OAuth 2.0 授权码 + PKCE（公开客户端，无 secret，回调 `reverb-spotify://callback`，scope `user-library-read user-read-private`），在系统浏览器完成授权后回到应用。
  - 不内置 Client ID：需在面板填写自己在 Spotify 开发者后台创建的应用 Client ID（只存本机 `spotify_client_id`，退出登录不丢），或构建期内置。
  - 登录后提供「最新动态 / 收藏节目 / 搜索」三个标签：最新动态并发取收藏节目各最近 2 集，按发行日期倒序合并；收藏节目与搜索支持翻页；点节目进入单集列表，点单集交给系统打开 Spotify（Spotify Web API 不提供完整音频流，应用内不播放）。
  - 授权令牌只存本机 `spotify_auth.json`，不进入备份、导出或日志，退出登录即删除，只发给 `accounts.spotify.com` / `api.spotify.com`；日志只记账号昵称与数字标识。
  - 隐私同意页新增 Spotify 账号关联段，四端同意版本 +1（Android / HarmonyOS 14 → 15，macOS / iOS 15 → 16）。

### 工程要点

- 四端版本号升到 1.1.9，构建号 Android 25 / HarmonyOS 1000022 / macOS 21 / iOS 19。
- 改动文件：Android `data/remote/BilibiliSource.kt`、`ui/screens/BilibiliFollowScreen.kt`、`data/local/SpotifyAuthStore.kt`（新）、`data/remote/SpotifySource.kt`（新）、`ui/screens/SpotifyScreen.kt`（新）、`ui/screens/LibraryScreen.kt`、`ui/screens/PrivacyConsentScreen.kt`、`MainActivity.kt`、`ReverbApp.kt`、`ReverbRoot.kt`、`AndroidManifest.xml`（`reverb-spotify` 深链）、`data/remote/PodcastRepository.kt`、`data/local/SettingsStore.kt`、五语种 `strings.xml`；HarmonyOS `net/BilibiliSource.ets`、`view/BilibiliPanel.ets`、`store/SpotifyAuthStore.ets`（新）、`net/SpotifySource.ets`（新）、`view/SpotifyPanel.ets`（新）、`view/LibraryPage.ets`、`view/SettingsPage.ets`、`view/PrivacyConsentPage.ets`、`store/SettingsStore.ets`（`spotifyEnabled` 默认 false）、`entryability/EntryAbility.ets`、`pages/Index.ets`、`module.json5`（深链）、`net/PodcastRepository.ets`、五语种 `string.json`；macOS / iOS `Data/BilibiliSource.swift`、`UI/BilibiliFollowSheet.swift`、`Data/SpotifyAuthStore.swift`（新）、`Data/SpotifySource.swift`（新）、`UI/SpotifyFollowSheet.swift`（新）、`UI/LibraryView.swift`、`UI/SettingsView.swift`、`UI/PrivacyConsentView.swift`、`Data/PodcastRepository.swift`、`Data/Stores.swift`、两端四语种 `Localizable.strings`、iOS `project.pbxproj`。
- 新增单测：Android `SpotifySourceTest`（RFC 7636 向量、授权 URL、回调解析）、`BilibiliSourceTest` 分页用例；HarmonyOS `SpotifySource.test.ets`（SHA-256 向量、PKCE、授权 URL、回调解析）。
- 验证：Android `:app:testDebugUnitTest` 全过（Spotify 3 项 / B 站 12 项）且 `:app:assembleRelease` 出包；HarmonyOS `hvigorw test` 编译通过且新单测 4 项全过（既有 `ContentGate.test.ets:33` 失败与本次改动无关）、`assembleHap` release 成功；macOS `swift build` 与 `swift test` 152 项全过；iOS `ios/build-ios.sh` 编译门全过（版本 1.1.9(19)）；`tools/check-l10n.py` PASS。
- 真机验收（2026-12-23，Pixel 3 `8CBX1LP64` 与鸿蒙 `9CN0224A08003297`）：
  - Android：release 包覆盖安装到 1.1.8.2（数据保留），升级后弹出隐私同意页并含 Spotify 段落；音阁菜单出现「Spotify」（在电台下方）；空 Client ID 点授权提示失败，填测试 Client ID 后拉起 Chrome 到 `accounts.spotify.com/authorize`（URL 含 scope / response_type=code / redirect_uri）；`reverb-spotify://callback?error=access_denied&state=fake` 深链回到应用并停在 Spotify 面板报授权失败；B 站「最新动态」滚动触发 `following feed count=20 hasMore=true offset=…` 多页，「我的关注」`pn=1..9`（最后一页 38 条）拿满 438 人，UP 投稿 `pn=1/2` 各 30 条后遇 412 风控保留列表并在底部显示「重试」，断网打开 UP 页显示居中「重试」，恢复网络点击后加载成功。
  - HarmonyOS：debug hap 覆盖安装，隐私同意页含 Spotify 段落；音阁默认 6 项无 Spotify，功能开关 5 项中 Spotify 默认未勾选，手动勾选后音阁出现「Spotify」；面板含 Client ID 输入与授权按钮，空 ID 报失败，填测试 ID 后拉起浏览器到 `accounts.spotify.com`；`aa start -U reverb-spotify://callback?…` 深链回到 Spotify 面板并报失败。
  - 真机验收发现并修复一处缺陷：三端 `fetchUpVideos` 把失败吞成空列表，导致 UP 投稿续页失败被当成「没有更多」且无重试；改为失败返回 null、区分空页与失败，首次与续页失败都保留已有内容并给重试。
- 未验：Spotify 真实 Client ID 的完整授权回调换 token 与已登录三标签数据（需真实账号）；macOS / iOS 仅过编译与单测，未跑界面。

---

## 1.1.8.2（2026-12-22 发布 · Android 抽屉手势修复）

### 变更

- **修复 Android 1.1.8.1 侧边抽屉划不出来的问题**：主界面横向右滑恢复拉出抽屉，短距离回弹与左滑收起正常；向上滑动列表（含带右偏的上滑）仍然只滚动列表，不会误拉抽屉。
- 本版仅更新 Android；HarmonyOS、macOS 与 iOS 保留 1.1.8 的安装包与版本号。

### 工程要点

- Android `versionCode` 从 23 升至 24，`versionName` 为 1.1.8.2。
- 1.1.8.1 的回归有三处：`awaitHorizontalDrawerGestures` 外层与块内各调用一次 `awaitFirstDown`，每次起手被吞掉一次按下；判轴循环只以 `isRejected()` 为退出条件，没有任何路径走到拖动分支（挂载抽屉的代码成了死代码）；`DrawerDragDetector.observe` 在越过 touchSlop 之前就按 0.25 角度逐帧拒绝，起手几像素的纵向抖动就会判死整次手势。
- 本次将 `DrawerDragDetector` 改为 Pending → Accepted / Rejected 状态机：越过 slop 前只累积位移，横向越 slop 且纵向在容差内才 Accepted；纵向先越 slop、左滑、回撤半条 slop 或 Accepted 后明显转纵向则 Rejected。`ReverbRoot.kt` 改由包装器直接传入起手事件，判轴回到 Initial 阶段并在确认后 consume，不再由子组件消费状态否决抽屉手势。
- 更新 `DrawerDragDetectorTest` 覆盖状态机与上述回归；Pixel 3 真机验证 release 包：右滑可拉出、分类条上起手可拉出、斜向右滑可拉出、短距离右滑回弹、上滑带右偏只滚动列表、左滑可收起。
- 发布产物经签名校验与解包审计；语音识别及翻译模型仍按需下载。APK SHA-256：`431b0a37fe01a38a5699c8e38c09982b5cf505cd4ed1441028d91958f915dd70`。

---

## 1.1.8.1（2026-12-21 发布 · Android 抽屉手势防误触）

### 变更

- **Android 向上滑动不再容易误拉侧边抽屉**：结合起手方向、初始位移与触摸阈值判定抽屉手势。纵向占主导或明显回拖时，将触摸交还列表；正常右滑仍可打开抽屉。
- 本版仅更新 Android；HarmonyOS、macOS 与 iOS 保留 1.1.8 的安装包与版本号。

### 工程要点

- Android `versionCode` 从 22 升至 23，`versionName` 为 1.1.8.1。新增 `DrawerGesture.kt`，由 `ReverbRoot.kt` 在确认抽屉手势前观察指针事件，并在已认领的拖动中检查轴向变化。
- 新增 `DrawerDragDetectorTest`；Android JVM 单测及 release 编译通过。Pixel 3 真机验证普通上滑、右偏上滑时列表实际滚动而抽屉未展开；模拟器另外验证慢速右偏上滑未误展开，并通过进程内注入触摸事件验证正常右滑可展开抽屉。
- 发布产物经签名校验与解包审计；语音识别及翻译模型仍按需下载。APK SHA-256：`0f6188621d183e6fbc878365797c5d615380e507463a27a48e24ca4bc0320a2a`。

---

## 1.1.8（2026-12-20 发布 · 抽屉手势统一与 HarmonyOS 商店上架档）

### 变更

- **侧边抽屉手势统一**（Android / HarmonyOS）：
  - 主界面横向任意位置向右滑都能拉出侧边栏（底栏那一条仍留给 tab 切换）；Android 此前只支持左侧约 38% 区域，靠右一点就拉不出来。
  - 侧边栏打开后向左滑过抽屉宽度约 12%（约 36–45dp / vp）即可收起，不再需要拖到 65% 以上；拉开与收起阈值两端一致（拉开 35%，收起 12%）。
- **HarmonyOS 端按华为应用商店上架要求精简**（仅 HarmonyOS）：
  - 发现页不再提供分类榜、推荐订阅与随机电台，也不能按关键词搜索播客或单集，只支持手动粘贴 RSS 地址（功能仍兼容粘贴 B 站链接 / BV 号，界面文案不再体现）。
  - 搜索框提示改为「粘贴 rss 地址」，输入关键词时提示「仅支持粘贴 rss 地址」。
  - 音阁去掉「电台」入口；「哔哩哔哩」入口改为功能开关控制，默认不勾选，手动勾选后才显示。
  - 功能开关去掉「电台」与「三方内容」，保留逐字稿 / 投播 / 局域网同步，并新增「哔哩哔哩」。
  - 关于页、开源许可页与引导文案同步精简，不再出现 B 站相关表述。

### 工程要点

- 四端版本号升到 1.1.8，构建号 +1（Android 22 / HarmonyOS 1000021 / macOS 20 / iOS 18）。
- 代码改动：Android `ReverbRoot.kt`（抽屉起手区全屏化、收起阈值 0.65 → 0.88）、HarmonyOS `Index.ets`（同口径）、`DiscoverPage.ets` / `LibraryPage.ets` / `SettingsPage.ets` / `LicensesPage.ets` / `SettingsStore.ets` / `Features.ets`（商店档减法与哔哩哔哩开关）、五语种 `string.json`；iOS / macOS 仅版本号变化。
- 验证：Android 真机（`8CBX1LP64`）从右侧 x≈700 横滑拉出抽屉、左滑 150px 收起、点击搜索框仍正常；HarmonyOS 真机同样验证（整屏起手、左滑约 150px 收起）；Android `:app:testDebugUnitTest` 与 `:app:compileReleaseKotlin` 通过；四端 release 包解包核对版本号与包内容。

---

## 1.1.7.2（2026-12-19 发布 · 发现页头部与侧边栏整理）

### 变更

- **发现页顶部只留「发现」二字**（四端）：与追更 / 音阁同形，不再把「余音 + 余音绕梁，隽永悠长」放在发现页页头。
- **品牌挪到侧边栏顶部**（Android / HarmonyOS）：抽屉抬头显示「余音」+「余音绕梁，隽永悠长」，分割线放在标语与「累计收听」之间；原「累计收听」统计头保留。iOS / macOS 没有侧边栏，品牌与标语留在「关于余音」页，发现页页头同步改为「发现」。
- **侧边栏与音阁菜单去掉右侧 `>` 箭头**（Android / HarmonyOS）：整行可点，图标与文字已表明是入口；侧边栏所有图标统一为 36dp 圆角底 + 20dp 图标、左缘对齐；累计收听与听觉足迹之间的间距与其他菜单项统一（24dp）。
- **页头金线与内容间距收紧**（Android）：发现 / 追更 / 音阁顶部标题下的金色短线不再为副标题预留空行，与下方内容的间距由约 40dp 收到 8dp。
- **侧边抽屉手势调整**（HarmonyOS）：向右横滑起手区由屏宽 38% 扩到整屏横向区域（底栏那一条仍留给 tab 切换），靠右也能拉出侧边栏；侧边栏打开后向左拖动只需滑过抽屉宽度约 12%（约 36–45vp）即可收起，不再需要拖到 65% 以上。
- **HarmonyOS 端按华为应用商店上架要求做减法**（仅 HarmonyOS，`Features.CATALOG=false`）：发现页去掉分类榜、推荐订阅与随机电台，不提供关键词搜索节目与单集搜索，只能手动粘贴 RSS 地址或 B 站链接（功能仍兼容 B 站链接，但界面文案不再提及）；搜索框提示改为「粘贴 rss 地址」，输入关键词时提示「仅支持粘贴 rss 地址」。音阁菜单去掉「电台」入口；功能开关去掉「电台」与「三方内容」，新增「哔哩哔哩」（默认不勾选，只有手动勾选后音阁才显示「哔哩哔哩」入口），其余为逐字稿 / 投播 / 局域网同步；关于页、许可页、引导文案同步改写并去掉 B 站相关表述。

### 工程要点

- 四端版本号升到 1.1.7.2，构建号 +1（Android 21 / HarmonyOS 1000020 / macOS 19 / iOS 17）。
- 代码改动：Android `ReverbRoot.kt` / `DiscoverScreen.kt` / `LibraryScreen.kt` / `Widgets.kt`、HarmonyOS `Index.ets` / `DiscoverPage.ets` / `LibraryPage.ets` / `Features.ets` / `SettingsPage.ets` / `LicensesPage.ets`、iOS / macOS `DiscoverView.swift`；无数据格式与接口变更。
- 验证：Android 真机截图（发现页页头、抽屉品牌 / 分割线 / 图标 / 无箭头 / 菜单项等距、三页页头金线间距、音阁无箭头），四端构建门重跑。HarmonyOS 真机验证商店档：发现页无分类 / 推荐 / 电台，搜索框新 hint「粘贴 rss 地址」与关键词拒绝提示「仅支持粘贴 rss 地址」，RSS 与 B 站链接可添加，音阁默认 6 项无电台 / 无哔哩哔哩，功能开关 4 项且哔哩哔哩默认未勾选，勾选后音阁出现并打开哔哩哔哩面板、取消后隐藏，重启后开关状态保持；关于页与许可页新文案截图确认；抽屉从右侧（x≈800）横滑可拉出，打开后左滑约 150px 即收起，轻点搜索框仍正常；release 包解包核对新文案在场、无 `import_recommended` / `addMoreFooter`，含 `bilibili_enabled` / `set_bilibili`。

---

## 1.1.7.1（2026-12-19 发布 · 验证与文档收尾）

### 变更

- 功能与代码同 1.1.7（无源码改动）：本版只把四端版本号与构建号 +1，并同步 1.1.7 四端真机验收完成后的文档与发布说明。
- 1.1.7 的四端真机验收已全部完成：Android / HarmonyOS 端侧离线翻译（含 428 句基准）、macOS 更新自动退出 / 音阁 tab 居中 / 逐字稿系统翻译、iOS 真机安装 / 首启 / 逐字稿系统翻译；详细判据见 `docs/ON-DEVICE-TRANSLATION.md` 7.7–7.9.1、`docs/MACOS-GAPS.md` §6.4–6.5、`docs/IOS.md` §5–5.1。

### 工程要点

- 版本号四端升到 1.1.7.1，构建号 +1（Android 20 / HarmonyOS 1000019 / macOS 18 / iOS 16）。
- 解包审计同 1.1.7：Android / HarmonyOS 包内翻译模型 0 命中、推理引擎与下载器在包；macOS universal、iOS 开发签名 ipa。
- 验证：四端构建门重跑通过（代码未动）；真机未重跑（包内代码与 1.1.7 相同）。

---

## 1.1.7（2026-12-18 发布 · Android / HarmonyOS 端侧离线翻译）

### 逐字稿中英互译（Android / HarmonyOS）

- 逐字稿页新增「翻译逐字稿」：英文稿译成中文、中文稿译成英文，方向由正文判定，不跟界面语言；译文以第二行对照显示，再点一次收起；译完自动显示。
- 全程在设备上完成，原文与译文不出设备。推理引擎随包（共享 C++ 核心，复用包里已有的 ONNX Runtime），**模型按需下载、不随包**：首次翻译某个语言对时从本站静态镜像下载（每方向约 246 MB，英译中 / 中译英分别触发），支持断点续传、字节数与 SHA-256 校验、蜂窝闸门与 GitHub 兜底。
- 设置页新增「离线翻译模型（英译中 / 中译英）」两行：显示占用、可分别删除（下次翻译再下）；译文缓存随「清除缓存」一并清掉。
- 只支持中英：其它语种的稿子（以及法语、西班牙语、德语等非英文拉丁稿）明确显示不支持，不硬塞进英中模型。
- 进度按 40 句一批显示；翻译在后台线程 / Worker 线程执行，不阻塞播放与界面。

### macOS 更新安装与音阁

- 更新包下载完成后自动打开 dmg 并退出应用，不必再手动 ⌘Q 才能把新版本拖进「应用程序」覆盖；退出前仍会补写去抖中的播放进度。下载失败时的「重试 / 以后再说」弹窗不变。
- 音阁页的八个横向子 tab 真正居中：窗口够宽时整排居中，装不下时保持原宽、照常横向滚动。

### 隐私与合规

- 隐私同意页新增「端侧离线翻译」一段（五语），说明模型下载与「原文不出设备」；四端 `PRIVACY_VERSION` 同步 +1（Android / HarmonyOS 13 → 14，macOS / iOS 14 → 15），老用户会重看一次同意页。
- `docs/PRIVACY.md` 与官网隐私页的地址表新增翻译模型下载一行，并补充引擎随包、模型按需的说明。

### 工程要点

- 版本号四端升到 1.1.7，构建号同步 +1（Android 19 / HarmonyOS 1000018 / macOS 17 / iOS 15）。iOS 本轮无源码改动，仅随四端版本节奏升版；macOS 除隐私同意版本 +1 外，改了更新交付流程与音阁 tab 居中。
- 翻译模型：`onnx-community/opus-mt-en-zh` 与 `opus-mt-zh-en`（Marian int8，模型卡 cc-by-4.0），每方向 encoder / merged decoder / tokenizer 三文件，字节数与 sha256 钉在两端 `ModelCatalog`。
- Android：`playback/translate/`（引擎调度、语言判定、缓存） + `data/local/TranslationStore.kt` + JNI `libreverb_translate.so`（`android/tools/build-translate.sh`）；鸿蒙：`playback/translate/`（NAPI + Worker） + `store/TranslationStore.ets` + `CMakeLists.txt` 的 `reverb_translate` 库；共享核心在 `shared/native/translate/`。
- 解包审计：两端 `build-release.sh` 均断言翻译模型 0 命中、`libreverb_translate.so` 在包、下载器在包。

### 验证

- Android：`compileReleaseKotlin` 通过；`TranscriptTranslationTest` 12 条通过；`build-translate.sh --engine-only` 编出 `.so`；`pack-models.sh` 六文件校验通过；release 包解包审计通过。
- HarmonyOS：`assembleHap` BUILD SUCCESSFUL（含 `libreverb_translate.so`、无翻译模型）；`hvigorw test` 105 条 / 0 失败 / 0 错误（含翻译单测 8 条）。
- macOS：`swift build -c release`（`--disable-sandbox`）通过；`swift test` 152 条 / 0 失败。
- 主机 CLI 实测两方向翻译质量正常（非真机）。
- 模型上传：6 个 Opus-MT 文件已上镜像与 GitHub `models-v1`；`Content-Length` / `sha256` / `Range 206` 端到端核对通过。
- Android 真机（Pixel 3 / Android 12，1.1.7-debug）：首下进度、杀进程续传（185.6 MB `.part` → 完整包 + `.verified.json`）、双校验、两方向译文质量、显示/收起、译文缓存、飞行模式离线可译全部通过；`dlopen` 加载 ORT 在真机命中。正式包覆盖安装 1.1.5 → 1.1.7 成功。详细判据见 `docs/ON-DEVICE-TRANSLATION.md` 7.7。
- HarmonyOS 真机（9CN0224A08003297，1.1.7-debug）：两方向模型首下 / 删除重下、杀进程续传（66 MB `.part` → 38% / 92.9 MB 续到完整）、设备侧 sha256 与 `.verified.txt`、离线转写 + 离线 zh→en 翻译、译文第二行与收起 / 缓存命中全部通过；收尾补验 en→zh：NPR《Short Wave》14:13 英文单集离线转写 428 句后全部译出中文第二行。过程中修掉翻译模型目录未创建、引导音频转写路径、ORT API 版本 / `dlopen` 崩溃、IR 10 兼容四个问题；详细判据见 `docs/ON-DEVICE-TRANSLATION.md` 7.8。
- 鸿蒙真机基准（2026-12-19 收尾，428 句英文稿、冷启动、删译文缓存）：总耗时 97–99 秒，首句含模型加载 7.5 秒，单句中位 194–200 ms / p95 317–322 ms（偶发长句 2.1–2.4 秒），稳态 40 句批 7.3–9.2 秒（均 8.2–8.4 秒）；独立新进程峰值内存 VmHWM 1.24 GB（建会话瞬间），稳态 RSS 约 730 MB（基线 217 MB）。见 `docs/ON-DEVICE-TRANSLATION.md` 7.8.1。
- Android 真机基准（2026-12-19 收尾，同一份 428 句英文稿，Pixel 3）：总耗时 151 秒，首句含模型加载 3.6 秒，单句中位 319 ms / p95 503 ms，稳态 40 句批 12.5–14.8 秒（均 13.6 秒）；峰值内存 VmHWM 805 MB，稳态 RSS 约 780–796 MB（基线 189 MB）。见 `docs/ON-DEVICE-TRANSLATION.md` 7.7.1。
- iOS 真机（2026-12-19 收尾，iPhone 16 Pro / iOS 27.2.1）：发布用开发签名包安装成功（先按用户选择卸载一个占免费名额的测试 runner）、信任开发证书后启动，1.1.7 (15) 首启显示隐私同意页、主界面五格 tab 与每日热门 28 频道正常、应用日志 0 条 E/W。iOS 本轮无源码改动，只验发布包；详见 `docs/IOS.md` §5。
- macOS 1.1.7 GUI 验收（2026-12-19 收尾，1.1.7 dmg 装机）：隐私门 15 重弹并通过；音阁 8 个子 tab 在 1240 / 1100 窗宽下整排居中（偏移 1 pt）；用版本号降为 1.1.6.9 的测试副本触发更新：从镜像下载 1.1.7 dmg（SHA 与发布资产一致）后自动挂载并自行退出，`update_installed_tag` 记为 1.1.7。详见 `docs/MACOS-GAPS.md` §6.4。
- macOS 逐字稿翻译（2026-12-19 收尾，1.1.7 正式包）：从转写页翻译按钮点出系统「下载语言以翻译」弹窗，下载 英语 (美国) + 中文 (普通话，简体) 语言包（约 815 MB）后自动继续，80 句英文稿 en→zh 全部译出并以第二行对照显示；显示 / 收起切换正常；译文缓存 `*.en.zh-Hans.translation.json`（version 1，80 行）落盘；重启后点翻译命中缓存秒显；翻译期间日志 0 条 W/E。详见 `docs/ON-DEVICE-TRANSLATION.md` 7.9。
- iOS 真机逐字稿翻译（2026-12-19 收尾，1.1.7 开发签名包）：把 20 句英文稿注入「余音使用引导」逐字稿缓存，用户在手机上从转写页翻译按钮点出系统「下载语言以翻译」并下载完成后，20 句全部译出、第二行对照显示（截图为证）；日志 `开始翻译 20 句 en→zh-Hans` → `翻译完成 20 句`（约 146 s，绝大部分是语言包下载）；译文缓存 `reverb___guide_intro.en.zh-Hans.translation.json`（version 1，20 行）落盘；窗口内日志 0 条 W/E。第二轮补验（容器重置、重启后，语言包已在系统里）：「显示 / 收起」切换正常；杀掉重开后点翻译命中缓存秒显（`命中译文缓存 20 句` + 截图）；设置 → 清除缓存把注入的逐字稿与译文两份一起清掉（`[Transcript] clearAll files=2`，目录 0 文件）。期间出现过一次瞬时告警 `[W] 语言包准备失败:无法翻译`（首次点翻译后 0.15 s，重试后成功，原因未定位）。详见 `docs/ON-DEVICE-TRANSLATION.md` 7.9.1。

### 未做 / 待验

- 无（1.1.7 全部验证项已于 2026-12-19 完成；iOS 第二轮出现过一次 `语言包准备失败:无法翻译` 的瞬时告警，仅一次、重试即成功，原因未定位）。
- 官网下载页、发布说明与四端资产 SHA 已于 2026-12-19 随 tag / Release 同步完成（详见 `docs/RELEASE-NOTES.md`）。

---

## 1.1.6.1（2026-12-17 发布 · 1.1.6 真机迭代收尾）

### 导航与抽屉

- 抽屉改成与主页同一 z 轴的推拉形态：左缘 38% 区域右滑拉出，主界面整体右移并露出左侧圆角，不再盖一层遮罩/模糊；左滑跟手收起、轻点收起都可用。顶部改成声波徽标 + 「累计收听」时长，底部左侧加日/夜一键切换（宣纸 ↔ 水墨），条目只留「听觉足迹 → 设置」。
- 修掉收起时主页像在抖的问题：透明手势层挂在与主界面一起平移的图层里，局部坐标被位移二次放大，形成正负反馈；现在还原到屏幕坐标再算进度。
- 底栏横滑不再误拉抽屉：Android/Harmony 的抽屉起手区都避开了底部胶囊栏那一条；Android 栏高 56 → 64dp，迷你播放条同步加高，拖动时不再容易触发系统的「切最近应用」手势。

### 发现页搜索

- 首页搜索改成独立搜索页：首页只留一条入口，点开才输入；搜索历史、结果、语音与凭据弹窗都在搜索页内。清空输入回到搜索历史，返回才回首页推荐，首页的播客推荐不会再被搜索态顶掉（Android/Harmony）。

### 哔哩哔哩（Android/Harmony/macOS）

- 三个 tab 支持横滑切换，点击与滑动双向联动；标签底色透明，与宣纸背景一致。
- 「搜索节目」的搜索框与标签之间留出间距；Harmony 的搜索入口与独立页顶栏加上左右边距，不再撑满屏幕。
- 关联 B 站账号弹窗两个 tab（扫码 / 短信）补齐五语本地化，不再显示英文 key；Harmony 公开热门列表为悬浮迷你播放条留出底部余量，末几条不再被盖住。
- macOS 音阁从竖排一行一个入口改成顶部横向 tab，并水平居中，不再占满一整列。

### 工程要点

- 版本号四端升到 1.1.6.1，构建号同步 +1（Android 18 / HarmonyOS 1000017 / macOS 16 / iOS 14）。
- iOS 本轮无源码改动，仅随四端版本节奏升版并重新出包。
- 抽屉收起的坐标换算与底栏避让共用同一组几何量（`GLASS_BAR_H` / `TAB_BAR_H`），避免再出现两套高度口径。

### 验证

- Android：编译、单测通过，Pixel 3 实测抽屉推拉/收起无抖动、底栏横滑切 tab、独立搜索页「搜索 → 清空 → 返回」流程完整。
- HarmonyOS：`assembleHap` 通过并接真机验收：抽屉、独立搜索页、B 站 tab 与搜索框边距、登录 tab 文案、热门列表底部留白均与 Android 对齐。
- macOS：`swift build` / `swift test` 152 项通过，universal DMG 包验收通过。

### 未做 / 待验

- Android / HarmonyOS 端侧翻译 M0 未启动；鸿蒙上架前的功能屏蔽仍留到周末。
- macOS 音阁横向 tab 因本机辅助功能权限未开，未做自动点击截图验收，需装机目测。

---

## 1.1.6（2026-12-17 发布 · 四端导航重构与交互提速）

### 导航：Android / HarmonyOS 三格底栏 + 左缘抽屉

- 「设置」从底部导航移出，改为屏幕左缘右滑拉出的抽屉；展开时主界面缩放 6% 并模糊，左滑或按返回键收起。起滑区避开 Android 12 系统边缘返回手势：真机实测从最左缘起滑会被 Pixel Launcher 抢走，改为系统手势边距到 64dp 之间才稳。
- 底栏只留三格：发现 / 追更 / 音阁。原来的「电台」与音阁里的「追更」对调，电台移进音阁、排在「哔哩哔哩」下面。iOS 原本五格、macOS 顶部工具栏形态都不变。
- 底栏保留上一版玻璃胶囊（横滑切 tab、选中药丸跟随、长按透镜），只改成常驻并撑满底部；高度压低，与播放条之间留空隙，播放条宽高各涨一档。

### 音阁：微信「发现」式竖排菜单 + 二级页返回提速

- 音阁二级入口改成一行一个功能的竖向图标菜单：订阅 / 收藏 / 下载 / 待播 / 历史 / 批注 / 哔哩哔哩 / 电台（电台受「完整直播电台」开关控制）。追更从音阁挪回底栏第二格。
- 点进任意二级页再返回不再重建三页：从 NavHost 路由改为主外壳内的叠层，返回只清一个本地状态。Pixel 3 A/B 实测旧版返回跳 30–32 帧、95 分位 109ms，新版 0 跳帧、95 分位 11–32ms。

### B 站：搜索扩容 + 页面改造（四端）

- 搜索结果每页 20 → 50 条，并用 8 worker 限制充电状态查询并发，避免大量 view 请求触发风控。
- 「搜索节目」直接放内联搜索框、按钮嵌在输入框尾部，点一下即搜；删掉独立的「关联账号」分段。未登录时只有「公开热门 / 搜索节目」，右上角一个按钮呼出登录弹窗，弹窗里两个 tab：扫码登录 / 短信登录（手机端默认短信、桌面端默认扫码），登录成功自动关闭。
- 右上角登录 / 退出与标题同一行；页头标题行固定高度，右侧 action 槽尺寸不同时不再把标题上下顶动。

### 修复

- 顶部「余音 / 电台 / 音阁」字号三页统一（Android 24sp / HarmonyOS 22vp），副标题恒占一行；切底栏 tab 不再上下跳。
- B 站视频的播放页不再显示转录 tab，只留两个分页（四端一致）；这类节目本来就没有可转录的源。
- 逐字稿「⋮」点开卡一下：把展开态与导出协程收进子组件，播放位置每 500ms 的 tick 不再重组整页。菜单按钮改成图标（队列 / 投放 / 纯文本 / Markdown），长按显示文字说明。

### 工程要点

- 版本号四端升到 1.1.6，构建号同步 +1（Android 17 / HarmonyOS 1000016 / macOS 15 / iOS 13）。
- 抽屉手势的 `pointerInput` 挂在不位移的外层 Box，位移只作用在里层 Column —— 先前挂在位移层上时局部坐标随位移变化，左滑收起的 dx 失真。

### 验证

- Android：Kotlin 编译 + 单测通过；Pixel 3 装机逐项跑过三格底栏、音阁菜单顺序、电台子页返回 / 搜索 / 新增、B 站内联搜索与登录弹窗、二级页返回性能 A/B。
- HarmonyOS：`assembleHap` + 单测 97 项通过；真机未连接，未做截图验收。
- macOS：`swift build` + `swift test` 152 项通过；iOS：Xcode 编译门通过（`OTHER_SWIFT_FLAGS=-disable-sandbox`）。

### 未做 / 待验

- Android / HarmonyOS 端侧翻译仍是**方案**（内置推理引擎 + 模型在线下载，见 `docs/ON-DEVICE-TRANSLATION.md`），M0 未启动：模型许可、体积 / 时延 / 内存基准、鸿蒙推理链路都还没验证。
- 鸿蒙上架前的功能屏蔽按用户要求留到周末，本轮未动。
- 鸿蒙真机未接，本轮只有编译与单测。

---

## 1.1.5（2026-12-16 发布 · 安卓模拟器验收修复）

- **公开热门榜**：B 站 `ranking/v2` 对应用统一的 iOS Safari UA 稳定回 `code=-352` 风控，改为热门榜单独使用桌面 Chrome UA（搜索与取流 UA 不变）；Android 模拟器实测列表恢复。
- **短信验证码登录**：极验 WebView 原先固定 220dp 高，验证码图片和提示被裁切，无法完成验证；Android / iOS / macOS / HarmonyOS 改为占满剩余空间，完整显示提示、图片与确认按钮。
- 热门榜加载失败时提供「重试」入口（Android）；音阁 B 站列表底部增加留白，不再被底部导航遮挡。
- 版本号四端升到 1.1.5，构建号同步 +1（Android 16 / HarmonyOS 1000015 / macOS 14 / iOS 12）。

### 验证

- Android 模拟器（Android 17，1080×2400）：五格底栏、发现页旧入口移除、音阁第七段、公开热门、搜索、扫码二维码、设置 → 账号关联、短信极验完整渲染、B 站点播播放均实测通过。
- Android `compileReleaseKotlin` + `testDebugUnitTest`（149 项）通过；macOS `swift build` + `swift test`（152 项）通过；iOS Release 编译门通过；HarmonyOS `assembleHap` + `test`（97 项）通过。
- 真机扫码登录、短信真实发码 / 登录仍需真实账号与手机号验证。

---

## 1.1.4（2026-12-16 发布 · B 站账号关联 + 鸿蒙 hdc 侧载教程）

### 新增：关联 B 站账号（四端）

- B 站节目统一收进**音阁第七段「哔哩哔哩」**（与「订阅 / 收藏 / 下载 / 待播 / 历史 / 批注」并列），不关联账号也有内容：**匿名公开热门榜**（`ranking/v2`，无需 Cookie / WBI）+ 站内搜索 + 搜索「加载更多」。关联后同一段变成「最新动态 / 我的关注 / 搜索」三格，点某位 UP 进他的投稿页；视频仍按一集播客收听，历史 / 队列 / 播放态存的都是 `bilibili://video/<bvid>` 伪地址，音频直链只在播放前现取。
- 账号关联入口从发现页搜索框挪到**设置 → 账号关联**，为以后 spotify / youtube 等账号留出同一节位置。手机端默认**短信验证码登录**（扫码需要第二台设备），桌面端默认扫码；短信要手动完成一次极验滑块，滑块用系统 WebView 加载极验官方 H5，不接三方 SDK。
- Android / HarmonyOS 底栏改为**五格常驻页**（发现 / 电台 / 追更 / 音阁 / 设置），设置不再是从页面里跳出去的全屏路由；iOS 原本就是五格，macOS 保持顶部工具栏与音阁分段桌面形态。
- 取消关联后凭证立即删除；不关联账号时，原来的关键词搜索与粘贴视频链接照常可用，且不带任何账号信息。

### 为什么重做「订阅 UP 主」

- 2026-10-28 记的「UP 主投稿被风控挡住，所以不做」在 2026-12-14 复测推翻：挡住的是**没带 WBI 签名**。带正确 `w_rid` 的 `x/space/wbi/arc/search` 匿名即回 `code=0` + 30 条，翻页也通（偶发 412，重试一次即过）。关注列表 `x/relation/followings` 反过来必须登录（匿名回 `-101`），所以这一版做扫码登录 + 关注。
- 登录凭证只存本机 `bilibili_auth.json`，不进备份、导出或日志，日志只记 mid / uname，只发给视频站自己的接口。扫码登录带来新的本地数据与新的登录域名，隐私政策、四端同意页正文与隐私版本同步更新（Android / 鸿蒙 11 → 12，macOS / iOS 12 → 13），老用户会重新同意一次。
- 二维码：Android / 鸿蒙无系统生成 API，手写 QR 编码器（Byte 模式 / 纠错 L / 版本 1–9），与 Python `qrcode` 库 8 种掩码逐格比对 diff=0；macOS / iOS 用系统 CoreImage。项目约束「不接任何第三方 SDK」不变。

### 修复：关注列表 0 条 + 真机反馈的 UI 问题

- Apple 共享层 `str(_:_:)` 只认 `as? String`，而 `x/relation/followings` 的 `mid` 是 JSON number，434 个关注全被读成空串后按 `isEmpty` 跳过，界面恒显「还没有关注任何账号」。改为兼容 `NSNumber` 并抽 `parseFollowings` 加定点测试。
- 关注动态视频条目的 `archive` 在 `modules.module_dynamic.major.archive`；Apple 少读一层 `major`，动态流永远 0 条。抽 `parseFeedItems` 并加真实结构与负例测试。
- 扫码成功的五个登录凭证分在多个 `Set-Cookie` 头里；Apple 的 `cookieFrom` 遇到第一个就 `break`，`SESSDATA` 不在首个头时会拼出半份 Cookie。改为遍历全部头，补多头 / 合并头测试。
- 关联后关掉对话框，发现页搜索框仍挂着「关联 B 站账号」占位——入口整体挪进设置，搜索框恢复原样。

### 鸿蒙侧载：改做教程，不做网页点击即装

- 目标「官网点一下安装包就自动装到鸿蒙手机」在个人主体、不上架的路径下做不到：HarmonyOS NEXT 没有「未知来源」开关，网页下载的 `.hap` 走正式签名校验；AGC 内部测试需要企业主体 + UDID 白名单（100 台 / 90 天）。
- 正式签名包也不能 hdc 侧载：本机 2026-10-25 实测 `9568448 verify app signature failed`，而含本机 UDID 的 debug hap 同机可装。
- 替代方案写成 `docs/HARMONYOS-SIDELoad.md`：开发者模式 → DevEco 自动签名 → `assembleHap` debug → `hdc install`，并列出 `9568286` / `9568448` 与「hdc 失败也 exit 0」这几个坑。

### 工程要点

- 四端共用的 WBI 算法各有一组固定向量测试（Android / 鸿蒙 / Apple），`wts=1700000000` 下 `w_rid=6f90d19fd77ae80541c6e37b332bab1f`。
- 版本号四处升到 1.1.4，构建号同步 +1（Android 15 / macOS 13 / iOS 11）；四端 release 包已出、GitHub Release 已建，官网下载页静态链接已指向 1.1.4。
- 用公开接口（无需登录）把四端新增解析路径逐一对照过真实响应：`qrcode/generate`、`nav` 的 `wbi_img`、`space/wbi/arc/search`（`bvid/title/description/pic/author/length/created`）、`web-dynamic/feed/space` 的动态结构。`arc/search` 偶发 412 / `-352`、重试即过的注释也得到复核。过程中修掉两处**只在 Apple 共享层**的 bug（见下）。

### 验收

- Android `:app:compileReleaseKotlin` exit 0、单测 149 项全绿；鸿蒙 `assembleHap` exit 0、单测 97 项全绿；Apple 双端 `swift build` / iOS `xcodebuild` 编译门 exit 0、macOS 单测 152 项全绿；`tools/check-l10n.py` PASS（四端键集齐、繁体用字与非中文含汉字两项均过）。
- 公开接口实测：`ranking/v2?rid=0&type=all` 匿名 `code=0` / 100 条，四端都按前 20 条解析；短信 `sms/send` 不带极验参数回 `-105`，确认极验滑块不可省。

### 未做 / 待验

- 扫码 / 短信登录成功路径仍需真实 B 站账号跑一次：登录态 Cookie 下的 `relation/followings` 与 `feed/all` 无法匿名复现。本机当前无 adb / hdc 设备，四端 UI 的扫码、短信极验滑块、五格底栏与音阁第七段都还没做真机点按验收。
- 鸿蒙 debug 包未装这一版；真机侧载与点按验收仍需在有设备的环境补做。
- 隐私同意版本随短信登录新增的 `static.geetest.com` 再 +1：Android / 鸿蒙 12 → 13，macOS / iOS 13 → 14，老用户会再同意一次。

---

## 未发布 — 2026-12-14 晚（隐私同意页四语缺译修复 + 验收工具修复 + macOS/iOS 运行验收）

### 修复：隐私同意页正文在 en / es / fr / zh-Hant 下回落中文

- 1.0.8 / 1.1.0 给同意门加段落时改写了正文，旧翻译键成了孤儿、新键四语都没译；
  `Text(字面量)` 拿字面量当本地化键，缺键就回落中文 —— 英文系统下标题与按钮是英文、
  正文却是中文（iOS 模拟器首帧抓到的；macOS 同族缺一段）。
- 补 16 条译文（4 语 × iOS 三段 + 4 语 × macOS 一段），8 份 `.strings` 全部 `plutil -lint` 通过，
  键集审计（代码字面量 ↔ 各语键值）missing=0；iOS 模拟器重建后英正文帧截图验过。
- 孤儿旧键**不删**：Android / 鸿蒙侧可能有同族字面量，删之前要跨端核，另议。

### 工程要点（只影响开发与发布流程）

- `macos/verify-bundle.sh`：bash 3.2 + `set -u` 下不传 `--archs` 时 `EXPECTED[@]: unbound variable`
  假报红（真包 exit 1 而断言一条没败）；空数组展开加守卫后，1.1.3 包在「不传期望」与
  「全期望」两种口径下都 exit 0、全部断言通过。
- `macos/tools/selftest-verify.sh`：判据词表滞后 verify-bundle 两个词
  （`TranscriptTranslator` / `.translation.json`，1.1.2 加的），正向用例假红；补齐后自检
  pass=17 fail=0。词表与判据表是两份副本、一漂就炸的设计，这次就是漂的那一次。
- 运行验收（见 `docs/MACOS-GAPS.md` §6.1 与 `docs/IOS.md` §3.1）：
  macOS 1.1.3 启动冒烟（日志链齐、`预载(暂停)` 不出声、窗口枚举成立、SIGTERM 干净退出、0 错误 0 崩溃）；
  iOS 模拟器 1.1.3 **第一次帧级复核**（同意门 → 主界面，Release 免签包）。
  两端的 UI 交互路径（搜索历史面板、逐字稿搜索/导出、语音搜索）仍没验，清单在 `docs/ROADMAP-OPEN.md`。
- 文档：`ROADMAP.md` 按文档写作规矩 2 拆成五件套（`ROADMAP-OPEN` / `ROADMAP-ARCHIVE` /
  `ROADMAP-GATES-104` / `ROADMAP-GATES-105`），原文照抄未改一字，逐行核对零丢失；
  旧「一」的就地注记（商店在架/提审叙述）进 ARCHIVE，当前状态改为四端 1.1.3 + 官网/Releases 分发的简表。
- 文档：`TROUBLESHOOTING.md`（1.36 MB）拆成索引 + 15 个 H 块（`TROUBLESHOOTING-H-01..15.md`，
  各 ≤95 KB）：330 条 H 条目原文照抄进块，主文件留维护约定、通用/Android/macOS 三节与
  编号→块→标题索引表；逐行核对仅旧节名一行按设计被索引节替代。新增 H 条目追加到最大块号末尾。

---

## 2026-12-14 — 1.1.3 已发布（四端）

### 修复「鼓腹而游」数据源不可用

- 该节目(JustPod，Apple id 1525513899)的 Apple feed 是小宇宙拦截源，返回 HTML 拦截页；
  它既不在种子替换表也不在手动清单，H318 的别名换源机制没覆盖到，从榜单/iTunes 点进去
  报"数据源暂不可用"。
- 补 `XIAOYUZHOU_REPLACEMENTS` 与 `MANUAL_PODCASTS`：改用实测可播的 Podwise 转接源
  (feed 200 XML、15 条带 enclosure、音频 Range 206)，并登记原始 xyzfm 地址为别名，
  四端 `altFeeds(for:)` 均可反查换源。排查与选源实测见 `docs/TROUBLESHOOTING.md` H329。
- 四端换源映射 5/5 验证通过；gen-seed selftest、Android 142 项单测全绿。

### 补齐另外三个通类换址失效的节目源

- 用户追问"是不是只有鼓腹而游受影响"。普查 Apple 中国区多分类榜单去重 200 个节目后发现
  **43 个**未登记的 xyzfm 源：40 个能被 H320 的通类换址接口救活，只有 4 个短码解析失败
  （鼓腹而游 + 科技早8点 / NoteBookLM的自我思考 / TIANYU2FM — 对谈未知领域）。
- 后三个的小宇宙 podcast id 从 Apple 节目页内嵌的音频直链反查得到，改走 Podwise 转接源：
  三份 RSS 均 200 XML、各 15 条带 enclosure、首条音频 Range 206 `audio/mp4`。
  同样补 `XIAOYUZHOU_REPLACEMENTS` + `MANUAL_PODCASTS` + xyzfm 别名，四端均可反查。
- 不是给全部 43 个做静态登记——另外 40 个由运行时通类换址覆盖。普查读数、排除的候选源
  与反查技巧见 `docs/TROUBLESHOOTING.md` H330。同步后换源映射 33 条，四端副本一致。

### Android 逐字稿页的按钮收进播放页顶栏

- 第三页原来在页内自成一排的「搜索 / 分享」两颗图标搬到播放页顶栏：搜索保留为图标，
  导出收进 `⋮`。`⋮` 里同时放从顶栏让位出来的「待播」「投放」，所以控件总数不变。
- 正文现在从页面顶端开始，不再有一排浮在顶栏下面的图标；Pixel 3（393dp）真机实测
  顶栏六个控件同排、无挤压。搜索展开时顶栏那颗变成关闭键，页内的输入条照旧。
- `⋮` 按 Material 惯例固定在**最右端**，不是夹在搜索与倍速之间。
- 2026-12-11 完整验收：编译门 / 142 项单测 / release 出包 + 解包审计（模型 0 命中、
  下载器在包里）全过；Pixel 3 逐页走查四 tab、播放页三种顶栏态、搜索命中高亮、
  `⋮` 四项、txt/md 导出分享、设置页模型与缓存入口，无 bug。切页时收掉搜索态的
  边界也补了修复。截图 10–22 号。
- 1.1.3 已把这一项连同下面的数据源修复一起发布到 GitHub Releases 与官网下载页。

### 端侧离线翻译立项（Android / 鸿蒙）

- 已决定补上这两端的逐字稿中英互译，方案、里程碑与验收判据见
  `docs/ON-DEVICE-TRANSLATION.md`。状态是**立项未实现**，1.1.2 的平台边界不变。

## 2026-12-10 — 1.1.2 已发布（逐字稿中英互译、语音模型按需下载、macOS 分类标签）

### 逐字稿可以中英互译了（macOS / iOS）

- 播放页的「转录」页新增一颗翻译按钮：英文稿译成中文、中文稿译成英文，方向由稿子本身
  判定，不需要用户选。译文以**第二行**排在原句下面，对照着读；再点一下收起。
- 走系统的 Translation 框架，**完全设备端**：原文不出设备，译完离线可看。首次使用某个
  语言对时系统会问一次是否下载语言包（几十 MB），之后不再联网。
- 译文按「集 × 源语言 × 目标语言」缓存，与逐字稿放在同一个目录：命中缓存秒显，
  设置页的「清除缓存」会连译文一起清掉。换集、重转、改了断句都会让旧译文自动失效。
- 只做**中英**。法语、西语等稿子会明确显示「这一集的稿子不是中文或英文，暂不支持翻译」，
  不会硬塞进英中模型译出一段读起来通顺、实际全错的话。
- **Android / 鸿蒙这一版没有**：仓库约束是不接三方 SDK，而这两端本机的系统 SDK 里
  没有可用的文本翻译接口（鸿蒙 `@hms.ai.*` 只有分词与实体识别）。要上只能内置离线翻译
  模型，那是另一个量级的体积与工期，不在 1.1.2。
- 工程要点：新增 `Data/TranscriptTranslation.swift`（语言判定 / 方向 / 缓存键 / 状态机）
  与两端各一个 `TranslateButton`（把 `.translationTask` 关进 macOS 15 / iOS 18 的可用性门）。
  Swift 139 项测试全绿（新增 10 项），iOS 编译门通过；真机上**译文本身还没跑过** ——
  本机 en↔zh-Hans 的语言包状态是 `supported`（未安装），首次翻译要用户在 GUI 里点一次下载。

### 安装包瘦身：语音识别模型改为按需下载（Android / 鸿蒙）

- **Android APK 258 MB → 29.6 MB，鸿蒙 `.app` 173 MB → 15.8 MB。**模型不再随包，谁用谁下：
  第一次点「生成转录」或用语音搜索时，从本站静态镜像下载一次（约 228 MB，建议 Wi-Fi），
  下完自动接着做原来的事，不需要再点一次。已下载的模型在「设置 → 离线语音模型」里能看到
  占用、也能删掉；**已经生成的逐字稿不受影响**。
- 下到一半杀掉 App，下次从断点接着下；下载完按 size + sha256 双校验才落地，坏了自动重来。
  每个文件最多 3 次、1s/3s/8s 退避，主镜像不通自动换 GitHub。开着「仅 Wi-Fi 下载」时蜂窝
  下不了，会明确说"改哪个开关就能用"，不静默跑流量、也不报成"转写失败"。
- **老用户升级不会重下**：过去的模型本来就在 `filesDir/sensevoice/`，新下载器写的是同一个
  路径；只是第一次用之前补一次 sha256 校验（约 1~2 秒）。
- 识别**引擎**（jar / 两份 `.so` / har）仍随包 —— 它是代码不是数据。翻译模型在 macOS / iOS
  本来就是系统按需下载，两端一个字节都没多，这次不改。
- 工程要点：新增 `ModelCatalog` + `ModelStore`（两端各一份，行为对齐），`AsrEngine.Stage`
  从枚举改密封接口以携带进度，鸿蒙枚举带不了负载所以进度放 `TranscriptStore.modelDone/modelTotal`。
  解包判据**方向反转**：`assets/sensevoice` / `rawfile/sensevoice` 必须 0 命中，
  `ModelStore` 必须在包里；`build-release.sh` 两端都加了这道硬断言。
  四端 `PRIVACY_VERSION` +1、同意页与共享隐私政策改写。
  Android 139→编译门 + 完整发布包全过；鸿蒙 91 项测试全绿、发布包解包审计过；
  macOS 139 项测试全绿、dmg 7,004,565 B；iOS 编译门 8 项全过。
  ✅ **两个源已在 2026-12-09 上传并核验**：`cxyxl.cn/reverb/models/...` 与 GitHub
  `models-v1` tag 上的两个文件，字节数与 sha256 都与客户端清单一致，两源都返回 206 支持断点
  续传（GitHub 侧大文件传不动时改用 curl + HTTP/1.1，见 H327）。真机验收（断点续传 / 蜂窝
  闸门 / 老版本覆盖升级）2026-12-09 在 Pixel 3 上已逐项实测通过：首次下载、下载中杀进程后续传（82%）、
  落地 sha256、设置页删除后重下、老用户零下载、语音搜索走同一下载器、离线闸门明确提示；
  鸿蒙真机（本机无设备）与真实计量蜂窝（无 SIM）仍未跑。详见 `docs/ON-DEMAND-ASSETS.md` H326。

### 发布记录（2026-12-10）

- PR #24 已合并到 `master`；四端最终包从合并后的主分支重打并核验。对外说明见 `docs/RELEASE-NOTES.md`。
- GitHub `1.1.2` release 与本站 `downloads/1.1.2/` 使用同一批资产；镜像 `releases.json` 在 release 发布后由 Actions 自动刷新，1.1.1 及更早版本可通过应用内更新识别到 1.1.2。
- 发布资产：`reverb.apk` 31,018,107 B / `c475c685…4acf`；`Reverb.dmg` 7,004,565 B / `4e043601…67cf`；`reverb-harmony-1.1.2.app.zip` 16,454,971 B / `d6f1d96b…1bcda`；`reverb-ios-1.1.2-9-development-signed.ipa` 2,550,427 B / `eb5c8870…32eb4`。

### macOS 发现页：选了分类，标签还是「分类 科技」

- 分类下拉的标签位原先固定显示「分类」两个字，后面再接所选分类名，选完看起来像没选中。
  现在标签位只放当前分类名（前面留一个筛选图标），「分类」退到悬停提示与无障碍标签里。
- 工程要点：仅 macOS `DiscoverView.categoryMenu`，iOS 没有这个下拉。见 H324。

### 「独树不成林」加载不出来：源没挂，是当时整台机器的网络不通

- 用户报「独树不成林」显示「数据源暂不可用」。查下来**转接源是活的**：公网侧取到的
  `rssgen.podwise.ai/rss/xyz/64acd33c…` 是合法 RSS，15 集，当天 12:57 还在更新。
- 真正的原因在应用日志里：20:52 那次 `fetch https://rssgen.podwise.ai` 是
  **21 秒请求超时**，同一次启动里 Apple 榜单、fyyd、radio-browser 也全部超时 ——
  是当时的网络整体不通，不是这一档节目的源坏了。换网络/重试即可。
- 顺带记一条排查口径：本机沙箱出网是**域名白名单**，`curl` 打不通不能当作用户网络不可达的
  证据；这次是靠应用自己的日志（`~/Library/Application Support/Reverb/Logs/reverb.log`）
  与公网取回的内容两头对齐才定性的。见 H323。

### 版本号

四端统一升到 `1.1.2`：Android `versionCode 12 → 13`、鸿蒙 `1000011 → 1000012`、
macOS `CFBundleVersion 10 → 11`、iOS `CURRENT_PROJECT_VERSION 8 → 9`。

## 未发布 — 2026-12-07（macOS 横向滚动鼠标入口）

### macOS「继续收听」支持鼠标翻页

- macOS 的横向 `ScrollView` 不响应鼠标滚轮、也不响应鼠标拖动（那是 iOS 触摸手势），
  接普通鼠标的桌面用户面对「继续收听」横向卡片滑不动。新增 `HScrollRow` 容器：两侧加左右
  箭头，点一下翻一屏；滚动仍由系统负责，触控板双指横滑照常。安卓是触摸屏，无此问题。
- 工程要点：仅 macOS target 编译（iOS 有自己的 UI，不共用 `UI/`）。Swift 128 项测试全绿。
  见 `docs/TROUBLESHOOTING.md` H322。

### 同版本重发现在能收到更新了（四段 tag）

- 12-04 首发与 12-05 重发的 1.1.1 版本号完全相同（build 8）但内容不同，`isNewer` 按版本名判
  新旧，装到首发版的用户检查更新永远「已是最新」（H321）。
- 这一版不改版本名，改**发布页 tag 的段数**：镜像 `releases.json` 里这条的 `tag_name` 写
  `1.1.1.1`（build 10 起为 `1.1.1.2`），而 `Info.plist` 仍是 `CFBundleShortVersionString=1.1.1`。
  `isNewer` 逐段比数字、缺段补 0，比较到第四段就是 `1 > 0`，**连没升级过的旧客户端也能识别出
  这是更新**，不需要改一行更新代码。
- 本包 `CFBundleVersion` 为 `10`（上一版是 `9`），「关于」里可以据此确认装的是哪一次构建。
- 工程要点：tag 映射写在 `tools/mirror-latest.py` 的 `TAG_OVERRIDES`，只作用于客户端读的
  `releases.json`；`manifest.json` 保留原 tag，官网下载页版本号仍显示 `1.1.1`。
- 覆盖范围：本轮**只重出 macOS**（横滑修复只影响桌面），Android / iOS / 鸿蒙维持 1.1.1 不动。

### 设置页文案纠正 + 不再反复提示同一个包（build 10）

- **设置页「检查更新」的说明文字写错了地方**：`.idle` 状态显示的是「到 GitHub 查一次有没有新的
  安装包」，而 12-05 起自有镜像 `cxyxl.cn/reverb/downloads/releases.json` 就是唯一正式更新服务，
  GitHub 只在镜像异常时内部兜底。行为早改了、文案停在旧口径，会把用户引到错的方向。现改为
  「到本站更新源查一次有没有新的安装包」，与 Android `set_check_update_sub` 对齐；四语言同步。
- **装完还一直提示同一个包**：四段 tag 解决了「推不到」，但版本名没变，`isNewer` 会一直判有更新，
  用户每次手动检查都被同一个包打扰。新增 `update_installed_tag`：在「打开安装包」那一刻记下这一版，
  同一个 tag 不再提示；等下一个 tag 出现时照常提示。这条判断在 `update_skipped_tag` **之前**——
  「已经装了」和「暂时跳过」不是一回事，前者手动检查应回「已是最新」。
- 工程要点：Swift 129 项测试全绿。

### 发版资产（macOS 重出，2026-12-07）

版本名仍是 `1.1.1`，build `9 → 10`，**同名替换** GitHub Release 的 `Reverb.dmg` 与镜像上的
`downloads/1.1.1/Reverb.dmg`；其余三端资产不动。

| 端 | 发布资产 | 版本 | 字节 | SHA-256 |
|---|---|---|---|---|
| macOS | `余音-Reverb-1.1.1-universal.dmg`（上传名 `Reverb.dmg`） | 1.1.1(10) | 6,909,417 | `f68534bbf3aa3069043ecc332957b788e7fa5e04744c99fc8d58376ff5091075` |

装过 build 8 / 9 的设备这次**会**收到更新提示（`1.1.1.2 > 1.1.1`）；也可以直接从
https://cxyxl.cn/reverb/download.html 重下。装完用这两条自证：

```bash
strings /Applications/Reverb.app/Contents/MacOS/Reverb | grep -c HScrollRow          # 2
strings /Applications/Reverb.app/Contents/MacOS/Reverb | grep -c cgi.getpodcast.xyz  # 4
```

## 未发布 — 2026-12-05（更新服务口径收拢）

### 阿里云成为唯一正式更新服务

- 对外口径统一：**自有静态镜像 `cxyxl.cn/reverb/downloads/releases.json` 是唯一的正式更新服务**；
  GitHub Releases 退为「镜像的上游发布源」，不再是面向用户的更新入口或平行分发渠道。
- Android / macOS 的更新代码**保持不变**：镜像优先，仅在镜像异常不可用时才在内部自动降级
  访问 GitHub（REST / Atom），正常使用时不会发生。这次改的是措辞与定位，不是网络链路；
  不必重出 1.1.1 包。
- 隐私政策与四端同意页同步改写：删掉「GitHub 兜底查询」的平行渠道说法，改为「内部容错、
  不是正式渠道、正常使用不会发生」；顺手纠正 HarmonyOS / iOS 的过时渠道口径（现为官网下载页，
  不再写应用市场 / TestFlight）。同意版本 Android / 鸿蒙 `9 → 10`、macOS / iOS 共享层 `10 → 11`。
- **从这次起不再维护旧仓 `cxyxlxdm/reverb-cast` 的兼容发布**：归档仓保持只读，1.1.1 那份 APK
  只是历史留档，新版本不再平移 APK 过去。只更新新仓 `reverb` 的 Releases 与阿里云镜像；
  旧 1.1.0 客户端已过兼容窗口。
- 官网下载页的「GitHub 备用」按钮保留（手动下载入口，不属于应用内更新）；服务端
  `tools/mirror-latest.py` 仍以 GitHub Releases 为源向阿里云搬运资产（那是发布源，不是客户端更新源）。

## 1.1.1 — 2026-12-05 同版本重发（小宇宙源通类兼容）

### 四端新增「小宇宙源自动换址」

- 榜单、搜索拿到的 `feed.xyzfm.space/<短码>` 会被平台换成 HTML 拦截页。原先只在随包
  种子里逐档补 `aliases`,覆盖不了榜单与搜索进来的任意节目（时雨集、洪晃播客等）。
- 现在四端统一接入 `FeedAliasResolver`：**仅当主源被判平台拦截**时,把那一个公开 feed
  地址交给 `cgi.getpodcast.xyz/cgi/parse`,换出白名单内的
  `rssgen.podwise.ai/rss/xyz/<...>` RSS 作为候选;失败就当没有这个候选,不影响原有
  种子备用源与缓存兜底。解析接口要求浏览器 UA 与来源页,地址做 host / 路径白名单校验并缓存。
- Android 与 Swift 的搜索页直接粘贴 URL 分支改为复用 `feed()`（鸿蒙本来就是),不再绕过
  换源链;同一份逻辑由此覆盖「榜单点进来 / 搜索关键词 / 粘贴 RSS 地址」三条入口。
- 隐私口径同步:官网政策与四端同意页新增 `cgi.getpodcast.xyz` 的用途说明,明确它只收到
  公开 feed 地址、不收账号 / 标识符 / 订阅列表 / 收听内容;同意版本 Android / 鸿蒙
  `8 → 9`、macOS / iOS 共享层 `9 → 10`。

### 发版资产（同版本重发，2026-12-05）

版本号仍是 `1.1.1`（Android versionCode 12 / 鸿蒙 1000011 / Apple build 8），只重出包并
**同名替换**主仓 Release、自有镜像与旧仓兼容发布的资产。已装 1.1.1 的设备不会因此收到
自动更新提示；需要这版修复的用户请从 https://cxyxl.cn/reverb/download.html 重新下载安装。

| 端 | 发布资产 | 版本 | 字节 | SHA-256 |
|---|---|---|---|---|
| Android | `reverb.apk` | 1.1.1(12) | 270,359,828 | `1f85a18929426351e4ab74709363712fa7133d54dcd183f735dbdf6187df23c9` |
| 鸿蒙 | `reverb-harmony-1.1.1.app.zip`（内为 `reverb.app` 182,112,695 B / `93c1eae7…`） | 1.1.1(1000011) | 181,919,801 | `e3ed557572ac5f517ef76116a4924e24baf42c2471855a3cdb889ce6c98a39d2` |
| macOS | `余音-Reverb-1.1.1-universal.dmg`（上传名 `Reverb.dmg`） | 1.1.1(8) | 6,892,307 | `cc787182ea62df325d3932c4a04e6f8f39ce613f80c35822a9286b9240df8e33` |
| iOS | `reverb-ios-1.1.1-8.ipa`（上传名 `reverb-ios-1.1.1-8-development-signed.ipa`） | 1.1.1(8) | 2,519,340 | `ed9f0b0c2d5d25a5df4d8fd1b864f1691ed6c61aad7ac717ee672e92857bec81` |

附带符号 / 映射文件：`reverb-mapping.txt`（51,006,119 B / `15f65fb4…`）、
`reverb-symbol.zip`（14,982,721 B / `527484fa…`）。

- 解包验收:Android dex 与 iOS Mach-O / 鸿蒙 hap 内均出现 `cgi.getpodcast.xyz` 与
  `FeedAliasResolver`,旧包没有;macOS release bundle 二进制同样含这两个字符串。
- 旧仓 `cxyxlxdm/reverb-cast` 的 1.1.1 兼容 APK 已换成同一份新 APK（临时解除归档替换后
  恢复归档）,旧 1.1.0 客户端写死的旧地址仍能查到 1.1.1 并拿到带换源修复的安装包。
- 四端重出包前先把旧 `dist` 移到 `_backup-1.1.1-preH320-20261205/`;iOS 归档目录一并移走,
  否则 `--export` 会复用旧 xcarchive,产出的仍是不含新逻辑的包。鸿蒙 clean 被沙箱拦下时,
  移走 `build` / `.hvigor/cache` / `entry/.test` 后用 `--fast` 重出。

## 2026-12-04 — 分发口径变更（工程要点）

> **不再向任何应用商店提交包、不再走 TestFlight；四个端只通过 GitHub Releases 分发。**
> 2026-12-02 为审核拆出的 `store` flavor / 两份 submission kit 仅作历史档案,停止维护。
> 此前围绕「内置内容授权证明」做的商店合规改造不再是分发前提,但已写进包里的剥离结果不回滚。

- `README.md`、`AGENTS.md`、`docs/RELEASE-NOTES.md` 的「分发」「应用市场」「TestFlight」段落按新口径改写;
  `docs/STORE-OPS.md`(本就不入库)顶部标注停用。
- `ios/build-ios.sh` 新增 `EXPORT_METHOD` 环境变量(`development` / `ad-hoc` / `app-store-connect`,
  默认仍是 `app-store-connect`),方便只做 GitHub 分发时用个人免费团队的 7 天开发签名导出 ipa;
  `OTHER_SWIFT_FLAGS=-disable-sandbox` 由 xcodebuild 从环境继承,用于绕过本机 Swift 宏插件沙箱拒绝。
  **默认行为与 TestFlight 上传流程未改。**
- **iOS 1.1.0 包 12-04 重签并上 tag**:Xcode GUI 先为两个 target 生成 7 天开发描述文件(存于
  `~/Library/Developer/Xcode/UserData/Provisioning Profiles/`,Xcode 27 新位置),再以
  `EXPORT_METHOD=development` 归档导出成功 —— `BUILD SUCCEEDED`,脚本八条判据 + `codesign --verify` 全过。
  ipa `ios/dist/reverb-ios-1.1.0-4.ipa` **2,517,022 B / `0663522c…`**,版本 1.1.0(4),
  描述文件 2026-12-11T01:23:28Z 到期(北京时间 12-11 09:23),登记 2 台设备。
  公开仓 `reverb-cast` 的 `reverb-ios-1.1.0-4-development-signed.ipa` 已替换,远端 digest 与本地一致;
  旧包(3,291,567 B / `983344f1…`)留档在 `ios/dist/_backup-1.1.0-ipa-pre111-20261203.ipa`。
  新包含 1.1.1 修复,README / Release 正文的有效期与哈希同步回填。

## 1.1.1 — 2026-12-04

> 分发口径:先"只走 GitHub Releases",同日又改为**自有镜像为主、GitHub 兜底**;
> 上一轮的 1.1.1(11-26)已随 1.1.0 发布。本节是 12-04 删除旧 `feat/1.1.1`、
> 基于 master 重建后重新开始的内容。

### 应用内更新改走自有镜像(国内可达)

- 主仓 `reverb` 转 public 成为唯一公开仓;公开分发仓 `reverb-cast` 的 10 个 release /
  22 个资产全量迁入并逐项校验 digest 一致,旧仓归档只读。
- 阿里云 `cxyxl.cn/reverb/downloads/` 做国内镜像:GitHub Actions 在发版时自动同步
  **最近 5 个版本**的资产(sha256 双重校验),生成 `manifest.json` 与 `releases.json`。
- `releases.json` 与 GitHub Releases API **同构**(tag_name / draft / prerelease /
  assets[].name·size·digest·browser_download_url),两端解析代码无需改动;
  故意不带 asset `id`,避免客户端去拼不存在的 GitHub asset 端点。
- Android `RELEASES_URL` 与 macOS `releasesURL` 改读镜像,GitHub 原接口降级为兜底;
  两端信任主机名单加 `cxyxl.cn` / `www.cxyxl.cn`。macOS 主路从 Atom 改为镜像 REST。
- 断点续传照旧:nginx 原生支持 Range,实测返回 206。验证:两端单测全绿,
  线上 releases.json 模拟解析挑中 1.1.0、拿到的直链与 digest 正确。

### 隐私政策同步

- `docs/PRIVACY.md` 与 `site/reverb/privacy.html` 同步:应用内更新主路改为自有静态镜像
  `https://cxyxl.cn/reverb/downloads/releases.json`,安装包直链走 `cxyxl.cn/reverb/downloads/`;
  GitHub 接口与发布流降为镜像不可用时的兜底。
- 明确镜像只提供公开安装包与更新清单、不设接收用户数据的接口;常规网络访问仍只暴露
  IP、User-Agent 与所访问资源。删除「没有自建服务器」「这条请求直接发往 GitHub」等过时表述。
- 同步撤销商店分发与同版本号重新询问口径:Android 不再有商店包,同 versionCode / 版本名
  即使重出了字节不同的安装包也不提示、不下载。
- 「三方内容」与「完整直播电台」开关改为默认开启、地区跟随设备,隐私页相关段落一并更新。
- 内置精选改用第三方转接源后,隐私页网络地址表补 `rssgen.podwise.ai` 与
  `media.xyzcdn.net`:只取公开 RSS / 音频,不发送账号、标识符或收听内容。
- 官网 `privacy.html` 已单文件部署:仓库 / 服务器 / `cxyxl.cn` / `www.cxyxl.cn`
  四方 SHA-256 一致(`72e34538…`,45,451 B),关键口径线上可 grep 到。
- 官网首页「获取」区块不再提应用市场,改为统一指向新增的 `download.html`:
  四端安装包都在下载页,镜像直链为主、GitHub 备用,展示版本 / 大小 / SHA-256 与安装说明,
  并读取 `releases.json` 自动跟随最新版本;首页功能清单里「默认美国地区」的旧口径同时改正。
  下载页另有「历史版本下载」折叠按钮,列出镜像保留的最近 5 个版本及各自可用平台的安装包。
- Android 设置页「检查更新」的五语种副标题从「到 GitHub 查一次」改为「到本站更新源查一次」,
  与主路镜像 / GitHub 兜底的实际链路一致(源码修正,随下个版本进包)。
- 旧仓库 `cxyxlxdm/reverb-cast`(`revert-cast` 的重定向落点)补 1.1.1 兼容发布:
  仅放与主仓逐字节相同的 `reverb.apk`(首次 SHA-256 `b23c595e…`;12-05 同版本重发后为
  `1f85a189…`),标题保持纯版本号,让 1.1.0 release 包写死的旧地址也能识别更新。
  发布说明指向主仓与本站下载页,
  旧仓改回归档;以后每次发版都要把同一份 APK 平移到这个兼容发布,避免两处版本漂移。

### 同意页与隐私版本同步

- 新增自有镜像与第三方转接源都属于"新增/变更网络访问地址",按硬规矩四端
  `PRIVACY_VERSION` +1:Android / 鸿蒙 7 → 8,macOS / iOS 8 → 9(两端共用 `Stores.swift`)。
- 同意页正文同步改写:"三方内容"默认开启且可随时关闭;部分内置节目经
  `rssgen.podwise.ai` 取公开 RSS、音频来自 `media.xyzcdn.net`;Android / macOS 的
  "应用内更新"段改为镜像主路 + GitHub 兜底。Android / 鸿蒙五语种、macOS / iOS
  四语种 `.strings` 均已对齐;iOS 那条未使用的 GitHub 更新旧键改成
  "iOS 版不提供应用内更新",避免留下失实文案。

### 四端不再有渠道差异,内置内容恢复公开

- Android 撤掉 12-02 为审核拆出的 `full` / `store` 两个 flavor:只剩一份 `dist/reverb.apk`,
  内置精选清单与随包电台清单回到 `src/main/assets/`,`CATALOG` / `SELF_UPDATE` / `CAST` 均 true;
  `build-release.sh` 不再有 `--store` 参数与解包差异验收。
- 鸿蒙 `Features.CATALOG` 回到 true、`rawfile/radio_stations.json` 恢复随包。
- 「三方内容」「完整直播电台」两个运行时开关默认值由关改为开(键不变,老用户已存值沿用);
  地区选择不再被开关改写为"强制美国/港澳台回落",四端一致跟随设备地区。
- 用户仍可手动关掉那两个开关 —— 取消的是"为合规默认隐藏",不是取消用户自主权。

### 小宇宙源改走第三方转接,被剔除节目全部内置回来(两轮处置)

- 第一轮:用户反馈"还有一部分节目仍然无法加载和播放,如岩中花述等",并明确
  "小宇宙 rss 源不再启用"。当时只找到 9 档有喜马拉雅公开 RSS 的节目换源,
  其余 21 档因 `/album/<id>.xml` 返回 204 而从内置清单剔除。
- 第二轮:用户改口径——不再分发应用商店,没有审核约束,"能内置就内置",
  第一优先级是正常播放。于是对那 21 档逐条找第三方转接源:
  GetPodcast 的公开 `cgi/parse` 能把小宇宙 feed 地址换成
  `https://rssgen.podwise.ai/rss/xyz/<id>` 标准 RSS。
- 实测 21 档全部可用:feed 200 + XML,单集 11~15 条,首条 enclosure 指向
  `media.xyzcdn.net`,普通 UA 的 Range 请求全部返回 206(完整音频,不是试听片段)。
  例:岩中花述 15 集、最新 2026-11-24;罗永浩的十字路口 15 集、最大 254 MB。
- `shared/seed/gen-seed.py` 的替换表扩到 30 档(9 档保留喜马拉雅原生 RSS,
  21 档用 Podwise 转接),`--enrich` / `--drop-xyzfm` 不再丢节目,
  `--selftest` 钉住"覆盖完整 + 不含小宇宙直链";四端种子 + 鸿蒙 rawfile +
  官网 OPML(15 条,含岩中花述)已同步。
- 用户本地仍存着 `feed.xyzfm.space` 订阅的,继续按 1.1.1 的拦截识别显示
  "数据源暂不可用";需要的话可在设置里换成本轮内置的替代源。

### 从榜单点进被拦节目时也能换源(H318)

- 上一轮只解决了「内置精选」里的入口:种子里那些节目的 `feedUrl` 已经是转接源。
  但 Apple 榜单 / iTunes 搜索返回的 `feedUrl` 仍是 `feed.xyzfm.space/...` ——
  从「每日热门」点岩中花述,拿到的就是被 ACL 拦成 HTML 拦截页的地址,
  换源逻辑按 URL 精确匹配,查不到替代源,只能报"数据源暂不可用"。
- 修法:种子里给被替换的条目补 `aliases`(原始小宇宙地址),四端读取时建一张
  "别名 → 替换源"的反查表,`altFeeds(for:)` 两种命中方式都认。
  别名**不是候选源**:返回值里一律过滤 `feed.xyzfm.space`,否则只会白等一次超时。
- `gen-seed.py` 新增 `--aliases`(按 iTunes id 反查原始地址补别名,幂等),
  `sync.sh` 把别名一并写进鸿蒙的 `feed_alternates.json`(29 条)。
- 实测:岩中花述 `feed.xyzfm.space/hwen8wf69c6g` → 反查到
  `rssgen.podwise.ai/rss/xyz/625635587bfca4e73e990703`;
  忽左忽右 → `www.ximalaya.com/album/12817863.xml`。
- iPhone 16 Pro 真机(1.1.0 build 6)从「每日热门」点进去:主源被拦 → 换用备用源 #1
  成功 → 15 集 → 播放正常,音频 108 MB 完整下载、进度递增、自动续播下一集。
  第二次进入直接命中熔断,连那一次 302 都省了。

### 播客更新日期跟随界面语言(issue reverb-cast#1)

- 用户反馈英文日期看不懂 → 先改成中文;同日补充"切到英文要自动变回英文日期" →
  最终口径为**跟随界面语言**:中文 `2026年8月21日`、英文 `Aug 21, 2026`、
  法/西 `21 août 2026` / `21 ago 2026`。
- 苹果端各 lproj 早有本地化格式串(zh=`yyyy年M月d日` / en=`MMM d, yyyy` /
  fr·es=`d MMM yyyy`),恢复 `NSLocalizedString` + `Locale.autoupdatingCurrent`;
  应用内 `AppleLanguages` 切换会同步改写选中的 lproj 与 locale,无需语言分支。
- Android 按 `Locale.getDefault()`(应用内语言已写进 default)选格式串;鸿蒙读
  `i18n.System.getAppPreferredLanguage()` 并本地化月份名,四端逐字对齐。
- 未做开关:格式随界面语言自动切换,再给开关只是把简单问题复杂化。

### macOS 冷启动默认从搜索历史改回推荐首页

- 根因不是代码写了 `searchFocused = true`,而是 macOS SwiftUI 在窗口成为 key window 时
  自动聚焦首个 TextField,使 `showingHistory` 成立。
- macOS 与 iOS 都加"用户主动点过搜索框"闸门(`searchActivated` + `onActivate`),
  系统自动聚焦不再触发历史页,推荐首页成为真正的首屏。

### 发版(2026-12-04,首次发布)

四端同一版本号 `1.1.1`,产物与校验值如下(字节数 / SHA-256 均为当时实测;
**这些资产已于 12-05 同版本重发被同名替换,当前生效值见本文件顶部 12-05 一节**):

| 端 | 产物 | 版本 | 字节 | SHA-256 |
|---|---|---|---|---|
| Android | `reverb.apk` | 1.1.1(12) | 270,359,828 | `b23c595e…` |
| 鸿蒙 | `reverb.app` | 1.1.1(1000011) | 182,110,716 | `019a0498…` |
| macOS | `余音-Reverb-1.1.1-universal.dmg` | 1.1.1(8) | 6,885,655 | `013fa91c…` |
| iOS | `reverb-ios-1.1.1-8.ipa` | 1.1.1(8) | 2,518,197 | `9b8344b1…` |

附带的符号/映射文件:`reverb-mapping.txt`(51,000,235 B)、`reverb-symbol.zip`(14,982,121 B)。

- 解包验收:Android `aapt2 dump badging` = `versionCode='12' versionName='1.1.1'`;
  鸿蒙 `pack.info` = `code 1000011 / name 1.1.1`,hap 内 `rawfile/feed_alternates.json`
  29 条、岩中花述映射指向 `rssgen.podwise.ai`;macOS `CFBundleVersion 8`、universal
  双架构、`codesign --verify` 通过;iOS 1.1.1(8)、Widget 扩展同版本、描述文件在包内。
- 四端包内种子均含 31 条 `aliases`(H318),即"从榜单点进去也能换源"的修复随包生效。
- iOS 仍是个人免费团队的 7 天开发签名(`EXPORT_METHOD=development`),到期需重签;
  `build-ios.sh` 必须 `export OTHER_SWIFT_FLAGS='-disable-sandbox'`,否则 Swift 宏插件
  沙箱被拒,归档会以 `SwiftCompile` 失败的形式报出来、且不显眼。
- `macos/package.sh` 补 `--disable-sandbox`(可用 `SWIFTPM_DISABLE_SANDBOX=0` 关掉):
  外层已有沙箱时 SwiftPM 自己那层会报 `sandbox_apply: Operation not permitted`,
  连 manifest 都编不过。

### 工程要点

- 旧 `feat/1.1.1` 本地与远程均已删除,基于最新 master(`ba56821`)重建;
  无关的 Xcode scheme 自动重排暂存未提交。
- 验证:Android 编译 + 单测(单包任务名)、macOS 120 项、鸿蒙 89 项、iOS 编译门全绿。
- 详见 `docs/TROUBLESHOOTING.md` H314 / H315 / H316。

---

## 1.1.1 — 2026-11-26（已并入 1.1.0,不再单独发版;历史记录）

> **2026-12-02:本节内容已随 `feat/1.1.1` 合入 `feat/1.1.0`,并随 1.1.0 的重新提交一起发布。**
> 不再单独出 1.1.1 的包 —— 商店侧看到的是版本名 1.1.0、versionCode 不升的重发包。

### 四个问题的核查结论（以代码为准）

一份基于 1.1.0(7) / macOS 26.6.2 的实测报告列出四个问题。逐端查源码后，范围与报告有出入，
修复按**确认后的范围**做，不照抄报告：

- **问题一（频道页空 / RSS 被拦）**：四端抓取层都缺拦截识别。报告称「频道页既不写也不读
  `feed_cache`」与代码不符 —— 四端本来就有缓存秒开与失败回落；真正的缺口是拦截页被当 XML
  解析、缓存每频道只留 50/60 集、失败后退避与文案分不清「源不可用」和「节目没内容」。
- **问题二（直播几秒即停）**：四端播放层都没有强制 1×、也没有误判后的重连。Android 与鸿蒙
  已隐藏直播倍速入口，鸿蒙还不把倍速发给直播；但用户默认倍速仍写进播放器（Android），
  且四端的结束回调都把直播当「结束」停掉。
- **问题三（音阁首行列宽）与问题四（发现页搜索框失焦）**：Android 与鸿蒙已有防护
  （固定/裁切的方形封面 + 固定网格；搜索框在分支外），**不存在**这两个缺陷。macOS 与 iOS
  是同构实现，两端都存在；报告只在 macOS 上实测过，iOS 属代码确认、尚无装机观测。

### 频道页：拦截识别 + 缓存兜底（四端）

- 抓取层在 XML 解析前校验响应：3xx 残留 / `Content-Type` 含 html / 正文以 HTML 标记开头
  判为「平台限制」，日志带 host、最终状态码、Content-Type、最终 URL；不再产生 111 号解析错。
  401 优先于拦截判定，私有源的 HTML 登录页仍能弹出凭据输入框。
- 平台级拦截对同一域名短期熔断（macOS/iOS 5 分钟、Android 1 分钟），普通失败改指数退避
  1s / 2s / 4s；不再像 1.1.0 那样 0.5 秒内连打三次。
- 四端缓存上限从 50/60 集放宽到 120 集 —— 小宇宙一个频道实测 87 集，原上限会让本地快照也缺集。
- 空态拆成「该节目暂无内容」与「数据源暂不可用」；有缓存时继续展示快照并标注更新时间。

### 直播电台：强制 1× + 断流自愈（四端）

- 直播条目在播放器层一律 1×，用户的默认倍速偏好原样保留，点播不受影响；日志补 rate 字段。
- 收到播放结束 / `DidPlayToEnd` / `STATE_ENDED` / `completed` 时，直播不再进入「结束」态：
  重建 item 回到直播边缘（苹果端 seek 到 seekableRange 末尾减 3 秒）后继续播，
  最多 3 次、退避 1s / 2s / 4s；耗尽后显示「直播中断，点击重连」并提供手动重连。
  重连不写历史、不标已播、不接下一集。
- Android 在播放器把当前项迟到判成直播时即时纠正倍速；苹果端补旧 item 迟到结束通知的隔离。

### 苹果端：音阁列宽与发现页搜索框（macOS / iOS）

- `SquareArtwork` 改为固定 1:1 + 居中裁切，远程图片补 `.clipped()`；网格 `adaptive` 只留
  `minimum:`、去掉 `maximum:`，列宽不再受封面 intrinsic size 影响，缩放窗口仍保持等宽。
  共享组件一次覆盖订阅网格、发现页搜索网格等所有调用处。
- 发现页搜索条拆成身份稳定的独立子视图，固定为外层容器的第一个子视图；正文三分支在第二个
  子视图里切换，不再连带销毁输入框。`@FocusState` 绑定到不会被重建的父视图；不加变化的
  `.id()`、不把输入框放进 if/else。电台页搜索框行为不变。

### 验证边界

- macOS：`swift test --disable-sandbox` 119 条全绿、`swift build -c release` exit 0。
- Android：`--offline` release 编译 exit 0、136 条 JVM 单测全绿、五语种体检通过
  （在线编译因 Compose 插件依赖解析失败，未进 Kotlin 编译）。
- 鸿蒙：`hvigorw test` 与 `assembleHap` 都 exit 0，88 条单测全绿（新增 FeedGuard 10 条）、
  debug HAP 构建成功；五语种资源键集一致。
- iOS：整包编译门在本机 exit 65，同一批 `TranscriptPage.swift` / `LanSyncView.swift`
  报错在**未改动的 master 基线工作树**上逐条复现，属环境与宏插件故障，不是本轮改动引入；
  iOS 侧共享层已被 macOS 测试覆盖，界面改动只过 `swiftc -parse` 与同构对照。
- 补跑真机（问题二）：Android Pixel 3 以用户偏好 1.25× 播 HLS，媒体会话实测 `speed=1.0`；
  拖到末尾后日志出现 `STATE_ENDED → live ended → live reconnect #1 → live resumed`。
  Harmony 真机同样以偏好 1.25× 起播，日志出现 `直播起播锁速 rate=1.0 用户倍速偏好=1.25`
  与 `直播自动重连 1/3`。测试源是有限时长 HLS，鸿蒙在 seekable 边缘重连后会再次 completed，
  这不代表真实直播台行为，仅证明「结束回调不再停播、会按退避重连」。
- 问题一补查：四个 xyzfm 源仍落到 HTML 拦截页，本机缓存未命中；拦截识别生效后分类为
  `unavailable` 并显示「数据源暂不可用」。随后按 H311 补了候选源换源，实测「忽左忽右」已从
  喜马拉雅源恢复加载（见下），但另外几个源在 Apple 目录里本就没有第二个条目，只能显示不可用。
- 未实跑：Apple 端问题 2/3/4 的 GUI 与播放路径仍待出包机器验证；本机 macOS 自动化被系统权限
  拒绝（System Events -10004），iOS 编译门也不可用。焦点、界面对齐不要在本文里写成已验过。

### 候选源换源：可达优先、小宇宙垫底（四端，H311）

- 背景：Apple Podcasts 只是目录索引，`feedUrl` 由作者提交。中文节目在目录里常只有一个小宇宙
  条目，换网络就被 IP ACL 拦成 HTML。公开 API 用全名搜「忽左忽右」搜不到，缩写/作者名才出现
  两条（小宇宙 + 喜马拉雅）；App 用的内部 `amp-api` 需鉴权，不可走。因此口径定为
  **可达优先、小宇宙垫底**，不是"全部换成非国内厂商源"——后者在中文播客上无源可用。
- `gen-seed.py --enrich` 构建期收集同节目多个 Apple 条目的 feedUrl，探测可达性后排序；
  `--selftest` 验优先级断言。32 条小宇宙源里只有 2 条在 Apple 有第二个不同 host 的条目
  （忽左忽右 → 喜马拉雅、自我进化论 → bojilab），这是目录覆盖上限，不是漏做。
- 四端 `Podcast` 加 `altFeeds`（旧数据解码为空）；三端种子随包带候选，鸿蒙单独打一份
  `rawfile/feed_alternates.json`（只有映射、无内容元数据，不算内置内容目录）。
  `recommended.opml` 优先输出可达源，9 条小宇宙源降到 8 条。
- 四端 `feed()` 仅在**主源被判平台拦截**时按 altFeeds 换源；网络失败/解析失败/401 都不换。
- 验证：真实网络下 `PodcastRepository.feed(小宇宙 URL)` 返回喜马拉雅源 584 集「忽左忽右」，
  全链路打通。macOS 119 / Android 136 / 鸿蒙 88 条单测全绿（各 +3/+2）。

### 本轮明确没做

- Apple 目录兜底链路（报告 P1）：`amp-api` 是非公开接口、要轮换 JWT，另有限流与变更风险；
  本轮先靠拦截识别 + 本地快照恢复可见内容，是否接 Apple 目录需单独决策。
- 直播卡顿看门狗、完整状态机（报告 P2）；缓存阶段统一裁方图（报告 B 方案）；UI 自动化测试
  （仓库本来没有 UI 测试）。这些都不能算已验证。

---

## 1.1.0 — 2026-11-24

### 2026-12-02 重新发布:商店包剥离内置内容,问题 1 修复合入

华为第二次驳回 1.1.0,两条问题:①「发现-每日热门-详情:当前网络无法访问该频道」与
「电台-播放电台-投播至:没有可以投播的设备」;②「应用含知名播客、CCTV 电台等内容,
未提供授权证明」(审核指南 9.5)。这一轮按下面三件事处理,版本名仍是 **1.1.0**,
versionCode 不升(维护者 2026-12-02 决定:Android 仍 `11`,鸿蒙仍 `1000010`)。

- **问题 1 的第 1 条已由 1.1.1 修掉**:`feat/1.1.1` 合入 `feat/1.1.0` —— 主 feed 被平台
  拦截(302 → HTML 拦截页)时能识别成「平台限制」而不是「解析失败」,并按随包的候选源
  逐个换源(可达优先、小宇宙垫底);直播流另有自愈。原先详情页那句「当前网络无法访问该频道」
  就是被拦时只剩一句笼统错误。
- **Android 重新分流成两份包**(10-18 合并之后的翻面):`reverb.apk`(完整,自分发)与
  `reverb-store.apk`(商店)。商店包里**没有**内置精选清单、随包电台清单、分类榜单、
  随机/情境电台、远程推荐;播客与直播电台都只能由用户**搜索或粘贴链接**得到,
  订阅 / 收藏 / 播放照常。落地方式是编译期常量(`CATALOG` / `SELF_UPDATE` / `CAST`)
  加资产位置(`src/full/assets`),不是运行时开关。
- **商店包的电台页**是「搜索 + 我的电台 + 收藏」:搜索到一台就能收藏、能起播、能改能删,
  但没有热门、没有精选,也没有「完整直播电台」这个开关(没有东西可恢复)。
- **投播入口不再出现在商店包**,鸿蒙播放页也去掉了系统 `AVCastPicker`:审核测试环境里
  没有接收端,这个入口必然点开一个空面板,而系统公开 API 拿不到「附近有没有设备」。
  完整包的 DLNA 投播不变;鸿蒙仍可从系统控制中心的播控卡片投播。
- **应用内更新只在完整包**:商店包由市场升级 —— 不只是设置页那一行消失,整条链路都不在包里:
  `SelfUpdate` 的调用点全部收进 `BuildConfig.SELF_UPDATE` 分支(R8 连类一起剔掉),
  `src/store/AndroidManifest.xml` 摘掉 `UpdateDownloadService` 与 `REQUEST_INSTALL_PACKAGES`。
  解包 `strings` 搜 `api.github.com` / `SelfUpdate` 均为 0。
- **鸿蒙同口径**:`Features.CATALOG=false`,`rawfile/radio_stations.json` 删除,
  「完整直播电台」「三方内容」「投放」三项从功能开关里移除;「地区」保留(检索仍按地区)。
  三方内容默认改为开 —— 没有榜单可关,它只剩「要不要下载三方封面」,关掉就是一片占位图。
- 关键词检索**不再受 `CATALOG` 限制**(三端同改):被禁的是下拉可见的内置内容,
  用户自己敲进去的那一句是被允许的入口。原先商店包只接受 URL,已作废。
- **release 资产已替换**(2026-12-02 / 12-03):公开仓 `reverb-cast` 的 `1.1.0` tag 与 iOS
  开发签名包不动,其余五份换成新产物:`reverb.apk` 270,355,732 B / `3278da2a…`;
  `reverb-harmony-1.1.0.app.zip` 181,896,658 B / `4b82cee4…`(内含 `reverb.app` 182,082,486 B /
  `95fe2fd5…`);`reverb-symbol.zip` 14,981,517 B / `5821a75c…`;两份 dmg(`Reverb.dmg` 与
  `-Reverb-1.1.0-universal.dmg`,同字节)6,878,924 B / `9fcb0f43…`。每份都逐字核对过远端
  `digest` 与本地 `shasum -a 256`。旧字节留档在
  `android/dist/_backup-1.1.0-release-asset-20261202/`、
  `harmony/dist/_backup-1.1.0-release-asset-20261202/` 与
  `macos/dist/_backup-1.1.0-dmg-pre111-20261203.dmg`。
  已装旧 1.1.0 的用户不会收到这次修复(新口径下版本号同、versionCode 同),要重新下载安装。
- **macOS dmg 为何在 12-03 补换**:原 dmg 构建于 11-24 10:06,早于 12-02 合入的 `feat/1.1.1`,
  因此不含 RSS 拦截识别、直播断流自愈、音阁列宽与发现页搜索框失焦四项修复。用
  `macos/package.sh` 在 `feat/1.1.0` HEAD 上重打,universal 双架构断言与 `verify-bundle.sh`
  全部通过(`CFBundleShortVersionString=1.1.0` / `CFBundleVersion=7` 未升)。
  本机 SwiftPM 的 manifest 编译被沙箱拒(`sandbox-exec: Operation not permitted`),
  用临时副本加 `--disable-sandbox` 绕过,**没有改仓库里的 `package.sh`**。
- **顺手清掉了 release 上的 15 个上传探针资产**(`probe-*.bin` / `route-probe-*.bin` /
  `reverb-upload-probe-*.bin`),都是 11-27 与 12-02 调上传链路时留下的,不属于任何版本。
  现在 `1.1.0` 只有 6 个正式资产。
- **README 与 release 正文已同步**:包信息表按新字节数 / 新哈希回填,并注明
  `reverb.apk` 是完整包、商店包另行提交市场(不含内置内容、不投播、不自更新)。
- **两端的提审资料包已换新**(2026-12-02):`android/dist/reverb-store-submission-kit/` 里的
  `reverb.apk` 换成 `reverb-store.apk`(270,281,861 B / `1e1c50c3…`)、`reverb-mapping.txt` 换成
  `storeRelease` 的 mapping;`harmony/dist/reverb-harmony-submission-kit/` 里的 `reverb.app` 换成
  新包(182,082,486 B / `95fe2fd5…`)、`reverb-symbol.zip` 一并换新。旧件留档在各自的
  `_backup-1.1.0-kitPreRepack-20261202/`。**这两个 kit 里的 `store-copy.txt` 仍是 1.0.9 口径
  (还写着投播、随包精选、热门),提审前必须按 1.1.0 + 渠道分流重写。**
- 验收:Android 两渠道各 136 条单测全绿、`compileReleaseKotlin` 双渠道通过、两份包都出包并
  签名;`build-release.sh` 新增解包判据(store 必须没有两份 json,full 必须有)。鸿蒙 debug HAP
  编译通过,包内已无 `radio_stations.json`。**未验**:真机界面(本轮没有设备在手)、
  华为复审结果。


### 功能开关:一次关掉不需要的模块(四端)

- 设置页新增「功能」→「功能开关」(日志之前)。四个基础多选框(逐字稿、电台、投放、局域网同步)
  **默认全开**;Android / 鸿蒙另多一项「完整直播电台」,**默认关闭**,只隐藏完整电台界面,
  不删代码、账本或随包清单。
- 关掉之后:
  - **逐字稿**:播放页不再出现逐字稿入口。
  - **电台**:顶层「电台」一格消失(Android / 鸿蒙底栏、macOS 分段、iOS Tab);
    若正在播直播流,当场停止。普通播客与下载音频不受影响。
    这里的「电台」只指直播电台那一格 —— 首页右上角的随机电台与设置里的「电台模式」**不受影响**。
  - **完整直播电台**(仅 Android / 鸿蒙):保留电台页、关键词搜索、目录结果与点一条试听;
    隐藏我的电台、热门、随包精选、添加 / 编辑 / 删除、编辑器、删除确认与标题栏加号。
    不影响正在播放的直播流,也不删除任何电台数据。
  - **投放**:播放页投播入口隐藏(系统路由面板本身仍在系统层)。
  - **局域网同步**:设置里的入口隐藏,已打开的面板收起。
- 四项总开关各存一个布尔(`radio_enabled` / `cast_enabled` / `lan_sync_enabled`,
  `transcription_enabled` 沿用旧键),Android / 鸿蒙另有 `radio_full_enabled`;
  **都不进备份 settings 分区** —— 保持四端 14 键契约不变;重新勾上立即恢复,不删任何数据。
- 电台格消失会改变底栏格数:Android 用稳定页身份 + 可见下标,鸿蒙用 `TAB_KIND_KEY` 存页身份,
  iOS 双击回顶按当前可见序列换算 —— 三处都不写死 index。

### Android / 鸿蒙:完整直播电台默认隐藏,用户可手动开启

- 1.0.9 提审被华为驳回,阻塞项是「应用含有知名播客、CCTV 电台等内容,未提供授权证明」
  (审核指南 9.5)。播客是公开 RSS,自首个版本就存在;新增直播电台按维护者
  2026-11-24 的最终决定收窄为**默认隐藏完整功能**,不是删除:
  - Android / 鸿蒙新增「完整直播电台」开关,默认关闭。关闭时「电台」页只保留关键词搜索、
    搜索结果与点一条试听;「我的电台」、热门、随包精选、添加 / 编辑 / 删除、编辑器、
    删除确认与标题栏加号全部隐藏。
  - 用户手动开启后立即恢复完整 1.0.9 形态。完整代码、`stations.json` 账本、备份
    `stations` 段与 `radio_stations.json` 都保留;`shared/radio/sync.sh` 仍分发四端。
  - macOS / iOS 保持完整形态,没有这个开关。
- 验收:Android API 37 模拟器与鸿蒙真机都走通默认关闭 → 开启恢复完整界面、添加 / 编辑 / 删除确认
  → 再次关闭回到仅搜索;关闭态都能搜索并试听,原「电台」总开关关闭 / 恢复也复验通过。
  Android 单测 122 条、鸿蒙 69 条,编译与五语种体检通过。正式包解包仍能读到
  `radio_stations.json`;鸿蒙资源内 `CNR-` / `CCTV-` / `qtfm` / `myalicdn` 命中数分别为
  2 / 2 / 12 / 2。Android 关闭态还核过 `radio_full_enabled=false` 且 `stations.json` 原账本保留。

### Android / 鸿蒙:「三方内容」默认关闭,开启后默认美国地区

- 2026-11-25 按维护者决定新增一个运行时开关,**默认关闭**,同时控制播客分类榜单、随包种子与三方封面。
  关闭时不请求或不展示榜单、不读取种子、不下载三方封面(界面、分享图、桌面卡片、系统媒体与
  Android DLNA 元数据均使用应用占位图或不带封面),并隐藏依赖榜单的首页随机 / 情境电台与远程推荐订阅入口。
- 关键词搜索、直接粘贴 RSS / 视频链接、设置页本地 OPML 导入、已有订阅与最新更新、内置引导音频不受影响;
  主动搜索仍可能返回知名或中文节目。macOS / iOS 没有这个开关,保持原行为。
- 开启时榜单有效地区默认 `us`;只有明确选择 `cn` 才用中文种子与中文地区内容,`hk` / `tw` / `mo` 不再映射中文,
  其它受支持的明确地区保留。关闭时保留原地区偏好供主动搜索使用,但不用于榜单。
- 地区偏好与备份恢复共用白名单;目录与远程推荐导入请求带代次,关闭后返回的在途结果不得写榜缓存、
  随机 feed 缓存或继续添加订阅。鸿蒙封面队列与在途 HTTP 可取消;关闭时保留用户已有磁盘缓存,
  旧任务只清理自己的独立临时文件,清空缓存会先等旧任务收尾。桌面卡片扩展每次构建从
  `third_party_content.flag` 重新读取带 revision 的策略,不依赖跨进程 preferences 快照;
  文件采用临时文件替换,SDK 不支持覆盖 rename 时会短暂先删后 rename,不把它描述成严格原子写。
- 代码、Android 种子与资源仍随包;这里说的是**运行时默认关闭**,不是包内裁剪,也不是审核专用模式。
- 本轮只重打 Android 与 HarmonyOS 市场包:版本名仍为 `1.1.0`,Android `versionCode 11`、鸿蒙 `1000010`
  均不提升;macOS / iOS 源码与产物不动,GitHub `reverb-cast` 的 tag / Release 不改。市场若拒收未提升的 versionCode,
  按实情报告,不擅自升号。
- 静态验收:Android 21 个 suite / 129 条测试全绿(0 failure / 0 error),release 编译通过;
  鸿蒙 78 条测试全绿(0 failure / 0 error),debug HAP 编译通过。五语种体检、鸿蒙 JSON 严格解析与
  `git diff --check` 均通过。
- Android 真机(Pixel 3,最终 Release APK):默认关闭态首页无分类热门、随机电台与远程推荐入口;
  已有订阅封面全部回落应用占位图,清空 logcat 后进入首页未命中榜单请求、目录域名或 Coil;
  `dumpsys media_session` 的 artwork URI 为 null。开启后首帧为美国榜单,手动选「中国大陆」才出现
  中文榜单与中文种子;HK / TW / MO 不再作为开启态选项。关键词搜索 `science` 仍返回 66 条单集、
  50 条节目。截图结束后已从完整备份恢复原始 9 个订阅、历史、地区「中国大陆」与功能设置,
  虚构订阅未残留,「三方内容」保持默认关闭。
- 鸿蒙真机(H305 后 debug HAP):默认关闭态首页无分类热门、随机 / 情境电台与远程推荐入口;
  关键词搜索 `science` 仍返回 66 条单集。已有订阅服务卡片开启时显示三方封面,关闭后立即变应用占位图,
  force-stop 所有进程再启动仍为占位图;关闭态播放的 AVSession 元数据已写入,通知栏使用系统音乐占位图。
  地区热切换已覆盖美国 ↔ 中国大陆、关闭态选香港再开启立即回落美国,以及明确选择日本保留 `region=jp`;
  对应设置标签与请求日志一致(见 H304 / H305)。截图使用完全虚构的 9 个本机 RSS 源,追更页实际刷新出
  27 条单集;结束后已清理夹具并恢复原始备份,10 个原订阅、1 个电台、历史与设置均写回,虚构订阅无残留。
- 仍未验证:鸿蒙 WorkScheduler 的已有订阅后台更新被系统 `EAWorkers` 限额挡在 JS 执行前;进行中封面取消、
  快速关 / 开、自动续播中改地区、同 URL 新旧 feed 与连续 next 竞态、旧封面任务不删新 target 缺直接运行证据。
  Android 桌面卡片未绑定实例、DLNA 无接收设备、在途随机电台关闭竞态也未实跑;这些不能算真机通过。
- 最终市场包(2026-11-26 重打,源码 `-newer` 检查为空):
  - Android `android/dist/reverb.apk` **270,355,732 B / 01:01:10**,
    sha256 `100fc44052800f7ed4424fde608c1b62bce7e61e134767755b67c186ece4ff8e`;
    mapping 50,928,094 B,sha256 `686a365e9dad40ee75099730d8db14a364c5a5c1a6be442c943920138df50df2`。
    解包审计处理量为 1 个 dex / 7,144,960 B、147 个 zip 条目、16 行权限输出;目录 URL 14、
    native/model 2、种子 asset 1、`RECORD_AUDIO` 1、`REQUEST_INSTALL_PACKAGES` 1,发布签名 DN
    `CN=Yuyin Reverb, OU=Reverb, O=Reverb, L=Hangzhou, ST=Zhejiang, C=CN`,全部 PASS;
    阳性对照把 native 期望拧成 0 后报 FAIL 并 exit 1。装机 base APK 与发布包 SHA-256 逐字相同。
  - HarmonyOS `harmony/dist/reverb.app` **182,079,522 B / 11:23:22**,
    sha256 `08c199be9d4a6d3093c912eddf4dbfb8c9acc791c60e4ed447d378db5b4677a1`;
    `reverb-symbol.zip` 14,979,352 B,sha256 `c8adf172f49282a20b0eb8103b51d7d33747b69c48a4239b420612189cf2fdca`。
    嵌套 `entry-default.hap` 为 release、1.1.0(1000010);模型 239,233,841 B、词表 315,894 B、
    arm64 native 3、`radio_stations.json` 1(16 个电台,`CNR-` / `CCTV-` / `qtfm` / `myalicdn`
    命中 2 / 2 / 12 / 2)、`seed_podcasts.json` 0(鸿蒙实际不打包种子);外层 `debugKey` 命中 0。
  - 重打前产物分别归档到 `android/dist/_backup-1.1.0-content-gate-prebuild-20261126-010012/` 与
    `harmony/dist/_backup-1.1.0-content-gate-prebuild-20261126-010013/`;H305 后的旧鸿蒙 release 另归档到
    `harmony/dist/_backup-1.1.0-content-gate-pre-h305-20261126-112254/`,均带 SHA-256。
- 两端首页图均已按关闭态重拍,只使用虚构节目与应用占位图。Android master 1080×2160、商店图 1080×1920:
  `android/dist/store/01-start.png` sha256
  `04bd2b2e90fa5b7697b70dfcaedf0a7cf4481922e32cf05aa4e49ed059cce7c1`,master sha256
  `f17e48d7cdcb7cd5ab8533232958697f6656fb29a0758f7f22942ee1eb74ae76`。鸿蒙 master 1216×2688、
  商店图 1080×1920:`harmony/dist/store/01-start.png` sha256
  `536d63761f5df57a567a388037335805c104babeeb39f30b4ab4e9ed2be9a087`,master sha256
  `d2c4e85ea77ab0d7bef4a603297556cee217d956d90e1f584db0378f3a161437`。官网同源小图统一为
  `site/reverb/shots/01-discover.jpg` 407×900,当前落位为鸿蒙版,sha256
  `45f83673afe093136656bf7e50b0f8e1526a0dc3dd59b6439c2a719e4b5b175c`;Android 版导出读数
  `a73c1a2d2ae50d41a5e3067bdd39991b4e56cb179a1c6540c4d07ef73fa4cb28` 已记入本地运营手册。
  未部署官网,未重拍其余商店图,未重建 kit。

### macOS 设置页

- 设置窗口可以自由拉大缩小(最小 460×560,上限到屏幕)。1.1.0 开发期间发现的坑:`Settings`
  场景不认 `.windowResizability`,现在直接给底层窗口补 `.resizable`,并在 SwiftUI 每次改写窗口样式
  后自动再补回来(见 TROUBLESHOOTING H290)。
- 「局域网同步」面板改为按 460×560 打开:地址、附近设备、手动输入与「关闭」首屏可见,
  不再落在一个几十点高的滚动框里。
- 「足迹 / 备份 / 存储 / 离线下载 / 日志 / 更新 / 关于」统一成同一种行:不再有的行像按钮、有的行像纯文本;
  可点行用图标与 chevron 提示,不加按钮底框。
- 按钮行下方的说明文字不再被裁掉下半截;说明有几行,行高就长到几行。

### 应用内更新:macOS 检测恢复可用,Android / macOS 支持后台下载与断点续传

- macOS「检查更新」原先只读 GitHub REST API;未登录时每 IP 每小时只有 60 次,用尽即 403,
  用户侧只能看到「检查失败」。现在主路改读 GitHub 的 Atom 发布流(不占 REST 配额),
  有新版时才可选地补查一次 API 取 sha256 与资产端点;Atom 也失败才退回原 API 列表。
- 两端下载都可续传:分片与 ETag/Last-Modified 记在缓存目录,中断后下一次检测或重试会带
  `Range` + `If-Range` 接着下。远端换了文件(回 200 / 416)或校验不符时才丢弃重来;
  下完按发布页的字节数与 sha256(有就比)校验通过后才交给安装。
- 后台下载:
  - Android 仍由前台服务承载(通知栏进度),退到后台、锁屏都继续;服务被系统收回时分片保留。
  - macOS 的下载会话属于应用进程,关掉设置窗或退到后台仍继续,并用 `ProcessInfo` activity
    抑制 App Nap 与空闲睡眠;应用退出后分片保留,下次启动的自动检测接着下。
- **边界**:macOS 没有用 background `URLSession` —— 它与自管 `Range` 分片是两套恢复机制,
  叠在一起分不清哪份字节算数。App 被系统杀掉后不会在后台继续下,只能下次启动续传;
  Android 进程被强杀同理。
- 验收:Android `testDebugUnitTest` 122 条、`compileReleaseKotlin` exit 0;
  macOS `swift test` 112 条、`swift build -c release` 通过(新增 `UpdateResumeTests` 与
  `UpdateDownloaderResumeTests`:本地 Range 服务器驱动真实下载器,覆盖截断后 206 续传、
  服务器忽略 Range 时 200 重写、416 丢弃分片)。
- **真机验收**(2026-11-23,Android debug 包 + 本地 Range 服务器 + `adb reverse`):
  第一次响应只发 600000 B 后断流,分片与 `.part.json` 留在 `cache/update`;force-stop 重启后
  第二次请求带 `Range: bytes=600000-` 与 `If-Range: "resume-test-v1"`,服务器回 206,
  收尾文件 1500000 B,sha256 与源文件一致。另一轮让服务器**故意忽略 Range** 回 200:
  分片被截断重写,最终 sha256 同样一致。
  **未做**:没有在真实 GitHub 链路上跑完整 200 MB 级安装包的中断续传;本轮四端 `dist/` 已按 1.1.0 重打。

### 搜索历史与语音搜索(四端)

- 搜索框会记住最近**真正发起过**的检索词(最多 20 条,新的在前,重复的提到最前)。聚焦搜索框、
  还没输入时列出这份历史:点一条直接再搜,行尾 × 单条删除,表头「清空」一键删全部(先问一次)。
  输入到一半、粘贴了没提交都不记。它**只存本机**:不进完整备份、不进局域网同步、不上传,换机为空。
- 搜索框右侧新增麦克风按钮(本机离线识别可用且当前语言受支持时才出现):**点一下开始、再点一下结束**,
  识别结果填入搜索框并直接发起这次检索。录音只在内存里(手机端)或应用临时目录里(桌面与 iOS),
  识别完立即丢弃;麦克风权限只在点按该按钮时申请。录满 30 秒自动放下麦克风,
  按钮仍停在录制态,由你自己点结束。
- 识别引擎:Android 复用随包的 SenseVoice(与逐字稿同一套);鸿蒙新增一个**独立的语音 Worker**
  —— 整集转写那个 Worker 是串行的,共用一个会让一句语音查询排在整集后面几十秒;
  macOS / iOS 用系统自带的 Speech 框架。鸿蒙因此首次使用语音搜索时会多加载一份模型(约 228 MB 常驻),
  这是为"点了就快"付的内存代价,已记在 ARCHITECTURE 的取舍里。
- 隐私政策版本 +1(Android / 鸿蒙 6→7;macOS / iOS 7→8),四端用户会被要求重新同意一次;
  同意页新增「搜索历史与语音搜索」一段,并改正了「鸿蒙 / iOS 不申请麦克风权限」这句旧话
  (鸿蒙自本版起为语音搜索声明 MICROPHONE;iOS 使用系统麦克风授权)。五语种同步,
  `docs/PRIVACY.md` 与官网 `privacy.html` 一并更新。

### Android 自更新口径:同 versionCode 不提示、不下载(2026-11-27)

- 安装本机重打的 `dist/reverb.apk`(`versionCode 11` / `versionName 1.1.0`)后,冷启动不再因为
  「GitHub 上同 tag 的资产字节不同」而提示并下载更新 —— 旧行为会把刚装的新包覆盖回旧资产。
  本轮**不升版**,仍按 1.1.0 发布。
- 判据收敛为一条:远端 release tag 的版本号**高于**本机 versionName 才提示。发版约定里 versionName
  递增与 versionCode 同步递增,所以「同版本名」等价于「同 versionCode」;公开 Release 只有 tag,
  拿不到远端 APK 的 versionCode。原先按资产摘要判「同版本重出包」的 `isRepublished` 已停用。
- 摘要仍留在三处用途:下载完校验字节、给落盘文件取名、「以后再说」的静音键;不再参与「是否提示」。
- **release 资产已替换**:公开仓 `reverb-cast` 的 `1.1.0` tag 与其余 5 个资产不动,只把 `reverb.apk`
  换成新包(远端 digest 与本地一致);旧资产已下载留档。**已装旧 1.1.0 的用户不会收到这次修复**
  —— 新口径下他们本机也是 `versionCode=11`,要升到 1.1.1 才能收到。
- 验收:`compileReleaseKotlin` exit 0、`testDebugUnitTest` 134 条全绿;真机冷启动对着真实 release
  的观察未做(见 TROUBLESHOOTING H306)。

### 版本号

- 四端同步到 1.1.0:Android `versionCode 11`、鸿蒙 `1000010`、macOS `CFBundleVersion 7`、iOS `CURRENT_PROJECT_VERSION 4`。

### 工程要点与验收边界

- 文案五语种已补齐(Android / 鸿蒙各 5 套资源、Apple 两端各 4 套 `.lproj`),`tools/check-l10n.py` exit 0。
- 编译门与单测:Android `testDebugUnitTest`(122 条)+ `compileReleaseKotlin` exit 0;鸿蒙 69 条单测、`assembleHap` BUILD SUCCESSFUL;
  `swift test`(112 条)、macOS `swift build -c release` 通过;iOS `build-ios.sh` 8 条产物判据全过。
- **Android 已真机验证**(2026-11-23,debug 包):四个默认全开;电台关 → 三格、开 → 四格;
  局域网行随开关出现/消失;投放按钮随开关出现/消失;逐字稿关掉后 force-stop 重启仍为关。
  直播在播时关电台 → 播放状态归 0(停止);普通播客在播时关电台 → 继续播。
  三格下底栏各格可切、返回回发现页、双击当前格回顶。
- **鸿蒙 / macOS / iOS 已实跑验证**(2026-11-23;鸿蒙为真机 debug hap,macOS 为
  `swift build -c release` 组装的临时 .app,iOS 为 iPhone 18 Pro 模拟器):
  - **鸿蒙**:四项默认全开且可点;全关后底栏 4→3 格、局域网行消失、播放页分页点 3→2、
    投播按钮消失;force-stop 重启仍为关;直播 CNR-1 在播时关电台 → 当场停止;恢复后回 4 格。
  - **macOS**:全关后分段 3 格、局域网行消失、播放页分页宽 2520→1680(三页→两页)、
    AirPlay 按钮消失、开关读回 0;kill + 重开仍保持;直播 CNR-1 在播时关电台 →
    播放器关闭、分段切回「发现」;恢复后 4 格、分页 2520、AirPlay 按钮回来。
    另验窗口尺寸:设置窗拖角 460×588 → 572×692 → 692×782、缩到下限钳在 460×588 帧
    (内容 460×560 + 标题栏),⌘W 关闭再 ⌘, 重开仍可拖;局域网面板 AX 实测 460×560、
    内部滚动区 420×406(原 460×170 / 420×30)。
  - **iOS**:默认全开为 5 格 + 局域网区块,播放页有 AirPlay 与「逐字稿」按钮;
    全关后 4 格、局域网区块消失、播放页无 AirPlay、无「逐字稿」(用无 transcriptUrl 的内置引导集);
    直播 Fm891WebHits 在播时关电台 → 播放停止;kill + 重开仍是 4 格;恢复后 5 格,
    `Library/Preferences/com.yuyin.reverb.plist` 里四个键读回均为 true。
    界面输入走 DeviceHub(Xcode 27.2 这一版不含 Simulator.app),交互类项目只到模拟器。
- **iOS 真机复验**(2026-11-23 晚,iPhone 16 Pro,Debug 包经 `devicectl` 安装):默认启动 5 格;
  四项全 NO 的启动参数 → 4 格,播放页无 AirPlay、无「逐字稿」;去掉参数重启回 5 格。
  **单开关隔离**(每次只给一项 NO,其余默认):只关电台 → 4 格,播放页 AirPlay 与「逐字稿」都在;
  只关投放 → 5 格、无 AirPlay、「逐字稿」在;只关逐字稿 → 5 格、AirPlay 在、播放页无「逐字稿」;
  只关局域网 → 5 格、播放页两个入口都在。即每个开关只挪自己对应的入口,不连带其它。
  真机上点按类项目(sheet 内切换、直播即时停止、杀进程持久化、设置列表深处的局域网行)
  仍只到模拟器 / 代码路径 —— 本机 WDA 安装反复失败(`host_command_failed`,2026-11-09 起),
  能替的用启动参数替。期间修掉一个坑:启动参数按**字符串**进 NSArgumentDomain,
  `object(forKey:) as? Bool` 读不到,四项全 NO 被 `?? true` 静默忽略(H291)。
  免费 Personal Team 签不了 App Group,真机调试包构建时用空 entitlements 临时覆盖,
  仓库签名材料与 entitlements 文件未改。改完共享层后 iOS 编译门 8 条全过、
  macOS `swift test` 112/0、`swift build -c release` exit 0。
- **搜索历史与语音搜索的验收边界**:四端编译门通过、五语种资源体检 exit 0。
  **Android(Pixel 3 debug 包)与鸿蒙(Mate 60 debug hap 覆盖安装)已真机实跑**(2026-11-23):
  同意门按新版本重弹且含新段落(Android 这一轮重新同意过);真搜入历史、面板列出、行尾 × 单删、
  表头「清空」走二次确认(`清空搜索历史？/清空后无法恢复。`)后落盘为 `[]`(Android 那两条历史
  用夹具写入,删前确有两条);语音链路 —— 首次点麦克风弹系统授权(鸿蒙那版带新理由句)→ 录制态 →
  停止 → 本机模型加载(Android 首拷 228 MB,鸿蒙 2874 ms)→ 识别出字后自动填框并检索
  (Android 环境音识别 30 字、鸿蒙 Mac TTS 识别 1 字)。
  **macOS / iOS 仍是零帧**:只到 `swift test` 与编译门,历史面板与语音交互一帧没点。
  **未跑**:30 秒自动停、离开页面取消录音、鸿蒙语音 Worker 与整集转写并发、识别空串的那句提示
  (鸿蒙静音那轮 `字=0`,输入框保持空、未写历史,但提示未见)。两处 Store 的增删是纯逻辑,
  本轮尚未补单测。
- **发布产物**(2026-11-24,四端都已重打;对应源码面的 `-newer` 检查均为空):
  - Android:`android/dist/reverb.apk` **270,327,060 B / 10:01:21**,
    sha256 `7c18e84c12ae7399ab920fd59c446fc7424584e96c3aefba227146d39e67da73`;
    mapping 50,602,488 B,sha256 `42e7c7b1c24257f60db03d39aaa63ceef1298ba178211dfe564d90a94f8b57f3`。
    版本 1.1.0(11),v2/v3 发布签名通过;native/model、种子、电台精选、`radio_full_enabled`
    与三项权限解包读数均符合预期,审计阴性对照能报 FAIL。
  - HarmonyOS:`harmony/dist/reverb.app` **182,064,631 B / 10:01:40**,
    sha256 `3debba3cb9691f683caddec7ec49fb0a4f4d2897147690ae2cf38cf657e41cbc`;
    `reverb-symbol.zip` 14,975,663 B,sha256 `f9bb27801e4e9264288cee25dadd45e13a51211305c8056bf9012ca2f1643fad`。
    嵌套 HAP 为 1.1.0(1000010) release,模型、词表、native 库与随包电台清单都在。
  - macOS:`macos/dist/余音-Reverb-1.1.0-universal.dmg` **6,842,799 B / 10:06:38**,
    sha256 `c208619bc372a7736bd3b88d76fc9ea97dac2c9d0b065066e0a07f043fcea266`。
    主程序与 widget 都是 `arm64 + x86_64`,ad-hoc 签名与解包断言通过。
  - iOS:`ios/dist/reverb-ios-1.1.0-4-development-signed.ipa` **3,291,567 B / 10:08:40**,
    sha256 `983344f1cde568e8e3c758ff0a71797d52b037155a0734cbaaed1cd019f86105`。
    标准 App Store `--export` 仍被免费 Personal Team 挡住(`No Accounts` / App Group 描述文件不匹配),
    手工 development 导出又因 Xcode managed profile 不能按 manual profile 使用而失败。
    最终从已验证的 Release app 复制 bundle,嵌入现有主 app / widget 开发描述文件并按描述文件
    Entitlements 签名;`codesign --verify --deep --strict` 通过。它只登记 1 台设备,
    描述文件 2026-11-30 到期,**不是 TestFlight 包**。
  - GitHub Releases 不允许 `.app` 扩展名,鸿蒙发布包另压成
    `harmony/dist/reverb-harmony-1.1.0.app.zip`(**181,877,498 B**,sha256
    `cabbb625fd2254aedad003f0cda2a1367cf8bd1dc646f54e85be5464dedd1740`),
    解压后只有原始 `reverb.app`(182,064,631 B);正式包与符号包本身不变。
  - 重打前的旧发布物已归档到四端 `dist/_backup-pre-1.1.0-20261124-090835/`,各带 `SHA256.txt`。
  - GitHub `reverb-cast` 1.1.0 已正式发布(Release ID `456272074`,`published_at`
    `2026-11-24T11:05:37Z`),`releases/latest` 与真实 tag `1.1.0` 均指向该版本;五份正式资产的
    name / size / GitHub digest 与本地 SHA-256 逐项一致,匿名页面与五份资产 Range 下载分别返回
    200 / 206。APK 直传反复被边缘连接重置,最终拆成 17 段上传,由一次性 Actions
    [run 45380590392](https://github.com/cxyxlxdm/reverb-cast/actions/runs/45380590392)
    验哈希拼回并上传,成功后分段与工作流均已删除。公开仓已从 `revert-cast` 更正为
    `reverb-cast`,旧 Release 地址匿名访问仍返回 200 并落到新仓。误传的重复件
    `-Reverb-1.1.0-universal.dmg` 仍在(维护者曾中断删除,本轮未动);正式下载名是 `Reverb.dmg`。
- 「局域网面板开着时关开关」无法构造:面板与功能开关都是模态弹层,打开面板后点不到开关;
  代码里 `if (!on) showLanSync = false` 只是防御。

---

## 1.0.9 — 2026-11-22(已发布)

> 本章记落地项与验收边界。**四端 dist 产物已按 1.0.9 重打**(包体读数见「工程要点与验收边界」);
> 对外版本说明已同步到 `docs/RELEASE-NOTES.md`。
> 已于 2026-11-22 发布至 GitHub Releases(公开分发仓 `revert-cast`),官网同步部署;
> 大陆商店与 TestFlight 仍待提交。

### 直播电台:顶层「电台」页(四端)

- 需求来自商店审核反馈:要一个单独管理 / 编辑直播电台的入口,并能搜索在线直播电台。
- 新增「电台」顶层页(Android / 鸿蒙 / macOS 四格,与另一格「随机电台」不是一回事):
  - **我的电台**:手动添加 / 编辑 / 删除,地址唯一,支持 news / music / talk / retro 四组。
    账本落 `stations.json`(Android 与鸿蒙 `filesDir`,Apple `Application Support/Reverb/`),与订阅账本同一形状。
  - **在线目录**:`radio-browser.info`(`de1` / `de2` 逐条回退),按名称搜索;不登录、不带用户标识,
    日志只记条数与错误类,不记搜索词与完整地址。
  - **内置精选**:16 条随包清单(`shared/radio/stations.json` + `sync.sh` 分发四端),只读;
    点「+」复制进自己的账本。合规口径与种子播客不同,脚本头已写明:四端都带。
  - **起播**:合成 `isLive=true` 的 `Episode`(`id=live:<url>`),与发现页粘地址同一条路径、同 id。
- 备份:`stations` 段进手动备份,**不参与局域网同步**(理由写在 `StationStore` 类头:同步的删除传播靠墓碑账本,
  给电台另开一套会把本轮拖进同步协议与两端 UI)。

### 目录结果探活过滤(四端)

- 需求同样是商店反馈:在线目录里连不上的台不该出现在列表里。
- 做法:目录返回后**先逐个探活**,判据与「粘贴直播地址」共用一个函数(`LiveStream.isPlayable`):
  响应头为 2xx/416,且 Content-Type 是 audio / HLS,或带 `icy-*` 头;每条约 5 s 超时、8 路并发。
  Apple 两端共用同一份共享层源码。
- 日志只记探活前后条数(`n=` / `probed=` 与错误类),不记搜索词、完整地址或主机名。
- **隐私口径变了**:探测会向结果里的每个电台主机各发一次只取响应头的请求,对方因此能看到 IP 与 User-Agent。
  四端同意页(Android / 鸿蒙各 5 语种、macOS / iOS 的 4 套 `.lproj`)与
  `docs/PRIVACY.md` / `site/reverb/privacy.html` 已同步;因当时 1.0.9 尚未发布,同意版本号不再二次 +1。
- 2026-11-22 实测(改前的独立探针):中国区热门 30 条里 7 条连接不上,原先会原样列出来。
- 装机复验(debug 包):Android 热门 30 → 28、鸿蒙 30 → 26,连不上的不再出现;
  日志只剩 `n=` / `probed=` 与错误类,批量探活不再打印第三方主机名。整页耗时约 10 s
  (8 路并发,上限由最慢的一批决定)。

### 电台台标缺失时的默认图标(四端)

- 用户反馈:自己加的电台常常没有台标,列表里留一块空白(或只有一块纯色)不好认。
- 做法:**默认图标垫在图片底下**,而不是"地址为空才画图标" —— 地址为空、图片还在加载、
  地址失效(封面 404)三种情况都露出同一枚图标,图片加载成功后整张盖住它。
  - Android:`Artwork` 底层 Box 常驻 `GraphicEq`(`Components.kt`);
  - 鸿蒙:`Artwork` 的 `Glyph(Sym.playing)` 不再按 `url` 分支(`Widgets.ets`);
  - macOS:`RemoteImage` 的占位从纯色矩形换成"纯色 + `waveform`"(`Theme.swift`);
    iOS 这枚占位原本就有,无需改。
- 2026-11-22 装机核对:Android「我的电台」里无台标的 BBC World Service、鸿蒙同一行、
  macOS 手动添加的 `ngcdn002.cnr.cn` 与热门列表里无台标的台,均显示默认图标;
  macOS 播放页封面也显示同一枚波形。
- ⚠️ 唯一没覆盖的是"有台标地址但图片 404"这一路的真机样本:逻辑上图标垫在底下、图片失败即透明,
  但这轮没有专门找一个坏台标复验。

### 投播(四端)

- 播放页新增「投放」(Apple 两端电台页工具栏也有一枚),把当前声音交给同一 Wi-Fi 下的设备,不经任何服务器。
- **Android**:自研 DLNA,不接三方库。`SsdpDiscovery`(`M-SEARCH` + MulticastLock) → 设备描述 DOM 解析 →
  `DlnaClient` 的 `SetAVTransportURI` / `Play` / `Pause` / `Stop`;直播用 `audioBroadcast`、点播用 `musicTrack`。
  投播成功本机只暂停(队列与位置保留),换集或停止时同步停掉设备那一路。状态机在应用级 `CastController`。
- **鸿蒙**:系统 `AVCastPicker`,复用已有音频 AVSession;不自己扫网、不加权限。
- **macOS / iOS**:系统 `AVRoutePickerView` 的 SwiftUI 包装(`RoutePickerView.swift`),路由由系统 AirPlay 负责。
- 关于「手机投到 Mac」:macOS 自带的「AirPlay 接收器」只接 Apple 设备的 AirPlay,
  **不是 DLNA 渲染端**,Android 的自研 DLNA 找不到它。2026-11-22 按维护者要求装了第三方
  **Macast 0.7**(未公证)做接收端,手机 → Mac 的 DLNA 链路已实测走通:
  SSDP 发现(`hits=1 renderers=1`)→ `GET /description.xml` 200 → `SetAVTransportURI` 200 → `Play` 200,
  接收端 mpv 的 `time-pos` 从 2.7 s 走到 6.7 s,「停止投放」后接收端回到 idle。
  三个坑记下来备查:
  ① Macast 在一个 **TCC 弹窗阻塞下启动的实例**会「单播 M-SEARCH 应答正常、组播 M-SEARCH 不回」;
    重启成单实例即恢复。两个实例可以同时绑 1900(`SO_REUSEPORT`),排查时先确认只有一个进程。
  ② 接收端会继承启动方的 `HTTP(S)_PROXY`(`ps eww -p <pid>` 可查),mpv 拉流也随之走代理。
  ③ 验收当天这台 Mac 的外网只有 ~1–2 KB/s(Cloudflare 测速直接超时),点播节目在接收端一直缓冲、
    判不出「能不能出声」;最终用 `python3 -m http.server` 把 32 s 测试音频从 Mac 喂给手机,
    再由手机投回 Mac,才拿到上面的 `time-pos` 读数。**换台外网正常的机器,点播投播应能直接复现。**

### 隐私政策版本 +1(Android / 鸿蒙 5→6;macOS / iOS 6→7)

- `radio-browser.info` 是新的第三方地址;投播会把音频地址交给局域网内用户选定的设备。
  两件事都写进了四端同意页与 `docs/PRIVACY.md` / `site/reverb/privacy.html`,并按口径 +1 重新征求同意。

### 播放页顶栏:去掉 ⋮,四颗动作挪到播放键下方一排(Android / 鸿蒙,2026-11-22)

- 用户反馈:播放页顶栏按钮已经装不下,投播键与收起键挨得太近;口径是**Android 端直接丢掉右侧 ⋮**。
- 根因(算术复核):1080px(392.7dp)屏、两侧各 24dp 后只剩 948px,而顶栏七颗控件
  (收起 + 投播 + 待播 + 倍速 + 睡眠 + 收藏 + ⋮,外加 6 道 8dp 间距)约需 1130px,
  ⋮ 被挤出屏幕,投播键贴住收起键(uiautomator 里两者的命中盒首尾相接)。
- 改法:顶栏只留 收起 / 投播 / 待播 / 倍速 / 睡眠 / 收藏,间距 8dp → 2dp(IconButton 自含 12dp 内缩);
  ⋮ 的四个动作(保存此刻 / 剪藏 / 写批注 / 盖章)移到播放键下方一排常驻。**只给图标不够读** ——
  第一版把「保存此刻」画成下载箭头,与列表行的「下载本集」同形,所以补回短标签
  `action_save / action_clip / action_note / action_stamp`(五语种新增,完整文案放不下四等分)。
- 装机验收(Pixel 3,debug 包):顶栏收起→投播的按钮盒间距 **69px**(图标间距 135px),最右一颗只
  超出内容区 17px(48dp 命中框的不可见外扩,视觉均在页边距内);四颗动作逐个点开 ——
  批注弹「记下这一秒」、盖章弹「盖一枚印记」、剪藏拉起系统分享面板(带此刻卡片)、保存弹确认后
  toast「已保存到相册」。`testDebugUnitTest` **119 条 0 失败**,`check-l10n.py` PASS。
- 窄屏实测(同一台机,`wm density` 临时覆盖后还原):**360dp 档六颗控件仍全在屏内**
  (右侧收藏距屏缘 15dp、左侧 24dp,余量被两端非对称吃掉,但无裁切);**320dp 档顶栏会溢出**
  (收藏整颗出屏、睡眠芯片折行)—— 但同一档的播放键一排**在改动前就破**(30 秒跳转的秒数竖排),
  即 320dp 本来就不是本应用的可用宽度,此次不按回归处理。
- **鸿蒙同轮跟进**(同一处装不下):本机逻辑宽约 374vp,收起 + 投播 + 队列 + 倍速 + 睡眠 + 收藏
  六颗之后,⋮ 同样贴住了邻居。改法与 Android 同形:顶栏只留这六颗,四个动作(保存 / 剪藏 / 批注 / 盖章)
  移到播放键下方一排常驻,短标签复用同一组 `action_save / action_clip / action_note / action_stamp`
  (五语种新增);全项目图标走 `SymbolGlyph`(本端 `Glyph`),不再用 `Image` 画 Symbol(见 H288)。
  盖章那格的颜色与无障碍文案随「这一集有没有章」变,不能走按值收参的 builder(H29),单独写在渲染处。
- 鸿蒙装机验收(Mate 60,debug 包):顶栏六颗齐全、⋮ 已消失;四颗动作逐个点开 ——
  批注弹「记下这一秒」、盖章弹印记网格、剪藏拉起系统分享面板(此刻卡片 495.95 KB)、
  保存弹系统「允许余音保存 1 张图片」,允许后 toast「剪藏已存入相册」。`hvigorw test` **69 条 0 失败**。
  第一版图标用错组件(`GlyphImage` 画 `sys.symbol.*`),真机上只剩四个字,换回 `Glyph` 后复验通过(H288)。
- **iOS / macOS 不需要改**:两端播放页顶栏本来只有三项(关闭 / 正在播放 / 投放),没有 ⋮;
  动作行本来就带文字排在播放键下方。iOS 本轮在模拟器上截图核对过顶栏,macOS 读代码核对(两端同形)。

#### 补:顶栏六颗的可见间距拉齐(Android,2026-11-22)

- 用户反馈:顶栏按钮间距不一样、不协调。**量的是墨迹边缘,不是布局盒** —— 上一版把
  48dp 的 `IconButton`(24dp 字形,自带 12dp 内缩)和贴边芯片混在 `spacedBy(2.dp)` 里,
  实测可见间距是 **30 / 16 / 2 / 2dp**:芯片那两对几乎粘死,与图标那对差出一个字宽。
- 改法:图标按钮换成自绘 `BarIconButton`(38dp 命中盒 + 24dp 字形,墨迹两侧合计约 8~9.6dp),
  芯片与圆形收藏外补 8dp 透明边,Row 间距归零 —— **让"墨迹/背景到布局边的空当"相等**,
  可见间距就落在同一档。不能用 `IconButton` 改 `.size()`:它内部强制
  `minimumInteractiveComponentSize()`,48dp 布局盒压不下去。
- 真机读数(Pixel 3,1080px / 2.75 px·dp⁻¹):六颗内部四道可见间距 **17.8 / 16.7 / 16.0 / 16.0dp**
  (此前 30 / 16 / 2 / 2),收起键与投播键之间仍是一整排的首尾留白(31.6dp),属分组间隔、不参与拉齐;
  与鸿蒙同口径(鸿蒙 `Row({ space: 14 })` 实测 13.8~14.8vp)。debug 与 release 包各量一次,读数相同。
  单测 **119 条 0 失败**、`compileReleaseKotlin` exit 0。

### 工程要点与验收边界

- **已验**:Android `:app:testDebugUnitTest` **119 条 0 失败**(其中投播 8 条)、`:app:compileReleaseKotlin` exit 0;
  鸿蒙 `hvigorw test` **69 条 0 失败**、`assembleHap` BUILD SUCCESSFUL;`swift test` 全绿、
  `swift build -c release` exit 0、`ios/build-ios.sh` exit 0;`python3 tools/check-l10n.py` PASS。
- **已验(装机,debug 包)**:
  - 鸿蒙:电台页布局、随包精选、目录搜索(**de1 超时、de2 2.7 s 回 20 条**)、加进我的电台、
    直播播放(显示「直播中」、无进度条与倍速)、播放页投播按钮拉起系统选择器(无可用接收端,
    系统日志 `no cast`,符合预期 —— 没有真实电视 / 音箱)。
  - Android:电台页、热门列表(30 条)、目录搜索(`RadioDir` 日志 de1 **2.8 s 回 20 条**,BBC)、
    从目录加台(`StationStore add total=1`,同一路流在目录里随即变「已在列表里」)、编辑(分组改为「新闻」
    并写回)、手动添加入口、直播播放(BUFFERING→READY 且时长未知,播放页「直播中」、无进度条与倍速)。
    投播弹层显示 SSDP **扫到 3 台 renderer**(TCL / 极光 TV 等,友好名与型号来自设备描述解析);
    当天另装了 Macast 做接收端,选中它之后发现 → 描述 → `SetAVTransportURI` → `Play` 全通,
    接收端真实出声(读数见「投播」一节);**未投到客厅的电视上**——那会在真实设备上出声,留给维护者点。
    未验:删除流、备份里 `stations` 段、以及整套界面的其余路径。
  - macOS(2026-11-22,本机 `swift build -c release` 出的 `.app` 直接运行,未打 dmg):
    同意页显示的是**补过探活说明的新正文**;电台页热门列表 `[RadioDir] ok n=29 probed=30`(30 条里藏掉 1 条);
    手动添加一路 HLS(`ngcdn002.cnr.cn`,名称留空自动取名)、无台标显示默认图标;
    点行内播放键后 `AVPlayerItem readyToPlay`、播放页「直播中」、无进度条;
    工具栏与播放页的投播按钮均在,但**本机没有 AirPlay 接收端**,没有真实路由可选。
    未验:编辑 / 删除电台、macOS 的局域网同步、其余页面。
- **iOS 模拟器(2026-11-22,Xcode 27.2 / DeviceHub)**:同意页 → 五格导航(发现 / 电台 / 追更 / 音阁 / 设置);
  电台页热门列表(探活后过滤)、手动添加一路直播(地址校验报错、探活失败被拒、成功加入并自动取 ICY 台名)、
  无台标显示默认图标、直播播放(迷你播放条显示「● 直播中」,切 tab 仍在)、发现 / 音阁 / 设置页均打开过。
  未验:AirPlay 路由面板(模拟器没有可用路由)、真机安装与 TestFlight。
- **未验**:AirPlay 投到真实 Apple 设备;Android / 鸿蒙投到真实的第三台设备(电视 / 音箱)。
- **装机时抓到的真问题**:radio-browser 的响应耗时随 `limit` **超线性**增长 —— 2026-11-22 实测
  同一关键词 `limit=50` 要 31.8 s、`20` 只要 2.5 s;热门 `40` 要 9.4 s、`30` 只要 2.6 s。
  原先 50 条稳定撞上三端 12~20 s 的读超时,用户看到的是「目录连不上」。已把两端默认值压到
  热门 30 / 搜索 20,鸿蒙与 Apple 的超时提到 20 s(见 7f529d7)。
- 设备描述解析从 `XmlPullParser` 换成 **DOM**:JVM 单测里 `XmlPullParserFactory` 是 android.jar 的 stub,
  会把解析静默打回 null,单测会误判成"没有设备"。

### 四端 1.0.9 产物(2026-11-22 16:11–17:29;Android 于 16:55 因顶栏改动、17:29 因间距拉齐(含注释同步)重打,鸿蒙于 17:15 因顶栏改动重打,`-newer` 全部 0 命中)

- **Android** `android/dist/reverb.apk` 270,294,292 B @17:29:15,sha256 `e5ba9a07…0bec`;
  `aapt2 dump badging` = versionCode **10** / versionName **1.0.9**;解包按硬规矩 1 五项为 **4 / 1 / 1 / 13 / 2**;
  权限 14 项,关键三项(RECORD_AUDIO / REQUEST_INSTALL_PACKAGES / ACCESS_LOCAL_NETWORK)全在;
  证书 DN 为 **CN=Yuyin Reverb**(`build-release.sh` 的调试证书闸通过)。
  mapping 50,015,204 B 与包同批(sha256 `54f141e9…e94e`;只改注释那次重打不改变 mapping,哈希与 17:26 相同);
  17:26 那份(注释同步前)与 16:55 那份(间距拉齐前)按 H204 分别归档至
  `dist/_archive/reverb-1.0.9-vc10-20261122-1726-preCommentSync.sha256`
  (270,294,292 B,sha256 `e318623e…81af` / `54f141e9…e94e`)与
  `…-1655-preSpacingFix.sha256`(270,294,292 B,sha256 `90b5dd19…79d0` / `3d894650…a0d`);
  更早的顶栏改造前那份(sha256 `d9d7642f…0871` / `ed84f598…df2d`)归档在 `…-1655-preTopBarFix.sha256`;
  在架 1.0.8 的 mapping(49,062,344 B,sha256 `69982b15…8015`)已归档至
  `dist/_backup-1.0.8-mapping-published-20261122/`。
  新包资源里可检出 `action_clip` / `action_stamp` 两个新键 —— 这是它区别于 preTopBarFix 那份的判据
  (两者字节数恰好相同,R8 混淆后的 `PlayerAction` 符号名已不可 grep)。
  真机覆盖安装后顶栏读数 17.8 / 16.7 / 16.0 / 16.0dp,与 debug 包一致。
- **鸿蒙** `harmony/dist/reverb.app` 182,044,983 B + `reverb-symbol.zip` 14,969,124 B @17:15:57,
  sha256 `c9025023…fbd9` / `006051ee…6d36`;嵌套 `entry-default.hap` 解包 **2 / 3 / 1**、
  `pack.info` = **1000009 / 1.0.9**;`debugKey` 断言无命中。`resources.index` 里可检出 `action_stamp`
  —— 这是它区别于改造前那份的判据;改造前 16:11 的构建(182,044,168 B / 14,968,920 B,
  sha256 `fa3a6f29…6fda` / `c159a6c7…5619`)已按同一口径留档至
  `dist/_archive/reverb-1.0.9-vc1000009-20261122-1611-preTopBarFix.sha256`。
- **macOS** `macos/dist/余音-Reverb-1.0.9-universal.dmg` 6,622,867 B @16:11:12,sha256 `d48502ad…505a`;
  `package.sh` 验收段全过(架构集合 arm64 + x86_64、判据词、4 套 `.lproj`、`codesign --verify`)。
- **iOS** `ios/dist/reverb-ios-1.0.9-3-unsigned.ipa` 3,152,950 B @16:13:13,sha256 `4d0a71ab…3379`;
  `build-ios.sh` 编译门(不签名)全过(判据含版本、后台音频、本地化集合、内置物料、图标、arm64)。
  ⚠️ 这份**未签名,不能安装**,只作归档;TestFlight 仍卡在免费 Personal Team 取不到分发描述文件
  (见 `docs/IOS.md`),不是打包问题。
- **mtime 判定**:`-newer` 对 Android `app/src` + `shared/`、鸿蒙 `entry/src` + `shared/`、
  macOS `Sources/Localization/Info.plist/Package.swift` + `shared/`、
  iOS `Reverb`/`Localization` + 共享 `Data/Playback` 逐个查,四端均 **0 条比包新**。
- **发布(2026-11-22)**:GitHub Releases `1.0.9` 已发布(公开分发仓 `revert-cast`):
  `reverb.apk` 270,294,292 B / sha256 `e5ba9a07…0bec`,`Reverb.dmg` 6,622,867 B / sha256 `d48502ad…505a`,
  与本地 dist 逐字节一致;公开仓 README 已同步为 1.0.9。官网 `site/reverb/` 已部署
  (index / privacy / 4 张 `shots/`,仓库—服务器—线上三方 sha256 相等)。
  商店提交 kit 与截图已按硬规矩 20 重拍重建:Android / 鸿蒙各 8 张(2026-11-22 18:44),
  kit 分别为 182,275,473 B(sha256 `d2b1be10…d5a2`)与 200,960,274 B(sha256 `976dee31…e521`);
  流水线与逐版记录见本地 `docs/STORE-OPS.md` 二十。
- **未做**:大陆商店与 TestFlight 尚未提交;iOS 1.0.9 仍只有未签名归档包。

## 1.0.8 — 2026-11-18(已发布)

> 已发布;对外口径见 `docs/RELEASE-NOTES.md` 的 1.0.8 一节。本节保留内部落地记录
> (含当时未重打的端与遗留项,不再改动)。
>
> **版本号**:四端都已改到 1.0.8 —— Android `9` / 鸿蒙 `1000008` / macOS `1.0.8(5)` /
> iOS `1.0.8(2)`。章节移植到鸿蒙与苹果两端时各自动了源码,版本号随之更新。

### Android:播放条 X 的粒子消散与鸿蒙对齐(2026-11-16)

- 用户反馈:点 X 之后 Android 是「稀疏的大方块」,鸿蒙才是粒子消散。查下来是三处叠加:
  1) 粒子矩阵量的是播放条**外面带让位 padding 的盒子**(≈330px)而不是胶囊本体(154px),
     行数按矩形高算 ⇒ 步长 39px、单块 32–44px、总数只剩 ~230;
  2) 粒子画布挂在带 `statusBarsPadding()` 的容器里而矩形是根坐标,整群碎片被画低一个状态栏;
  3) 撒粒子在 `LaunchedEffect` 里,晚一帧,录屏能看到「条子没了、粒子还没出」的一帧。
- 修法:单独量胶囊本体喂给粒子层、画布用 `positionInRoot()` 换算、撒粒子挪到组合期;
  并把稀疏度参数**逐字对齐鸿蒙**(8.5 行、碎片 0.35~0.70 × 步长、出生 0~60ms 延迟、中段灰色 `#8A8D93`)。
- 验收:Pixel 3 release 包覆盖安装后录屏抽帧 —— `logcat` 读到 451 粒、
  `rect=Rect.fromLTRB(66.0, 1769.0, 1014.0, 1923.0) step=18.1`;第 21 帧起爆、≈100ms 铺满、
  ≈730ms 尾迹散尽,无空帧。**鸿蒙与 macOS 本轮未改动**(鸿蒙是效果基准)。
  逐条现象/根因/读数见 `docs/TROUBLESHOOTING.md` **H285**。
- 发版收尾(2026-11-18):四端代码合入 `feat/1.0.8` 并推送;Android 包按本版重打
  —— `android/dist/reverb.apk` **270,204,108 B @11-18 21:23:35**
  sha256 `f993443f…3c973`,mapping 49,062,344 B;解包四项 **4 / 1 / 13 / 2**、
  权限 13 条、`versionCode 9 / versionName 1.0.8`;`-newer` 对 Android / 鸿蒙 / macOS
  各 **0** 命中。商店提交套件里的 apk 与 mapping 已同步替换。
  ⚠️ 鸿蒙与 macOS 的 dist 产物已晚于各自源码(11-15 出包),本轮**没有重打**。

### 鸿蒙:targetSdkVersion 升到 26.0.0(2026-11-11)

- 两个 product 的 `targetSdkVersion` 从 `6.1.0(23)` 升到 `26.0.0`(平台要求);
  `compatibleSdkVersion` **保持 `6.1.0(23)`**,不缩小可安装设备范围。
- API 26 起的版本写法**不带括号**:写成 `"26.0.0"`,不是 `"26.0.0(26)"`,否则 hvigor 报错。
- 验收:`assembleHap` BUILD SUCCESSFUL;产物 `module.json` 读出
  `targetAPIVersion=260000026` / `minAPIVersion=60100023`;`hvigorw test` 30 条 0 失败;
  Mate 60 覆盖安装成功并启动(进程非空)。
- `build-profile.template.json5` 同步更新(它此前还停在 `6.0.2(22)`,与真实配置不一致)。

### Android:targetSdk 升到 37(Android 17)(2026-11-15)

- `compileSdk` / `targetSdk` 从 34 升到 **37**;构建工具链随之升到 **AGP 9.5.1 / Gradle wrapper 9.9.1 /
  Kotlin 2.2.10(AGP 9 内置)**,新增 `org.jetbrains.kotlin.plugin.compose` 2.2.10,
  去掉 `kotlinOptions` / `composeOptions` 与老 `applicationVariants` 接口(产物改名改走 `androidComponents`)。
  Compose BOM 仍是 2024.06.00,本轮未动。
- **Android 17 的「本地网络」是新的运行时权限**(`ACCESS_LOCAL_NETWORK`,危险级别):
  mDNS 发现与局域网同步的 47820 直连都要它。manifest 已声明;首次打开「设置 → 局域网同步」时按
  `SDK_INT >= 37` 请求一次,拒绝会明确提示「没有本地网络权限,无法发现或连接另一台设备」(五语种),
  Android 16 及更早不弹。隐私政策、官网隐私页与同意页文案同步补了这一句。
- 验收:`:app:compileReleaseKotlin` exit 0、`:app:assembleDebug` 成功、`:app:testDebugUnitTest`
  **89 条 0 失败**(AGP 9 已没有 `testReleaseUnitTest`);API 37 模拟器上拒绝/允许两条路径都走通,
  允许后与 Pixel 3 手动地址配对成功(两端同码 `542 933`);Pixel 3(Android 12)不弹框、面板直接打开。
  解包 `dist/reverb.apk` = **270,179,532 B @21:04:22 sha256 `9442a1bc…`**,
  `aapt2 dump permissions` **13 项**(新增项第 9 行),其余判据 4/1/13 与 `-newer` 0 命中不变;
  签名 `CN=Yuyin Reverb`。
- 未验:大屏(≥600dp)强制可调整性只核了 manifest(本应用没有方向/大小锁定),没有平板模拟器实跑;
  Android 17 的其它行为变更未逐条评估。逐条踩坑见 `docs/TROUBLESHOOTING.md` **H282**。
- 工程要点:`android.enableR8.fullMode=false` 在 AGP 9 已是弃用警告(默认 true,AGP 10 移除)。
  本轮**不改**(改它等于换 R8 行为,sherpa 的 keep 规则要重验);升级 AGP 10 前必须先做那一步。

### iOS:锁屏 / 灵动岛实时活动(2026-11-15)

- 新增 Live Activity:**真的在播时**锁屏与灵动岛常驻一张播放卡(集名、频道名、已听 / 剩余时间,
  以及上一集 / 播放暂停 / 下一集)。暂停保留 15 分钟,换集先撤旧再起新,同一时刻只有一条;
  直播显示「直播」而不画进度。进度用绝对时间锚点交给系统走,稳态播放**不主动 update**。
- 契约放共享层(`macos/Sources/WidgetContract/PlaybackActivity.swift`,App 与扩展编译同一份),
  控制键走 `LiveActivityIntent` 经 `WidgetCommandCenter` 交回 App,不打开界面。
- **不依赖 App Group**:免费团队签名拿不到组容器时主屏卡片退空态,锁屏 / 灵动岛照常工作
  (`WidgetBridge.flush()` 里 sync 提到容器判据之前)。
- `Info.plist` 新增 `NSSupportsLiveActivities=true`;`build-ios.sh` 编译门加第 2b 条断言
  (缺这个键时活动**静默不出现**,没有任何运行时症状)。
- 验收:编译门 8 条全过;模拟器(iPhone 17 / iOS 27.2,adhoc、无 App Group)实跑 ——
  SpringBoard 注册活动、chronod 拉起扩展、锁屏行与灵动岛三形态都被渲染器判 `LIVE`;
  25 秒稳态播放 `Activity did update` = 0 次;结束 / 换集各一拍。
- 未验:实际观感与按键点按(本机没有 Simulator 图形界面),真机(签名 `No Accounts` / `No profiles`)。
  逐条踩坑见 `docs/TROUBLESHOOTING.md` **H283**。

### 局域网同步:跨设备播放进度交接(2026-11-15)

- 两台设备在同一 Wi-Fi 下打开「局域网同步」并完成合并后,正在播放的一方会让另一台看到
  「另一台设备正在播放 / 暂停在这一集 … · 12:34」,点「在此设备继续」就从那一秒接着听;
  接力时播放方先暂停、接手方按网络往返补上半程,两端不会同时出声。
- **不自动接管、不自动播放**;关掉页面连接即断,不后台常驻;直播流不参与交接。
- 四端同一套协议:复用同步已完成的那条加密连接(`hello` 带 `live: true`,老版本忽略后照旧断开),
  播放中每秒一条状态、暂停 / 跳转 / 换集立即补;位置按时钟偏差外推,样本不足时界面写「约 12:34」。
- 验收:Pixel 3 ↔ Mate 60 真机双向 —— Android 播→鸿蒙接(Android `state=3 position=371601` → 暂停
  `375090`,鸿蒙面板改「暂停在这一集 · 6:15」并从那里起播)、鸿蒙播→Android 接(鸿蒙日志
  `交接暂停 … at=442778ms`,Android `state=3 position=445799` 起播);交接中关面板,对端显示
  「另一台设备已离开,交接结束。」。鸿蒙 `hvigorw test` 全绿、`assembleHap` 成功。
- 修了一个只在鸿蒙出现的界面问题:交接那一行文字不随状态刷新(屏幕上一直写「另一台设备还没有在播放任何内容。」,
  下面的按钮却已可点)—— `@Builder` 按值收参导致 `build()` 重跑而 `@Builder` 内不重组,已改为内联,见 **H284**。
- 未验:macOS / iOS 面板上的交接运行(Apple 侧只有编译门与单测);三台以上设备;弱网 / 掉线恢复。
- 工程要点:交接新增一条数据流(当前集标题、封面、音频地址、位置与播放态,只发给已配对设备),
  隐私政策、官网隐私页与同意页各补一句,隐私版本 +1(Android / 鸿蒙 5,macOS / iOS 6)。
- 本版重打(22:39):`android/dist/reverb.apk` **270,204,108 B**,sha256 `df1a0aab…c8e0`,
  解包 `lib/model=4 / seed=1 / 源名=13 / permissions=13`,`resources.arsc` 里能数到
  `lan_handoff_take|lan_handoff_paused` = 2;`harmony/dist/reverb.app` **182,019,385 B**,
  嵌套 `entry-default.hap` 里 model=2 / lib=3、`resources.index` 里 `lan_handoff_take` = 1。
  两端 `-newer`(括号版)均 0 命中;Android mapping 与鸿蒙符号包同批落盘。

### 鸿蒙:服务卡片补上封面与播放控制(2026-11-12)

- 卡片上原来**不显示封面**(只留兜底图标),现在三档尺寸都显示当前集封面;
  换集后封面也会跟着换,不会停在旧的那一张。
- 卡片上多了播放控制:中 / 大卡片是「上一集 / 播放暂停 / 下一集」一行,方形小卡把播放键压在封面上;
  按下去**只在后台改变播放状态,不拉起应用界面**,图标跟着翻面。点封面或文字仍然进播放页。
- 应用没在运行时按卡片上的播放键也能起播:冷启动会先把上次那一集恢复到"按下就出声",再执行动作。
- 鸿蒙卡片选择器里的说明文案同步改成「可直接播放、暂停或切集」(五语种)。
- 验收:Mate 60 覆盖安装;2×2 / 2×4 / 4×4 三档封面、播放/暂停翻面、暂停回翻、
  上下集动作到达(当时上下文只有一集,画面不变,切集在下一节修好)、强杀后从卡片冷启动起播;
  `hvigorw test` 45 条 0 失败。逐条现场与根因见 `docs/TROUBLESHOOTING.md` H266。

> **工程要点**
> - 封面必须走 `formImages` + `memory://<键>`;键**随封面变化更换**,同一张要复用
>   (每次更新都换会每 5 秒重解码一次封面,见下一条)。
> - 播放态单独落 `widget_state.json`(只有一位),不往与 Android 共用的
>   `playback_state.json` 里加字段;进程被强杀留下的 `true` 由下次冷启动纠回。
> - 卡片按键走 `postCardAction` 的 `call` + `EntryAbility` 的 `callee`;
>   `CalleeCallback` 必须返回 `rpc.Parcelable`。
> - 播放 / 暂停图标在 `@Builder` 内部读状态 —— 参数是按值快照的,传进去不会翻面。

### 鸿蒙:服务卡片三处修正(2026-11-12)

- 卡片进度现在跟着播放走:刷新从 20 秒一次缩到约 5 秒一次,进度条按 0.1% 步进,
  不再出现"时间定住、进度条半天不动一格"。
- 按播放 / 暂停时封面不再重新加载闪一下 —— 同一张封面沿用同一份图片数据,只在换集时更换。
  按下时整卡轻微回弹是系统卡片统一的按压效果,第三方应用无法关闭。
- 上一集 / 下一集真正能切了:单集起播留下的"只有一集"的上下文,会按**本地频道缓存**
  自动补成当前节目那一列(不联网);切走再切回,进度停在原来的位置。
- 验收:Mate 60 覆盖安装;8 秒内卡片时间 `1:06:45 → 1:06:55`;`widgetNext / widgetPrev`
  分别切到下一集、回到上一集(`resume=4000486ms`);冷启动 `上下文补全 ctx=50@1`;
  `hvigorw test` 45 条 0 失败。根因与证据链见 `docs/TROUBLESHOOTING.md` H267。

> **工程要点**
> - 推送节奏必须与可感知的精度配对:时间按秒读,推送就要到秒级;百分比按 1% 取整,
>   80 分钟的节目要 48 秒才动一格 —— 两者一起改才成立。
> - 卡片推送与进度落盘错开半个周期(`ticks % 10 === 5` 推卡片、`=== 0` 落盘),
>   否则卡片读到的是还没写下去的那一份,永远落后一跳。
> - "整张卡在动"要拆开:平台按压回弹(关不掉)与我们换图片键导致的重解码(要修)。
> - 上下集依赖队列上下文;`play(e)` 是单集上下文,补齐要读本地频道缓存,
>   而且 `restoreFromState` 里 `this.current` 还是 null —— 补全钩子必须显式传入那一集。

### 鸿蒙:点卡片直接进播放页(2026-11-12)

- 点桌面卡片不再"先看到首页、再滑进播放页":冷启动与热启动都直接落在播放页,
  过渡期间只显示与页面同色的底,不再露出首页那一帧(也没有滑动转场)。
- 修掉一条冷启动意图丢失:应用没在跑时点卡片,原先会因为"会话态还在异步恢复"被当成没有内容,
  静默留在首页;现在以盘上的会话为准,等它就绪再进播放页。
- 验收:Mate 60 覆盖安装;冷启动 `cur=恢复中 → push 完成 size=1`,点完立刻截图是系统启动图、不是首页,
  随后直接是播放页;热启动 `cur=已就绪 → push 完成`,同样直达。根因见 `docs/TROUBLESHOOTING.md` H268。

> **工程要点**
> - "有没有会话"看 `playbackState.snapshot.current`(盘上那份),不看内存里的 `player.current`
>   —— 恢复是异步的,`restore` 日志已出现时 `current` 仍可能是 null。
> - 需要等组件树就绪的导航,等待期要有不透明占位,并取消 push 动画(否则底层页面会露馅)。
> - 一次性意图只在真正执行导航时清零;先清零再判条件,意图会被静默吞掉。

### 鸿蒙:卡片进的播放页「返回直接退出」、封面只送一次、去掉「继续收听」(2026-11-12)

- 从卡片直接进的播放页,按返回**直接退出 App**,不再先退回首页再让用户按第二次;
  应用内自己展开的播放页(迷你条 / 播放批注)照旧返回首页。已经在播放页时再点卡片不会叠一层,
  返回仍是一次退出。
- 按卡片上的播放 / 暂停键时,我们这一侧的封面重解码与内容重排没有了:同一张封面只送一次图片数据,
  之后每次更新都不带 `formImages`,系统直接复用已解码的那张。换集时才重新送。
  (按下瞬间整卡 0.95 缩放仍是 Form Kit 平台行为,第三方无法关闭,与上一节同一结论。)
- 卡片上「继续收听」那一行小字去掉 —— 它不携带任何信息,标题现在从顶部开始排。
- 验收:Mate 60 覆盖安装;冷启动点卡片 `chevron` 返回与系统返回手势都得到 `[App] 退出` +
  `Ability state trtminated`、进程清空;应用内进播放页返回仍在首页(进程未退);
  启动后全程 `封面数据送出` 只出现 1 次(播放 9 秒 + 按一次卡片暂停后仍是 1 次),
  封面常显、时间从 `1:15:19` 走到 `1:15:59`;`hvigorw test` 45 条 0 失败。
  根因与证据链见 `docs/TROUBLESHOOTING.md` H269。

> **工程要点**
> - 卡片推进来的页面要自己记一个来路位,返回键的分支才分得清"这一步下面还有没有用户建的页面栈"。
> - `formProvider.updateForm` 是**增量合并**:不带 `formImages` 不会清掉已解码的图片,
>   所以图片只需在键变化或新卡片(`onAddForm`)时送。
> - 图片键由封面地址确定性推导(跨进程一致),进程内只记"上次送到哪个键"。
> - 删界面元素要连同数据位、构建字段、五语种文案一起删,否则留下永远读不到的死字段。

### Android:桌面小组件对齐鸿蒙(2026-11-12)

- 桌面小组件补上播放控制:2×2 方形卡把播放键压在封面上,2×4 / 4×2 / 4×4 三档各有一行
  「上一集 / 播放暂停 / 下一集」;按下去只在后台改变播放状态,不拉起应用界面,图标跟着翻面。
- 卡片上「继续收听」那一行小字去掉,标题从顶部开始排。
- 进度刷新从 20 秒一次缩到约 5 秒一次,进度条按 0.1% 步进;时间按秒读,不再出现"定住半天不动一格"。
- 点封面或文字仍然进播放页并装载成暂停态;从卡片进的播放页按返回直接退出 App
  (应用内自己展开的播放页照旧返回首页)。应用没在运行时按卡片上的键也能起播。
- 验收:Pixel 3 覆盖安装;四档排法渲染、播放/暂停翻面、上一集 / 下一集真正切集、
  强杀后从卡片冷启动起播、点卡片直达播放页且返回退 App、播放中时间 `6:47 → 6:57`(约 10 秒)。
  当时上下文有 81 集,单集上下文自动补全那条路径未在真机复现(代码已实现,release 包不可调试)。

> **工程要点**
> - 播放态另落 `widget_state.json`(Android 与鸿蒙同一形状),不往与 iOS / macOS 共用的
>   `playback_state.json` 里加界面字段。
> - 按键走显式广播 + `goAsync()`;冷启动时先把上次那集恢复到"按下就出声",再执行动作。
> - 进度落盘与卡片重绘错开半拍(`tickCount % 10 == 5`),否则卡片永远读到上一跳。
> - 单集上下文按本地频道缓存补成整列,不联网;补全结果留在组件运行时,换集时才重新算。

### Android:桌面小组件可以拉到整宽了(修复,2026-11-13)

- 5 列的桌面上,小组件原先最宽只能拉到 4 列、右边永远差一格;现在可以拉满整宽
  (仍受桌面列数封顶,竖屏最多 4 行高)。
- 验收:Pixel 3(5×5 桌面)覆盖安装后把卡片左右手柄拖到边缘,占满 5 列;
  `dumpsys activity top` 读回 `cell(0,1) span(5,2)`,发布包 XML 读回 `maxResizeWidth=1000dp`。
  根因与推算见 `docs/TROUBLESHOOTING.md` H271。

> **工程要点**
> - 上限不是桌面列数说了算:Launcher 按 `maxResizeWidth / 该 profile 的 cell 宽` 算,再对**所有方向**取最小值 ——
>   横屏 cell 比竖屏宽一倍多,500dp 在横屏只够 4 列,竖屏就一起被按死在 4 列。

### iOS / macOS:小组件补上播放控制(2026-11-12)

- iOS 主屏与 macOS 小组件三档尺寸都补上播放控制(iOS 17 / macOS 14 起):小卡把播放键压在封面上,
  中卡控制行靠左,大卡控制行居中;按下去只在后台改播放态,不拉起界面。
  macOS 13 只能显示卡片与进度,按键那一层不出现(平台没有 App Intents 的交互小组件)。
- 去掉「继续收听」小字;进度按 0.1% 步进、播放中约 5 秒推一次(原先 20 秒)。
- 卡片契约 `WidgetState` 去 `label`、加 `playing`、`percent` 从整数改为一位小数;
  解码器对旧文件容错(整数值按小数读)。
- 验收:iOS 模拟器写入 `widget_state.json` —— `percent=25.1`、`time=4:11 / 16:41`、
  `playing=false`、封面副本 `widget_art.jpg`(70,520 B);macOS 本机运行 App 写出
  `percent=26.1`、无 `label` 字段;两端编译门 exit 0,`ReverbWidget.appex` 在包内。
  **未验**:把卡片真正加到主屏 / 通知中心看渲染与点按钮(本机没有 Simulator 图形界面,
  加卡片需要人点一下)。

> **工程要点**
> - 控制意图 `ReverbWidgetControlIntent`(`AudioPlaybackIntent`)放在共用的
>   `macos/Sources/WidgetContract/WidgetControlIntent.swift`,iOS 两个 target 与 macOS 编译同一文件;
>   动作经 `WidgetCommandCenter.handler` 交回 App,不打开界面。
> - 未同意隐私时 handler 直接丢弃动作 —— 与主界面启动门同一条。
> - iOS 的工程文件是显式引用,新文件要同时加进 App 与扩展两个 Sources phase(见 H252 的教训)。

### 局域网同步:删除会传播了(Android + macOS + iOS)(2026-11-12)

- 一台设备上**取消订阅 / 取消收藏 / 删印记 / 删批注**,下一次同步时对端也会删掉,
  不再被"并集"带回来。本地重新添加同一项会撤销那次删除。
- 删除记录保留 90 天:超过就不再参与合并,账本不会无限长。
- 历史与收听统计不参与:前者按较新时间取、后者按设备各记各的,本来就没有"删一条"的语义。
- **已知限制**:删除优先于对端快照 —— A 删掉、B 在同步前重新订阅,这一次仍会被删掉;
  订阅和收藏没有"最后修改时间",证明不了谁更晚。要彻底解决需要给每条记录带逻辑时钟(未做)。
- **鸿蒙端 2026-11-13 起已接入局域网同步**(见下一节),墓碑同样生效。

> **工程要点**
> - 账本是两份同契约实现:Android `sync/SyncTombstones.kt`、Apple `Sync/LanSyncTombstones.swift`
>   (iOS 直接编译同一份),文件 `sync_tombstones.json`,`{"version":1,"items":[{kind,id,deletedAt}]}`。
> - 快照多一段 `tombstones`;合并顺序固定为「并墓碑 → 按墓碑删本地 → 过滤快照同 id → 常规 apply」。
>   顺序反了,同一次同步里删掉的条目会被对端原样带回来。
> - 订阅键用归一化 feedUrl(与去重同一判据),不是频道 id:同一档在两端可能一个用 collectionId、一个用 feedUrl。
> - 备份恢复走过的 `addAll` 也会清墓碑(恢复 = 重新添加),否则"恢复旧备份 → 下次同步再删掉"。
> - 验收:Android 7 条单测(归一化 / 覆盖顺序 / 90 天剪除 / 重加清除 / 畸形远端)、Apple 2 条纯函数判据;
>   `:app:testReleaseUnitTest` 80 条 0 失败、macOS `swift test` 61 条 0 失败、
>   `swift build -c release`(含 `--product ReverbWidget`)与 iOS 编译门(版本 `1.0.8(2)` 7 条)exit 0。
> - **未验**:两台真机上的整轮「A 删 → 配对 → B 也删」;单测只证明账本与过滤判据。
> - 这一段最早一次 macOS 编译失败在默认参数上(`@MainActor` 类型里的 `nowMs()`),修法见 `docs/TROUBLESHOOTING.md` H270。

### 鸿蒙:接入局域网同步(2026-11-13)

- 设置 → 局域网 → 局域网同步,与 Android / macOS / iOS 同一套协议:六位配对码人工核对、
  ECDH P-256 + HKDF-SHA256 + AES-256-GCM、合并订阅 / 收藏 / 印记 / 批注 / 历史 / 收听统计。
- 删除墓碑随快照传播:对端的退订 / 取消收藏 / 删印记 / 删批注,本机下一次同步跟着删,
  不会把对面刚删掉的条目再带回去。
- 隐私同意页补上「局域网同步」那一段(五语种),与 Android / Apple 的同一份文案同口径。

> **工程要点**
> - `sync/` 下四份 ArkTS 实现:`LanSyncCrypto`(EC / ECDH / HKDF / AES-GCM)、`LanSyncProtocol`(帧与信封)、
>   `LanSyncMerge`(备份 v1 合并 + 墓碑)、`SyncTombstones`;发现走 `net/Mdns`(`_reverb._tcp`)。
> - **坑**:`cryptoFramework.HKDFSpec.algName` 只能写基名 `'HKDF'`;写成 `'HKDF|SHA256'` 会在
>   `JsKdfGenerateSecret` 里报 `build context fail.`(见 `docs/TROUBLESHOOTING.md` H273)。
> - 五语资源改完要用 `aapt2 compile` 而不是只做 XML 解析(裸撇号,见 H274)。
> - 验收(真机 Mate 60 ↔ Pixel 3,同一 Wi-Fi):两端六位码一致 → 双向合并(鸿蒙侧 新增 1/0/0/0/2/2,
>   Android 侧 6/1/2/0/17/9)→ 第二轮两端「没有新增」;在鸿蒙退订一条后同步,
>   Android `subscriptions.json` 7→6 且 `sync_tombstones.json` 留下对端那条记录。
> - ~~仍未实跑:鸿蒙面板的自动发现只有单向(对端能看到鸿蒙,鸿蒙看不到对端)~~
>   —— **2026-11-13 已修**,见下一节。

### 局域网同步:配对面板与自动发现修复(2026-11-13)

- 鸿蒙端「取消」「一致,开始同步」点不动的问题修好了:按钮的点击区从"只有一行字"扩到
  接近系统建议的 48vp,手指落在字的上下几像素也能点中。
- Android 在同一 Wi-Fi 下能自动发现鸿蒙设备了。此前系统发现服务收不到组播,
  面板打开期间补了一把组播锁,打开页面约 1 秒内列出对端。
- 「附近的设备」下面多一句「点下面的设备即可配对」。
- 手动地址空着时「连接」两端都显示为不可点,不再点了报一句「地址格式不对:」。

> **工程要点**
> - 鸿蒙 `onClick` 挂在 `Text` 上时命中区只有 18vp(46 px),配对态遮罩锁定 ⇒ 表现为"点不动";
>   `Row` + 14vp 内边距把它撑到 ≈46vp(见 H275)。`uitest dumpLayout` 的 `Text` bounds 不变,
>   要读 `Row` 或做功能点击验收。
> - Android 增 `CHANGE_WIFI_MULTICAST_STATE`(normal,无运行时弹窗),面板打开期间持
>   `WifiManager.MulticastLock`、关闭即释放;实测 Pixel 3 上系统 `mdnssd` 由此恢复收发组播,
>   0.7 秒发现对端(见 H276)。配对确认需要**两端各点一次**,只点一端 30 秒后报「连接已结束」。
> - 验收:Mate 60 ↔ Pixel 3(同一 Wi-Fi,debug 包);两端互列、配对码一致、两侧都报
>   「同步完成 / 两端已经一致」。
> - **2026-11-13 晚已按本批改动重打两端发布包并跑解包验收**:Android `reverb.apk`
>   270,259,537 B @20:53:24 sha256 `df219ec7…`,`aapt2 dump permissions` **12 项**
>   (含 `CHANGE_WIFI_MULTICAST_STATE`),`lan_peers_hint` 与新提示的中文串在
>   `resources.arsc` 各 1、组播锁 tag `reverb-lan-sync` 在 dex 1;鸿蒙 `reverb.app`
>   182,007,977 B @20:53:42 sha256 `192bf598…` + `reverb-symbol.zip` 14,952,820 B,
>   `module.json` 为 release、1.0.8 / 1000008,新提示的简繁两串在 `resources.index` 内。
>   两端 `-newer` 判据均 0 命中。

### 局域网同步:手动地址可用、配对码每轮都会变(2026-11-13)

- 鸿蒙同步面板里手动填入对方地址后,「连接」不再一直是灰的 —— 输入即变亮、可以点。
- 同一对设备每次配对的六位码都会变化(此前无论配几次都显示同一个码)。

> **工程要点**
> - 「连接」永远灰:按钮的 `enabled` 作为 `@Builder` 按值参数只求值一次,首帧 `manual` 为空
>   即冻成 `false`;改为在按钮那层直接读 `this.manual`(见 H277)。真机验证要用
>   `uinput -K -t` 走键盘驱动,`uitest uiInput inputText` 不触发 ArkUI `onChange`。
> - 配对码恒定:三端都把长期身份密钥当会话密钥做 ECDH,静态共享密钥 ⇒ 恒定 SAS、无前向保密;
>   身份缩到 `{deviceId, name, createdAt}`,`greet()` 内现生成临时 P-256 密钥对,
>   删掉已无人调用的私钥编解码 helper(见 H278)。
> - 验收:鸿蒙 `hvigorw test` 45 条 0 失败;Android `:app:testReleaseUnitTest` 与
>   `:app:compileReleaseKotlin` exit 0;`swift test` 61 条 0 失败;`ios/build-ios.sh` 编译门全过。
>   真机连续两轮配对:SAS `974 870` → `020 444`,两端各自一致,两次都跑到「同步完成 /
>   两端已经一致」;修复前连续几轮都是 `897 003`。
> - 两端发布包按本批改动重打:Android `reverb.apk` **270,259,537 B @11-13 21:24:43**
>   sha256 `7d2b0813…`,`aapt2 dump permissions` **12 项**,解包读数 4 / 1 / 13;
>   鸿蒙 `reverb.app` **182,007,692 B @21:30:29** sha256 `7dd43a10…`、`reverb-symbol.zip`
>   **14,952,613 B** sha256 `5dc5384a…`,嵌套 hap 内模型+词表 2、native 库 3。
>   共享的 `macos/Sources/Reverb/Sync` 改过,苹果两端跟着重出:macOS
>   `余音-Reverb-1.0.8-universal.dmg` **6,203,997 B @21:34:01** sha256 `8cbc0070…`;
>   iOS 编译门 7 条全过,未签名归档 ipa **2,911,408 B @21:34:40** sha256 `388cbc34…`。
>   四端 `-newer` 判据均 0 命中。
> - 五语种体检落成脚本 `tools/check-l10n.py`(以前是手工对照):键集相等、繁体无简体独有字、
>   非中文无汉字。首跑全绿 —— Android 456 / 鸿蒙 427 / macOS 360 / iOS 416,各语言键集
>   0 缺 0 多;`-v` 列出的 es/fr 同形项均为 Anime / Bilibili / Hong Kong / URL 之类。

### 局域网同步面板:鸿蒙行距与左对齐、Android 次要按钮改灰(2026-11-13)

两端并排看同一块面板时发现的差异,按"三端应该长得一样"统一:

- 鸿蒙:面板里的几行字不再挤在一起(行距按 `theme/Theme.ets` 的倍率表补齐,与 Android 一致);
  「同步完成 / 核对配对码 / 同步失败」这些标题改为与正文同一左边界,不再独自居中。
- Android:面板里的「关闭 / 取消」从主色改成灰(与鸿蒙一致);「一致，开始同步 / 再同步一次 / 重试」
  仍保持主色 —— 变灰的只是次要动作。

> **工程要点**
> - 鸿蒙那两个现象各有独立根因:标题居中是因为 `Column` 默认水平居中、而这几个 `Text` 没写
>   `width('100%')`;行距挤是因为只搬了字号没搬行高(Material type scale 自带 lineHeight,ArkUI 的
>   `Text` 不带)。见 H279。
> - Android 的蓝色来自 `TextButton` 默认取 `colorScheme.primary`,统一到 `onSurfaceVariant` 语义 token,
>   不写颜色字面量。
> - 验收:两端编译/打包全过;真机(Mate 60 / Pixel 3)各自截了 LISTENING / CONFIRM / DONE 三个状态,
>   并真跑完一次配对到「同步完成」(logcat `added subs=3 favs=1 stamps=2 notes=0 history=81 stats=11`)。
> - 两端发布包按本批改动重打(2026-11-13 22:16,HEAD `db3dc1e`):
>   Android `reverb.apk` **270,259,537 B @22:16:40** sha256 `3d88e2c3…`,`mapping` 46,813,079 B;
>   解包读数 4 / 1 / 13,权限 12 项(含 RECORD_AUDIO、REQUEST_INSTALL_PACKAGES),
>   `apksigner` 证书 `CN=Yuyin Reverb`;鸿蒙 `reverb.app` **182,007,993 B @22:16:26** sha256 `7ee9f754…`、
>   `reverb-symbol.zip` **14,952,713 B** sha256 `86f369c2…`,嵌套 hap 内模型+词表 2、native 库 3,
>   `debugKey` 断言通过(`buildMode=release` / `debug: false` / `1000008` / `1.0.8`)。
>   两端 `-newer` 判据均 0 命中。重打前的旧包已归档:
>   `android/dist/_archive/mapping-1.0.8-vc9-20261113-2215-preLanSyncUiFix.txt`(+ apk 的 `.sha256`)、
>   `harmony/dist/_backup-1.0.8-preLanSyncUiFix-20261113-2215/`。
>   （上述 1.0.8 中间构建的归档**已于 2026-11-22 清理 dist 时删除**;它们是未分发构建,
>   在架 1.0.8 的 mapping 仍在 `android/dist/_backup-1.0.8-mapping-published-20261122/`。）

### 补齐:macOS 官方稿解析器单测(2026-11-13)

发版前扫文档时发现:`docs/TRANSCRIPT.md` 仍写着「macOS 不读发布方官方稿」,而这条功能
从 1.0.6(macOS M10,`88b4ec7`)起就在跑 —— 文档过期,不是功能缺失。顺手把它缺的验收补上:

- 新增 `macos/Tests/ReverbTests/TranscriptFetcherTests.swift` 12 条:VTT(BOM / NOTE / STYLE / REGION /
  说话人标签 / `&nbsp;` / 省略小时)、SRT(逗号毫秒 / 序号行不进正文)、纯文本无时间轴拒绝、
  `parseClock` 边界(单段数字不是时间)、Podcast Index JSON(标准形 / 根数组 / 字符串数字与四舍五入 /
  负起点与空正文丢弃 / 坏 JSON),以及「type 标错时靠内容嗅探」。
- 口径断言:**三端都保留 `&nbsp;` 换空格后的双空格**,不在单端折叠 —— 折叠会改行宽,同一份稿在三端断行数就分叉(H150)。
- `swift test` **73 条 0 失败**(新增 12 条);共享层未改,Android / 鸿蒙不受影响。
- 文档据此订正:`TRANSCRIPT.md` 的 macOS 警告改成现状 + 历史留存;`ROADMAP.md` A2-2#7 与
  「三处硬规矩落空」表标记完成(运行读数仍指向三-A2 ⑧ 的 1.0.6 真机那一轮)。

### 逐字稿:每段不再「一行铺满 + 下一行一个字」(2026-11-13)

- 播放页第三页的逐字稿现在每段就是屏幕上一行:中文一行 18 字、西文 38 字(原先 24 / 42)。
  原先那个数字是"按手机屏宽估的"、从没在真机上量过 —— Mate 60 上量到一行只放得下 23 个汉字,
  而分段恰好按 24 字切,于是**每段都多出 1 个字**换到第二行。
- 并句也加了上限:碎片并回上一行之后必须仍放得进一行,不再出现「18 字 + 11 字 = 29 字」那种段落。
- 鸿蒙逐字稿正文字号与另两端对齐(14 → 16 vp,行高 24),此前同一把尺子在本端一行放得更少。
- 缓存版本三端一起升(Android 3→4 / 鸿蒙 3→4 / macOS·iOS 2→3):缓存里是已经切好的句子,
  尺子变了旧稿不会自己重切。换包后第三页回到「生成逐字稿」。

> **工程要点**
> - 尺子改在共用常量上(`TranscriptLines` 三份实现),不在渲染侧按每台机器的实际宽度算 ——
>   跨端要能数行数(H150);18 对应 360 dp 小屏(正文 312 dp ÷ 每字 16.5 dp)。
> - `ORPHAN_CHARS = 12` 换成 `GLUE_OVERHANG = 2`,判据按**合并后**那一行算
>   (`merged <= targetChars(merged) + 2`,第二轮订正 —— 按上一行算时短条会被判成西文 38 字,上限凭空翻倍)。
> - 验收:单测三端同一批(尺子 18/38、24 个单字词切出来每条 ≤ 20、18+11 不许并);
>   Android `:app:testReleaseUnitTest` 9 条 0 失败、鸿蒙 `hvigorw test` 48 条 0 失败、
>   `swift test` 75 条 0 失败、`ios/build-ios.sh` 编译门 exit 0。
>   真机(Mate 60):换包后第三页回到「生成逐字稿」;重转 **413,000 ms 出 1,753 句**、
>   落盘 1,662,348 B / `version: 4`;逐条数 **1,552 句恰好 18 字**、>20 字只有 6 句(最长 38 ——
>   都是行首夹了一个英文词、按西文 38 锁宽的那几条,换两行但第二行有十来个字);
>   开头与滚到中段两处截图每段一行;冷启动再进第三页秒显、日志 0 条「模型已加载」。见 H280。
> - 四端发布物按本批重打(2026-11-13 23:02–23:04):Android `reverb.apk` **270,259,537 B @23:02:24**
>   sha256 `2aba8c69…`、`mapping` 46,813,246 B,解包读数 4 / 1 / 13、权限 12 项;鸿蒙 `reverb.app`
>   **182,007,954 B @23:02:55** sha256 `8c3b01e8…`、`reverb-symbol.zip` **14,952,745 B** sha256 `3bc6dc1a…`,
>   嵌套 hap 内模型+词表 2、native 库 3;macOS `余音-Reverb-1.0.8-universal.dmg` **6,204,205 B @23:03**
>   sha256 `65698fda…`;iOS 未签名归档 ipa **2,911,386 B @23:03:54** sha256 `4a036328…`。
>   四端 `-newer` 判据均 0 命中。重打前的旧包已归档:
>   `android/dist/_archive/mapping-1.0.8-vc9-20261113-2301-preSegRuler.txt`(+ apk 的 `.sha256`)、
>   `harmony/dist/_backup-1.0.8-preSegRuler-20261113-2301/`。
>   （上述 1.0.8 中间构建的归档**已于 2026-11-22 清理 dist 时删除**;未分发构建,在架 mapping 保留。）
> - **未验**:Android 真机这次没有重装重转(只过了单测);iOS / macOS 界面运行未跑(与之前同一道边界)。

### 逐字稿:尺子改对之后的残余形状,以及最后一道闸(2026-11-13 晚)

上一节把尺子从 24/42 改成 18/38,装机后仍能看到三种「一行铺满 + 下一行几个字」,另有一种只在鸿蒙出现:

- **21 字的行**:`mergeWords` 是"先加再看长度",每行能多出一个条目的长度;并句上限又按**上一行**判,
  而上一行常是「4分之1。」这种五六字的短条,单看它被判成西文 38 字 ⇒ 上限 40。
- **中英混排的 25 字**:行宽按"这一行第一条"锁,首条是混排数字时锁成西文 38;
  `targetChars` 本身也漏了「汉字占 47%」这种折算后放不下的混排。
- **27 字的整条 cue**:`split` 的提前返回放宽到 1.5 倍行宽,长句原样进稿。
- **鸿蒙独有的 38 字混排行**:一行开头的 18 个字符正好是 `open a i …`,按首窗口判成西文 38 字,
  整行汉字占多数却上屏折两行。

- 修法(三端同一份改动):`targetChars` 补"有汉字且按字宽折算超一行"这条判据(`cjk > 0` 是前提);
  行宽改由 `headWindow`(攒够 18 个字符)判定;`mergeWords` 改成**先判后加**、标点黏在上一行尾;
  并句上限按**并完之后**那一行算;`split` 的提前返回收到"放得进一行";
  最后加一道 `fitOneLine` / `fitLines` —— flush 完按**整行**重判,超了就切开。
- 缓存版本三端再升:Android / 鸿蒙 4→7、macOS / iOS 3→6(每一步都改了断行结果,旧稿不会自己重切)。
- 验收:单测三端各补四条(超一行的整条必被切开、中英混排按字宽折算、首条是混排数字仍按中文、
  行首是长串英文的混排行仍被切开),Android 89 / 鸿蒙 54 / `swift test` 81 条 0 失败;
  `ios/build-ios.sh` 编译门 exit 0。
  真机:Android 清缓存重转 10:25 那集(**转写结束 ok=true,已出 211 句**),
  逐行像素带量到**段内 36~37 px / 段间 80~81 px**、每 3 行一段、所有行 40~42 px 单行高度;
  鸿蒙 Mate 60 重转后同样每段 3 行,缓存 185 句 / `version: 7` / **最长 20 字**
  (18 字 146 条;4 条 20 字都是 18 字正文 + 2 字并句余量),那两条 38 字的混排行已拆成 14+9 与 17+18。

> **工程要点**
> - 三处判据各自约束着"另一个对象":并句上限要按并完的那一行、行宽要按整行而不是首条、
>   `split` 的上限要按一行 —— 判错对象时规则看着都在,产出却仍能超宽。
> - `headWindow` 是"从开头看"的近似,引擎一次吐整句或开头被英文占满时会偏判;
>   所以最终不变式写成"任何产出的行都必须放得进它自己的宽度",由 `fitOneLine` 兜底。
> - 验收里那四个 20 字是**允许**的:18 字正文 + `GLUE_OVERHANG` 2 的并句余量;判据看的是 20 这个上限。
> - 四端发布物按本批重打:Android `reverb.apk` **270,259,537 B @23:48:08**
>   sha256 `a133640c…`、`mapping` 46,822,039 B(重打前的 mapping 与旧包哈希归档在
>   `android/dist/_archive/mapping-1.0.8-vc9-20261113-2347-preFitLine.txt`)(已于 2026-11-22 清理);鸿蒙 `reverb.app`
>   **182,008,644 B @23:58:28** sha256 `a88c22af…`、`reverb-symbol.zip` **14,953,342 B @23:58:28**
>   sha256 `a41c5bc0…`,嵌套 hap 内模型+词表 2、native 库 3;macOS `余音-Reverb-1.0.8-universal.dmg`
>   **6,207,830 B @2026-11-14 00:01** sha256 `3acefc6a…`(解包验收 13 条判据全过);
>   iOS 未签名归档 ipa **2,911,428 B @00:02:26** sha256 `810c515d…`。四端 `-newer` 判据均 0 命中。
>   鸿蒙上一版(23:02 那份)是未分发过的中间构建,按发布物清理规则未单独归档。
> - **未验**:iOS / macOS 的界面运行仍没跑(与之前同一道边界);macOS 侧这一轮只过了单测与打包断言。

### Android:章节(Podcasting 2.0)(2026-11-11)

- 发布方在 RSS 里给了 `<podcast:chapters>` 的单集,播放页进度条上方多一行**当前章节名**;
  点开是整张章表,点一条直接跳到那一段,正在播的那一章高亮。
- 章表**按需取一次并落盘**:断网、飞行模式里照样能看能跳。取不到时停在原地给
  「点按重试」,恢复网络点一下就好 —— 不摆"点了必然失败"的按钮,也不把失败藏起来。
- 只认 JSON(`application/json+chapters` 优先、`application/json` 次之);兼容
  `{"chapters":[…]}` 与裸数组、`startTime` 秒与旧的 `start` 时间码;空标题丢弃、
  负时刻夹 0、乱序排序、同秒去重 —— **起点单调不减**是跟读/高亮那一套的前提。
- 章节地址随单集落盘(历史 / 下载 / 收藏 / 待播 / 播放态快照 / 备份),所以**重启后入口还在**。
  开发中真机验收抓到一条:只把地址加在 RSS 解析里时,冷启动后同一个节目就没有章节入口了 ——
  已补进 `EpisodeJson` 与播放态快照,并给单测加了"键名必须真的写出去"的断言。
- 真机(Pixel 3 / Android 12)四条路径都走过:在线取表 4 条 / 断网命中本机缓存 /
  断网无缓存报「章节加载失败」 / 恢复网络点重试成功;缓存文件 355 B。

> **工程要点**
> - `data/remote/ChaptersFetcher.kt`(取 + 解析,上限 1 MiB)+
>   `data/local/ChapterStore.kt`(状态机 + 缓存,`version` + 章表 URL 双判据)。
> - 单测新增 `ChaptersFetcherTest` 7 条;`EpisodeJsonTest` 加两处断言(写出键名 + 老数据默认值),
>   `testReleaseUnitTest` 47 条全绿(0 失败 / 0 错误)。
> - 鸿蒙 / macOS / iOS 的移植见下面两节;Android 包在 SenseVoice 那一批重打时已带上章节。

### 鸿蒙:章节(Podcasting 2.0)(2026-11-11)

- 与 Android 同一口径:发布方给了 `<podcast:chapters>` 的单集,播放页进度条上方一行
  **当前章节名**;点开是整张章表,点一条跳到那一段,正在播的那一章高亮。
- 章表**按需取一次并落盘**,断网照样能看能跳;取不到给「点按重试」,
  空表只给「这一集没有章节」—— 两种状态分开,不摆"点了必然失败"的按钮。
- 缓存形态按端不同:鸿蒙用**单文件** `chapters_cache.json`(章表很小,原子写比一目录碎文件好管),
  最近使用留 80 集;Android 是一集一个文件。请求带代次,晚回来的旧结果不会覆盖刚换的那一集。
- 章节地址随单集落盘(订阅 / 历史 / 播放态快照),冷启动后入口还在。
- 真机(Mate 60 / HarmonyOS NEXT)走过:在线取表 / 重启后缓存秒显 / 无章表的集不出现入口 /
  空表 / 章表地址 404 报失败并点重试成功。

> **工程要点**
> - `net/ChaptersFetcher.ets` + `store/ChapterStore.ets`(`@Observed` 状态机)+
>   `view/ChapterPanel.ets`(入口与弹层)。
> - 单测新增 `Chapters.test.ets` 5 条(包装对象 / 裸数组与 `start` 时间码 / 数字串 /
>   空与失败分开 / 无 start 丢弃),`hvigorw test` 全绿。
> - 未重打 release hap。

### macOS / iOS:章节(Podcasting 2.0)(2026-11-11)

- 两端共用 `macos/Sources/Reverb/Data/ChaptersFetcher.swift` + `ChapterStore.swift`:
  解析口径与 Android / 鸿蒙一致;缓存一集一个
  `Application Support/Chapters/<sanitize(集id)>.json`,**版本号 + 章表 URL 双判据**,
  且排除在 iCloud 备份之外(章表可再生,与音频 / 逐字稿缓存同待遇)。
- 播放态快照补上 `chaptersUrl` / `chaptersType`。这一份是**静默丢弃器**(只拷出列出的字段),
  漏了它冷启动后入口就没了;同一处把此前一直漏掉的 `transcriptUrl` / `transcriptType` 一起补上。
- macOS:进度条上方一行当前章节名,点开是 popover 列表;**只过编译门与单测,
  界面运行验收固定在另一台机器**(见 `docs/ROADMAP.md` 三-A)。
- iOS:同一行入口点开是 sheet(导航标题 + 完成),点一条跳转并关弹层。
  在 iPhone 17 模拟器上验过在线取表(小数秒 / `start` 时间码 / 负值夹零 / 同秒去重 /
  长标题换行)、冷启动断网命中缓存、空表只给「这一集没有章节」、
  404 给「章节加载失败，点按重试」。

> **工程要点**
> - `swift test` 34 条 0 失败;`swift build -c release` 通过;`ios/build-ios.sh` 编译门 exit 0
>   (1.0.8 / build 2)。
> - 单测新增 `ChaptersFetcherTests` 7 条;`EpisodeCodableTests` 补老 JSON 缺键默认值 +
>   往返字段断言。
> - 新增共享文件必须同时加进 `ios/Reverb.xcodeproj/project.pbxproj` 的 PBXBuildFile /
>   文件引用 / Sources 阶段 —— 漏了会报一串不相干的 `Binding<Subject>` 错(见 H260)。
> - 未重打 dmg / ipa。

### Android:本机语音识别换成 sherpa-onnx + SenseVoiceSmall(2026-11-11)

- whisper.cpp base 整体移除,换成 **sherpa-onnx 2.0.1 + SenseVoiceSmall int8**。
  同一段真实中文播客上中文明显更准,自带标点与逐字时间;逐字高亮不再需要额外计算。
- **安装包从 65,180,564 B 涨到 270,119,993 B**(模型 239,233,841 B + 两个 `.so` 约 26.9 MB);
  模型仍然随包,不联网、音频不出设备。
- **只认中文、英文、日语、韩语、粤语**。法语 / 西语界面不再提供本机转写,
  只显示发布方给的官方稿;入口处如实说明原因,不摆"点了必然失败"的按钮。
- 繁体界面按 `zh` 识别,输出**简体**;这是相对 whisper 提示词方案的已知退步,简繁转换未实现。
- 分块固定 **26 秒**(+3 秒静音搜索),因为 SenseVoice 是 30 秒窗的非自回归模型;
  逐字稿缓存 `CACHE_VERSION` 升到 3,旧稿自动作废重转。
- R8 需 `-keep class com.k2fsa.sherpa.onnx.**`(JNI 按类名/方法名查),只在 release 暴露。
- 真机(Pixel 3 / Android 12)验收:一集 13:47 的音频分 32 块、每块 3.8–6.2 秒,
  总耗时约 3 分 15 秒(0.24× 实时),出 188 行;debug 与 release 读数一致。
- 选型与实测见 `docs/research/2026-11-11-offline-asr-engine.md`;实现与验收读数见
  `docs/TRANSCRIPT.md`。鸿蒙侧同一套引擎已于同日接入,见下一节。

### 鸿蒙:本机语音识别接入 sherpa-onnx + SenseVoiceSmall(2026-11-11)

- 与 Android 同一套引擎(sherpa-onnx 1.13.3 的 HarmonyOS har + SenseVoiceSmall int8),
  替换掉实测不可用的系统 Core Speech Kit;`Features.LOCAL_ASR` 打开,播放页第三页
  在没有官方稿时也能本机转写。
- 语言与限制同 Android:中文 / 英文 / 日语 / 韩语 / 粤语;法语、西语界面只显示官方稿;
  繁体界面按 `zh` 输出简体。
- **安装包从约 1 MB 涨到约 271 MB**(模型 239,233,841 B 随 rawfile 打进包);
  模型与词表不入版本管理,由 `harmony/tools/build-asr.sh` 备齐(同机可直接从 Android 那份
  按 sha256 拷贝),发布脚本出包前检查、出包后解包核对。
- 识别放在 `ThreadWorker`,主线程只显示;26 秒一块,实测每块 1.4–2.2 秒
  (Mate 60),1 小时 51 分的集约 8–9 分钟跑完并落缓存。
- 未下载的集先走流式下载:整集 108,296,876 B 边收边写,不再因"响应体进内存"的上限而失败
  (见 H264)。
- **旧的逐字稿缓存作废**:`CACHE_VERSION` 由 2 升到 3。Core Speech 时代那份稿的时间轴是
  按"喂了多少音频"插值算的,与 SenseVoice 的词级时刻不是同一口径,留着只会新旧混排;
  换包后打开旧集停在「生成逐字稿」,选中重转即可(与 Android 同一判据;macOS / iOS 不升,引擎没换)。
- 真实频谱仍不含;识别不需要麦克风或其他运行时权限。

> **工程要点**
> - `playback/asr/SenseVoiceTranscriber.ets`(接口实现)、`AsrWorker.ets`(worker)、
>   `SenseVoiceText.ets`(语言映射 / PCM / 时间轴 / 清洗);`TranscriptStore` 只改
>   `CACHE_VERSION` 与相关注释(2 → 3)。
> - 新增 7 条单测,`hvigorw test` 45 条 0 失败;debug hap 装机跑通下载 / 识别 / 缓存。
>   `CACHE_VERSION` 3 的实跑:1,547,322 B 的 v2 旧稿在打开后被删除、界面回到「生成逐字稿」;
>   重转 547,462 ms 出 1,201 句并写成 v3;冷启动再开该集**秒显**,0 条「模型已加载」。
> - 未重打 release `.app`(发版时按硬规矩 20 重打并解包核对)。

### Android:切换界面语言不再卡死(修复,H257)

- 设置 → 语言 → 选一种语言之后,此前偶发 5 秒左右无响应并被系统判 ANR
  (1.0.7 也有)。根因是在弹窗的点击回调里同步重建 Activity,留下一个无主的弹窗窗口。
- 改成先关弹窗、等两帧再重建;真机连续切 4 次(简→法→简→英→简)零 `am_anr`。
- 逐条记在 `docs/TROUBLESHOOTING.md` H257。

> **工程要点**
> - 离线产物由 `android/tools/build-asr.sh` 备齐(下载模型与 AAR、sha256 校验、
>   把 `classes.jar` 解到 `app/libs/`、两个 `.so` 放进 `jniLibs/arm64-v8a/`),不入库。
> - Gradle 对 `.onnx` / `.bin` 开 `noCompress`;只保留 `arm64-v8a`。
> - 解包验收(2026-11-11 实测):`lib/`+`assets/sensevoice/` 4 条
>   (两个 `.so` + 模型 + 词表);`assets` / `lib` 侧 `whisper` 0 命中
>   (dex 里还有 sherpa-onnx AAR 自带的 `OfflineWhisperModelConfig` 等类名,属上游包装类,
>   不是旧引擎);目录 URL 在 dex 里有命中;权限清单 13 行且含 `RECORD_AUDIO`。
>   **章节那一批重打后**再核:`unzip -l` 179 条、dex 里 `chapters` 有命中、
>   包 270,165,049 B。
> - 单测新增 `AsrFactoryTest`(6 条),`testReleaseUnitTest` 全绿(40 条,0 失败)。

### 局域网同步(Android + macOS + iOS)(2026-11-11)

- 设置里新增「局域网同步」:同一 Wi-Fi 下的两台设备打开这个页面,任意一台点对方,
  两边各显示六位配对码,人眼核对一致后开始合并**订阅、收藏、印记、批注、播放历史与收听统计**。
  下载与设置不参与;数据只在这两台设备之间传输,不经过任何服务器。
- 发现优先用 mDNS(`_reverb._tcp`);访客 Wi-Fi / AP 隔离会让组播到不了对端,
  所以面板上**永远显示本机地址并保留手动输入**,不把"自动发现"当成功前提。
- 加密自己定:长期 P-256 身份 + 临时 ECDH + HKDF-SHA256 + AES-256-GCM,
  六位配对码由共享密钥派生(不依赖证书体系,也没有账号)。
- 合并是**双向并集**:两端同步完拿到的内容一致;订阅按规范化后的 feed URL 去重。
- ~~**已知限制**:删除不会传播~~ —— **2026-11-12 补齐**,见下文「局域网同步:删除会传播了」;
  现在取消订阅/删批注也会同步到对端。
- **鸿蒙端 2026-11-13 起已并入**(同一套协议,真机与 Android 双向跑通,见下文「鸿蒙:接入局域网同步」)。

> **工程要点**
> - 协议与合并内核四份:Android `sync/LanSync*.kt`、Apple `macos/Sources/Reverb/Sync/LanSync*.swift`
>   (iOS 直接编译同一批文件)、鸿蒙 `entry/src/main/ets/sync/*.ets`;界面三份(Android Compose、
>   Apple 共用的 `macos/Sources/Reverb/UI/LanSyncView.swift`、鸿蒙 `view/LanSyncDialog.ets`)。
> - 线格式:4 字节大端长度 + UTF-8 JSON;握手明文,配对后全部走密封信封;
>   单帧上限 8 MiB,快照切 256 KiB 块,整份上限 64 MiB。
> - 字节契约有同一组 KAT(密钥/会话密钥/配对码/GCM),Android 8 条 + Apple 9 条逐字节一致。
> - Apple 侧另有 5 条 loopback 会话测试(真实 TCP、配对码一致、双向合并、30 000 + 30 000 条跨块、取消传播);
>   Android 3 条同名会话测试。两端编译门与单测均通过。
> - **真机跨端互通、mDNS 跨端发现尚未实测**;本机只验到"同语言栈内真实 socket 跑通"。
> - 平台坑(Data 切片 trap、设置页类型检查超时)记在 `docs/TROUBLESHOOTING.md` H261。

### 逐字稿全文搜索与导出(Android / 鸿蒙 / macOS / iOS)(2026-11-11)

- 逐字稿页顶部新增两个入口:**搜索**与**导出**。
- 搜索按**句子**计数(「第几处 / 共几处」),命中处贴底色;前后箭头逐处跳,跳的同时
  **把音频定位到该句起点**;没有命中显示「没有匹配」并把箭头置灰。
  搜索期间**跟读不再自动滚动** —— 否则播放驱动的重排会把你刚翻到的位置拽回去。
- 导出两种格式:**纯文本**(集名 / 频道名 / `[M:SS] 内容`)与 **Markdown**
  (`# 集名` / `_频道_` / `- [M:SS] 内容`),写进缓存目录后走系统分享。
  时间戳位数按**整篇时长**统一(一小时以内 `12:03`,超过才 `1:12:03`)。
- 搜索的匹配区间**一次算完**、按句下标缓存;当前句每帧重建高亮时不再扫稿(硬规矩 6)。
- iOS / macOS 的搜索条与导出菜单是**共享视图**(`UI/TranscriptTools.swift`),
  两端的文案与几何一致。

> **工程要点**
> - Android:`util/TranscriptSearch.kt` + `util/TranscriptExport.kt`,入口在
>   `ui/screens/TranscriptPane.kt`;分享走 `EXTRA_STREAM` + `EXTRA_SUBJECT = 集名`。
> - 鸿蒙:`util/TranscriptSearch.ets` + `TranscriptExport.ets`,入口 `view/TranscriptPane.ets`;
>   分享走 `Files.shareText`,**第一个参数必须是集名**(它同时是分享卡标题与「另存为」默认名,
>   见 H263)。
> - Apple:共享 `Data/TranscriptSearch.swift` + `Data/TranscriptExport.swift` +
>   `UI/TranscriptTools.swift`;新增文件已登记进 `ios/Reverb.xcodeproj/project.pbxproj`。
> - 单测:Android 与鸿蒙同一组判据(大小写 / 多命中 / 空查询 / emoji 下标 / 循环导航 /
>   两格式逐字节快照),鸿蒙 `hvigorw test` 38 条全过;Apple `swift test` 59 条全过。
> - 真机验收:Android(Pixel 3)与鸿蒙(Mate 60)各跑过搜索、循环前后跳、
>   无匹配、两种格式导出并从沙箱取回核对字节;鸿蒙那一轮抓到分享标题取错并已修。
> - **macOS / iOS 只到编译门与单测,界面没有实跑**(macOS 运行验收固定在另一台机器)。
> - 未重打任何 release 产物;界面动了,发版前商店图与官网 `shots/` 要整套重拍(硬规矩 20)。

## 1.0.7 — 2026-11-10

> **版本号说明**:此前曾把 B 站搜索的标题强相关过滤单独升到 1.0.8 并出过
> Android / macOS 两端包,但那个版本没有发出去 —— 现已退回 1.0.7(Android `versionCode 8`、
> macOS build 4),1.0.8 的安装包与 CHANGELOG 小节一并删除。本节按落地批次排列,先是最新一批,
> 再往下是 2026-11-01 起累积的内容。
>
> **发版记录(2026-11-10)**:公开分发仓 `cxyxlxdm/revert-cast` 已建 tag `1.0.7`,附
> `reverb.apk`(65,180,564 B)、`Reverb.dmg`(5,481,722 B,universal)与
> `reverb-ios-1.0.7-1-unsigned.ipa`(2,623,640 B)。三份 `digest` 与本地 `shasum -a 256` 逐字相等,
> `releases/latest` 已指向 1.0.7。**iOS 那份没有签名**:本机唯一的开发描述文件 2026-11-09 到期、
> Xcode 当前无已登录账号,`--archive` 报 `No Accounts` / `No profiles for 'com.yuyin.reverb'`,
> 因此只出了编译门全过的未签名包(`codesign -dv` 报 `code object is not signed at all`),
> 只作归档,**装不上真机**;Android / macOS 两端不受影响。
> 鸿蒙 1.0.7 商店包与 kit 在 `harmony/dist/`(2026-11-10 重打),由维护者次日自行上传应用商店。

### iOS:粘贴 RSS / 视频链接能搜到了(修复,2026-11-10)

- 发现页搜索框粘一条 RSS 地址(含需要 HTTP Basic 认证的私有源)或一条视频链接,此前只会停在
  「没有找到」:直播流那一支提前 `return`,把目录检索整条路吞掉了。现在探针与目录检索并行,
  与 Android / macOS 同一条形状 —— 需要认证的源会弹认证框,带内联凭据的地址直接导入并跨启动留存。
- 识别成直播流时结果行不再并排出现两颗一模一样的「直播」角标。
- 仅 Debug 新增 `-search-episodes`(搜索完成即滚到「单集」一节)供模拟器取证,Release / TestFlight 里不存在。
- 逐条记在 `docs/TROUBLESHOOTING.md` H256;模拟器验收读数在 `docs/IOS.md`。

### macOS 关掉窗口后点 Dock 图标能叫回来了(修复)

- 点左上角红点只是关窗、进程还在,但此前再点 Dock 图标(或从 Finder 再打开)窗口不会回来,
  只能 ⌘Q 退出重开。现在会复用仍在的窗口,窗口已释放则让 SwiftUI 重建主窗;最小化后点 Dock 也会恢复。
  只开着设置窗口时仍按 macOS 常规只激活 app,不强行拉出主窗口。
- 逐条记在 `docs/TROUBLESHOOTING.md` H255。

### Android 与鸿蒙底部栏与播放条加高

- Android 的底部 tab 栏与迷你播放条统一加高:tab 栏 52 → **56dp**(与鸿蒙同档),
  迷你播放条**所有页面、展开与收束都是同一块 56dp**(此前展开态 44dp、频道详情 / 待播队列这两页恒 44dp);
  封面 32/36 → **40dp**,上下留白 8dp(收束态与栏等高,展开态只是同一条胶囊浮到栏上方 8dp)。
- 鸿蒙同一轮把播放条的两档合成一档:展开 48 → **56vp**、收束本来就是 56vp,
  现在 tab 页(展开与收束)与频道详情页**都是同一块 56vp**;封面两态同 **40vp**(此前 34/40),
  上下留白都是 8vp。tab 栏自身 56vp 未动。
- Android 按住 tab 时的玻璃透镜跟着变高,仍比栏高约 1.3dp,不会缩进板子里;三个 tab 的图标与文案仍在栏内居中。
- iOS / macOS 这轮不涉及。

> **工程要点**
> - Android 只动"高度这一组":`GLASS_BAR_H` 52→56、`REST_H` 44→48、`MINI_H` 44→**56**(= `GLASS_BAR_H`)、
>   `MINI_COVER_WIDE/NARROW` 32/36→**40/40**;`ASPECT` / `ITEM_INSET` / `LENS_SCALE` 与宽度
>   (`GLASS_SIDE_PAD` 24dp)一个没动。
> - `REST_H` 必须跟着栏高一起抬:按住时透镜高 = `REST_H × 1.22`(≈58.6dp),只抬栏会让透镜缩进 56dp 的板子里,
>   丢掉用户点名要留的"玻璃浮在栏外";块高与封面的 8dp 留白靠 `(块高 − 封面) / 2` 保持。
> - **为什么展开也取 56**:频道详情 / 待播队列这两页**永不收束**,恒停在展开态;只要展开态比栏矮,
>   同一个组件在 tab 页(滚动后)与那两页就会一高一矮。统一之后收束 morph 只剩球槽、整块落点与栏的淡出,
>   块高本身不再插值;封面两态同值,原先那条"封面瞬移"的已知代价随之消失。
> - 鸿蒙同一轮改的是(2026-11-09):`MINI_H` 48→**56**(= `TAB_BAR_H`)、`MINI_COVER_WIDE/NARROW`
>   34/40→**40/40**、`MINI_PAD_EXPANDED` 纵向 7→8;`MINI_RADIUS` 与收束态圆角并成一个数(28),
>   `Index.tabMiniRect` 不再按态取高度。块高恒定之后 morph 只剩球槽 0→56、整块下沉 64(= 栏 56 + 缝 8)
>   与栏淡出;页面让位量 `barReserve` 随之多 8vp(按展开态恒定,与收不收束无关)。
> - 验收:Pixel 3 / 440dpi 同证书 release 包覆盖安装(数据保留),截图实测 tab 栏 **154px = 56dp**、
>   tab 页播放条展开与收束**都是 155px ≈ 56dp**、频道详情页与待播队列页同样 **155px**;
>   按住透镜越出栏上下各约 3~4px;点球展开、收束落回栏那一行、crash buffer 零条。未做浅色模式逐帧比对。
> - 鸿蒙验收:Mate 60 debug hap(经 `hdc` 只能侧载调试签名,见 `AGENTS.md`)覆盖安装,布局树实测
>   tab 页展开 `[74,2207][1142,2389]`、收束胶囊 `[282,2415][1142,2597]`、频道详情页 `[74,2428][1142,2610]`
>   —— 三处高均 **182px = 56vp**(1216×2688、3.25px/vp);封面 **130px = 40vp**、球与胶囊外缝 26px = 8vp、
>   tab 栏同 182px;3 轮展开 / 收束后进程号不变、无 faultlog。
> - 界面几何变了 ⇒ 发布前商店图与官网 `site/reverb/shots/` 要整套重拍(硬规矩 20)。四端 `dist/` 本轮未重打。

### 朋友圈海报(原「分享频道」)

- 频道详情页的分享入口改名为「朋友圈海报」:生成 3:4 竖版海报(频道封面 + 频道名 + 简介 + 落款),
  存进相册或走系统分享,发朋友圈时从相册选这张图。
- 微信没有向第三方开放「直接发朋友圈」的接口,所以这件事停在把图交给你,应用内没有一键直达;
  也没有为此接入任何第三方 SDK。
- 图内仍不写 RSS 地址,私有订阅源的用户名与密码不会随分享泄露。

> **工程要点**
> - 四端同一比例:Android 1080×1440、iOS / macOS 480×640(@2x)、鸿蒙 360×480 vp。
>   鸿蒙海报的字号不再乘 `fontScale` —— 海报是文件不是界面,调大界面字号不该把固定高度的海报撑破。
> - 只改版式与入口名称:网络地址、权限、本机保存的数据类别都没变,`PRIVACY_VERSION` 不动。
> - 验收:四端编译门 exit 0(Android `compileReleaseKotlin` + `processReleaseResources`、鸿蒙 `assembleHap`、
>   iOS `build-ios.sh`、macOS `swift build -c release`)。**海报实际渲染没有在真机 / 模拟器上过目**,
>   四端 `dist/` 未重打。

### 私有订阅源(HTTP Basic 认证)

- 需要用户名与密码的 RSS 源(自建 WordPress 会员站、有声书服务器、私人托管等)现在能正常订阅:
  对方要求时问一次,输对即可订阅、播放、下载与阅读官方逐字稿。
- 也支持直接粘贴 `https://user:pass@host/feed.xml`;保存下来的订阅地址会把这段 userinfo 剥掉。
- 凭据只存本机,**不进完整备份 / OPML 导出 / 日志**,退订该源即删除;
  只发回该源自己的域名(含父子域),音频放在无关的第三方 CDN 上时不发。
- 已存密码不对时会再问一次(预填用户名),不需要卸载重装。

> **工程要点**
> - 四端同名同职责:`FeedCredential` / `FeedAuthStore` / `feed_auth.json`。`RssParser` 先按 ISO-8859-1 发,
>   401 且 `encodingDiffers` 时再按 UTF-8 发一次;音频 / 下载 / 官方逐字稿这类不可重试的调用点按内容选编码。
>   主机匹配与「同主机多对凭据则一个都不带」只在 `headerForUrl` 一处判定。
> - 401 挑战按页面认领,且只认自己那一个源(干净 `feedUrl` 比对),页面消失时还原上一个回调;
>   粘贴入口的 userinfo 在落库前由 `splitUrl` 剥离。凭据只在**真正读到内容**之后落盘。
> - 隐私政策同步:`PRIVACY_VERSION` Android / 鸿蒙 3→4、macOS / iOS 4→5(新增一类本机保存、并随请求发出的数据),
>   同意页加「私有订阅」一段;`docs/PRIVACY.md` 与 `site/reverb/privacy.html` 同步,更新日期 2026-11-09。
> - 验收:两台本地夹具(全站 Basic + 只认 UTF-8)上 Apple 共享层探针 **pass=56 fail=0**;
>   Android `:app:compileReleaseKotlin`、鸿蒙 `assembleHap`、iOS `build-ios.sh` 编译门全过。
>   **三端 401 弹框的点击流程未实跑**(本机无鸿蒙设备,Android / iOS 也未装这一版)。四端 `dist/` 未重打。
> - 逐条坑与四条已知边界见 `docs/TROUBLESHOOTING.md` H253。

### 双击底部 tab 回顶(手机三端)

- 列表滑得很远时,双击当前所在的那颗底部 tab(发现 / 追更 / 音阁),这一格立即回到顶部。macOS 没有底部 tab,不涉及。
- 「追更」拿到新的头一条时自动回顶:下拉刷新或后台巡检进来的新内容不再被顶到视口之外、停在旧位置。

> **工程要点**
> - 三端底栏原先都只上报"换了哪一格",点已选中的那颗没有任何回调。Android 在自绘 `GlassNavBar`
>   的 tap 手势里做 380ms 双击窗,鸿蒙接 `HdsTabs.onTabBarClick`,iOS 在 `UITabBar` 上装两击手势;
>   三端都是"每格一个计数器、各列只消费自己那一个"(音阁六个分段各有滚动容器)。
> - 追更自动回顶的判据是**头一条 id 变了**,不是条数;首次装配不滚,避免冷启动一进来就跳。
> - 验收状态:三端编译门全过(Android `compileReleaseKotlin` / 鸿蒙 `assembleHap` / iOS `build-ios.sh`)。
>   **Android 已在 Pixel 3 真机验收**(11-09,同证书 release 包覆盖安装):发现分类列表、搜索「单集」「节目」、
>   追更、音阁历史五处双击回顶生效;单击已选中 tab 不跳;追更在头一条变化后自动回顶,头一条不变时切回不跳。
>   **鸿蒙已在 Mate 60 真机验收**(11-09,debug hap 覆盖安装、数据保留):同样五处双击回顶生效(双击间隔实测约 281ms,
>   落在 380ms 窗内);单击已选中 tab 不跳;底栏收成悬浮球时先点球展开才能点 tab(设计如此,见 ROADMAP A6)。
>   真机同时查出鸿蒙两处与另两端不一致并已修:① 页签内容建好即常驻,退订后追更仍摆着已退订那一档的单集;
>   ② 只有本页自己刷新才回顶,别处改数据不回。修法是把判据挂到 store 本身(`@ObjectLink @Watch` 盯订阅集与 inbox 头 id);
>   复验:退订后头条换成新单集且列表回顶、重订后那一档单集回来、头一条不变时切走再回不跳。
>   iOS 模拟器日志确认双击探针挂在 `UITabBar(items=4)` 上,双击动作本身仍需真机手指补验
>   (本机 Xcode 27 无 `Simulator.app`、`simctl` 无触摸注入)。
> - 逐条坑见 `docs/TROUBLESHOOTING.md` H248。四端 `dist/` 本轮都没有重打。

### 继续收听桌面小组件 / 服务卡片(四端)

- 桌面(Android 小部件、鸿蒙服务卡片、macOS 通知中心与桌面小组件、iOS 主屏小组件)新增「继续收听」:显示上次听到的那一集 —— 封面、标题、频道名、进度条与「已听 / 总时长」。
- 三档尺寸(小 / 中 / 大),窄条与方形各有独立排法;没有可继续的内容时显示空态「挑一集开始听」。
- 点一下打开播放页并**装载成暂停态**(不自动出声),从上次的位置接着听。直播那类没有进度的内容不参与挑选。
- 内容跟着 App 更新:换集 / 播放暂停 / seek / 进度落盘后推送,播放中最多 20 秒刷一次(卡片时间只到秒,更快的刷新没有意义)。

> **工程要点**
> - Android 走 `AppWidgetProvider` + `RemoteViews`(`android/.../widget/`,2×2 / 4×2 / 2×4 / 4×4 四种排法按宿主给的格子尺寸选),点击带 `EXTRA_OPEN_PLAYER` + `EXTRA_OPEN_EPISODE` 回 `MainActivity`;
>   鸿蒙走 Form Kit(`harmony/.../ets/widget/`,`WidgetFormExtension` 独立进程 + App 侧 `WidgetUpdater` 推 `formBindingData`),点击走 `WidgetRoute` 回播放页;
>   iOS / macOS 走 WidgetKit,两端共用 `macos/Sources/WidgetContract/WidgetState.swift` 这一份状态契约。
> - **iOS 用 App Group(`group.com.yuyin.reverb`)共享状态**:模拟器上 ad-hoc 安装**不校验**这项 entitlement,实测能写出状态;
>   真机 / TestFlight 需要**付费 Apple Developer Program** 的 profile(免费团队预计拿不到,签名结果未实测)。
>   缺容器时 App 只记一行「没有 App Group 容器,卡片只能显示空态」,卡片退回空态、App 照常可用。
> - **macOS 没有可用的 App Group**:App Group 名必须带 Team 前缀,而本包是 ad-hoc 签名。改为 App 写 `~/Library/Application Support/Reverb/widget/`,
>   扩展加沙盒 + `temporary-exception.files.home-relative-path.read-only` 只读这一个目录;沙盒里 `NSHomeDirectory()` 是容器,真实家目录走 `getpwuid`。
> - macOS 的 `.appex` 由 `package.sh` 手工组装(SwiftPM 不产出扩展包),先签扩展(带 entitlements)再签 App,不加 `--deep`;
>   `verify-bundle.sh` 新增扩展点 / 版本一致 / 架构 / 四语字符串 / entitlements 五组断言,`tools/selftest-verify.sh` 同步加了 5 道变异(现为 pass=17)。
> - macOS 深链走 `NSApplicationDelegateAdaptor` 的 `application(_:open:)`,并在 `DeepLinkInbox` 里缓冲 ——
>   冷启动或同意页未过时 `RootView` 还不存在,直接挂 `.onOpenURL` 会丢掉那一次点击。iOS 同形:iOS 没有
>   代理可借,把 `.onOpenURL` 挂到同意门外层视图,收到的 URL 同样先进 `DeepLinkInbox`。两端同一个坑,见 H249。
> - 验收状态:**Android 已在 Pixel 3 真机验收**(三档尺寸、空白态、点击回播放页);Android / 鸿蒙 / iOS 编译门全过,鸿蒙**未装机点过**(本机 `hdc list targets` 为空);
>   **iOS 模拟器**确认扩展能被系统登记,App Group 容器可用、`widget_state.json` 真的写出了真实数据(读到 `余音使用引导 / 0:00 / 0:32`),但主屏上把卡片加出来看渲染没做;
>   真机 / TestFlight 的 App Group 需要付费 Apple Developer Program(未实测签名结果);
>   **macOS** `pluginkit -m -i com.yuyin.reverb.widget` 能看到扩展、App 运行即写出 `widget_state.json`、系统向进程投递深链成功(日志 `[DeepLink]`),
>   但**通知中心里加卡片看渲染、点卡片开播放页这两步没做** —— 本机停在隐私同意页(存的是 `privacy_version 3`,当前要求 4)且屏幕锁着,需要人点一下同意再验。
> - 逐条坑见 `docs/TROUBLESHOOTING.md` H249–H251。四端 `dist/` 随 1.0.7 一起重打。

---

### 新增 iOS 版(TestFlight 分发)

- 新增 iOS 客户端:界面按触屏重写,数据与播放层直接复用 macOS 那份源码;发现 / 追更 / 音阁 / 设置四格,搜索、订阅、播放与后台播放、下载、逐字稿、备份、电台与直播流均可用。
- 与 macOS 相同的两处边界:没有应用内更新(由 TestFlight / App Store 负责),没有真实频谱。
- 本机转写用系统 Speech 框架,需要 iOS 26;iOS 17–25 只显示发布方提供的逐字稿。

### iOS 功能对齐(2026-11-04)

按 Android / 鸿蒙逐条对齐后补齐的功能:

- 「仅 Wi-Fi 下载」闸门:iOS 首次拥有这条设置,并且覆盖**三条**大流量路径(下载、首播落缓存、转录前下整集);默认开,被拦下时给出提示而不是静默。
- 频道分享卡片、剪藏海报、足迹海报:生成后走系统分享,或存进相册。
- 追更 / 收藏 / 下载 / 历史 / 频道详情五处「多选」:长按单集进多选,勾一批一次加入待播;音阁的订阅区可在列表与宫格之间切换。
- 订阅更新提醒:后台每 6 小时检查一次订阅,有新一期时发一条汇总本地通知;设置里可关,关时撤销排期。
- 外观新增四档字号(小 / 标准 / 大 / 特大),与手机两端同叫法。
- 设置里的「发送诊断日志」走系统邮件草稿;关于页补齐 iOS 自己的功能自述。

修复的界面与行为问题:

- 设置行与播放页动作说明在低饱和配色下读成「禁用」(tint 被当成正文色),现在按普通可读文字绘制。
- 播放页下载钮与其余动作统一成带字胶囊,并显示「下载中 / 已下载」;删除离线文件前确认,且不会因为自动续播删错集。
- 睡眠定时显示剩余倒计时;倍速菜单按实际档位显示;发现页识别为直播后不再并发目录搜索;换地区后榜单立即重载。
- 迷你播放条补上封面进频道页、待播入口与关闭钮;收听时长页改成与另三端一致的相对横条。
- 冷启动恢复成暂停态时,播放页总时长显示 `0:00`、进度条满格;现在先按条目时长显示,
  播放器报出真实时长后再以它为准。
- 补全一批此前只有简中的界面文案(两次扫描合计二十余处),英 / 法 / 西 / 繁中不再回落成中文。
- 相册与语音识别的**权限弹窗说明**也有了四语 `InfoPlist.strings`;此前英文界面下弹的是简中。

> **工程要点**
> - Xcode 工程 `ios/Reverb.xcodeproj` 用同步根组引用 `ios/Reverb/**`,并显式引用
>   `macos/Sources/Reverb/{Data,Playback}` 的共享文件;四套 `.lproj` 的 `Localizable.strings`
>   与 `InfoPlist.strings` 是两个 PBXVariantGroup(简中为开发语言,键名即简中原文)。
>   资源路径相对 group,写错会报四条
>   `CopyStringsFile ... input not found` 并连带一个看不出原因的链接失败,见 H240。
> - `ios/build-ios.sh` 四种模式:`--verify`(默认,无需证书)/ `--archive` / `--export` / `--upload`;
>   Team、API Key 等签名信息只从环境变量读,脚本不落盘。
> - 编译门实测:Release / `CODE_SIGNING_ALLOWED=NO` exit 0,`--verify` 六条断言全过
>   (版本、后台音频、4 套本地化含权限说明、随包资源、图标、arm64)。模拟器(iPhone 17 / iOS 27.2)
>   与 **iPhone 16 Pro 真机**都实跑过首启隐私门、四个 tab、首页、播放页与后台播放;
>   签名身份是**免费 Personal Team**(7 天有效),**归档 / 导出 / 上传仍未跑** ——
>   免费团队拿不到分发描述文件,TestFlight 还要求付费开发者会员,见 `docs/IOS.md` 的机器状态表。
> - iOS 备份口径:音频下载、音频缓存账本与文件、封面、逐字稿、榜单缓存、播放态快照与日志
>   全部标 `isExcludedFromBackup`;iCloud/电脑备份只留清单与元数据,与另两端的白名单同结果。

### 粘贴一条直播流地址就能听(四端)

搜索框里粘一路音频流地址(网络电台 / 直播流),确认是音频流之后以一条「直播」结果出现,点一下即播。
这是 A 档:**只放用户自己给的那一条地址**,不做目录、不做收录、不需要后端 —— 与「粘 RSS」「粘视频链接」同一性质。

- **什么算直播流**:响应必须自己表明它是音频。三种信号任一成立即放行 ——
  `Content-Type` 落在 `audio` 大类(或 `application/ogg`)、HLS 的 MIME 或路径以 `.m3u8` 结尾、
  响应里带 `icy-*` 头(有的电台 `Content-Type` 写得很随意,靠 ICY 自己的身份兜住)。
  回 `text/html` 的一律不当直播:粘一个普通网页不该播出一个"假电台"。
- **不装作有时间轴**:播放页把进度条与两端时间换成一行「直播中」,快进/快退收起、上一集/下一集置灰(仍在原位、按不动)、
  倍速收起(直播是线性源);逐字稿第三页不给(直播没有"整段"这个边界,挂上去就是一个永远转不完的任务)。
- **不留痕**:不进历史、不写音频缓存、不计收听时长、不续播;播放态快照里也不留它
  (直播地址常带几分钟就过期的令牌,写进快照等于保证第二天点开必然"这一集播不了")。
- **断流就停**:播到流断开不自动接下一集 —— 用户要的是这个台,换到别的内容比静音更费解。
- 粘进来的如果是一个**有限**的音频文件,播放器一旦报出时长,进度条与快进快退就重新出现:
  判据是「直播流标记 **且**(时长未知 **或** 播放器自己判它是直播)」—— HLS 直播会报一个 60 秒的
  播放列表窗口,只看时长会退化成一条走不完的进度条(见 H238)。
- ⚠️ **投播(把一路流投到别的设备上)不在这一版里**。

> **工程要点**
> - Android 补了 `androidx.media3:media3-exoplayer-hls`(与本体同一个 1.3.1)。1.3.1 的 `media3-exoplayer`
>   本体里**没有 hls 包**,不加这条 `.m3u8` 会在 `DefaultMediaSourceFactory` 那一步直接判"不支持的格式"。
>   仍是 AndroidX 自家模块,不构成"接第三方 SDK"。
> - 三套实现(iOS 与 macOS 共用一套)的探针都**只收响应头,拿到就断开**:Android 用 OkHttp 的 `Range: bytes=0-0` + `Icy-MetaData: 1`;
>   macOS 必须 `dataTask(with:)` 驱动 delegate(见 H225 那条:`data(for:)` 会让 `didReceive response` 不回调);
>   鸿蒙必须 `requestInStream` + `headersReceive` —— `Http.probeCode` 走的 `request()` 要等整个响应体读完,
>   对无限流永远不结算,见 H237。
> - 探针与目录检索**并行发**,且直播先回来就先上屏:粘电台地址时 RSS 直连会一路白等到超时,
>   串行等于让用户先干等十几秒才看到"这就是那一路流"。
> - `Episode` 新增 `isLive`(各端同名,Android / macOS 进 JSON 编解码,缺字段按 `false` 读),旧数据不必迁移。

### 搜索更准:无关的 B 站条目不再混进结果(三端,2026-11-04)

- 按关键词搜「单集」时,视频来源那一路会夹进与关键词无关的推荐条目(接口对标题 / 简介 / 标签
  做模糊匹配,返回里也没有"这条是推荐"的标记)。现在结果按**标题强相关**过滤:去掉标点、空白与
  「的 / 怎么 / 如何」这类停用词后,标题须含整个关键词,或含其中任意 **2 个连续字**
  (照顾「学习资料」这种在标题里被拆开写的词)。「学习资料」实测 17 条候选滤到 6 条。
- **不会白屏**:一条都不相关时退回未过滤的列表,宁可留杂音也不让搜索结果空掉。
- 被挡掉的只有标题明显不相干的条目;标题里带关键词、内容其实无关的仍会留下 —— 这一层不做语义判断。

> **工程要点**:规则只借 `bilibili-search-purify` 的**严格标题匹配**,不接它的擦边 / 标题党 / 烂梗词表
> (主观判断,换领域就误伤,也无法验收)。日志新增 `dropped_irrelevant=<剔掉数>`;运行读数与坑见 H241。

---

## 1.0.6 补记 — 2026-10-31(同版本号重出包)

> ⚠️ **这一节的两条是 1.0.6 发布之后补的**,2026-10-31 **用同一个版本号 1.0.6 重打了三端包**,
> 并覆盖了 GitHub Release `1.0.6` 上的两个资产(apk / dmg,文件名不变、**字节变了**)。
> 代码改动**Android 与鸿蒙真机两条路径都验过**(失败不切条 + 成功回归),macOS 只过编译门。
> 代价必须知道:**版本号没升 ⇒ 已经装了 1.0.6 的客户端不会收到应用内更新提示**
> (它按版本名判定,见 H203);两端的 `versionCode` 也没动(Android `7` / 鸿蒙 `1000006`),
> 商店后台按"同码重传"是否接受要按各店规则试。鸿蒙的包重打了,但 GitHub Release 从来不放
> 鸿蒙资产(历史上只放 apk / dmg),它的出口仍是应用市场。

### 搜索里不再出现播不了的「充电专属」视频(三端,2026-10-31)

- 搜 B 站时,**充电专属**(仅付费可见)的视频不再出现在结果里。这类视频此前能被搜到,
  点播放会让播放条**先切过去**、再报「播放失败」—— 对方不给分段的音频轨(只回一段混流预览),
  解析必然失败、重试永远不会成功,看起来像播放器坏了。现在在搜索结果出口就挡掉;
  频道页与粘贴这类链接走同一道闸(表现是「没找到」,不再是「播放失败」)。见 H231。
- **已知残余**:修之前已经进了历史 / 待播 / 播放态的充电条目**不再切条**了(见下一条),
  点了只会提示「这一集暂时播不了」;把这些条目删掉即可。

### 播不了的一集不再把播放条与播放页切走(三端,2026-10-31)

- 正在听一集时,点了一条**暂时播不了**的单集(视频来源解析失败、充电专属、网络抖动),
  播放条与播放页**保持原来那一集**,声音继续;屏幕上只多一句「这一集暂时播不了」。
  此前会把条子和播放页都切到新的一集,声音却还是旧的 —— 看起来像播放器坏了。见 H232。
- 冷启动恢复失败时**不弹这句提示**(那时你没有做任何动作,弹出来只会莫名其妙);播放条也不会切。
- 顺带:解析失败的那一集不会再被记进历史、也不会写进"上次在播哪一集"。

> **工程要点**:三端都改成**先解析直链、解析成功才提交**(`commitAndPlay`),代次判据换成独立计数器
> (`playSeq` / `loadGeneration` / `playGeneration`)—— 原先拿"当前集 id"当判据,提交一推迟就会把所有
> 解析结果判成作废。提示通道各端原生(Toast / 顶部胶囊)。**队列上下文(下一集排的是哪一列)仍在解析前
> 落定**,失败后队列是新的、当前集是旧的;这一层没动,见 H232 残余。

> **工程要点**:充电标记不在搜索接口里(实测 `is_charge_video` 恒 0、`badgepay` / `corner` 全空),
> 唯一判据是 `view` 的 `is_upower_exclusive`,所以每条结果要补一次 `view` —— 20 条并发约 0.4–0.5 秒,
> 连续 57 次请求无风控;判定失败一律放行,不误删正常视频。日志新增
> `search count=<保留> dropped_charge=<剔掉>`(剔 0 条时不打印后半句)。

### B 站视频偶发「全都播不了」已修:接口秒拒时补试一次(三端,2026-10-31)

- 上一节改完之后留下一个副作用被用户撞上了:**解析失败一次都不重试**。于是视频站接口
  偶尔那一下**几十毫秒的连接被拒**(瞬时抖动,不是这台设备的问题)会让**连着几条** B 站单集
  都只得到一句「这一集暂时播不了」—— 读起来像"整个视频源坏了"。
  现在这类**快失败**会自动补一次(间隔 0.4 秒),补的这一次仍失败才提示;
  **真超时不补**(否则等待时间翻倍)、**接口明确回业务错的也不补**(充电专属、不存在的编号,重试只是白等)。
  见 H233。
- 顺带把失败原因打进日志:此前网络请求失败只留「阶段=请求异常 耗时=…」,
  现在带上系统给的错误码与文案(例:`code=2300007 msg=Failed to connect to the server`),
  「节点不给流」与"这台机器的网络当时不通"在日志里终于不是一句话。

> **工程要点**:重试加在三端的 `BilibiliSource.getJson`(接口层),不在 CDN 探活与播放器取流那两层。
> 阈值 `RETRY_FAST_MS = 3s` / 间隔 400ms 三端同值。Android 那侧 `getJson` 因此变 `suspend`,
> 连带 `fetchCandidates` / `isCharging` 一起改。**三端都取过证**(逐条日志见 H233 实测一节):
> 鸿蒙真机跑整条链(点一条没缓存的 B 站单集,`view ok` → `probe ok #0 code=206` → `解析直链成功` →
> `源=网络` → `state=playing`);Android 用 `.debug` 包覆盖装真机跑同一条链(不碰 `dist/`、不卸载),
> 关网后日志里出现 `retry after fast failure elapsed=7ms` + 恰好两次请求;
> macOS 用主机端探针把产品源码编成临时可执行文件,除了快失败要补(16ms 补一次、间隔 429ms),
> 还补了**另一头**:指向不可路由地址造真超时 ⇒ 只有一次尝试、没有 retry,证明"慢失败不补"这条边界成立。
> ⚠️ macOS 探针验的是**接口层重试**,不是桌面端整条链出声 —— 后者仍记在运行验收缺口(#59)。

> ✅ **2026-10-31 14:31–14:33 三端 `dist/` 已因这一条第三次重打**(维护者拍板:「dist 怎么不更新?
> 还有 GitHub 1.0.6 的 tag 也要更新」)。解包 grep 各端都取过正/负控制(新包非 0、上一批在架那份 0):
> Android dex `retry after fast failure` **1**(阳性对照 `playurl` 1)、鸿蒙 `entry-default.hap` 内
> `.abc` **1**(对照 `api.bilibili.com` / `playurl` 各 1)、macOS dmg 内二进制 **2**
> (判据词 `lit16:retry after fast failure elapsed=`,33 B;负控制打在 09:55 归档那批 = 0)。
> **代价与上一条同**:版本号仍是 `1.0.6` / `versionCode 7` / 鸿蒙 `1000006` / macOS build `3`,
> 所以已装 1.0.6 的人**仍收不到应用内更新提示**(H203),要手动覆盖安装才拿到这一条。
> 新字节与 SHA-256 见各端 kit 的 `store-copy.txt` 产物表;GitHub Release `1.0.6` 那两个资产已 `--clobber` 覆盖。

### 设置里多一条「检查更新」；「版本号没变但重新发布过安装包」现在也算一次更新（仅 Android，2026-10-31 落码）

- **设置 → 检查更新**:点一下主动问一次,结果直接写在这一行下面(正在检查 / 已是最新版本 x.y.z /
  检查失败,看看网络之后再试一次 / 下载中百分比),不额外弹窗。此前只有冷启动那一次静默检测,
  用户想主动确认根本没有入口 —— 而这正是上面那两条「同版本重出包收不到提示」发生时唯一能自救的地方。
- **同版本号重出包也会提示**:上面两节已经把这个缺口摆过三次(版本号没升 ⇒ 已装 1.0.6 的设备
  永远不被告知)。现在除了比版本名,还比**发布物那份字节的摘要**:GitHub 上同一版本名的安装包
  换了字节,就算一次可用更新,提示语是「这个版本重新发布过安装包」。
- **检测读的接口也换了**:从「最新那一版」的指针改成读**发布页的 release 列表**并在本机挑,
  不再依赖"发版时手动把 latest 移过来"那一步;一次请求同时带回摘要,所以问的仍是**一次**
  (未登录 GitHub 是每 IP 每小时 60 次,这一条不能被挪到定时器上)。
- ⚠️ **两点代价**:① 从应用商店装的那一份与公开仓库上那份字节不同,所以商店用户会**多问一次**
  「重新发布过安装包」,点「以后再说」之后不会再问(只问那一份字节);
  ② 「以后再说」现在记的是**那一版的那一份字节**,同一版本后来重出包会重新问 —— 这是刻意的,
  否则"重出包要提示"和"别每次都骚扰"两条只能成立一条。

> **工程要点**(见 H234):改的只有 `update/SelfUpdate.kt` / `SelfUpdateUi.kt` / `SettingsScreen.kt`
> 与五语 `strings.xml`(各 6 个新键)。用户最初提的判据是 `versionCode`,**这条被否掉**:
> 公开分发仓 6 个 tag 全指向同一个 commit,tag 与 release 里只有版本名,没有任何机器可读的 versionCode
> —— 要用它得先改发版流程。**本机 APK 的 sha256** 读的是 `applicationInfo.sourceDir`(安装不改包体),
> 按「版本名 + 安装时间」缓存,所以每个安装只哈希一次;前提是这份包**没有 split APK**。
> **验收状态**:编译门 exit 0;debug 包装机取到「已是最新版本 1.0.6」这一读数
> (同时是两道闸的负控制 —— 本机 `1.0.6-debug` 对发布页 `1.0.6` 没被判成重出包);
> 解包 grep 新旧两包对比,新判据词全部 **1/0**、阳性对照 **1/1**。
> **三条判据未跑**(需要界面在前台,当时被占用):断网 →「检查失败」、临时降版本名 → 弹窗并下载、
> **release 签名重打 → 那条「重新发布过安装包」真的亮起来**。第三条只是"该灭的灭了",
> **还没有"该亮的亮了"的证据**,不能算验过。
> ⚠️ **本条代码没进任何 `dist/` 包**(`-newer` 判据 8 个文件),GitHub Release `1.0.6` 那两个资产仍是 14:31 那批;
> 重打需要拍板(先归档在架那份的 mapping),而且**这条兜底救不了在野的这一版** ——
> 它自己在包里,当前 GitHub 上那份不带这段代码的 1.0.6 面对再一次重出包仍然不会被告知。

> **▶ 2026-10-31 18:2x:第四次重打已执行、资产已覆盖(用户拍板「执行全套重打和覆盖流程」)**。
> 上面那段「三条判据未跑」**当日 18:1x 全部跑完**,顺带抓出并修掉一个真 bug ——
> **H235**(断网冷启动后自动检测失败把状态留在「正在检查…」,`checkNow` 的防重入闸把之后所有
> 手动点击吞到进程重启;修法 = 失败分支两条路都给落点,提交 `372395b`)。三条实测:
> ①断网 → 副标题「检查失败,看看网络之后再试一次」+ `got nothing manual=true`;②版本名临时降 1.0.5 →
> 冷启动即弹「发现新版本 1.0.6」并**完整下载 65 MB + `sha256 verified`**;③ release 签名重打 →
> `republished=true`(本机 65,061,862 B ≠ 发布页 65,057,348 B),弹窗「这个版本重新发布过安装包 1.0.6」
> **真的亮起**,以后再说 → 自动轮 `update skipped` 静音、手动轮仍问(本机无 SIM,蜂窝触发蜂窝询问不可行,
> 改在 Wi-Fi 上让下载弹窗亮标题 —— 四个弹窗标题同走一处,判据等价)。
> **发布物**:`reverb.apk` **65,061,444 B / sha256 `81746b58…f6dc0c`** @18:21:02
> (硬规矩 1 四项与旧包同数;H234 判据词旧包全 0 → 新包 2+2;`-newer` = 0),
> **已覆盖 GitHub Release `1.0.6` 资产,digest 与本地逐字相同,`latest` 仍 = 1.0.6**;
> **`Reverb.dmg` 未动**(不含 Android 代码)。被顶掉的 14:31 批 apk + mapping 已归档
> `android/dist/_backup-1.0.6-published-1031-1820/`;Android kit 同步换 apk + mapping
> (旧 zip 归档 `_backup-1.0.6-kitPreRepack4-1822/`,逐条目差分 = 恰好 3 变 16 不变);
> 鸿蒙包与 kit 不动。**代价更新**:「救不了在野的这一版」仍然成立 —— 已装 14:31 那份的设备代码里
> 没有这段,不会收到任何提示,要等下一个版本;但**从这一批起**,往后任何同版本重出包都会被
> 已装本批(及未来各批)字节的设备问一次,「同版本重出包永不提示」的缺口从此闭合。

### 视频「这一集暂时播不了」再修一次:接口要匿名标识,而它只该给元信息那一层(三端,2026-10-31 落码)

- 上一轮(18:21 那批)之后用户报:**装着最新包,点 B 站视频仍然只有一句「这一集暂时播不了」**。
  这次不是装错包(版本号与日志里的新代码特征行都在),是**视频站把取元信息的那个接口收紧了**:
  不带匿名标识(`buvid3`)就直接回 **HTTP 412**,客户端只能看到"取不到"。
- 现在起播前先向视频站要一份**匿名标识**(它自己不拦匿名请求),拿到后**只在这一个接口上用**。
  用户看到的变化:**搜到的视频点开就能播**,不用重试、不用换网络。
- 副作用已排除:第一版把标识挂到**所有**请求上,搜索当场变成"零条"(接口回 200 但带一个风控凭证,
  界面上看起来就像没搜到)。现在搜索一律不带,搜索恢复正常。见 H236。

> **工程要点**:`ensureCookie()` 从 `x/frontend/finger/spi` 取 `b_3`/`b_4`,**只放内存不落盘**;
> 搜索一进来是 20 条并发,三端各用一次性守卫(Android `synchronized` / 鸿蒙 `Promise` 缓存 /
> macOS `Task` 缓存)避免同时发 20 次。`getJson(url, withCookie = false)`,只有两条 `view`
> 调用点传 `true`。**验收**:同一台手机同一出口 — `view ok mid=… parts=44`、`resolve candidates=3`、
> `probe ok #0 code=206`、`state READY`、`media_session state=PLAYING position=15514`(真的在走),
> 关键词搜索 `search count=17`(不再 `v_voucher`);鸿蒙 `assembleHap` / macOS `swift build -c release`
> 各 exit 0(两端的真机 / 运行验收仍按既有缺口记)。
> ⚠️ **~~这一条还没进任何 `dist/` 包~~ ▶ 2026-10-31 19:0x–19:10 已三端重出并发布**:
> Android `reverb.apk` 65,061,444 B、macOS `Reverb.dmg` 4,989,893 B、鸿蒙 `reverb.app` 1,157,634 B
> (+ `reverb-symbol.zip` 668,735 B),三端 `find -newer` 全 0、解包判据词 `frontend/finger/spi` 各命中;
> GitHub Release `1.0.6` 的 apk / dmg 已覆盖(digest 与本地逐字相同,`latest` 仍 = 1.0.6),
> 两套提审 kit 同批换好。**版本号没变** ⇒ 已装 1.0.6 的设备不会收到提示,要重新下载覆盖安装;
> 商店后台的同码重传接受度仍未验。

### macOS 也能在应用内检查更新(macOS,2026-10-31 落码)

- 桌面端补上和 Android 同一条链路:**启动后自动向 GitHub 发布页问一次**,设置里也多了
  「更新 → 检查更新」可以随时主动查,读数(检查中 / 已是最新 / 失败 / 下载百分比)写在那一行下面。
- 发现新版本会自己下载磁盘映像(几 MB),下完问一句「现在打开安装包?」——
  **打开之后由你自己把应用拖进「应用程序」**,与手机端交给系统安装器是同一个立场:应用不自行安装。
  点「以后再说」后,这一版不会再自动问;主动点「检查更新」不受它限制。
- **已知残余**:macOS 只按**版本名**判新旧。发布的是 dmg、本机装的是 `.app`,两者字节不可比,
  所以「版本号没变、重新发布过安装包」这种情况桌面端不会主动提示(Android 靠资产摘要比得出来,见 H234)。
- 同意页随新增的网络访问点补了一段说明,macOS 的 `privacyVersion` 3→4 会让现有用户重看一次;
  Android / 鸿蒙早已在请求同一个接口,版本号不动(理由写在 `Stores.swift` 那条常量旁边)。

> **工程要点**:`macOS/Sources/Reverb/Update/SelfUpdate.swift` —— 与 Android 同一个 release 列表接口
> (`?per_page=20`,不用 `latest` 指针)、同一套「有 dmg 资产的最高版本」挑法;下载候选为
> 「API 资产端点(带 `Accept: application/octet-stream`)→ 发布页直链」,302 的落地主机过白名单
> (`api.github.com` / `github.com` / `objects.githubusercontent.com` / `release-assets.githubusercontent.com`),
> 落盘后核字节数与资产自带的 sha256(CryptoKit),通过才从 `.part` 改名。
> 落点在 `~/Library/Caches/Reverb/update/`,文件名带 tag;「已跳过」按 tag 存 UserDefaults。
> 自动检测挂在 `RootView.task` 上 —— 同意门未过时这棵树不构建,所以请求天然在同意之后。
> **验收**:`swift build -c release` 与 `./package.sh` 通过;**桌面运行验收仍按既有边界记在另一台机器**
> (`docs/ROADMAP.md` 三-A),本机没有跑过界面与下载流程。

> **第六批同版本重出包(2026-10-31 23:0x,只换桌面那一个文件)**:`Reverb.dmg` 换成带这条功能的构建
> —— **5 079 986 B / sha256 `f4a2052e…528cc4`**(覆盖在 revert-cast 的 1.0.6 release 上,资产摘要与本地
> `shasum -a 256` 逐字相等);`reverb.apk` 未重打、摘要不动(`8f09048e…`,本批没有 Android 源码改动,
> 按硬规矩 20 不去碰它,免得让在架的 apk 比码旧)。公开仓 README 的 dmg 大小与校验和、release 正文
> 已一并更新,tag `1.0.6` 从 `44df23c` 移到 README 新提交 `72c1225`。**重出包的原因写在上面「已知残余」**:
> mac 侧认不出「同版本重打」,所以这一批只有**主动**下载的用户拿得到。

---

## 1.0.6 — 2026-10-30

> ✅ **出包定稿(2026-10-30)**:三份 release 产物已落各端 `dist/`,各自按硬规矩 20 核过「包比码新」
> (`find` 的 newer 计数为 0),读数见本节末尾「工程要点」最后一条。
>
> ✅ **版本号(2026-10-26 三处齐)**:Android `7` / `1.0.6`、鸿蒙 `1000006` / `1.0.6`、
> macOS `1.0.6` / build `3`(macOS 先行升于 10-25,手机端随本轮收口)。三端出包按硬规矩 20 各自进行。

### 视频链接当播客听(三端,用户可见)

- **粘贴视频页面链接(或它的视频编号),直接当一集来听**:封面、标题、时长、频道名都在,
  按播放就出声。不登录、不用扫码、不跳浏览器。按关键词做**单集**搜索时,这类结果会和播客单集并列出现;
  搜索框里粘的如果本身就是一条视频链接,它会被优先当成链接解析。
- **视频来源的单集不提供下载**(下载键置灰,并带无障碍说明):下载是长期占盘、需要你自己管理的动作;
  **自动缓存照旧** —— 听过一次就整集留在本机,下次直接从本地起播,受原有的缓存预算约束,
  可在设置「清除缓存」里一并删掉。
- **对付费(充电)专属的视频,余音拿不到可播的音频**:对方不给分段的音频轨,只回一段混流的
  预览 mp4(实测 21 分 0 秒 / 整条 25 分 39 秒),所以解析会失败、余音直接报错,不会拿预览段顶替整集。
  ⚠️ 此条 2026-10-31 更正:原写「对方只给约三十秒的试看」,两个字都错 —— 不是三十秒(是 21 分钟),
  也不是"没有音频"(预览 mp4 里有 aac 音轨)。真因只有一条:播放接口不给 `dash.audio`,而本端不读 `durl`。见 H231。
- **音频地址由对方按次发放、约两小时失效**,所以每次播放都重新解析一次,本机只记视频编号 ——
  也就是隔一天再听同一集仍然正常。
- **时长按"你正在听的那一段"算**(2026-10-29,三端):一条视频分很多段(分 P)时,搜索结果给的时长是
  **整条视频的总和**,而播放的是第一段 —— 于是历史里写着 7 小时 37 分、实际只有 18 分 47 秒。
  现在起播解析直链时把那一段的真实长度带回来,覆盖掉历史、播放页与缓存记录里的那个数,
  列表上搜到的那一行仍按它自己的口径显示(搜索接口没有任何字段能分辨"这条还有 25 段")。
  这正是批注与"从头听"的位置上限用的那个数,所以错的时候不只是难看。见 H226。
- **搜索框提示与来源标签**:输入提示改为「搜索播客/视频或粘贴 RSS 地址/视频链接」,字号收小一号、
  只占一行(此前在 Android 上折成了两行,光标看着像浮在两行中间;鸿蒙那端的提示字号比 Android 大一档,
  改长之后尾部出省略号、正好把「视频链接」四个字吃掉 —— 2026-10-30 单独收了一档,见 H229);
  搜索结果**逐条标出来源** ——
  单集行内带一枚来源小签(B 站 / Apple),节目那一段在表头标来源。单集结果是两路拼起来的,
  表头装不下两个来源,所以来源落在行上,滚到哪一条都看得见它从哪来。
- 三端一致(Android / macOS / HarmonyOS)。**订阅某个 UP 主这个方向本轮不做**(见 `ROADMAP.md`)。
- **隐私自述同步**:视频站的公开接口、短链、内容分发网络与封面地址都新增进了隐私政策第三节,
  同意页多一段「视频链接」说明;三端的已同意版本号一起进到 **3**,升级后会重新征求一次同意
  (新增网络访问地址属于重大变更)。`docs/PRIVACY.md` 与官网 `privacy.html` 同日改齐。

### 播放条(三端,用户可见)

- **X 关闭钮 + 粒子消散**:播放条最右端(队列入口之外)新增一枚 X,点击 = **停止播放并清掉
  正在播的上下文**,整条以粒子效果退场 —— 碎成小方块碎片向上飘散、渐淡消失,散尽之后
  列表内容才上移补位。**待播队列保留**(用户排的队不会被清),再播任意一集播放条照常回来。
  关闭后重启 App 播放条也不会复活(播放态持久化已清)。
  三端动画同一套物理(碎片向上抛射为主 + 随机四散、无重力、先快后慢),节奏按装机反馈调过一档。
- **Android 收束态文字**:为容纳新按钮,播放条收进底部栏那一态把按钮间距与命中区收紧
  (随收束动画平滑过渡,展开态不变),标题至少能显示四五个字,不再整行省略号。

### 关于页(用户可见)

- **「主要功能」清单补上「电台」**:五个语种(简中 / 繁中 / 英 / 法 / 西)各在第 4 条位置加一行
  「· 电台:随机漫游,或按时段与情境推荐」(繁体「電台:隨機漫遊」、英文 `Radio: roam at random or follow
  time-of-day moods`,法/西同义)。之前关于页从不提电台,而App 里电台一直在跑 —— 用户只能自己撞见这个功能。
  位置与措辞对齐鸿蒙端关于页,五语译文照抄鸿蒙已有的那五份,没有重新翻译。

### macOS 功能对齐(用户可见)

> 这一轮把桌面端与 Android / 鸿蒙的差距逐条补齐(`docs/MACOS-GAPS.md` M1–M12 / D1–D7),
> 形态按 macOS 的习惯做,不是照搬手机交互。**代码侧全部只过到编译与静态断言。**
> **2026-10-25 傍晚在同一份包上补跑了一轮真运行验收**(17:03–18:21,零源码改动 ⇒ 包没重打):
> 19 项里 12 项在屏幕上读到、5 项只读到一半、**2 项仍只有代码侧证据**(地区下拉的 12 项、追更落盘 300 条)——
> 逐条读数与"没读到"的原因写在 `docs/MACOS-GAPS.md` 六;每条自己的「没验过」原文仍留在缺口文档那一行里。

- **外壳改为三格**:发现 / 追更 / 音阁(与两端同一套顶层入口);音阁改成六段 ——
  订阅 / 收藏 / 下载 / **待播** / 历史 / 批注,待播段与队列窗口共用同一份列表。
- **发现页**:分类可排序(下拉末尾「自定义分类排序…」,弹窗里拖动行或用行尾上/下箭头,点「完成」才生效);
  单集封面与节目头像点一下直接进频道页。
- **批量操作**:追更 / 收藏 / 下载 / 历史与频道页都能进「选择」模式,多选后一次加入待播
  (已在待播里的自动去重,提示说的是真正加进去的条数)。
- **备份**:导出时可勾选分区(与手机端同一份 JSON);恢复分类顺序时「空数组 = 那份备份没排过」,
  不会把本机排好的顺序抹掉;「允许蜂窝下载 / 更新提醒 / 分类顺序」三格在 Mac 上原样保存并写回,
  手机 → Mac → 手机 往返不再丢。
- **播放**:退出再打开,队列、正在播哪一集与进度都还在;播过的单集自动整集留在本机
  (预算 300 MB,按最久没听淘汰),再次播放直接本地起播,断网也能听;封面同样有磁盘缓存(20 MB)。
  设置里「清除缓存」清掉榜单、逐字稿、音频与封面四条,「清除下载」只动你主动下的那些。
- **逐字稿**:发布方在 RSS 里带了逐字稿时优先显示(JSON / VTT / SRT),没有才回退本机识别。
- **关于与许可**:设置新增「关于」段(关于余音 / 隐私政策 / 开源许可 / 版本);首次启动先过一页
  隐私同意,不同意就退出。
- **细节对齐**:「清空待播 / 清空播放历史」都先问一次;地区列表补到 12 项;追更落盘上限 300 条;
  日志四行按 分享 → 发邮件 → 导出 → 清空 排序;「标记为已播完」只出现在发现页「继续收听」卡,
  「标记为未播完」只出现在音阁历史里已播完的行。

### 稳定性与隐私(三端,用户可见)

> 这一批来自 2026-10-25 那次代码体检(`docs/REVIEW-2026-10-25.md`):高 3 条 / 中 10 条 / 低 6 族逐条处理,
> 其中两条按实测订正后再修。**Android 与鸿蒙两批是零装机** —— 出错重试、蜂窝闸门、"进程死在写入窗口内"
> 三类都要专门夹具,一条没跑;macOS 那批跟着 15:50 那份包在傍晚的运行验收里被跑到一部分
> ("加载失败后进度不再归零"的正常路径有日志实证、失败路径只拿到一半)。
> 逐条状态与"哪条没夹具"回填在体检文档 §6,踩坑归口 H212 / H213 / H214。

- **一次崩溃不再抹掉数据**(Android / 鸿蒙):所有本地 JSON 落盘改成"先写临时文件、再改名替换",
  进程正好死在写入那一刻不会留下半截文件;读到坏数据时只跳过坏的那一条,不再把整份当"没有数据",
  并且禁止这次把空态写回盘上(旧写法等于一次故障永久变成丢订阅 / 丢历史)。
  macOS 侧早就是原子写,这一轮没动。
- **「仅在 Wi-Fi 下载」真的管住所有大流量路径**(Android / 鸿蒙):下载、播放缓存、
  以及**转写前的那次整集下载**共用同一份判据 —— 以前转写那条绕过了闸门,而且两份拷贝在
  「读不到网络状态时该不该拦」上方向相反,现在统一按拦处理。
- **播放出错后这一集还能再点**(Android):流式播放遇到可重试错误时自动重建播放器、最多退避重试两次。
  播放页上现在有对应的一行提示:**中断自动重投时**显示「播放中断，正在自动重试（第 N 次）」,
  **两次都用尽后**显示「播放失败，点按重试」并且真的可点(点一次重新走一遍选源)。
  五个语种(简中 / 繁中 / 英 / 法 / 西)文案齐,法语与西语那两句按屏宽实测改成最多两行 ——
  一行会把"第几次"那个数字省略掉。**已装机在法语与中文下逐态验过**(重投 1 次 / 2 次 / 失败 / 点按恢复)。
- **设置页的磁盘数字不再停在第一次打开**(macOS):「清除缓存」与日志大小两格,以前只在**第一次**打开
  设置窗口时算一次(SwiftUI 的设置窗口是隐藏、不销毁),第二次打开读到的还是那一刻的旧值。
  现在每次窗口重新成为当前窗口都重算,并且**不在后台定时扫盘**。
  ⚠️ **只过到编译门,运行侧一帧没跑**(准备做新旧二进制对照时屏幕进入锁定态);复跑形状见 H215。
- **备份往返不再改你的设置**:Mac 导出的备份恢复进手机,不会再静默打开「允许蜂窝下载」与「订阅更新提醒」
  (Mac 上这两格的默认与两端相反,已改回关);Mac 恢复备份不再把自己的历史整批顶掉手机那一份;
  Mac 的设置键集补齐「语言」与「订阅宫格」两格,与两端同为 14 键,手机 → Mac → 手机 往返不再丢。
- **日志不再记录搜索词**(macOS):隐私政策一直写的是「不记录搜索词、完整 URL 或安装随机标识」,
  而发现/搜索那几条源把用户输入的原文拼进了日志,日志里还带着安装标识的前 8 位 ——
  现在统一只记词数,并把"日志记什么"收到一处。**对外政策文案没有因此改动,是代码向已有的承诺对齐。**
- **一批会咬人的小错**:搜「AT&T」不再被服务端读成「AT」(查询串编码);从详情页切顶层标签现在真会切过去;
  逐字稿缓存不再因文件名撞名把 B 集的字幕显示在 A 集(三端同一形状,旧缓存里没有归属字段时照认,
  **不会把用户全部旧稿一次作废重转**);加载失败后进度不再被写回 0;
  后台刷新不再把未订阅频道的缓存整份顶掉(鸿蒙);切换语言不再泄漏一条回调链(鸿蒙)。

### 工程要点

- **视频播放这一路的三处口径修正**(2026-10-29,三端):① 多 P 的时长按"实际播的那一段"取值 ——
  解析直链处回 `ResolvedStream { url, durationSec }`,播放器拿它改元数据、重记历史、重写播放态快照,
  三端同一形状(H226);② 鸿蒙建音源失败时**不再**回落到 `p.url = url`(那条路只剩 AVPlayer 的默认头,
  UA + `Referer` 全丢 ⇒ 必然 403),改为把异常抛给 `handleLoadFailure` 报真实原因;③ 鸿蒙的
  `PodcastRepository.search` / `searchEpisodes` 补上 `Features.CATALOG` 闸 —— 与 Android 同址同判据,
  此前那句"受目录闸管"只写在注释里(H227)。
  **验收边界**:三端编译门全绿(Android `compileReleaseKotlin` / 鸿蒙 `assembleHap` /
  macOS `swift build -c release`)。**运行侧两台真机都跑完了**(2026-10-30,均 debug 包):
  Android(Pixel 3)/ 鸿蒙(Mate 60)各打出一条 `时长更正 27426s -> 1127s`(英文端为
  `duration corrected`),`playback_state.json` 的 `current` 与 `context[0]` **双双** 1127,
  历史行显示 `18:47` —— 队列副本那一份是这轮自检才发现也要换的(H228)。**macOS 只有编译门**,
  运行验收仍挂在另一台机器上。降级档(`CATALOG=false`)也**没有出包**,
  按硬规矩 1 的"包里没有"尚未取证。
- **一条遗留口径(登记在 `ROADMAP.md`)**:同一个视频在搜索结果里播一次、再从它的频道页播一次,
  会留两条历史(两个 id:`bilibili:search:<bvid>` 与 `bilibili:<bvid>:<cid>`),缓存也各存一份整集。
  同一 id 内不会重复下载(`AudioCacheManager.cache` 见账即返回)。
- 真机验收这批在 Pixel 3 上跑通并回写了 H114 / H115 / H116 三条补记(删除下载的确认对话框、三处播放模式
  循环切换、横滑分类条的光晕带与滚到最右消失),以及关于页五语通读;判据与**没验到的部分**逐条写在对应条目里
  —— 其中「装得下的条恒不出现」在 Android 侧找不到实例,按未验记而不是通过。
- ⚠️ **装机验证走的是 debug 包**(独立包名 `com.yuyin.reverb.android.debug`),在架 release 包与它的
  mapping 全程没动 —— 覆盖安装会把那份带真实数据的包替换掉,而这一轮不需要它出场。
- **1.0.5 那批「播放缓存」的运行侧验收,Android 这一半在 2026-10-24 真机跑完了**(Pixel 3,同一批装机窗口):
  断网冷启动确实从本地文件起播、300 MB 预算满了恰好淘汰最久没听的、播过的集第二次不再联网、
  「清除缓存」与「清除下载」各自只动自己那份(对方账本逐字节不变)。**逐条读数、取证工具与四条曾经读错的地方写在 H211**;
  **仍未跑的**:鸿蒙侧(设备没连上)、封面图片的离线那一半、真实蜂窝计费网那条闸门(本机造不出)。
  副作用照实记:双口径测试把 debug 包里的 2 份下载(86 046 971 B)与 9 集缓存(102 350 611 B)清掉了 ——
  debug 包的数据本来就是夹具,两集都能重新下载;release 那份与它的 mapping 全程未动。
- **收束态那条玻璃胶囊栏,原来"只有人眼能判"的第一条现在有读数了**:同一坐标 × 两个态量过,
  收束态底部带里「发现 / 追更 / 音阁」三个语义节点整条消失(0 个,展开态恒 3 个),而胶囊自己的控件全活 ——
  暂停↔播放、封面→频道页、标题→播放页,那颗球点下去也确实把栏展开。
  **所以"这一行点不动"不成立**,成立的是"只有三个 tab 点不动,且换页出路是通的";
  读数与一次假阴性的来龙去脉写在 H178 补记。
  剩下的仍是人眼那一档:栏 52dp 够不够、透镜鼓出 0.85dp 读不读得出来、封面 32↔36 那一档瞬移看不看得见,
  以及**"三个 tab 点不动"这个设计要不要保留**(事实已量清,取舍归维护者)。
- **macOS 这一轮的静态验收**:`swift build -c release` exit 0;
  数据层探针分别覆盖播放态落盘/读回 19 条、下载与缓存不变式 36 条、逐字稿解析与断句 55 条、
  分类排序语义 8 条,各带阳性对照;四套 `.strings` `plutil -lint` 全过、键集逐键相同(276 键)。
  **运行侧 2026-10-25 傍晚在同一份包上补跑了一轮**(见本节开头那条),界面/自动续播/跨启动恢复
  不再是"一帧没跑";剩两项仍只有代码侧证据,逐条判据在 `docs/MACOS-GAPS.md` 六。
- **macOS 1.0.6 出过两次包,当前这份又旧于源码了**(2026-10-26 现读):
  08:56 那份 4 766 205 B / sha256 `d0da1c94…ddae50` **没有直接顶掉** —— 先 `cp -p` 归档到
  `macos/dist/_pre-rebuild-1025/` 并核过与在装那份逐字相同;15:50 按 14:58–15:40 那批体检修复**重打**
  ⇒ `macos/dist/余音-Reverb-1.0.6-universal.dmg` **4 769 509 B** @10-25 15:50:36 /
  sha256 `fa6fbbb9…f08c0d`,`verify-bundle.sh` 全绿(架构集合 / 判据词 / 4 套 `.strings` / `Info.plist` 三键 / adhoc)。
  ⚠️ **但「播放条 X + 粒子消散」那批又动了 4 个 Swift 文件与四套 `.lproj`,10-26 这一轮再加一条
  `SettingsView.swift`(设置页两格按窗口重算)** ——
  `find macos/{Sources,Localization,Info.plist,Package.swift} -newer <dmg>` 现在报 **12 个条目(9 个文件 + 3 个目录)**,
  **所以这份 dmg 不能当作 1.0.6 的发布物交出去,按硬规矩 20 必须重打**。
  另:universal 构建多一条 `x86_64 architecture is deprecated for your deployment target (macOS 27.0)` 的
  编译期警示,它说的部署目标与产物对不上(二进制 `minos` 实测 13.0 / `sdk 13.0`),不影响产物,但别当没看见。
- **三端发布物状态(2026-10-26 现读)**:版本号已升齐 —— Android `7` / `1.0.6`、鸿蒙 `1000006` / `1.0.6`、
  macOS `1.0.6` / build `3`;而 `dist/` 里两个手机端仍是 10-24 那轮 1.0.5 的产物
  (`android/dist/reverb.apk` 65 028 676 B @10-24 10:28:37、`harmony/dist/reverb.app` 1 128 654 B @10-24 10:24:06),
  **本节的所有改动 —— 包含体检修复、播放条 X、播放页那行错误提示(五语)与 macOS 设置页那两格重算 ——
  都不在任何现有发布包里**(10-26 用户明确"先不用发布",所以这一轮三端 `dist/` 一律没重打)。
  三端现在处于"版本号已升、包还没重打"这一格,出包前不要分发;Android 因为已到 `7`,
  不会再出现同一 tag 下同名 `reverb.apk` 互顶那件事。
- **出包脚本的失败不再静默**(两端):鸿蒙 `build-release.sh` 按 hvigor 的**退出码**判成败并逐产物做新鲜度比对
  (原先 `|| true` + 只判目录存在,让 `--fast` 把上一份旧签名包当本次产物拷进 `dist/` 并通过末尾的 debugKey 校验);
  Android 出包把 `apksigner` 读证书 DN 的拦截**移到 `rm -f` 之前**(原先顺序反了,一次签名材料配错的构建
  会先把 `dist/` 里还能用的旧包连同 mapping 一起删掉,而在架那份的 mapping 本地只此一份)。
  ⚠️ **两条脚本改完只跑了 `bash -n`,本轮都没跑真构建**,新鲜度闸门也还没做阳性对照 ——
  下次真出包时要故意 `--fast` + touch 旧产物,验它确实拦得住。
- **鸿蒙 release 出包在新机上要 node ≤22**:hvigor 插件用了 `fs.rmdirSync(recursive)`,而 Node 23 起整个移除它
  —— 本机 PATH 的 node 与 DevEco 自带的都 ≥23,debug 全绿只是增量跳过了那段 native 构建。
  `build-release.sh` 现在自带版本闸(≥23 自动切 `~/Library/OpenHarmony` 那份持久化的 node 22,无可切给就打印下载命令并退出)。
- **鸿蒙装机口径多一条设备侧边界**:新增 `harmony/tools/install-device.sh`(默认装 debug hap,`--app` 装 release,
  `--replace` 卸载重装,并把两种被拒的报法分流)。实测结论:**鸿蒙 NEXT 的 hdc 侧载只认含本机 UDID 的调试 profile,
  release 正式签名一律被拒(`9568448`),与系统设置无关** ⇒ 日常装机验证一律用 debug 包,
  release 口径的真机验收走应用市场或 AGC 云真机(逐条实测见 H216)。
- **播放页那行错误提示的验收跑到哪一层**:编译门 `:app:compileReleaseKotlin` exit 0 + debug 包装机
  **三种态逐个读到**(重投第 1 次 / 第 2 次 / 失败),失败态点一次确证回到 `STATE_READY` 且提示消失;
  中文与**法语**各跑一遍 —— 法语那一遍不是走过场,它量出"一行放不下"(61 字 × ~18.1 px/字 > 948 px 列宽),
  于是 `maxLines` 改成 2。**判"截断没有"只能量截图墨迹**:uiautomator 的 `text=` 给的是完整语义串,
  被省略号吃掉的那几个字它照样返回。夹具的两条硬约束(要点已写进代码注释):
  要**只有流式一条路**的集才会出错(下载 > 缓存 > 流式,前两级不碰网络),
  且必须**在播放页里**触发(频道页点行只换内容、不进播放页)。逐条见 H217。
  **没跑的**:西语与英语那两句只按同一速率算过预算(≈1070 / ≈1010 px < 两行 1896 px),没上屏;
  改动**只在 debug 包**,`android/dist/` 仍是 1.0.5 那轮产物。
- **播放条 X 与粒子退场的验收跑到哪一层**:Android 编译门 0 错 + debug 包装机录屏(视觉模型确认碎片形态),
  收束态文字区从 ~12dp 回到 ~70dp;鸿蒙 `assembleHap` 过 + 装机(BRA-AL00)像素三段式
  21398→25985→20148 证明粒子链路真的在跑(深色背景下小碎片视觉判读不可靠,以像素为准);
  macOS 只到 `swift build -c release` + 四套 `.strings` `plutil -lint`,**真窗口的消散效果没跑过**。
  三端调慢一档后的节奏与 Android 收束文字仍等维护者复验。
- **「视频链接当播客听」的验收跑到哪一层**:三端编译门全绿(Android `:app:compileReleaseKotlin` exit 0、
  鸿蒙 `assembleHap` BUILD SUCCESSFUL、macOS `swift build -c release` exit 0);
  **Android 在 Pixel 3 上用 debug 包走完六步**(粘链接起播 / 关键词搜索并列 / 下载键置灰 / 二次播放走缓存 /
  候选换 CDN / 头不对时的失败提示),取流头那一项做过真正的对照:同一个 `upos-*` 主机**带头 206、不带头 403**。
  **鸿蒙与 macOS 只到编译门,一帧没跑** —— 两端各有一次机会被"能不能出错"挡住的路径
  (鸿蒙 `CONTAINER_ERR` 不携带 HTTP 状态、macOS 缓存命中要连播两遍才看得出),判据都在 H221 / H223。
  这一块踩到的六个反直觉点(H218–H223)已按「现象/根因/修法/教训」入库。
- **macOS 的取流探针一直是坏的,2026-10-29 修掉**(H225):`HTTP.probeOk` 用 `session.data(for:)` 建任务,
  而那种任务自带 completion handler,`URLSessionDataDelegate` 的**数据投递**回调整个不会被调 ——
  于是不管节点通不通都判"探不通",日志只说一句「all candidates probe failed」然后退回第一条去试。
  同一批真实取流地址在宿主机上做差分:**旧形状 `delegateFired=false code=0`,新形状 `code=206`**。
  改成 `dataTask(with:).resume()` + continuation 等 delegate 报告,并让三端的探针都**把状态码打出来**
  (`probe ok #0 code=206` / `probe #i code=503` / 全部失败时带上整串 `codes=[…]`)。
  改后真机读数:macOS「`resolve candidates=3` → `probe ok #0 code=206` → 缓存 8 683 265 B 整集落盘」、
  Android debug 包同一批(`view ok` → `resolve candidates=3` → `probe ok #0 code=206` → `state READY` → 同一字节数)。
  **`redirectProbe` 不受影响**(它用的是 `URLSessionTaskDelegate`,任务级回调照常);一并按本地 302 服务复验过。
  **仍未跑的**:鸿蒙那端的运行读数(设备锁屏),以及"第一条探不通、真的走到第 2/3 条"这条换路路径
  —— 本轮三次读数都命中最前面那一条,`fell back` 那一支只有代码侧证据。
- **1.0.6 三份发布产物与判据(2026-10-30)**:`android/dist/reverb.apk` 65 053 252 B @22:46:19
  (`sha256 2eb7c384…be8595`,合并后唯一那份,商店与 GitHub Releases 同一个文件)、
  `harmony/dist/reverb.app` 1 155 000 B @23:26:24(`sha256 df86b47a…04b10`,同批 `reverb-symbol.zip` 667 406 B,
  `build-release.sh` 的 `debugKey` 断言未命中)、`macos/dist/余音-Reverb-1.0.6-universal.dmg` 4 966 107 B @22:47:47
  (`sha256 16b0848a…ccae8aa`,架构断言 `x86_64 arm64`)。三端 `find <源码> -newer <产物>` 均为 0 ——
  其中鸿蒙那份是在搜索提示字号改完之后重打的(改码时间早于包),不存在"包比码旧"。
  **分发侧资产名是 `reverb.apk` 与 `Reverb.dmg`**:GitHub 会**吃掉**文件名里的非 ASCII 字符,
  带中文的本地名传上去首传变成了 `-Reverb-1.0.6-universal.dmg`(见 H230),改用 1.0.1 / 1.0.2
  已在用的 `Reverb.dmg`;两个资产的 `digest` 都与本地 `shasum -a 256` 相等。
- **商店截图整套重拍(硬规矩 20)**:三端界面都动过,Android 与鸿蒙各 8 张在 10-30 重拍;
  官网 `site/reverb/shots/` 的 `01-discover` / `03-player` / `09-settings` 由同一批母版导出,
  `10-licenses` 经 `git log --since=2026-10-17 -- LicensesPage.ets AboutPage.ets` 确认为空(页面未变),
  沿用上一批。**官网这批已全部上线并三方 SHA-256 核过**:三张图(10-30 23:5x)之外,同轮量出两份站点增量
  —— 首页能力清单补「粘贴视频链接,直接听音频」、隐私页「最后更新」改 **10-29** 并新增「关于视频链接」整段
  与视频站接口 / 短链 / CDN / 封面四类地址 —— 已于 10-31 08:0x 一并部署(两份都是 1.0.6 的合规前置,
  应用内同意版本已进 3);服务器 `reverb/` 与 `shots/` 条目数 5 / 17 前后不变。
  **商店后台上传仍是本地动作,未执行。**

---

## 1.0.5 — Android 与鸿蒙双端开发完,鸿蒙底部那批已 debug hap 装机量过七轮;**10-17 晚三包定稿 + 应用内更新真机走过,缓存那批仍未断网实跑**(2026-10-12 起,10-17 深夜更新)

> ⚠️ **这一节的验收状态与前面几节不同,必须先说清**:本批改动**两端各自编译通过**
> **【⚠️ 2026-10-24 改口:下面那句「缓存那一批…一条都没走」现在只对鸿蒙成立;Android 四条已真机跑完,见本节末与 H211。原文照留。】**
> (Android 两渠道 `compileDefaultReleaseKotlin` + `compileStoreReleaseKotlin` exit 0 /
> 鸿蒙 `assembleHap` BUILD SUCCESSFUL),**缓存那一批的装机与断网实跑一条都没走** ——
> 「断网还能翻列表」「播过的集第二次不出声于网络」「300 MB 满了会淘汰最久没听的」这三条
> 都只有代码与注释,没有真机数字。**例外是文末「变更(鸿蒙底部导航)」那一节:那两条 2026-10-13 夜已装机量过,
> 并当场修掉三处**(判据与遗留项见该节与 `docs/ROADMAP.md` 门 8 / 门 10)。
> 同一批底部导航的改动。**10-14 那两层(系统悬浮页签 + 播放条收成胶囊)与 10-15 的五轮
> (小圆球 / 缝挪到外面 / 与栏等高 + 系统栏淡掉 / 图标与封面三档改小)已在真机各跑过**,
> 但「缓存那一批」的断网实跑仍然一条没走。
> **出包状态(2026-10-17 深夜更新,以这一条为准)**:
> **当前 `dist/` 那三份是 10-17 22:43–22:46 那一轮**,它才是本节的最终产物 —— 因为本节最后两批功能
> (A16/A17 那两条界面收口、A18 那三条几何调整、以及**应用内更新**本身与它的同意页自述)全在它之前落码。
> `reverb.apk` **65 028 676 B** @22:44:36 / `reverb-store.apk` **3 580 267 B** @22:46:10 /
> `reverb.app` **1 127 580 B** + `reverb-symbol.zip` 656 400 B @22:43:18(逐条 SHA-256 与解包判据在两份上架文案的 §三/§四)。
> 同一天里出过**三份**(`.app` 依次 1 125 907 → 1 127 253 → 1 127 580 B),
> 再往前 10-17 09:00 那批是 64 958 828 / 3 547 283 / 1 110 731 B —— 留着这几串是为了说明
> **"同一版本号两次构建也能差字节",所以"包就绪"只能按 mtime + SHA 读,不能按版本号或文件大小感觉**。
> **Android 两渠道都装机复跑过**(商店截图就跑在 `dist/reverb-store.apk` 上:`pm path` → `adb pull` → md5 与 `dist/` 那份逐字相同);
> **应用内更新那条链路真机走过五条判据**(临时把版本名降一格触发,夹具已删净)。
> **鸿蒙这一份 release 包本身仍没装过机**(底部那七轮装机与本轮功能的验收跑的都是 **debug hap**,
> 换装 release 要先走备份-卸载-恢复那条流程);缓存那一批的**断网实跑两端都一条没走**。
> ⚠️ **这一句的 Android 半边已于 2026-10-24 作废** —— 缓存四条在 Pixel 3 全部现跑过(读数与没跑的部分见
> 上面 1.0.6 节那条与 **H211**);**鸿蒙半边这句仍然成立**(设备始终没连上)。原文照留,是为了记"当时确实一条没走"。
> **发布物料与这批包同批**(10-17 晚):两端整套重拍(Android 8 张 master + 8 张发布图 @22:53–22:59;
> 鸿蒙 9 张 master + 8 张发布图 @23:00–23:09,发布图 23:25 因补边取法改口重导一遍)、
> 两份 submission kit 用当前 `dist/` 产物重建(**26 个文件三方 md5 全等**,隐私两份跟着同意页自述一起换过)。
> ✅ **官网首页那 4 张已部署**(2026-10-18 16:4x,维护者点头后按 `docs/STORE-OPS.md` 六节逐文件走):
> 第 0 步先取线上哈希 —— 线上四张全是 `8909b111…` 那一串(10-17 19:44 上线的 17:3x 取景,已被重拍作废),
> 方向确认为**仓库 → 线上**;`--dry-run` 后逐张单文件 rsync(**不带 `--delete`、不传整目录**)。
> 验收 = 三方 SHA-256 逐字相同(仓库 = 服务器 `sha256sum` = `curl` 回来的线上页,四张全 200),
> 且服务器 `shots/` 目录条目数**部署前后都是 17**(十张 png + `_spare` + `store`/`web` 两个子目录都在)。
> ✅ **Android 1.0.5 已发 GitHub Releases** —— 传的是**公开分发仓 `cxyxlxdm/revert-cast`**(不是本机 git remote 那个私有 `reverb`)。
> 资产 `reverb.apk` **65 028 676 B**,GitHub 侧 `digest` 与本地 `shasum -a 256` 逐字相同(`6ac12c3d…`);
> 发完复跑 `releases/latest` ⇒ **`tag_name` 从 1.0.4 变成 1.0.5**,即**应用内更新的指针跟着移过来了**
> (这条链路本来就是查 `revert-cast/releases/latest`,1.0.5 不传上去它会一直停在 1.0.4)。
> 下载端点也复跑了一遍:带 `Accept: application/octet-stream` 取 asset,200、字节数对上、
> 落地主机是 `release-assets.githubusercontent.com`(应用侧白名单里那一个)。
> ⬜ **仍未做**:两份上架包提交商店审核(鸿蒙市场 + Android 商店渠道),材料位置见 `docs/STORE-OPS.md`。
> ⚠️ 本节里 10-16 22:27–23:54、10-17 09:00、17:07–17:10 那几批数字**都属于已被覆盖的历史构建**,
> 只作差分对照;10-17 白天那两条"物料与包同批"的说法**已失效**。
> ⚠️ **「Android 以后只维护一个包」是维护者宣布的方向,不是本节的现状**:两个渠道 flavor 一行没动,
> 应用内更新**只在自分发完整版**(商店那份是空实现桩,不检测、不下载、不申请「安装未知应用」权限),
> 落地要同时翻三处口径,见 `docs/ROADMAP.md` A19 与 `docs/FEATURES.md` 渠道差异那一行(解包判据见 H202)。
> **macOS 版不在这一批**(用户拍的端范围是 Android + 鸿蒙),桌面端本轮零改动、`macos/Info.plist` 仍是 1.0.4。
> 1.0.4 那三个包**已经出过并解包验收**,鸿蒙 1.0.4 也已上架(2026-10-12 确认)。
>
> **⚠️ 2026-10-23 补记 —— 上面这三句都成了历史,原文照留,状态在这里翻面**:
> ①**两 flavor 已于 10-18 合并成唯一一份包**(H205),「Android 以后只维护一个包」不再是方向,
> 应用内更新、内置目录、whisper 模型与麦克风权限**都在这份交商店的包里**;上面那句「一行没动」
> 与「商店那份是空实现桩」判据同批作废(仓库里 1.0.5 这一节当时没写合并,是这次补的)。
> ②**「仍未做:两份上架包提交商店审核」这条已结案**:鸿蒙 1.0.5 已提审(10-18 口径),
> **Android 1.0.5 已上线**(10-23 维护者口径,版本号只认控制台)。
> ③**本轮之后的改动(合并那批 + 10-23 这两批文档)不再单独提交商店,随 1.0.6 一起发** —— 1.0.6 还没开发。
> ④**官网已部署**(2026-10-23,`privacy.html` / `recommended.opml` / `index.html` / `README.txt` 四份):
> 第 0 步取线上哈希 ⇒ 真增量只有隐私页(线上 17,398 B 停在 10-09)与 OPML(线上仍 3 条 http 源,#152 结案);
> `index.html` 与 4 张 `shots/` 线上=仓库=服务器,本无增量,但首页第 109 行留着合并前的渠道叫法「完整版」
> (**上一轮的复扫词表没带这个词,所以它漏在网侧**),已删前缀、不补新断言;隐私页「最后更新」改 10-23
> (政策页自己承诺随发布改这个日期)。验收 = 四份三方 SHA-256 逐字相同 + 全 200 +
> 服务器 `reverb/` 与 `shots/` 条目数部署前后都是 5 / 17(**没动到别的文件**)。
> 流程与备份位置见 `docs/STORE-OPS.md` 四 与七。
>
> **⚠️ 2026-10-24 补记 —— 换机后双端各重打了一次;这一轮的"同版本号差字节"升成了「同字节数也差字节」**。
> 新机(Apple Silicon / macOS 27)按「构建 → 签名 → 出包」全局跑一遍的产物:
> `android/dist/reverb.apk` **65 028 676 B** @10-24 10:28:37,SHA-256 `d276eb604f03…`
> (它的 mapping `a8ffd93ff9837020` 落 `android/dist/reverb-mapping.txt`;**重打前**已先把旧机 10-18 那份
> 合并构建的 apk+mapping 归档进 `android/dist/_backup-1.0.5-mergedRebuild-1018-oldMachine/`,那是 `build-release.sh`
> 会 `rm -f` 顶掉的东西,H204/H205 的坑不能再踩第三次);
> `harmony/dist/reverb.app` **1 128 654 B** @10-24 10:24:06 SHA-256 `0bb9b1c0ff98…`,
> 配套 `reverb-symbol.zip` **642 060 B** `cca79b7b0ca6…`(符号包与市场侧崩溃栈还原同批,不能漏)。
> 上面 10-17 那句「同一版本号两次构建也能差字节」本轮**升级了一档**:新机那份与归档里旧机 10-18 那份
> **字节数逐位相同(65 028 676)而 SHA-256 不同**(`f3fc962270bd…` ≠ `d276eb604f03…`),
> 与 Releases 上在架那份(`6ac12c3d…`)也是同大小不同串 —— 所以"包就绪"的判据只能是 **mtime + SHA**,
> **按文件大小感觉会读成"没变"**,这正是清备份时"字节数相等不算相同"那条判据的同一件事。
> 验收:Android 解包审计 6 项全 PASS 且两条拧反的阳性对照都报 FAIL(断言有牙齿);
> 鸿蒙 `.app` 解包核对同样过了;两端产物对全部源码的 `-newer` 判据 **0 命中**(硬规矩 20)。
> ▶ **上面那句「macOS 这一轮出不了包」到傍晚作废**,读数按上午保留,结果见文末「10-24 傍晚补记」。
> **macOS 这一轮出不了包** —— 拦路换了性质:旧机那四层(版本门 / SDK 天花板 / 起不来产物 / `NavigationStack` 符号)
> 在新机一次全部消失,现在只剩**一台只装 Command Line Tools 的机器没有 SwiftUI 宏插件**(`@State` 展不开);
> universal 仍要完整 Xcode。端范围没变、`macos/Info.plist` 照旧 1.0.4。
> **商店与 Releases 侧不动**:重打只是"新机能出包 + 在新机把签名链路走通"的取证,**不改变 10-23 那条口径**
> (现有变更随 1.0.6 提交),也**没有去顶替 Releases 上那份 1.0.5**(顶不顶替归维护者拍)。
> 逐条读数与八条只有换机才会露面的东西记在 `docs/TROUBLESHOOTING.md` **H208**;新机缺件清单见 `docs/LOCAL-ASSETS.md` 二-A。
>
> **⚠️ 同日 10-24 下午补记(只翻上面两条的状态,不改版本与端范围)**:
> ▶ **下面 ① 到傍晚又被翻了一次**(② 的 `pillow`/`numpy` 也被解开一半),原文按当时读数保留,读数看「10-24 傍晚补记」。
> ① **Xcode 已在装,但许可未同意 ⇒ macOS 侧本机零条验收可跑** —— 上面那句「唯一能跑的
> `tools/selftest-verify.sh`」现在也跑不了(`exit 1`,失败在 `clang -arch x86_64`),
> 因为 `sudo xcodebuild -license accept` 之前 `/usr/bin/` 那层 developer-dir shim 全家只回许可提示,
> `git` / `clang` / `swift` / `xcrun` / `python3` 一起不可用(`command -v` 仍能找到,是假象)。
> **所以「装了 Xcode」≠「能出包」,结论要等三条按顺序重验才撤**:selftest → `swift build -c release` → `./package.sh`。
> ② 新机缺件少两项: `gh 2.103.2` / `ffmpeg 9.0.2` 已补(`brew list --formula` 现数 2/2),
> 但 **`gh auth status` 报 token invalid** —— 登录归本人,所以发版第 5 步(传 Releases + 两条 `gh api` 核对)
> 在这一台**目前走不通**;`pillow` / `numpy` 也缺,而 `pip install --user` 现在正被 ① 挡住。
> ③ 鸿蒙 `build-profile.json5` 的 **debug 签名段三行仍指旧机绝对路径**,而且实测是**活源头**:清空 `.hvigor` 后
> 重跑 debug 构建,新缓存里又出现 `/Users/liang` ×5 —— 不修则每次构建再撒一次,而**只验 release 看不出这条断了**。
> 签名段属签名配置,代理不代改。逐条读数与三条新教训见 H208 修法 3 与教训 9~11。
>
> **⚠️ 同日 10-24 傍晚补记(许可同意后把 ① 与上午「出不了包」那句翻掉;版本与端范围照旧不动)**:
> 本人跑过 `sudo xcodebuild -license accept` 之后实测 `xcrun --show-sdk-path` exit 0、`/usr/bin/git` 恢复正常,
> ① 里那条「用 CLT 真二进制绕开」的临时办法随之作废。按 ① 承诺的顺序重验三条:
> ① `bash macos/tools/selftest-verify.sh` **exit 0**;② `swift build -c release` **exit 0**;
> ③ `./package.sh` **第一次 exit 1** —— 报的 9 条「判据词 0 命中、这批改动没进包」**是判据自己的错,不是包缺东西**:
> Swift 的 `-O` 把 **9~15 字节**的字符串字面量编成**两条 `movabsq` 立即数**(头 8 字节一条、余下字节一条),
> 整词在 release 二进制里根本不连续 ⇒ 整词 `grep -a` 恒 0。把词表按 `lit8` / `lit16` / `sym` 三类重挑、
> 每条配上字节数守卫(词放错档直接报「配置错」而不是「没进包」)之后 **exit 0**:
> `macos/dist/余音-Reverb-1.0.4-universal.dmg` **4 161 690 B** @13:39:05(首跑那份 13:28:50 / 4 161 692 B),包内二进制 9 604 048 B、
> `lipo -archs` = `x86_64 arm64`、4 套 `.lproj`、ad-hoc 签名 `codesign --verify` 过。
> 逐层排除(旧 `.build` 缓存 / 脚本 bug / UTF-16 / 源码过期 / dead-strip)与那两条指令的十六进制都在 **H209**。
> **这一轮 macOS 改的东西一共三处**:`macos/verify-bundle.sh`(判据词表按长度分三档 + 每档配字节数守卫)、
> `macos/tools/selftest-verify.sh`(给那三条配置断各造一道变异),以及
> `PlayerController.swift` 里 `logName` 上方一条注释(那里原话「装机判据是同一条 grep」只对运行日志成立,
> 对 macOS 的 release 二进制里 `SEQUENTIAL` / `REPEAT_ONE` 这两个词不成立,已就地注明)——
> **注释不改产物语义,所以 `Info.plist` 照旧 1.0.4**;但因为动了 `Sources/`,傍晚按硬规矩 20 重打了一次,
> 现在 `dist/` 那份比**会进包的那些文件**都晚(`macos/Sources` + `Localization` + `Info.plist` + `Package.swift` 的 `-newer` 判据 0 命中;
> 之后只动了 `verify-bundle.sh` 与它的自检脚本两条工具,它们不进包 ⇒ 不触发第三次重打)。
> 而**这份 dmg 是"新机能出包"的取证,没有分发出去**,不改变上面「商店与 Releases 侧不动」那条口径。
> **⚠️ 作废的范围只到"出包 + 解包验收"这一层**:产物在这台**一帧都没跑过**,界面与自动续播那几项运行验收
> 仍没做(清单在 `docs/ROADMAP.md` 三-A);而「macOS 的运行验收固定在另一台机器」是 2026-09-29 定死的边界,
> **这条要不要跟着改归维护者拍**。② 里 `pillow` / `numpy` 那条:挡它的许可门已通,
> `python3 -m pip install --user pillow numpy` 现在跑得动,但**两样仍未装**,别按"已装"写。
> ▶ **③(鸿蒙 debug 签名段)同日 17:06 由本人处置完 —— 在新设备上重注册了 debug 签名,代理没代改任何签名材料。**
> 验法是**装出来验**而不是读配置:`assembleHap -p buildMode=debug` 的 `SignHap` 592 ms 执行 / BUILD SUCCESSFUL,
> `entry-default-signed.hap` **4 292 069 B** = 未签名那份 + 89 551 B;`build-profile.json5` 里 `/Users/liang` 归 0
> (阳性对照 `/Users/cxyxl` = 3)⇒ **硬规矩 12 那条 debug 装机验证在本机重新可跑**,
> 上面"每跑一次构建再撒一份旧机路径"随之停止兑现。
> **发布签名材料这次没被碰**(`harmony/signature/` 当日 0 个文件被改,release 段仍相对路径 + `keyAlias=yuyin`)——
> 但 DevEco 自动签名会重写整段(H123),所以每次重注册后这条复验是必做项。
> 读数细节(含 `unzip -l <hap> | grep -c sig` 恒 0 那个假阴性)见 H208 修法 3-② 傍晚补记。
> ▶ **同日傍晚又做一次资产盘点:`docs/LOCAL-ASSETS.md` §二 补了六条从没登记过的落点**,
> 其中两条不可再生级(两把私钥在工程外唯一异地复本、旧密文 + 旧 material 唯一成对副本),
> **外加一条比漏登记更急的实测结论:整节资产在这台机器上没有第二份拷贝**(`tmutil` 无目标、单卷 460 Gi)。
> 逐条读数、反扫命令与它的边界都在 §二 傍晚补记,不在此复述。
> **仍然挡着的只剩 ② 的 `gh auth login`**(发版第 5 步,归本人)与 ③ 的鸿蒙签名段(签名材料,代理不代改)。

### 新增

- **播放缓存:听过一集就留在本机,下次直接从本地起播**(Android 与鸿蒙)。某一集**第一次在线播放**时,
  后台顺手把**整集**取回本机;下次再点它,选源次序变成**下载 → 缓存 → 流式**,命中缓存就不再向发布方请求音频
  —— 断网时也能把听了一半的那集播完。它**不需要你点名、也没有进度条**:产品语义是"听过一次别忘了",
  不是"帮你存一份",所以三件事是刻意的:① 存在**单独的目录与单独的账本**里
  (`audio_cache/` + `audio_cache.json`,与 `downloads/` 完全不同的两套文件);
  ② 有**字节预算 300 MB**(约最近 6–8 集),超出按"最久没听的先删" —— 无上限等于把用户手机当网盘,
  而预算淘汰**永不触碰**你点名下载的那一份;③ **电台流不缓存**(没有"整集"可存,每台几十 MB 会刷爆预算)。
  同一道蜂窝闸门:默认设置下,蜂窝网络不会替你拉几十 MB。
  **两端都是"首播时后台整集拉全",不是"边播边存"** —— 这不只是鸿蒙一端的限制
  (AVPlayer 播 http 流时字节不经过 JS 层,本端拿不到数据),Android 侧同样选了这条路:
  两端语义一致(缓存里的每一集都是**完整可离线播**的一集),代价是多花一次流量。
- **断网也能浏览:封面图片现在会落盘**(Android 与鸿蒙)。已经加载过的榜单与频道列表(文字)本来就有磁盘缓存,
  **图片那一层此前鸿蒙一张都没存** —— 断网进发现页是满屏空白格,这一版补上本端自研的封面缓存
  (ArkUI 没有带磁盘缓存的图片库;20 MB 预算、按最久没用淘汰、限并发 4)。Android 复用图片库(Coil)已有的磁盘缓存。
  封面**不计蜂窝闸门**(两端一致):单张几十 KB,拦下来只会让列表出现空白格,代价与收益不成比例。
- **设置「清除缓存」的范围与口径**:占用数字现在计**五件**(榜单 + 频道列表 + 已生成逐字稿 + 播放缓存 + 封面图),
  清完当场重新统计;二次确认的正文逐项列出清的是什么,并明确写「不影响订阅与下载」。
  **「清除缓存」与「清除下载」是两个入口、两套文件**,互不越界。
  「仅 WiFi 下载」那颗开关的副标题跟着改口(现在是「关闭后蜂窝网络也允许下载与缓存」)。
- 两端关于页(含 Android 商店渠道那份独立覆盖的)、隐私政策页与同意页正文**五语同步改写**:
  原先那句「下载的单集**边听边缓存**」已经不再成立(下载与缓存现在是两条独立能力),改为分别表述。
- **点封面直达频道**(Android 与鸿蒙,1.0.5):列表里的头像/封面与迷你播放条上的封面现在单独可点,
  点进去的是**这一集所属的频道页**;行的其余部分照旧是"播这一集"。三处刻意不加:
  ① **频道详情页自己**(已经在这档里,再点就是往栈上压一份自己),② `feedUrl` 为空的旧数据
  (不做"看着能点、点了没反应"),③ 多选态下的封面(那时整行只有一个语义:勾选)。
- **多选批量加入待播**(Android 与鸿蒙,1.0.5):**追更 / 收藏 / 下载 / 历史 / 频道页**五栏长按任一单集,
  菜单里多一颗「多选」→ 进入勾选态,底部浮出一条 `已选 N / 全选 / 加入待播 / 退出`。
  勾选态下点行是勾选而不是播放,行尾那排操作图标先收起来。
  「**待播**」那一段**不参与多选** —— 它本身就是那条队列。
  提示的条数是**去重之后真的新增**的条数(入队对已在待播里的单集是静默去重的),
  一条都没新增时那句是「所选都已在待播里」。批量**一次入队、一次落盘**,不是逐条循环 ——
  第一版逐条入队在「全选」按到 1994 集那一列时把主线程占到 ANR,已改。
  **装机验过**(Android:Pixel 3 release 包)全选 1994 集 → 一次入队、按下到落盘 105 ms、无 ANR;
  整列都已在队里再按一次 → 「所选都已在待播里」且不写盘;勾 2 条 → 「已加入待播 2 集」;
  频道页 dump 71 个节点里「进入频道页」0 次;常规态点行仍起播。
  (鸿蒙:华为实机)全选 65 集 → 队列页整列进来;历史栏勾 1 条 → toast「已加入待播 1 集」;
  多选态按封面 → 条子读数每按一次 +1(证明整行的 onClick 没被连带触发,见 H187)。
  **频道详情页这一栏是 10-17 补的,两端各自真机再跑一轮**:Android(声动早咖啡 共 1058 集)
  长按菜单三项「下一个播放 / 加入队列 / 多选」→ 全选读数 1058 → `enqueueAll added=1058 of=1058 size=1058`
  一行、无 ANR、条子随退出选择态收起 → 待播页整列按序在场 → 「清空」二次确认清回空;
  鸿蒙(The Daily 共 50 集)同一套读数:`已选 1 → 已选 2`(证勾选位进了 ForEach 的 key)、
  全选 `已选 50`、`enqueueAll added=50 of=50 size=50`、退出多选后行尾图标恢复,
  滑到底时最后一行下沿 2272 在浮条上沿 2292 之上(让位量成对生效)。
- **长按菜单不再提供「标记为已播完」**(2026-10-17,两端,**所有单集列表一起收口**):
  发现首屏 / 追更 / 收藏 / 下载 / 搜索结果 / 频道页六列都不再给这一颗,`音阁 · 历史` 只保留
  **反向**那一颗(已播完的那些行给「标记为未播完」)。
  摘它的理由不是"改了看不见",而是**它多半根本没写**:三端的实现都是"在收听历史里找到那一集、
  改它身上的 played 字段",找不到就直接返回 —— 而浏览列里绝大多数单集从未播过,点下去连标题都不会压暗。
  真生效的那少数几条也只剩标题变暗一处,而**当页没有回程**(要撤得去历史栏找同一条)。
  反向那颗必须留在历史栏:发现页「继续收听」横条上的「标记已播完」改的就是同一份状态,
  横条按"未播完"过滤,不给回程那一步就成了不可撤销的操作。
  **待播那一列本来就没有这颗,这一轮也没加** —— 它自己就是那条队列,而且队列行不显示已播状态。
  行的标题变暗与打勾照旧按已播状态显示,只是别的页面不再提供改的入口。
  规则写进两端行组件的注释(`Components.kt` / `Components.ets`)与关于页自述,见 **H189 与 H192**
  (H189 当时那句"点了确实生效、只是看不见"被 H192 推翻)。
  两端各自真机跑过:Android 追更/收藏/下载/历史四类菜单 + 一次「标记未播完」的**状态读数**(整屏
  `content-desc="已播完"` 6→5、该集回到横条);鸿蒙走了一圈来回 —— 横条「标记已播完」→ 让位 →
  历史那一行出现打勾与「标记未播完」→ 点下去打勾没了、卡片回到横条原位。
  ⚠️ **两条没验到**:Android 搜索结果那一列(输入法注入进不去那个 Compose 输入框)、
  发现首屏「最新更新」那一列(两个渠道里它都不可达,`CATALOG` 都是 true)。
  **macOS 本轮没做同构**,它的单集右键菜单仍无条件给正向那颗(缺口清单见 `docs/MACOS-GAPS.md` D7)。
- **应用内更新**(仅 **Android 自分发完整版**,1.0.5)。每次冷启动读一次 GitHub 公开发布页的 latest 接口,
  版本比本机新就问一句;**Wi-Fi 直接下,计费网络先征求同意**(那一道闸门读的是系统
  `isActiveNetworkMetered`,与音频下载那道闸门同源,但**不读**设置页那颗「允许蜂窝下载」——
  一次一议,不是把许可常开)。下完**装这一步完全交给系统安装器**:未授予「安装未知应用」时把用户送到
  本应用那一页的开关,不替他做决定。点「以后再说」会把**被跳过的那个版本号**落盘,同一版本下次启动不再问,
  发布了更高版本才会重新问 —— 所以本端**不需要**「检查更新」按钮。
  校验叠了四层(https + 主机白名单在请求侧与 302 **落地**侧各一次 + 字节数 + 发布页给的 sha256),
  因为落盘的东西是要装进系统的。大陆商店渠道**连这套代码都不存在**(`src/store` 那份是空壳,
  包里既没有 `REQUEST_INSTALL_PACKAGES` 也没有那 10 条弹窗文案)。
  ✅ **真机走完整条**(Pixel 3,装在 debug 包上,`versionName` 临时降到 1.0.0 触发):
  检测命中 → 23 分钟下完 **64,958,828 B** → `update sha256 verified` → 「已下载完成」弹窗 →
  第一点「立即安装」跳系统那页开关(授权前)→ 授权后再点 ⇒ `com.google.android.packageinstaller`
  起在屏幕最前、认出「余音 / 要更新此应用吗」→ 杀进程重启走**缓存文件快路径**(不重下、不重复吃限额)→
  「以后再说」落 `skipped_tag` 且下次启动 0 打扰 → 下载中点「以后再说」真的打断阻塞读并删掉 `.part`。
  ⚠️ **两条边界如实写**:① 「非 Wi-Fi 先征求同意」那一支是**临时夹具**强制走出来的(这台机器
  `gsm.sim.state=ABSENT`、唯一链路上报 `IS_UNMETERED`,系统侧造不出计费态),夹具代码已删、未提交;
  ② **没有真的按下「更新」** —— 那份 APK 的 applicationId 是在架那个包,装上就是替用户覆盖他带真数据的客户端。
  逐条取证与那条链路为什么慢到 40–60 KB/s 记在 **H199**。

### 变更(鸿蒙底部导航,2026-10-13 起,10-14 再进一层)

- **鸿蒙底部 tab 栏改用系统组件画**,不再自绘。直接回应这一版收到的两条反馈:
  **栏太矮**(自绘版 42vp,系统档 56vp)与**太靠下**(此前栏底几乎贴到系统小白条,
  现在整条抬到手势避让区上方)。tab 图标 17vp → 24vp。**只动鸿蒙一端**,
  Android 的 48dp 玻璃栏保持不变 —— 两端底部外壳的口径从"同一占屏比例"改成
  "各按本端系统惯例",这条漂移已记进 `docs/FEATURES.md`。
- **10-14:系统那一层从"通栏"换成 `HdsTabs` 的悬浮页签**,对齐预装音乐 app 那一款:
  栏不再通到屏幕两边(**左右各收 23vp**),底部落在完整手势避让区之上,
  背景用**系统真材质**(`systemMaterialEffect`,按机型能力探针取档)而不是我们自己糊的那层磨砂。
  栏里每一格的内容(图标 + 文案)仍是我们的组件,这样选中色才跟着 App 内的强调色与手动深浅走。
  ⚠️ **一条明确的让步**:悬浮页签这条路给的是**点按切换**,没有"按住横向拖动切格"与
  "按压光晕 1:1 跟手"—— 系统组件里没有这个入口,先前那版自绘才有。这一条已按你选的优先级确认。
- **播放条跟着滚动收束**:向下滚够一段(累计 40vp)时,迷你播放条整块落进底部栏那一行,
  **左侧只留一颗小圆球**(球上是**当前那一格**的图标,点它把播放条展开回来,**不切页**);
  向上滚同样距离、或点那颗球,播放条与 tab 栏恢复共存。
  收束/展开走同一条弹簧曲线,tab 项在收束时整排淡出(布局不塌,所以落点不抖)。
  ⚠️ 10-13 那一版这里画的是一颗**回主页**按钮,10-15 装机对着参照物复看判定**口径错了** ——
  参考片里切到哪个频道、球上就是哪个频道的图标,它的语义是"整条栏收在这里",不是"回家"。
- **10-14:播放条自己改成胶囊**,和上面那条悬浮栏配成一对(此前它是**通栏**一条板子压在胶囊上)。
  左右各收同一道 23vp 缝、整块高度 60vp → **48vp**、圆角取半高 ⇒ 展开态是一枚**长椭圆**,
  收束态**整块被胶囊包住**(不再越出右沿)。内缩这道缝与栏的缝**共用一个常量**,
  所以以后栏宽变了播放条跟着变,不会各漂各的。
- **10-15:频道详情页的播放条改成悬浮**。此前它是页面 `Column` 的最后一行 —— 整块通栏、
  底边贴到系统避让区,于是读起来是"底部一块不透明的长方形板"(用户的原话)。
  现在与三个 tab 页同构:内容在下层、播放条浮在其上,左右各收同一道 23vp 缝、
  底边离避让区 8vp;列表侧用 `contentEndOffset(56vp)` 留滚动余量,末集能整条滚到它上方。
- **验收状态(10-13 那两条)**:**已在真机跑过一轮**(debug hap 装机)。栏高 56vp、栏下沿→屏底 28vp、
  图标 24vp、三格等宽**逐项量过并与参照物对上**;收束与展开双向走通,收束态下播放条自己的
  按钮路由正确。装机当场发现并修掉三处:
  ① **播放条显示时三个 tab 全部点不动** —— 那层只为定位而存在的透明容器把整条栏的点击吞了;
  ② **收束态封面比栏中心低 1.4vp** —— 进度线那 2vp 只算在顶部,改上下不对称留白;
  ③ **整块底部栏是一块白磨砂压在水墨深色界面上** —— 系统材质读的是"应用生效深浅态",
  而本应用从未向系统声明过自己那一档,现在改主题会同时告诉系统(「跟随系统」仍真的跟随)。
  ③ 影响首启观感:**默认主题就是深色,所以设备处于浅色模式时每台机器都会看到**。
  三条的根因与可复用的规律记在 `docs/TROUBLESHOOTING.md` H172–H174。
  **仍待人眼判断的只剩"收束动画跟不跟手"这一条。**
- **验收状态(10-14 那一层)**:**已在真机跑过第一轮**(同一 debug hap,装机前后各量一次)。
  判据与结果:① **系统真材质生效** ✅(列表从胶囊背后滚过去时封面被糊进胶囊,不是"整条透明");
  ② **几何** ✅ —— `dumpLayout` 量到 `TabBar [74,2415][1141,2597]`,参照物(系统音乐那一条)
  是 `[75,2415][1141,2597]`,**差 1px**;栏底到屏底 91px = 28vp = 整个手势避让区;
  ③ **点按切换** ✅ 三格各点一次都换页(按下那一下的点光源是瞬态,截图取不到证,**留给人眼**);
  ④ **选中色** ✅ 跟的是 App 内那颗强调色,不是系统主题色;⑤ **播放条纵向落点** ✅ 收束态整块在胶囊那条带内、
  展开态在胶囊上方留 8vp;⑦ **底部余量** ✅(只滚到底验了一页)。

  **装机当场发现并修掉一处**:只给 `barSideMargin` 时胶囊**按内容收缩居中**(实测 `[224,2415][992,2597]`),
  补 `barWidth` 之后第一版写的是 `'100%'`,结果**侧边距被整个顶没**(`[0,2415][1216,2597]`)——
  最终按"窗口宽 − 2×23vp"这个绝对量给,三档同值。根因与四条规律见 H176。

- **验收状态(10-14 播放条那一层)**:**同样装到真机量过**(第二轮,深色态)。展开态胶囊
  `[74,2235][1142,2390]` —— 与 `TabBar [74,2415][1141,2597]` **左右同缝**(差 1px 是 vp 取整),
  高 155px = 47.7vp,与胶囊上沿留 25px ≈ 8vp;收束态 `[74,2416][1142,2598]` 与胶囊等高,
  **最右那颗队列按钮右边界 1091,已在胶囊 1141 之内**(第一轮是 1164,越界 7vp 那条已消)。

  ⚠️ **一条刻意的没照抄**:参照物展开态是 40vp,这里停在 48vp。再矮就要把展开态封面压到 32,
  而封面边长在它自己组件内部、父层的属性动画管不到,40↔44 那档跳幅会从 4vp 涨到 12vp 并读得出来 ——
  **要做到 40 得先让封面尺寸可动画**,不是只改这一个数。

  **没做完的两条**(在 `docs/ROADMAP.md` 门 15):**浅色态在这两轮里都没复拍**(量的都是深色;
  **第三轮已补拍,见下面 ④**)、以及一次性的"首帧中间格没画"现象(两次冷启动各数了亮像素,
  **复现不出来**,先记着)。
- **验收状态(10-15 第三、四轮:小圆球 + 频道页悬浮)**:**真机量过**(同一 debug hap;
  ①②③的数在**深色态**取,浅色态补拍见 ④)。
  ① **收束态左端那颗球** ✅ —— 槽 `[74,2415][256,2597]` = 56×56vp 且**左缘与胶囊同缝**,
  盘 52vp、心 `(165.5, 2506.5)`,参照物是"直径 ≈172px、心 `(166, 2506)`",**差 0.5px**;
  盘上图标 `[126,2468][205,2546]` 与参照 `[126,2467][205,2545]` **逐像素相同**。
  这一条修了三版才对:第一版整块被撑到 68vp(收束态纵向留白和那颗盘叠加了)、
  第二版盘被居中到"槽 + 缝"那 70vp 上(偏右 6.6vp)、第三版外层仍走居中(再偏 7vp)——
  三处的根因都是**同一件事:缝属于"槽和封面之间",不参与盘的定位**,写在 `HomeSlot` 的注释里。
  ⚠️ 但这一版把这道缝**整个放进了胶囊内部**,装机仍读成一条 —— 第四轮改判见 ⑤。
  ② **盘面颜色**改判过一次:原先是强调色 16% 半透明,装机复看发现它把盘染成一层绿、
  和盘上那颗同色图标糊成一枚实心圆点;对照参考片两张截图(亮封面 / 暗封面各一张)确认
  **盘是中性半透明、强调色只出现在图标上**,于是换成 `onSurface` 10%。
  ③ **频道页悬浮播放条** ✅ —— 胶囊 `[74,2415][1142,2571]`(48vp 高、底边离避让区 26px = 8vp),
  末集滚到底落在 `[0,2155][1216,2415]`,**底边正好在胶囊上沿**,`contentEndOffset` 生效。
  ④ **浅色态这一轮补拍了**(设置页切到「浅色 · 宣纸」再切回):悬浮栏材质**跟着变浅**
  (H174 那条修在浅色态成立),展开胶囊与收束态那颗球都正常;球在浅色下读成"略深一层的玻璃 +
  强调色图标",与参考片亮封面那张同调 —— **② 那条"只由代码侧比过图"的缺口,两态都补齐了,
  但浓淡的最终裁量仍在人眼。**
  ⑤ **第四轮把"球是独立的一颗"落到几何上**(装机复看:①那版虽然把球挪出了胶囊,读起来仍是
  "胶囊左端鼓出一颗球")。根因是**那道缝给错了地方** —— ①把 14vp 全算成胶囊的**左内边距**,
  于是球盘右缘 249 与胶囊左缘 256 之间**只剩 2vp 外缝**,两个圆头几乎相切。
  拿参考片(`r4_ball.png`,同机同密度)重量:**外缝 32px = 10vp + 内白 15px = 4.6vp**,
  总距离(盘 → 封面 ≈ 15vp)与我们相同,只是缝在胶囊**外面**。
  于是 `MINI_PAD_COLLAPSED.left` 14 → 5,新增 `HOME_SLOT_GAP = 8` 挂在球槽的右边距上
  (不能挂外层 `Row` 的 `space`,那会让展开态那个零宽槽也吃一道缝)。改后**实测**:
  胶囊左缘 `256 → 282`、外缝 `2vp → 10.2vp`、封面左缘 `301 → 298`(参照 302,未动);
  展开态**逐像素未受影响**(胶囊 `[74,2233][1142,2389]`、封面 `[119,2246][249,2376]`)。
  ⑥ **一条报障查完没改代码**:「从发现切走时光晕最后跳回发现」—— 用绝对亮度量到的那团亮
  **是背后封面透过 IMMERSIVE 材质,不是选中指示**(选中态钉住不动、只换栏背后那一屏内容,
  那团亮跟着背景走)。换成"背景不变的逐帧序列 + 动画中途强制重建 + 冷启动首切"三种能成立的判据后,
  **未复现**;三条候选一条都没被指认,判据问题与取证教训记 **H178**。
- **验收状态(10-15 第五至第七轮:与栏等高 + 系统栏淡掉 + 三档观感改小)**:**三轮都真机量过**
  (最后一版 hap 4162863 B;数在**深色态**取,浅色态那一张同批补拍)。
  ① **收束态整块从 44vp 抬到与栏等高 56vp** ✅ —— 实测胶囊 `[282,2415][1142,2597]` = 264.6×**56.00vp**,
  盘心 / 封面心 / 栏心 `2506.5 / 2506 / 2506` 三线同线。旧 44 那一档装机读出两条:我们的胶囊
  **嵌在系统栏那条胶囊里**(那一行两层底)、按钮按 44 配所以比 tab 图标小一圈还被半高圆角削。
  ② **收束态把系统栏整条淡掉**(`barOpacity: collapsed ? 0 : 1`)⇒ 上一轮那条"三个 tab 点不动"
  从**待拍板改判为该形态的必然**:那一行归播放条与那颗球,要切页先展开。
  ⚠️ 装机才发现的两条性质:`barOpacity` 是**样式对象里的数**、不吃属性动画所以**瞬变**;
  且它淡掉的是**整条栏含系统磨砂底板**,于是球周围变成清晰的列表内容在透 —— 盘底 alpha
  一路从 0.10 给到 **0.45** 才读得出来(根因与规律见 H178 补记)。
  ③ **三枚按钮 24 → 20 → 16**,后一档才跨过感知阈值(13px 只占屏宽 1%,而播放/暂停是**实心**形状,
  按外接框缩 17% 肉眼不动);命中框不跟着缩(40vp,实测节点外 17px 仍可点)。**盘底 0.10 → 0.22 → 0.45** 同理。
  ④ **第三条意见"图标上下左边距父容器太近"量的其实不是按钮而是封面** —— 按钮当时离胶囊上沿
  实测 72px = 22vp,从不贴边;封面是 `4+40+4` / `6+44+6`,上下各剩 4/6vp、左 5vp。于是整机缩一档:
  封面 40/44 → **34/40**,纵向 padding 由封面反推 `(块高 − 封面) ÷ 2`(装机复量块高仍 56.00vp,没漂);
  第七轮再把收束态左内距 8 → **14**(实测 45px = 13.85vp,**三枚按钮 x 一像素未动**,位移由标题权重吸收)。
  ⚠️ 两条明知代价选下来的:球盘 → 封面总距因此到 **23.7vp**(参考片 15vp)—— 压回去只能减小外缝,
  而外缝小到 2~4vp 就复现第四轮修掉的"两个圆头相切";封面两态差 4vp → **6vp 且仍是瞬移**
  (尺寸在 `Artwork` 内部,父层动画管不到)。**下一轮若还要动这一档,正确方向是让封面尺寸可动画,
  不是继续缩数** —— 第八轮按"再往右 10px"试过 14 → 17,装机前用户改口,**未编译未装机,已回退**。
  三条取证纪律(词不是诊断 / 改档要跨过阈值 / 被驳回时先证明生效)记 **H179**。

  ⚠️ **顺带确认的一条(未修,待拍板)**:收束态胶囊 `[74,2415][1142,2597]` 与
  `TabBar [74,2415][1141,2597]` **完全重合 ⇒ 三个 tab 在收束态点不动**(实测点音阁格无反应、
  点追更格打开的是播放页)。当前唯一换页路径是先点那颗球把条展开。

  ⚠️ **频道详情页的悬浮条只在深色下量过**(同一批组件,浅色没单独取景)。

  ⚠️ **这一轮的取证过程本身出一个坑,已记 H177**:两次把"回弹中间帧"和"根本没注入成功的手势"
  读成"`contentEndOffset` 没生效",实际它一直是好的。**与参照物的两条剩余差额**(都不在这一轮的范围里):
  参照的收束态封面是**正圆 + 外圈进度环**(我们是圆角方封面、进度线在胶囊上沿);
  参照展开态 40vp / 封面 32vp(我们 48 / 40,受限于"封面尺寸不可动画",见上面那条 ⚠️)。


### 变更(Android 底部:播放条收成胶囊 + 随滚动收束,2026-10-15)

上一节那套形态从鸿蒙移植到 Android,**而用户点名保留的那条没动**:底部玻璃栏仍是自绘的
悬浮长椭圆,长按整栏放大、光晕 1:1 跟手、横向拖到另一格松手切换 —— 这些**不换系统组件**。
移植过来的是播放条那一侧:

- **播放条从通栏改成胶囊**,左右与玻璃栏**同一道缝**(24dp)。旧版是 `fillMaxWidth()` 的一块通栏
  `Surface`,换悬浮栏之后读起来像"两块不相干的板";宽度从此只有一个来源,栏改了播放条跟着改。
- **展开 44dp / 收束 52dp(= 栏高)**,两态之间由**一条弹簧**派生全部几何(块高、球槽宽、外缝、
  右内边距、整块落点、栏的透明度),不是六个动画各跑各的 —— 多条曲线会读出"散架"。
- **上下滑动自动收/展**:累计 ±40dp 翻转(与鸿蒙同一档,≈ 手指 13mm)。判据走
  `NestedScrollConnection.onPostScroll` 的**父级连接**,**没有改动任何一页的 `scrollState`** ——
  三张列表各自有滚动状态,提升它们要穿透三层;而这一层子列表自己会往上报。
  只认拖拽与惯性两种来源,程序化滚动不算用户意图。
- **收束态是"两个物体,不是一条"**:左端一颗独立圆盘(48dp,盘上是**当前那一格**的图标,
  点它把播放条展开、**不切页**)+ 播放条自己的胶囊(不透明底、与栏等高),中间 8dp 外缝;
  那一态玻璃栏整条**淡到 0**,所以那一行只有一层容器。
- **栏高 48 → 52dp**。⚠️ **没有一步到鸿蒙那 56**:一是历史上"把栏抬到 56"被人眼否过
  ("高度增加太多了,只需要增加一点点"),二是本端的透镜按住时约 53.7dp 高,栏一旦到 56
  它就不再鼓出栏外 —— 那正是点名要留的效果。**装机若读成"还是矮",下一步才抬 56(同时抬透镜静止高)。**
- **页面底部让位量按展开态恒定**,与收没收束无关:否则每次翻转都要重排整条列表,
  而翻转恰好发生在滚动中。
- ⚠️ **收束态那一行只有播放条与那颗球,三个 tab 点不动 —— 这是这一形态的必然,不是缺陷**
  (鸿蒙同一结论,已按"就是设计"结案)。想切格先点那颗球,或向上滚把条展开。
- 无障碍新增一条「展开播放条」(五语齐)。

**装机之后修掉的两条,都记进 `TROUBLESHOOTING`**:

- **H180 一划就闪退**:那条弹簧是 0.86 **欠阻尼**,落点过冲 ≈0.5%,而两态几何全从这一个分数派生 ——
  `lift = 60dp × (1−f)` 在 `f = 1.005` 时是 **−0.3dp**,直接喂进 `padding` 就抛
  `Padding must be non-negative`。观感上完全看不见(亚像素档),但约束检查不是亚像素的。
  修法是在派生几何之前**钳一次**(`fc = f.coerceIn(0f, 1f)`),五处几何改读 `fc`,**弹簧参数不动** ——
  那 0.5% 的过冲正是要的呼吸感。与旁边 `GlassNavBar` 已有的正确形状同一条(它中间隔了一层钳位)。
- **H181「怎么划都不动」是两个独立故障叠在一起**:① `onPostScroll` 的 `consumed.y` 与手指方向**反号**
  (向上划报负值),累计量因此走进"设为 false"那一支,而它本来就是 false;② 调用处的
  `Modifier.align(BottomCenter)` 传进了 `AnimatedVisibility` 的**内容槽**,被它自己那层容器吃掉,
  整块退化成顶对齐、顶边钉死在 1813.5px,`lift` 只剩"把容器撑高"。
  修法是符号在出口处换算一次 + 把 `MiniPlayer` 的 `modifier` 形参**删掉**(落点归调用方容器决定)。

**验收状态(照实记)**:两端 flavor 各过编译,default 渠道 release 包已重打
(**当前 `dist/` 那份是 2026-10-16 09:00:52 / 64 958 828 B / md5 `5c7395d6…`**,底下那两条读数
分别属于 08:08 与 08:27 那两份**已被覆盖的历史构建**,留着是为了说明"同一版本号两次构建也能差字节"。
解包处理量(09:00 那份):
**APK 168 条目 / 单 dex 6 418 180 B / `resources.arsc` 447 180 B / 权限清单 12 行(含 package 头,即 11 条)**;
逐项期望 —— native `.so` 1、whisper 模型 1、`RECORD_AUDIO` 1、
目录接口域名 `itunes.apple.com` 4 / `fyyd` 5 / `gpodder` 4、
新串「展开播放条」在 `resources.arsc` 命中 1,**全部非 0,成立**;
**计数口径写死**:二进制里的串一律 `LC_ALL=C grep -ao`(按**出现次数**计),不用 `grep -c`(按"行"计,
dex/arsc 的行没有意义)—— 上一版这里写的 1/3/3 就是 `grep -c` 的行数,复跑按 -ao 之后是 4/5/4。
中文串同样用 `LC_ALL=C grep -a`,阳性对照同批跑(追更 3 / 音阁 5 / 待播 5 / 现编的假串 0)。
装机判据用 uiautomator 的 bounds 而不是眼睛:播放键 `[617,1852][661,1896]` ↔ `[639,2006][683,2050]`,
落差 **154px = 56dp**,与算式 `lift(165px) − Δ块高/2(11px)` 逐项对得上;
那颗球的「展开播放条」在收束态出现在 `[111,2001][166,2056]`、展开态消失。
**12 轮往返:收束 12/12、展开 12/12,`pidof` 全程同一个进程、crash buffer 处理量 0 字节。**
✅ **08:08 那份已补装并复跑过**(2026-10-16 08:27,`adb install -r` 覆盖安装,签名相同所以数据全在):
判据是**把装机的 `base.apk` 拉回来比 MD5** —— `pm path` → `adb pull` → 两边都是
`13f1e704ce6c5c488b5a4bc765783352` / 64 958 828 B,**与 `dist/reverb.apk` 一字节不差**。
在这份之上重跑 **10 轮:收束 10/10、展开 10/10**,`pidof` 8526 全程不变、crash buffer **0 行 / 0 FATAL**;
播放键仍是 `[617,1852][661,1896]` ↔ `[639,2006][683,2050]`(Δ154px),球 `[111,2001][166,2056]` 只在收束态在。
⚠️ **这一轮顺手抓到一条取证陷阱**:下滑手势若**起笔在发现页的固定头部**(搜索框与分类 chip 那一段,
y≈500)就**一点都不会展开** —— 不是 bug,是那一划根本没进滚动容器、`consumed` 恒 0,累计器自然不动。
手势起笔落在列表内(y≈1300)则一次就展开。**"划了没反应"要先排除落点,再怀疑代码**,见 H181 补记。
(原先这里写的是"跑冒烟的是 07:55 那份、`dist/` 是 08:08,没重装" —— 那一条已闭。
两次构建之间只有 `ReverbRoot.kt` 两处注释行变过,`classes.dex` 差 4 字节、行号表位移。)
✅ **09:13 又把 `dist/` 现份(09:00 / md5 `5c7395d6…`)`adb install -r` 装上去复跑过一轮**,
这次的判据是"悬浮"那两条(见下一节末尾的 bounds 读数),顺带做外壳回归:
正向 3 次 ⇒ 播放键 `[639,2006][683,2050]` + 「展开播放条」那颗球在,反向 3 次 ⇒ 回 `[617,1852][661,1896]` + 球没了,
与 08:08 那份的读数**一字节不差**;`pidof` 11067 全程不变、crash buffer **0 字节 / FATAL 0 行**。
✅ **鸿蒙那份 1.0.5 已重打**(09:11:19 / 1 110 731 B,`debugKey` 断言过;旧 10-10 那份 1 098 727 B 已被覆盖),
解包验收见本节 store 那段之后;**截图 kit 也没随这批重建** —— 界面动了 ⇒ 硬规矩 20 要整套重拍,
等人眼那四条定稿后与最终包同批做。
✅ **store 渠道这一版补上了**(`reverb-store.apk` 3 547 283 B,**当前那份是 2026-10-16 09:07:26 / md5 `248492b0…`**,
165 条目 / 单 dex 6 403 632 B / `resources.arsc` 442 612 B):native + 模型 + `.so` 合计 **0**,权限清单 10 行(含 package 头,**9 条**)
**不含 `RECORD_AUDIO` 也不含 `MODIFY_AUDIO_SETTINGS`,也没有 `dataTransfer`**(`aapt2` rc=0,且整份打印出来数过行数),
目录接口域名 4/5/4、`AudioCacheManager` 3、新串各非 0(阳性对照同 default:追更 3 / 音阁 5 / 待播 5 / 假串 0)。
✅ 顺带把 #161 挂着的**缓存那批的解包判据(安卓侧)**跑完:`AudioCacheManager` 在两渠道 dex 各命中 **3 次**
(`LC_ALL=C grep -ao` 计次;阴性对照现编的假类名 `NotARealClassXyz` = **0**),
`清除缓存` 在两渠道 `resources.arsc` 各 **1**;`ArtworkCache` 在 Android **为 0 且应当为 0** ——
封面磁盘缓存是鸿蒙自研那一份,Android 复用 Coil(见 `docs/FEATURES.md` 渠道矩阵)。
✅ **鸿蒙那一半也补上了**(#166 的出包这一步已做,2026-10-16 09:11:19):`dist/reverb.app` **1 110 731 B**
(旧份是 10-10 的 1 098 727 B / 1.0.4)、`reverb-symbol.zip` 650 780 B,`build-release.sh` 末尾那条
`debugKey` 断言通过(在解出来的 `entry-default.hap` 上再跑一次也是 **0**)。
**处理量**:外层 .app 3 条目(`pack.info` / `pac.json` / `entry-default.hap`)→ hap **18 条目**,
`ets/modules.abc` **848 976 B**、`resources.index` **88 817 B**、`libs/` 下 **2 个 `.so`**
(`libreverb_pcm.so` + `libc++_shared.so`,本端 native 只有这一对)。
**版本**:`pack.info` 与 `module.json` 两侧都读 —— `1000005 / "1.0.5"`,`compatible/target apiVersion 23`。
**权限**(整份 `module.json` 打出来数过):app 级 **0 条**,module 级 **恰好 3 条** =
`INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`(没有第四条)。
**串**(一律 `LC_ALL=C grep -ao` 计次):目录接口 `itunes.apple.com` **4** / `fyyd` **4** / `gpodder` **3**;
缓存判据词 `AudioCache` **11**、`ArtworkCache` **5** ⇒ **与 Android 那条"必须为 0"正好相反,本端必须有**;
中文串在 `resources.index`:`清除缓存` **1**、`展开播放条` **1**、阳性对照 `追更` **4**、
阴性对照 `一句没入库的假串` **0** 与 `NotARealClassXyz` **0**。
⚠️ **仍未覆盖**:这份 release 包**没装过机** —— 机上现在是 debug 签名(`appProvisionType: debug`),
换装 release 要先卸载,按硬规矩 12 得走"应用内完整备份 → recv → 卸载 → 装 → 恢复"那条流程;
而缓存那批的**断网实跑**还要真的把网络关掉(本机 `hdc` 无 root,`wlan0 down` 那类做不到)。
⇒ #161 的鸿蒙那一半仍是"包侧已验、运行侧未验"。
✅ 顺手把挂了很久的"http:// 归 0"判据跑掉,而且跑在**解出来的 assets 原文**上而不是 dex:
default 包 `assets/seed_podcasts.json`(51 867 B)命中 **0**;store 包 assets 只有 3 条
(`baseline.prof` / `baseline.profm` / `guide_intro.m4a` —— 种子清单本来就不进 store),逐条 0。
⚠️ **鸿蒙那一侧没做同一条钳位**:它的收束弹簧同样是 0.86 欠阻尼
(`BottomBar.ets` 的 `MORPH_RESP 0.34 / MORPH_DAMP 0.86`),但 ArkUI 连跑七轮装机没崩过,
所以本条记为**未验**而不是"已对齐" —— 两端的几何参数落到 padding 的路径不同,不能类推。
读码已给出一个减轻担忧的结论(仍不算证明):**本端不同形**,那里从不手写"分数 × 长度",
`.animation()` 吃的是两个字面量、插值归 ArkUI;残余风险只剩"高度 56→0 那一支会不会算出负值"。
⚠️ **人眼那四条仍待复验** —— 栏 52 够不够、透镜鼓出量只剩 0.85dp 读不读得出来、
收束态三个 tab 点不动能不能接受、封面 32↔36 那一档瞬移在弹簧途中看不看得见。
**几何的一半已换成工具判据(上面的 bounds 落差),观感的一半仍然只能靠拇指。**

### 变更(两端 10-16 收尾:Android 频道页播放条改悬浮 · 鸿蒙滑到底保持收束)

两条都是上一节装机之后用户点名提出的,分属两端、互不相干:

- **Android:频道详情页与待播页的播放条改成悬浮**(用户:「Android 频道页的播放条不是悬浮的」)。
  这两页此前是 `Column { 内容; 播放条 }` —— 播放条**占一个布局槽**,把内容往上顶,
  读起来是"底部一块不透明的长方形板";而 tab 外壳那一处早就已经是悬浮的 `Box`。
  现在两处统一走一个 `FloatingMini` 外壳:内容铺满,播放条 `align(BottomCenter)` 浮在之上、
  离底 8dp,让位量经 `LocalGlassBottomPad` 传给那一页的 `contentPadding`(44+8dp)。
  **这两个入口的播放条不参与收束**:收束是给"底部还有一排 tab"那一行准备的,这两页没有。
- **鸿蒙:首页一路滑到底,播放条不再自己弹回展开**(用户:「播放条不需要恢复到原有样式,保持收束状态即可」)。
  根因不是阈值:**列表撞到边界之后的回弹同样走 `onDidScroll`,而且符号与刚才那一下相反** ——
  一次惯性划到底 = 拖拽段每帧 +1~+5vp(累计越过 40 ⇒ 收束),松手后回弹段是 `Fling` 帧、
  每帧 −3~−10.6vp、**一整串合计 −45~−48vp**,阈值只有 40 ⇒ **必然**把收束掀回去
  (逐帧取证与 30 次翻转中 15 次这种形态的统计见 **H183**)。
  修法是把方向**锚在手指真的按住屏幕的那一段**:只有 `Scroll` 帧更新 `morphDir`,`Fling` 帧只许延续它。
  「轻轻一划靠惯性往回滚」这种真意图照旧算(它的拖拽段本身就是那个方向);
  顺带把程序化滚动(`scrollTo`、换 tab 复位)也挡掉了 —— 那类滚动没有拖拽段(硬规矩 9)。
  ⚠️ **Android 没有做同构,而且是查过才确定的**:本端读的是 `NestedScrollConnection` 的 `consumed`,
  边界回弹走 overscroll 通道、**不进 `consumed`**,所以这边装机 10 轮划到底本来就没这个现象。
  两端滚动回调给的不是同一个量,不能互相类推(硬规矩 2)。

**验收状态**:鸿蒙那一条已在真机按可脚本化判据量过四项(节点 bounds,不看截图):
一路划到底 ⇒ `COLLAPSED y=2415..2597 h=182`;**到底后再硬划 6 次 ⇒ 仍 COLLAPSED**(本条判据);
从列表内往回划 5 次 ⇒ `EXPANDED y=2235..2390 h=155`;往回轻划靠惯性 ⇒ `EXPANDED`。
Android 那一条也在真机量过(2026-10-16 09:05,`dist/reverb.apk` 09:00 那份,`adb install -r` 覆盖安装):
① **"悬浮"的判据是滚动容器自己铺到窗口底** —— 频道页 `SCROLL [0,242][1080,2116]`,窗口高 2116,
而播放条那一块占 `1973..2094`(播放键 `[617,2012][661,2056]` 上下各半 = 44dp,离底 22px = 8dp),
**两者重叠 121px**;旧的 `Column` 排法里滚动容器只到 1973,不可能有这个重叠。
② **让位量对得上算式**:划到底之后末行底边 `y=1907`,到播放条顶 `1973` 正好 **66px = 24dp**(= 那页自己的 `contentPadding`),
到窗口底 `2116` 正好 **209px = 76dp**(= 24 + 展开档 44 + 缝 8)。
③ **这两个入口不参与收束**:连划 14 次向上之后播放键仍在 `[617,2012][661,2056]`,且整份 dump 里没有「展开播放条」那颗球。
④ **tab 外壳没被这次改动带坏**(回归):同一份包上正向 3 次 ⇒ 播放键 `[639,2006][683,2050]` + 球出现,
反向 3 次 ⇒ 回到 `[617,1852][661,1896]` + 球消失,与 H181 修完那轮的读数一字节不差。
全程 `pidof` 11067 不变、**crash buffer 处理量 0 字节 / FATAL 0 行**。
⚠️ **待播页只验到"悬浮"这一半**:该机当时队列是空的(`队列是空的。长按单集「加入队列」…`),
没有可滚的列表,所以末项可达那一条只在频道页量过。
⚠️ 另外这一轮第一次进频道页时 RSS 拉取失败过(`没能取到声音,换个词或稍后再试`)——
与本条改动无关(错误态与列表态共用同一外壳,播放条照样浮着),但记一句以免下次误读成布局问题。

### 修复(两端 10-16 第二轮:频道页底部那一小段不透明)

用户第二次点名同一处:**「双端现在在频道页底部依然有一小段不透明」**,并且在我怀疑播放条胶囊本体之后
明确否掉:**「不是胶囊,是别的那一段」**。

- **真凶是页面外壳,不是播放条。** 两端频道页都还留着更早的一层保护:**整页套一条底部内边距 +
  给这一层刷不透明底色**(Android 是 `FullScreen` 的 `systemBarsPadding`,鸿蒙是
  `NavDestination.padding({ bottom: bottomInset })` + `backgroundColor`)。
  于是列表被截在 `屏高 − 手势区` 那条线上,线以下**永远是一块纯色板**,滑到底也不会过来 ——
  上一轮把播放条改成悬浮之后,这块板反而更显眼了(它下面再没有东西替它说话)。
- **修法与 tab 外壳同口径**:外壳只垫顶部状态栏,背景铺满整窗;底部避让量拆成两处 ——
  **胶囊落点**(手势区 + 8dp 缝)与**内容让位**(手势区 + 44dp 胶囊 + 8dp 缝)。
  ⚠️ 两处必须同时给:只给落点 ⇒ 末行被胶囊压住;只给让位 ⇒ 胶囊贴到小白条上。
  原来那块板的存在理由就是把这两处合成一条 padding,拆它不能只拆一半。
- **播放条的落点没有因此次改动移动**(这是本轮的回归判据之一)。

**验收判据是纯像素的**:**从屏底往上数"连续整行同色"的行数,采样时排除系统小白条所在的 x 区间**;
内容直通屏底 ⇒ 该数应为 **0**,旧包的读数正好等于手势区高度。
两端节点树在这一页都不可用(Android `uiautomator` 的 bounds 一律截在 2116、鸿蒙 `uitest dumpLayout` 只回 sceneboard),
所以不看节点也不看截图。

| 端 / 页面                    | 修复前                               | 修复后                                                                   |
| ------------------------- | --------------------------------- | --------------------------------------------------------------------- |
| Android 频道页(声动早咖啡 1058 集) | 屏底往上连续纯色 **44px = 16.0dp**(= 手势区) | **0**;胶囊底边距屏底 **66px 未变**                                             |
| 鸿蒙 频道页(The Daily 50 集)    | —— 见下方阴性对照                        | 胶囊底边 2571(距屏底 116px = 手势区 + 8vp),其下方 2572..2684 **每行 56~195 个非底色采样点** |
| 阴性对照(同构建,加载失败的空白频道页)      | ——                                | 2572..2652 非底色采样点 **全为 0** ⇒ 上面那些像素是内容而不是阴影                           |
| 回归:两端 tab 页               | ——                                | Android 连续段 **0** / 鸿蒙底部各行 100% 非底色                                   |

⚠️ **Android 这一半是在两份产物上各量一次的**:第一轮只装了 debug(20:52),而用户手上跑的是
09:13 那份 release ⇒ 用户回读「Android 还有」完全成立。重打 release(`dist/reverb.apk` 21:11 那份,
签名 `CN=Yuyin Reverb`)并 `adb install -r` 覆盖装之后,同一条判据在**那份包上**复跑 = **0**。
两个渠道的 release 包都按这份代码重打过(`reverb.apk` 21:11 / `reverb-store.apk` 21:15,签名同为
`CN=Yuyin Reverb`),所以 `dist/` 里现在没有旧版外壳。

⚠️ **两端「待播」页仍取不到这条判据**:该机队列是空的(`队列是空的。长按单集「加入队列」…`),
没有可滚的列表。Android 这一页与频道页共用同一段外壳;
**鸿蒙 `queue` 分支本轮没动,仍是旧口径**(底部 padding + 无悬浮胶囊),是一条已知漂移,不是漏改。

### 修复(鸿蒙法语界面多显示了一个反斜杠,2026-10-17)

- **现象**:切到 Français,关于页「离线」那句显示成 `sur l\'appareil` —— 撇号前多一个**上屏的反斜杠**。
- **根因**:鸿蒙的文案文件是 **JSON**,那一处写的是 `\\'`(合法转义,解出来就是 `\` + `'`)。
  同一段文字在 Android 是 **XML**,撇号**必须**写 `\'` —— 两端**不存在一种通用写法**,
  从另一端抄文案就会带进一个"这里合法、但意思是反斜杠"的形态。
- **为什么构建没拦**:构建只挡"解析不了"的那一半(写 `\'` 进 JSON 会让鸿蒙构建直接失败),
  不挡"解析得出来但多一个字符"的那一半 —— 后者只能靠真机读渲染串。
- **修法**:鸿蒙 JSON 里撇号直接写 `'`。装机读回那整段:反斜杠 **1 → 0**
  (同一句新加的 `la page d'une émission` 一并核过);其余四个语种文件按「`\` 后随字符」逐形态扫过,**没有同类**。
- ⚠️ **已上架的 1.0.4 带着这个显示**。这条是"合法转义 + 同写法上屏实测"推定的,
  没有回读当时的装机截图。逐条判据见 `docs/TROUBLESHOOTING.md` H191。


### 变更(两端 10-17 晚:频道页那两处间距,以及「加入待播」那枚图标)

- **频道页的播放胶囊不再离屏幕底太远**(鸿蒙侧)。上一版把它做成"贴着系统手势条再留一道缝",
  而这台设备的手势条避让区是 28,Android 那边是 16 —— **两端写的是同一个式子,量出来却差四成**
  (占屏高 4.35% vs 3.06%)。现在这一页把避让区**钳到 Android 那一档**再加同一道缝,
  真机复量:两端都落在 24 上下。避让区更矮的设备仍然留得住那道缝,不会贴到屏幕边。
- **多选浮条与播放条之间现在有一道缝**(鸿蒙侧)。之前两者是**紧贴**的:浮条的落点数值上
  正好等于播放条的顶边,而代码里那段注释提到的"缝"从未真的实现过。现在两端同一式子
  (浮条高度 + 4),真机量到 14 px ≈ 4 vp,和 Android 一致。
- **「加入待播」那枚图标两端统一,以鸿蒙那枚为准**(Android 侧改动)。之前 Android 用的是
  Material 的"列表 + 加号",没有音符,读起来像"加进某个列表"而不是"加进播放队列"。
  也不能直接换成"列表 + 音符"那一枚 —— 它在两端都已经是**「打开待播列表」的入口**,
  同一个形状放在行内会变成两种意思(这是当初真机上被指出来过的)。
  Material 里没有"列表 + 音符 + 加号"这一枚,所以按鸿蒙那枚画了一份。
- 功能与文案**零改动**:这一轮只有几何与一枚图标,没有新增任何一条界面文字。
- ⚠️ 这三条都是**界面改动**,所以 1.0.5 那三份 `dist/` 包与两套商店截图**再次过期**,
  发布前要整套重打重拍(见 `docs/ROADMAP.md` A18 与 `docs/TROUBLESHOOTING.md` H195–H198)。

### 变更 + 修复(Android 隐私同意页,2026-10-17:补上「应用内更新」那段自述,顺带修掉两个上屏的星号)

- **同意页多一段能力自述**:「应用内更新(可选)」—— 说清启动时问的是**哪个公开接口**、
  那次请求**带什么与不带什么**、为什么默认只在 Wi-Fi 下下、以及"装"这一步在系统安装器手里。
  这条**只在自分发完整版**(五语),大陆商店版覆盖成空串、因此不渲染 ——
  与「真实频谱」同一套按渠道放字符串的做法,为的是**屏幕上说的那句与包里真有的权限/端点一致**。
- **隐私政策版本 `PRIVACY_VERSION` 1 → 2**:按本仓库既有规矩(「新增网络访问地址 / 新增权限」算实质性变更),
  ⇒ **所有用户下次打开会再看一次同意页**。商店用户那一段文字其实逐字未变,
  这一权衡写在常量旁边的注释里(没为它引入两套版本号)。
  同步改了的:`docs/PRIVACY.md` 与官网 `privacy.html`(端点表新增 `api.github.com` 一行、
  权限表新增「安装未知应用」、正文新增一节「关于应用内更新」)、`docs/PRODUCT.md`(隐私节 + 渠道差异表)、
  `docs/FEATURES.md`(渠道差异新增「应用内更新」一行)、App 内关于页那一条 bullet(五语;商店版那份关于页**不含**这一条)。
  ⚠️ **官网那份要重新部署才生效**,与既往一样是人的动作。
- **修复:同意页中文文案里那两个星号是真的显示在屏幕上**(见 **H201**)。「离线语音转文字」
  与「真实频谱」两段用 markdown 写法 `**…**` 标强调,而 Android 资源系统没有这一层 ——
  简中与繁中共四处、整屏 8 个 `*` 原样上屏。en/fr/es 那三处写的是 `<b>`,它被 aapt 收成样式跨度、
  又被取字方式摊平,所以**既不加粗也不显示标签**:同一段强调在五语里有三种形态,只有中文那种看得见。
  修法:中文四处删标记、强调交给标点(「——」与「:」),文件头写明这条规矩;`<b>` 保留(无副作用)。
- ✅ **装机判据**(Pixel 3,`1.0.5-debug` 覆盖装):重装后同意页**确实重新出现**(盘上 `privacy_version` 是 1)
  → 整屏文本节点 `*` 由 **8 → 0**、`<b>` 字面 **0**、新段落含 `api.github.com` 与「安装未知应用」两处关键串完整可读
  → 同意之前本次启动**零条网络日志、零条 `[Update]`**(整份日志按完整时间戳过滤,启动行之后只有它自己)
  → 点「同意并继续」后盘上落 `privacy_version=2`,这才出现
  `update check up-to-date local=1.0.5-debug remote=1.0.4`(本机版本已高于发布页 ⇒ 不打扰)。
- ⚠️ 本轮改了代码与资源 ⇒ 1.0.5 那三份 `dist/` 包**必须重打**(同意页不在商店截图那 8 张里,但包体已变)。

### 工程要点(影响开发与发布流程)

- **版本号双端已 bump**:Android `versionCode 6 / versionName 1.0.5`,鸿蒙 `1000005 / "1.0.5"`。
- **鸿蒙 `compatibleSdkVersion` 从 `6.0.2(22)` 升到 `6.1.0(23)`**(两个 product 一起)。这是系统悬浮页签
  那条路的**前置代价**:`barFloatingStyle` / `miniBar` / `hdsMaterial` 全部标 `@since 6.1.0(23)`。
  ⚠️ **口径一升,6.0.x 的设备就不再能安装本包** ⇒ 上架提交前要按这一条复核受众范围,
  并且**这是市场侧的可见变化,不是构建配置的内部细节**。
  再往上一层 `HdsTabsMiniBar.barLayoutMode` 要 **6.1.1(24)**,本轮**没有**为它升口径 ——
  播放条收束仍是我们自己那套叠在系统栏之上的实现。
- **缓存与下载的"三层分离"是结构性的**,不是界面上的判断:目录(`audio_cache/` vs `downloads/`)、
  账本(`audio_cache.json` vs `downloads.json`)、清理入口各一条。预算淘汰只遍历缓存账本,
  所以"缓存挤掉用户下载的那份"这类事故在实现层就不可能出现。
- **写盘三硬要求**(两端同):先写 `.part`、成功才 rename 并记账(失败/中断不留半截可播文件);
  **单飞且最新优先**(连着点开三集只下最后一集,旧请求直接 cancel/destroy);
  清理时**先清认领字段再删文件** —— 否则在途那次下载会在目录已空之后继续写、并把这一集重新记进账本,
  用户点了「清除缓存」却看到数字没怎么变。鸿蒙的封面缓存另加一个 `gen` 代号拦同样的复活路径
  (它在 rename 前检查代号是否还是自己那一轮)。逐条记在 `docs/TROUBLESHOOTING.md`(本批新增条目)。
- **起播选源必须是同步的**,所以鸿蒙侧的缓存命中表是内存 `Map<id, 路径>`:
  在选源那个调用点上做 `fs.stat` 等于把 IO 摊进播放链路。启动时的校验只按账本条目数逐个看
  (条目数由预算封顶,个位数),真正 O(文件数) 的目录扫描排在异步那一轮。
- **不改权限面、不申请 dataTransfer 长时任务**:缓存复用已有的网络能力与 `INTERNET` 权限。
  **代价是"App 退到后台/被挂起时,正在补的那份缓存会停"**,这一条**尚未实跑确认**(列在待验里)。
- **新增的两个目录不进任何备份**:两端系统备份都是**白名单**(逐文件 include),
  对着 `data_extraction_rules.xml` 与 `backup_config.json` 两份规则文件核过,不是推断。
- **最终批次现在是 10-17 17:07 / 17:09 / 17:10 那三份**(10-16 22:27–23:54 那一批被本轮「频道页接长按多选 + 标记已播完收口」替掉):Android `reverb.apk` 64 983 404 B / `reverb-store.apk` **3 559 571 B**、鸿蒙 `reverb.app` **1 127 253 B** + 符号包 656 295 B。**解包复核在 10-17 于新包上整条复跑**,数字与上面各段同口径,记在这里以免"改了码没重验包":
  处理量 —— store apk **165 条目 / 单 dex 6 422 628 B / arsc 449 156 B**、default apk **168 条目 / 单 dex 6 436 208 B / arsc 453 728 B**、
  鸿蒙外层 **.app 3 条目** → hap **18 条目**(`modules.abc` 889 836 B / `resources.index` 91 560 B / `libs/` 2 个 `.so`)。
  版本 —— 两侧 `aapt2`/`module.json`+`pack.info` 都读:Android `6 / 1.0.5`(两渠道同),鸿蒙 `1000005 / "1.0.5"`、
  `debug=false`、`buildMode=release`。权限 —— **先把整份打印出来数过行数**:store **10 行(含 package 头,9 条)**、
  不含 `RECORD_AUDIO`;default **12 行(11 条)**,含 `RECORD_AUDIO` + `MODIFY_AUDIO_SETTINGS`;
  鸿蒙 module 级**恰好 3 条**(`INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`)。
  渠道减法 —— store 的 `lib/` 与 `whisper-model` **各 0**,default **各 1**(`libreverb_asr.so` 1 679 264 B + 模型 59 707 625 B)。
  ⚠️ 那条 `grep -ic 'whisper|ggml|model'` 在 store 上报 **4** 是**子串误报**(`lifecycle-viewmodel` 那四个
  `.version` 条目),逐条回读后真命中仍是 0 —— 这就是"计数不为 0 先回读"的用处。
  目录接口串(`LC_ALL=C grep -ao` 计次)在三份包里都在 —— Android 两渠道 dex 各 `itunes.apple.com` 4 / `fyyd` 5 / `gpodder` 4,
  鸿蒙 abc 为 4 / 4 / 3。本轮两条功能的新串逐条非 0(`多选` 3 / `加入待播` 4 / `进入频道页` 1,在 Android 两渠道
  `resources.arsc`(449 156 / 453 728 B)与鸿蒙 `resources.index` 上各读一遍;鸿蒙那份是 3 / 6 / 1,
  差在"加入待播"本端还出现在队列段的其它串里,**这是串表口径不同、不是功能差异**),
  阳性对照 `追更` 5(鸿蒙 6)、阴性对照(现编的假串)**0**。
  明文判据 —— default 的 `assets/seed_podcasts.json`(51 867 B / 144 条 feed URL)`http://` **0**、`https://` 288。
  ⚠️ **鸿蒙包里有一处 `http://`,点名而不是糊过**:`net/CatalogFeedFilter.ets:6` 的
  `http://cdn.himalaya.com/…xml` —— 它是**不可达封禁清单**里的一条标识(2026-09-03 线下生成,命中即**不请求**),
  不是数据路径;清单按精确 URL 匹配,改 schema 会让这条封禁失效。Android 侧没有同一份清单(dex 命中 0)。
  `debugKey` / `signDebug` 在 abc 与 `resources.index` 均 **0**。
  ⚠️ **本轮新踩的两条计数口径**:① **「标记已播完」两端不同形** —— Android 那两条带「为」(`标记为已播完` / `标记为未播完`,两渠道 `resources.arsc` 各 1),鸿蒙那两条**没有「为」**(`标记已播完` / `标记未播完`,`resources.index` 各 1),交叉 grep 得到的 0 是**假 0**(第一轮就按 Android 的形态在鸿蒙资源表里搜,差点报成"文案没进包");② **`grep -c` 只有一个输入文件时打印的是裸计数**,配 `awk -F: '{s+=$2}'` 求和会让每个词都报 0(连"必须非 0"的目录接口三串也报 0),本轮一律改 `LC_ALL=C grep -ao … | wc -l`。

---

## 1.0.4 — 双端已出包,解包验收过;**鸿蒙已于 2026-10-12 确认上架**,Android 仍未发布

> 发布状态如实写:Android 两渠道与鸿蒙的 1.0.4 包都已出进各端 `dist/` 并**解包验收过**;
> **2026-10-08 又在这一份包上把双端真机复验跑完一轮**(许可页五语、商店渠道两层都不提离线识别、
> 倍速小数分隔符、法语/西语界面通读那三处修复)—— 两台机器装的是与 `dist/` 同一份码的 debug 产物,
> 包的内容按串与源码时间线两条都核过,详见 `docs/ROADMAP.md` 门 2 与门 5。
> ⚠️ **同一天的后半轮又改了源码**(底部加第三格「追更」、音阁加「待播」段、下载闸门改判据)。
> **2026-10-09 把这三件事的双端真机复验跑完了**(门 2 已跑):三格命中带按槽数均分两侧都量过、
> 追更页能起播也能长按入队、音阁六段逐段点过右端那颗动作、闸门两侧都在 Wi-Fi 下真的下完(鸿蒙 33,678 KB /
> Android 108 MB)。跑出问题并当场修掉的有两条:
> ① **鸿蒙的计费判据在这台设备上取不到信号** —— 连着 Wi-Fi 也不上报 `NOT_METERED`,于是判据退回
> **只有蜂窝才拦**,五语提示与权限用途串再改一次口径(现在按蜂窝说话),`docs/PRIVACY.md` 与官网隐私页同步改口;
> ② **两颗「清空」(待播 / 历史)与队列独立页那颗补上二次确认**(真机取证时误清过用户历史,见 H165),
> 段序号同时收成具名常量。⇒ **三包按这份最终码于 2026-10-09 23:38–23:43 重落 `dist/`,解包验收整条复跑(全绿)**,
> 核心判据是一对双向的:`modules.abc` 里 **`判定=蜂窝` 在新包 1 / 重打前那份 0**,而 **`判定=计费` 在新包 0 / 旧包 1**
> —— 它证明改的是拦截那一支的代码,不只是注释与文案(重打前那三份当时备份在 `*/dist/_backup-1.0.4-preGateWording-2337/`,
> 该备份连同 1.0.4 的其余 dist 归档已于 2026-10-18 清理,所以这一对 new/old 现在是记录、不可复跑,判据见 H204;
> 逐条数字与命令见 `docs/ROADMAP.md` 门 5「第十二次出包」那一段)。
> **两条如实没验到**:蜂窝网络下"确实被拦"这一寸本机造不出(设备无蜂窝数据)、
> 五语拦截 Toast 因此也没取到。**仍只能用耳朵验的那一条没变**(读屏念进度条,两端工具都取不到无障碍字段)。
> ⚠️ **2026-10-10 又改了源码,所以上面那三个包又比码旧了**:这一轮把「追更」从"每源 12 集 / 全局 100 条"
> 改成**全部订阅频道的全部单集**(落盘改留最近 300 条),两端关于页与空态文案五语一起改口。
> 双端编译与构建都过了(Android 两渠道 `compile*Kotlin` exit 0 / 鸿蒙 `assembleHap` BUILD SUCCESSFUL),
> **装机数字当天也在两台真机上读完了**(门 2 已跑):Android 同机差分 `episodes=24` → `160` → 挂第三个源 `550 persisted=300`,
> 鸿蒙 `得到 390 条 落盘 300 条`;两端都能翻到最早那一集(2018-12-18),冷启动 `am start -W` 与 160 条时同量级。
> 顺带推翻了我自己先前写的一个估算("单条约 7 KB ⇒ 全量落盘几十 MB"):实测中位 0.8–3.6 KB,300 条是 0.33–0.74 MB。
> **2026-10-10 把第十三次重打(三包)+ 解包验收跑完了,全绿**:判据仍是一对双向的串 ——
> Android `classes.dex` 里 `persisted=` / `parse=` / `sort=` **新包 1 / 旧包 0**,鸿蒙 `modules.abc` 里 `末次合并` **新 1 / 旧 0**。
> ⚠️ **这一次解包验收抓出一处真缺陷并已修掉(H169)**:Android 的关于页**物理上是两份** ——
> `app/src/store/res/values*/strings.xml` 覆盖了同名键,所以改完主 flavor 的五语,**商店渠道那份不会跟着变**;
> 实测 store 包里「追更」栏与「音阁六栏含待播」「播放模式」三条**新 0 / 旧 0**(不是"不适用",是真的漏了)。
> ⇒ 补上 store 五语那份后**只重打 store 一个渠道**(第十四次,09:37):15 条新串 **1 / 旧 0**、7 条旧串 **0 / 旧 1**,
> `resources.arsc` 439,804 → 440,704 B 而 apk 字节数与旧包相同(3,534,995 B)、md5 变 —— **按串与 arsc 判,不按 apk 体积判**。
> **这一处仍只能用代码与解包证明**:store 关于页那五语**没有装机通读**(两渠道同包名,装它会覆盖用户机上那份 default debug)。
> 当前 `dist/` 里的三份 = **第十三次的 default + 鸿蒙,加上第十四次的 store**;逐条数字见 `docs/ROADMAP.md` 门 2 / 门 5。
> **2026-10-12 更新**:**鸿蒙 1.0.4 已上架**(维护者确认)。**Android 商店渠道仍停在 1.0.1** ——
> 1.0.2 那条误报拒因没解,再传大概率撞同一堵墙(见 `docs/ROADMAP.md` #62);自分发 apk 不受此限。
> macOS 的 1.0.4 包还没出(本机出不了,见下)。
> **Android 与鸿蒙的下一版是 1.0.5**(播放缓存),它的码已经不与这三份包一致 —— 见上面那一节。
> ✅ **提审前把门 5 整条独立复跑了一遍(2026-10-10,不重打包、不沿用上一轮记录的数字),全绿**;
> 顺带补上三项此前一直挂在"未覆盖"里的取证:
> ① 两个渠道与 **1.0.2 归档那两个包的证书 SHA-256 逐字符相同**(同一把签名钥匙 ⇒ 老用户是覆盖升级,不是换签名);
> ② 包内证书有效期读到 **2026-09-05 → 2054-01-21**(在线校验 / CRL 仍未做);
> ③ 鸿蒙 release 侧读到 `debug=false` / `buildMode=release` / `apiReleaseType=Release` 三个标记,
> 权限**集合相等**(恰好三条)。逐条见 `docs/ROADMAP.md` 门 5「提审前独立复跑」那一段。
>
> **这一版是 Android 与鸿蒙双端一起走的**:两端的版本号已升到 1.0.4(Android versionCode 5 / 鸿蒙 1000004)。
> 主线是四件事:**批注**(三端同一份数据格式)、**播放队列与正在播的那一集跨启动还在**(来自用户反馈),
> **鸿蒙把 Android 剩下的三处补上**——发现页分类自定义排序、备份的分区勾选、设置分区真的能跨端搬运,
> 以及**末轮的信息结构调整**:「最新」从音阁的一个分段提升成底部第三格「追更」,
> 播放队列在音阁里有了自己的分段「待播」(两条都来自用户提的意见)。
> 市场审核在 1.0.3 那轮提的一条(主题「跟随系统」要重进才生效)也在本版修掉。
>
> 桌面端补上 1.0.3 的那颗按钮:macOS 现在也有播放模式,以及「这一列播完自动接下一集」。
> macOS 没有单独发过 1.0.3(它停在 1.0.2),这批改动随它的下一个包出。
> **`macos/Info.plist` 已占好版本号 1.0.4 / build 2**,Android / 鸿蒙 1.0.3 的对外说明不回改。
> **验收状态如实说明**:macOS 侧目前**只过了类型检查**,包还没出、界面一帧没跑起来看过 ——
> 本机(只有 Command Line Tools、系统 12.7.6)六层都不够:SwiftPM 5.7 vs 工程要求 5.9、全机无 macOS 14 SDK、
> 系统支持线升不到 13、`.app` 的 13.0 门槛会被 LaunchServices 拒、SwiftUI `NavigationStack` 缺运行时符号、
> 而 universal 编译要的 xcbuild 只随完整 Xcode 分发 —— 详见 AGENTS.md「macOS」一节。
> `macos/package.sh` 已改成**在能干活的机器上一条命令跑完**:**universal 编译**(arm64 + x86_64,并**硬断言**
> 两个架构齐 —— 少一个就不出 dmg)→ .app → ad-hoc 签名 → **解包验收**(见下面的工程要点:判据词 /
> 四套 `.lproj`(简中是基础语言)/ 版本号三键 / 架构集合相等 / `codesign --verify`,**每条都判成败、
> 不过就不出包**)→ dmg 进 `macos/dist/`,文件名的架构标记由实际架构推导。
> **为什么补 universal**:已经发出去的 1.0.2 dmg 是 **arm64 单架构**,而 arm64-only 的二进制在 Intel Mac 上跑不起来
> (Rosetta 只翻译 x86→arm 这一个方向)⇒ **Intel 用户装了打不开**;成因是 `swift build` 默认只跟随构建机芯片。

### 新增

- 播放模式移植到 macOS:音阁「最新 / 收藏 / 下载」三段与频道主页的单集列表各有一颗播放模式按钮 ——
  点击在顺序 / 单曲循环 / 随机之间循环切换,每个列表记住自己那一格,重启后仍是原来的模式(macOS)
- 列表播完自动连播(macOS):此前桌面端一集播完就停,只有排进播放队列或开随机电台才会接下一集
- **macOS 的 dmg 改为 universal,Intel Mac 从此装得上**(工程要点,但对用户可见):
  1.0.2 那个包只有 arm64,Intel 机器装了打不开且没有转译退路
- **批注 · 写下这一秒(三端)**:听播客时像读书划线那样记下那一刻 —— 播放页上那颗「写批注」的入口
  (Android 与鸿蒙在「更多」菜单里,macOS 是动作行上的一支笔),
  弹窗顶上就是你按下时的时间,写一句话存下来;音阁多出第 6 段「批注」,把所有批注按写的先后连成一条
  **跨单集的时间线**,点任意一条就回到那一秒接着听(一集可以有很多条,与「印记」记心境是两回事)。
  随完整备份与系统级备份一起迁移。**三端在同一天完成、共用同一份数据格式(批注可跨端导出恢复)。
  Android 与鸿蒙已真机走过**(写下那一刻 → 音阁「批注」段时间线 → 点回去接着听 → 删除 → 勾「批注」分区导出再恢复,
  恢复两次条数不翻倍);**两端的落盘字节逐键比对过**(外层 5 键 + 所属单集内层 11 键,同序、同为紧凑 JSON),
  所以"可跨端导出恢复"这句从推定变成实测。**macOS 仍只过了类型检查,一帧没跑起来看过**
- Android 的分类玻璃条补上「右端还有内容」渐隐提示,与鸿蒙同款 —— 内容溢出且还没滚到最右时
  右缘淡出一层雾,滚到最右或本来就装得下时不出现。**Android 已装机看过**(2026-10-07 像素对照:淡出只发生在
  右端约 35 dp 宽的一段里,最右缘与整条底衬同色;装得下时不出现;在那一段上横向拖动照常滚动、不被拦截)
- **鸿蒙的发现页现在能长按拖拽自定义分类顺序**(与 Android 同一功能,此前只有 Android 有):
  分类条右端多一颗「排列」入口 → 排序框,按住行末的把手上下拖即可换位,顺序落盘、重启仍在。
  **已真机走完四条**(2026-10-07):首行下移一行、再拖第二行上移两行 ⇒ "草稿过半才换位"两次都对;
  点「完成」写出 `保存顺序 19 项` 且分类条当场跟着变;冷启动(杀干净再进)读到 `自定义顺序 19 项`、顺序保持;
  点「取消」那一路丢弃草稿、分类条仍是旧序。设备末态已拖回默认顺序。
  **两处图标也当场看过**(鸿蒙 `sys.symbol.*` 名字写错不报错、直接画空白):分类条右端的「排列」入口是两颗滑钮,
  排序框每行末的把手是两条横线,均正常渲染。
  (这一批撞到三条 ArkTS 的静默/命名坑,逐条记在 `docs/TROUBLESHOOTING.md` H139)
- **手动备份里的「设置」分区现在真的能跨端搬运**(Android ↔ 鸿蒙):此前两端各自导出的是**自己本地的存储形式**,
  于是从 Android 换到鸿蒙时**字号、语言、仅 Wi-Fi 下载、更新提醒、分类顺序全部回到默认**,
  而同一份文件里比它们冷门的键都带过去了;反过来从鸿蒙到 Android 时丢的是语言、订阅排列与电台模式。
  现在两端导出的键集逐键相同、恢复侧也都读全。字号这种"一端存倍率、一端存档位下标"的,**两个键同时写**
  —— 倍率是跨端契约键,档位下标留给已发布的旧版本读(否则新端导出的备份装到旧端上照样丢字号)。
  **写出侧已实测**(2026-10-07,Android 真机只勾「设置」导出的那份:顶层只有版本号与设置段,段内 14 键与写侧逐键对上,
  包括"自动"地区的空值表示与"从没排过序"的空数组 —— 两个跨端值域都撞到对侧已有的兼容分支);
  **"拿对方的那份在对方机上恢复"也已双向跑完**(2026-10-07 真机,28 项断言 0 条 ✗ —— 先故意把两端各 ≥2 个设置改成不同值,
  再交叉恢复、逐键核对落盘值:Android 导出 → 鸿蒙读 `preferences/reverb_settings`;鸿蒙导出 → Android 读
  `reverb_settings.xml` **+** `reverb_prefs.xml`。**本端自产自读永远测不出"导出少写了一个键",这就是必须双向的理由**。
  界面侧当场同步生效:鸿蒙转深色,Android 整页转浅色·宣纸 + 字号「特大」+ 快进 30 秒并弹「恢复完成」。
  传输侧不需要人工搬文件:`hdc file send` 落到**选择器浏览的那棵媒体库 Docs** 即可(此前记在待办里的"必须人工搬一次"是错的,
  错在试的三个目标目录没有一个是对的那一个)。手法与三个操作坑见 `docs/TROUBLESHOOTING.md` H149 的第三层补记
- **鸿蒙的「完整备份 / 恢复」现在可以先勾分区再动手**(与 Android 同一交互,此前鸿蒙两个方向都是不勾的全量操作):
  点「完整备份」先弹分区框(默认全勾、可逐行取消),勾完确认才让你选保存位置;
  点「恢复备份」先选文件,框里**只列那份文件里真的有的分区**(全量备份没有的项不会出现在清单里白勾);
  一个都不勾时「备份 / 恢复」那颗不可点。分区名与 Android 逐字一致(简中 / 繁中 / 英 / 法 / 西 五套都比对过)。
  另外**取消文件选择不再提示「操作未完成」** —— 那是用户自己的动作,不是失败。
  **已装机把六条判据全部走完**(2026-10-06):8 行连点两轮、勾选状态当场跟着变;一个都不勾时确认那颗实测透明度 1.0→0.38,
  且点了既不出保存面板也不写日志;只勾两项导出时日志里的分区数与勾选数一致;
  拿一份只含两个分区的旧备份,框里只列出那两行(「批注」不出现);**按返回键取消与按 ✕ 取消两条路各自都静默**;
  法/西两语长标签下 8 行不裁切。判据逐条见 `docs/TROUBLESHOOTING.md` H141
- **日志反馈两端各补一条,现在三端都是四行**:Android 多出「导出日志」(把运行日志存成 `reverb-log.txt`,
  此前只能分享、自己手上拿不到一份),鸿蒙多出「发送日志到开发者邮箱」(此前开发者邮箱在鸿蒙端任何界面都读不到,
  想反馈偶发问题没有联系出口)。鸿蒙的「分享日志」同时**从内联文本改成文件附件** —— 几十 KB 的日志按文本分享
  会被多数接收方截断,文件名与扩展名也一起丢。两端分区名与副标题五语逐字比对一致。
  ⚠️ **鸿蒙那封邮件的收件人不会自动填**(系统的分享面板没有收件人参数),所以那行副标题直接写出了地址,需要自己填进邮件应用。
  **鸿蒙侧已装机走过**(2026-10-06):分享面板里交出去的是一张**文件卡片**("Reverb log, 2.08 KB")而不是内联文本块,
  标题与描述与文案一致;开发者邮箱那一行在设置页读得到、点下去进的是系统邮件应用;按 ✕ 取消静默无提示。
  **Android 的「导出日志」也已真机验过**(2026-10-07):满日志时存成文件的那一份与分享出去的那一份**逐字节相同**
  (实测 696,817 B / 8,538 行,从最早一条到最新一条整份落盘、没有截断);清空日志后再导出,文件里就是 `(暂无日志)`
  那一行(14 B),与分享侧那份同字节 —— 两侧走的是同一份内容,空态没有各写一套。
  **两端各造一次失败也跑过了**(2026-10-07,Android)—— 但跑出来的不是"文案对不对",见下面「修复」里那一条。
  邮件落进收件应用之后的那半截在本机不可验(没登录任何账号,原路退出)。判据见 `docs/TROUBLESHOOTING.md` H142
- **底部中间多出一格「追更」**(Android 与鸿蒙,2026-10-08):订阅频道的单集原先藏在音阁六个分段里、
  要靠横滑才够得着,现在它是顶层第三格 —— 每天打开 App 要看的第一眼不该需要横滑。
  标题栏右端那颗**本列的播放模式按钮**跟着搬过去了,**已设的模式不丢**(存盘用的列身份串值一个字母没改)。
  名字定成「追更」而不是「订阅」:那一格里放的是**单集**不是频道列表,而频道列表本来就在音阁第一格;
  也不叫「最新」—— 放到 tab 上它还担不起这个形容词(五语:追更 / 追更 / Updates / Nouveautés / Novedades)。
  **2026-10-09 双端真机复验过**:三格命中带按槽数均分两侧都量过、这一格能起播也能长按入队。
- **追更从"只看新的"改成"整栏都能翻"**(Android 与鸿蒙,2026-10-10):这一格此前每源只留最新 12 集、
  整栏封顶 100 条,所以订阅多了以后旧节目在这里根本找不到。现在它列的是**全部订阅频道的全部单集**,
  按发布时间倒序,一直往下翻就是翻你订阅过的每一集。
  **取消截断并没有多花钱**:RSS 一直是整份下载、整份解析的(旧的截断只限制"解析完留下多少"),
  新增的成本在别处,所以三处各自处理了 ——
  ① 排序里"每比较一次就重解析一次时间字符串"改成**每集解析一次 + 比较器只查表**(七千集会退化成十万次解析);
  ② 本地缓存只留最近 **300 条**(冷启动在主线程读的就是这一份,而每条连简介原文一起存,
  真机量到单条中位 0.8–3.6 KB ⇒ 全量落盘是**十几到几十 MB** 的 JSON;300 条实测 0.33–0.74 MB);
  ③ 发现页首屏那一节**改成只铺最新 20 条**,读的还是同一份数据 —— 否则它下面「导入更多」那一行
  要翻几千行才够得着,而那一节本来就是预览(⚠️ 那一节挂在「有目录」的降级分支里,而当前所有渠道都有目录,
  所以它在今天的包里**不渲染**,这条只作为降级渠道的口径改)。
  队列不会因此变大:播放态落盘一直是「以当前集为中心的一段窗口 + 300 封顶」。
  ✅ **2026-10-10 双端真机读完了装机判据**:同一台 Android 上前后差分 `episodes=24` → `episodes=160`(与两源
  `curl` 数出的 160 集对上),挂到三个订阅后 `episodes=550 persisted=300`;鸿蒙 `得到 390 条 落盘 300 条`,
  与同一 feed 的 390 个 `<item>` 对上。**两端都能一路翻到最早那一集**(2018-12-18 的那一集),
  冷启动也没变慢(300 条缓存与 160 条同量级;鸿蒙读那一份只花 16 ms)。
  逐条命令与读数见 `docs/ROADMAP.md` 门 2 与 `docs/TROUBLESHOOTING.md` H168。
  关于页那一栏的自述与两个空态文案五语一起改口(旧措辞在两端的资源目录复扫为 0 命中)。
  ⚠️ **那句"五语一起"当时漏了 Android 的第三个目录**:商店渠道用 `app/src/store/res` 覆盖了同名键,
  改主 flavor 不会带着它走 ⇒ 这一处漂移在解包验收里被抓出来并补掉,见下面「修复」那一条与 **H169**。**macOS 没跟这一轮**,
  它仍是每源 12 / 全局 100(见 `docs/FEATURES.md`)
- **播放队列在音阁里也有了自己的分段「待播」**(Android 与鸿蒙):此前队列只能从播放页进去,
  现在音阁六段之一是它(段条右端一颗「清空」)。分段与独立队列页用的是**同一个组件**,不是两份列表,
  所以清空只有一颗真在清。队列那页的标题也从「播放队列」改成「待播」,与分段同名。
  这一格**刻意不挂播放模式按钮**:队列就是播放器自己那份 `userQueue`,模式在播放器那一层已经生效,
  挂上去只会多一个"能设错地方"的入口。**2026-10-09 双端真机复验过**:音阁六段逐段点过、段右端那颗动作各只有一颗真的在清


### 修复

- **Android 商店渠道的关于页此前少了一栏**(五语都少):1.0.4 把「追更」提升成底部第三格、音阁变成六栏,
  而商店渠道的关于页**是自分发那份的覆盖副本**(`app/src/store/res` 里同名键另写一份),所以改了主目录的五语
  **不会带着它走** —— 那个渠道的装机者读到的仍是"音阁五个分段"、也没有播放模式那一句。
  现在五语各自补齐「追更」栏、「音阁六栏含待播」与「播放模式(顺序 / 单曲循环 / 随机)」
  (渠道有意保留的差异不动:商店渠道不提离线识别)。⇒ 详见 `docs/TROUBLESHOOTING.md` **H169**。
  ⚠️ **这一处只到代码与解包 grep**(新串 1 / 旧串 0 逐条对过),**没有装机通读** —— 两渠道同包名,
  装商店变体会覆盖开发机上那份带真实数据的自分发 debug 包(硬规矩 12)。
- **「导出」这件事写不进去的时候会出声了**(Android 与 macOS;鸿蒙这一格本来就是对的):
  - **Android 的「导出订阅(OPML)」此前成功失败都不出一句声** —— 这一行压根没有异常捕获,所以 H142
    那轮"失败必须出声"的清单里没有它。现在它与「完整备份」一致:弹「备份完成」或「备份失败」。
  - 同一次改还修掉一条**假成功**:原先三条导出(备份 / OPML / 日志)都用 `runCatching { openOutputStream(uri)?.use{…} }.isSuccess`
    判成败,而那个 API 打不开时**返回 null 而不是抛异常** ⇒ 判据照样为真 ⇒ **弹「备份完成」而文件里什么都没有**。
    现在 null 算失败,如实弹「备份失败 / 保存失败」。
  - **macOS 设置页五处写盘**(导出备份 / 导出 OPML / 导出日志 / 邮件附件 / 分享前的临时文件)原先是
    `try?` 吞掉错误:磁盘满、选了只读位置、沙箱拒绝时点了什么也不会发生。现在分别弹
    「备份失败」「保存失败」「日志发送失败」,措辞与两端同名提示**逐字一致**;并且**附件写不出去就不起草那封邮件**
    (否则发走的是一封挂着不存在或上一次内容的附件)。本页原有的「无法恢复备份」弹窗此前四套语言**一条都没译**,
    英文系统上那句仍显示简体,现已补上(四套 `.strings` 各 +6 键)。
  - **macOS 的「保存海报 / 保存剪藏」是这一族最后一处静默**:`saveWithPanel` 原先返回 `Void`,三条失败臂
    (渲染 / PNG 编码 / 写盘)不仅不提示,调用方**压根拿不到成败**;而「分享」那颗按钮在渲染失败时直接不出现
    —— 于是一个错误被降级成了"这颗按钮今天没了"。现在它返回**已保存 / 取消 / 失败**三态,只有失败弹
    「分享图片生成失败」(与两端同一句,五语取值逐字一致,四套 `.strings` 各再 +1 键),**按取消仍然静默** —— 用户按取消不是错误。
    后台预渲染那三处只写日志、不弹提示:那一次渲染不是用户发起的动作。
    ⚠️ 如实说明:**macOS 这七处(设置页五处 + 海报 / 剪藏两处)没有任何运行证据**(本机出不了包);Android 那三条当时只到编译 + 解包按串核对。
    **同日 09:1x 更新:Android 侧已补上真机取证** —— 失败分支在 Pixel 3 上真造出来一次(把 SAF 落点在写之前换成同名目录
    ⇒ `openOutputStream` 抛 `EISDIR` ⇒ 如实弹「备份失败」并留下带整段栈的日志);`openOutputStream` **返回 null 那一条臂仍未取证**,
    不写成"两条臂都验过"。
    清点口径为什么从「有 catch 的地方」换成「所有落盘点」、以及这条坑的可复用形状,见 `docs/TROUBLESHOOTING.md` H157
- **Android 导出的订阅文件不再带双重后缀**(2026-10-07,补真机取证时量出来的):这一行落盘的是
  `reverb-subscriptions.opml.xml` —— `CreateDocument` 的 mime(`application/xml`)会被 MediaProvider 按注册扩展名
  **追加到文件名上**,而鸿蒙同一格落的是干净的 `reverb-subscriptions.opml`。这一行的副标题写的正是「可导入其他播客 App」,
  双后缀是那些 App 的文件过滤器最容易漏掉的形态。mime 已改 `text/x-opml`;三条导出各验一份落盘产物
  (`.opml` 364 B / `reverb-backup.json` 68,006 B / `reverb-log.txt` 85,288 B,后两行本来就不受影响)。
  ⚠️→✅ **这条当时晚于 08:20 那两份 Android 包**;2026-10-08 22:10 那次重打已带上
  (判据是"包晚于最后一次源码改动"那条时间线,见 `docs/ROADMAP.md` 门 5 —— 这行改的是 mime 不是字面量,没有对应的串可搜)。见 H158
- **Android 的「分享日志」与「发送日志到开发者邮箱」在失败时不再静默**(鸿蒙侧同时把三条提示的文案改到各自语境里):
  这两行原先只把异常写进日志文件,于是写盘失败时**面板不弹、界面一个字都不变** —— 用户看到的就是"点了没反应",
  而帮用户排查偶发问题的那两个入口自己出问题时不告警。现在两处都会弹一句「日志发送失败」(与导出、备份用同一个提示框);
  鸿蒙那三条原先都挂在「操作未完成」上,现改为 分享 / 邮件 →「日志发送失败」、导出 →「保存失败」,
  两端这两个新键 × 五语种逐字一致。**鸿蒙那一格在真机上造不出失败**(沙箱 `cache/` 的 chmod、文件推送、
  媒体区建目录三条杠杆实测全被拒),它只到编译级 + 与 Android 同键同值。手法与判据见 `docs/TROUBLESHOOTING.md` H155
- **法语「保存失败」在两端渲染出不同的字**(Android 与鸿蒙,由解包 grep 抓出来):Android 那条既有串用的是直撇号
  (`l\'enregistrement`),而上一轮给鸿蒙新加的同一键用了弯撇号 —— 读源码那轮没看出来,**是解包时才看得见的那种漂移**。
  改的是新加的那一份(鸿蒙 → 直撇号,同时与两端 fr 里的多数写法一致)⇒ 两个新键 × 五语种现在按**渲染值**逐字节全等。
  随本轮重出:Android 两渠道 07:29、鸿蒙 07:36(第六次),十组串在各端包里各 1 次已按串复验过。
  同一个口径接着扫完两端**全部 1220 组共享键**(Android 侧先还原转义再比),又找出 6 组"同一句话只差直/弯撇号"
  (英语一条、法语五条,四条都在逐字稿那一段里),已一并对齐 —— 全在鸿蒙侧改,所以 Android 那两个包继续有效;
  鸿蒙随之 07:43 第七次重打,六条各按**新旧两种形态**搜过(新 1 次、旧 **0** 次)。分层结果与那 183 条"各端措辞本就不同"
  的处置记在 `docs/TROUBLESHOOTING.md` H156 的补记
  ⚠️ 顺带记一条取证坑:本机 `aapt2` **不在 PATH**,`aapt2 dump permissions … 2>/dev/null | grep -c` 时命令根本没跑,
  `grep -c` 对空 stdin 报 0,于是两个渠道都被读成「没有录音权限」而自分发那份实际有 —— 已按绝对路径重跑并数过权限行数,
  这条坑写进 AGENTS.md 硬规矩 1,现象与排查顺序见 `docs/TROUBLESHOOTING.md` H156
- **排进播放队列的节目、以及正在播的那一集,退出应用后不再消失**(Android 与鸿蒙,来自用户反馈):此前这两样
  只活在内存里,进程一结束就没了 —— 于是重启后迷你播放条整条不出现(它的显示条件是"有正在播的一集"),
  只能回历史里凭标题把那一集再点一次;而系列节目名称相近,从一堆同名前缀里挑很容易点错。
  现在重启会**原地回到上次的现场**:正在播的那一集还在、待播队列还在、上一集/下一集与"播完接下一集"
  照旧走原来那一列,而且**已经装载好**(暂停态,按下就出声,不用等缓冲)。
  上下文只存以当前集为中心的 ±40 集(超出窗口时上/下一集在边界置灰,回列表再点一次即拿回全量)。
  **这份状态不进任何备份**(手动备份与系统级备份都不含):它是一次性排程,换机后多半已过期,
  而里面每一集都能从历史或订阅找回,没有东西会永久丢失。
  **验收状态**:Android 2026-10-05 真机九条全过;鸿蒙 2026-10-06 同构落地并真机验过其中四条
  (队列与正在播的那一集跨启动还在、进度没被抹成 0、预载不出声、冷启后「下一集」直接可点),
  电台与引导音频两条分支鸿蒙未验(设备构造不出夹具),逐条状态见 `docs/ROADMAP.md` 三-A 与 H129 的鸿蒙补记
- 鸿蒙后台自动续集时长时任务的短暂释放:换集那 0.8~1.2 秒里应用会先放开保活再重申,
  系统有空把这些日志回收正在后台播放的进程(现改为"换集期间视为仍在播";用户暂停仍会立刻释放)
- 鸿蒙「跟随系统」的深色模式当场生效(**应用市场审核提出,1.0.3 那轮不阻塞上架,本版修掉**):
  此前设备的深浅色只在启动时读过一次,
  系统里切深色/浅色要让余音跟着变必须退出重进。现在应用在前台或后台都会跟着系统翻,
  状态栏与导航条的图标色一并跟着翻;选「浅色(宣纸)/ 深色(水墨)/ 纯白」三档照旧不受系统影响
- **批注不再会挂到下一集上(三端)**:按下「写批注」时,弹窗顶上显示的时间是冻结的,
  但**要写进哪一集**是保存那一刻才重新取的 —— 于是编辑器开着的时候这一集恰好播完接了下一集,
  那句话就会被安到下一集的头上,而时间戳看着还是上一集的。现在按下那一下把"那一秒"和"那一集"一起冻住。
  **这条窄窗口要凑出来得让本集在写字期间正好播完,三端都没实跑验过**(判据见 `docs/TROUBLESHOOTING.md` H133)
- **导出再恢复的批注不再可能翻倍**(Android):恢复是按条目标识去重合并的,
  而缺标识的旧条目每次恢复都会现取一个随机标识 ⇒ 同一份备份恢复两次就变成两份。
  改成与鸿蒙同款的确定性标识,重复恢复收敛到同一份。**没有真的做两次恢复去验**
- **开了睡眠定时之后不再每秒重画一遍界面**(鸿蒙):那颗倒计时chip 每秒都要写一次"还剩几分几秒",
  而这个字段挂在被整页观察的对象上,于是播放中挂着的每个界面每秒重建一次(H64 同一族的漏网字段)。
  现在读数由那一小块文本自己按秒取,定时器没开时那张表压根不存在。**2026-10-07 真机量过**:定时开着
  时每秒只有那一小块文本重建 1 次,播放页与迷你条 0 次(H132)
- **应用日志与隐私政策对齐**:政策说「日志不记录搜索词、完整 URL」,实测 Android 会把搜索原文写进日志、
  macOS 的 URL 脱敏只写在调用点而没守在写盘那一道。现在三端一律**只记词数**,
  地址脱敏收敛到写日志的唯一出口(只留 `协议://主机`),并补了 10 例单测。
  **导出的日志文件已实跑取过**(Android,2026-10-07):满日志时 SAF 保存那份 696,817 B / 8,538 行与
  「分享日志」那份 `cmp` 逐字节相同、整份无截断;清空后再导出是 14 B 的 `(暂无日志)`,与同一时刻分享侧那份 md5 全等
- **隐私政策页的两处失真已按端改正**(与上一条同一片地):①权限表里列着「开机广播」,
  而这一项早已被显式移除 —— 现在删掉该行,并在"本应用不申请…"那句里点名说明不申请它以及原因;
  ②政策把 macOS 的逐字稿写成「内置开源离线识别组件、识别模型随安装包提供」,实际桌面端用的是
  **系统自带的语音识别框架**,语言模型**不在安装包内、由系统按需下载** —— 现在按端拆开写清,
  第三节网络地址表补上这一行(注明该次下载由系统发起,本应用不指定地址、不附加你的音频或身份)。
  顺带改正一句比代码乐观的旧话:「发布方提供官方逐字稿时本应用会直接请求该文件」对 macOS 并不成立
  (桌面端当前只在本机生成)。**两份文本(仓库内政策与官网 privacy.html)已同步改完,
  并随 2026-10-06 那次站点部署上线** —— 2026-10-08 用三方 SHA-256 复核过
  (仓库 = 服务器 = 线上,同为 `379e606026e8742d…` / 17,277 B),
  这三处口径在 privacy.html 里逐条 grep 得到(开机广播 / 系统自带+按需下载 / 预载且没有开关)
- **macOS 的逐字稿缓存补上版本号,词级时间轴在入库那一步就收敛**(桌面端此前是两端规矩的漏网端):
  那份缓存既不写也不校验 version ⇒ 将来改了组行或时刻算法,你机器上已经转好的稿会**一直按旧口径显示**、
  而界面上无从分辨(等于修复不生效,也没有清缓存的入口自救);而词级时刻原样落盘,队尾混进一个异常小的值
  就会让跟读高亮**钉死在那一句再也不动**。现在缓存带 `version`(旧文件一律判为旧口径、作废重转),
  句与词的起点在**数据出口**一次性保证「≥0 且单调不减」—— 与 Android / 鸿蒙同一口径、同一个版本号。
  **这条只到类型检查与逻辑单测(10 条断言 + 变异对照),macOS 一帧没跑过**(H134)
- **macOS 刷新订阅时不再在主线程反复整份序列化频道缓存**:那份 RSS 缓存(~1–2 MB)原先每来一个源就
  完整编码一遍、同步写盘一次,而这些都跑在界面线程上;十几个订阅的一轮刷新就是十几遍。
  现在走仓库里现成的那条去抖 + 后台写盘通道(与历史/收件箱同一套,退出前统一落盘),
  一轮只落最后一份。**没有做前后耗时对照** —— 这条只能说机制挪走了,不能说"快了 X 毫秒"(H135)
- **macOS 出包时的解包验收从"打印给人看"改成"拦住出包"**(工程要点):原先那段验收把判据词命中数、
  四套 `.strings` 的 lint、版本号、架构**全部打印**出来却一条都不判成败 —— 判据词全 0、`.strings` 语法坏、
  版本号缺键,脚本照样打完、照样出 dmg、照样退出 0;而 dmg 文件名里的 `universal` 是写死的,
  与顶部可改的架构列表各说一套(1.0.2 那个"名字叫 universal、实际单架构"的包就是这么来的)。
  现在验收抽成独立脚本 `macos/verify-bundle.sh`:每条判据累计失败、**最后非 0 退出**(不过就直接不出包),
  架构与语言都改成**集合相等**(少一个拦、多一个也拦),签名改用 `codesign --verify` 而非只读描述的 `-dvv`,
  文件名的架构标记改由架构列表推导。**配套一份自检** `macos/tools/selftest-verify.sh`
  (手搭假 bundle 跑正向,再把八类失败形状逐个弄坏),它只依赖命令行工具链,所以**在这台出不了包的机器上就能跑** ——
  本机 `pass=9 fail=0`,另拿归档的 1.0.2 真包做过对照(报 12 条不通过、版本号与四套 `.strings` 全过)。
  **写这些变异的时候先抓出四条我自己写错的断言**(可执行文件名按 `.app` 目录名猜、语言判据覆盖不到"少拷一门"、
  `plutil` 取不到键时把报错打到 stdout 因而被当成版本号)—— 这正是自检存在的理由,逐条见 H136。
  **没跑过的那一半**:本机没有 xcbuild,"`package.sh` 全程 + 一个真 universal 包过断言"要等构建机上第一次跑
- **鸿蒙逐字稿页在播放时不再反复整表回溯**(工程要点,界面一字不变):这一页在"可见且在播"时每 80ms
  刷新一次跟读高亮,而原先**每一行**都要把整张句子表从后往前扫一遍才知道"是不是当前句"(一集长稿 1345 句),
  词级高亮又把整句回溯两遍。现在换成只看"本句起点已过、下一句还没到"的等价格式,一次比较就够。
  换写法的过程里发现一条本端语言的硬限制:**ArkUI 的 `@Builder` 里不能声明局部变量**(实测编译器直接拒绝),
  所以 Android 那种"顶层算一次再往下传"的形状在鸿蒙没有对应写法 —— 只能换成无状态判据,
  也因此不需要任何缓存和它的失效。等价性用主机端 fuzz 逐行比对过
  (1,000,000 组 (稿子, 时刻) 组合、17,603,485 次判定,与旧写法 0 处不一致);
  **2026-10-07 真机量过**(一份 1400 句的合成稿当素材):这一页的重建次数就是那个 80ms 心跳本身的 12 次/秒,
  而"当前行"判定每秒只跑 1 次(手动滚动时 3~6 次),全程无掉帧 —— 也就是代价现在随**可见行数**走而不是随整集句数走(H137)
- **批注列表不再照盘上那份文件的顺序显示**(三端):`notes.json` 是三端共用的一份格式,而它能有四个写入方
  —— 三端各自写一条、应用内"从备份恢复"、系统级备份还原(它是把整份文件直接覆盖回来)、手工编辑。
  原先只有当场写批注那一条路会整理它,于是从另一端导过来、或系统还原回来的那些,
  **顺序取决于那份文件里恰好是什么次序**,而一个负的"那一秒"会一路显示出去。
  现在三端在**读盘与恢复两处**各过一次同口径的归一:按书写时刻倒序、负值归 0
  (同一毫秒写下的两条不会被排乱 —— 三端用的都是稳定排序,Swift 与 JS 那两条本机各跑了一份同刻样本实测)。
  **刻意没有在读盘时按"该集时长"去夹那个值**:读盘时手上只有 RSS 自报的近似时长,
  常常比真实音频短,拿它改写你早就写下的那一秒,比留着那个越界值更糟;越界的那一秒到播放时由播放器按真实长度处理。
  **2026-10-07 在 Android 真机跑通**:六条手写的 `notes.json`(同刻两条、负 `positionMs`、缺字段、空链接)
  写进 debug 沙箱后冷启动 ⇒ 批注段按书写时刻倒序、那一行显示 0:00、无效条目不出现,四条判据一次全中。
  **同日鸿蒙真机复现同一张表**(四行逐字同序、日志同样是"六进四出");**macOS 未跑**;
  系统级备份还原本身仍未验(H138)
- **从 Android 换到鸿蒙,首启看到的界面不再是"另一套"**(鸿蒙侧的默认值与判据漂移,共五项):这些都不是"鸿蒙少功能",
  而是两端都实现了、默认值和判据却不一样,于是同一个人换端之后看到的是另一个主题、另一档字号,
  以及**方向相反的下载行为** —— 这类漂移不会出现在功能矩阵里,只能逐项对读默认值才看得见。
  ① 主题默认从「跟随系统」改为与 Android 相同的**「深色(水墨)」**(那是品牌决定,鸿蒙侧那个默认值没有任何依据);
  ② 字号「小」档 0.9 → **0.85**,与 Android 取同一个倍率(倍率是无量纲的,不参与"外壳按屏幕比例换算"那一套,
  所以两端必须同数;改前设置页两边都显示「小」,指的却不是同一个大小);
  ③ 「仅 Wi-Fi 下载」在鸿蒙**默认是关的**(等于默认允许走蜂窝),与 Android 相反,现已对齐为默认开;
  ④ 这条的判据在鸿蒙上翻了两次,**最终落在"只有链路是蜂窝才拦"**(2026-10-09 装机改定):
  第一次换成"是不是**计费**网络"想与 Android 同口径,而实测本端连着 Wi-Fi 也不上报那个信号,
  于是正常下载被拦 —— 详见上面「仅在 Wi-Fi 下载」那一条与 H166。
  **两端因此在这一寸不等价**:计费的 Wi-Fi 热点 Android 拦、鸿蒙放行,不要"修一致";
  ⑤ 改默认倍速**当场作用到正在播的这一集**,不再要等下一集才见效。
  **✅ 2026-10-09 真机验过放行侧**(连着 Wi-Fi 点下载照常下完并落盘);**拦截侧本机造不出**(该机无 SIM),
  「手机热点限量」那一档在鸿蒙已按新判据**改成放行**(设计上的取舍,已写进代码注释与 FEATURES)
- **恢复备份之后,订阅更新提醒会按恢复出来的开关真正排上或取消**(鸿蒙):此前恢复完只是把界面上那个开关的显示值改了,
  后台那个周期检查任务**压根没动** —— 备份里开着提醒而本机没开时,界面承诺了一件不会发生的事;
  反过来备份里关着、本机开着,则恢复了还在偷偷检查并发通知。现在与 Android 同一判据:
  仅在真恢复了「设置」分区时,按新值 schedule / cancel。
  **✅ 2026-10-07 真机走完,而这一走走出两条只在真机上才看得见的 bug(下面两条)。**
  取证:恢复一份"提醒=开"的备份 → `[Update] 已注册订阅更新检查(6 小时)`、落盘值变 true;
  恢复一份"提醒=关"的 → `[Update] 已取消订阅更新检查`、落盘值回 false。**全程没有 401。**
- **鸿蒙「关掉订阅更新提醒」此前根本没关掉任何东西**:接上一条去验的时候才发现 `cancel()` 一直是失败的 ——
  HarmonyOS 的 `workScheduler.stopWork` 在本机 SDK(6.0.2(22))上**五种参数形状全部报
  `401 The workinfo condition cannot be empty`**(原生层每次都是 `Set none conditions, so fail to init WorkInfo`),
  而失败只写进行内日志,界面上那颗开关照旧显示"已关"。后果是用户可见的:他明确关掉了提醒,
  那个 6 小时一次的联网检查与通知照旧在册。现在改用唯一实测有效的 `stopAndClearWorks()`
  (判据是只读探针数在册任务:调用前 1 个、调用后 0 个),同时把重复注册的系统错误(9700005「已在册」)
  按成功处理 —— 原先它打一行「注册失败」,让看日志的人以为功能坏了。
  ⚠️ **走这条接口有一个前提:全应用只注册这一个周期任务**。它清的是本应用**全部**延迟任务,
  将来谁加第二个 work 就会连带把它清掉;前提已写在 `schedule()` 上方(破坏它的人在那里加任务,不会读 `cancel()`)。
  **Android 那一侧的 `cancelUniqueWork` 本轮没复验** —— 不同接口、不受这条 401 影响,
  但"关掉之后任务是否真的不在了"在 Android 上同样只有实跑才知道。见 H152
- **恢复一份备份会弹出系统的通知授权框,还会把你刚导进来的那个值改回去**(鸿蒙):ArkUI 的 `Toggle.onChange`
  不区分"手指拨动"与"父组件重渲时 `isOn` 变了",两种都回调。于是恢复写入设置 → 设置页重渲 → 那颗开关收到一次
  `onChange(true)` → 走进**和用户手点完全同一条**路径(去索取通知授权、弹系统框;这台机器上被拒之后它把开关写回"关"
  → 又一次回调 → 把刚排上的任务取消掉)。实测两个回调之间只差 8 毫秒,用户在界面上看不出任何原因。
  现在 `onChange` 里先拿回调值和存储值比一次,相等就判定为程序化翻转、直接返回(不加状态位 —— 标志位要管复位,
  漏一次会把之后所有真实操作吞掉,比原 bug 更难查)。Android 侧 Compose 的 `Switch` 赋值本来就不回调,
  **所以这是补齐行为,不是分叉**。**真机双向验过**:恢复那一路整段日志里授权接口 0 次调用、导入的值保持住;
  手指拨同一颗开关仍照常走到授权请求,而且被拒之后不再连带取消任务。见 H153
  ✅ **这两条晚于上一次出的 1.0.4 包,所以鸿蒙已按新码重打**(2026-10-07 05:03,`harmony/dist/reverb.app` 1,090,628 B,
  md5 与上一份不同)。**注:06:32 又因 H154 第四次重出,所以本段的字节数是 05:03 那一份的** —— 当前在 `dist/` 里的那份见下面 H154 那一行。解包验收:包版本 1000004 / 1.0.4、`app.debug=false`;权限**恰好三条**
  (`INTERNET` / `GET_NETWORK_INFO` / `KEEP_BACKGROUND_RUNNING`,集合相等,不多不少);`debugKey` 0 次;
  目录接口 URL 非 0(`modules.abc` 里 `itunes.apple.com` 4 / `fyyd` 4 / `gpodder` 3 次,按 `grep -oa` 逐次计);
  **新码在场**的判据是 abc 里 `stopAndClearWorks` 1 次、`already added` 1 次,而失效的那条 `stopWork` **0 次**;
  `libs/` 仍只有 `libreverb_pcm.so` + `libc++_shared.so`(无任何识别模型),`backup_config.json` 的 includes 仍 9 项含 `notes.json`。
  **Android 两渠道这轮没有源码改动,`android/dist` 那两份仍是有效的 1.0.4 包**
- **图标按钮在读屏下终于有名字了**(Android + 鸿蒙):此前鸿蒙全端只有 **2 处**无障碍标签,
  也就是说播放页那颗主播放键、快退/快进、上一集/下一集、队列、更多、收藏,列表行末尾的收藏/入队/下载,
  队列页的上移/下移/移出,音阁的排列切换与页头两颗,发现页的分类排序与电台按钮,足迹页的保存/分享,
  频道页的分享,以及七个二级页的返回钮 —— 开读屏点上去**什么都不念**(文字按钮从来没漏过,漏的全是图标)。
  现在鸿蒙 **30 处**、与 Android 同一批文案(15 条新标语 × 简/繁/英/法/西五语与 Android 逐字比对全等)。
  反向也补:Android 的迷你条播放键原先是 `contentDescription = null`,音阁页头的设置图标原先写死中文字面量
  `"设置"`(切到英/法/西界面仍然念中文)。
  ⚠️ **读屏一次都没听过**:鸿蒙的 `SymbolGlyph` 在 `uitest dumpLayout` 里 `description` 恒空,
  本端没有任何自动化证据能证明标签被取到,所以这条只到编译;三条实听判据见 `docs/TROUBLESHOOTING.md` H143。
  **macOS 没动** —— 它 41 处图标、0 处标注,是同一族更大的缺口,但本机跑不了它的构建也起不了它的应用,
  改了无法验,所以如实登记在 `docs/FEATURES.md`「已知 / 未做」而不是盲补
- **逐字稿两处显示缺陷 + 一批发布方稿件"取不到"**(Android + 鸿蒙,见 H150):查 ROADMAP 上那条
  "同一份稿两端行数差 9%" 时顺出来的。① **Android**:一行短句被并回上一行时,只给整行文本补了空格、
  没给词级时间轴补,而逐词卡拉OK是**逐条词拼接**出整行的 ⇒ 屏幕上读出 `…andhe's` 这种粘连;
  ② **鸿蒙**:两边都没有词级时间时会**凭空造两条伪词**,于是同一份整句稿鸿蒙按两句跳、Android 整句一亮,
  高亮粒度对不上;③ **取稿器五条**:Android 不认「数组当根」的稿、不认 `word`/`start`/`endMs` 这三把常见键名
  (⇒ 这两类发布方的稿此前直接解析失败、退回本机识别)、秒→毫秒用截断、把 `5 --> 9` 当合法时间;
  鸿蒙会把 VTT 的 `NOTE` 注释行**解成一条凭空出现的字幕**、`SPEAKER 01:`(下划线可选)漏剥、`&nbsp;` 原样上屏。
  **两端真码差分 196 份输出逐字节相同**(负控制 8 条各自被抓到),**双端真机跑同一份三形状夹具 feed:
  149 / 149 / 3 句,三份落盘缓存逐字节相同**;鸿蒙那条从未真机跑过的逐词高亮分支这次第一次跑通。
  行数那个 9% 本身**结案为"量的阶段不同"**(1480 是并句之前、1345 是之后),分句算法一个字没动。
  ⚠️ **`CACHE_VERSION` 没有 +1**:改动只影响排版与 ≤1 ms 的取整,而 +1 会让所有默认渠道用户把已转好的
  稿整集重转;已缓存的那份粘连可以在 设置 → 清除缓存 里清掉。理由与判据写在 H150。
  ⚠️ ~~**本条晚于 1.0.4 那批包**:dist 里已有的 Android 两渠道与鸿蒙 1.0.4 包**不含这一条**,上传前要重出。~~
  **已于 2026-10-07 04:01 / 04:05 / 05:03 按新码重出**(Android 两渠道 + 鸿蒙),判据是产物里的串:
  `&nbsp;` 在 Android dex 与鸿蒙 `modules.abc` 各 1 次。
- **音阁「标记已播完」当场不动 + 发现页「继续收听」进度条整场不动**(鸿蒙,见 H154):两处同一个形状 ——
  列表的 `ForEach` 键值只写了 `episode.id`,而 ArkUI V1 是**按键值**决定要不要重跑 itemGenerator 的,
  于是**从被迭代的那个数组里取的字段**(`h.played`、`h.positionMs`)一律停在创建那一刻:长按菜单点
  「标记已播完」,盘上写了、那一行却不对,切走切回也不动,**只有杀进程重开才对**;「继续收听」那张卡的
  进度条实测一整场不动(把那一集从 3.57% 拖到 79.6%,再切去别的页签切回来,绿条仍是 12 px)。
  **同一行里的 `isPlaying` 却是好的**(封面上那个 ▶ 立刻变 ⏸)—— 它读的是另一个 `@Observed` 对象,
  不经过 ForEach 的键值判断;这个"半刷新"最容易误判成"个别字段坏了"而去给那个字段单打补丁。
  修法是把会变的展示量放进键值:历史放 `played`,卡片放**按 1% 取整**的进度(进度每 5 秒一跳,
  不取整就变成每跳重建一次卡片)。全端 12 个 ForEach 逐个数过,**只有这两处中枪** —— 其余五个单集列表的
  `played` 读的是另一个 store,天然走通。Android 同形状**不成立**(Compose 的 key 只管身份与状态恢复,
  内容 lambda 会带着新元素重跑),所以是"两端写法不同、表现从此一致"。
  **✅ 本条也已按新码重出**(2026-10-07 06:32,鸿蒙第四次出包):`harmony/dist/reverb.app` 1,090,751 B,
  内含 `entry-default.hap` 2,433,552 B / `ets/modules.abc` 806,320 B。这一条**用串证不了**(两处改的都是表达式,
  没引入任何新字符串常量 —— 新旧 abc 的字符串集合**逐条相等**),所以判据换成**符号包差分**:`app-symbol.zip` 里
  `entry-sourceMaps.map` 有 74 个编译单元,**映射段数发生变化的恰好只有 `DiscoverPage.ets`(12,186 → 12,201)
  与 `LibraryPage.ets`(7,421 → 7,452)**,其余 72 个一条不差 ⇒ 这一包的代码增量可归因到 H154,且只有它。
  同时 `resources.index`、`module.json`、`pack.info` 与上一份**逐字节相同**(本条不动资源与配置),
  上一轮的串证仍在:H152 的 `stopAndClearWorks` 1 次 / 失效的 `stopWork` 0 次、H150 的 `&nbsp;` 1 次、
  H127 的 `pendingSeekExplicit` 1 次。完整解包判据见 `docs/ROADMAP.md` 门 5。
- **法语/西语界面里的三处失真**(两端 × 真机通读,2026-10-08):**整数倍速在法/西界面上写着 `1,×`** ——
  倍速数字按设备语言格式化时小数点是逗号(`1.00` → `1,00`),而去尾零那一步只认 `.` 这个字符,于是逗号留下了。
  现在两个分隔符都去(所以 `1×` 与 `1,25` 都对);中文/英文界面本来就没这个问题,已复算确认改前改后逐字节相同。
  同一轮把**法语「印记」的单位**从 `tampons` 统一成 `sceaux`(此前同一语种里两个词并存,只有关于页那一处是旧词)。
  鸿蒙另补一处**读屏读数**:进度条此前被读屏念成 `101300.000000`(那是控件内部以毫秒计的原始值),
  现在念「当前 / 总长」两个格式化时间,与界面上那行文本一致。
  ✅ **状态更新(2026-10-08 同日,两轮)**:这三处已随当天重打的两端三包进 `dist/`(Android 10:04 / 10:05,鸿蒙 10:01),
  解包 grep 确认新串在包里;**随后两台机器各装一次本轮 debug 产物(Android 10:53 / 鸿蒙同日),真机把这三条读完了** ——
  法语与西语界面上 `1×` 不再带逗号尾巴、印记单位在两端分别是 `sceaux` / `sellos`、鸿蒙播放页那一行在真机的
  层级里读出 `01:27` 与 `04:42` 两个格式化时间标签(同一份 dump 里 `Slider` 节点自己仍是原始毫秒 `87688.000000`)。**只剩一条没做**:进度条**被读屏念成什么**,
  两端都只能实听(设备侧两套自动化工具都取不到无障碍字段:Android `uiautomator` 能读 `content-desc` 但 `SeekBar`
  那一格是空串,鸿蒙 `uitest dumpLayout` 整条通道没有无障碍字段,至今没听过)。
- **许可页与数据来源现在跟着界面语言走(两端 × 五语)**:开源许可页与「数据来源」那两条中文说明
  (「whisper.cpp(离线语音识别)」「播客发布方自己的 RSS 地址」「本应用官网的推荐订阅清单(OPML)」等)
  以前是写死在代码里的字面量,所以在法语、西语界面上仍然是中文。现在它们进了各端的五套语言资源,
  法/西/英/繁中用户看到的是当地语言;**页面上那些专有名词(`OkHttp`、`fyyd.de`、`AVPlayer`…)仍原样保留** ——
  判据是「换语种要不要变」。
  **✅ 2026-10-08 双端真机取到串**:鸿蒙在中文、法语、西语三种界面语言下各读一次许可页层级,三条新文案
  全是当地语言、**没有一条漏成键名**(那正是它回落的形状),页面上再无中文说明句;Android 侧许可页在
  法语/西语界面同样读出法/西文。**一处取证边界要写清**:Android 那两条「数据来源」说明在本端任何渠道
  **都上不了屏**(渲染它们的那个条件分支在两个渠道里都是假),所以那两条的法/西文**只能由鸿蒙给出设备证据**,
  Android 侧的证据只到资源层(五套各一份、按渲染值与鸿蒙逐字相同)。
- **大陆商店渠道仍然一句不提离线识别,而且这次是两层都不提**:代码那一支本来就靠编译期常量被删,
  但**资源不参与那个删除**,所以商店渠道另有一套同名文案覆盖成空。解包核对(命令写死,数字才可比):
  `LC_ALL=C grep -oa whisper` 分别数资源表与字节码里的**出现次数**,自分发渠道是 **12 / 1**,
  商店渠道是 **0 / 0**;`whisper.cpp` 在商店侧两个维度都是 0。两个渠道只差这一处覆盖,
  所以这一对数字同时证明了「覆盖生效」和「文案确实进了自分发的包」。
  **✅ 2026-10-08 真机也对上了这一层**:商店渠道那份装到机器上、切法语与西语各读一次开源许可页,
  依赖列表是 **6 行**(Compose/Media3 / OkHttp / Coil / Coroutines / WorkManager,各带一条 Apache 许可),
  **没有 whisper.cpp 那两行、也没有因删条目留下的空行**;同一时刻自分发渠道同样两种语言下是 8 行、
  那两行各带一条 MIT 许可。覆盖写满 **5/5 个语种**(逐语种文件核对,不是只有中英两套)。
- **倍速数字的小数分隔符两端一致**:此前法语/西语界面上,Android 写 `1,25×` 而鸿蒙写 `1.25×`
  (鸿蒙那侧是裸拼接,永远用点)。现在鸿蒙也按界面语言格式化,`0,8×` / `1,25×` 与 Android 同形;
  中文与英文界面本来就用点,不变。**方向是鸿蒙对齐 Android,而不是反过来** —— 非整数倍速在法语里本来就该带逗号。
  **✅ 2026-10-08 鸿蒙真机读过三处**(设置页那颗默认倍速、倍速选择列表、播放页的倍速 chip 与弹层):
  法语与西语界面均为 `0,8× / 1,25× / 1,5× / 1,75× / 2×`(**整数那格是 `1×`,没有逗号尾巴**),
  切回中文界面立刻回到 `0.8× / 1.25×` —— 这同时证明"格式化实例按语言缓存、换语言会失效"那条是真的;
  Android 侧同一轮法语倍速列表里读出 `1,25×`、整数那格 `1×` —— **两端现在同形**。
- **「仅在 Wi-Fi 下载」的判据在鸿蒙上翻了两次,最后落在「只有蜂窝才拦」;两端这一寸从此不等价**
  (用户反馈:鸿蒙上点下载提示"当前不是 Wi-Fi",而设备明明连着 Wi-Fi):
  - **第一次改口**(10-06)把判据从"bearer 是不是 Wi-Fi"换成"这条链路要不要花钱",理由是与 Android 的
    `isActiveNetworkMetered` 同口径 —— 限量热点(计费的 Wi-Fi)该拦、以太网与免流通道不该拦。
    **方向没错,但这台设备根本不报这个信号**:实测连着 Wi-Fi 时系统给的 `networkCap` 是 `[12,15,16]`
    (INTERNET / NOT_VPN / VALIDATED),**不含"不计费"那一位**,于是"没上报不计费"被读成"计费",
    Wi-Fi 下载当场被拦,用户报的那条原样复现。
  - **最终判据**(2026-10-09 装机改定):**只有链路是蜂窝时才拦**;`networkCap` 在本端只当**放行信号**
    (含"不计费"一定放行,字段缺失或空数组也放行)。**代价写清楚:鸿蒙识别不了"计费的 Wi-Fi 限量热点"**
    (它会被放行),而 Android 侧仍能识别 ⇒ **两端在这一寸就是不等价,不要试图"修一致"**,
    除非先在鸿蒙上把计费信号真取出来。
  - **提示语因此跟着改了两次**:五语的「当前不是 Wi-Fi,已取消下载」→「当前网络按用量计费,已取消下载」→
    「**当前是蜂窝网络**,已取消下载」(键名不动);权限用途那一串同批改口;
    `docs/PRIVACY.md` 与官网隐私页里那句「判断当前是否为 Wi-Fi」现在写的是「判断当前**是否为蜂窝网络**
    (Android 侧还据此判断该网络是否按用量计费)」。**「改判据必须同时改所有说出这条判据的句子」这一条,
    在本版里被同一处撞了两次** —— 上一轮的"新句"会变成这一轮的旧句。
  - **拦下来的那一路加了一行日志**(原样打出系统给的 `bearer` 与 `networkCap`):这条反馈最初有三个解释
    (装的是旧版包 / 能力是空数组 / 连的真是计费热点),它们在源码里长得一模一样,只有这两个数组能分开。
    装机取到的是**第四种形状** —— 字段有值,但不含你等的那一位。
  - ⚠️ **验收状态如实写**:**放行侧已真机验通**(连着 Wi-Fi 点下载,两条各下完 33,678 KB / 108 MB 并落盘);
    **拦截侧没验过** —— 这台鸿蒙机无 SIM,「真蜂窝下确实被拦」这一寸本机造不出。
    开关标题本身(「仅在 Wi-Fi 下载」/副标题「关闭后蜂窝网络也允许下载」)**没改** —— 它是这个功能的名字。
    判据与逐条分析见 `docs/TROUBLESHOOTING.md` H162 与 **H166**(以及通用那条 G5 的两次补记)

### 待办(同一批)

- 上面这批修复里,**缺标识条目恢复翻倍 / macOS 逐字稿那两处 / macOS 频道缓存落盘,仍然只过到编译或类型检查**
  (「批注挂错集」原也在这一列,双端已于 2026-10-07 真机跑到,见下一段):
  装机时要逐条按 `docs/TROUBLESHOOTING.md` H131/H133/H134/H135 写明的判据复验。特别地,
  「批注挂在旧那一集上」需要造出"编辑器开着而本集正好播完接下一集"这一格才算验到,
  它排在批注那六条判据之后作为**第七条**。**✅ 鸿蒙 2026-10-07 已跑过**:换集发生在编辑器打开期间
  (`state=completed` 之后自动续到下一集),保存目标仍是按下时那一集、毫秒数仍是按下那一刻
  (距片尾 2919 ms,顺带把「片尾 8 秒内实跳」那条一起验了);**✅ Android 2026-10-07 两种换集都跑过了**
  (Pixel 3 / `1.0.4-debug`):先是媒体键 `NEXT` 手动换集那一次,同日**又用离线夹具把 `ENDED` 自动续播那一瞬间压出来了** ——
  90 秒合成 WAV 走 `file://` 播、下一集故意指向一个不存在的文件(自动续播立刻 `onPlayerError code=2001` → `state IDLE`),
  "编辑器开着而 `current` 已换"这一格因此从一闪而过撑成 48 秒的稳定窗口:批注是在换集之后 **48 秒**才保存的,
  盘上 `episode.id` 仍是原来那一集、`positionMs` 仍是打开弹层那一刻的 36679。
  **判据始终是那两个数各自对上"上一集 + 那一秒",而不是新那一集的续播落点。**
  取证与可复用的夹具手法见 `docs/TROUBLESHOOTING.md` H133 补记(设备末态已收干净:夹具音频与测试批注删净、
  四份数据文件按 md5 逐字节还原、收藏列的播放模式点回随机)。macOS 这两条只能在构建机上复验(逐字稿:拿一份旧口径的稿打开,
  日志应出现「缓存是旧口径(v1),丢弃重转」;频道缓存:点「刷新最新」时界面不再发顿 —— 这轮**没做改前/改后对照**,
  所以它算观感复验,不是"快了 X 毫秒"的证据)。
  **另外三条已于 2026-10-07 真机跑过,不再是"只过到编译"**:
  ① 睡眠倒计时不再整页重画(鸿蒙,重建计数器实测只有那一小块文本 1 次/秒,H132);
  ② 鸿蒙逐字稿的重复扫描(同一份手法:这一页重建次数就是 80ms 心跳本身,当前行判定 1 次/秒,H137);
  ③ 批注列表的读盘归一(Android debug + 鸿蒙 debug,六条手写的 `notes.json` 冷启动读回 ⇒ 倒序、
  同刻稳定、负值显示 0:00、无效条目跳过一次全中,H138)—— 两端那张表逐行相同;**macOS 未跑**。
- **「退出后队列与正在播的那一集还在」**:Android 2026-10-05 真机九条全过、鸿蒙 2026-10-06 同构并真机验过其中四条
  (逐条状态见上面那条修复与 H129 的鸿蒙补记);**只剩 macOS 未同构**(队列与当前集仍是纯内存)。移植口径见 `docs/ARCHITECTURE.md` 第五节
- **「鸿蒙对齐 Android」那一批(分类排序 / 五项默认值与判据 / 备份设置分区互通 / 恢复后提醒重排 / 分区勾选框)已跑掉大半**:
  分类排序四条 + 两处字形 ✅ 真机走完(上面那条修复里已记);**分区勾选框(H141 六条判据)✅ 2026-10-06 全部真点过**
  —— 它是这批里唯一"编译绿什么都证明不了"的一条(症状是"点了不动"而不是报错),所以判据本身只能是真点。
  **仍剩一条**(①③已跑完,列在这里是为了留下判据):① 备份互通**双向各跑一遍** —— 本端自产自读永远测不出
  "导出少写了一个键",所以必须拿对方导出的那份去恢复。**✅ 2026-10-07 双向真机跑完,28 项断言 0 条 ✗**
  (两端各导出一份只勾「设置」的备份 → 交叉恢复 → 逐键读回落盘值:Android 导出 14 键 → 鸿蒙
  `preferences/reverb_settings`,鸿蒙导出 14 键 → Android `reverb_settings.xml` + `reverb_prefs.xml`;
  界面侧同步生效 —— 鸿蒙当场转深色、Android 整页转浅色·宣纸 + 字号「特大」+ 快进 30 秒并弹「恢复完成」)。
  传输侧的手法与三个操作坑(选择器「文档」芯片查的是媒体库索引、SAF 宫格 `dump` 的 text/bounds 会错一格、
  Android 有两个 prefs 文件)记在 H149 的第三层补记里;
  ② 下载闸门的三档实测**跑了两档**(2026-10-09):普通 Wi-Fi ⇒ **放行并落盘**(两条各下完 33,678 KB / 108 MB),
  这一档就是用户报的那条 bug 的正解;**蜂窝那一档本机造不出** —— 这台鸿蒙机**无 SIM 卡**
  (状态栏「无 SIM 卡 | 仅限紧急呼叫」),要换机器或插卡才能验"真蜂窝下确实被拦",
  而「手机热点限量」这一档在鸿蒙**已按最终判据改成放行**(它是 Wi-Fi bearer),
  Android 侧仍拦 —— 这一寸的不对称是设计取舍,已写进代码注释与 `docs/FEATURES.md`;
  ③ ~~语言标签归一这一条,老鸿蒙用户(升级上来的、盘里存着 `zh-Hans`/`zh-Hant` 的)才是它的目标人群 ——
  干净新装验不到,要专门推一份旧口径的 preferences 上去复验。~~
  **✅ 2026-10-07 就是这么复验过的**:把 `…/haps/entry/preferences/reverb_settings` 里的 `app_language`
  分别改成 `zh-Hant` / `zh-Hans` 推回沙箱再冷启动 ⇒ 设置页「语言」行读出「繁體中文」/「简体中文」
  (**不是**「跟随系统」),整页文案当场转繁/转简(字形逐节点扫过),语言弹层的高亮落在正确那一行;
  **写入侧也归一** —— 在弹层里点「繁體中文」,盘里落的是 `zh-TW` 而不是本端旧标签 `zh-Hant`。
  末态那份 preferences 用最初取回的文件原样推回,`cmp` 逐字节相同。判据与手法见 H140 的验收段
  装机判据逐条写在 `docs/ROADMAP.md` 三-A2「技术债」那两行与 H139/H140/H141
- **预载是有代价的,这条要如实说**:冷启动只要上次有正在播的一集,应用就会向发布方拉一次音频流
  (装载到出声为止、不自动开播)。隐私政策第三节与已发布的 privacy.html 已同步写明,
  并且**当前版本没有关闭该预载的开关** —— 政策里没有写"可以关"这种做不到的话
- ~~**官网隐私页还有一次重新部署要做**~~ —— **这条已被实测推翻(2026-10-08)**:三方 SHA-256 一比,
  仓库 `site/reverb/privacy.html` = 服务器上的文件 = `curl` 回来的线上页(`379e606026e8742d…`,17,277 B),
  上述三处政策口径在线上逐条读得到 ⇒ 10-06 那次部署已经把这一轮的政策改动带上线了,
  这条待办是照抄旧文档写的、当时没跑哈希。写这句话的代价正是 H144 记过的那个形状
  (**"原样执行 rsync 退出码 0 而线上一字节不变"** —— 没有增量的部署不是部署)。
  **本轮真正的站点缺口在首页,而且方向相反**:`index.html` 线上/部署目录写「HarmonyOS NEXT 已上架」
  (10-01 审核通过后改的),仓库仍写「已发布」⇒ **线上比仓库新**,这次是把线上那份回写进仓库
  (仓库哈希从 `2161a22462ae0ad3` 变成与线上一致的 `3d7a96abb2192d7f`)。
  部署目录是手工快照、没有同步机制,所以"上游只有仓库"这条只规定权威源,**不保证仓库一定更新**;
  流程里因此补了一条:**先 `curl` 取线上哈希与仓库比,据此决定方向**(仓库→线上 还是 线上→仓库)。
  1.0.4 若发布,真正要做的发布动作是往 GitHub Releases(公开仓 `revert-cast`,不是私有 git remote)
  传新的 apk/dmg 资产,以及鸿蒙在应用市场提交新版本
  ⚠️→✅ **这条待办在本版里成立了两次,也部署了两次**:先是把 `site/reverb/privacy.html` 那句「判断当前是否为 Wi-Fi」
  改成「判断当前网络**是否按用量计费**」(当天 08:14 上线),随后 2026-10-09 装机证明计费信号在鸿蒙取不到、
  判据退回"只有蜂窝才拦",又改成「读取当前**网络类型**…(Android 侧还据此判断该网络是否按用量计费)」,
  **同日 23:48 第二次上线**;验收 = 四方 SHA-256 一致(仓库 = 服务器 = `cxyxl.cn` = `www.cxyxl.cn`,
  `182f0db066b6a088…` / 17,398 B),而上一版那句「是否按用量计费」在线上读到 **0** 次 —— 删掉的那一侧同样验了
- 上面两条**尚未真机复验**(改完编译过,但当时没有连着设备):
  长时任务要确认换集全程不再出现 `长时任务已释放` 与系统侧的 `All continuous task has stopped`,
  且暂停后仍能正常释放(手法与判据见 H125);
  深浅色要确认①前台切系统深色当场生效、②后台切了回前台也对、③固定三档不受系统影响、
  ④深色设备冷启动第一帧不闪浅色(判据见 H126。审核那边是 Mate 80 Pro Max / HarmonyOS 6.1,
  本机那台是 BRA-AL00,复验结论只到这台机器为止)
- **本轮的界面结构改动(三格「追更」+ 音阁「待播」段)与闸门那条:双端真机复验已于 2026-10-09 跑完(#140)**。
  原先列在这里的六条装机判据,逐条落到哪儿了:
  ① 三格的**观感** —— 透镜静止/按下两档宽度都小于新槽宽是**算出来的**(363dp 栏 ⇒ 槽宽 ≈121dp,
  透镜 ≈83.6 / 102dp);**这一条仍是拇指判据,没收口**(#136 / #37 同批)。
  ② **拇指命中** —— **已量过**:鸿蒙实测等分 `[131,2497]`/`[449,2634]`/`[767,1085]`、
  Android(Pixel 3)分界 382 / 698,三格各自点中且落到正确页面;取证按 H165 的纪律**每次点击前重新 dump 取矩形**。
  ③ **`selectedTab` 的旧值恢复** —— **本机造不出取证条件**(`am kill` / `kill` /
  `always_finish_activities=1` 三条办法都没能让进程真死,见 H167),所以它**留在未验**。
  代码级结论是:这一项走 `rememberSaveable` 的 instance state、**不落盘**,与"冷启动落在哪一格"不是同一条路径
  ⇒ 顺带更正这条原先的写法:那句"冷启动会落在追更而不是音阁"**是从纸面推的,不成立**。
  ④ 六个分段**逐段点过段条右端那颗动作**,六段各当场读出变化(「这一段没内容就不摆动作」也读到);
  这一条跑的时候真出事过一次(取证时误清掉用户的播放历史,H165)⇒ **两颗「清空」与队列页那颗都补了二次确认**,
  段序号同时从裸数字收成具名常量 `SEG_*`(两端各一份)。**「动作应绑段自己的数据」那条更稳的形状仍未做**,已登记。
  ⑤ 闸门那条**日志兑现了**并因此定位到根因:这台设备连着 Wi-Fi 也不上报 `NOT_METERED`,
  判据退回「只有蜂窝才拦」(H166)。**放行侧已真机跑通**(两条各下完 33,678 KB / 108 MB);
  ⚠️ **拦截侧仍无证据** —— 本机无蜂窝数据,"真蜂窝下确实被拦"与那五语拦截 Toast 都造不出来。
  ⑥ 「待播」段与队列页是同一个组件:段条那颗「清空」**确认只清队列**(历史与下载不动,判据是落盘与日志而不是界面看起来对)。
- **本轮解包抓出的那条 store 关于页漂移,只到代码与 grep**:那五语**没有装机通读**(两渠道同包名,装商店变体会覆盖
  开发机上那份带真实数据的自分发 debug 包,硬规矩 12)。下次装机窗口要读的是:商店变体的关于页是否真出现
  「追更」那一栏、六栏那句、播放模式那句,以及**它仍然不该提离线识别**。
  **▶ 改口(2026-10-24 晚):** 这一条的**前提已经消失** —— 10-18 合并 flavor(H205)后只有一份包,
  「商店变体的关于页」不再存在,要读的就是唯一那份。当日已用 debug 包在 Pixel 3 上把关于页**五语逐条通读**
  (每语 17 条、无省略号截断节点),判据与未覆盖范围见 H210;而「不该提离线识别」那半句随合并一起作废 ——
  现在一份包功能全开,关于页**应当**列离线转写。
- ⚠️ **顺带登记一条既有、非本轮引入的漂移(本轮未改)**:Android 关于页主 flavor 那份**从来不列「电台」**,
  而 store 那份列了 —— 两渠道都有这个功能,所以这是**同端两份自述互不一致**,不是渠道功能差异。
  它不在本轮判据里,所以只登记不顺手改(改它要再动五语两份,并再重打一次两渠道)。
  **▶ 改口(2026-10-24 晚,归 1.0.6):** 这一条已在 1.0.6 开发中修完 —— 五个语种文件各在**第 4 条**(下标 3,
  与鸿蒙关于页同一位置)补进「· 电台:随机漫游，或按时段与情境推荐」,五语译文**照抄鸿蒙那五份 JSON**、没有重新译。
  真因比"漏写"更值得记:**那句原本只存在于 `app/src/store/res/values/strings.xml`,10-18 合并 flavor 时
  把整份 store 覆盖删掉,这条 bullet 随它一起没了** —— 两份都是 16 条、只是内容不同,所以合并时的「条数一致」判据没拦住。
  逐条与三侧验收(源码 / `resources.arsc` 解包 / Pixel 3 五语通读)见 **H210**。
  ⚠️ **这条改动还没进发布包**:`android/dist/reverb.apk` 仍是 1.0.5 那一轮,它随 1.0.6 出包才分发出去。
- ⚠️ **两条记在 H168 末尾、本轮判定「不改并提交验不了的改动」而留下的**:
  ① `markPlayed` 对"不在收听历史里的单集"两端都静默 no-op —— 全量列表之后"没播过的集"成了常态,
  这一列那颗「标记已播完」点下去没反应(鸿蒙追更页压根没这颗按钮);
  ② **macOS 的 inbox 仍是每源 12 / 全局 100**,三端在这一条上漂移,而 macOS 本机出不了包也跑不了产物。

---

## 1.0.3 — 2026-09-29

Android versionCode 4 · HarmonyOS versionCode 1000003

> **发布状态(2026-10-01)**:鸿蒙 1.0.3 **已在应用市场上架并审核通过**(三端里当前唯一的公开版本)。
> **Android 暂停上架**:商店渠道在架版本停在 1.0.1,1.0.2 提交审核被拒(拒因是持续的风险应用误报,见
> `docs/TROUBLESHOOTING.md` H120),所以 1.0.3 那两个包虽已出好、解包验收过,**先不传**。
> 鸿蒙审核另外提出一条**不阻塞上架**的问题(主题「跟随系统」要重进应用才生效),已在 1.0.4 修掉。
> 包分别在 `harmony/dist/`、`android/dist/`。
> 下面标注 (Android/鸿蒙) 的条目两端代码一致;
> macOS 本轮无改动,停在 1.0.2(播放模式是这版定稿之后才同构移植到桌面端的,记在 1.0.4 节)。

### 新增

- 播放模式:音阁每个列表(最新 / 收藏 / 下载)与频道主页的「全 N 集」行各有一颗播放模式按钮 ——
  点击在顺序 / 单曲循环 / 随机之间循环切换;起播是点列表里的某一集,那颗按钮不再兼任播放。
  每个列表记住自己那一格,重启后仍是原来的模式,互不影响(Android/鸿蒙)
- 「继续收听」卡片长按菜单:下一个播放 / 加入队列 / 标记已播完(只让它从这条横排里让位,
  播放进度保留);历史页的单集也支持标记未播完,撤销得回来(Android/鸿蒙)

### 变更

- 底部玻璃导航收敛:静止时不再放大背后内容,改为手指触碰时才出现拖影;选中胶囊可以长出栏外,
  纵向居中交给布局而不是补偿偏移(Android/鸿蒙)
- 分类条右端的排列 / 播放按钮收进玻璃条内,与分类标签同一条,不再单独浮在外面(Android/鸿蒙)
- 分类条右缘补「还有内容」的渐隐带:标签被视口裁掉时看得出还能横滑(鸿蒙)
- 换 tab 时去掉系统默认的 700ms 淡入淡出,切换当场到位(Android)
- 鸿蒙界面外壳整体收小一档,与 Android 的占屏比例对齐(见工程要点):底部栏 48→42vp、
  分类条 44→38vp、分类标签 14→12fp、tab 文字 11→10fp;正文字号不动

### 修复

- Android 底部换 tab 卡顿:被切走的页面不再整页重建,进入页面的多余网络刷新也不再重跑
- 鸿蒙订阅宫格首行上半被分类条压住,末行下方多出一块空白
- 鸿蒙「继续收听」长按菜单要按很久才弹:改为与 Android 一致的 500ms
- 鸿蒙长按菜单弹出位置不跟手(整宽行贴屏幕左缘、最右那张卡片整个挤出屏外),
  现在按手指位置就近弹出,贴边自动翻转(Android 同构行为)
- 删除已下载的单集没有二次确认,一点就没(两端补齐)
- 分类条换页后选中的标签停在视野外(横滑收尾与落位不同步)
- Android 安装时被个别安全软件误判:移除代码里从未使用的开机自启权限,并补齐 v1 签名

### 工程要点

- **「同数值 ≠ 同大小」**:两台面板物理宽度几乎相同(≈70mm / ≈68mm),而鸿蒙这台逻辑宽度
  374.2vp、Android 那台 427.6dp —— 1vp ≈ 1.18 标准 dp,照抄数值等于处处大 14%。
  外壳尺寸按占屏比例换算,字号/行高/字距仍按可读性对齐(鸿蒙此前并非一味偏大)。
  此前「fp 与 sp 同数值即同物理大小」的前提已更正,见 docs/TROUBLESHOOTING.md H122。
- 渠道标识统一重命名为 `store`,仓库内剥离分发运营叙事、只留技术规律;
  批量重写历史的三处静默失败记在 H95。
- 鸿蒙两处平台口径钉死:状态驱动的 `bindContextMenu` 重载**不读 `options.offset`**(H121)、
  `dumpLayout` 的 bounds 是裁剪后的**可见框**不是布局帧,不能拿来推压缩(H116)。

---

## 1.0.2 — 2026-09-20

Android versionCode 3 · HarmonyOS versionCode 1000002 · macOS 1.0.2

### 新增

- 界面焕新:底部导航与顶部分类条改为悬浮液态玻璃,胶囊随页面滑动实时贴合(三端)
- 频道详情新增分享入口:生成含频道 Logo、频道名与简介的水墨分享卡,交给系统分享;图片不含 RSS 地址或用户数据
- 频道详情支持下拉刷新,刷新失败有明确反馈(Android/鸿蒙)
- 系统级备份(Android/鸿蒙):订阅、收藏、历史、下载记录(仅链接)、听觉印记、收听统计与设置,随系统备份/换机迁移;数据只进入用户自己的云账号,开发者不可访问;音频文件与逐字稿不在备份范围

### 修复

- 恢复备份弹窗首次打开空白
- 频道页下拉刷新的手势与视觉回归(Android)

### 工程要点

- 系统备份按精确白名单声明(allowBackup 翻转,H75/H84 的决策链);鸿蒙侧 BackupExtension + backup_config 同步落地
- 发布截图统一为原生分辨率直出、零黑边

---

## 1.0.1 — 2026-09-10

Android versionCode 2 · HarmonyOS versionCode 1000001 · macOS 1.0.1

### 新增

- 播放队列:详情页单集行与底部播放条新增队列入口;点击队列里的单集立即开播并自动摘出

### 变更

- 更换 Android 应用签名证书,解决个别安全软件对安装包的误报
- 订阅刷新更稳更快:网络请求加硬超时,搜索不再久等
- 来电或其他应用播放时,暂停与恢复更从容(音频焦点跟随播放生命周期)
- 界面与稳定性细节修复

### 工程要点

- Android 换签后需在受影响渠道重新走平台安全扫描(误报背景见 docs/TROUBLESHOOTING.md H75)。
  本次换签之所以可行,是因为 1.0.0 当时**尚未到达任何用户**;签名一经分发即**永久锁定**,
  同包名换签名会让已装用户无法覆盖升级(见 H82 的「前提」)—— 这条路不会再有第二次。

---

## 1.0.0 — 2026-09-03

Android versionCode 1 · HarmonyOS versionCode 1000000 · macOS 1.0.0

首个正式版本。一款安静的播客客户端:没有推荐流与广告,不需要注册,
不运营接收用户数据的开发者后端;订阅、历史与下载保存在自己的设备上。

- **发现与订阅**:分类热门榜、节目与单集关键词搜索,也可粘贴 RSS 地址或导入推荐清单
- **电台**:随机电台与随时段切换的情境电台,播完自动续播
- **播放**:后台播放与锁屏控制、0.8×–2.0× 六档倍速、睡眠定时、精准续播
- **逐字稿**:发布方提供逐字稿的单集,可在播放页对照文字跟读,点一句跳到那一刻
- **离线**:单集下载,可限定仅在 Wi-Fi 进行
- **音阁**:订阅、最新聚合、收藏、下载、历史五个分段
- **收听留痕**:按频道统计收听时长、听觉印记与足迹海报、剪藏此刻
- **外观**:四套主题、四组配色、四档字号,五种界面语言
- **数据**:完整备份与恢复,OPML 订阅导入导出
