/**
 * [INPUT]: 依赖 Foundation, 依赖 LLMModels 的 LLMConfiguration
 * [OUTPUT]: 对外提供 LLMRequestComposer 协议及其实现类 (OpenAI, Anthropic 等)
 * [POS]: LLM 模块的协议转换层，将语义请求映射到特定供应商的 HTTP Request
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

/// 统一的请求合成协议
protocol LLMRequestComposer: Sendable {
    func composeRequest(text: String, config: LLMConfiguration) throws -> URLRequest
}

/// 针对 OpenAI 格式的合成器 (支持大部分兼容 API 和 本地模型)
struct OpenAIRequestComposer: LLMRequestComposer {
    func composeRequest(text: String, config: LLMConfiguration) throws -> URLRequest {
        let endpoint = config.baseURL.appendingPathComponent("chat/completions")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // 只有非本地模型或明确提供 Key 时才设置 Authorization
        if !config.apiKey.isEmpty {
            request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        }
        
        let payload: [String: Any] = [
            "model": config.model,
            "messages": [
                ["role": "system", "content": "你是一个极度保守的语音识别纠错器。输出只能是修正后的最终文本。"],
                ["role": "user", "content": text]
            ],
            "temperature": 0
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }
}

/// 针对 Anthropic 格式的合成器 (预留扩展)
struct AnthropicRequestComposer: LLMRequestComposer {
    func composeRequest(text: String, config: LLMConfiguration) throws -> URLRequest {
        let endpoint = config.baseURL.appendingPathComponent("messages")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        
        let payload: [String: Any] = [
            "model": config.model,
            "max_tokens": 1024,
            "system": "你是一个极度保守的语音识别纠错器。输出只能是修正后的最终文本。",
            "messages": [
                ["role": "user", "content": text]
            ]
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }
}

/// 静态工厂，根据 ProviderType 选择合成策略
enum LLMRequestFactory {
    static func composer(for type: LLMProviderType) -> LLMRequestComposer {
        switch type {
        case .openai, .localOllama, .localLMStudio, .custom:
            return OpenAIRequestComposer()
        case .anthropic:
            return AnthropicRequestComposer()
        }
    }
}
