import SwiftUI

struct NoteEditor: View {
    let episode: Episode
    let positionMs: Int
    let editing: Bool
    let accent: Color
    let save: (String) -> Bool
    @State private var text: String
    @State private var lost = false
    @Environment(\.dismiss) private var dismiss

    init(note: EpisodeNote, accent: Color, save: @escaping (String) -> Bool) {
        self.init(episode: note.episode, positionMs: note.positionMs, original: note.text, accent: accent, save: save)
    }

    init(episode: Episode, positionMs: Int, original: String? = nil, accent: Color, save: @escaping (String) -> Bool) {
        self.episode = episode
        self.positionMs = positionMs
        self.editing = original != nil
        self.accent = accent
        self.save = save
        _text = State(initialValue: original ?? "")
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if editing {
                    Text(Fmt.clock(positionMs)).font(.title3.monospacedDigit()).foregroundStyle(accent)
                        .accessibilityLabel(Text(verbatim: Fmt.spokenClock(positionMs)))
                } else {
                    Text("一集可以写多条批注").font(.subheadline).foregroundStyle(accent)
                }
                Text(episode.title).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                TextEditor(text: $text)
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text("此刻想到什么，写下来")
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 5).padding(.vertical, 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.3)))
                    .accessibilityLabel(Text("批注"))
                    .accessibilityIdentifier("note.body")
                if lost {
                    Text("这条批注已被删除，请先复制正文。").foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .pageSurface()
            .navigationTitle(editing ? Text("编辑批注") : Text("记下 \(Fmt.clock(positionMs))"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if save(text) { dismiss() } else { lost = true }
                    }
                    .disabled(lost || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .tint(accent)
    }
}
