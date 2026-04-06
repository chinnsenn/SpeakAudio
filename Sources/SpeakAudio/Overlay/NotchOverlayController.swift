/**
 * [INPUT]: 依赖 DynamicNotchKit 实现刘海交互，依赖 OverlayViewModel 驱动内容
 * [OUTPUT]: 对外提供 NotchOverlayController，接管刘海展开/收起逻辑
 * [POS]: Overlay 模块的新一代核心控制器，替代原有的 OverlayPanelController
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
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
        DynamicNotch(hoverBehavior: .all) { [weak self] in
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
        viewModel.theme = settings.theme
        // 注意：DynamicNotchKit 的背景在 NotchView 中硬编码为 .black，
        // 且未暴露修改接口。目前的「日间模式」将通过 OverlayRootView 内部的
        // 背景覆盖或文字对比度调整来实现。
    }
    
    /// 更新状态并驱动刘海动画
    /// - Parameter state: 映射后的刘海状态
    func update(state: OverlayNotchState) {
        switch state {
        case .recording(let text, let level):
            viewModel.text = text
            viewModel.level = level
            
            Task {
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
