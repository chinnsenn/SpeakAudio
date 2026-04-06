/**
 * [INPUT]: 依赖 SwiftUI 绘制胶囊、文本与波形，依赖 Foundation 的定时随机抖动
 * [OUTPUT]: 对外提供 OverlayRootView 与 OverlayViewModel
 * [POS]: Overlay 模块的视觉核心，被 OverlayPanelController 承载显示
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class OverlayViewModel {
    var text = "准备听写…"
    var level: CGFloat = 0.05
    var theme: AppTheme = .dark
    
    func textColor(for scheme: ColorScheme) -> Color {
        if theme == .light || (theme == .system && scheme == .light) {
            return .black.opacity(0.85)
        } else {
            return .white.opacity(0.96)
        }
    }
    
    func backgroundColor(for scheme: ColorScheme) -> Color {
        if theme == .light || (theme == .system && scheme == .light) {
            return .white
        } else {
            return .clear // 默认透出刘海容器的黑色
        }
    }
    
    func shouldShowLightBackground(for scheme: ColorScheme) -> Bool {
        return theme == .light || (theme == .system && scheme == .light)
    }
}

struct OverlayRootView: View {
    @Bindable var model: OverlayViewModel
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack(spacing: 16) {
            SiriWaveformView(level: model.level)
                .frame(width: 44, height: 44) // 稍微缩小以适应刘海紧凑感

            Text(model.text)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(model.textColor(for: colorScheme))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: 120, maxWidth: 480, alignment: .leading)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.text)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background {
            if model.shouldShowLightBackground(for: colorScheme) {
                Rectangle()
                    .fill(model.backgroundColor(for: colorScheme))
                    .padding(-50) // 必须覆盖底层的硬编码黑色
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
                // 1. 极光紫色底层 (Aurora Purple)
                RadialSphere(
                    color: Color(red: 0.61, green: 0.35, blue: 0.92),
                    time: time,
                    seed: 0.45,
                    level: level,
                    scale: 0.85
                )
                
                // 2. 核心深蓝色 (Midnight Blue)
                RadialSphere(
                    color: Color(red: 0.20, green: 0.47, blue: 0.96),
                    time: time,
                    seed: 0.12,
                    level: level,
                    scale: 0.75
                )
                
                // 3. 亮青色点缀 (Cyan Flare)
                RadialSphere(
                    color: Color(red: 0.00, green: 0.92, blue: 0.84),
                    time: time,
                    seed: 0.88,
                    level: level,
                    scale: 0.65
                )
                
                // 4. 粉紫色高亮 (Magenta Spark)
                RadialSphere(
                    color: Color(red: 0.95, green: 0.25, blue: 0.65),
                    time: time,
                    seed: 0.63,
                    level: level,
                    scale: 0.55
                )
            }
            .blur(radius: 6)
            .blendMode(.plusLighter)
        }
    }
}

private struct RadialSphere: View {
    let color: Color
    let time: Double
    let seed: Double
    let level: CGFloat
    let scale: CGFloat

    var body: some View {
        let xOffset = sin(time * 3.2 + seed * 20) * 8
        let yOffset = cos(time * 2.8 + seed * 15) * 6
        let expansion = 1.0 + sin(time * 4.5 + seed * 10) * 0.08 + level * 1.2
        
        Circle()
            .fill(
                RadialGradient(
                    colors: [color.opacity(0.85), color.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: 24
                )
            )
            .offset(x: xOffset, y: yOffset)
            .scaleEffect(scale * expansion)
            .opacity(0.8 + level * 0.2)
    }
}
