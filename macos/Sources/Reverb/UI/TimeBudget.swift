import SwiftUI

struct TimeBudgetResult: Identifiable {
    let episode: Episode
    let minutes: Int
    let speed: Double
    var id: String { episode.id }

    static func estimate(_ ep: Episode, durationMs: Int, positionMs: Int, played: Bool,
                         rate: Double, budget: Int) -> TimeBudgetResult? {
        guard !played, !ep.isLive, durationMs > max(0, positionMs) else { return nil }
        let speed = ep.isMusic ? 1 : rate
        guard speed.isFinite, speed > 0 else { return nil }
        let seconds = ceil(Double(durationMs - max(0, positionMs)) / (1000 * speed))
        guard seconds <= Double(budget) * 60 else { return nil }
        return TimeBudgetResult(episode: ep, minutes: Int(ceil(seconds / 60)), speed: speed)
    }
}

struct TimeBudgetButton: View {
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            Label("按剩余时间筛选", systemImage: "clock")
        }
        .buttonStyle(.bordered).padding(.vertical, 5)
        .accessibilityIdentifier("fit.open")
        .sheet(isPresented: $open) { TimeBudgetSheet() }
    }
}

private struct TimeBudgetSheet: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var player: PlayerController
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 18
    @State private var offline = false

    private var results: [TimeBudgetResult] {
        let history = Dictionary(env.history.history.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let files = env.downloads.downloads
        var items = env.inbox.episodes + env.history.history.map(\.episode)
        items += player.userQueue
        items += files.map(\.episode)
        var seen = Set<String>()
        let local = Set(files.compactMap { file -> String? in
            guard offline, let attrs = try? FileManager.default.attributesOfItem(atPath: file.localPath),
                  attrs[.type] as? FileAttributeType == .typeRegular,
                  (attrs[.size] as? NSNumber)?.int64Value ?? 0 > 0 else { return nil }
            return file.id
        })
        return items.compactMap { ep in
            guard seen.insert(ep.id).inserted, !offline || local.contains(ep.id) else { return nil }
            let row = history[ep.id]
            let point = row == nil && !env.history.resumePoints.isEmpty ? env.history.resumePoints[ResumePoint.key(ep.id)] : nil
            let current = player.current?.id == ep.id
            let position = current ? player.positionMs : row?.positionMs ?? point?.positionMs ?? 0
            let known = row?.durationMs ?? point?.durationMs ?? 0
            let length = current && player.durationMs > 0 ? player.durationMs : known
            let fallback = min(max(0, ep.durationSec), Int.max/1000) * 1000
            return TimeBudgetResult.estimate(ep, durationMs: length > 0 ? length : fallback, positionMs: position,
                                             played: row?.played == true, rate: player.speed, budget: minutes)
        }.sorted { $0.minutes < $1.minutes }
    }

    var body: some View {
        let matches = results
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("按剩余时间筛选").font(.headline)
                Spacer()
                Button("清除筛选") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Stepper(value: $minutes, in: 1...180) {
                HStack { Text("我有"); Text(String(minutes)).bold().monospacedDigit(); Text("分钟") }
            }
            Slider(value: Binding(get: { Double(minutes) }, set: { minutes = Int($0) }), in: 1...180, step: 1)
            Toggle("只看离线", isOn: $offline).accessibilityIdentifier("fit.offline")
            HStack {
                Text("能听完")
                Text(String(matches.count)).bold()
                Spacer()
                Text(String(format: "%g×", player.speed))
            }.foregroundStyle(.secondary)
            if matches.isEmpty { Text("没有能听完的单集，试着延长时间").foregroundStyle(.secondary) }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(matches) { match in
                        Button {
                            if player.current?.id != match.id || !player.isPlaying { player.playOrToggle(match.episode) }
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(match.episode.title).font(.headline).multilineTextAlignment(.leading)
                                Text(match.episode.podcastTitle).font(.caption).foregroundStyle(.secondary)
                                HStack(spacing: 4) {
                                    Text("预计还需")
                                    Text(String(match.minutes))
                                    Text("分钟")
                                    Text(String(format: " · %g×", match.speed))
                                }.font(.callout).foregroundStyle(Color.accentColor)
                            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("fit.item." + match.id)
                        Divider()
                    }
                }
            }
        }
        .padding(20)
        #if os(macOS)
        .frame(width: 470, height: 570)
        .neutralInitialFocus()
        #endif
    }
}
