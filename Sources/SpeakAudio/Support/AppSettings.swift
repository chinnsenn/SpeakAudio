/**
 * [INPUT]: 依赖 Foundation 的 UserDefaults，依赖 AppLanguage 的语言定义
 * [OUTPUT]: 对外提供 AppSettings 配置对象与 LLM 配置快照
 * [POS]: Support 的持久化配置中心，被 AppModel、菜单与设置窗口共享
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation
import Observation

struct LLMConfiguration: Sendable {
    let baseURL: URL
    let apiKey: String
    let model: String
}

@MainActor
@Observable
final class AppSettings {
    static let didChangeNotification = Notification.Name("SpeakAudio.AppSettingsDidChange")

    private enum Keys {
        static let language = "selectedLanguage"
        static let llmEnabled = "llmEnabled"
        static let apiBaseURL = "apiBaseURL"
        static let apiKey = "apiKey"
        static let model = "model"
    }

    var selectedLanguage: AppLanguage {
        didSet {
            defaults.set(selectedLanguage.rawValue, forKey: Keys.language)
            publishChange()
        }
    }

    var llmEnabled: Bool {
        didSet {
            defaults.set(llmEnabled, forKey: Keys.llmEnabled)
            publishChange()
        }
    }

    var apiBaseURL: String {
        didSet {
            defaults.set(apiBaseURL, forKey: Keys.apiBaseURL)
            publishChange()
        }
    }

    var apiKey: String {
        didSet {
            defaults.set(apiKey, forKey: Keys.apiKey)
            publishChange()
        }
    }

    var model: String {
        didSet {
            defaults.set(model, forKey: Keys.model)
            publishChange()
        }
    }

    private let defaults: UserDefaults
    var onDidChange: (@MainActor () -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.selectedLanguage = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .zhCN
        self.llmEnabled = defaults.object(forKey: Keys.llmEnabled) as? Bool ?? false
        self.apiBaseURL = defaults.string(forKey: Keys.apiBaseURL) ?? ""
        self.apiKey = defaults.string(forKey: Keys.apiKey) ?? ""
        self.model = defaults.string(forKey: Keys.model) ?? ""
    }

    var llmConfiguration: LLMConfiguration? {
        let trimmedURL = apiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            let url = URL(string: trimmedURL),
            !trimmedKey.isEmpty,
            !trimmedModel.isEmpty
        else {
            return nil
        }
        return LLMConfiguration(baseURL: url, apiKey: trimmedKey, model: trimmedModel)
    }

    private func publishChange() {
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
        onDidChange?()
    }
}
