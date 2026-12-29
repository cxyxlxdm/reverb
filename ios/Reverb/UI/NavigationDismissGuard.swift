import SwiftUI
import UIKit

/// 仅在草稿有改动时接管本层 sheet 的拖拽关闭。下层的设置页与播放器沿用原委托。
struct NavigationDismissGuard: UIViewControllerRepresentable {
    let dirty: Bool
    let attempted: () -> Void

    final class Probe: UIViewController, UIAdaptivePresentationControllerDelegate {
        var attempted: (() -> Void)?
        private weak var sheet: UIPresentationController?
        private weak var previous: UIAdaptivePresentationControllerDelegate?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            update()
        }

        func update() {
            guard attempted != nil, viewIfLoaded?.window != nil else { restore(); return }
            var host = parent
            while let current = host, current.presentingViewController == nil { host = current.parent }
            guard let controller = host?.presentationController, controller.delegate !== self else { return }
            restore()
            sheet = controller
            previous = controller.delegate
            controller.delegate = self
        }
        func restore() {
            if let sheet, sheet.delegate === self { sheet.delegate = previous }
            sheet = nil
            previous = nil
        }
        func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
            attempted == nil
        }
        func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
            attempted?()
        }
    }

    func makeUIViewController(context: Context) -> Probe { Probe() }
    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.attempted = dirty ? attempted : nil
        probe.update()
    }
    static func dismantleUIViewController(_ probe: Probe, coordinator: ()) { probe.restore() }
}
