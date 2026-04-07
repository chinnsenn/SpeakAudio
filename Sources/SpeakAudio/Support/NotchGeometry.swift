/**
 * [INPUT]: 依赖 AppKit 的 NSScreen 几何数据，依赖 CoreGraphics 的 CGSize/CGRect
 * [OUTPUT]: 对外提供 NotchGeometry，统一描述刘海屏幕与顶部覆盖层布局参数
 * [POS]: Support 模块的几何真相源，被 Overlay 控制器与视图共同消费
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit

struct NotchGeometry: Equatable {
    let screenFrame: CGRect
    let safeAreaTopInset: CGFloat
    let notchSize: CGSize

    var hasHardwareNotch: Bool {
        notchSize != .zero
    }

    var topPadding: CGFloat {
        safeAreaTopInset + 8
    }

    var minimumIslandWidth: CGFloat {
        hasHardwareNotch ? notchSize.width : 200
    }

    var maximumIslandWidth: CGFloat {
        max(minimumIslandWidth, min(screenFrame.width * 0.58, 720))
    }

    static let fallback = NotchGeometry(
        screenFrame: .zero,
        safeAreaTopInset: 32,
        notchSize: .zero
    )
}
