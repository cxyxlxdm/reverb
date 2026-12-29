import SwiftUI
import CoreImage

/// 只保留展示字段。链接从校验过的歌曲 ID 生成，绝不透传播放地址。
struct MusicShare: Identifiable {
    let id = UUID()
    let title: String
    let artist: String
    let artworkUrl: String
    let caption: String

    let lyrics: String

    init(_ ep: Episode, excerpt: [String] = []) {
        lyrics = excerpt.map(SoundMoment.clean).filter { !$0.isEmpty }.joined(separator: "\n")
        title = SoundMoment.clean(ep.title)
        artist = SoundMoment.clean(ep.podcastTitle)
        artworkUrl = ep.isOnlineMusic ? ep.artworkUrl : ""
        var url: String?
        if ep.isNeteaseMusic, let number = NeteaseSource.trackId(ep.audioUrl), ep.id == "netease-track:" + number {
            url = OnlineMusic.NetEaseLink(song: true, number: number, title: nil).id
        } else if ep.id.hasPrefix("audius-track:") {
            let track = String(ep.id.dropFirst("audius-track:".count))
            if OnlineMusic.playerURL(track)?.absoluteString == ep.audioUrl {
                url = "https://audius.co/embed/track/" + track
            }
        }
        let label = [title, artist].filter { !$0.isEmpty }.joined(separator: " — ")
        caption = [lyrics, label, url].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

struct MusicPoster: View {
    let song: MusicShare
    let artwork: Image?
    let branded: Bool

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack(alignment: .leading) {
                MusicRecord(size: 218, label: Color(red: 0.91, green: 0.78, blue: 0.47)).offset(x: 74)
                (artwork ?? CoverArt.fallback).resizable().scaledToFill()
                    .frame(width: 200, height: 200).clipShape(RoundedRectangle(cornerRadius: 14))
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 6)
            }.frame(width: 292, alignment: .leading)
            Text(verbatim: song.title).font(.system(size: 20, weight: .bold))
                .padding(.top, 14)
            Text(verbatim: song.artist).font(.system(size: 15))
                .foregroundStyle(Color(red: 0.65, green: 0.84, blue: 0.8)).padding(.top, 8)
            Spacer()
            if branded { ShareFooter(compact: true).fixedSize(horizontal: false, vertical: true) }
        }
        .lineLimit(2).multilineTextAlignment(.center).foregroundStyle(.white)
        .padding(20).frame(width: 360, height: 480)
        .background(LinearGradient(colors: [Color(red: 0.10, green: 0.22, blue: 0.22),
                                           Color(red: 0.05, green: 0.08, blue: 0.09)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

struct LyricPoster: View {
    let song: MusicShare
    let artwork: Image?
    let branded: Bool
    private let ink = Color(red: 0.055, green: 0.078, blue: 0.086)
    private let gold = Color(red: 0.91, green: 0.78, blue: 0.47)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            (artwork ?? CoverArt.fallback).resizable().scaledToFill()
                .frame(width: 360, height: 160).clipped()
                .overlay(LinearGradient(colors: [.clear, .clear, ink], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .bottomLeading) {
                    Text(verbatim: "“").font(.system(size: 62, weight: .bold, design: .serif))
                        .foregroundStyle(gold).offset(x: 26, y: 45)
                }
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: song.lyrics)
                    .font(.system(size: song.lyrics.count > 72 ? 18 : 21, weight: .medium, design: .serif))
                    .lineSpacing(9).fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 108, alignment: .leading)
                Rectangle().fill(gold).frame(width: 28, height: 1.5).padding(.vertical, 15)
                Text(verbatim: song.title).font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(red: 0.5, green: 0.82, blue: 0.75)).lineLimit(2)
                Text(verbatim: song.artist).font(.system(size: 13)).lineLimit(1)
                    .foregroundStyle(.white.opacity(0.7)).padding(.top, 6)
            }.padding(.horizontal, 30).padding(.top, 26).padding(.bottom, 36)
            if branded {
                ShareFooter(compact: true).padding(.horizontal, 20).padding(.bottom, 20)
            }
        }.frame(width: 360, alignment: .leading).foregroundStyle(.white).background(ink)
    }
}

#if os(macOS)
private let posterSheetSize = CGSize(width: 450, height: 480)
#endif

struct MusicSharePreview: View {
    let song: MusicShare
    @State private var artwork: Image?
    @State private var ready = false

    var body: some View {
        Group {
            if ready {
                if song.lyrics.isEmpty {
                    SharePosterPreview(title: "分享歌曲", name: "reverb-song.png", caption: song.caption) { branded in
                        MusicPoster(song: song, artwork: artwork, branded: branded)
                    }
                } else {
                    SharePosterPreview(title: "分享歌词", name: "reverb-lyrics.png", caption: song.caption) { branded in
                        LyricPoster(song: song, artwork: artwork, branded: branded)
                    }
                }
            } else {
                #if os(macOS)
                ProgressView().frame(width: posterSheetSize.width, height: posterSheetSize.height)
                #else
                ProgressView().frame(minWidth: 220, minHeight: 200)
                #endif
            }
        }
        .task {
            artwork = await CoverArt.load(CoverArt.sources(song.artworkUrl))
            ready = true
        }
    }
}

struct ChannelShareCard: View {
    let podcast: Podcast
    var artwork: Image? = nil
    let branded: Bool

    /// 与详情页同一显示口径:存储的是 RSS 原文,渲染前统一去标签(见 PodcastDetailView)
    private var plainDesc: String { SoundMoment.clean(Fmt.plainText(podcast.description)) }

    var body: some View {
        VStack(spacing: branded ? 14 : 24) {
            Spacer(minLength: 0)
            artworkView
                .frame(width: branded ? 216 : 240, height: branded ? 216 : 240)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.4), radius: 18, y: 9)

            Text(verbatim: SoundMoment.clean(podcast.title))
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(3)

            if !plainDesc.isEmpty {
                Text(plainDesc)
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
            }

            Spacer(minLength: 0)

            if branded { ShareFooter().foregroundStyle(.white).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(30)
        // 固定 3:4，预留三行标题和四行简介。
        .frame(width: 480, height: 640)
        .background(
            LinearGradient(
                colors: [Color(red: 0.09, green: 0.10, blue: 0.13),
                         Color(red: 0.05, green: 0.06, blue: 0.08)],
                startPoint: .top, endPoint: .bottom)
        )
    }

    private var artworkView: some View {
        (artwork ?? CoverArt.fallback).resizable().scaledToFill()
    }
}

// MARK: - 听觉足迹海报

/// 听觉足迹海报:标题 + 印记数量 + 印章格网(印字 + 单集标题)+ 落款。
struct FootprintPoster: View {
    let stamps: [Stamp]
    let branded: Bool
    var accent: Color = .accentColor

    private let columns = [GridItem(.adaptive(minimum: 132, maximum: 160), spacing: 12)]

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text("听觉足迹").font(.largeTitle.bold()).foregroundStyle(.white)
                Text("共 \(stamps.count) 枚印记")
                    .font(.callout).foregroundStyle(.white.opacity(0.6))
            }
            .padding(.top, 8)

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(stamps) { s in chip(s) }
            }

            if branded { ShareFooter().foregroundStyle(.white) }
        }
        .padding(28)
        .frame(width: 520)
        .background(
            LinearGradient(
                colors: [Color(red: 0.09, green: 0.10, blue: 0.13),
                         Color(red: 0.05, green: 0.06, blue: 0.08)],
                startPoint: .top, endPoint: .bottom)
        )
    }

    private func chip(_ s: Stamp) -> some View {
        VStack(spacing: 8) {
            Text(s.seal)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 52, height: 52)
                .background(accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(verbatim: SoundMoment.clean(s.title))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

enum ShareCredit {
    static let url = "https://cxyxl.cn/reverb/"

    static func text(_ caption: String, branded: Bool) -> String {
        guard branded else { return caption }
        return caption + "\n\n" + NSLocalizedString("来自余音 · Reverb", comment: "") + "\n" + url
    }

    // Core Image 自带一格白边，补至四格。全程本地生成，不写入任何内容标识。
    static let code: CGImage? = {
        guard let qr = CIFilter(name: "CIQRCodeGenerator", parameters: [
            "inputMessage": Data(url.utf8), "inputCorrectionLevel": "Q"
        ])?.outputImage else { return nil }
        let bounds = qr.extent.insetBy(dx: -3, dy: -3)
        return CIContext().createCGImage(qr.composited(over: CIImage(color: .white)), from: bounds)
    }()
}

struct ShareFooter: View {
    var compact = false

    var body: some View {
        HStack(spacing: compact ? 8 : 12) {
            #if os(iOS)
            Image("ShareMark").resizable().frame(width: compact ? 30 : 42, height: compact ? 30 : 42)
                .clipShape(RoundedRectangle(cornerRadius: compact ? 7 : 10))
            #else
            if let icon = NSApp?.applicationIconImage {
                Image(nsImage: icon).resizable().frame(width: compact ? 36 : 50, height: compact ? 36 : 50)
            }
            #endif
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "余音 · Reverb").font(.system(size: compact ? 13 : 18, weight: .semibold))
                Text("扫码下载余音").font(.system(size: compact ? 11 : 14)).opacity(0.78)
            }.lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if let qr = ShareCredit.code {
                Image(decorative: qr, scale: 1).interpolation(.none).resizable()
                    .frame(width: compact ? 62 : 74, height: compact ? 62 : 74)
            }
        }
    }
}

struct ChannelSharePreview: View {
    let podcast: Podcast
    @State private var artwork: Image?
    @State private var ready = false

    var body: some View {
        Group {
            if ready {
                SharePosterPreview(title: "朋友圈海报", name: "reverb-channel.png",
                                   caption: SoundMoment.clean(podcast.title)) { branded in
                    ChannelShareCard(podcast: podcast, artwork: artwork, branded: branded)
                }
            } else {
                #if os(macOS)
                ProgressView().frame(width: posterSheetSize.width, height: posterSheetSize.height)
                #else
                ProgressView().frame(minWidth: 220, minHeight: 200)
                #endif
            }
        }
        .task {
            artwork = await CoverArt.load(CoverArt.sources(podcast.artworkUrl))
            ready = true
        }
    }
}

struct SharePosterPreview<Poster: View>: View {
    let title: LocalizedStringKey
    let name: String
    let caption: String
    @ViewBuilder let poster: (Bool) -> Poster
    @Environment(\.dismiss) private var dismiss
    @State private var branded = true

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button("完成") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            SharePosterContent(name: name, caption: caption, branded: $branded, poster: poster)
                .id(ShareCredit.text(caption, branded: branded))
        }
        .padding(16)
        #if os(macOS)
        .frame(width: posterSheetSize.width, height: posterSheetSize.height)
        .neutralInitialFocus()
        #endif
    }
}

struct SharePosterContent<Poster: View>: View {
    let name: String
    let caption: String
    @Binding var branded: Bool
    @ViewBuilder let poster: (Bool) -> Poster
    @State private var file: URL?
    @State private var preview: Image?
    #if os(macOS)
    @State private var zoomed = false
    #endif
    @State private var status: LocalizedStringKey?
    @State private var saving = false

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { space in
                #if os(macOS)
                if let preview {
                    let image = preview.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .accessibilityLabel(Text(verbatim: caption))
                    if zoomed {
                        ScrollView([.vertical, .horizontal]) {
                            Button { zoomed = false } label: {
                                image.frame(width: space.size.width * 1.5)
                            }.buttonStyle(.plain)
                        }
                    } else {
                        Button { zoomed = true } label: {
                            image.frame(width: space.size.width, height: space.size.height)
                        }.buttonStyle(.plain)
                    }
                } else if status == nil {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                #else
                ScrollView {
                    if let preview {
                        preview.resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel(Text(verbatim: caption))
                            .frame(minHeight: space.size.height)
                    } else if status == nil { ProgressView() }
                }
                #endif
            }
            if let status { Text(status).font(.callout) }
            Toggle("附余音二维码和文字落款", isOn: $branded)
                .toggleStyle(.switch).disabled(saving)
                .accessibilityIdentifier("share.credit")
            ViewThatFits(in: .horizontal) {
                HStack { actions }.fixedSize()
                VStack { actions }
            }.buttonStyle(.bordered)
        }
        .task {
            let view = poster(branded).dynamicTypeSize(.medium)
            #if os(iOS)
            if let image = renderImage(view, scale: 3) {
                preview = Image(uiImage: image)
                file = writeTempPNG(image, name: name)
            }
            #else
            file = renderPNG(view, scale: 3)
            if let file, let image = NSImage(contentsOf: file) { preview = Image(nsImage: image) }
            #endif
            if file == nil || preview == nil { status = "图片处理失败" }
        }
    }

    @ViewBuilder private var actions: some View {
        if let file, preview != nil {
            Button("保存图片") { save(file) }.disabled(saving)
        }
        if !caption.isEmpty {
            ShareLink(item: ShareCredit.text(caption, branded: branded)) { Text("分享文字") }
        }
        if let file, preview != nil {
            ShareLink(item: file) { Text("分享图片") }.buttonStyle(.borderedProminent)
        }
    }

    private func save(_ file: URL) {
        #if os(iOS)
        guard let image = UIImage(contentsOfFile: file.path) else { status = "图片处理失败"; return }
        saving = true
        Task {
            if await saveToPhotoLibrary(image) { status = "图片已保存" } else { status = "图片处理失败" }
            saving = false
        }
        #else
        switch saveWithPanel(file, defaultName: name) {
        case .failed: status = "图片处理失败"
        case .cancelled: break
        case .saved: status = "图片已保存"
        }
        #endif
    }
}
