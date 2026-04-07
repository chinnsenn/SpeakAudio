/**
 * [INPUT]: 依赖 AppKit 的 NSWindow 边框样式与窗口层级能力
 * [OUTPUT]: 对外提供 NotchWindow，承载顶部刘海覆盖层的无边框窗口
 * [POS]: Overlay 模块的底层宿主窗口，被 NotchWindowController 配置并复用
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Cocoa

class NotchWindow: NSWindow {
    override init(
        contentRect: NSRect,
        styleMask: NSWindow.StyleMask,
        backing: NSWindow.BackingStoreType,
        defer flag: Bool
    ) {
        super.init(
            contentRect: contentRect,
            styleMask: styleMask,
            backing: backing,
            defer: flag
        )

        isOpaque = false
        alphaValue = 1
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        backgroundColor = NSColor.clear
        isMovable = false
        isReleasedWhenClosed = false // 核心修复：防止 hide() 之后内存被苹果原生机制悄咪咪回收，导致后续调用失效
        collectionBehavior = [
            .fullScreenAuxiliary,
            .stationary,
            .canJoinAllSpaces,
            .ignoresCycle,
        ]
        level = .statusBar + 8 // 悬浮在一切之上
        hasShadow = false
    }

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        true
    }
}
