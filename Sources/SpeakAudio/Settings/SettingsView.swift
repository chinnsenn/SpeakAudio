/**
 * [INPUT]: 依赖 SwiftUI，依赖 AppSettings 与 LLMRefinementService 和 PermissionDiagnostics
 * [OUTPUT]: 对外提供 SettingsView 设置页 (多标签结构)
 * [POS]: Settings 模块的用户界面，被设置窗口承载，支持通用与校正 (Refinement) 配置切换
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "通用"
    case refinement = "校正"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .refinement: return "sparkles"
        }
    }
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Bindable var diagnostics: PermissionDiagnostics
    let onTest: @MainActor () async -> String
    let onRequestPermissions: @MainActor () -> Void
    let onSave: @MainActor () -> Void

    @State private var selectedTab: SettingsTab = .general
    @State private var isTesting = false
    @State private var testResult: String?

    var body: some View {
        VStack(spacing: 0) {
            // Custom Navigation Header
            HStack(spacing: 20) {
                ForEach(SettingsTab.allCases) { tab in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedTab = tab
                        }
                    } label: {
                        VStack(spacing: 6) {
                            HStack(spacing: 8) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 14, weight: .medium))
                                Text(tab.rawValue)
                                    .font(.system(size: 13, weight: .medium))
                            }
                            .foregroundStyle(selectedTab == tab ? Color.accentColor : .secondary)
                            
                            // Indicator
                            RoundedRectangle(cornerRadius: 1)
                                .fill(selectedTab == tab ? Color.accentColor : Color.clear)
                                .frame(height: 2)
                                .padding(.horizontal, 4)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.top, 44) // Offset for traffic lights
            .padding(.horizontal, 32)
            .padding(.bottom, 8)
            .background(Color(NSColor.windowBackgroundColor))
            
            Divider()
            
            // Content
            ZStack {
                Color(NSColor.windowBackgroundColor).ignoresSafeArea()
                
                if selectedTab == .general {
                    GeneralSettingsView(
                        diagnostics: diagnostics,
                        onRequestPermissions: onRequestPermissions
                    )
                    .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .trailing).combined(with: .opacity)))
                } else {
                    RefinementSettingsView(
                        settings: settings,
                        isTesting: $isTesting,
                        testResult: $testResult,
                        onTest: onTest,
                        onSave: onSave
                    )
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
        }
        .frame(width: 520, height: 480) 
    }
}

private struct GeneralSettingsView: View {
    let diagnostics: PermissionDiagnostics
    let onRequestPermissions: @MainActor () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PermissionStatusCard(
                    isGranted: diagnostics.isFullyGranted,
                    onRequestPermissions: onRequestPermissions
                )
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("关于系统集成")
                        .font(.headline)
                    Text("SpeakAudio 需要监听全系统的 Fn 按键事件并将转录文字直接注入到当前焦点。这需要「辅助功能」和「语音识别」等核心权限。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(4)
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(NSColor.controlBackgroundColor).opacity(0.5))
                )
            }
            .padding(32)
        }
    }
}

private struct RefinementSettingsView: View {
    @Bindable var settings: AppSettings
    @Binding var isTesting: Bool
    @Binding var testResult: String?
    let onTest: @MainActor () async -> String
    let onSave: @MainActor () -> Void
    
    private var isConfigured: Bool {
        settings.llmConfiguration != nil
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // LLM Status & Toggle Card
                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(settings.llmEnabled ? (isConfigured ? Color.green.opacity(0.15) : Color.orange.opacity(0.15)) : Color.gray.opacity(0.1))
                            .frame(width: 44, height: 44)
                        Image(systemName: settings.llmEnabled ? (isConfigured ? "sparkles" : "exclamationmark.triangle.fill") : "power.circle.fill")
                            .font(.title2)
                            .foregroundStyle(settings.llmEnabled ? (isConfigured ? .green : .orange) : .secondary)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("智能校正服务")
                            .font(.headline)
                        Text(settings.llmEnabled ? (isConfigured ? "正在为您的转录提供智能优化。" : "已启用但配置无效，请检查下方端点。") : "已禁用。转录结果将不经 AI 修正直接输出。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    
                    Spacer()
                    
                    Toggle("", isOn: $settings.llmEnabled)
                        .toggleStyle(.switch)
                        .scaleEffect(0.8)
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(NSColor.controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(settings.llmEnabled ? (isConfigured ? Color.green.opacity(0.3) : Color.orange.opacity(0.4)) : Color.clear, lineWidth: 1)
                )

                LLMConfigCard(
                    settings: settings,
                    isTesting: $isTesting,
                    testResult: $testResult,
                    onTest: onTest,
                    onSave: onSave
                )
                .opacity(settings.llmEnabled ? 1.0 : 0.6)
                .disabled(!settings.llmEnabled)
            }
            .padding(32)
        }
    }
}

private struct LLMConfigCard: View {
    @Bindable var settings: AppSettings
    @Binding var isTesting: Bool
    @Binding var testResult: String?
    let onTest: @MainActor () async -> String
    let onSave: @MainActor () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.1))
                        .frame(width: 44, height: 44)
                    Image(systemName: "cpu")
                        .font(.title2)
                        .foregroundStyle(Color.accentColor)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("LLM 端点配置")
                        .font(.headline)
                    Text("利用 OpenAI 兼容接口对识别文本进行智能校正与平滑处理。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(20)
            
            Divider()
            
            // Form body
            VStack(spacing: 16) {
                InputField(title: "Base URL", text: $settings.apiBaseURL, prompt: "https://api.openai.com/v1/", onSave: onSave)
                SecureInputField(title: "API Key", text: $settings.apiKey, prompt: "sk-proj-...", onSave: onSave)
                InputField(title: "Model ID", text: $settings.model, prompt: "gpt-4o-mini", onSave: onSave)
            }
            .padding(20)
            
            Divider()
            
            // Footer Action
            HStack {
                if let testResult {
                    Text(testResult)
                        .font(.caption)
                        .foregroundStyle(testResult.contains("成功") ? .green : .red)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button {
                    isTesting = true
                    testResult = nil
                    Task {
                        testResult = await onTest()
                        isTesting = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isTesting {
                            ProgressView().controlSize(.small)
                            Text("建立握手中...")
                        } else {
                            Image(systemName: "sparkles.rectangle")
                            Text("测试连接")
                        }
                    }
                    .frame(minWidth: 80)
                }
                .disabled(isTesting || settings.apiBaseURL.isEmpty || settings.apiKey.isEmpty)
                .buttonStyle(.borderedProminent)
                .tint(isTesting ? .secondary : .accentColor)
                .controlSize(.large)
                .animation(.easeInOut(duration: 0.2), value: isTesting)
            }
            .padding(16)
            .background(Color(NSColor.textBackgroundColor).opacity(0.3))
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(NSColor.controlBackgroundColor))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }
}

private struct InputField: View {
    let title: String
    @Binding var text: String
    let prompt: String
    let onSave: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            TextField("", text: $text, prompt: Text(prompt))
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .onChange(of: text) { _, _ in onSave() }
        }
    }
}

private struct SecureInputField: View {
    let title: String
    @Binding var text: String
    let prompt: String
    let onSave: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            SecureField("", text: $text, prompt: Text(prompt))
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .onChange(of: text) { _, _ in onSave() }
        }
    }
}

private struct PermissionStatusCard: View {
    let isGranted: Bool
    let onRequestPermissions: @MainActor () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(isGranted ? Color.green.opacity(0.15) : Color.orange.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: isGranted ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(isGranted ? .green : .orange)
                    .symbolEffect(.pulse, options: .repeating, isActive: !isGranted)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(isGranted ? "系统底层集成就绪" : "系统底层权限受限")
                    .font(.headline)
                Text(isGranted ? "全部权限申请完毕，您可以随时唤起语音注入面板。" : "正常执行任务需要所有基础系统权限的支持。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
            
            if !isGranted {
                Button("去修复", action: onRequestPermissions)
                    .buttonStyle(.bordered)
                    .tint(.orange)
            } else {
                Image(systemName: "checkmark")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.green)
                    .padding(.trailing, 8)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(NSColor.controlBackgroundColor))
                .shadow(color: isGranted ? Color.green.opacity(0.05) : Color.orange.opacity(0.1), radius: 5, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isGranted ? Color.green.opacity(0.3) : Color.orange.opacity(0.4), lineWidth: 1)
        )
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isGranted)
    }
}

