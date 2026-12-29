import XCTest
import SwiftUI
import Vision
@testable import Reverb

final class SharePosterTests: XCTestCase {
    func testTextCreditIsOptionalAndIndependentOfPublicLink() {
        let caption = "夜航船\nhttps://podcasts.apple.com/podcast/id123"
        XCTAssertEqual(ShareCredit.text(caption, branded: false), caption)
        let credit = NSLocalizedString("来自余音 · Reverb", comment: "")
        XCTAssertEqual(ShareCredit.text(caption, branded: true), caption + "\n\n" + credit + "\nhttps://cxyxl.cn/reverb/")
    }

    @MainActor
    func testExportedPNGs() throws {
        func check(_ name: String, _ enabled: Bool, _ poster: some View) throws {
            let file = try XCTUnwrap(renderPNG(poster.dynamicTypeSize(.medium), scale: 3))
            defer { try? FileManager.default.removeItem(at: file) }
            let request = VNDetectBarcodesRequest()
            request.symbologies = [.qr]
            try VNImageRequestHandler(url: file).perform([request])
            let codes = try XCTUnwrap(request.results)
            XCTAssertEqual(codes.compactMap(\.payloadStringValue), enabled ? ["https://cxyxl.cn/reverb/"] : [], name)
            if let box = codes.first?.boundingBox {
                XCTAssertGreaterThan(box.midX, 0.7, name)
                XCTAssertLessThan(box.midY, 0.3, name)
            }
        }
        let ep = Episode(id: "a", title: "夜航船", description: "", audioUrl: "", artworkUrl: "", podcastTitle: "城市的另一面")
        let podcast = Podcast(id: "1", title: ep.podcastTitle, author: "", artworkUrl: "", feedUrl: "https://private.example/?token=a", description: "沿着河岸听风，穿过小巷听雨。")
        let stamps = ["静", "燃", "听", "暖", "思", "悟"].enumerated().map { n, seal in
            Stamp(episodeId: String(n), seal: seal, title: ep.title, podcastTitle: podcast.title,
                  createdAt: 1786000000 + Double(n) * 172800)
        }
        let book = StampCalendar(stamps)
        for enabled in [true, false] {
            try check("channel", enabled, ChannelShareCard(podcast: podcast, branded: enabled))
            try check("footprint", enabled, FootprintPoster(stamps: stamps, branded: enabled))
            try check("moment", enabled, SoundPostcardFace(moment: SoundMoment(ep: ep, ms: 80000),
                artwork: nil, words: "风穿过桥洞，有点像一声很长的告别。", link: nil, branded: enabled))
            try check("month", enabled, StampMonthPoster(book: book, month: 202608, title: "2026 · 08", branded: enabled))
        }
    }
}
