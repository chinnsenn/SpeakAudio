/**
 * [INPUT]: 依赖 SwiftUI 绘制流光背景、自适应高度布局，依赖 Observation 与 NotchGeometry 驱动状态
 * [OUTPUT]: 对外提供 OverlayRootView 与 OverlayViewModel
 * [POS]: Overlay 模块的灵动岛视觉核心，实现 iPhone 级别的流光溢彩与自适应高度
 * [PROTOCOL]: 变更时更新此头部，检查 CLAUDE.md 并同步 NotchOverlayController
 */

import Foundation
import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class OverlayViewModel {
    struct LayoutMetrics: Equatable {
        let islandWidth: CGFloat
        let textColumnWidth: CGFloat
        let expansionProgress: CGFloat
    }

    private let waveformWidth: CGFloat = 32
    private let waveformSpacing: CGFloat = 16
    private let horizontalPadding: CGFloat = 22 * 2
    private let minimumTextWidth: CGFloat = 80

    var text = "准备听写…"
    var level: CGFloat = 0.05
    var isVisible = false
    var geometry = NotchGeometry.fallback

    var islandWidth: CGFloat {
        layoutMetrics.islandWidth
    }

    var textColumnWidth: CGFloat {
        layoutMetrics.textColumnWidth
    }

    var layoutMetrics: LayoutMetrics {
        let measuredTextWidth = measureSingleLineTextWidth(for: text)
        let chromeWidth = horizontalPadding + waveformWidth + waveformSpacing
        let desiredWidth = measuredTextWidth + chromeWidth
        let resolvedWidth = min(max(desiredWidth, geometry.minimumIslandWidth), geometry.maximumIslandWidth)
        let span = max(geometry.maximumIslandWidth - geometry.minimumIslandWidth, 1)
        let progress = min(max((resolvedWidth - geometry.minimumIslandWidth) / span, 0), 1)

        return LayoutMetrics(
            islandWidth: resolvedWidth,
            textColumnWidth: max(resolvedWidth - chromeWidth, minimumTextWidth),
            expansionProgress: progress
        )
    }

    var layoutAnimation: Animation {
        switch layoutMetrics.expansionProgress {
        case ..<0.18:
            return .spring(response: 0.24, dampingFraction: 0.92)
        case ..<0.55:
            return .spring(response: 0.34, dampingFraction: 0.84)
        default:
            return .spring(response: 0.48, dampingFraction: 0.78)
        }
    }
    
    func textColor(for scheme: ColorScheme) -> Color {
        return .white.opacity(0.96) // 永恒白：在刘海黑色基底上保持高对比度
    }
    
    func shouldShowLightBackground(for scheme: ColorScheme) -> Bool {
        return false // 永不开启浅色模式，锁定深色流光风格
    }

    // ASCII 分块注释: 用单行文本测量决定“先横向变宽，后纵向换行”的阈值
    private func measureSingleLineTextWidth(for text: String) -> CGFloat {
        guard !text.isEmpty else { return minimumTextWidth }

        let measured = NSString(string: text).size(
            withAttributes: [.font: NSFont.systemFont(ofSize: 17, weight: .medium)]
        ).width
        return ceil(measured)
    }
}

struct OverlayRootView: View {
    @Bindable var model: OverlayViewModel
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let metrics = model.layoutMetrics

        VStack(spacing: 0) {
            if model.isVisible {
                HStack(spacing: 16) {
                    // 迷你波形指示器
                    SiriWaveformView(level: model.level)
                        .frame(width: 32, height: 32)
                        .layoutPriority(0)
                    
                    Text(model.text)
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .lineSpacing(4)
                        .foregroundStyle(model.textColor(for: colorScheme))
                        .lineLimit(nil)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true) // 强制 Text 对外伸展真实垂直高度
                        .frame(width: metrics.textColumnWidth, alignment: .leading)
                        .layoutPriority(1)
                        .contentTransition(.interpolate)
                        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: model.text)
                }
                .fixedSize(horizontal: false, vertical: true) // 强迫水平栈接纳内部真实高度，拒绝向 Native 层骗报低高度
                .padding(.horizontal, 22)
                // 核心：把原本推走整个根视图的 safeAreaInsets 挪到黑外壳【内部】，这样我们的黑色果冻背景就能直达天花板（y=0），从物理刘海里“无缝长出来”
                .padding(.top, model.geometry.topPadding)
                .padding(.bottom, 20)
                // 核心：默认等于物理刘海宽度，内容增长时先平滑拓宽，触顶后再自然增高
                .frame(width: metrics.islandWidth)
                .background {
                    OrganicNotchBackground(level: model.level, geometry: model.geometry)
                }
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
                .padding(.bottom, 40) // 为阴影预留窗口底部空间
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.8, anchor: .top).combined(with: .opacity),
                    removal: .scale(scale: 0.8, anchor: .top).combined(with: .opacity)
                ))
            }
        }
        .animation(model.layoutAnimation, value: metrics)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: model.geometry)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: model.level)
        .animation(.spring(response: 0.4, dampingFraction: 0.65), value: model.isVisible)
        // 外部由 NSHostingView 原生拉伸接管
    }
}

private struct SiriFluidBackground: View {
    let level: CGFloat

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            
            Canvas { context, size in
                let colors: [Color] = [
                    Color(red: 0.61, green: 0.35, blue: 0.92), // Aurora Purple
                    Color(red: 0.20, green: 0.47, blue: 0.96), // Midnight Blue
                    Color(red: 0.00, green: 0.92, blue: 0.84), // Cyan Flare
                    Color(red: 0.95, green: 0.25, blue: 0.65)  // Magenta Spark
                ]
                
                for (index, color) in colors.enumerated() {
                    let seed = Double(index) * 1.5
                    let xOffset = CGFloat(sin(time * 1.2 + seed)) * (size.width * 0.4)
                    let yOffset = CGFloat(cos(time * 0.8 + seed)) * (size.height * 0.3)
                    let scale = 1.0 + CGFloat(sin(time * 2.0 + seed)) * 0.1 + (level * 0.5)
                    
                    let rect = CGRect(
                        x: size.width / 2 + xOffset - (size.width * 0.3 * scale),
                        y: size.height / 2 + yOffset - (size.height * 0.3 * scale),
                        width: size.width * 0.6 * scale,
                        height: size.height * 0.8 * scale
                    )
                    
                    context.blendMode = .plusLighter
                    context.fill(Path(ellipseIn: rect), with: .radialGradient(
                        Gradient(colors: [color.opacity(0.7), color.opacity(0)]),
                        center: CGPoint(x: rect.midX, y: rect.midY),
                        startRadius: 0,
                        endRadius: rect.width / 2
                    ))
                }
            }
        }
    }
}

private struct SiriWaveformView: View {
    let level: CGFloat

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            
            ZStack {
                // 配色方案与背景一致，但动态更剧烈以突出「灵动」
                Group {
                    RadialSphere(color: Color(red: 0.61, green: 0.35, blue: 0.92), time: time, seed: 0, level: level)
                    RadialSphere(color: Color(red: 0.20, green: 0.47, blue: 0.96), time: time, seed: 1, level: level)
                    RadialSphere(color: Color(red: 0.00, green: 0.92, blue: 0.84), time: time, seed: 2, level: level)
                    RadialSphere(color: Color(red: 0.95, green: 0.25, blue: 0.65), time: time, seed: 3, level: level)
                }
            }
            .blur(radius: 4)
            .blendMode(.plusLighter)
        }
    }
}

private struct RadialSphere: View {
    let color: Color
    let time: Double
    let seed: Double
    let level: CGFloat

    var body: some View {
        // 模拟液态流动的非线性位移
        let xOffset = CGFloat(sin(time * 2.5 + seed * 1.5)) * (10 + level * 5)
        let yOffset = CGFloat(cos(time * 2.1 + seed * 1.2)) * (8 + level * 4)
        let scale = 0.6 + CGFloat(sin(time * 3.0 + seed)) * 0.1 + (level * 1.5)
        
        Circle()
            .fill(
                RadialGradient(
                    colors: [color.opacity(0.9), color.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: 16
                )
            )
            .offset(x: xOffset, y: yOffset)
            .scaleEffect(scale)
            .opacity(0.7 + level * 0.3)
    }
}

// MARK: - Lakr233 NotchDrop 有机结合渲染层
private struct OrganicNotchBackground: View {
    let level: CGFloat
    let geometry: NotchGeometry
    
    // 我们设计的动态岛本体底角圆弧设定（在刘海屏它是直挂底部，无刘海时它是全包裹药丸）
    private let cornerRadius: CGFloat = 24
    
    var body: some View {
        let shape = UnevenRoundedRectangle(
            bottomLeadingRadius: cornerRadius,
            bottomTrailingRadius: cornerRadius
        )

        ZStack {
            // 顶部永远贴住屏幕上沿，只保留底部圆角，避免超出刘海后出现难以理解的肩部曲线
            shape
                .fill(Color.black)

            SiriFluidBackground(level: level)
                .blur(radius: 12)
                .opacity(0.7)
                .clipShape(shape)
        }
    }
}
