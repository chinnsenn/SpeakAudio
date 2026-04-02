/**
 * [INPUT]: 依赖 SwiftUI，依赖 PermissionDiagnostics
 * [OUTPUT]: 对外提供 OnboardingView 引导视图
 * [POS]: Settings 模块的授权引导界面，用户初次启动或权限缺失时拦截提醒
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI

struct OnboardingView: View {
    @Bindable var diagnostics: PermissionDiagnostics
    let onCompletion: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Image(systemName: "waveform.circle.fill")
                    .resizable()
                    .frame(width: 60, height: 60)
                    .foregroundStyle(.tint)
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
                    isGranted: diagnostics.items.first(where: { $0.id == "accessibility" })?.state == .granted,
                    onAuthorize: { diagnostics.requestAccessibility() }
                )
                PermissionCard(
                    title: "麦克风",
                    description: "捕获您的语音输入。",
                    icon: "mic.fill",
                    isGranted: diagnostics.items.first(where: { $0.id == "microphone" })?.state == .granted,
                    onAuthorize: { diagnostics.requestMicrophone() }
                )
                PermissionCard(
                    title: "语音识别",
                    description: "将您的语音在本地端调用 Apple Speech 转义。",
                    icon: "waveform",
                    isGranted: diagnostics.items.first(where: { $0.id == "speech-recognition" })?.state == .granted,
                    onAuthorize: { diagnostics.requestSpeechRecognition() }
                )
            }
            .padding(.horizontal, 40)

            Button(action: onCompletion) {
                Text(diagnostics.isFullyGranted ? "开始探索" : "暂不授权，继续")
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
}

private struct PermissionCard: View {
    let title: String
    let description: String
    let icon: String
    let isGranted: Bool
    let onAuthorize: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(isGranted ? Color.green.opacity(0.15) : Color.accentColor.opacity(0.1))
                    .frame(width: 44, height: 44)
                Image(systemName: isGranted ? "checkmark" : icon)
                    .font(.title2)
                    .foregroundStyle(isGranted ? .green : .accentColor)
                    .contentTransition(.symbolEffect(.replace))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
            
            if !isGranted {
                Button("去授权", action: onAuthorize)
                    .buttonStyle(.bordered)
            } else {
                Text("已授权")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.15), in: Capsule())
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(NSColor.controlBackgroundColor))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isGranted ? Color.green.opacity(0.4) : Color.clear, lineWidth: 1)
        )
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isGranted)
    }
}
