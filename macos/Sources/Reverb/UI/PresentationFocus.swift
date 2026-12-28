import AppKit
import SwiftUI

extension View {
    /// 横向分页保留相邻页的阅读位置，只让当前页参与键盘导航。
    func pagerFocus(active: Bool) -> some View {
        disabled(!active).accessibilityHidden(!active)
    }

    /// 浏览型窗口、面板首次打开时，先让窗口接收按键。表单和系统对话框沿用自己的焦点。
    func neutralInitialFocus() -> some View {
        background(InitialFocusAnchor().frame(width: 0, height: 0))
    }
}

private struct InitialFocusAnchor: NSViewRepresentable {
    func makeNSView(context: Context) -> InitialFocusView { InitialFocusView() }
    func updateNSView(_ view: InitialFocusView, context: Context) {}
}

/// 只观察承载当前视图的窗口。切换到别的 App、返回父窗口、刷新布局都不重新取走焦点。
final class InitialFocusView: NSView {
    private var waiting = true

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self)
        guard let window else { return }
        center.addObserver(self, selector: #selector(opened), name: NSWindow.didBecomeKeyNotification, object: window)
        center.addObserver(self, selector: #selector(closed), name: NSWindow.willCloseNotification, object: window)
        if window.isKeyWindow { opened() }
    }

    // 设置窗关闭后可能继续复用原来的内容视图。
    @objc private func closed() { waiting = true }

    @objc private func opened() {
        guard waiting, let window else { return }
        waiting = false
        let opening = ProcessInfo.processInfo.systemUptime
        // SwiftUI 在 didBecomeKey 的同一轮为首个控件分配焦点。只在这轮结束后处理一次。
        DispatchQueue.main.async { [weak self, weak window] in
            guard let self, let window, self.window === window, !self.waiting,
                  window.isKeyWindow, window.attachedSheet == nil,
                  !NSWorkspace.shared.isVoiceOverEnabled, !NSWorkspace.shared.isSwitchControlEnabled,
                  let responder = window.firstResponder, responder !== window,
                  !(responder is NSText), !(responder is NSTextInputClient) else { return }
            if let event = NSApp.currentEvent, event.timestamp > opening,
               [.keyDown, .keyUp, .leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) { return }
            window.makeFirstResponder(nil)
        }
    }
}
