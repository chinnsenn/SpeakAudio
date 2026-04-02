/**
 * [INPUT]: 依赖 AppKit 的 NSWindow 与 SwiftUI Hosting，依赖 OnboardingView
 * [OUTPUT]: 对外提供 OnboardingWindowController，管理引导窗口生命周期
 * [POS]: Settings 模块的窗口外壳，由全局权限状态缺失时唤起
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import SwiftUI

@MainActor
final class OnboardingWindowController: NSWindowController {
    init(diagnostics: PermissionDiagnostics) {
        var windowRef: NSWindow?
        let contentView = OnboardingView(diagnostics: diagnostics) {
            windowRef?.close()
        }
        
        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(contentViewController: hostingController)
        windowRef = window
        
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.isMovableByWindowBackground = true
        window.center()
        
        super.init(window: window)
        shouldCascadeWindows = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func present() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
