/**
 * [INPUT]: 无
 * [OUTPUT]: 对外提供 CorrectionEngineType, CorrectionEngineCapability, CorrectionEngineModelInfo, CorrectionEngineInstance 以及统一的 CorrectionEngineConfiguration 运行时快照
 * [POS]: LLM 模块的数据建模层，定义了供应商的静态特质与动态配置情况
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

/// 供应商的抽象类型，决定了预设 URL 和请求构造行为
public enum CorrectionEngineType: String, Codable, CaseIterable, Sendable {
    case openai             // 标准 OpenAI
    case anthropic          // Anthropic Messages
    case googleGemini       // Google Gemini (兼容 OpenAI 协议)
    case deepseek           // DeepSeek
    case moonshot           // Moonshot (Kimi)
    case openrouter         // OpenRouter
    case azureOpenAI        // Azure OpenAI
    case githubCopilot      // GitHub Copilot
    case localOllama        // Ollama 本地 API (默认 11434)
    case localLMStudio      // LM Studio 本地 API (默认 1234)
    case custom             // 完全自定义配置
    
    public var defaultBaseURL: String {
        switch self {
        case .openai: return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .googleGemini: return "https://generativelanguage.googleapis.com/v1beta/openai"
        case .deepseek: return "https://api.deepseek.com/v1"
        case .moonshot: return "https://api.moonshot.cn/v1"
        case .openrouter: return "https://openrouter.ai/api/v1"
        case .azureOpenAI: return "https://<your-resource>.openai.azure.com/openai/deployments/<your-model>/chat/completions?api-version=2024-02-15-preview"
        case .githubCopilot: return "https://api.githubcopilot.com/chat/completions"
        case .localOllama: return "http://localhost:11434"
        case .localLMStudio: return "http://localhost:1234/v1"
        case .custom: return ""
        }
    }
}

/// 供应商支持的能力清单
public enum CorrectionEngineCapability: String, Codable, Sendable {
    case chatCompletion     // 文本对话校正
    case streaming          // 流式返回
    case modelDiscovery     // 支持通过 API 拉取模型列表
}

/// 获取到的单个模型信息
public struct CorrectionEngineModelInfo: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var displayName: String?
    public var contextWindow: Int?
    public var isEnabled: Bool
    
    public init(id: String, displayName: String? = nil, contextWindow: Int? = nil, isEnabled: Bool = true) {
        self.id = id
        self.displayName = displayName
        self.contextWindow = contextWindow
        self.isEnabled = isEnabled
    }
}

/// 存储在配置中的供应商实例
public struct CorrectionEngineInstance: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var type: CorrectionEngineType
    public var baseURL: String
    public var apiKey: String
    public var selectedModelID: String?
    public var availableModels: [CorrectionEngineModelInfo]
    public var isEnabled: Bool
    
    public init(
        id: UUID = UUID(),
        name: String,
        type: CorrectionEngineType,
        baseURL: String? = nil,
        apiKey: String = "",
        selectedModelID: String? = nil,
        availableModels: [CorrectionEngineModelInfo] = [],
        isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.baseURL = baseURL ?? type.defaultBaseURL
        self.apiKey = apiKey
        self.selectedModelID = selectedModelID
        self.availableModels = availableModels
        self.isEnabled = isEnabled
    }
}

/// 运行时解耦后的纯粹配置快照
public struct CorrectionEngineConfiguration: Sendable {
    public let baseURL: URL
    public let apiKey: String
    public let model: String
    public let type: CorrectionEngineType
    
    public init?(from instance: CorrectionEngineInstance) {
        let trimmedAPIKey = instance.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: instance.baseURL),
              url.scheme != nil,
              let modelID = instance.selectedModelID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !modelID.isEmpty,
              !instance.type.requiresAPIKey || !trimmedAPIKey.isEmpty else {
            return nil
        }
        self.baseURL = url
        self.apiKey = trimmedAPIKey
        self.model = modelID
        self.type = instance.type
    }
}

public extension CorrectionEngineType {
    var requiresAPIKey: Bool {
        switch self {
        case .localOllama, .localLMStudio:
            return false
        default:
            return true
        }
    }
}
