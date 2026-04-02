/**
 * [INPUT]: 依赖 SwiftUI，依赖 AppSettings 与 LLMRefinementService 和 PermissionDiagnostics
 * [OUTPUT]: 对外提供 SettingsView 设置页
 * [POS]: Settings 模块的用户界面，被设置窗口承载
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Bindable var diagnostics: PermissionDiagnostics
    let onTest: @MainActor () async -> String
    let onRequestPermissions: @MainActor () -> Void
    let onSave: @MainActor () -> Void

    @State private var isTesting = false
    @State private var testResult: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PermissionStatusCard(
                    isGranted: diagnostics.isFullyGranted,
                    onRequestPermissions: onRequestPermissions
                )

                LLMConfigCard(
                    settings: settings,
                    isTesting: $isTesting,
                    testResult: $testResult,
                    onTest: onTest,
                    onSave: onSave
                )
            }
            .padding(32)
            // Add top padding offset to push content lower, respecting the transparent titlebar
            .padding(.top, 16)
        }
        .frame(width: 520, height: 550) 
        .background(Color(NSColor.windowBackgroundColor))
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
                    Text("输入与 OpenAI API 兼容的推理端点，配置自动保存。")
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
                InputField(title: "API Base URL", text: $settings.apiBaseURL, prompt: "https://api.openai.com/v1/", onSave: onSave)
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
            .background(Color(NSColor.textBackgroundColor).opacity(0.3)) // Subtle distinction for footer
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
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.body, design: .monospaced))
                .frame(width: 120, alignment: .trailing)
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
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.body, design: .monospaced))
                .frame(width: 120, alignment: .trailing)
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
