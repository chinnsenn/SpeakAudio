/**
 * [INPUT]: 依赖 SwiftUI，依赖 AppSettings 与 PermissionDiagnostics, 以及 LLMDiscoveryService
 * [OUTPUT]: 对外提供 SettingsView 设置页 (三栏结构)
 * [POS]: Settings 模块的用户界面，被设置窗口承载
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case correctionEngines = "Correction Engines"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .correctionEngines: return "cube.box.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .general: return .gray
        case .correctionEngines: return .teal
        }
    }
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Bindable var diagnostics: PermissionDiagnostics
    let onTest: @MainActor () async -> String
    let onRequestPermissions: @MainActor () -> Void
    let onSave: @MainActor () -> Void

    @State private var selectedTab: SettingsTab? = .correctionEngines
    @State private var isTesting = false
    @State private var testResult: String?
    
    var body: some View {
        VStack(spacing: 0) {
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
                                        .frame(width: 24, height: 24)
                                    Image(systemName: tab.icon)
                                        .font(.system(size: 12, weight: .semibold))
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
            .navigationSplitViewColumnWidth(min: 160, ideal: 180, max: 240)
            
        } content: {
            if selectedTab == .general {
                List {
                    Text("通用设置项目")
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 100)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 300)
            } else if selectedTab == .correctionEngines {
                CorrectionEngineListView(settings: settings, onSave: onSave)
                    .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 340)
            } else {
                Text("Select an item").foregroundStyle(.secondary)
            }
        } detail: {
            // Detail Content
            Group {
                if selectedTab == .general {
                    GeneralSettingsView(
                        settings: settings,
                        diagnostics: diagnostics,
                        onRequestPermissions: onRequestPermissions
                    )
                } else if selectedTab == .correctionEngines {
                    CorrectionEngineDetailView(
                        settings: settings,
                        isTesting: $isTesting,
                        testResult: $testResult,
                        onTest: onTest,
                        onSave: onSave
                    )
                } else {
                    Text("Select an item").foregroundStyle(.secondary)
                }
            }
            .navigationTitle(selectedTab?.rawValue ?? "")
            .background(Color(NSColor.textBackgroundColor))
        }
        
        Divider()
        
        HStack {
            Text("All changes saved")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Spacer()
            
            Button("Close") {
                NSApplication.shared.keyWindow?.close()
            }
            .keyboardShortcut(.escape, modifiers: [])
            .buttonStyle(.bordered)
            
            Button("Save") {
                onSave()
                NSApplication.shared.keyWindow?.close()
            }
            .keyboardShortcut(.defaultAction)
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(NSColor.windowBackgroundColor))
        }
        .frame(minWidth: 960, minHeight: 650)
    }
}

// MARK: - General Settings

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
                    Text("系统集成与唤起")
                        .font(.headline)
                    
                    Text("SpeakAudio 需要监听全系统按键并将转录文字直接注入到当前焦点。这需要「辅助功能」权限的支持。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(4)
                    
                    Divider()
                        .padding(.vertical, 4)
                    
                    HotkeyRecorderView(hotkey: $settings.hotkey)
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(NSColor.controlBackgroundColor).opacity(0.3))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                )
            }
            .padding(40)
            .frame(maxWidth: 800)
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

// MARK: - Correction Engine List Column

private struct CorrectionEngineListView: View {
    @Bindable var settings: AppSettings
    let onSave: @MainActor () -> Void
    
    @State private var showingAddCorrectionEngineSheet = false
    @State private var searchQuery = ""
    
    var filteredCorrectionEngines: [CorrectionEngineInstance] {
        if searchQuery.isEmpty { return settings.correctionEngines }
        return settings.correctionEngines.filter { $0.name.localizedCaseInsensitiveContains(searchQuery) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            List(selection: $settings.selectedCorrectionEngineID) {
                ForEach(filteredCorrectionEngines) { service in
                    CorrectionEngineItemRow(service: service)
                        .tag(service.id)
                }
            }
            .listStyle(.inset)
            .searchable(text: $searchQuery, prompt: "Search correction engines...")
            
            Divider()
            
            HStack(spacing: 8) {
                Button {
                    showingAddCorrectionEngineSheet = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundColor(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                
                Button {
                    if let selected = settings.selectedCorrectionEngineID {
                        settings.correctionEngines.removeAll(where: { $0.id == selected })
                        settings.selectedCorrectionEngineID = settings.correctionEngines.first?.id
                        onSave()
                    }
                } label: {
                    Image(systemName: "minus")
                        .foregroundColor(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .disabled(settings.selectedCorrectionEngineID == nil)
                
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .sheet(isPresented: $showingAddCorrectionEngineSheet) {
            AddCorrectionEngineSheet(settings: settings, onSave: onSave)
        }
    }
}

private struct CorrectionEngineItemRow: View {
    let service: CorrectionEngineInstance
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconForType(service.type))
                .foregroundColor(.accentColor)
                .font(.system(size: 16))
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(service.name)
                    .font(.body)
                    .lineLimit(1)
                
                HStack {
                    if service.type == .custom {
                        Text("CUSTOM")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.secondary.opacity(0.2))
                            .cornerRadius(4)
                    } else {
                        Text(service.type.rawValue.capitalized)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }
            Spacer()
            if service.isEnabled {
                Circle()
                    .fill(Color.green)
                    .frame(width: 6, height: 6)
            }
        }
        .padding(.vertical, 4)
    }
    
    private func iconForType(_ type: CorrectionEngineType) -> String {
        switch type {
        case .openai: return "sparkles"
        case .anthropic: return "cpu"
        case .googleGemini: return "star.circle.fill"
        case .deepseek: return "brain.head.profile"
        case .moonshot: return "moon.stars.fill"
        case .openrouter: return "network"
        case .azureOpenAI: return "cloud.fill"
        case .githubCopilot: return "curlybraces"
        case .localOllama, .localLMStudio: return "desktopcomputer"
        case .custom: return "terminal.fill"
        }
    }
}

// MARK: - Add Correction Engine Sheet

private struct AddCorrectionEngineSheet: View {
    @Bindable var settings: AppSettings
    let onSave: () -> Void
    @Environment(\.dismiss) var dismiss
    
    @State private var name: String = ""
    @State private var type: CorrectionEngineType = .openai
    @State private var baseURL: String = ""
    @State private var apiKey: String = ""
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Add Correction Engine")
                .font(.headline)
            
            Form {
                TextField("Name", text: $name, prompt: Text("e.g. My DeepSeek"))
                
                Picker("Engine Type", selection: $type) {
                    Text("OpenAI").tag(CorrectionEngineType.openai)
                    Text("Anthropic").tag(CorrectionEngineType.anthropic)
                    Text("Google Gemini").tag(CorrectionEngineType.googleGemini)
                    Text("DeepSeek").tag(CorrectionEngineType.deepseek)
                    Text("Moonshot / Kimi").tag(CorrectionEngineType.moonshot)
                    Text("OpenRouter").tag(CorrectionEngineType.openrouter)
                    Text("Azure OpenAI").tag(CorrectionEngineType.azureOpenAI)
                    Text("GitHub Copilot").tag(CorrectionEngineType.githubCopilot)
                    Text("Ollama (Local)").tag(CorrectionEngineType.localOllama)
                    Text("LM Studio (Local)").tag(CorrectionEngineType.localLMStudio)
                    Text("Custom").tag(CorrectionEngineType.custom)
                }
                .onChange(of: type) { _, newType in
                    baseURL = newType.defaultBaseURL
                }
                
                TextField("Base URL (Optional)", text: $baseURL)
                
                if type != .localOllama && type != .localLMStudio {
                    SecureField("API Key", text: $apiKey)
                }
            }
            .formStyle(.grouped)
            
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Add") {
                    let newService = CorrectionEngineInstance(
                        name: name.isEmpty ? type.rawValue.capitalized : name,
                        type: type,
                        baseURL: baseURL,
                        apiKey: apiKey,
                        selectedModelID: nil,
                        availableModels: [],
                        isEnabled: true
                    )
                    settings.correctionEngines.append(newService)
                    settings.selectedCorrectionEngineID = newService.id
                    onSave()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 400)
    }
}

// MARK: - Details Column

private struct CorrectionEngineDetailView: View {
    @Bindable var settings: AppSettings
    @Binding var isTesting: Bool
    @Binding var testResult: String?
    let onTest: @MainActor () async -> String
    let onSave: @MainActor () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            if let selectedID = settings.selectedCorrectionEngineID,
               let index = settings.correctionEngines.firstIndex(where: { $0.id == selectedID }) {
                CorrectionEngineEditorPanel(
                    service: $settings.correctionEngines[index],
                    isGlobalEnabled: $settings.correctionEngineEnabled,
                    isTesting: $isTesting,
                    testResult: $testResult,
                    onTest: onTest,
                    onSave: onSave
                )
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "cube.box")
                        .font(.system(size: 48))
                        .foregroundStyle(.tertiary)
                    Text("No Engine Selected")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct CorrectionEngineEditorPanel: View {
    @Binding var service: CorrectionEngineInstance
    @Binding var isGlobalEnabled: Bool
    @Binding var isTesting: Bool
    @Binding var testResult: String?
    let onTest: @MainActor () async -> String
    let onSave: @MainActor () -> Void
    
    @State private var isFetchingCorrectionModels = false
    @State private var modelSearchQuery = ""
    
    var filteredCorrectionModels: [CorrectionEngineModelInfo] {
        if modelSearchQuery.isEmpty { return service.availableModels }
        return service.availableModels.filter { $0.id.localizedCaseInsensitiveContains(modelSearchQuery) }
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(service.name)
                                .font(.title2.weight(.bold))
                            if service.type == .custom {
                                Text("CUSTOM")
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.2))
                                    .cornerRadius(6)
                            } else {
                                Text("Active")
                                    .font(.system(size: 11, weight: .semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.teal.opacity(0.2))
                                    .foregroundColor(.teal)
                                    .cornerRadius(6)
                            }
                        }
                        Text("\(service.type.rawValue.capitalized) models supported")
                            .font(.callout)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    VStack {
                        Toggle("", isOn: $service.isEnabled)
                            .toggleStyle(.switch)
                    }
                }
                
                Divider()
                
                // Auth & Endpoint Form
                VStack(alignment: .leading, spacing: 16) {
                    InputField(title: "API Key", text: $service.apiKey, prompt: "sk-...", isSecure: true, onSave: onSave)
                    InputField(title: "Base URL (Optional)", text: $service.baseURL, prompt: service.type.defaultBaseURL, isSecure: false, onSave: onSave)
                    
                    HStack(spacing: 12) {
                        Button {
                            Task {
                                isTesting = true
                                testResult = nil
                                let result = await onTest()
                                testResult = result
                                isTesting = false
                            }
                        } label: {
                            HStack(spacing: 6) {
                                if isTesting {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: "bolt.fill").foregroundColor(.yellow)
                                }
                                Text(isTesting ? "Testing..." : "Verify Connection")
                            }
                        }
                        .disabled(isTesting || (service.apiKey.isEmpty && service.type != .localOllama && service.type != .localLMStudio))
                        
                        if let res = testResult {
                            Text(res)
                                .font(.caption)
                                .foregroundColor(res.localizedCaseInsensitiveContains("成功") || res.localizedCaseInsensitiveContains("ok") || res.localizedCaseInsensitiveContains("success") ? .green : .red)
                                .lineLimit(2)
                        }
                    }
                    .padding(.top, 4)
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(NSColor.controlBackgroundColor)))
                
                // Models Section
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Models")
                            .font(.headline)
                        Spacer()
                        Button {
                            Task { await fetchCorrectionModels() }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.down.circle")
                                Text("Fetch")
                            }
                        }
                        .disabled(isFetchingCorrectionModels || (service.baseURL.isEmpty && service.type != .localOllama && service.type != .localLMStudio))
                    }
                    
                    if isFetchingCorrectionModels {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text("Fetching available models...").foregroundColor(.secondary)
                            Spacer()
                        }
                        .padding()
                    } else if service.availableModels.isEmpty {
                        Text("No models fetched yet. Click Fetch to retrieve available models.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .center)
                            .background(RoundedRectangle(cornerRadius: 12).stroke(style: StrokeStyle(lineWidth: 1, dash: [4])))
                    } else {
                        VStack(spacing: 0) {
                            HStack {
                                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                                TextField("Search models...", text: $modelSearchQuery)
                                    .textFieldStyle(.plain)
                            }
                            .padding(10)
                            .background(Color(NSColor.windowBackgroundColor))
                            
                            Divider()
                            
                            ScrollView {
                                LazyVStack(spacing: 0) {
                                    ForEach(filteredCorrectionModels) { model in
                                        ModelRow(model: model, isSelected: service.selectedModelID == model.id) {
                                            service.selectedModelID = model.id
                                            onSave()
                                        }
                                        Divider().padding(.leading, 16)
                                    }
                                }
                            }
                            .frame(height: 250)
                        }
                        .background(Color(NSColor.controlBackgroundColor))
                        .cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.1), lineWidth: 1))
                    }
                }
                
                Spacer(minLength: 40)
            }
            .padding(32)
        }
    }
    
    private func fetchCorrectionModels() async {
        isFetchingCorrectionModels = true
        defer { isFetchingCorrectionModels = false }
        
        let discovery = LLMDiscoveryService()
        do {
            let fetched = try await discovery.fetchCorrectionModels(for: service)
            // 简单排重并保留之前的启用状态
            let existingDict = Dictionary(uniqueKeysWithValues: service.availableModels.map { ($0.id, $0) })
            var updated: [CorrectionEngineModelInfo] = []
            for fetchedModel in fetched {
                if let existing = existingDict[fetchedModel.id] {
                    updated.append(existing) // 保留先前的启用状态
                } else {
                    updated.append(fetchedModel)
                }
            }
            service.availableModels = updated.sorted { $0.id < $1.id }
            
            if service.selectedModelID == nil, let first = updated.first {
                service.selectedModelID = first.id
            }
            onSave()
            
        } catch {
            print("Fetch models failed: \(error)")
        }
    }
}

private struct ModelRow: View {
    let model: CorrectionEngineModelInfo
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        HStack {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundColor(isSelected ? .teal : .secondary)
                .onTapGesture(perform: onSelect)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(model.id)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(isSelected ? .primary : .secondary)
                
                if let displayName = model.displayName, displayName != model.id {
                    Text(displayName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.leading, 8)
            
            Spacer()
            
            Toggle("", isOn: .constant(model.isEnabled))
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(true) // For now just display
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(isSelected ? Color.teal.opacity(0.05) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}

private struct InputField: View {
    let title: String
    @Binding var text: String
    let prompt: String
    let isSecure: Bool
    let onSave: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            
            if isSecure {
                SecureField("", text: $text, prompt: Text(prompt))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onChange(of: text) { _, _ in onSave() }
            } else {
                TextField("", text: $text, prompt: Text(prompt))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onChange(of: text) { _, _ in onSave() }
            }
        }
    }
}
