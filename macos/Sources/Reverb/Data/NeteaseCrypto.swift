import CommonCrypto
import CryptoKit
import Foundation

/// 网易云 EAPI 请求签名。
///
/// 与 Android `NeteaseCrypto.kt` 同一套格式：`{path}-36cd479b6b5-{json}-36cd479b6b5-{md5}`，
/// 再以固定密钥做 AES-128-ECB。密钥是客户端内置值，不是账号凭证。
/// 这里只做请求侧——余音不调用收藏、歌单增删、播放上报等写接口。
enum NeteaseCrypto {
    private static let key = Array("e82ckenh8dichen8".utf8)
    private static let separator = "-36cd479b6b5-"

    static func encryptParams(apiPath: String, payloadJson: String) -> String {
        precondition(apiPath.hasPrefix("/api/"), "EAPI path must start with /api/")
        let digest = Insecure.MD5.hash(data: Data(
            "nobody\(apiPath)use\(payloadJson)md5forencrypt".utf8
        )).map { String(format: "%02x", $0) }.joined()
        let plain = "\(apiPath)\(separator)\(payloadJson)\(separator)\(digest)"
        let input = Data(plain.utf8)

        var output = Data(count: input.count + kCCBlockSizeAES128)
        var length = 0
        let status = output.withUnsafeMutableBytes { out in
            input.withUnsafeBytes { src in
                CCCrypt(
                    CCOperation(kCCEncrypt),
                    CCAlgorithm(kCCAlgorithmAES),
                    CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
                    key, key.count, nil,
                    src.baseAddress, input.count,
                    out.baseAddress, out.count, &length
                )
            }
        }
        precondition(status == kCCSuccess, "EAPI encryption failed")
        return output.prefix(length).map { String(format: "%02x", $0) }.joined()
    }
}
