import SwiftUI

/// 「局域网同步」面板,macOS 与 iOS 共用同一份界面(两端都直接编译 `macos/Sources/Reverb/UI`)。
///
/// 三件事按顺序叠在一起,与 Android `LanSyncDialog.kt` 同一口径:
/// 1. **发现**:自动列出同一 Wi-Fi 下的设备;**同时**永远保留手动地址输入 ——
///    AP 隔离 / 访客网络会让组播到不了对端,发现失败不是功能坏了。
/// 2. **配对**:六位数字要人眼比对。这套加密没有证书体系,配对码就是唯一的中间人判据。
/// 3. **结果**:逐类报告这台设备新增、更新和移除的条目。
///
/// 打开即监听、关闭即停止(控制器 `start()` / `stop()`)。P0 不做后台常驻,
/// 这一条是用户定的边界,也顺带避开系统对后台网络的限制。
struct LanSyncView: View {
    @ObservedObject var controller: LanSyncController
    @Environment(\.dismiss) private var dismiss
    @State private var manual = ""
    @State private var showChanges = false

    /// 配对与传输中不允许关面板:那会把 socket 抽走,另一端看到的是「网络中断」。
    private var locked: Bool {
        switch controller.state {
        case .confirm, .syncing: return true
        default: return false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("同步与接着听")
                .font(.title3.weight(.semibold))

            ScrollView {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()

            if case .confirm = controller.state {
                Label("删除也会同步", systemImage: "exclamationmark.triangle")
                    .font(.callout.weight(.semibold))
                Text("一台设备上的退订、取消收藏、删除印记或批注，也会在另一台设备上生效。")
                    .font(.callout)
            } else {
                Text("只同步订阅、收藏、印记、批注、历史与收听统计；下载与设置不参与。取消订阅、取消收藏、删除印记与批注也会同步到另一台设备。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            footer
        }
        .padding(20)
        #if os(macOS)
        // 只给宽度时 sheet 会缩到内容"理想高度":2026-11-23 实测只有 460×170,
        // 地址、附近设备、手动输入都要在内部滚一遍才能看见。给固定高度,内容多时内部仍可滚。
        .frame(width: 460, height: 560)
        #endif
        .onAppear { controller.start() }
        .onDisappear { controller.stop() }
        .interactiveDismissDisabled(locked)
    }

    @ViewBuilder
    private var content: some View {
        switch controller.state {
        case .idle:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("等待另一台设备…")
            }

        case let .listening(deviceName, addresses, peers):
            listening(deviceName: deviceName, addresses: addresses, peers: peers)

        case let .connecting(target):
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("正在连接 \(target)…")
            }

        case let .confirm(peerName, code):
            confirm(peerName: peerName, code: code)

        case let .syncing(peerName, stage, percent):
            syncing(peerName: peerName, stage: stage, percent: percent)

        case let .done(result):
            done(result)

        case let .failed(_, fail, detail):
            failed(fail: fail, detail: detail)
        }
    }

    // MARK: - 各状态

    private func listening(deviceName: String, addresses: [String], peers: [LanSyncPeer]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("两台设备连接同一 Wi-Fi", systemImage: "1.circle")
            Label("同时打开此页，核对六位配对码", systemImage: "2.circle")
            Text("关闭页面会断开连接。直播不支持交接。")
                .font(.footnote).foregroundStyle(.secondary)
            Divider()
            Text("本机：\(deviceName)")

            if addresses.isEmpty {
                Text("没有找到 Wi-Fi 地址。请先连接与另一台设备相同的 Wi-Fi。")
                    .font(.footnote)
                    .foregroundStyle(.red)
            } else {
                Text("本机地址，可让对方手动输入")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(addresses, id: \.self) { addr in
                    Text(addr)
                        .font(.system(.body, design: .monospaced).weight(.semibold))
                        .textSelection(.enabled)
                }
            }

            Text("附近的设备")
                .font(.subheadline.weight(.semibold))
                .padding(.top, 4)

            if peers.isEmpty {
                Text("还没发现设备。确认对方也打开了这个页面；找不到就直接输入对方屏幕上显示的地址。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(peers) { peer in
                    Button {
                        controller.connect(to: peer)
                    } label: {
                        HStack {
                            Text(peer.name)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 4)
                }
            }

            HStack(spacing: 8) {
                TextField("对方地址，如 192.168.1.5:47820", text: $manual)
                    .textFieldStyle(.roundedBorder)
                    .disableAutocorrection(true)
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.numbersAndPunctuation)
                    #endif
                Button("连接") { controller.connect(manual: manual) }
                    .disabled(manual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 4)

            Text("在任意一台设备上点对方即可，不需要两台都点。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func confirm(peerName: String, code: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("核对配对码")
                .font(.headline)
            Text("对方：\(peerName)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(spaced(code))
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .textSelection(.enabled)
                .padding(.vertical, 6)
            Text("两台设备上的六位数字必须完全相同。不同就取消，可能有人在中间。")
                .font(.footnote)
        }
    }

    private func syncing(peerName: String, stage: LanSyncStage, percent: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("正在与 \(peerName) 同步…")
            Text(stageText(stage))
                .font(.caption)
                .foregroundStyle(.secondary)
            ProgressView(value: Double(percent) / 100)
        }
    }

    private func changeMetric(_ label: LocalizedStringKey, _ value: Int?) -> some View {
        VStack(spacing: 4) {
            if let value {
                Text(verbatim: String(value)).font(.title2.weight(.semibold).monospacedDigit())
            } else {
                Text("未知").font(.headline)
            }
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func done(_ result: LanSyncResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("同步完成")
                .font(.headline)
            Text("已与 \(result.peerName) 合并")
            Text("这台设备的变化").font(.subheadline.weight(.medium)).padding(.top, 6)
            HStack(alignment: .top, spacing: 8) {
                changeMetric("新增", result.totals?.added)
                changeMetric("更新", result.totals?.updated)
                changeMetric("移除", result.totals?.removed)
            }
            .padding(.vertical, 10)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
            if let subscriptions = result.changes[.subscriptions], subscriptions.removed > 0 {
                Label("已同步另一台设备的退订", systemImage: "minus.circle")
                    .font(.callout)
            }
            DisclosureGroup("查看详情", isExpanded: $showChanges) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    GridRow {
                        Color.clear.frame(width: 1, height: 1)
                        Text("新增")
                        Text("更新")
                        Text("移除")
                    }.foregroundStyle(.secondary)
                    ForEach(LanSyncCategory.allCases, id: \.self) { category in
                        GridRow {
                            Text(LocalizedStringKey(category.rawValue))
                            if let row = result.changes[category] {
                                Text(verbatim: String(row.added))
                                Text(verbatim: String(row.updated))
                                Text(verbatim: String(row.removed))
                            } else {
                                Text("未知").gridCellColumns(3)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .font(.callout.monospacedDigit())
                .padding(.vertical, 8)
            }

            if let mark = controller.confirmed {
                VStack(alignment: .leading, spacing: 6) {
                    Label("最后确认的位置", systemImage: "bookmark.fill").font(.caption)
                    Text(mark.episode.title).font(.headline)
                    Text(mark.episode.podcastTitle + " · " + clockText(mark.positionMs)).monospacedDigit()
                    if controller.sentPause && !controller.handoffLive && !controller.localPlayingNow {
                        Button("确认另一台已停止，在本机恢复") { controller.resumeConfirmed() }
                    }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }
            if controller.handoffLive {
                Divider().padding(.vertical, 4)
                handoff
            } else if let note = controller.handoffNote {
                Label(LocalizedStringKey(note), systemImage: "wifi.slash")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    /// 同步之后的「在这台设备接着听」。**不自动播、不自动接管** ——
    /// 用户点了才发请求,对方先暂停并回最终位置,本机才 seek 起播。
    @ViewBuilder
    private var handoff: some View {
        if controller.confirmed == nil, let local = controller.localBookmark {
            Label("这台设备正在播放", systemImage: "waveform").font(.subheadline)
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text(local.episode.title + " · " + clockText(controller.localBookmark?.positionMs ?? local.positionMs))
                    .monospacedDigit()
            }
        }
        if controller.takingOver { Text("等待对方暂停并确认位置") }
        switch controller.peerHint {
        case .broadcast:
            Label("另一台设备正在收听直播，无法交接。", systemImage: "antenna.radiowaves.left.and.right")
                .font(.callout)
        case .podcast(let hint):
            Text(hint.playing ? "另一台设备正在播放" : "另一台设备暂停在这一集")
                .font(.subheadline.weight(.semibold))
            (Text(verbatim: "《\(hint.episode.title)》 · ")
                + Text(hint.approximate ? "约 " : "")
                + Text(verbatim: clockText(hint.positionMs)))
                .font(.footnote)
                .foregroundStyle(.secondary)
            if controller.canTakePlayback {
                Button("在这里继续") {
                    controller.takePlayback()
                }
                .buttonStyle(.borderedProminent)
                .disabled(controller.takingOver)
            }
        case nil:
            Text("另一台设备暂无可交接的播客。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if let note = controller.handoffNote {
            Text(LocalizedStringKey(note))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        Text("请让两台设备都停在此页。对方暂停并确认位置后，这台设备才会播放。")
            .font(.caption2)
            .foregroundStyle(.tertiary)
    }

    private func clockText(_ ms: Int) -> String {
        let total = max(0, ms) / 1000
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%d:%02d", m, s)
    }

    private func failed(fail: LanSyncFail, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("同步失败")
                .font(.headline)
            Text(failText(fail))
            if !detail.isEmpty {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
    }

    @ViewBuilder
    private var footer: some View {
        HStack {
            Spacer()
            switch controller.state {
            case .confirm:
                Button("取消") { controller.confirm(false) }
                Button("一致，开始同步") { controller.confirm(true) }
                    .buttonStyle(.borderedProminent)
            case .done, .failed:
                Button("关闭") { dismiss() }
                Button("再同步一次") {
                    controller.stop()
                    controller.start()
                }
            default:
                Button("关闭") { dismiss() }
                    .disabled(locked)
            }
        }
    }

    // MARK: - 文案

    private func spaced(_ code: String) -> String {
        stride(from: 0, to: code.count, by: 3).map { start in
            let from = code.index(code.startIndex, offsetBy: start)
            let to = code.index(from, offsetBy: min(3, code.count - start))
            return String(code[from..<to])
        }.joined(separator: " ")
    }

    private func stageText(_ stage: LanSyncStage) -> LocalizedStringKey {
        switch stage {
        case .sending: return "发送数据"
        case .receiving: return "接收数据"
        case .merging: return "合并数据"
        }
    }

    private func failText(_ fail: LanSyncFail) -> LocalizedStringKey {
        switch fail {
        case .connect: return "连不上对方。确认两台设备在同一 Wi-Fi、对方页面开着；也可以改用对方屏幕上显示的地址。"
        case .version: return "两台设备的版本不一致，先升级到同一版本。"
        case .protocolProblem: return "对方的回应不符合预期，已中止。"
        case .decrypt: return "加密校验失败，已中止。"
        case .io: return "网络中断，已中止。"
        case .cancelled: return "已取消。"
        case .peerCancelled: return "对方取消了这次同步。"
        }
    }
}

/// 创建控制器并承载面板。控制器与界面同生共死:
/// `@StateObject` 在 sheet 关闭时释放,监听随之停止,不会留下后台 socket。
struct LanSyncSheet: View {
    @StateObject private var controller: LanSyncController

    init(env: AppEnvironment) {
        _controller = StateObject(wrappedValue: LanSyncController(env: env))
    }

    var body: some View {
        LanSyncView(controller: controller)
    }
}
