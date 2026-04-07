/**
 * [INPUT]: 依赖 AppKit 的 NSWindow/NSScreen 与 SwiftUI Hosting，依赖 OnboardingView 与完成回调
 * [OUTPUT]: 对外提供 OnboardingWindowController，管理引导窗口生命周期、真实尺寸收敛与初始落点
 * [POS]: Settings 模块的窗口外壳，由全局权限状态缺失时唤起
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import SwiftUI

@MainActor
final class OnboardingWindowController: NSWindowController {
    init(diagnostics: PermissionDiagnostics, onCompletion: @escaping @MainActor () -> Void) {
        var windowRef: NSWindow?
        let contentView = OnboardingView(diagnostics: diagnostics) {
            onCompletion()
            windowRef?.close()
        }
        
        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(contentViewController: hostingController)
        windowRef = window
        
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.isMovableByWindowBackground = true
        
        super.init(window: window)
        shouldCascadeWindows = false
        positionWindow()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func present() {
        positionWindow()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func positionWindow() {
        guard let window else { return }

        syncWindowSize(window)

        let screen = NSScreen.target ?? window.screen ?? NSScreen.main
        let anchorFrame = (screen ?? NSScreen.screens.first)?.frame ?? window.frame
        let visibleFrame = (screen ?? NSScreen.screens.first)?.visibleFrame ?? anchorFrame
        let phi = (1 + sqrt(5.0)) / 2

        var nextFrame = window.frame
        let centeredX = anchorFrame.midX - nextFrame.width / 2
        let goldenCenterY = anchorFrame.minY + anchorFrame.height / phi
        let goldenOriginY = goldenCenterY - nextFrame.height / 2

        let maxX = visibleFrame.maxX - nextFrame.width
        let maxY = visibleFrame.maxY - nextFrame.height

        nextFrame.origin.x = round(min(max(centeredX, visibleFrame.minX), maxX))
        nextFrame.origin.y = round(min(max(goldenOriginY, visibleFrame.minY), maxY))

        // 先用整块屏幕做视觉锚点，再用可视区域收口，避免中心点对齐后溢出屏幕。
        window.setFrameOrigin(nextFrame.origin)
    }

    private func syncWindowSize(_ window: NSWindow) {
        guard let contentView = window.contentView else { return }

        contentView.layoutSubtreeIfNeeded()
        let fittingSize = contentView.fittingSize
        guard fittingSize.width > 0, fittingSize.height > 0 else { return }

        let currentSize = window.frame.size
        guard currentSize != fittingSize else { return }

        // 先收敛到 SwiftUI 的真实尺寸，再做定位，避免用错误半宽半高计算中心点。
        window.setContentSize(fittingSize)
    }
}
