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
}

struct OverlayRootView: View {
    @Bindable var model: OverlayViewModel

    var body: some View {
        HStack(spacing: 14) {
            WaveformView(level: model.level)
                .frame(width: 44, height: 32)

            Text(model.text)
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.96))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: 160, maxWidth: 560, alignment: .leading)
                .animation(.easeInOut(duration: 0.25), value: model.text)
        }
        .padding(.horizontal, 20)
        .frame(height: 56)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.clear)
        )
    }
}

private struct WaveformView: View {
    let level: CGFloat

    private let weights: [CGFloat] = [0.5, 0.8, 1.0, 0.75, 0.55]
    private let seeds: [CGFloat] = [0.17, 0.41, 0.63, 0.79, 0.93]

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 4) {
                ForEach(Array(weights.enumerated()), id: \.offset) { index, weight in
                    let jitter = 1 + sin(time * 10 + Double(seeds[index] * 10)) * 0.04
                    let amplitude = max(0.18, min(1, level * weight * jitter))
                    let height = 8 + amplitude * 24

                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.98),
                                    Color.white.opacity(0.72)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 5.2, height: height)
                        .shadow(color: .white.opacity(0.16), radius: 3, y: 1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
