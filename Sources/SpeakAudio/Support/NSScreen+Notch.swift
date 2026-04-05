/**
 * [INPUT]: 依赖 AppKit 的 NSScreen 属性
 * [OUTPUT]: 为 NSScreen 提供 notchSize 和 hasNotch 几何属性
 * [POS]: Support 模块的几何扩展，被 NotchOverlayController 用于确定刘海位置
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 * 
 * Inspired by NotchDrop © 2024 秋星桥, MIT License
 */

import AppKit

extension NSScreen {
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

    /// 目标显示器：当前主显示器
    static var target: NSScreen? { 
        NSScreen.main 
    }
}
