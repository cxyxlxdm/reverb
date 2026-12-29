import SwiftUI

/// 同意页只显示本地说明。保留原有的每项披露及对应译文，按服务逐项展开。
private struct ConsentBody: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("隐私政策与数据说明")
                .font(.title.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            summary("哪些数据保存在本机？", symbol: "iphone",
                    text: "订阅、历史、收藏和批注保存在本机。系统备份可能包含这些数据。") {
                Text("余音以本机处理为主。没有接收用户数据的开发者业务后端（只有供其他平台下载安装包的只读静态镜像，iOS 版不请求它）、账号、广告、统计、归因、第三方登录、第三方推送、崩溃上报或跨应用追踪。订阅、历史、收藏、下载、收听统计、设置、批注与运行日志都在本机处理，不会自动上传给开发者；iOS 版只使用系统自带的框架，不含任何第三方 SDK。若你在系统设置里开启了 iCloud 备份，系统会把本机数据一并备份到你自己的 iCloud 空间。")
            }
            summary("什么时候会联网？", symbol: "network",
                    text: "三方内容默认开启。搜索词会发给节目目录，播放时会连接音频来源。") {
                Text("联网时，搜索词、地区或分类会发给 Apple、fyyd、gpodder 等公开目录；「三方内容」默认开启，可随时关闭。RSS、封面与音频直接请求发布方或托管方；部分内置精选节目的原始地址无法直接读取，会改由第三方转接源 rssgen.podwise.ai 提供公开 RSS、音频来自 media.xyzcdn.net，这些服务会看到 IP 地址、User-Agent 和访问资源。小宇宙地址（feed.xyzfm.space）被平台拦截时，本应用会把这个公开地址交给解析服务 cgi.getpodcast.xyz，换出可访问的 rssgen.podwise.ai 地址；它只收到公开地址，不收到账号、标识符、订阅列表或收听内容。日志可能包含节目或单集标识及所访问服务的主机名，只有你主动分享或导出时才离开应用。详情请阅读完整隐私政策。")
            }
            VStack(alignment: .leading, spacing: 8) {
                Label("哪些功能可以选择？", systemImage: "switch.2")
                    .foregroundStyle(.tint)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("提醒、语音搜索和局域网同步等功能按需使用。展开查看各项说明。")
                    .foregroundStyle(Color.primary.opacity(0.78))
                ForEach(Service.allCases, id: \.self) { service in
                    DisclosureGroup {
                        service.detail
                            .foregroundStyle(Color.primary.opacity(0.78))
                            .padding(.top, 8)
                    } label: {
                        Text(service.title).frame(minHeight: 44, alignment: .leading)
                    }
                    Divider()
                }
            }
            Text("点击「同意并继续」表示你已阅读并接受本政策。")
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summary(_ title: LocalizedStringKey, symbol: String, text: LocalizedStringKey,
                         @ViewBuilder detail: @escaping () -> Text) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            DisclosureGroup {
                detail().foregroundStyle(Color.primary.opacity(0.78)).padding(.top, 8)
            } label: {
                Label(title, systemImage: symbol).font(.headline).frame(minHeight: 44)
            }
            Text(text).foregroundStyle(Color.primary.opacity(0.78))
        }
    }

    private enum Service: CaseIterable {
        case feeds, alerts, video, music, account, transcription, search, sync, broadcast

        var title: LocalizedStringKey {
            switch self {
            case .feeds: "私有订阅"
            case .alerts: "订阅更新提醒"
            case .video: "视频链接"
            case .music: "本地与在线音乐"
            case .account: "账号关联与登录"
            case .transcription: "离线语音转文字"
            case .search: "搜索历史与语音搜索"
            case .sync: "局域网同步"
            case .broadcast: "直播电台与投放"
            }
        }

        @ViewBuilder var detail: some View {
            switch self {
            case .feeds:
                Text("私有订阅（可选）：部分自建 RSS 源需要用户名和密码（HTTP Basic 认证）。对方要求时，本应用会询问一次，并且只把这对凭据送回该源自己的域名（含其子域），用于它的 RSS、音频、下载与官方逐字稿；不会发给与它无关的音频 CDN。凭据只保存在本机，不进入备份、OPML 导出或日志，退订该源时一并删除。明文 http:// 源会以未加密方式发送口令，建议优先使用 https://。")
            case .alerts:
                Text("订阅更新提醒（可选）：开启后，应用会在后台每 6 小时检查一次你订阅频道的 RSS，有新一期时发一条本地通知；请求只发往发布方或托管方，与手动刷新时一样。关闭开关会撤销后续检查。")
            case .video:
                Text("视频链接（可选）：在搜索框粘贴一个视频页面链接或 BV 号，这一条视频会被当作单集来听——本应用向视频站公开接口（api.bilibili.com）请求标题、封面与音频地址，再从它的内容分发网络（*.bilivideo.com 等）直接流式播放，并像其他单集一样自动缓存到本机。请求不登录账号、不带任何用户标识；为取得音频地址，这类请求使用浏览器身份的 User-Agent 与视频站的来源页，对方因此会看到这些信息与你的 IP 地址。这类单集不提供「下载」。")
            case .music:
                Text("音频和歌词副本、收藏、歌单及最近播放的 200 首歌曲记录仅保存在本机。可在「我的音乐」清空历史。移除副本不影响原文件。")
                Text("打开网易云歌词页时，仅按曲目编号请求同步歌词，不附带登录凭证，歌词不保存到本机。展开网易云歌单分类时会读取公开标签，不附带登录凭证。推荐、榜单、分类和搜索按需向所选来源请求。已登录时，网易云会使用当前账号提供推荐。提交网易云链接时，余音向网易云发送曲目或歌单编号。点播后，Audius 或网易云及其服务方会收到曲目编号、IP 地址和客户端信息，可能记录播放。扫码登录在网易云音乐 App 内授权。登录凭证只存本机，仅发送给网易云。登录后，打开「我的音乐」中的「收藏与歌单」时才查询网易云账号编号和歌单。关注歌手只存本机，点歌手会按姓名搜索。")
            case .account:
                Text("B 站账号关联（可选）。你可以在设置 → 第三方服务 → 哔哩哔哩里用扫码或短信验证码登录，读取你关注的账号与最新投稿，把视频当单集收听；不登录也能在音阁的哔哩哔哩段看公开热门并搜索节目。登录凭证只保存在本机 bilibili_auth.json，不进入备份、导出或日志，退出登录即删除；它只发给该视频站自己的接口，关键词搜索与播放仍不带账号信息。")
            case .transcription:
                Text("离线语音转文字（可选）：用系统自带的 Speech 框架在本机完成，首次使用某种语言时由系统下载对应模型；音频不上传、不出设备，也不经过任何服务器。逐字稿中英互译（可选）：用系统自带的 Translation 框架在本机翻译，语言包由系统在首次使用时下载，不上传给开发者。这两项功能都可在设置里关闭。")
            case .search:
                Text("搜索历史与语音搜索（可选）：搜索框会记住你最近搜过的词（最多 20 条，只保存在本机），可单条删除，也可以一键清空；搜索历史不进备份、不参与局域网同步、不上传给任何服务器。搜索框右侧的麦克风按钮用于语音搜索：点按开始录音、再点结束，你说的话交给本机离线识别引擎（与逐字稿同一套系统框架）转成文字并填入搜索框；录音只暂存在应用的临时目录，识别完立即删除，不保存、不外发。麦克风权限只在你点按这个按钮时才申请。")
            case .sync:
                Text("局域网同步（可选）：在设置里打开后，本应用会在同一 Wi-Fi 内广播一个服务名（含本机设备名与一段随机标识）并临时打开一个 TCP 端口，页面关闭即停止。你确认两端显示的六位配对码一致后，订阅、收藏、印记、批注、历史与收听统计（按设备标识合并）会直接发给对方设备，不含音频、缓存、私有订阅的用户名与密码、应用设置或播放队列；数据经两端协商的密钥加密（ECDH P-256 / AES-256-GCM），不经过任何服务器，也不上传给开发者。删除也会同步：在一台设备上退订、取消收藏、删掉印记或批注时，本机会记下「哪一类、哪一条、什么时候删的」并随同步发给对端，让对端也删掉；这份记录只存在本机，90 天后清除。删除记录优先于对端数据，若另一台在同步前刚重新添加了同一条，这一次仍会被删除。配对之后，只要页面不关闭，这条连接还会用来传「在听什么、听到哪」：正在播放的一台每秒一次把当前这一集的标题、封面与音频地址、播到哪儿、是否在播放与倍速发给对方，暂停、跳转或换集时立即再发一次；你点「在此设备继续」时，播放方先暂停并回传准确位置，另一台按那个位置接着播。这部分不写入任何一方的磁盘、不进备份、不参与统计，不会自动接管或自动播放，直播流不参与，关闭页面连接即断。首次使用会由系统询问「本地网络」权限。")
            case .broadcast:
                Text("直播电台与投播（可选）。「直播电台」栏可以手动添加网络电台地址，也可以按关键词搜索公开的在线电台目录（radio-browser.info）：搜索词只发给这个目录，不登录、不带用户标识。目录返回结果后，本应用会向结果里的每个电台地址各发一次只取响应头的请求，用来隐藏连不上的台；这些电台的服务器会看到你的 IP 地址与 User-Agent。添加的电台名称与地址只保存在本机，并随完整备份导出。播放页的「投放」使用系统自带的接收端选择器（AirPlay）：由系统发现同一 Wi-Fi 下的电视、音箱等设备并传输音频；设备名称与地址不会上传给开发者。")
            }
        }
    }
}

struct PrivacyConsentView: View {
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.colorScheme) private var scheme
    @State private var paused = false
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                if paused {
                    pausedMessage
                } else {
                    ConsentBody().padding(.vertical, 20)
                }
                if height == .compact { actions }
            }
            .id(paused)
            if height != .compact { actions }
        }
        .padding(.horizontal, 20)
        .background(Color(.systemBackground))
        .tint(Theme.celadon)
    }

    private var pausedMessage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "pause.circle")
                .font(.largeTitle)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("已暂停进入余音")
                .font(.title.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text("你可以重新阅读数据说明，再决定是否继续使用。")
            Text("在你同意前，余音不会加载节目或恢复播放。")
                .foregroundStyle(Color.primary.opacity(0.78))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 32)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Divider()
            Button("阅读完整隐私政策") { AppInfo.openPrivacyPolicy() }
                .frame(minHeight: 44)
            if paused {
                Button("重新选择") { paused = false }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                    .frame(minHeight: 44)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { choices }.fixedSize(horizontal: true, vertical: true)
                    VStack(spacing: 8) { choices }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .font(.body)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var choices: some View {
        Button("暂不同意") { paused = true }
            .buttonStyle(.bordered)
            .frame(minHeight: 44)
        Button("同意并继续") { settings.acceptPrivacy() }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(scheme == .dark ? Color.black : Color.white)
            .frame(minHeight: 44)
    }
}

/// 同意门。同意前只渲染 `PrivacyConsentView`,主界面树(`RootView`)不存在。
struct PrivacyGate<Content: View>: View {
    @EnvironmentObject var settings: SettingsStore
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        Group {
            if settings.privacyAccepted {
                content()
            } else {
                PrivacyConsentView()
            }
        }
        .tint(Theme.accent(settings.accentIndex))
        .preferredColorScheme(Theme.colorScheme(settings.themeMode))
    }
}
