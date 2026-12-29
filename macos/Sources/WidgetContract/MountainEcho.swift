import SwiftUI
import ImageIO

/// 主程序与扩展各自包含这份 JPEG。直接解码，以便海报同步渲染时已经拿到像素。
public enum MountainEcho {
    public static let image: Image = {
        var url = Bundle.main.url(forResource: "mountain_echo", withExtension: "jpg")
        #if os(macOS) && DEBUG
        // swift run / swift test 没有 package.sh 生成的应用包。
        if url == nil {
            let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent()
            url = root.appendingPathComponent("Resources/mountain_echo.jpg")
        }
        #endif
        guard let url, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return Image(systemName: "waveform")
        }
        return Image(decorative: image, scale: 1)
    }()
}
