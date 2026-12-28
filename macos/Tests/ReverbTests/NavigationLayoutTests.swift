import XCTest
@testable import Reverb

final class NavigationLayoutTests: XCTestCase {
    func testCommuteUpgradesOnlyOriginalDefaultOnce() throws {
        var layout = NavigationLayout()
        layout.activeScene = "commute"
        let expected = NavScene(items: [.discover, .inbox, .music, .library], home: .discover)
        let old = NavScene(items: [.inbox, NavRoute("downloads"), .music, .library], home: .inbox)
        XCTAssertEqual(layout.scene, expected)
        func restored(_ scene: NavScene, legacy: Bool = true) throws -> NavigationLayout {
            var saved = layout
            saved.scene = scene
            if legacy { saved.defaultsVersion = nil }
            var loaded = try JSONDecoder().decode(NavigationLayout.self, from: JSONEncoder().encode(saved))
            loaded.repair()
            return loaded
        }
        XCTAssertEqual(try restored(old).scene, expected)
        XCTAssertEqual(try restored(old, legacy: false).scene, old)
        for custom in [NavScene(items: old.items, home: .music),
                       NavScene(items: old.items, home: .inbox, musicLanding: "mine"),
                       NavScene(items: [.music, .library], home: .music)] {
            XCTAssertEqual(try restored(custom).scene, custom)
        }
        layout.disabled = ["music"]
        XCTAssertEqual(try restored(old).scene.items, [.discover, .inbox, .library])
    }

    func testRetryRequiresOriginalPersistedPlaylist() throws {
        var saved = MusicCollection(legacy: ["A": ["song"]])
        saved.reconcileIDs()
        let id = try XCTUnwrap(saved.listIDs?["A"])
        let route = NavRoute("playlist:" + id)
        var empty = MusicCollection()
        XCTAssertFalse(empty.recover(route, from: nil))
        XCTAssertFalse(empty.recover(route, from: MusicCollection(legacy: ["A": ["new"]])))
        XCTAssertTrue(empty.lists.isEmpty)
        XCTAssertTrue(saved.rename("A", to: "B"))
        XCTAssertTrue(empty.recover(route, from: saved))
        XCTAssertEqual(empty.name(for: route), "B")
    }

    func testStableIDsAndRecreation() throws {
        var shelf = MusicCollection(legacy: ["A": ["song"], "*": ["other"]])
        shelf.reconcileIDs()
        let id = try XCTUnwrap(shelf.listIDs?["A"])
        XCTAssertNil(shelf.listIDs?["*"])
        XCTAssertTrue(shelf.rename("A", to: "B"))
        let route = NavRoute("playlist:" + id)
        XCTAssertEqual(shelf.name(for: route), "B")
        shelf.lists["B"] = nil
        shelf.reconcileIDs()
        shelf.lists["B"] = ["other"]
        shelf.reconcileIDs()
        XCTAssertNil(shelf.name(for: route))
        XCTAssertNotEqual(shelf.listIDs?["B"], id)
    }

    func testDisableAcrossScenesAndReenable() {
        var layout = NavigationLayout()
        let pin = NavRoute("playlist:" + UUID().uuidString)
        layout.scene = NavScene(items: [pin, .music], home: pin)
        layout.disabled.insert("music")
        layout.repair()
        XCTAssertEqual(layout.scene.items, [.library])
        XCTAssertFalse(layout.scenes.values.contains { $0.items.contains(.music) })
        layout.disabled.remove("music")
        layout.repair()
        XCTAssertEqual(layout.scene.home, .library)
        XCTAssertTrue(layout.permits(pin))
    }

    @MainActor func testRemovingPinnedObjectAcrossScenesAndResetKeepingModules() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = NavigationStore(folder: dir)
        let pin = NavRoute.channel("test")
        var draft = store.value
        draft.disabled.insert("bilibili")
        draft.scenes["daily"] = NavScene(items: [pin], home: pin)
        draft.scenes["commute"] = NavScene(items: [.inbox, pin, .music], home: pin)
        try store.commit(draft)
        var notices: [[String]] = []
        let observer = store.removedFromScenes.sink { notices.append($0) }
        store.removed([pin])
        store.removed([pin])
        observer.cancel()
        XCTAssertEqual(notices, [["daily", "commute"]])
        store.reload()
        XCTAssertEqual(store.value.scene.items, [.library])
        XCTAssertEqual(store.value.scenes["commute"]?.home, .inbox)
        XCTAssertEqual(store.value.scenes["commute"]?.items, [.inbox, .music])
        try store.commit(store.value, reset: true)
        XCTAssertEqual(store.value.scene.items, NavigationLayout.classic)
        XCTAssertFalse(store.value.permits(NavRoute("bilibili")))
    }

    func testRepair() throws {
        var layout = NavigationLayout()
        let secret = "https://user:pass@host/feed"
        layout.scene = NavScene(items: [.music, .music, NavRoute(secret), .inbox, .radio, .discover, .library, NavRoute("notes")], home: NavRoute(secret))
        layout.repair()
        XCTAssertEqual(layout.scene.items, [.music, .inbox, .radio, .discover, .library])
        XCTAssertEqual(layout.scene.home, .music)
        let object = NavRoute.channel(secret)
        XCTAssertTrue(object.validObject)
        XCTAssertFalse(object.id.contains("host"))
        layout.scene.add(object)
        XCTAssertFalse(layout.scene.items.contains(object))
        layout.scene.add(object, replacing: .music)
        XCTAssertEqual(layout.scene.home, object)
        layout.scene.move(object, to: 4)
        XCTAssertEqual(layout.scene.items.last, object)
        layout.scene.remove(object)
        XCTAssertEqual(layout.scene.home, .inbox)
        layout.scene.items = [.music]
        layout.scene.remove(.music)
        XCTAssertEqual(layout.scene.items, [.music])
        layout.disabled.insert("music")
        layout.repair()
        XCTAssertEqual(layout.scene.items, [.library])
        XCTAssertFalse(layout.scenes["sleep"]!.items.contains(.music))
        let stored = String(decoding: try JSONEncoder().encode(layout), as: UTF8.self)
        XCTAssertTrue(stored.contains(#""home":"library""#))
    }

    @MainActor func testSaveRecoveryAndConflict() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = NavigationStore(folder: dir)
        var draft = store.value
        draft.activeScene = "sleep"
        draft.scene.musicLanding = "mine"
        try store.commit(draft)
        XCTAssertEqual(store.musicPage(), 2)
        store.remember(1, scene: "sleep")
        XCTAssertEqual(store.musicPage(), 1)
        XCTAssertThrowsError(try store.commit(draft))
        let loaded = NavigationStore(folder: dir)
        XCTAssertEqual(loaded.musicPage(), 2)
        try loaded.commit(loaded.value)
        let file = dir.appendingPathComponent("layout.json")
        try Data([0]).write(to: file)
        loaded.reload()
        XCTAssertEqual(loaded.problem, .recovered)
        XCTAssertEqual(loaded.value.activeScene, "sleep")
        try Data(#"{"schemaVersion":88}"#.utf8).write(to: file)
        loaded.reload()
        XCTAssertEqual(loaded.problem, .newer)
        XCTAssertThrowsError(try loaded.commit(loaded.value))
        let blocked = NavigationStore(folder: file)
        XCTAssertThrowsError(try blocked.commit(draftWithInitialRevision()))
        XCTAssertEqual(blocked.value.revision, 0)
    }
    private func draftWithInitialRevision() -> NavigationLayout { NavigationLayout() }
}
