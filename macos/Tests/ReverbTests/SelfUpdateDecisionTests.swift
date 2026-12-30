import XCTest
@testable import Reverb

final class SelfUpdateDecisionTests: XCTestCase {
    @MainActor
    private func withUpdater(_ body: (SelfUpdate, UserDefaults) -> Void) throws {
        let suite = "Reverb.UpdateTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        body(SelfUpdate(defaults: defaults), defaults)
    }

    @MainActor
    func testOldDeliveryMarkerCannotClaimInstallation() async throws {
        try withUpdater { updater, defaults in
            defaults.set("1.2.3", forKey: "update_installed_tag")
            for manual in [false, true] {
                XCTAssertEqual(updater.decision(remote: "1.2.3", local: "1.2.0", manual: manual), .available)
                XCTAssertEqual(updater.decision(remote: "1.2.3", local: "1.2.3", manual: manual), .current)
                XCTAssertEqual(updater.decision(remote: "1.2.3", local: "1.2.4", manual: manual), .current)
            }
        }
    }

    @MainActor
    func testSuccessfulOpenSilencesOnlyAutomaticChecksForThatTag() async throws {
        try withUpdater { updater, defaults in
            let file = URL(fileURLWithPath: "/tmp/Reverb-test.dmg")
            for (local, tag, next) in [("1.2.0", "1.2.3", "1.2.4"), ("1.1.1", "1.1.1.1", "1.1.1.2")] {
                let release = SelfUpdate.Release(tag: tag, urls: [], size: 1, sha256: nil)
                var exits = 0
                updater.deliverInstall(release, file, open: { $0 == file }, terminate: {
                    XCTAssertEqual(defaults.string(forKey: "update_opened_tag"), tag)
                    exits += 1
                })
                XCTAssertEqual(exits, 1)
                XCTAssertNil(defaults.string(forKey: "update_installed_tag"))
                XCTAssertEqual(updater.decision(remote: tag, local: local, manual: false), .silent)
                XCTAssertEqual(updater.decision(remote: tag, local: local, manual: true), .available)
                XCTAssertEqual(updater.decision(remote: next, local: local, manual: false), .available)
            }
        }
    }

    @MainActor
    func testFailedOpenAllowsRetryWithoutExiting() async throws {
        try withUpdater { updater, defaults in
            let release = SelfUpdate.Release(tag: "1.2.3", urls: [], size: 1, sha256: nil)
            updater.deliverInstall(release, URL(fileURLWithPath: "/tmp/Reverb-test.dmg"),
                                   open: { _ in false }, terminate: { XCTFail("打开失败时不能退出") })
            XCTAssertEqual(updater.state, .openFailed)
            XCTAssertNil(defaults.string(forKey: "update_opened_tag"))
            XCTAssertNil(defaults.string(forKey: "update_installed_tag"))
            XCTAssertEqual(updater.decision(remote: release.tag, local: "1.2.0", manual: false), .available)
            XCTAssertEqual(updater.decision(remote: release.tag, local: "1.2.0", manual: true), .available)
        }
    }

    @MainActor
    func testDismissDoesNotBlockExplicitCheck() async throws {
        try withUpdater { updater, _ in
            let release = SelfUpdate.Release(tag: "1.2.3", urls: [], size: 1, sha256: nil)
            updater.dismiss(release)
            XCTAssertEqual(updater.decision(remote: release.tag, local: "1.2.0", manual: false), .silent)
            XCTAssertEqual(updater.decision(remote: release.tag, local: "1.2.0", manual: true), .available)
            XCTAssertEqual(updater.decision(remote: "1.2.4", local: "1.2.0", manual: false), .available)
        }
    }
}
