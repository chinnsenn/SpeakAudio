/**
 * [INPUT]: 依赖 AppKit 的 NSWindow 与 SwiftUI Hosting，依赖 SettingsView 展示表单
 * [OUTPUT]: 对外提供 SettingsWindowController，管理设置窗口生命周期
 * [POS]: Settings 模块的窗口外壳，由菜单栏动作唤起
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    init(contentView: SettingsView) {
        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "SpeakAudio Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.setContentSize(NSSize(width: 1040, height: 720))
        window.center()
        window.identifier = NSUserInterfaceItemIdentifier("settings.window")
        window.setAccessibilityIdentifier("settings.window")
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
