import XCTest
@testable import Reverb

final class PostcardTests: XCTestCase {
    func testArtworkPrefersEpisodeThenMatchingChannel() {
        let ep = Episode(id: "a", title: "a", description: "", audioUrl: "", artworkUrl: "episode", podcastTitle: "b", feedUrl: "rss")
        let p = Podcast(id: "123", title: "b", author: "", artworkUrl: "channel", feedUrl: ep.feedUrl)
        let channel = CoverArt.channel(for: ep, in: [p])
        XCTAssertEqual(CoverArt.sources(ep.artworkUrl, channel: channel), ["episode", "channel"])
        XCTAssertEqual(CoverArt.sources("  ", channel: channel), ["channel"])
        XCTAssertEqual(CoverArt.sources(channel, channel: channel), ["channel"])
        XCTAssertEqual(CoverArt.sources(""), [])
    }

    func testOptInLinkOnlyForPublicCatalog() {
        let ep = Episode(id: "a", title: "a", description: "", audioUrl: "https://a.example/a", artworkUrl: "", podcastTitle: "b", feedUrl: "https://a.example/rss")
        var p = Podcast(id: "123", title: "b", author: "", artworkUrl: "", feedUrl: ep.feedUrl)
        let card = SoundMoment(ep: ep, ms: 123)
        XCTAssertEqual(card.link([p]) { _ in false }, "https://podcasts.apple.com/podcast/id123")
        XCTAssertNil(card.link([p]) { _ in true })
        p.isPaid = true
        XCTAssertNil(card.link([p]) { _ in false })
        p.isPaid = false
        p.id = ep.feedUrl
        XCTAssertNil(card.link([p]) { _ in false })
        XCTAssertEqual(SoundMoment.clean("a https://private.example/a?q=1\n b"), "a b")
    }
}
