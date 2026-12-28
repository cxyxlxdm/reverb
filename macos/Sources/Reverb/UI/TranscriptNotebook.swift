import SwiftUI
import UniformTypeIdentifiers

/// 切集和关闭面板只改变显示。未保存的草稿留在本次应用会话，不进备份、同步或逐字稿导出。
@MainActor final class NotebookDrafts: ObservableObject {
    struct Draft {
        var position: Int
        var text: String = ""
    }
    private struct Key: Hashable {
        let id: String
        let audio: String
        init(_ ep: Episode) { id = ep.id; audio = ep.audioUrl }
    }
    @Published private var values: [Key: Draft] = [:]
    @Published private(set) var focus = UUID()

    func draft(for ep: Episode) -> Draft? { values[Key(ep)] }
    func anchor(_ ep: Episode, at ms: Int) {
        var draft = values[Key(ep)] ?? Draft(position: 0)
        draft.position = max(0, ms)
        values[Key(ep)] = draft
        focus = UUID()
    }
    func write(_ ep: Episode, text: String, at ms: Int) {
        var draft = values[Key(ep)] ?? Draft(position: max(0, ms))
        draft.text = text
        values[Key(ep)] = draft
    }
    func clear(_ ep: Episode) { values.removeValue(forKey: Key(ep)) }
}

enum NotebookExport {
    static func matches(_ note: EpisodeNote, _ ep: Episode) -> Bool {
        note.episode.id == ep.id && note.episode.audioUrl == ep.audioUrl
    }

    static func markdown(_ ep: Episode, notes: [EpisodeNote], selected: Set<String>) -> String? {
        let chosen = notes.filter { selected.contains($0.noteId) && matches($0, ep) }
            .sorted { $0.positionMs < $1.positionMs }
        guard !chosen.isEmpty else { return nil }
        let title = SoundMoment.clean(ep.title)
        let show = SoundMoment.clean(ep.podcastTitle)
        var sections = ["# " + title, show].filter { !$0.isEmpty }
        for note in chosen {
            let body = note.text.components(separatedBy: .newlines).map { "    " + $0 }.joined(separator: "\n")
            sections.append("## " + Fmt.clock(note.positionMs) + "\n\n" + body)
        }
        return sections.joined(separator: "\n\n") + "\n"
    }
}

struct TranscriptNotebook: View {
    let episode: Episode
    @ObservedObject var drafts: NotebookDrafts
    let notes: [EpisodeNote]
    let position: Int
    let save: (Int, String) -> Bool
    let replay: (Int) -> Void
    let close: () -> Void
    @State private var selected = Set<String>()
    @State private var failed = false
    @FocusState private var writing: Bool

    static func usesDrawer(_ width: CGFloat) -> Bool { width < 720 }
    private var rows: [EpisodeNote] { notes.filter { NotebookExport.matches($0, episode) } }
    private var draft: NotebookDrafts.Draft? { drafts.draft(for: episode) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("我的笔记", systemImage: "note.text").font(.headline)
                Spacer()
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(.borderless).help("收起笔记栏").accessibilityLabel(Text("收起笔记栏"))
                    .keyboardShortcut(.cancelAction)
            }
            Text(episode.title).lineLimit(1).foregroundStyle(.secondary)
            HStack {
                Text(Fmt.clock(draft?.position ?? position)).font(.title3.monospacedDigit())
                Spacer()
                Button("插入当前时间") { drafts.anchor(episode, at: position) }
                    .keyboardShortcut("t", modifiers: [.command, .shift])
            }
            TextEditor(text: Binding(
                get: { drafts.draft(for: episode)?.text ?? "" },
                set: { drafts.write(episode, text: $0, at: position) }
            ))
            .font(.body).padding(6).frame(minHeight: 72, idealHeight: 114, maxHeight: 160)
            .background(.background, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(writing ? Color.accentColor : .secondary.opacity(0.3)))
            .focused($writing).accessibilityLabel(Text("我的笔记"))
            HStack {
                if draft?.text.isEmpty == false {
                    Text("切集后保留草稿").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("保存笔记") {
                    if let draft, save(draft.position, draft.text) { drafts.clear(episode) }
                }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.borderedProminent)
                .disabled(draft?.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false)
            }
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(rows) { note in
                        HStack(alignment: .top) {
                            Toggle("选择导出的笔记", isOn: Binding(
                                get: { selected.contains(note.noteId) },
                                set: { on in
                                    if on { selected.insert(note.noteId) } else { selected.remove(note.noteId) }
                                }
                            )).toggleStyle(.checkbox).labelsHidden().help("选择导出的笔记")
                            VStack(alignment: .leading, spacing: 4) {
                                Button { replay(note.positionMs) } label: {
                                    Label(Fmt.clock(note.positionMs), systemImage: "play.circle").monospacedDigit()
                                }.buttonStyle(.link)
                                Text(note.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }.frame(minHeight: 48)
            Button("导出所选笔记为 Markdown") { exportSelected() }
                .disabled(!rows.contains { selected.contains($0.noteId) })
        }
        .padding(16).background(.regularMaterial)
        .onAppear { writing = true }
        .onChange(of: drafts.focus) { _ in writing = true }
        .alert("笔记导出失败", isPresented: $failed) { Button("好", role: .cancel) {} }
    }

    private func exportSelected() {
        guard let result = NotebookExport.markdown(episode, notes: notes, selected: selected) else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Reverb-notes.md"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try result.write(to: url, atomically: true, encoding: .utf8) }
        catch { failed = true }
    }
}

struct EpisodeNotebook: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var player: PlayerController
    let episode: Episode
    @ObservedObject var store: NoteStore
    let close: () -> Void

    var body: some View {
        TranscriptNotebook(episode: episode, drafts: env.notebook, notes: store.notes,
            position: player.current?.id == episode.id ? player.positionMs : 0,
            save: { ms, text in
                store.add(episode, positionMs: ms, text: text, at: Int(Date().timeIntervalSince1970 * 1000)) != nil
            }, replay: { ms in
                player.playAt(episode, startMs: ms)
            }, close: close)
            .id(episode.id + "\n" + episode.audioUrl)
    }
}
