import SwiftUI

struct SoundMoment: Identifiable {
    let id = UUID()
    let ep: Episode
    let ms: Int

    static func clean(_ input: String) -> String {
        input.replacingOccurrences(of: #"(?i)(?:[a-z][a-z0-9+.-]*://|www\.)\S+"#, with: "", options: .regularExpression)
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    func link(_ subscriptions: [Podcast], hasAuth: (String) -> Bool) -> String? {
        guard ResumeContext.permits(ep, hasAuth: hasAuth),
              let show = subscriptions.first(where: { $0.feedUrl == ep.feedUrl }), !show.isPaid,
              show.id.range(of: #"^[1-9][0-9]{0,14}$"#, options: .regularExpression) != nil else { return nil }
        return "https://podcasts.apple.com/podcast/id" + show.id
    }
}

struct SoundPostcard: View {
    let moment: SoundMoment
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var includeLink = false
    @State private var draft = ""
    @State private var artwork: Image?
    @State private var ready = false
    @State private var branded = true

    private var link: String? {
        moment.link(env.subscriptions.subscriptions) { env.repository.authHeader(for: $0) != nil }
    }
    private var words: String { SoundMoment.clean(draft) }
    private var notes: [EpisodeNote] {
        env.notes.notes.filter { $0.episode.id == moment.ep.id && $0.episode.audioUrl == moment.ep.audioUrl }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Text("分享此刻").font(.headline)
                Spacer()
                Button(editing ? LocalizedStringKey("预览正面") : LocalizedStringKey("翻面编辑")) {
                    editing.toggle()
                }.disabled(editing && words.count > 80).accessibilityIdentifier("post.flip")
            }
            if editing {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if !notes.isEmpty {
                            Menu("选择批注") {
                                ForEach(notes) { note in
                                    Button(String(note.text.prefix(48))) { draft = note.text }
                                }
                            }
                        }
                        TextField("写一句话（可选）", text: $draft, axis: .vertical)
                            .lineLimit(4...10).textFieldStyle(.roundedBorder)
                        if words.count > 80 { Text("请节选至 80 字以内").foregroundStyle(.red) }
                        Divider()
                        if let link {
                            Toggle("附公开节目链接", isOn: $includeLink)
                            Text(link).font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("没有可分享的公开链接").foregroundStyle(.secondary)
                        }
                    }.padding(.top, 12)
                }
            } else if ready {
                let time = max(0, moment.ms / 1000)
                let caption = [words, SoundMoment.clean(moment.ep.title), SoundMoment.clean(moment.ep.podcastTitle),
                               String(format: "%02d:%02d:%02d", time/3600, time/60%60, time%60),
                               includeLink ? (link ?? "") : ""].filter { !$0.isEmpty }.joined(separator: "\n")
                SharePosterContent(name: "reverb-moment.png", caption: caption, branded: $branded) { brand in
                    SoundPostcardFace(moment: moment, artwork: artwork, words: words,
                                      link: includeLink ? link : nil, branded: brand)
                }.id(ShareCredit.text(caption, branded: branded))
            } else { ProgressView().frame(maxHeight: .infinity) }
        }
        .padding(14)
        #if os(macOS)
        .frame(width: 410, height: 560)
        .neutralInitialFocus()
        #endif
        .task {
            #if os(iOS)
            if let art = await loadUIImage(moment.ep.artworkUrl) { artwork = Image(uiImage: art) }
            #else
            if let art = await loadNSImage(moment.ep.artworkUrl) { artwork = Image(nsImage: art) }
            #endif
            ready = true
        }
    }
}

struct SoundPostcardFace: View {
    let moment: SoundMoment
    let artwork: Image?
    let words: String
    let link: String?
    let branded: Bool

    var body: some View {
        let ink = Color(red: 0.09, green: 0.27, blue: 0.23)
        let t = max(0, moment.ms / 1000)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "waveform")
                Spacer()
                Text(String(format: "%02d:%02d:%02d", t/3600, t/60%60, t%60)).monospacedDigit()
            }.font(.system(size: 14, weight: .medium))
            ZStack {
                ink.opacity(0.12)
                if let artwork { artwork.resizable().scaledToFill() }
                else { Image(systemName: "waveform.circle").font(.system(size: 58)) }
            }.frame(width: 248, height: 180).clipShape(RoundedRectangle(cornerRadius: 10))
            if !words.isEmpty {
                Text(words).font(.system(size: 17, design: .serif)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                Rectangle().frame(width: 32, height: 1)
            }
            Text(SoundMoment.clean(moment.ep.title)).font(.system(size: 16, weight: .bold)).lineLimit(3)
            Text(SoundMoment.clean(moment.ep.podcastTitle)).font(.system(size: 13)).lineLimit(2)
            if let link { Text(verbatim: link).font(.system(size: 11)).minimumScaleFactor(0.7).lineLimit(1) }
            if branded { ShareFooter(compact: true) }
        }
        .foregroundStyle(ink).padding(20).frame(width: 288)
        .background(Color(red: 0.94, green: 0.96, blue: 0.91))
    }
}
