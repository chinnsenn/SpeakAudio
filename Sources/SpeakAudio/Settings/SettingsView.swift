/**
 * [INPUT]: 依赖 SwiftUI 表单，依赖 AppSettings 与 LLMRefinementService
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
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("LLM Refinement")
                    .font(.system(size: 24, weight: .bold, design: .rounded))

                VStack(alignment: .leading, spacing: 12) {
                    Text("API Base URL")
                        .font(.headline)
                    TextField("https://api.openai.com/v1/", text: $settings.apiBaseURL)
                        .textFieldStyle(.roundedBorder)

                    Text("API Key")
                        .font(.headline)
                    SecureField("sk-...", text: $settings.apiKey)
                        .textFieldStyle(.roundedBorder)

                    Text("Model")
                        .font(.headline)
                    TextField("gpt-4.1-mini", text: $settings.model)
                        .textFieldStyle(.roundedBorder)
                }

                HStack(spacing: 12) {
                    Button(isTesting ? "Testing..." : "Test") {
                        isTesting = true
                        Task {
                            await onTest()
                            isTesting = false
                        }
                    }
                    .disabled(isTesting)

                    Button("Save") {
                        onSave()
                    }
                    .keyboardShortcut(.defaultAction)
                }

                Divider()

                VStack(alignment: .leading, spacing: 14) {
                    Text("权限检查")
                        .font(.system(size: 20, weight: .bold, design: .rounded))

                    ForEach(diagnostics.items) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Circle()
                                .fill(item.state == .granted ? Color.green : Color.orange)
                                .frame(width: 10, height: 10)
                                .padding(.top, 5)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) {
                                    Text(item.title)
                                        .font(.headline)
                                    Text(item.state.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(item.state == .granted ? .green : .orange)
                                }

                                Text(item.detail)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        Button("刷新状态") {
                            onRefreshPermissions()
                        }

                        Button("请求缺失权限") {
                            onRequestPermissions()
                        }
                    }
                }
            }
            .padding(24)
        }
        .frame(width: 520, height: 520)
    }
}
