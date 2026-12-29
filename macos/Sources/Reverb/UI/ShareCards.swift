import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - 渲染 / 保存

/// 用 ImageRenderer 把视图渲染为 PNG,写入临时文件并返回 URL。
@MainActor
func renderPNG(_ view: some View, scale: CGFloat = 2) -> URL? {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    guard let cg = renderer.cgImage else {
        Log.e("ShareCard", "海报渲染失败:cgImage 为空")
        return nil
    }
    let rep = NSBitmapImageRep(cgImage: cg)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        Log.e("ShareCard", "海报渲染失败:PNG 编码返回空")
        return nil
    }
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("reverb-\(UUID().uuidString).png")
    do { try png.write(to: url); return url }
    catch { Log.e("ShareCard", "海报临时文件写入失败:\(url.lastPathComponent)", error: error); return nil }
}

/// `saveWithPanel` 的结果。**取消与失败必须分开** —— 用户按「取消」不是错误,弹一句「生成失败」
/// 是诬告(鸿蒙那一侧同族的坑记在 H147 / #99:那边 `saveText` 返回 `boolean`,把取消渲染成了失败提示)。
enum ShareCardOutcome { case saved, cancelled, failed }

/// 直接保存预览生成的同一份文件，取消与失败分开处理。
@MainActor
func saveWithPanel(_ file: URL, defaultName: String) -> ShareCardOutcome {
    guard let png = try? Data(contentsOf: file) else { return .failed }
    let panel = NSSavePanel()
    panel.nameFieldStringValue = defaultName
    panel.allowedContentTypes = [.png]
    guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
    do { try png.write(to: url) }
    catch {
        Log.e("ShareCard", "保存海报失败:\(url.lastPathComponent)", error: error)
        return .failed
    }
    return .saved
}

/// 异步加载远程封面为 NSImage(供 ImageRenderer 同步渲染使用)。
func loadNSImage(_ urlString: String) async -> NSImage? {
    guard let u = URL(string: urlString),
          let (data, _) = try? await URLSession.shared.data(from: u) else { return nil }
    return NSImage(data: data)
}
