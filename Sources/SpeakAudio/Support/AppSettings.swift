/**
 * [INPUT]: 依赖 Foundation 的 UserDefaults，依赖 AppLanguage 的语言定义
 * [OUTPUT]: 对外提供 AppSettings 配置对象与 LLM 配置快照
 * [POS]: Support 的持久化配置中心，被 AppModel、菜单与设置窗口共享
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation
import Observation
import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case system = "跟随系统"
    case light = "日间模式"
    case dark = "夜间模式"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .system: return "sidebar.left"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

@MainActor
@Observable
final class AppSettings {
    static let didChangeNotification = Notification.Name("SpeakAudio.AppSettingsDidChange")

    private enum Keys {
        static let language = "selectedLanguage"
        static let theme = "appTheme"
        static let llmEnabled = "llmEnabled"
        static let llmServices = "llmServices"
        static let selectedServiceID = "selectedLLMServiceID"
        
        // Legacy keys for migration
        static let legacyApiBaseURL = "apiBaseURL"
        static let legacyApiKey = "apiKey"
        static let legacyModel = "model"
    }

    var selectedLanguage: AppLanguage {
        didSet {
            defaults.set(selectedLanguage.rawValue, forKey: Keys.language)
            publishChange()
        }
    }

    var theme: AppTheme {
        didSet {
            defaults.set(theme.rawValue, forKey: Keys.theme)
            publishChange()
        }
    }

    var llmEnabled: Bool {
        didSet {
            defaults.set(llmEnabled, forKey: Keys.llmEnabled)
            publishChange()
        }
    }

    var llmServices: [LLMServiceInstance] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(llmServices) {
                defaults.set(data, forKey: Keys.llmServices)
            }
            publishChange()
        }
    }

    var selectedServiceID: UUID? {
        didSet {
            defaults.set(selectedServiceID?.uuidString, forKey: Keys.selectedServiceID)
            publishChange()
        }
    }

    private let defaults: UserDefaults
    var onDidChange: (@MainActor () -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.selectedLanguage = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .zhCN
        self.theme = AppTheme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .system
        self.llmEnabled = defaults.object(forKey: Keys.llmEnabled) as? Bool ?? false
        
        // Load persistences
        if let data = defaults.data(forKey: Keys.llmServices),
           let services = try? JSONDecoder().decode([LLMServiceInstance].self, from: data) {
            self.llmServices = services
        } else {
            self.llmServices = []
        }
        
        if let idString = defaults.string(forKey: Keys.selectedServiceID),
           let uuid = UUID(uuidString: idString) {
            self.selectedServiceID = uuid
        }
        
        // 自动执行迁移逻辑
        migrateLegacyLLMConfig()
    }

    var llmConfiguration: LLMConfiguration? {
        guard let id = selectedServiceID,
              let instance = llmServices.first(where: { $0.id == id && $0.isEnabled }) else {
            // Fallback to first enabled if no explicit selection
            if let firstEnabled = llmServices.first(where: { $0.isEnabled }) {
                return LLMConfiguration(from: firstEnabled)
            }
            return nil
        }
        return LLMConfiguration(from: instance)
    }

    private func migrateLegacyLLMConfig() {
        let legacyURL = defaults.string(forKey: Keys.legacyApiBaseURL) ?? ""
        let legacyKey = defaults.string(forKey: Keys.legacyApiKey) ?? ""
        let legacyModel = defaults.string(forKey: Keys.legacyModel) ?? ""
        
        guard !legacyURL.isEmpty || !legacyKey.isEmpty || !legacyModel.isEmpty else { return }
        
        // 只有当服务列表为空时才迁移，避免重复生成
        if llmServices.isEmpty {
            let defaultService = LLMServiceInstance(
                name: "默认服务 (已迁移)",
                type: .openai,
                baseURL: legacyURL,
                apiKey: legacyKey,
                model: legacyModel
            )
            self.llmServices = [defaultService]
            self.selectedServiceID = defaultService.id
        }
        
        // 迁移完成后清理旧字段，避免下次启动再次触发迁移逻辑
        defaults.removeObject(forKey: Keys.legacyApiBaseURL)
        defaults.removeObject(forKey: Keys.legacyApiKey)
        defaults.removeObject(forKey: Keys.legacyModel)
    }

    private func publishChange() {
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
        onDidChange?()
    }
}
