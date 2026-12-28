import Foundation

struct DownloadTransfer: Identifiable {
    let episode: Episode
    var id: String { episode.id }
    var received: Int64 = 0
    var expected: Int64 = 0
    var failed = false

    var fraction: Double? {
        guard !failed, expected > 0, received >= 0, received <= expected else { return nil }
        return Double(received) / Double(expected)
    }
}

/// 离线下载管理:URLSession 下载任务 + 进度上报,完成后写入 DownloadStore。
/// @MainActor 隔离,委托回调在后台线程触发后跳回主线程更新 @Published 状态。
@MainActor final class DownloadManager: NSObject, ObservableObject {
    @Published private(set) var transfers: [String: DownloadTransfer] = [:]
    private var tasks: [String: URLSessionDownloadTask] = [:]

    private let store: DownloadStore
    /// 私有订阅源的凭据:下载请求与 feed 请求带着同一份(仅同主机 / 互为子域,见 H253)。
    private let feedAuth: FeedAuthStore?
    private var episodesByTask: [Int: Episode] = [:]
    /// episodeId -> 已记录的进度里程碑(25/50/75),避免重复打点。
    private var loggedMilestone: [String: Int] = [:]

    /// 「这次下载该不该放行」的闸门。**nil = 不拦** —— 桌面没有蜂窝基带,
    /// 这是 macOS 唯一正确的取值(见 `SettingsStore.allowCellularDownload` 的长注释)。
    ///
    /// 闸门放在本类而不是各调用点,是因为调用点有三个(单集按钮、备份恢复的批量补下、
    /// 将来的任何入口),而「靠调用点自律的规矩必漏」—— 详见 Android `util/CellularGate.kt`
    /// 与 REVIEW-2026-10-25 中-3。判据本体由调用方给(iOS 是 `CellularGate.blocked()`),
    /// 本层不引 Network 框架。
    var allowsTransfer: (() -> Bool)?
    /// 被闸门拦下时回调。界面上必须说出来 —— 否则用户点下载毫无反应。
    var onBlocked: ((Episode) -> Void)?

    private lazy var session: URLSession = {
        URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    }()

    init(store: DownloadStore, feedAuth: FeedAuthStore? = nil) {
        self.store = store
        self.feedAuth = feedAuth
        super.init()
    }

    func isDownloading(_ id: String) -> Bool { tasks[id] != nil }

    /// 开始下载。已下载或正在下载则忽略;被计费链路闸门拦下则回调界面、不建任务。
    func download(_ ep: Episode) {
        guard !store.contains(ep.id), !isDownloading(ep.id),
              let url = URL(string: ep.audioUrl) else {
            Log.d("Download", "download 跳过 id=\(ep.id)(已下载/进行中/URL 无效)")
            return
        }
        if let allowsTransfer, !allowsTransfer() {
            Log.i("Download", "下载被计费链路闸门拦下 id=\(ep.id)(设置里未允许蜂窝下载)")
            onBlocked?(ep)
            return
        }
        Log.i("Download", "开始下载 id=\(ep.id) title=\"\(ep.title)\"")
        loggedMilestone[ep.id] = 0
        var req = URLRequest(url: url)
        // 直链与 feed 不同主机时不带凭据(见 `FeedAuthStore.headerForUrl`)。
        if let auth = feedAuth?.headerForUrl(ep.audioUrl) {
            req.setValue(auth, forHTTPHeaderField: "Authorization")
        }
        let task = session.downloadTask(with: req)
        episodesByTask[task.taskIdentifier] = ep
        tasks[ep.id] = task
        transfers[ep.id] = DownloadTransfer(episode: ep)
        task.resume()
    }

    /// 先断开旧任务的映射，再取消。迟到的失败和文件回调都不能覆盖同一集的新任务。
    func cancel(_ id: String) {
        if let task = tasks.removeValue(forKey: id) {
            episodesByTask[task.taskIdentifier] = nil
            task.cancel()
        }
        loggedMilestone[id] = nil
        transfers[id] = nil
    }

    /// 删除本地文件 + 清单条目。
    func delete(_ id: String) {
        Log.i("Download", "删除下载 id=\(id)")
        if let url = store.localURL(id) { try? FileManager.default.removeItem(at: url) }
        store.remove(id)
        cancel(id)
    }

    /// 已下载文件占用的总字节数。
    func usageBytes() -> Int {
        var total = 0
        for d in store.downloads {
            let url = URL(fileURLWithPath: d.localPath)
            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize { total += size }
        }
        return total
    }

    // MARK: - 内部(主线程)

    private func updateProgress(taskId: Int, received: Int64, expected: Int64) {
        guard let ep = episodesByTask[taskId], var state = transfers[ep.id],
              received >= state.received else { return }
        state.received = received
        state.expected = expected
        transfers[ep.id] = state
        guard let value = state.fraction else { return }
        // 在 25/50/75 里程碑各记录一次。
        let pct = Int(value * 100)
        let milestone = (pct / 25) * 25
        if milestone > 0, milestone < 100, (loggedMilestone[ep.id] ?? 0) < milestone {
            loggedMilestone[ep.id] = milestone
            Log.d("Download", "进度 \(milestone)% id=\(ep.id)")
        }
    }

    private func finalize(taskId: Int, staging: URL, ext: String, moved: Bool) {
        guard let ep = episodesByTask.removeValue(forKey: taskId) else {
            try? FileManager.default.removeItem(at: staging)
            return
        }
        tasks[ep.id] = nil
        loggedMilestone[ep.id] = nil
        guard moved else {
            transfers[ep.id]?.failed = true
            Log.e("Download", "完成但暂存文件缺失 id=\(ep.id)")
            return
        }
        let dir = Self.downloadsDirectory()
        let final = dir.appendingPathComponent("\(Self.sanitize(ep.id)).\(ext)")
        try? FileManager.default.removeItem(at: final)
        do {
            try FileManager.default.moveItem(at: staging, to: final)
            let bytes = (try? final.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            store.add(ep, localPath: final.path)
            transfers[ep.id] = nil
            Log.i("Download", "完成 id=\(ep.id) bytes=\(bytes) path=\(final.path)")
        } catch {
            transfers[ep.id]?.failed = true
            try? FileManager.default.removeItem(at: staging)
            Log.e("Download", "归档失败 id=\(ep.id)", error: error)
        }
    }

    private func fail(taskId: Int, errorText: String) {
        guard let ep = episodesByTask.removeValue(forKey: taskId) else { return }
        tasks[ep.id] = nil
        loggedMilestone[ep.id] = nil
        transfers[ep.id]?.failed = true
        Log.e("Download", "下载失败 id=\(ep.id) error=\(errorText)")
    }

    // MARK: - 非隔离工具(委托线程可用)

    nonisolated private static func downloadsDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let d = base.appendingPathComponent("Reverb/Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        AppSupport.excludeFromBackup(d)
        return d
    }

    nonisolated private static func sanitize(_ id: String) -> String {
        let allowed = CharacterSet.alphanumerics
        let mapped = id.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let s = String(mapped)
        return s.isEmpty ? UUID().uuidString : String(s.prefix(80))
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        // 临时文件在回调返回后即被删除,必须同步搬到暂存文件,再回主线程归档。
        let taskId = downloadTask.taskIdentifier
        // URLSession 将 404、503 的响应体也交给完成委托，不能将错误页存成音频。
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) || http.statusCode == 204 {
            Task { @MainActor in self.fail(taskId: taskId, errorText: "HTTP \(http.statusCode)") }
            return
        }
        let raw = downloadTask.originalRequest?.url?.pathExtension ?? ""
        let ext = raw.isEmpty ? "m4a" : raw
        let dir = Self.downloadsDirectory()
        let staging = dir.appendingPathComponent("staging-\(taskId).\(ext)")
        try? FileManager.default.removeItem(at: staging)
        let moved = (try? FileManager.default.moveItem(at: location, to: staging)) != nil
        Task { @MainActor in self.finalize(taskId: taskId, staging: staging, ext: ext, moved: moved) }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        let taskId = downloadTask.taskIdentifier
        Task { @MainActor in
            self.updateProgress(taskId: taskId, received: totalBytesWritten, expected: totalBytesExpectedToWrite)
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                                didCompleteWithError error: Error?) {
        guard let error else { return } // 成功由 didFinishDownloadingTo 处理
        let taskId = task.taskIdentifier
        let errorText = String(describing: error)
        Task { @MainActor in self.fail(taskId: taskId, errorText: errorText) }
    }
}
