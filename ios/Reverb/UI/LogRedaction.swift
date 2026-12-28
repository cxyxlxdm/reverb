import Foundation

/// 旧版本和轮转文件也经过同一层过滤。敏感字段按整行隐藏，避免只截掉带空格凭据的第一段。
enum LogRedaction {
    nonisolated static func preview(_ text: String) -> String {
        let sensitive = #"(?im)^[^\r\n]*(?:authorization|bearer\s|basic\s+[a-z0-9+/=]{8}|cookie|sessdata|bili_jct|csrf|token|passw(?:or)?d|secret|api[_-]?key|access[_-]?key|qrcode[_-]?key|credentials?|密码|口令|凭据|\[BiliAuth\]|[?&][^\s=]+\s*=)[^\r\n]*$"#
        let address = #"(?i)\b[a-z][a-z0-9+.-]*(?:://|%3a%2f%2f)[^\s<>]*"#
        guard let fields = try? NSRegularExpression(pattern: sensitive, options: [.anchorsMatchLines]),
              let links = try? NSRegularExpression(pattern: address) else { return "" }
        let filtered = fields.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text),
                                                       withTemplate: "[…]")
        return links.stringByReplacingMatches(in: filtered, range: NSRange(filtered.startIndex..., in: filtered),
                                              withTemplate: "[…]")
    }
}
