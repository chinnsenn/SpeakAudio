/**
 * [INPUT]: 依赖 SwiftUI 绘制流光背景、自适应高度布局，依赖 Observation 驱动状态
 * [OUTPUT]: 对外提供 OverlayRootView 与 OverlayViewModel
 * [POS]: Overlay 模块的灵动岛视觉核心，实现 iPhone 级别的流光溢彩与自适应高度
 * [PROTOCOL]: 变更时更新此头部，检查 CLAUDE.md 并同步 NotchOverlayController
 */

import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class OverlayViewModel {
    var text = "准备听写…"
    var level: CGFloat = 0.05
    
    func textColor(for scheme: ColorScheme) -> Color {
        return .white.opacity(0.96) // 永恒白：在刘海黑色基底上保持高对比度
    }
    
    func shouldShowLightBackground(for scheme: ColorScheme) -> Bool {
        return false // 永不开启浅色模式，锁定深色流光风格
    }
}

struct OverlayRootView: View {
    @Bindable var model: OverlayViewModel
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack(spacing: 16) {
            // 迷你波形指示器
            SiriWaveformView(level: model.level)
                .frame(width: 32, height: 32)
            
            Text(model.text)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(model.textColor(for: colorScheme))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: 80, maxWidth: 400, alignment: .leading)
                .animation(.spring(response: 0.4, dampingFraction: 0.82), value: model.text)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background {
            // 锁定深色方案：白色背景在刘海屏上不和谐，因此不再使用
            SiriFluidBackground(level: model.level)
                .blur(radius: 12)
                .opacity(0.7) // 恒定深色流光透明度
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: model.level)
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
