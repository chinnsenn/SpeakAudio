/**
 * [INPUT]: 依赖 NotchWindow 提供原生宿主窗口，依赖 SwiftUI 根视图作为托管内容
 * [OUTPUT]: 对外提供 NotchWindowController，负责刘海窗口的尺寸、位置与显隐
 * [POS]: Overlay 模块的窗口编排器，为 NotchOverlayController 屏蔽 AppKit 细节
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Cocoa
import SwiftUI

@MainActor
class NotchWindowController: NSWindowController {

    // NotchDrop 中使用 200 作为充足的初始渲染高度
    private let notchHeight: CGFloat = 400
    private(set) var screen: NSScreen

    init(screen: NSScreen, rootView: some View) {
        self.screen = screen

        let window = NotchWindow(
            contentRect: screen.frame,
            styleMask: [.borderless, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        super.init(window: window)

        let hostingController = NSHostingController(rootView: rootView)
        self.contentViewController = hostingController

        applyWindowFrame(for: screen)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func updateScreen(_ screen: NSScreen) {
        self.screen = screen
        applyWindowFrame(for: screen)
    }

    // ASCII 分块注释: 顶部悬浮带的几何真相源只保留一份，避免主屏切换后出现双重计算漂移
    private func applyWindowFrame(for screen: NSScreen) {
        let screenFrame = screen.frame
        let windowRect = CGRect(
            x: screenFrame.origin.x,
            y: screenFrame.origin.y + screenFrame.height - notchHeight,
            width: screenFrame.width,
            height: notchHeight
        )
        window?.setFrame(windowRect, display: false)
    }

    func show() {
        window?.orderFrontRegardless()
    }
    
    func hide() {
        window?.orderOut(nil)
    }
}
