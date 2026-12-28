import SwiftUI

struct ChapterProgress {
    let index: Int
    let fraction: Double
    let remaining: Int

    static func at(_ ms: Int, duration: Int, starts: [Int]) -> ChapterProgress? {
        guard ms >= 0, !starts.isEmpty, starts[0] >= 0,
              zip(starts, starts.dropFirst()).allSatisfy({ $0 < $1 }),
              duration <= 0 || starts.last! < duration,
              let i = starts.lastIndex(where: { $0 <= ms }) else { return nil }
        let end = i + 1 < starts.count ? starts[i+1] : duration
        guard end > ms else { return nil }
        return ChapterProgress(index: i, fraction: Double(ms - starts[i]) / Double(end - starts[i]),
                               remaining: end - ms)
    }
}

struct ChapterArc: View {
    let ep: Episode
    @ObservedObject var store: ChapterStore
    let position: Int
    let duration: Int
    let tint: Color
    @AppStorage("chapterArc") private var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rows: [Chapter] = []
    @State private var loadedID = ""
    @State private var titleIndex: Int?

    private var identity: String { ep.id + "\n" + ep.audioUrl + "\n" + ep.chaptersUrl }
    var body: some View {
        let length = duration > 0 ? duration : min(max(0, ep.durationSec), Int.max/1000) * 1000
        Group {
            if enabled, loadedID == identity,
               let progress = ChapterProgress.at(position, duration: length, starts: rows.map(\.startMs)) {
                let n = progress.index
                let clock = Fmt.clock(((progress.remaining + 999) / 1000) * 1000)
                let badge = String(n+1) + "/" + String(rows.count)
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .stroke(tint.opacity(0.2), lineWidth: 2)
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .trim(from: 0, to: progress.fraction)
                        .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    VStack(spacing: 2) {
                        if titleIndex == n { Text(rows[n].title).lineLimit(1).fontWeight(.medium) }
                        HStack(spacing: 4) {
                            Text(badge)
                            Text("本章还剩")
                            Text(clock)
                        }
                    }
                    .font(.caption.monospacedDigit()).foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 6)
                    .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 10))
                    .padding(12)
                }
                .padding(-5)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("章节") + Text(" " + badge + " " + rows[n].title + " ") + Text("本章还剩") + Text(" " + clock))
                .accessibilityValue(Text(progress.fraction, format: .percent.precision(.fractionLength(0))))
                .accessibilityIdentifier("chapter.arc")
                .task(id: n) {
                    titleIndex = n
                    if !reduceMotion {
                        try? await Task.sleep(nanoseconds: 2400000000)
                        if !Task.isCancelled { titleIndex = nil }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .task(id: identity + String(ep.durationSec) + ep.pubDate + String(enabled) + String(describing: store.state)) {
            loadedID = ""
            guard enabled, !ep.isLive, !ep.chaptersUrl.isEmpty else { rows = []; return }
            rows = store.alignedChapters(ep)
            loadedID = identity
        }
    }
}
