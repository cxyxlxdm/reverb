import AppKit
import SwiftUI

// A real NSHostingView is required for the native pickers, scrolling and images.
// Only the app's content area is captured, with its macOS toolbar excluded.
@main @MainActor
enum Reference {
    static func main() throws {
        let vars = ProcessInfo.processInfo.environment
        precondition(vars["GITHUB_ACTIONS"] == "true" && vars["REVERB_RUNNER_KIND"] == "github-hosted")
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.appearance = NSAppearance(named: .aqua)
        app.finishLaunching()
        let env = AppEnvironment()
        let out = URL(fileURLWithPath: CommandLine.arguments[1])
        precondition(env.subscriptions.subscriptions.isEmpty && env.history.history.isEmpty)
        func capture<V: View>(_ name: String, _ page: V, _ width: Int, _ height: Int) throws {
            NSLog("Rendering %@", name)
            let root = page
                .environmentObject(env).environmentObject(env.player).environmentObject(env.settings)
                .environmentObject(env.downloads).environmentObject(env.downloadManager)
                .environmentObject(env.listenStats)
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .frame(width: CGFloat(width), height: CGFloat(height))
                .background(Color(nsColor: .windowBackgroundColor))
            let view = NSHostingView(rootView: root)
            let rect = NSRect(x: 0, y: 0, width: width, height: height)
            let window = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = view
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.45))
            view.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let png = bitmap.representation(using: .png, properties: [:])!
            precondition(png.count > 2500, "Empty capture " + name)
            try png.write(to: out.appendingPathComponent(name + ".png"))
            print(name, bitmap.pixelsWide, bitmap.pixelsHigh, png.count)
            window.orderOut(nil)
        }
        func episode(_ i: Int, _ title: String, _ duration: Int, _ show: String) -> Episode {
            let url = "https://example.invalid/\(i).wav"
            return Episode(id: url, title: title, description: "", audioUrl: url, artworkUrl: "",
                           podcastTitle: show, durationSec: duration, feedUrl: "https://example.invalid/sample")
        }
        let feed = Podcast(id: "sample", title: "余音手记", author: "", artworkUrl: "",
                           feedUrl: "https://example.invalid/sample")
        for (os, width, height) in [("linux", 1240, 808), ("windows", 994, 638)] {
            try capture(os + "-stats-empty", ListenStatsView(), width, height)
            try capture(os + "-inbox-empty", InboxView(onDiscover: {}), width, height)
            try capture(os + "-stamps-empty", FootprintView(), width, height)
            for (name, section) in [("subscriptions", LibraryView.Section.subscriptions), ("favorites", .favorites),
                                    ("downloads", .downloads), ("recent", .history), ("notes", .notes)] {
                try capture(os + "-" + name + "-empty",
                            LibrarySectionPage(segment: section, historyRange: .constant(.all)), width-209, height)
            }
        }
        env.subscriptions.addAll([feed])
        env.inbox.fixture([], [feed])
        try capture("inbox-unavailable", InboxView(onDiscover: {}), 1240, 808)
        env.listenStats.merge([("岛屿来信",7200000),("声音日记",3600000),("城市漫游",1800000),("",60000)]
            .enumerated().map { index, row in
                ChannelListen(key: String(index), title: row.0, artworkUrl: "", feedUrl: "", perDevice: ["fixture":row.1])
            })
        env.player.setSpeed(1.5)
        env.inbox.fixture([episode(0, "春天的第一封信", 360, "窗边闲谈"), episode(1, "雨声里的老书店", 540, "城市漫游"),
                           episode(2, "早班电车上的十分钟", 900, "岛屿来信"), episode(3, "沿着海岸，听风穿过松林", 1200, "岛屿来信"),
                           episode(4, "海边的日落", 1620, "声音日记")], [feed])
        try capture("fit-time", referenceBudget(), 470, 570)
        let names = ["清晨的街道", "听一场雨", "山谷里的回声", "夜晚的风"]
        let items = (0..<64).map { i -> Episode in
            var e = episode(i, i < 4 ? names[i] : "收听笔记 \(i+1)", 1080+i*300, feed.title)
            e.pubDate = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: 1787616000-Double(i)*86400))
            return e
        }
        env.inbox.fixture(items, [feed])
        env.favorites.addAll(Array(items.prefix(4)))
        for i in [3,2,1] { env.downloads.add(items[i], localPath: "/nonexistent") }
        for i in [0,1,3,2] { env.history.record(items[i], at: Date().timeIntervalSince1970) }
        for (os, width, height) in [("linux", 1240, 808), ("windows", 994, 638)] {
            try capture(os + "-stats-channel", ListenStatsView(), width, height)
            try capture(os + "-list-inbox", InboxView(onDiscover: {}), width, height)
            for (name, section) in [("favorites", LibraryView.Section.favorites), ("downloads", .downloads), ("recent", .history)] {
                try capture(os + "-list-" + name,
                            LibrarySectionPage(segment: section, historyRange: .constant(.all)), width-209, height)
            }
        }
        // Same illustrative metadata as preview/catalog.js, without fetching media.
        let videos = [("海风从哪里来？沿着潮汐散步", "海岸观察室"), ("声音日记 · 一场山间的雨", "林间电台"),
                      ("沿河漫游，黄昏的街角", "慢速城市"), ("寻访旧城里的手艺人", "风物志"),
                      ("在家搭一间小小的录音室", "轻舟工作室")].enumerated().map { i, row in
            episode(100+i, row.0, 1300+93*i, row.1)
        }
        for (i, row) in [("天亮前的车站", "星野来信"), ("松针与露水", "云层之间"), ("午后慢行", "湖畔三重奏")].enumerated().reversed() {
            MusicShelf.shared.record(Episode(id: "netease-track:\(100+i)", title: row.0, description: "",
                audioUrl: "netease://track/\(100+i)", artworkUrl: "", podcastTitle: row.1, durationSec: 192+7*i))
        }
        try capture("bili-sms", BilibiliFollowSheet(offlineVideos: videos, sms: true), 420, 440)
        for (os, width, height) in [("linux", 1240, 808), ("windows", 994, 638)] {
            try capture(os + "-bilibili", BilibiliFollowSheet(offlineVideos: videos), width-209, height)
            try capture(os + "-music-home", MusicLibraryView().environment(\.columnActive, false), width-209, height)
        }
        try capture("privacy", PrivacyConsentView(), 610, 720)
        try capture("preferences", SettingsView(), 520, 680)
        try capture("about", AboutView(), 520, 680)
    }
}
