#!/bin/bash
# 在 macOS 上从 HAP 的两层图标生成 AGC 手机、平板素材，避免使用不同版本的母图。
set -euo pipefail
cd "$(dirname "$0")/.."
export_dir=store/reverb-icons
mkdir -p "$export_dir"/{phone,tablet,extra}
for item in foreground.png background.png startIcon.png layered_image.json; do
    cmp "AppScope/resources/base/media/$item" "entry/src/main/resources/base/media/$item"
done
swift - "$export_dir" <<'SWIFT'
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func read(_ path: String, size: Int) -> CGImage {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          image.width == size, image.height == size else { fatalError("图标尺寸或格式错误 \(path)") }
    return image
}
let base = "AppScope/resources/base/media/"
let bg = read(base+"background.png", size: 1024)
let fg = read(base+"foreground.png", size: 1024)
precondition([.none,.noneSkipLast,.noneSkipFirst].contains(bg.alphaInfo))
precondition([.last,.first,.premultipliedLast,.premultipliedFirst].contains(fg.alphaInfo))
for size in [216,512,1024] {
    let dir = size == 512 ? "extra" : "phone"
    let path = "\(CommandLine.arguments[1])/\(dir)/appicon-\(size).png"
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.interpolationQuality = .high
    for layer in [bg,fg] { context.draw(layer, in: CGRect(x: 0, y: 0, width: size, height: size)) }
    let url = URL(fileURLWithPath:path)
    let png = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(png, context.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(png))
    _ = read(path,size:size)
    let bytes = try Data(contentsOf:url).count
    precondition(bytes < 3_000_000)
    print("\(path)   \(bytes) B")
}
SWIFT
cd "$export_dir"
cp phone/appicon-{216,1024}.png tablet/
cat > README.txt <<'TEXT'
余音 · 山水余音
手机使用 phone，平板使用 tablet。每端上传一张，建议优先使用 1024×1024。
两个目录均附 216×216 备选。extra 内的 512×512 仅作备用。
PNG 已合成前景与背景，保留完整直角。无需再次裁切。
https://developer.huawei.com/consumer/cn/doc/agc-help-app-visual-asset-spec-0000002277607976
TEXT
zip -qX -FS ../reverb-icons.zip README.txt {phone,tablet}/appicon-{216,1024}.png extra/appicon-512.png
unzip -tq ../reverb-icons.zip
