import XCTest
@testable import Reverb

final class AudioLoadFailureTests: XCTestCase {
    func testTransportCauseSurvivesPlayerWrapping() {
        let wrapped = NSError(domain: "AVFoundationErrorDomain", code: -11800,
                              userInfo: [NSUnderlyingErrorKey: URLError(.notConnectedToInternet)])
        XCTAssertEqual(AudioLoadFailure(wrapped), .offline)
        XCTAssertEqual(AudioLoadFailure(URLError(.networkConnectionLost)), .offline)
        XCTAssertEqual(AudioLoadFailure(URLError(.cannotConnectToHost)), .unreachable)
        XCTAssertEqual(AudioLoadFailure(URLError(.timedOut)), .timeout)
        XCTAssertEqual(AudioLoadFailure(URLError(.badURL)), .unsupported)
    }

    func testMissingOrUnrelatedCauseDoesNotClaimOffline() {
        XCTAssertEqual(AudioLoadFailure(nil), .unknown)
        XCTAssertEqual(AudioLoadFailure(NSError(domain: "decoder", code: NSURLErrorNotConnectedToInternet)), .unknown)
        XCTAssertEqual(AudioLoadFailure(URLError(.cancelled)), .unknown)
    }
}
