 /**
  * [INPUT]: 依赖 Foundation 的 UserDefaults，依赖 AppLanguage 的语言定义
  * [OUTPUT]: 对外提供 AppSettings 配置对象与 LLM 配置快照
  * [POS]: Support 的持久化配置中心，被 AppModel、菜单与设置窗口共享
  * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
  */

 import Foundation
 import Observation
 import SwiftUI

 @MainActor
 @Observable
 final class AppSettings {

    static let didChangeNotification = Notification.Name("SpeakAudio.AppSettingsDidChange")

    private enum Keys {
        static let language = "selectedLanguage"
        static let correctionEngineEnabled = "correctionEngineEnabled"
        static let correctionEngines = "correctionEngines"
        static let selectedCorrectionEngineID = "selectedCorrectionEngineID"
        static let hotkey = "globalHotkey"
    }

    var selectedLanguage: AppLanguage {
        didSet {
            defaults.set(selectedLanguage.rawValue, forKey: Keys.language)
            publishChange()
        }
    }


    var correctionEngineEnabled: Bool {
        didSet {
            defaults.set(correctionEngineEnabled, forKey: Keys.correctionEngineEnabled)
            publishChange()
        }
    }

    var correctionEngines: [CorrectionEngineInstance] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(correctionEngines) {
                defaults.set(data, forKey: Keys.correctionEngines)
            }
            publishChange()
        }
    }

    var selectedCorrectionEngineID: UUID? {
        didSet {
            defaults.set(selectedCorrectionEngineID?.uuidString, forKey: Keys.selectedCorrectionEngineID)
            publishChange()
        }
    }

    var hotkey: Hotkey {
        didSet {
            if let data = try? JSONEncoder().encode(hotkey) {
                defaults.set(data, forKey: Keys.hotkey)
            }
            publishChange()
        }
    }

    private let defaults: UserDefaults
    var onDidChange: (@MainActor () -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.selectedLanguage = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .zhCN
        self.correctionEngineEnabled = defaults.object(forKey: Keys.correctionEngineEnabled) as? Bool ?? false
        
        // Load persistences
        if let data = defaults.data(forKey: Keys.correctionEngines),
           let services = try? JSONDecoder().decode([CorrectionEngineInstance].self, from: data), !services.isEmpty {
            self.correctionEngines = services
        } else {
            self.correctionEngines = [
                CorrectionEngineInstance(name: "OpenAI", type: .openai, isEnabled: true),
                CorrectionEngineInstance(name: "Anthropic", type: .anthropic, isEnabled: false),
                CorrectionEngineInstance(name: "Google Gemini", type: .googleGemini, isEnabled: false),
                CorrectionEngineInstance(name: "AiHubMix", type: .custom, isEnabled: false),
                CorrectionEngineInstance(name: "DeepSeek", type: .deepseek, isEnabled: false),
                CorrectionEngineInstance(name: "Moonshot", type: .moonshot, isEnabled: false),
                CorrectionEngineInstance(name: "Z.AI Coding Plan", type: .custom, isEnabled: false),
                CorrectionEngineInstance(name: "Kimi Coding Plan", type: .custom, isEnabled: false),
                CorrectionEngineInstance(name: "OpenRouter", type: .openrouter, isEnabled: false),
                CorrectionEngineInstance(name: "Azure OpenAI", type: .azureOpenAI, isEnabled: false),
                CorrectionEngineInstance(name: "GitHub Copilot", type: .githubCopilot, isEnabled: false)
            ]
        }
        
        if let idString = defaults.string(forKey: Keys.selectedCorrectionEngineID),
           let uuid = UUID(uuidString: idString) {
            self.selectedCorrectionEngineID = uuid
        }

        if let data = defaults.data(forKey: Keys.hotkey),
           let key = try? JSONDecoder().decode(Hotkey.self, from: data) {
            self.hotkey = key
        } else {
            self.hotkey = .default
        }
    }

    var correctionEngineConfiguration: CorrectionEngineConfiguration? {
        guard let id = selectedCorrectionEngineID,
              let instance = correctionEngines.first(where: { $0.id == id && $0.isEnabled }) else {
            // Fallback to first enabled if no explicit selection
            if let firstEnabled = correctionEngines.first(where: { $0.isEnabled }) {
                return CorrectionEngineConfiguration(from: firstEnabled)
            }
            return nil
        }
        return CorrectionEngineConfiguration(from: instance)
    }

    private func publishChange() {
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
        onDidChange?()
    }
}
