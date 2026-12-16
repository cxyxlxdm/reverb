import Foundation
import CryptoKit

/// B 站 WBI 签名(纯逻辑,两端共用、可单测)。与 Android `BilibiliWbi.kt` /
/// 鸿蒙 `BilibiliWbi.ets` 同一套算法与同一组向量。
///
/// 为什么需要它:2026-10-28 把 `x/space/<mid>/arc/search`(UP 主投稿列表)记成
/// 「被风控挡住,所以订阅 UP 主不做」—— 2026-12-14 复测推翻:挡住的不是接口,
/// 是没带签名。带正确 `w_rid` 的 `x/space/wbi/arc/search` 匿名即回 `code=0`
/// + 30 条,翻页也通;不带则 `-352` 或 HTTP 412。
///
/// ⚠️ 只给 space / dynamic 那一族端点用。`wbi/search/type` 本来就免签,而且带
/// Cookie 反而会被软拦成 `v_voucher` 零条(见 `BilibiliSource` 类注释)。
enum BilibiliWbi {
    /// 公开的 mixin key 重排表:取重排后的前 32 位。
    private static let mixinTable = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35,
        27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13,
        37, 48, 7, 16, 24, 55, 40, 61, 26, 17, 0, 1, 60, 51, 30, 4,
        22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11, 36, 20, 34, 44, 52
    ]

    /// 从 `wbi_img.img_url` / `sub_url` 取文件名(去扩展名)。
    static func keyOf(_ url: String) -> String {
        let name = (url as NSString).lastPathComponent
        guard let dot = name.firstIndex(of: ".") else { return name }
        return String(name[..<dot])
    }

    static func mixinKey(imgKey: String, subKey: String) -> String {
        let raw = Array((imgKey + subKey).utf8)
        var out = ""
        out.reserveCapacity(32)
        for i in mixinTable where i < raw.count && out.count < 32 {
            out.append(Character(UnicodeScalar(raw[i])))
        }
        return out
    }

    /// 过滤 `!'()*` 五个字符(对齐 B 站 Web 端编码前的清洗)。
    static func sanitize(_ value: String) -> String {
        var out = ""
        out.reserveCapacity(value.count)
        for ch in value where !"!'()*".contains(ch) { out.append(ch) }
        return out
    }

    /// 对齐 JS `encodeURIComponent`:不编码 `A-Za-z0-9-_.~`,空格编 `%20` 而不是 `+`。
    /// 不能用 `addingPercentEncoding`:它把 `~` 也编掉,签名当场对不上。
    static func percentEncode(_ s: String) -> String {
        let hex = Array("0123456789ABCDEF")
        var out = ""
        out.reserveCapacity(s.utf8.count * 3)
        for b in s.utf8 {
            let c = Int(b)
            if (48...57).contains(c) || (65...90).contains(c) || (97...122).contains(c)
                || c == 45 || c == 95 || c == 46 || c == 126 {
                out.append(Character(UnicodeScalar(c)!))
            } else {
                out.append("%")
                out.append(hex[c >> 4])
                out.append(hex[c & 0x0F])
            }
        }
        return out
    }

    /// 生成带 `wts` 与 `w_rid` 的完整 query(不含前导 `?`)。
    /// 调用方传的参数不应含 `wts` / `w_rid`,这里会覆盖。
    static func sign(_ params: [String: String], mixinKey: String,
                     wts: Int64 = Int64(Date().timeIntervalSince1970)) -> String {
        var all: [String: String] = [:]
        for (k, v) in params { all[k] = sanitize(v) }
        all["wts"] = String(wts)
        let query = all.keys.sorted().map { k in
            "\(percentEncode(k))=\(percentEncode(all[k] ?? ""))"
        }.joined(separator: "&")
        return "\(query)&w_rid=\(md5Hex(query + mixinKey))"
    }

    static func md5Hex(_ s: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(s.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
