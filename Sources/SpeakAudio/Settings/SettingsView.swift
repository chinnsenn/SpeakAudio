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
    let onRefreshPermissions: @MainActor () -> Void
    let onRequestPermissions: @MainActor () -> Void
    let onSave: @MainActor () -> Void

    @State private var isTesting = false

    var body: some View {
        TabView {
            // ----------------------------------------------------
            // Tab 1: AI 配置
            // ----------------------------------------------------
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
                    Text("输入与 OpenAI API 兼容的推理端点。配置修改将自动保存流转，无需手动确认。")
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
            .tabItem {
                Label("AI 配置", systemImage: "waveform.badge.magnifyingglass")
            }

            // ----------------------------------------------------
            // Tab 2: 系统权限
            // ----------------------------------------------------
            Form {
                Section {
                    ForEach(diagnostics.items) { item in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: item.state == .granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(item.state == .granted ? .green : .orange)
                                .font(.title2)
                                .symbolEffect(.pulse, options: .repeating, isActive: item.state != .granted)
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(item.title)
                                        .font(.system(.body, design: .rounded).weight(.semibold))
                                    Text(item.state.title)
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(item.state == .granted ? Color.green.opacity(0.15) : Color.orange.opacity(0.15))
                                        .foregroundStyle(item.state == .granted ? .green : .orange)
                                        .clipShape(Capsule())
                                }

                                Text(item.detail)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("系统集成状态")
                        .font(.headline)
                        .bold()
                        .padding(.bottom, 2)
                } footer: {
                    Text("核心守护进程依赖辅助功能以监听全局快捷键，并需要麦克风权限捕获语音缓冲。")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }

                Section {
                    HStack(spacing: 12) {
                        Spacer()
                        Button(action: onRefreshPermissions) {
                            Label("刷新状态", systemImage: "arrow.triangle.2.circlepath")
                        }
                        Button(action: onRequestPermissions) {
                            Label("前往系统设置", systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(diagnostics.items.allSatisfy { $0.state == .granted })
                    }
                }
            }
            .formStyle(.grouped)
            .tabItem {
                Label("系统权限", systemImage: "lock.shield")
            }
        }
        .frame(width: 520, height: 440)
    }
}
