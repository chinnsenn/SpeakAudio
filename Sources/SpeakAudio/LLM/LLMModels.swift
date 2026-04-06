/**
 * [INPUT]: 无
 * [OUTPUT]: 对外提供 LLMProviderType, LLMCapability, LLMServiceInstance 以及统一的 LLMConfiguration 运行时快照
 * [POS]: LLM 模块的数据建模层，定义了供应商的静态特质与动态配置情况
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

/// 供应商的协议类型，决定了 RequestComposer 的行为机制
public enum LLMProviderType: String, Codable, CaseIterable, Sendable {
    case openai             // 标准 OpenAI 兼容 API
    case anthropic          // Anthropic Messages API
    case localOllama        // Ollama 本地 API (默认 11434)
    case localLMStudio      // LM Studio 本地 API (默认 1234)
    case custom             // 完全自定义配置
    
    public var defaultBaseURL: String {
        switch self {
        case .openai: return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .localOllama: return "http://localhost:11434"
        case .localLMStudio: return "http://localhost:1234/v1"
        case .custom: return ""
        }
    }
}

/// 供应商支持的能力清单
public enum LLMCapability: String, Codable, Sendable {
    case chatCompletion     // 文本对话校正
    case streaming          // 流式返回
    case modelDiscovery     // 支持通过 API 拉取模型列表
}

/// 存储在配置中的供应商实例
public struct LLMServiceInstance: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var type: LLMProviderType
    public var baseURL: String
    public var apiKey: String
    public var model: String
    public var isEnabled: Bool
    
    public init(
        id: UUID = UUID(),
        name: String,
        type: LLMProviderType,
        baseURL: String? = nil,
        apiKey: String = "",
        model: String = "",
        isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.baseURL = baseURL ?? type.defaultBaseURL
        self.apiKey = apiKey
        self.model = model
        self.isEnabled = isEnabled
    }
}

/// 运行时解耦后的纯粹配置快照
public struct LLMConfiguration: Sendable {
    public let baseURL: URL
    public let apiKey: String
    public let model: String
    public let type: LLMProviderType
    
    public init?(from instance: LLMServiceInstance) {
        guard let url = URL(string: instance.baseURL), !instance.model.isEmpty else {
            return nil
        }
        self.baseURL = url
        self.apiKey = instance.apiKey
        self.model = instance.model
        self.type = instance.type
    }
}
