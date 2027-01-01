import AppKit
import CoreImage

// Local-only verification, independent of the installed app and its keychain.
let linuxLab = CommandLine.arguments.contains("--ubuntu")
let providers = CommandLine.arguments.dropFirst().filter { ["netease","bilibili"].contains($0) }
final class Panel: NSObject {
    let box = NSStackView()
    let image = NSImageView()
    let status = NSTextField(labelWithString: "正在申请二维码…")
    let button = NSButton(title:"刷新二维码",target:nil,action:nil)
    let name: String
    var lastStatus = ""
    var task: Process?
    var verified = false

    init(_ name: String, _ title: String) {
        self.name = name
        super.init()
        box.orientation = .vertical
        box.spacing = 10
        let label = NSTextField(labelWithString:title)
        label.font = .boldSystemFont(ofSize:17)
        image.imageScaling = .scaleNone
        image.widthAnchor.constraint(equalToConstant:270).isActive = true
        image.heightAnchor.constraint(equalToConstant:270).isActive = true
        status.textColor = .secondaryLabelColor
        button.target = self
        button.action = #selector(start)
        for item in [label,image,status,button] { box.addArrangedSubview(item) }
        start()
    }

    @objc func start() {
        stop()
        image.image = nil
        lastStatus = ""
        status.stringValue = "正在申请二维码…"
        let p = Process(), pipe = Pipe()
        if linuxLab {
            let root = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Caches/Reverb-Desktop-QA/l/rv/ssh.config")
            p.executableURL = URL(fileURLWithPath:"/usr/bin/ssh")
            p.arguments = ["-T", "-F", root.path, "-o", "BatchMode=yes", "lima-rv",
                           "cd /tmp && bash desktop/tests/linux-account.sh " + name]
        } else {
            p.executableURL = URL(fileURLWithPath:"/usr/bin/python3")
            p.arguments = ["desktop/tests/login-check.py", name]
        }
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        task = p
        do { try p.run() } catch { status.stringValue = "请重试"; return }
        DispatchQueue.global().async {
            var partial = Data()
            while true {
                let d = pipe.fileHandleForReading.availableData
                if d.isEmpty {
                    DispatchQueue.main.async {
                        if p === self.task && self.lastStatus != "done" { self.update("network-error") }
                    }
                    break
                }
                partial += d
                while let end = partial.firstIndex(of:10) {
                    let value = String(decoding:partial[..<end],as:UTF8.self)
                    partial.removeSubrange(...end)
                    DispatchQueue.main.async {
                        if p === self.task { self.update(value) }
                    }
                }
            }
        }
    }
    func update(_ value: String) {
        if value.hasPrefix("https://") {
            let f = CIFilter(name:"CIQRCodeGenerator")!
            f.setValue(Data(value.utf8),forKey:"inputMessage")
            let code = f.outputImage!
            let scale = floor(230 / code.extent.width)
            let scaled = code.transformed(by:CGAffineTransform(scaleX:scale,y:scale))
            let size = scaled.extent.width
            let bitmap = CIContext().createCGImage(scaled,from:scaled.extent)!
            let picture = NSImage(size:NSSize(width:270,height:270))
            picture.lockFocus()
            NSColor.white.setFill()
            NSRect(x:0,y:0,width:270,height:270).fill()
            NSGraphicsContext.current!.cgContext.draw(bitmap,in:CGRect(x:floor((270-size)/2),y:floor((270-size)/2),width:size,height:size))
            picture.unlockFocus()
            image.image = picture
            status.stringValue = "请用对应的手机 App 扫码"
            return
        }
        if ["waiting","confirm","account-ok","restored"].contains(value) {
            if lastStatus != value { print(name, value); fflush(stdout) }
            lastStatus = value
            if value == "confirm" {status.stringValue = "请在手机上确认"}
            if value == "account-ok" || value == "restored" {
                image.image = nil
                status.stringValue = value == "account-ok" ? "已登录，正在验证重启恢复…" : "已恢复，正在验证内置音频连播…"
            }
            return
        }
        image.image = nil
        verified = ["verified","persistent","played"].contains(value)
        if verified {button.isEnabled = false}
        let results = ["verify-phone":"网易云要求额外确认（8821），请检查手机提示","verify-site":"网易云要求官网验证（8821），请在客户端继续","official-login":"网易云未签发凭据（8821），请稍后重新扫码","persistent":"已验证重启恢复，临时登录已清除","played":"登录、重启恢复及引导连播通过，已清除",
                       "restore-error":"登录已通过，重启恢复未通过","play-error":"登录及恢复已通过，连播未通过",
                       "storage-error":"无法保存登录，请检查钥匙串","clear-error":"未能清除临时登录",
                       "invalid-qr":"平台未签发有效二维码，请刷新","rejected":"平台未确认，请检查手机提示",
                       "no-session":"已确认，平台未返回登录凭据","network-error":"网络请求失败，请刷新重试",
                       "profile-error":"账号检查失败，请刷新重试","verified":"登录已验证，临时会话已释放","unverified":"已授权，未通过账号检查","expired":"二维码已过期，点下方刷新"]
        status.stringValue = results[value] ?? "未能完成，请重试"
        print(name, results[value] != nil ? value : "error"); lastStatus = "done"
        fflush(stdout)
    }
    func stop() {
        if task?.isRunning == true { task?.terminate() }
        task = nil
    }
}
final class Host: NSObject, NSWindowDelegate {
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:740,height:492),
                          styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
    let panels = ["bilibili","netease"].filter {
        providers.isEmpty || providers.contains($0)
    }.map { Panel($0, $0 == "bilibili" ? "哔哩哔哩" : "网易云音乐") }
    func show() {
        window.title = linuxLab ? "余音 · Ubuntu 登录与连播验收" : "余音 · 桌面版扫码验收"
        window.delegate = self
        window.isReleasedWhenClosed = false
        let root = NSStackView()
        root.orientation = .vertical
        root.spacing = 18
        let text = NSTextField(labelWithString:linuxLab ?
            "使用本机 Ubuntu 临时钥匙串验证登录和重启恢复，连播内置语音后清除。" :
            "仅检查账号是否登录成功。凭据只在本机内存中短暂使用，不读取歌单。")
        let row = NSStackView(views:panels.map{$0.box})
        row.spacing = 32
        root.addArrangedSubview(text)
        root.addArrangedSubview(row)
        window.contentView!.addSubview(root)
        root.translatesAutoresizingMaskIntoConstraints = false
        root.centerXAnchor.constraint(equalTo:window.contentView!.centerXAnchor).isActive = true
        root.centerYAnchor.constraint(equalTo:window.contentView!.centerYAnchor).isActive = true
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func windowWillClose(_ notification: Notification) {
        panels.forEach{$0.stop()}
        NSApp.terminate(nil)
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let host = Host()
host.show()
app.run()
