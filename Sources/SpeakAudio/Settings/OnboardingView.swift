/**
 * [INPUT]: 依赖 SwiftUI/AppKit，依赖 PermissionDiagnostics
 * [OUTPUT]: 对外提供 OnboardingView 引导视图
 * [POS]: Settings 模块的授权引导界面，用户初次启动或权限缺失时拦截提醒
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import SwiftUI

struct OnboardingView: View {
    @Bindable var diagnostics: PermissionDiagnostics
    let onCompletion: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                appIconView
                Text("欢迎使用 SpeakAudio")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("在开始之前，我们需要获取这三项核心权限以确保顺畅的体验")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 24)

                        VStack(spacing: 16) {
                PermissionCard(
                    title: "辅助功能",
                    description: "全局读取焦点输入框并注入文本。",
                    icon: "keyboard",
                    state: diagnostics.items.first(where: { $0.id == "accessibility" })?.state ?? .missing,
                    onAuthorize: { diagnostics.requestAccessibility() }
                )
                PermissionCard(
                    title: "麦克风",
                    description: "捕获您的语音输入。",
                    icon: "mic.fill",
                    state: diagnostics.items.first(where: { $0.id == "microphone" })?.state ?? .missing,
                    onAuthorize: { diagnostics.requestMicrophone() }
                )
                PermissionCard(
                    title: "语音识别",
                    description: "将您的语音在本地端调用 Apple Speech 转义。",
                    icon: "waveform",
                    state: diagnostics.items.first(where: { $0.id == "speech-recognition" })?.state ?? .missing,
                    onAuthorize: { diagnostics.requestSpeechRecognition() }
                )
            }
            .padding(.horizontal, 40)

            Button(action: onCompletion) {
                Text(diagnostics.isFullyGranted ? "开始使用" : "暂不授权，继续")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(diagnostics.isFullyGranted ? .accentColor : .secondary)
            .controlSize(.large)
            .padding(.horizontal, 40)
            .padding(.bottom, 24)
            .animation(.easeInOut, value: diagnostics.isFullyGranted)
        }
        .frame(width: 540)
        .fixedSize()
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var appIconView: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }
}

private struct PermissionCard: View {
    let title: String
    let description: String
    let icon: String
    let state: PermissionItem.State
    let onAuthorize: () -> Void
    @State private var showHelp = false

    var isGranted: Bool { state == .granted }

    var body: some View {
        HStack(spacing: 16) {
            statusIconView
            textContentView
            Spacer()
            actionButtonView
        }
        .padding()
        .background(cardBackground)
        .overlay(cardBorder)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: state)
    }

    private var statusIconView: some View {
        ZStack {
            Circle()
                .fill(statusColor.opacity(0.15))
                .frame(width: 44, height: 44)
            Image(systemName: statusIcon)
                .font(.title2)
                .foregroundStyle(statusColor)
                .contentTransition(.symbolEffect(.replace))
        }
    }

    private var textContentView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            
            if state == .stale {
                staleGuidanceView
            } else {
                standardDescriptionView
            }

            if showHelp && title == "辅助功能" {
                helpTooltipView
            }
        }
    }

    private var staleGuidanceView: some View {
        Text("⚠️ 授权偏移：请在侧边列表点击 '-' 删除本 App，再重启 App 重新添加。")
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(.orange)
    }

    private var standardDescriptionView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            
            if title == "辅助功能" && state == .missing {
                Button(action: { showHelp.toggle() }) {
                    Text("授权遇到问题?")
                        .font(.caption2)
                        .foregroundStyle(Color.accentColor)
                        .underline()
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var helpTooltipView: some View {
        Text("提示：若系统列表已勾选但仍无效，请选中本 App 点击 '-' 删除，随后重启 App 重新添加。")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(8)
            .background(Color.accentColor.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
            .padding(.top, 4)
    }

    private var actionButtonView: some View {
        Group {
            if state != .granted {
                Button(state == .stale ? "去重置" : "去授权", action: onAuthorize)
                    .buttonStyle(.bordered)
                    .tint(state == .stale ? .orange : .accentColor)
            } else {
                Text("已授权")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.15), in: Capsule())
            }
        }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color(NSColor.controlBackgroundColor))
            .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 12)
            .stroke(isGranted ? Color.green.opacity(0.4) : (state == .stale ? Color.orange.opacity(0.4) : Color.clear), lineWidth: 1)
    }

    private var statusColor: Color {
        switch state {
        case .granted: return .green
        case .stale: return .orange
        case .missing: return .accentColor
        }
    }

    private var statusIcon: String {
        switch state {
        case .granted: return "checkmark"
        case .stale: return "exclamationmark.triangle.fill"
        case .missing: return icon
        }
    }
}
