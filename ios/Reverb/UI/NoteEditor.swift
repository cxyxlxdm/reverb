import SwiftUI

struct NoteEditor: View {
    let note: EpisodeNote
    let accent: Color
    let save: (String) -> Bool
    @State private var text: String
    @State private var lost = false
    @Environment(\.dismiss) private var dismiss

    init(note: EpisodeNote, accent: Color, save: @escaping (String) -> Bool) {
        self.note = note
        self.accent = accent
        self.save = save
        _text = State(initialValue: note.text)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text(Fmt.clock(note.positionMs)).font(.title3.monospacedDigit()).foregroundStyle(accent)
                Text(note.episode.title).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                TextEditor(text: $text)
                    .accessibilityLabel(Text("批注"))
                    .accessibilityIdentifier("note.body")
                if lost {
                    Text("这条批注已被删除，请先复制正文。").foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .navigationTitle("编辑批注")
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
