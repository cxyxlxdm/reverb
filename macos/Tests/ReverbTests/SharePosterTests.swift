import XCTest
import SwiftUI
import Vision
@testable import Reverb

final class SharePosterTests: XCTestCase {
    func testMusicShareAndLyrics() {
        func caption(_ key: String, _ audio: String) -> String {
            MusicShare(Episode(id: key, title: "Demo", description: "", audioUrl: audio,
                               artworkUrl: "", podcastTitle: "QA")).caption
        }
        XCTAssertEqual(caption("local-music:secret.wav", "file:///private/secret.wav"), "Demo — QA")
        XCTAssertEqual(caption("netease-track:42", "netease://track/42"), "Demo — QA\nhttps://music.163.com/song?id=42")
        XCTAssertEqual(caption("netease-track:42", "netease://track/43"), "Demo — QA")
        XCTAssertEqual(caption("audius-track:a9", "https://api.audius.co/v1/tracks/a9/stream"),
                       "Demo — QA\nhttps://audius.co/embed/track/a9")
        let fixture = ["lyric": "[00:04.20]B\n[00:01]A"]
        XCTAssertEqual(LocalMusic.lyrics(NeteaseSource.lyricText(["lrc": fixture])).map(\.0), [1000, 4200])
        for key in ["uncollected", "nolyric"] {
            XCTAssertEqual(NeteaseSource.lyricText([key: true, "lrc": fixture]), "")
        }
    }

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
            if name == "channel" || name == "moment" {
                // 即使图片资源丢失，二维码仍可识别。单独检查上半区是否有「山水回声」的橙色日轮。
                let bitmap = try XCTUnwrap(NSBitmapImageRep(data: Data(contentsOf: file)))
                var sun = 0
                for y in stride(from: 0, to: bitmap.pixelsHigh / 2, by: 16) {
                    for x in stride(from: bitmap.pixelsWide / 3, to: bitmap.pixelsWide * 2 / 3, by: 16) {
                        guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                        if color.redComponent > 0.9 && (0.55...0.85).contains(color.greenComponent)
                            && color.blueComponent < 0.55 { sun += 1 }
                    }
                }
                XCTAssertGreaterThan(sun, 10, name)
            }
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
            let excerpt = MusicShare(ep, excerpt: ["A", "file:///private/a", "B", "A"])
            XCTAssertEqual(excerpt.caption, "A\nB\nA\n夜航船 — 城市的另一面")
            try check("lyrics", enabled, LyricPoster(song: excerpt, artwork: nil, branded: enabled))
            try check("music", enabled, MusicPoster(song: MusicShare(ep), artwork: nil, branded: enabled))
            try check("month", enabled, StampMonthPoster(book: book, month: 202608, title: "2026 · 08", branded: enabled))
        }
    }
}
