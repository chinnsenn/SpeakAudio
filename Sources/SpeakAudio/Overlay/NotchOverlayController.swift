/**
 * [INPUT]: 依赖 OverlayViewModel 状态与 NSScreen 刘海几何确定宿主屏
 * [OUTPUT]: 对外提供 NotchOverlayController，接管灵动岛弹出/收回
 * [POS]: Overlay 模块的核心控制器，协同 OverlayView 实现自适应高度的灵动感
 * [PROTOCOL]: 变更时更新此头部，通过 Notch 状态同步更新 OverlayView
 */

import AppKit
import SwiftUI

@MainActor
final class NotchOverlayController {
    /// 刘海内部状态，脱离 AppModel 的业务状态
    enum OverlayNotchState {
        case idle
        case recording(text: String, level: CGFloat)
        case processing(text: String)
    }

    private let viewModel = OverlayViewModel()
    private var observers: [NSObjectProtocol] = []

    /// 我们自研的无裁剪液态刘海渲染引擎
    private var windowController: NotchWindowController?

    init() {
        installObservers()
        synchronizeWindow(allowWindowCreation: false, animated: false)
    }

    deinit {
        let center = NotificationCenter.default
        for observer in observers {
            center.removeObserver(observer)
        }
    }

    private func installObservers() {
        let center = NotificationCenter.default
        let names: [NSNotification.Name] = [
            NSApplication.didChangeScreenParametersNotification,
            NSApplication.didBecomeActiveNotification,
            NSWorkspace.activeSpaceDidChangeNotification,
        ]

        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.synchronizeWindow(
                        allowWindowCreation: false,
                        animated: self.viewModel.isVisible
                    )
                }
            }
        }
    }

    private func synchronizeWindow(allowWindowCreation: Bool, animated: Bool) {
        guard let screen = NSScreen.target else { return }
        let geometry = screen.notchGeometry

        if animated, viewModel.geometry != geometry {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                viewModel.geometry = geometry
            }
        } else {
            viewModel.geometry = geometry
        }

        if let windowController {
            if windowController.screen !== screen {
                windowController.updateScreen(screen)
            }
            return
        }

        guard allowWindowCreation else { return }
        
        // 渲染 SwiftUI 根视图，让其完全填充托管窗口且绝对顶部对齐（否则它会在 400 高度内居中漂移）
        let rootView = OverlayRootView(model: viewModel)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            
        windowController = NotchWindowController(screen: screen, rootView: rootView)
    }
    
    func update(state: OverlayNotchState) {
        synchronizeWindow(allowWindowCreation: true, animated: viewModel.isVisible)
        
        switch state {
        case .recording(let text, let level):
            windowController?.show()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                viewModel.text = text
                viewModel.level = level
                viewModel.isVisible = true
            }
            
        case .processing(let text):
            windowController?.show()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                viewModel.text = text
                viewModel.level = 0.05
                viewModel.isVisible = true
            }

        case .idle:
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                viewModel.isVisible = false
            }
            // 延迟一点关闭 Window 保证缩回动画播完
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                if !self.viewModel.isVisible {
                    self.windowController?.hide()
                }
            }
        }
    }
}
