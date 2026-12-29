import Foundation
import Combine
import CryptoKit

struct NavRoute: RawRepresentable, Codable, Hashable, Identifiable {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    init(_ value: String) { rawValue = value }
    var id: String { rawValue }
    static let discover = Self("discover"), inbox = Self("inbox"), library = Self("library")
    static let music = Self("music"), radio = Self("radio"), settings = Self("settings")
    static let classic: [Self] = [.discover, .inbox, .library]
    static let builtins = classic + [.music, .radio, Self("subscriptions"), Self("history"),
                                     Self("queue"), Self("downloads"), Self("notes"), Self("bilibili")]
    static func channel(_ id: String) -> Self {
        // RSS 导入的 id 可能是带凭据的 URL，布局中只保留不可逆的本地查找键。
        Self("channel:" + SHA256.hash(data: Data(id.utf8)).map { String(format: "%02x", $0) }.joined())
    }
    var module: String {
        if id.hasPrefix("playlist:") { return "music" }
        if id.hasPrefix("channel:") { return "subscriptions" }
        return id
    }
    var validObject: Bool {
        id.wholeMatch(of: #/channel:[0-9a-f]{64}/#) != nil ||
        (id.hasPrefix("playlist:") && UUID(uuidString: String(id.dropFirst(9))) != nil)
    }
}

struct NavScene: Codable, Equatable {
    var items: [NavRoute]
    var home: NavRoute
    var musicLanding = "last"

    mutating func repair(_ permits: (NavRoute) -> Bool) {
        var seen = Set<NavRoute>()
        items = Array(items.filter { permits($0) && seen.insert($0).inserted }.prefix(5))
        if items.isEmpty { items = [.library] }
        if !items.contains(home) { home = items[0] }
        if !["online", "local", "mine", "last"].contains(musicLanding) { musicLanding = "last" }
    }
    mutating func add(_ item: NavRoute, replacing old: NavRoute? = nil) {
        guard !items.contains(item) else { return }
        if items.count < 5 { items.append(item) }
        else if let old, let i = items.firstIndex(of: old) {
            items[i] = item
            if home == old { home = item }
        }
    }
    mutating func remove(_ item: NavRoute) {
        guard items.count > 1 else { return }
        items.removeAll { $0 == item }
        if home == item { home = items[0] }
    }
    mutating func move(_ item: NavRoute, to destination: Int) {
        guard let from = items.firstIndex(of: item), items.indices.contains(destination) else { return }
        items.insert(items.remove(at: from), at: destination)
    }
}

struct NavigationLayout: Codable, Equatable {
    static let names = ["daily", "commute", "sleep"]
    var schemaVersion = 1
    var defaultsVersion: Int? = 2
    var revision = 0
    var activeScene = "daily"
    var scenes: [String: NavScene] = [:]
    var disabled: Set<String> = []
    #if os(iOS)
    static let classic: [NavRoute] = [.discover, .radio, .inbox, .library, .settings]
    #else
    static let classic = NavRoute.classic
    #endif
    init() {
        scenes["daily"] = NavScene(items: Self.classic, home: .discover)
        scenes["commute"] = NavScene(items: [.discover, .inbox, .music, .library], home: .discover)
        scenes["sleep"] = NavScene(items: [NavRoute("downloads"), .music], home: NavRoute("downloads"))
    }
    var scene: NavScene {
        get { scenes[activeScene] ?? NavScene(items: Self.classic, home: .discover) }
        set { scenes[activeScene] = newValue }
    }
    func permits(_ target: NavRoute) -> Bool {
        return (Self.classic.contains(target) || NavRoute.builtins.contains(target) || target.validObject)
            && !disabled.contains(target.module)
    }
    mutating func repair() {
        disabled.formIntersection(["radio", "music", "bilibili"])
        if !Self.names.contains(activeScene) { activeScene = "daily" }
        let defaults = NavigationLayout()
        if (defaultsVersion ?? 1) < 2 {
            let old = NavScene(items: [.inbox, NavRoute("downloads"), .music, .library], home: .inbox)
            if scenes["commute"] == old { scenes["commute"] = defaults.scenes["commute"] }
            defaultsVersion = 2
        }
        scenes = scenes.filter { Self.names.contains($0.key) }
        for name in Self.names {
            var value = scenes[name] ?? defaults.scenes[name]!
            value.repair(permits)
            scenes[name] = value
        }
    }
}

@MainActor final class NavigationStore: ObservableObject {
    static let shared = NavigationStore(folder: AppSupport.dir.appendingPathComponent("navigation", isDirectory: true))
    enum Problem: Error { case newer, recovered, damaged, conflict, write }
    private let folder: URL
    private var current: URL { folder.appendingPathComponent("layout.json") }
    private var previous: URL { folder.appendingPathComponent("previous.json") }
    @Published private(set) var value = NavigationLayout()
    @Published private(set) var problem: Problem?
    let removedFromScenes = PassthroughSubject<[String], Never>()
    private var pageByScene: [String: Int] = [:]
    private var lastPages: [String: Int] = [:]
    private var lastFile: URL { folder.appendingPathComponent("last.json") }

    init(folder: URL) {
        self.folder = folder
        reload()
        if let data = try? Data(contentsOf: lastFile) {
            lastPages = (try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:]
        }
    }
    func reload() {
        problem = nil
        var fresh = NavigationLayout()
        for file in [current, previous] where FileManager.default.fileExists(atPath: file.path) {
            guard let data = try? Data(contentsOf: file) else { problem = .damaged; continue }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let version = json["schemaVersion"] as? Int, version > 1 {
                problem = .newer
                break
            }
            guard var decoded = try? JSONDecoder().decode(NavigationLayout.self, from: data),
                  decoded.schemaVersion == 1, (0..<Int.max).contains(decoded.revision) else {
                problem = .damaged
                continue
            }
            decoded.repair()
            fresh = decoded
            if file == previous { problem = .recovered }
            break
        }
        value = fresh
    }

    func commit(_ draft: NavigationLayout, reset: Bool = false) throws {
        if !reset && problem == .newer { throw Problem.newer }
        guard draft.revision == value.revision, value.revision < Int.max - 1 else { throw Problem.conflict }
        var next = reset ? NavigationLayout() : draft
        if reset { next.disabled = value.disabled }
        next.revision = value.revision + 1
        next.repair()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            AppSupport.excludeFromBackup(folder)
            let encoder = JSONEncoder()
            try encoder.encode(value).write(to: previous, options: .atomic)
            try encoder.encode(next).write(to: current, options: .atomic)
        } catch { throw Problem.write }
        if reset || next.activeScene != value.activeScene || next.scene.musicLanding != value.scene.musicLanding {
            pageByScene.removeAll()
        }
        problem = nil
        value = next
    }

    func removed(_ targets: Set<NavRoute>) {
        guard !targets.isEmpty else { return }
        var next = value
        for name in NavigationLayout.names {
            next.scenes[name]?.repair { !targets.contains($0) }
        }
        if next != value {
            let affected = NavigationLayout.names.filter { next.scenes[$0] != value.scenes[$0] }
            do {
                try commit(next)
                removedFromScenes.send(affected)
            } catch { problem = .write }
        }
    }

    func musicPage() -> Int {
        let key = value.activeScene
        if let page = pageByScene[key] { return page }
        let last = lastPages[key] ?? 0
        return ["online","local","mine"].firstIndex(of: value.scene.musicLanding) ?? ((0...2).contains(last) ? last : 0)
    }
    func remember(_ page: Int, scene: String) {
        guard scene == value.activeScene, (0...2).contains(page) else { return }
        pageByScene[scene] = page
        guard lastPages[scene] != page else { return }
        var next = lastPages
        next[scene] = page
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            AppSupport.excludeFromBackup(folder)
            try JSONEncoder().encode(next).write(to: lastFile, options: .atomic)
            lastPages = next
        } catch { return }
    }
}
