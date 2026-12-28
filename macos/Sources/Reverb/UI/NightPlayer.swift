import SwiftUI

struct NightPlayer: View {
    @EnvironmentObject private var player: PlayerController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    private let amber = Color(red: 0.93, green: 0.77, blue: 0.55)

    var body: some View {
        let end = player.sleepEndOfEpisode
        let remaining = player.sleepRemainingMs
        let active = end || remaining > 0
        ZStack {
            Color(red: 0.048, green: 0.045, blue: 0.04).ignoresSafeArea()
                .onTapGesture { dismiss() }.accessibilityHidden(true)
            ViewThatFits(in: .vertical) {
                controls(end, remaining, active)
                ScrollView { controls(end, remaining, active) }
            }
        }
        .foregroundStyle(amber).tint(amber)
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(width: 440, height: 470)
        .neutralInitialFocus()
        #endif
        .onAppear { player.refreshSleep() }
        .onChange(of: phase) { state in if state == .active { player.refreshSleep() } }
    }

    private func controls(_ end: Bool, _ remaining: Int, _ active: Bool) -> some View {
        VStack(spacing: 24) {
            Group {
                if end { Text("本集结束").font(.title) }
                else if remaining > 0 {
                    Text(String(format: "%02d:%02d", remaining / 60000, remaining / 1000 % 60))
                        .font(.system(size: 62, weight: .light, design: .rounded)).monospacedDigit()
                        .accessibilityIdentifier("night.clock")
                } else { Text("已停止").font(.title) }
            }
            if active {
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 32)).frame(width: 82, height: 82)
                        .background(amber.opacity(0.14), in: Circle()).contentShape(Circle())
                }
                .accessibilityLabel(player.isPlaying ? Text("暂停播放") : Text("继续播放"))
                .accessibilityIdentifier("night.play")
                HStack(spacing: 24) {
                    if player.current?.isLive == false {
                        Button { player.seek(toMs: max(0, player.positionMs - 10000)) } label: {
                            Text("回听 10 秒").frame(minHeight: 48)
                        }.accessibilityIdentifier("night.back")
                    }
                    if !end {
                        Button { player.extendSleep() } label: {
                            Text("加 5 分钟").frame(minHeight: 48)
                        }.accessibilityIdentifier("night.add")
                    }
                }
            }
            Button { dismiss() } label: {
                Text("退出夜间播放").font(.callout).frame(minHeight: 48)
            }.accessibilityIdentifier("night.exit").keyboardShortcut(.cancelAction)
        }
        .buttonStyle(.plain).padding(20).fixedSize(horizontal: false, vertical: true)
    }
}
