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
    
    var color: Color {
        switch self {
        case .general: return .gray
        case .refinement: return .purple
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
        NavigationSplitView {
            // Sidebar
            List(selection: $selectedTab) {
                Section {
                    ForEach(SettingsTab.allCases) { tab in
                        NavigationLink(value: tab) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(tab.color.gradient)
                                        .frame(width: 28, height: 28)
                                    Image(systemName: tab.icon)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                                Text(tab.rawValue)
                                    .font(.system(size: 13))
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 160, ideal: 200, max: 240)
        } detail: {
            // Content
            Group {
                switch selectedTab {
                case .general:
                    GeneralSettingsView(
                        settings: settings,
                        diagnostics: diagnostics,
                        onRequestPermissions: onRequestPermissions
                    )
                case .refinement:
                    RefinementSettingsView(
                        settings: settings,
                        isTesting: $isTesting,
                        testResult: $testResult,
                        onTest: onTest,
                        onSave: onSave
                    )
                }
            }
            .navigationTitle(selectedTab.rawValue)
            .background(Color(NSColor.textBackgroundColor))
        }
        .frame(minWidth: 700, minHeight: 500)
    }
}

private struct GeneralSettingsView: View {
    @Bindable var settings: AppSettings
    let diagnostics: PermissionDiagnostics
    let onRequestPermissions: @MainActor () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PermissionStatusCard(
                    isGranted: diagnostics.isFullyGranted,
                    onRequestPermissions: onRequestPermissions
                )
                
                VStack(alignment: .leading, spacing: 16) {
                    Text("外观")
                        .font(.headline)
                    
                    Picker("外观模式", selection: $settings.theme) {
                        ForEach(AppTheme.allCases) { theme in
                            Label(theme.rawValue, systemImage: theme.icon)
                                .tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    
                    Text("选择 SpeakAudio 的视觉风格。日间模式将以白色显示悬浮窗，夜间模式则为黑色。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(NSColor.controlBackgroundColor).opacity(0.3))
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
                        .fill(Color(NSColor.controlBackgroundColor).opacity(0.3))
                )
            }
            .padding(40)
        }
    }
}

private struct RefinementSettingsView: View {
    @Bindable var settings: AppSettings
    @Binding var isTesting: Bool
    @Binding var testResult: String?
    let onTest: @MainActor () async -> String
    let onSave: @MainActor () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                RefinementServiceStatusHeader(settings: settings)
                
                LLMProviderList(settings: settings, onSave: onSave)
                
                if let selectedID = settings.selectedServiceID,
                   let index = settings.llmServices.firstIndex(where: { $0.id == selectedID }) {
                    LLMConfigCard(
                        instance: $settings.llmServices[index],
                        isTesting: $isTesting,
                        testResult: $testResult,
                        onTest: onTest,
                        onSave: onSave
                    )
                    .opacity(settings.llmEnabled ? 1.0 : 0.6)
                    .disabled(!settings.llmEnabled)
                } else if !settings.llmServices.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "cursorarrow.click.badge.clock")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("请从侧边列表选择一个活跃的服务")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 40)
                }
            }
            .padding(40)
        }
    }
}

private struct RefinementServiceStatusHeader: View {
    @Bindable var settings: AppSettings
    
    private var isConfigured: Bool {
        settings.llmConfiguration != nil
    }
    
    var body: some View {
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
                Text(settings.llmEnabled ? (isConfigured ? "正在为您的转录提供智能优化。" : "已启用但未选中有效服务。") : "已禁用。转录结果将直接输出。")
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
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(NSColor.controlBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(settings.llmEnabled ? (isConfigured ? Color.green.opacity(0.3) : Color.orange.opacity(0.4)) : Color.clear, lineWidth: 1)
        )
    }
}

private struct LLMProviderList: View {
    @Bindable var settings: AppSettings
    let onSave: @MainActor () -> Void
    @State private var showingAddSheet = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("已添加的供应商")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddSheet = true
                } label: {
                    Label("添加", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
            
            if settings.llmServices.isEmpty {
                Button {
                    showingAddSheet = true
                } label: {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: "plus.square.dashed")
                                .font(.title)
                            Text("点击添加首个 LLM 供应商")
                        }
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 20)
                        Spacer()
                    }
                    .background(RoundedRectangle(cornerRadius: 12).stroke(style: StrokeStyle(lineWidth: 1, dash: [4])))
                }
                .buttonStyle(.plain)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(settings.llmServices) { service in
                            ProviderCard(
                                service: service,
                                isSelected: settings.selectedServiceID == service.id,
                                onSelect: { settings.selectedServiceID = service.id },
                                onDelete: { deleteService(service) }
                            )
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .sheet(isPresented: $showingAddSheet) {
            AddProviderSheet(settings: settings, onSave: onSave)
        }
    }
    
    private func deleteService(_ service: LLMServiceInstance) {
        settings.llmServices.removeAll(where: { $0.id == service.id })
        if settings.selectedServiceID == service.id {
            settings.selectedServiceID = settings.llmServices.first?.id
        }
        onSave()
    }
}

private struct ProviderCard: View {
    let service: LLMServiceInstance
    let isSelected: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: iconForType(service.type))
                    .foregroundStyle(isSelected ? .white : Color.accentColor)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.white)
                }
            }
            
            Spacer()
            
            Text(service.name)
                .font(.system(size: 13, weight: .bold))
                .lineLimit(1)
                .foregroundStyle(isSelected ? .white : .primary)
            
            Text(service.model)
                .font(.system(size: 10, design: .monospaced))
                .lineLimit(1)
                .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
        }
        .padding(12)
        .frame(width: 140, height: 100)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? Color.accentColor : Color(NSColor.controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.clear : Color.primary.opacity(0.1), lineWidth: 1)
        )
        .onTapGesture(perform: onSelect)
        .contextMenu {
            Button("删除", role: .destructive, action: onDelete)
        }
    }
    
    private func iconForType(_ type: LLMProviderType) -> String {
        switch type {
        case .openai: return "sparkles"
        case .anthropic: return "leaf.fill"
        case .localOllama, .localLMStudio: return "desktopcomputer"
        case .custom: return "terminal.fill"
        }
    }
}

private struct AddProviderSheet: View {
    @Bindable var settings: AppSettings
    let onSave: () -> Void
    @Environment(\.dismiss) var dismiss
    
    @State private var name: String = ""
    @State private var type: LLMProviderType = .openai
    @State private var baseURL: String = ""
    @State private var apiKey: String = ""
    @State private var model: String = ""
    
    var body: some View {
        VStack(spacing: 20) {
            Text("添加 LLM 供应商")
                .font(.headline)
            
            Form {
                TextField("名称", text: $name, prompt: Text("例如：我的 DeepSeek"))
                
                Picker("类型", selection: $type) {
                    Text("OpenAI").tag(LLMProviderType.openai)
                    Text("Anthropic").tag(LLMProviderType.anthropic)
                    Text("Ollama (本地)").tag(LLMProviderType.localOllama)
                    Text("LM Studio (本地)").tag(LLMProviderType.localLMStudio)
                    Text("自定义").tag(LLMProviderType.custom)
                }
                .onChange(of: type) { _, newType in
                    baseURL = newType.defaultBaseURL
                    if newType == .localOllama { model = "llama3" }
                    else if newType == .localLMStudio { model = "model-id" }
                }
                
                TextField("Base URL", text: $baseURL)
                
                if type != .localOllama && type != .localLMStudio {
                    SecureField("API Key", text: $apiKey)
                }
                
                TextField("Model ID", text: $model)
            }
            .formStyle(.grouped)
            
            HStack {
                Button("取消") { dismiss() }
                Spacer()
                Button("添加") {
                    let newService = LLMServiceInstance(
                        name: name.isEmpty ? type.rawValue.capitalized : name,
                        type: type,
                        baseURL: baseURL,
                        apiKey: apiKey,
                        model: model
                    )
                    settings.llmServices.append(newService)
                    settings.selectedServiceID = newService.id
                    onSave()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(baseURL.isEmpty || model.isEmpty)
            }
        }
        .padding()
        .frame(width: 400)
    }
}

private struct LLMConfigCard: View {
    @Binding var instance: LLMServiceInstance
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
                    Image(systemName: "slider.horizontal.3")
                        .font(.title2)
                        .foregroundStyle(Color.accentColor)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("配置详情")
                        .font(.headline)
                    Text("针对当前选中的供应商及其端点设置。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(20)
            
            Divider()
            
            // Form body
            VStack(spacing: 16) {
                InputField(title: "Service Name", text: $instance.name, prompt: "Name", onSave: onSave)
                InputField(title: "Base URL", text: $instance.baseURL, prompt: "https://...", onSave: onSave)
                if instance.type != .localOllama && instance.type != .localLMStudio {
                    SecureInputField(title: "API Key", text: $instance.apiKey, prompt: "sk-...", onSave: onSave)
                }
                InputField(title: "Model ID", text: $instance.model, prompt: "gpt-4o", onSave: onSave)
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
                            Text("握手中...")
                        } else {
                            Image(systemName: "sparkles.rectangle")
                            Text("测试")
                        }
                    }
                    .frame(minWidth: 60)
                }
                .disabled(isTesting || instance.baseURL.isEmpty)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(16)
            .background(Color(NSColor.textBackgroundColor).opacity(0.3))
        }
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(NSColor.controlBackgroundColor)).shadow(color: .black.opacity(0.05), radius: 5, y: 2))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.05), lineWidth: 1))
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
