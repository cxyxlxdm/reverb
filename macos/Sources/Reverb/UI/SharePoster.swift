import SwiftUI
import CoreImage

struct ChannelShareCard: View {
    let podcast: Podcast
    var accent: Color = .accentColor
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

    @ViewBuilder private var artworkView: some View {
        if let artwork {
            artwork.resizable().aspectRatio(contentMode: .fill)
        } else {
            ZStack {
                Rectangle().fill(accent.opacity(0.25))
                Text("余")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundStyle(accent)
            }
        }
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
    let accent: Color
    @State private var artwork: Image?
    @State private var ready = false

    var body: some View {
        Group {
            if ready {
                SharePosterPreview(title: "朋友圈海报", name: "reverb-channel.png",
                                   caption: SoundMoment.clean(podcast.title)) { branded in
                    ChannelShareCard(podcast: podcast, accent: accent, artwork: artwork, branded: branded)
                }
            } else {
                ProgressView().frame(minWidth: 220, minHeight: 200)
            }
        }
        .task {
            #if os(iOS)
            if let art = await loadUIImage(podcast.artworkUrl) { artwork = Image(uiImage: art) }
            #else
            if let art = await loadNSImage(podcast.artworkUrl) { artwork = Image(nsImage: art) }
            #endif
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
        .frame(width: 450, height: 660)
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
    @State private var status: LocalizedStringKey?
    @State private var saving = false

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { space in
                ScrollView {
                    if let preview {
                        preview.resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel(Text(verbatim: caption))
                            .frame(minHeight: space.size.height)
                    } else if status == nil { ProgressView() }
                }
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
