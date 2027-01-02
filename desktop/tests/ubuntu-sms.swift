import AppKit

// The secure fields and browser live on the Mac. No input goes into command
// arguments, the clipboard, terminal output, screenshots or test artifacts.
final class Host: NSObject, NSWindowDelegate {
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:510,height:235),
                          styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
    let field = NSSecureTextField()
    let status = NSTextField(labelWithString:"正在连接本机 Ubuntu…")
    let button = NSButton(title:"下一步",target:nil,action:nil)
    let task = Process(), input = Pipe(), output = Pipe()
    var code = false
    var done = false

    func show() throws {
        window.title = "余音 · Ubuntu 短信登录验收"
        window.delegate = self
        window.isReleasedWhenClosed = false
        let title = NSTextField(labelWithString:"哔哩哔哩 · 短信登录")
        title.font = .boldSystemFont(ofSize:18)
        let note = NSTextField(labelWithString:"仅在本机验证登录、重启恢复与引导语音连播，结束后清除临时凭据。")
        note.textColor = .secondaryLabelColor
        field.widthAnchor.constraint(equalToConstant:220).isActive = true
        field.isEnabled = false
        button.target = self
        button.action = #selector(submit)
        button.isEnabled = false
        button.keyEquivalent = "\r"
        let stack = NSStackView(views:[title,status,NSStackView(views:[field,button]),note])
        stack.orientation = .vertical
        stack.spacing = 18
        let view = window.contentView!
        view.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.centerXAnchor.constraint(equalTo:view.centerXAnchor).isActive = true
        stack.centerYAnchor.constraint(equalTo:view.centerYAnchor).isActive = true
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        task.executableURL = URL(fileURLWithPath:"/usr/bin/env")
        task.arguments = ["node","desktop/tests/ubuntu-sms.cjs"]
        task.standardInput = input
        task.standardOutput = output
        task.standardError = FileHandle.nullDevice
        try task.run()
        DispatchQueue.global().async {
            var partial = Data()
            while true {
                let d = self.output.fileHandleForReading.availableData
                if d.isEmpty { break }
                partial += d
                while let end = partial.firstIndex(of:10) {
                    let line = String(decoding:partial[..<end],as:UTF8.self)
                    partial.removeSubrange(...end)
                    DispatchQueue.main.async { self.update(line) }
                }
            }
            DispatchQueue.main.async { if !self.done { self.update("disconnected") } }
        }
    }
    @objc func submit() {
        guard !done && button.isEnabled else { return }
        let value = field.stringValue
        guard value.range(of:code ? "^[0-9]{6}$" : "^1[3-9][0-9]{9}$",options:.regularExpression) != nil else {
            status.stringValue = code ? "请输入 6 位数字验证码" : "请输入 +86 手机号，限 11 位数字"
            return
        }
        field.stringValue = ""
        field.isEnabled = false
        button.isEnabled = false
        status.stringValue = code ? "正在验证登录…" : "正在打开浏览器…"
        do { try input.fileHandleForWriting.write(contentsOf:Data((value+"\n").utf8)) }
        catch { update("disconnected") }
    }
    func update(_ line:String) {
        guard !done else { return }
        if line.range(of:#"^http://127\.0\.0\.1:[0-9]{1,5}/[a-f0-9]{48}$"#,options:.regularExpression) != nil,
           let url = URL(string:line), NSWorkspace.shared.open(url) {
            status.stringValue = "请在浏览器手动完成验证，然后返回此窗口"
            print("slider-opened")
            fflush(stdout)
            return
        }
        let text = ["ready":"输入 +86 手机号，完成浏览器验证后将发送一条短信",
                    "sent":"已发送短信，请在 5 分钟内输入 6 位验证码","wrong-code":"验证码有误，请重新输入",
                    "account-ok":"已登录，正在新进程中恢复会话…","restored":"已恢复，正在验证语音连播…",
                    "played":"登录、恢复和连播均通过","persistent":"登录和恢复通过","play-error":"已恢复，连播未通过",
                    "restore-error":"登录成功，恢复失败","unverified":"未能确认登录","no-session":"未取得登录凭据",
                    "storage-error":"钥匙串写入失败","verify-failed":"滑块验证失败","rejected":"平台未接受此次请求",
                    "too-frequent":"操作频繁，请稍后再试","expired":"验证码或挑战已过期","clear-error":"清理失败",
                    "network-error":"网络请求失败","disconnected":"连接已结束","cancelled":"已取消"]
        let rejection = line.range(of:#"^rejected:-?[0-9]{1,10}(?::(limit|slider))?$"#,options:.regularExpression) != nil
        let key = rejection ? "rejected" : text[line] != nil ? line : "disconnected"
        print(rejection ? line : key)
        fflush(stdout)
        let detail = line.hasSuffix(":limit") ? "平台提示操作过于频繁" : line.hasSuffix(":slider") ? "平台提示验证失败" : text[key]!
        status.stringValue = detail + (rejection ? " (\(line.dropFirst(9).prefix(while: { $0 != ":" })))" : "")
        if ["ready","sent","wrong-code"].contains(key) {
            code = key != "ready"
            field.placeholderString = code ? "6 位验证码" : "11 位手机号"
            field.isEnabled = true
            button.title = code ? "登录" : "下一步"
            button.isEnabled = true
            NSApp.activate(ignoringOtherApps:true)
            window.makeKeyAndOrderFront(nil)
            window.makeFirstResponder(field)
        } else if !["account-ok","restored"].contains(key) {
            done = true
            field.stringValue = ""
            field.isEnabled = false
            button.isEnabled = false
            DispatchQueue.main.asyncAfter(deadline:.now()+6) { self.window.close() }
        }
    }
    func windowWillClose(_ notification: Notification) {
        field.stringValue = ""
        try? input.fileHandleForWriting.close()
        NSApp.terminate(nil)
    }
}
guard ProcessInfo.processInfo.environment["CI"] == nil else { exit(2) }
signal(SIGPIPE,SIG_IGN)
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let host = Host()
try host.show()
app.run()
