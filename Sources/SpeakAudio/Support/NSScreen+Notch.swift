/**
 * [INPUT]: 依赖 AppKit 的 NSScreen 属性，依赖 CoreGraphics 的主显示器查询能力
 * [OUTPUT]: 为 NSScreen 提供 notchSize、notchGeometry、hasNotch、isPrimaryDisplay 与 target 几何能力
 * [POS]: Support 模块的几何扩展，被 NotchOverlayController 用于确定顶部覆盖层宿主屏幕
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 *
 * Inspired by NotchDrop © 2024 秋星桥, MIT License
 */

import AppKit
import CoreGraphics

extension NSScreen {
    private var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    /// 计算刘海的物理尺寸
    var notchSize: CGSize {
        guard safeAreaInsets.top > 0 else { return .zero }
        
        // 获取菜单栏左右两侧的可视化区域
        // 在有刘海的 MacBook 上，这些区域由系统定义
        let leftW  = auxiliaryTopLeftArea?.width ?? 0
        let rightW = auxiliaryTopRightArea?.width ?? 0
        
        // 如果两侧都有区域，说明中间存在刘海
        guard leftW > 0, rightW > 0 else { return .zero }
        
        return CGSize(
            width:  frame.width - leftW - rightW,
            height: safeAreaInsets.top
        )
    }

    /// 判断当前屏幕是否有物理刘海
    var hasNotch: Bool { 
        notchSize != .zero 
    }

    /// 判断当前屏幕是否承载系统主菜单栏
    var isPrimaryDisplay: Bool {
        displayID == CGMainDisplayID()
    }

    /// 顶部覆盖层共享几何快照，避免各层重复从 NSScreen.main 各算各的
    var notchGeometry: NotchGeometry {
        NotchGeometry(
            screenFrame: frame,
            safeAreaTopInset: safeAreaInsets.top > 0 ? safeAreaInsets.top : 32,
            notchSize: notchSize
        )
    }

    /// 目标显示器：优先系统主屏，其次当前主窗口所在屏，再次刘海屏，最后任意可用屏
    static var target: NSScreen? { 
        NSScreen.screens.first(where: \.isPrimaryDisplay)
            ?? NSScreen.main
            ?? NSScreen.screens.first(where: \.hasNotch)
            ?? NSScreen.screens.first
    }
}
