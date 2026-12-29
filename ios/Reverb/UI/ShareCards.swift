import SwiftUI
import UIKit
import Photos

// MARK: - 渲染 / 分享 / 保存

/// 把视图渲染成 UIImage。iOS 没有 NSSavePanel:`ImageRenderer` 拿到图之后,
/// 分享走系统分享面板(ShareLink),保存走相册(仅新增权限)。
@MainActor
func renderImage(_ view: some View, scale: CGFloat = 2) -> UIImage? {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    guard let image = renderer.uiImage else {
        Log.e("ShareCard", "海报渲染失败:uiImage 为空")
        return nil
    }
    return image
}

/// 渲染后写一份临时 PNG,供 `ShareLink` 分享(它只认 URL / 字符串,不认内存图)。
@MainActor
func writeTempPNG(_ image: UIImage, name: String) -> URL? {
    guard let data = image.pngData() else {
        Log.e("ShareCard", "海报 PNG 编码返回空")
        return nil
    }
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("reverb-\(UUID().uuidString)-\(name)")
    do {
        try data.write(to: url, options: .atomic)
        return url
    } catch {
        Log.e("ShareCard", "海报临时文件写入失败:\(url.lastPathComponent)", error: error)
        return nil
    }
}

/// 保存到相册(.addOnly),返回是否成功。**用户拒绝授权与写入失败都返回 false** ——
/// 两者的界面反馈都是"没存上",调用方只需要说一句「保存失败」。
@MainActor
func saveToPhotoLibrary(_ image: UIImage) async -> Bool {
    let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    guard status == .authorized || status == .limited else {
        Log.i("ShareCard", "保存相册未获授权 status=\(status.rawValue)")
        return false
    }
    do {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        }
        return true
    } catch {
        Log.e("ShareCard", "保存到相册失败", error: error)
        return false
    }
}

/// 异步取封面并解码为 UIImage(海报是同步渲染的,`AsyncImage` 那条异步链等不到结果)。
func loadUIImage(_ urlString: String) async -> UIImage? {
    guard !urlString.isEmpty else { return nil }
    guard let data = await ArtworkCache.shared.data(for: urlString) else { return nil }
    return UIImage(data: data)
}
