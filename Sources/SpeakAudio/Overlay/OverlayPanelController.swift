/**
 * [INPUT]: 依赖 AppKit 的 NSPanel/NSVisualEffectView，依赖 OverlayViewModel 提供内容状态
 * [OUTPUT]: 对外提供 OverlayPanelController，控制底部悬浮胶囊的展示与动画
 * [POS]: Overlay 模块的窗口外壳，连接 AppModel 与 SwiftUI 视图
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import SwiftUI

@MainActor
final class OverlayPanelController {
    let viewModel = OverlayViewModel()

    private let panel: NSPanel
    private let hostingView: NSHostingView<OverlayRootView>

    init() {
        let rootView = OverlayRootView(model: viewModel)
        hostingView = NSHostingView(rootView: rootView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false

        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 280, height: 64),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffe嗯red,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isOpaque = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true

        let visualEffect = NSVisualEffectView()
        visualEffect.material = .hudWindow
        visualEffect.appearance = NSAppearance(named: .vibrantDark)
        visualEffect.state = .active
        visualEffect.blendingMode = .behindWindow
        visualEffect.wantsLayer = true
        visualEffect.layer?.cornerRadius = 32
        visualEffect.layer?.cornerCurve = .continuous
        visualEffect.layer?.masksToBounds = true

        panel.contentView = visualEffect
        visualEffect.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: visualEffect.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: visualEffect.trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: visualEffect.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: visualEffect.bottomAnchor)
        ])

        panel.contentView?.wantsLayer = true
    }

    func show(text: String) {
        viewModel.text = text
        resize(animated: false)
        positionAtBottomCenter()

        guard !panel.isVisible else {
            animateResize()
            return
        }

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        positionAtBottomCenter()
        animateEntrance()
    }

    func update(text: String? = nil, level: CGFloat? = nil) {
        if let text {
            viewModel.text = text
            animateResize()
        }
        if let level {
            viewModel.level = level
        }
    }

    func hide() {
        guard panel.isVisible else { return }
        animateExit()
    }

    private func animateResize() {
        resize(animated: true)
    }

    private func resize(animated: Bool) {
        let width = measuredWidth(for: viewModel.text)
        var frame = panel.frame
        frame.size.width = width
        frame.size.height = 64
        frame.origin = bottomCenterOrigin(for: frame.size)

        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(frame, display: true)
            }
        } else {
            panel.setFrame(frame, display: true)
        }
    }

    private func measuredWidth(for text: String) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 19, weight: .semibold)
        ]
        let measured = ceil((text as NSString).size(withAttributes: attributes).width)
        let labelWidth = min(max(measured, 140), 540)
        return 20 + 48 + 16 + labelWidth + 20
    }

    private func positionAtBottomCenter() {
        let frame = NSRect(origin: bottomCenterOrigin(for: panel.frame.size), size: panel.frame.size)
        panel.setFrame(frame, display: true)
    }

    private func bottomCenterOrigin(for size: CGSize) -> CGPoint {
        let screen = NSScreen.main?.visibleFrame ?? .zero
        let x = screen.midX - size.width / 2
        let y = screen.minY + 42
        return CGPoint(x: x, y: y)
    }

    private func animateEntrance() {
        panel.contentView?.layer?.transform = CATransform3DMakeScale(0.92, 0.92, 1)
        let spring = CASpringAnimation(keyPath: "transform.scale")
        spring.fromValue = 0.92
        spring.toValue = 1.0
        spring.initialVelocity = 8
        spring.damping = 16
        spring.mass = 0.8
        spring.stiffness = 220
        spring.duration = 0.35
        panel.contentView?.layer?.add(spring, forKey: "scale")

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            panel.animator().alphaValue = 1
        }
    }

    private func animateExit() {
        let shrink = CABasicAnimation(keyPath: "transform.scale")
        shrink.fromValue = 1.0
        shrink.toValue = 0.88
        shrink.duration = 0.22
        shrink.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        panel.contentView?.layer?.add(shrink, forKey: "shrink")

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.22
            panel.animator().alphaValue = 0
        }, completionHandler: {
            self.panel.orderOut(nil)
            self.panel.alphaValue = 1
        })
    }
}
