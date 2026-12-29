import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// 直接使用 B 版的全幅母图，避免平台单独描画后与分享落款产生偏差。
// 从仓库根目录执行 swift macos/tools/make_icon.swift [输出 PNG]。
let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let source = root.appendingPathComponent("ios/Reverb/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
let size = 1024
guard let input = CGImageSourceCreateWithURL(source as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(input, 0, nil),
      image.width == size, image.height == size else { fatalError("应用图标母图不可用") }
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let bounds = CGRect(x: 0, y: 0, width: size, height: size)
ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: 228, cornerHeight: 228, transform: nil))
ctx.clip()
ctx.draw(image, in: bounds)
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png")
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("图标写入失败") }
