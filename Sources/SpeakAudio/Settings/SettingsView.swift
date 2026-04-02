/**
 * [INPUT]: 依赖 SwiftUI 表单，依赖 AppSettings 与 LLMRefinementService 和 PermissionDiagnostics
 * [OUTPUT]: 对外提供 SettingsView 设置页
 * [POS]: Settings 模块的用户界面，被设置窗口承载
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Bindable var diagnostics: PermissionDiagnostics
    let onTest: @MainActor () async -> Void
    let onRequestPermissions: @MainActor () -> Void
    let onSave: @MainActor () -> Void

    @State private var isTesting = false

    var body: some View {
        Form {
            Section {
                TextField("API Base URL:", text: $settings.apiBaseURL, prompt: Text("https://api.openai.com/v1/"))
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: settings.apiBaseURL) { _, _ in onSave() }

                SecureField("API Key:", text: $settings.apiKey, prompt: Text("sk-proj-..."))
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: settings.apiKey) { _, _ in onSave() }

                TextField("Model ID:", text: $settings.model, prompt: Text("gpt-4o-mini"))
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: settings.model) { _, _ in onSave() }
            } header: {
                Text("LLM 端点配置")
                    .font(.headline)
                    .bold()
                    .padding(.bottom, 2)
            } footer: {
                Text("输入与 OpenAI API 兼容的推理端点。配置修改将自动立即生效。")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }

            Section {
                HStack {
                    Spacer()
                    Button {
                        isTesting = true
                        Task {
                            await onTest()
                            isTesting = false
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isTesting {
                                ProgressView().controlSize(.small)
                                Text("校验中...")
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
                    .animation(.easeInOut(duration: 0.2), value: isTesting)
                }
            }
        }
        .formStyle(.grouped)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Divider()
                HStack(spacing: 8) {
                    Circle()
                        .fill(diagnostics.isFullyGranted ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                        .symbolEffect(.pulse, options: .repeating, isActive: !diagnostics.isFullyGranted)
                    
                    Text(diagnostics.isFullyGranted ? "系统底层集成完毕" : "部分权限受限")
                        .font(.caption)
                        .foregroundStyle(diagnostics.isFullyGranted ? .secondary : .primary)
                    
                    Spacer()
                    
                    if !diagnostics.isFullyGranted {
                        Button("修复权限...", action: onRequestPermissions)
                            .buttonStyle(.link)
                            .font(.caption.weight(.semibold))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(Color(NSColor.windowBackgroundColor))
            }
        }
        .frame(width: 480, height: 380)
    }
}
