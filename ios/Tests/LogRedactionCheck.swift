import Foundation

// swiftc ios/Reverb/UI/LogRedaction.swift ios/Tests/LogRedactionCheck.swift -o /tmp/logcheck && /tmp/logcheck
@main
enum LogRedactionCheck {
    static func main() {
        let cases = [
            "Authorization: Basic dGVzdA==", "Cookie: synthetic", "access_token=sample",
            "https://user:example@example.test/rss?sig=sample", "private://account/path",
            "https%3A%2F%2Fexample.test%2Ffeed", "secret = sample", "Password: two words"
        ]
        for line in cases {
            precondition(LogRedaction.preview("A\n" + line + "\nB") == "A\n[…]\nB")
        }
        precondition(LogRedaction.preview("playback ready") == "playback ready")
    }
}
