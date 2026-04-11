/**
 * [INPUT]: 依赖 SwiftUI，依赖 AppSettings、PermissionDiagnostics 与 LLMDiscoveryService
 * [OUTPUT]: 对外提供 SettingsView 设置页，组织 Basics 与 Correction 两个状态优先的设置面
 * [POS]: Settings 模块的用户界面，被设置窗口承载
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case basics = "Basics"
    case correction = "Correction"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .basics: return "slider.horizontal.3"
        case .correction: return "wand.and.stars"
        }
    }

    var tint: Color {
        switch self {
        case .basics: return .gray
        case .correction: return .teal
        }
    }
}

enum SettingsCopy {
    static let basicsTitle = "Basics"
    static let basicsSubtitle = "Set up permissions, activation, and recognition."
    static let readinessSectionTitle = "Readiness"
    static let readinessReadyTitle = "Ready to Dictate"
    static let readinessNeedsSetupTitle = "Setup Required"
    static let readinessSummary = "SpeakAudio needs permission health, a shortcut, and a recognition language before it can work smoothly across apps."
    static let permissionsSectionTitle = "Permissions"
    static let permissionsSectionSubtitle = "SpeakAudio needs system access to listen, transcribe, and insert text."
    static let permissionsActionTitle = "Open Permission Setup"
    static let activationSectionTitle = "Activation"
    static let activationSectionSubtitle = "Choose the shortcut you hold to start and stop dictation."
    static let activationHint = "Press and hold the configured shortcut to record, then release to insert the transcript into the focused app."
    static let recognitionSectionTitle = "Recognition"
    static let recognitionSectionSubtitle = "Select the spoken language used for transcription."

    static let correctionTitle = "Correction"
    static let correctionSubtitle = "Optionally connect your own LLM provider for one-pass text correction."
    static let correctionStatusSectionTitle = "Correction Status"
    static let correctionStatusNotConfiguredTitle = "Correction is Off"
    static let correctionStatusSelectProviderTitle = "Select a Provider"
    static let correctionStatusIncompleteTitle = "Incomplete Setup"
    static let correctionStatusReadyTitle = "Ready but Off"
    static let correctionStatusOnTitle = "Correction is On"
    static let correctionEnableToggleTitle = "Enable Correction"
    static let correctionEnableHint = "Correction stays inactive until the selected provider has a valid endpoint and model."
    static let correctionAddProviderButtonTitle = "Add Provider"

    static let providerListSectionTitle = "Configured Providers"
    static let providerListSectionSubtitle = "Templates define the API format. Each provider stores your own credentials and model selection."
    static let providerEmptyStateTitle = "No Providers Yet"
    static let providerEmptyStateSubtitle = "SpeakAudio does not ship with a built-in provider. Add your own provider to enable correction."
    static let providerSelectionPrompt = "Select a provider to edit its connection and model."

    static let providerSetupSectionTitle = "Provider Setup"
    static let providerSetupSectionSubtitle = "Templates define the protocol family; the provider stores your own credentials and endpoint."
    static let providerTemplateSectionTitle = "Provider Template"
    static let providerNameLabel = "Provider Name"
    static let providerEnabledLabel = "Provider Enabled"
    static let providerAPIKeyLabel = "API Key"
    static let providerBaseURLLabel = "Base URL"
    static let providerLocalTemplateHint = "Local templates usually do not require an API key."

    static let modelSelectionSectionTitle = "Model Selection"
    static let modelSelectionSectionSubtitle = "Choose or enter the model used for single-pass correction."
    static let selectedModelIDLabel = "Selected Model ID"
    static let modelFetchButtonTitle = "Fetch Models"
    static let modelFetchLoadingTitle = "Fetching available models..."
    static let modelSearchPrompt = "Search models..."
    static let modelEmptyState = "No models fetched yet. You can fetch the model list or enter a model ID manually."

    static let verificationSectionTitle = "Verification"
    static let verificationSectionSubtitle = "Verify the selected provider before enabling correction."
    static let testConnectionButtonTitle = "Test Connection"
    static let testingConnectionButtonTitle = "Testing..."

    static let failureHandlingSectionTitle = "Failure Handling"
    static let failureHandlingMessage = "If correction is unavailable or fails, SpeakAudio inserts the raw transcript."

    static let dangerZoneSectionTitle = "Danger Zone"
    static let removeProviderButtonTitle = "Remove Provider"

    static let addProviderSheetTitle = "Add Provider"
    static let addProviderSheetSubtitle = "Create your own provider from a supported API template."
    static let addProviderConfirmTitle = "Add Provider"
    static let cancelButtonTitle = "Cancel"

    static let footerAutosaveTitle = "Changes save automatically"
    static let footerCloseTitle = "Close"
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Bindable var diagnostics: PermissionDiagnostics
    let onTest: @MainActor () async -> String
    let onRequestPermissions: @MainActor () -> Void
    let onSave: @MainActor () -> Void

    @State private var selectedTab: SettingsTab? = .basics

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    settingsSidebar
                        .frame(width: sidebarWidth(for: proxy.size.width))
                        .frame(maxHeight: .infinity, alignment: .topLeading)

                    Divider()

                    settingsDetail
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }

            Divider()
            settingsFooter
        }
        .frame(minWidth: 1040, minHeight: 720)
    }

    private func sidebarWidth(for totalWidth: CGFloat) -> CGFloat {
        min(max(totalWidth * 0.22, 220), 260)
    }

    private var settingsSidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(SettingsTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        SettingsSidebarRow(tab: tab, isSelected: selectedTab == tab)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.tab.\(tab.id.lowercased())")
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(NSColor.controlBackgroundColor))
        .accessibilityIdentifier("settings.sidebar")
    }

    @ViewBuilder
    private var settingsDetail: some View {
        switch selectedTab ?? .basics {
        case .basics:
            BasicsSettingsPage(
                settings: settings,
                diagnostics: diagnostics,
                onRequestPermissions: onRequestPermissions
            )
            .navigationTitle(SettingsCopy.basicsTitle)
        case .correction:
            CorrectionSettingsPage(
                settings: settings,
                onTest: onTest,
                onSave: onSave
            )
            .navigationTitle(SettingsCopy.correctionTitle)
        }
    }

    private var settingsFooter: some View {
        HStack {
            Text(SettingsCopy.footerAutosaveTitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()

            Button(SettingsCopy.footerCloseTitle) {
                NSApplication.shared.keyWindow?.close()
            }
            .keyboardShortcut(.escape, modifiers: [])
            .buttonStyle(.bordered)
            .accessibilityIdentifier("settings.footer.close")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

private struct SettingsSidebarRow: View {
    let tab: SettingsTab
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tab.tint.gradient)
                    .frame(width: 26, height: 26)
                Image(systemName: tab.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
            Text(tab.rawValue)
                .font(.system(size: 13, weight: .medium))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? tab.tint.opacity(0.12) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isSelected ? tab.tint.opacity(0.22) : Color.primary.opacity(0.06), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct BasicsSettingsPage: View {
    @Bindable var settings: AppSettings
    @Bindable var diagnostics: PermissionDiagnostics
    let onRequestPermissions: @MainActor () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsPageHeader(
                    title: SettingsCopy.basicsTitle,
                    subtitle: SettingsCopy.basicsSubtitle
                )
                .accessibilityIdentifier("settings.basics.header")

                SettingsSectionCard(
                    title: SettingsCopy.readinessSectionTitle,
                    subtitle: SettingsCopy.readinessSummary
                ) {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(diagnostics.isFullyGranted ? SettingsCopy.readinessReadyTitle : SettingsCopy.readinessNeedsSetupTitle)
                                .font(.title3.weight(.semibold))
                            Text(diagnostics.isFullyGranted ? "All required permissions are available. SpeakAudio can listen, transcribe, and insert text system-wide." : "One or more required permissions still need attention before SpeakAudio can run smoothly across apps.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        StatusBadge(
                            title: diagnostics.isFullyGranted ? "Ready" : "Needs Setup",
                            tint: diagnostics.isFullyGranted ? .green : .orange
                        )
                    }
                }

                SettingsSectionCard(
                    title: SettingsCopy.permissionsSectionTitle,
                    subtitle: SettingsCopy.permissionsSectionSubtitle
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(diagnostics.items) { item in
                            PermissionStateRow(item: item)
                        }

                        Button(SettingsCopy.permissionsActionTitle, action: onRequestPermissions)
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("settings.basics.permissions.open")
                    }
                }

                SettingsSectionCard(
                    title: SettingsCopy.activationSectionTitle,
                    subtitle: SettingsCopy.activationSectionSubtitle
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        HotkeyRecorderView(hotkey: $settings.hotkey)
                        Text(SettingsCopy.activationHint)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SettingsSectionCard(
                    title: SettingsCopy.recognitionSectionTitle,
                    subtitle: SettingsCopy.recognitionSectionSubtitle
                ) {
                    Picker("", selection: $settings.selectedLanguage) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.title).tag(language)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: 240, alignment: .leading)
                    .accessibilityLabel("Recognition Language")
                    .accessibilityIdentifier("settings.basics.languagePicker")
                }
            }
            .padding(32)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .background(Color(NSColor.textBackgroundColor))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.basics.root")
    }
}

private struct CorrectionSettingsPage: View {
    @Bindable var settings: AppSettings
    let onTest: @MainActor () async -> String
    let onSave: @MainActor () -> Void

    @State private var showingAddProviderSheet = false
    @State private var showingProviderDetailSheet = false

    private enum Status {
        case notConfigured
        case selectProvider
        case incomplete
        case readyButOff
        case on

        var title: String {
            switch self {
            case .notConfigured: return SettingsCopy.correctionStatusNotConfiguredTitle
            case .selectProvider: return SettingsCopy.correctionStatusSelectProviderTitle
            case .incomplete: return SettingsCopy.correctionStatusIncompleteTitle
            case .readyButOff: return SettingsCopy.correctionStatusReadyTitle
            case .on: return SettingsCopy.correctionStatusOnTitle
            }
        }

        var tint: Color {
            switch self {
            case .notConfigured, .selectProvider: return .secondary
            case .incomplete: return .orange
            case .readyButOff: return .teal
            case .on: return .green
            }
        }
    }

    private var selectedProviderIndex: Int? {
        guard let id = settings.selectedCorrectionEngineID else { return nil }
        return settings.correctionEngines.firstIndex(where: { $0.id == id })
    }

    private var selectedProvider: CorrectionEngineInstance? {
        guard let index = selectedProviderIndex else { return nil }
        return settings.correctionEngines[index]
    }


    private var status: Status {
        if settings.correctionEngines.isEmpty {
            return .notConfigured
        }
        guard let selectedProvider else {
            return .selectProvider
        }
        guard selectedProvider.isEnabled, settings.correctionEngineConfiguration != nil else {
            return .incomplete
        }
        return settings.correctionEngineEnabled ? .on : .readyButOff
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsPageHeader(
                    title: SettingsCopy.correctionTitle,
                    subtitle: SettingsCopy.correctionSubtitle
                )
                .accessibilityIdentifier("settings.correction.header")

                SettingsSectionCard(
                    title: SettingsCopy.correctionStatusSectionTitle,
                    subtitle: correctionStatusMessage
                ) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top, spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(status.title)
                                    .font(.title3.weight(.semibold))
                                if let selectedProvider {
                                    Text("Selected provider: \(selectedProvider.name)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer()

                            StatusBadge(title: correctionStatusBadgeTitle, tint: status.tint)
                        }

                        Toggle(SettingsCopy.correctionEnableToggleTitle, isOn: $settings.correctionEngineEnabled)
                            .toggleStyle(.switch)
                            .disabled(!settings.canEnableCorrectionEngine)
                            .accessibilityIdentifier("settings.correction.enable")

                        Text(settings.canEnableCorrectionEngine ? SettingsCopy.correctionEnableHint : "Add and complete a provider before correction can be enabled.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SettingsSectionCard(
                    title: SettingsCopy.providerListSectionTitle,
                    subtitle: SettingsCopy.providerListSectionSubtitle
                ) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Button(SettingsCopy.correctionAddProviderButtonTitle) {
                                showingAddProviderSheet = true
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("settings.correction.provider.add")

                            Spacer()
                        }

                        if settings.correctionEngines.isEmpty {
                            EmptyInlineState(
                                title: SettingsCopy.providerEmptyStateTitle,
                                subtitle: SettingsCopy.providerEmptyStateSubtitle,
                                systemImage: "square.stack.3d.up.slash"
                            )
                            .accessibilityIdentifier("settings.correction.provider.emptyState")
                        } else {
                            VStack(spacing: 12) {
                                ForEach(settings.correctionEngines) { provider in
                                    ConfiguredProviderRow(
                                        provider: provider,
                                        isSelected: provider.id == settings.selectedCorrectionEngineID,
                                        statusTitle: providerStatusTitle(provider),
                                        onSelect: {
                                            selectProvider(id: provider.id)
                                        }
                                    )
                                }
                            }
                        }
                    }
                }

            }
            .padding(32)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .background(Color(NSColor.textBackgroundColor))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.correction.root")
        .sheet(isPresented: $showingAddProviderSheet) {
            AddCorrectionProviderSheet(
                settings: settings,
                onSave: onSave,
                onDidAdd: { newID in
                    settings.selectedCorrectionEngineID = newID
                }
            )
        }
        .sheet(isPresented: $showingProviderDetailSheet) {
            if let index = selectedProviderIndex {
                ProviderDetailSheet(
                    settings: settings,
                    providerIndex: index,
                    onTest: onTest,
                    onSave: onSave,
                    onDidDelete: {
                        deleteSelectedProvider()
                    }
                )
            }
        }
    }

    private var correctionStatusMessage: String {
        switch status {
        case .notConfigured:
            return "SpeakAudio does not ship with a built-in provider. Add your own provider before enabling correction."
        case .selectProvider:
            return "Choose which configured provider should drive correction before text insertion."
        case .incomplete:
            return "The selected provider still needs valid credentials, endpoint, model, or enabled state before correction can run."
        case .readyButOff:
            return "The selected provider is ready. Turn correction on when you want SpeakAudio to refine text before insertion."
        case .on:
            return "ASR text will be corrected once before it is inserted into the focused app."
        }
    }

    private var correctionStatusBadgeTitle: String {
        switch status {
        case .notConfigured: return "Not Configured"
        case .selectProvider: return "Needs Selection"
        case .incomplete: return "Incomplete"
        case .readyButOff: return "Ready"
        case .on: return "Active"
        }
    }

    private func selectProvider(id: UUID) {
        settings.selectedCorrectionEngineID = id
        onSave()
        showingProviderDetailSheet = true
    }

    private func deleteSelectedProvider() {
        guard let selectedID = settings.selectedCorrectionEngineID else { return }
        settings.correctionEngines.removeAll(where: { $0.id == selectedID })
        settings.selectedCorrectionEngineID = nil
        onSave()
    }

    private func providerStatusTitle(_ provider: CorrectionEngineInstance) -> String {
        guard provider.isEnabled else { return "Disabled" }
        return CorrectionEngineConfiguration(from: provider) == nil ? "Incomplete" : "Ready"
    }

}

private struct AddCorrectionProviderSheet: View {
    @Bindable var settings: AppSettings
    let onSave: @MainActor () -> Void
    let onDidAdd: @MainActor (UUID) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var type: CorrectionEngineType = .openai
    @State private var baseURL = CorrectionEngineType.openai.defaultBaseURL
    @State private var apiKey = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(SettingsCopy.addProviderSheetTitle)
                    .font(.title3.weight(.semibold))
                Text(SettingsCopy.addProviderSheetSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Form {
                Picker(SettingsCopy.providerTemplateSectionTitle, selection: $type) {
                    ForEach(CorrectionEngineType.allCases, id: \.self) { template in
                        Text(template.templateDisplayName).tag(template)
                    }
                }
                .onChange(of: type) { _, newValue in
                    baseURL = newValue.defaultBaseURL
                    if !newValue.requiresAPIKey {
                        apiKey = ""
                    }
                }
                .accessibilityIdentifier("settings.correction.addProvider.template")

                Text(type.templateDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextField(SettingsCopy.providerNameLabel, text: $name, prompt: Text("e.g. My DeepSeek"))
                    .accessibilityIdentifier("settings.correction.addProvider.name")
                TextField(SettingsCopy.providerBaseURLLabel, text: $baseURL)
                    .accessibilityIdentifier("settings.correction.addProvider.baseURL")

                if type.requiresAPIKey {
                    SecureField(SettingsCopy.providerAPIKeyLabel, text: $apiKey)
                        .accessibilityIdentifier("settings.correction.addProvider.apiKey")
                }
            }
            .formStyle(.grouped)

            HStack {
                Button(SettingsCopy.cancelButtonTitle) {
                    dismiss()
                }
                .accessibilityIdentifier("settings.correction.addProvider.cancel")

                Spacer()

                Button(SettingsCopy.addProviderConfirmTitle) {
                    let provider = CorrectionEngineInstance(
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? type.templateDisplayName : name,
                        type: type,
                        baseURL: baseURL,
                        apiKey: apiKey,
                        selectedModelID: nil,
                        availableModels: [],
                        isEnabled: true
                    )
                    settings.correctionEngines.append(provider)
                    settings.selectedCorrectionEngineID = provider.id
                    onDidAdd(provider.id)
                    onSave()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("settings.correction.addProvider.confirm")
            }
        }
        .padding(24)
        .frame(width: 480)
        .accessibilityIdentifier("settings.correction.addProvider.sheet")
    }
}

// ============================================================
// MARK: - Provider Detail Sheet (二级窗口)
// ============================================================

private struct ProviderDetailSheet: View {
    @Bindable var settings: AppSettings
    let providerIndex: Int
    let onTest: @MainActor () async -> String
    let onSave: @MainActor () -> Void
    let onDidDelete: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isTesting = false
    @State private var testResult: String?
    @State private var isFetchingModels = false
    @State private var modelSearchQuery = ""

    // ── 便捷访问: 当前 Provider 快照与双向绑定 ──

    private var provider: CorrectionEngineInstance {
        settings.correctionEngines[providerIndex]
    }

    private var providerBinding: Binding<CorrectionEngineInstance> {
        $settings.correctionEngines[providerIndex]
    }

    private var filteredModels: [CorrectionEngineModelInfo] {
        if modelSearchQuery.isEmpty { return provider.availableModels }
        return provider.availableModels.filter {
            $0.id.localizedCaseInsensitiveContains(modelSearchQuery) ||
            ($0.displayName?.localizedCaseInsensitiveContains(modelSearchQuery) ?? false)
        }
    }

    private var selectedModelBinding: Binding<String> {
        Binding {
            settings.correctionEngines[providerIndex].selectedModelID ?? ""
        } set: { newValue in
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            settings.correctionEngines[providerIndex].selectedModelID = trimmed.isEmpty ? nil : trimmed
            onSave()
        }
    }

    // ── Body ──

    var body: some View {
        VStack(spacing: 0) {
            sheetHeader
            Divider()
            sheetContent
            Divider()
            sheetFooter
        }
        .frame(minWidth: 560, idealWidth: 560, maxWidth: 560, minHeight: 640)
        .accessibilityIdentifier("settings.correction.providerDetail.sheet")
    }

    // ── 头部: Provider 名称 + 状态 ──

    private var sheetHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(provider.name)
                    .font(.title3.weight(.semibold))
                Text(provider.type.templateDisplayName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            StatusBadge(title: headerStatusTitle, tint: headerStatusTint)
        }
        .padding(24)
    }

    // ── 内容: 滚动区域，所有配置分区 ──

    private var sheetContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                providerSetupSection
                modelSelectionSection
                verificationSection
                failureHandlingSection
                dangerZoneSection
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // ── 底部: 保存提示 + 关闭 ──

    private var sheetFooter: some View {
        HStack {
            Text(SettingsCopy.footerAutosaveTitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button(SettingsCopy.footerCloseTitle) { dismiss() }
                .keyboardShortcut(.escape, modifiers: [])
                .buttonStyle(.bordered)
                .accessibilityIdentifier("settings.correction.providerDetail.close")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    // ── Provider Setup Section ──

    private var providerSetupSection: some View {
        SettingsSectionCard(
            title: SettingsCopy.providerSetupSectionTitle,
            subtitle: SettingsCopy.providerSetupSectionSubtitle
        ) {
            VStack(alignment: .leading, spacing: 16) {
                LabeledValueRow(
                    title: SettingsCopy.providerTemplateSectionTitle,
                    value: provider.type.templateDisplayName
                )

                Toggle(SettingsCopy.providerEnabledLabel, isOn: providerBinding.isEnabled)
                    .toggleStyle(.switch)
                    .accessibilityIdentifier("settings.correction.provider.enabled")

                SettingsField(
                    title: SettingsCopy.providerNameLabel,
                    text: providerBinding.name,
                    prompt: "e.g. My DeepSeek",
                    isSecure: false,
                    onSave: onSave
                )

                if provider.type.requiresAPIKey {
                    SettingsField(
                        title: SettingsCopy.providerAPIKeyLabel,
                        text: providerBinding.apiKey,
                        prompt: "sk-...",
                        isSecure: true,
                        onSave: onSave
                    )
                } else {
                    Text(SettingsCopy.providerLocalTemplateHint)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                SettingsField(
                    title: SettingsCopy.providerBaseURLLabel,
                    text: providerBinding.baseURL,
                    prompt: provider.type.defaultBaseURL,
                    isSecure: false,
                    onSave: onSave
                )
            }
        }
    }

    // ── Model Selection Section (限高滚动) ──

    private var modelSelectionSection: some View {
        SettingsSectionCard(
            title: SettingsCopy.modelSelectionSectionTitle,
            subtitle: SettingsCopy.modelSelectionSectionSubtitle
        ) {
            VStack(alignment: .leading, spacing: 16) {
                SettingsField(
                    title: SettingsCopy.selectedModelIDLabel,
                    text: selectedModelBinding,
                    prompt: "e.g. deepseek-chat",
                    isSecure: false,
                    onSave: onSave
                )

                HStack {
                    Button(SettingsCopy.modelFetchButtonTitle) {
                        Task { await fetchModels() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isFetchingModels || provider.baseURL.isEmpty)
                    .accessibilityIdentifier("settings.correction.model.fetch")

                    if isFetchingModels {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(SettingsCopy.modelFetchLoadingTitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if provider.availableModels.isEmpty {
                    Text(SettingsCopy.modelEmptyState)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        // ── 搜索框 + 数量指示 ──
                        HStack {
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(.secondary)
                                TextField(SettingsCopy.modelSearchPrompt, text: $modelSearchQuery)
                                    .textFieldStyle(.plain)
                                    .accessibilityIdentifier("settings.correction.model.search")
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(NSColor.windowBackgroundColor))
                            )

                            Text("\(provider.availableModels.count) models")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }

                        // ── 限高模型列表: 最大 280pt，超出内滚 ──
                        ScrollView {
                            VStack(spacing: 0) {
                                ForEach(filteredModels) { model in
                                    ModelOptionRow(
                                        model: model,
                                        isSelected: provider.selectedModelID == model.id,
                                        onSelect: {
                                            settings.correctionEngines[providerIndex].selectedModelID = model.id
                                            onSave()
                                        }
                                    )

                                    if model.id != filteredModels.last?.id {
                                        Divider().padding(.leading, 16)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 280)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(NSColor.windowBackgroundColor))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
    }

    // ── Verification Section ──

    private var verificationSection: some View {
        SettingsSectionCard(
            title: SettingsCopy.verificationSectionTitle,
            subtitle: SettingsCopy.verificationSectionSubtitle
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    Task {
                        isTesting = true
                        testResult = nil
                        let result = await onTest()
                        testResult = result
                        isTesting = false
                    }
                } label: {
                    HStack(spacing: 8) {
                        if isTesting {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "bolt.fill")
                        }
                        Text(isTesting ? SettingsCopy.testingConnectionButtonTitle : SettingsCopy.testConnectionButtonTitle)
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isTesting || settings.correctionEngineConfiguration == nil)
                .accessibilityIdentifier("settings.correction.testConnection")

                if let testResult {
                    Text(testResult)
                        .font(.subheadline)
                        .foregroundStyle(testResult.localizedCaseInsensitiveContains("成功") || testResult.localizedCaseInsensitiveContains("success") || testResult.localizedCaseInsensitiveContains("ok") ? .green : .red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // ── Failure Handling Section ──

    private var failureHandlingSection: some View {
        SettingsSectionCard(
            title: SettingsCopy.failureHandlingSectionTitle,
            subtitle: "Runtime fallback is built in."
        ) {
            Text(SettingsCopy.failureHandlingMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // ── Danger Zone Section ──

    private var dangerZoneSection: some View {
        SettingsSectionCard(
            title: SettingsCopy.dangerZoneSectionTitle,
            subtitle: "Removing a provider keeps raw dictation available but disables this setup until you configure another one."
        ) {
            Button(role: .destructive) {
                onDidDelete()
                dismiss()
            } label: {
                Text(SettingsCopy.removeProviderButtonTitle)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("settings.correction.provider.remove")
        }
    }

    // ── 状态计算 ──

    private var headerStatusTitle: String {
        guard provider.isEnabled else { return "Disabled" }
        return CorrectionEngineConfiguration(from: provider) == nil ? "Incomplete" : "Ready"
    }

    private var headerStatusTint: Color {
        switch headerStatusTitle {
        case "Ready": return .green
        case "Disabled": return .secondary
        default: return .orange
        }
    }

    // ── 模型拉取 ──

    private func fetchModels() async {
        isFetchingModels = true
        defer { isFetchingModels = false }

        let discovery = LLMDiscoveryService()
        let current = settings.correctionEngines[providerIndex]

        do {
            let fetched = try await discovery.fetchCorrectionModels(for: current)
            let existing = Dictionary(
                uniqueKeysWithValues: settings.correctionEngines[providerIndex].availableModels.map { ($0.id, $0) }
            )
            var merged: [CorrectionEngineModelInfo] = []

            for fetchedModel in fetched {
                if let cached = existing[fetchedModel.id] {
                    merged.append(cached)
                } else {
                    merged.append(fetchedModel)
                }
            }

            settings.correctionEngines[providerIndex].availableModels = merged.sorted { $0.id < $1.id }

            if settings.correctionEngines[providerIndex].selectedModelID == nil,
               let first = settings.correctionEngines[providerIndex].availableModels.first {
                settings.correctionEngines[providerIndex].selectedModelID = first.id
            }

            onSave()
        } catch {
            testResult = "Model fetch failed: \(error.localizedDescription)"
        }
    }
}

private struct SettingsPageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SettingsSectionCard<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    private var accessibilityID: String {
        "settings.card.\(title.replacingOccurrences(of: " ", with: "-").lowercased())"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                    .accessibilityIdentifier(accessibilityID)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(NSColor.controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct StatusBadge: View {
    let title: String
    let tint: Color

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}

private struct PermissionStateRow: View {
    let item: PermissionItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: iconName)
                .foregroundStyle(tint)
                .frame(width: 20, height: 20)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(item.title)
                        .font(.body.weight(.medium))
                    StatusBadge(title: statusTitle, tint: tint)
                }

                Text(item.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
    }

    private var statusTitle: String {
        switch item.state {
        case .granted: return "Ready"
        case .missing: return "Needs Access"
        case .stale: return "Needs Reset"
        }
    }

    private var tint: Color {
        switch item.state {
        case .granted: return .green
        case .missing: return .orange
        case .stale: return .red
        }
    }

    private var iconName: String {
        switch item.state {
        case .granted: return "checkmark.circle.fill"
        case .missing: return "exclamationmark.triangle.fill"
        case .stale: return "arrow.triangle.2.circlepath.circle.fill"
        }
    }
}

private struct EmptyInlineState: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .accessibilityIdentifier("settings.correction.provider.emptyState")
    }
}

private struct ConfiguredProviderRow: View {
    let provider: CorrectionEngineInstance
    let isSelected: Bool
    let statusTitle: String
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(width: 38, height: 38)
                    Image(systemName: provider.type.templateIcon)
                        .foregroundStyle(Color.accentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(provider.name)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                        StatusBadge(title: statusTitle, tint: providerStatusTint)
                    }

                    Text(provider.type.templateDisplayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let selectedModelID = provider.selectedModelID, !selectedModelID.isEmpty {
                        Text(selectedModelID)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 14, weight: .medium))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.08) : Color(NSColor.windowBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color.accentColor.opacity(0.28) : Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.correction.provider.row.\(provider.id.uuidString.lowercased())")
    }

    private var providerStatusTint: Color {
        switch statusTitle {
        case "Ready": return .green
        case "Disabled": return .secondary
        default: return .orange
        }
    }
}

private struct LabeledValueRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body)
        }
    }
}

private struct SettingsField: View {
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
                    .accessibilityLabel(title)
                    .accessibilityIdentifier("settings.field.\(title.replacingOccurrences(of: " ", with: "-").lowercased())")
            } else {
                TextField("", text: $text, prompt: Text(prompt))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onChange(of: text) { _, _ in onSave() }
                    .accessibilityLabel(title)
                    .accessibilityIdentifier("settings.field.\(title.replacingOccurrences(of: " ", with: "-").lowercased())")
            }
        }
    }
}

private struct ModelOptionRow: View {
    let model: CorrectionEngineModelInfo
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.id)
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.primary)
                    if let displayName = model.displayName, displayName != model.id {
                        Text(displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isSelected ? Color.accentColor.opacity(0.06) : Color.clear)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.correction.model.row.\(model.id.replacingOccurrences(of: " ", with: "-").lowercased())")
    }
}

private extension CorrectionEngineType {
    var templateDisplayName: String {
        switch self {
        case .openai: return "OpenAI Compatible"
        case .anthropic: return "Anthropic"
        case .googleGemini: return "Google Gemini"
        case .deepseek: return "DeepSeek"
        case .moonshot: return "Moonshot / Kimi"
        case .openrouter: return "OpenRouter"
        case .azureOpenAI: return "Azure OpenAI"
        case .githubCopilot: return "GitHub Copilot"
        case .localOllama: return "Ollama"
        case .localLMStudio: return "LM Studio"
        case .custom: return "Custom"
        }
    }

    var templateDescription: String {
        switch self {
        case .openai:
            return "Use Chat Completions-style APIs with a /v1-compatible endpoint and model IDs managed by the provider."
        case .anthropic:
            return "Use Anthropic Messages-compatible APIs with Anthropic authentication and model naming."
        case .googleGemini:
            return "Use the Gemini OpenAI-compatible endpoint family with Gemini model IDs."
        case .deepseek:
            return "Use DeepSeek’s OpenAI-compatible API family and DeepSeek model IDs."
        case .moonshot:
            return "Use Moonshot / Kimi’s OpenAI-compatible API family."
        case .openrouter:
            return "Use OpenRouter’s aggregated OpenAI-compatible endpoint and route to a supported model ID."
        case .azureOpenAI:
            return "Use an Azure OpenAI deployment URL with the deployment-specific request shape."
        case .githubCopilot:
            return "Use GitHub Copilot’s chat-completions endpoint family for personal Copilot-backed correction."
        case .localOllama:
            return "Use the local Ollama API and discover models from the local runtime."
        case .localLMStudio:
            return "Use LM Studio’s local OpenAI-compatible endpoint family."
        case .custom:
            return "Enter a fully custom endpoint when none of the built-in templates fit your provider."
        }
    }

    var templateIcon: String {
        switch self {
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
