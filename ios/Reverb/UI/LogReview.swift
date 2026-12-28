import SwiftUI
import MessageUI
import UniformTypeIdentifiers

private struct LogAttachment: Transferable {
    let snapshot: String
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .plainText) { Data($0.snapshot.utf8) }
            .suggestedFileName("reverb-log.txt")
    }
}

struct LogReview: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var feedback: String
    @State private var snapshot: String?
    @State private var mail = false
    @State private var exporting = false
    @State private var warning: LocalizedStringKey?

    var body: some View {
        NavigationStack {
            Group {
                if let snapshot {
                    Form {
                        Section {
                            NavigationLink {
                                LogText(text: snapshot)
                                    .navigationTitle("日志预览")
                                    .navigationBarTitleDisplayMode(.inline)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label("日志预览", systemImage: "doc.text.magnifyingglass")
                                    Text(verbatim: String(snapshot.prefix(240)))
                                        .font(.caption.monospaced()).foregroundStyle(.secondary)
                                        .lineLimit(3)
                                }
                            }
                            .accessibilityIdentifier("logs.preview")
                            .disabled(snapshot.isEmpty)
                        } footer: {
                            Text("已隐藏常见凭据和链接。请先检查内容，选择输出方式前不会发送。")
                        }
                        Section("邮件反馈") {
                            TextField("描述遇到的问题（选填）", text: $feedback, axis: .vertical)
                                .lineLimit(2...5)
                                .accessibilityIdentifier("logs.feedback")
                        }
                        Section {
                            ShareLink(item: LogAttachment(snapshot: snapshot), preview: SharePreview("reverb-log.txt")) {
                                Label("系统分享", systemImage: "square.and.arrow.up")
                            }.accessibilityIdentifier("logs.share")
                            Button {
                                if MFMailComposeViewController.canSendMail() { mail = true }
                                else { warning = "未配置邮件账户。可选择系统分享或存入文件。" }
                            } label: {
                                Label("邮件草稿", systemImage: "envelope")
                            }.accessibilityIdentifier("logs.mail")
                            Button { exporting = true } label: {
                                Label("存入文件", systemImage: "folder")
                            }.accessibilityIdentifier("logs.export")
                        }
                        .disabled(snapshot.isEmpty)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .fileExporter(isPresented: $exporting, document: TextFileDocument(text: snapshot),
                                  contentType: .plainText, defaultFilename: "reverb-log.txt") { result in
                        if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError {
                            warning = "保存日志失败，请重试"
                        }
                    }
                    .sheet(isPresented: $mail) {
                        MailComposer(recipient: "woooxooom@gmail.com",
                                     subject: NSLocalizedString("余音 iOS 日志反馈", comment: ""),
                                     body: feedback + "\n\n——\n余音 iOS v" + AppInfo.version + " · " +
                                        ProcessInfo.processInfo.operatingSystemVersionString,
                                     attachment: ("reverb-log.txt", Data(snapshot.utf8))) { mail = false }
                            .ignoresSafeArea()
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("查看与导出日志")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("返回") { dismiss() } }
            }
            .alert(warning ?? "", isPresented: Binding(get: { warning != nil }, set: { if !$0 { warning = nil } })) {
                Button("好") { warning = nil }
            }
        }
        .task {
            guard snapshot == nil else { return }
            let clean = await Task.detached(priority: .userInitiated) {
                LogRedaction.preview(Log.allText())
            }.value
            if !Task.isCancelled { snapshot = clean }
        }
    }
}

/// 日志最长约 3 MB。UITextView 按视口排版，预览不识别或打开链接。
private struct LogText: UIViewRepresentable {
    let text: String
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.font = .monospacedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .regular)
        view.adjustsFontForContentSizeCategory = true
        view.textContainerInset = UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)
        view.accessibilityIdentifier = "logs.text"
        view.text = text
        return view
    }
    func updateUIView(_ view: UITextView, context: Context) {}
}
