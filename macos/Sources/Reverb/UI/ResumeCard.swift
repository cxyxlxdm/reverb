import SwiftUI

struct ResumePreviewToggle: View {
    @AppStorage("resume.preview") private var enabled = true
    var body: some View {
        Button { enabled.toggle() } label: {
            Image(systemName: enabled ? "text.quote" : "eye.slash")
                .font(.body).frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("resume.preview")
        .accessibilityLabel(enabled ? Text("隐藏续听摘句") : Text("显示续听摘句"))
        .help(enabled ? Text("隐藏续听摘句") : Text("显示续听摘句"))
    }
}

struct ContinueCard: View {
    let entry: HistoryEntry
    let accent: Color
    @EnvironmentObject private var env: AppEnvironment
    @AppStorage("resume.preview") private var enabled = true
    @State private var snippet: String?

    private var ep: Episode { entry.episode }
    private var canPreview: Bool {
        enabled && entry.positionMs > 0 && entry.positionMs < entry.durationMs &&
        ResumeContext.permits(ep) { env.repository.authHeader(for: $0) != nil }
    }

    private var clock: String { Fmt.clock(entry.positionMs) }

    var body: some View {
        let preview = canPreview
        let active = env.player.current?.id == ep.id && env.player.isPlaying
        let hint = preview && !active ? snippet : nil
        VStack(alignment: .leading, spacing: 0) {
            Button { env.player.playAt(ep, startMs: entry.positionMs) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Artwork(url: ep.artworkUrl, size: 52, corner: 10)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ep.title).lineLimit(2).font(.callout.weight(.semibold))
                            Text(ep.podcastTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    if let hint {
                        Text(verbatim: hint).font(.subheadline).lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    GeometryReader { proxy in
                        let fraction = min(1, max(0, Double(entry.positionMs) / Double(max(1, entry.durationMs))))
                        Capsule().fill(accent.opacity(0.14))
                            .overlay(alignment: .leading) {
                                Capsule().fill(accent).frame(width: proxy.size.width * fraction)
                            }
                    }.frame(height: 3)
                }
                .multilineTextAlignment(.leading)
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
            HStack(spacing: 8) {
                Button { env.player.playAt(ep, startMs: entry.positionMs) } label: {
                    Label(clock, systemImage: "play.fill").monospacedDigit()
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .foregroundStyle(accent)
                .accessibilityLabel(Text(String(format: NSLocalizedString("从 %@ 继续", comment: ""), clock)))
                .accessibilityIdentifier("resume.continue")
                Spacer(minLength: 0)
                Button { env.player.playAt(ep, startMs: max(0, entry.positionMs - 10_000)) } label: {
                    Label("回听 10 秒", systemImage: "gobackward.10")
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityIdentifier("resume.rewind")
            }.buttonStyle(.plain).font(.footnote.weight(.medium))
        }
        .padding(.horizontal, 14).padding(.top, 14)
        .frame(width: 270, alignment: .leading)
        .background(accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
        .task(id: Request(entry: entry, enabled: preview && !active, language: env.settings.language)) {
            snippet = nil
            guard preview && !active else { return }
            let line = await env.transcripts.resumeSentence(entry, language: env.settings.language)
            guard !Task.isCancelled else { return }
            if let line { snippet = "“\(line)”" }
            else { snippet = env.chapters.alignedChapters(ep).last { $0.startMs <= entry.positionMs }?.title }
        }
    }

    private struct Request: Hashable {
        let entry: HistoryEntry
        let enabled: Bool
        let language: String
    }
}
