import SwiftUI

/// 频道、播放器与下载列表都读同一个任务。总长度未知时只报告已接收量。
struct DownloadTaskButton: View {
    let transfer: DownloadTransfer
    @EnvironmentObject private var manager: DownloadManager

    private var status: String {
        if transfer.failed { return NSLocalizedString("下载失败", comment: "") }
        if let fraction = transfer.fraction {
            return Int(fraction * 100).formatted() + "%"
        }
        let size = ByteCountFormatter.string(fromByteCount: transfer.received, countStyle: .file)
        return String(format: NSLocalizedString("已接收 %@", comment: ""), size)
    }

    var body: some View {
        Button {
            if transfer.failed { manager.download(transfer.episode) }
            else { manager.cancel(transfer.id) }
        } label: {
            VStack(spacing: 2) {
                Text(verbatim: status).font(.caption.monospacedDigit()).foregroundStyle(.primary)
                Label(transfer.failed ? "重试" : "取消",
                      systemImage: transfer.failed ? "arrow.clockwise" : "xmark.circle")
                    .font(.caption.weight(.medium)).foregroundStyle(Color.accentColor)
            }
            .multilineTextAlignment(.center)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(transfer.failed ? Text("重试下载") : Text("取消下载"))
        .accessibilityValue(Text(verbatim: status))
        .accessibilityIdentifier(transfer.failed ? "download.retry" : "download.cancel")
    }
}
