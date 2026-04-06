/**
 * [INPUT]: 依赖 DynamicNotchKit 实现刘海交互，依赖 OverlayViewModel 驱动状态
 * [OUTPUT]: 对外提供 NotchOverlayController，接管灵动岛弹出/收回
 * [POS]: Overlay 模块的核心控制器，协同 OverlayView 实现自适应高度的灵动感
 * [PROTOCOL]: 变更时更新此头部，通过 Notch 状态同步更新 OverlayView
 */

import SwiftUI
import DynamicNotchKit

@MainActor
final class NotchOverlayController {
    /// 刘海内部状态，脱离 AppModel 的业务状态
    enum OverlayNotchState {
        case idle
        case recording(text: String, level: CGFloat)
        case processing(text: String)
    }

    /// 视图模型：驱动 SwiftUI 视图内容
    private let viewModel = OverlayViewModel()
    
    /// 配置中心
    private let settings: AppSettings

    /// 核心引擎：DynamicNotchKit 实例
    /// 需要明确指出泛型以满足初始化要求
    @MainActor
    private lazy var notch: DynamicNotch<OverlayRootView, EmptyView, EmptyView> = {
        DynamicNotch(hoverBehavior: .all, style: .notch) { [weak self] in
            guard let self else { return OverlayRootView(model: OverlayViewModel()) }
            return OverlayRootView(model: self.viewModel)
        }
    }()

    init(settings: AppSettings) {
        self.settings = settings
        updateAppearance()
        
        NotificationCenter.default.addObserver(
            forName: AppSettings.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateAppearance()
            }
        }
    }
    
    private func updateAppearance() {
        // Overlay 已经统一为深色流光模式，不再需要动态同步设置中的主题
    }
    
    /// 更新状态并驱动刘海动画
    /// - Parameter state: 映射后的刘海状态
    func update(state: OverlayNotchState) {
        switch state {
        case .recording(let text, let level):
            viewModel.text = text
            viewModel.level = level
            
            Task {
                // 使用更灵动的弹性动画展开
                await notch.expand(on: .target ?? .screens[0])
            }
            
        case .processing(let text):
            viewModel.text = text
            viewModel.level = 0.05
            
            Task {
                await notch.expand(on: .target ?? .screens[0])
            }

        case .idle:
            Task {
                await notch.hide()
            }
        }
    }
}
