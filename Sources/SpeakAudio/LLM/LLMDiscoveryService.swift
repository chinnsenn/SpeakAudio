/**
 * [INPUT]: 依赖 Foundation 的 URLSession, 依赖 LLMModels
 * [OUTPUT]: 对外提供 LLMDiscoveryService，获取可用模型 [CorrectionEngineModelInfo] 列表
 * [POS]: LLM 模块的模型探测器，用于向云端或本地校正引擎查探可用模型列表
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

public actor LLMDiscoveryService {
    public enum DiscoveryError: Error, LocalizedError {
        case invalidURL
        case invalidResponse(statusCode: Int)
        
        public var errorDescription: String? {
            switch self {
            case .invalidURL: return "无效的 API 地址"
            case .invalidResponse(let code): return "服务器响应异常 (Status: \(code))"
            }
        }
    }
    
    private struct OpenAIModelsResponse: Decodable {
        struct ModelData: Decodable {
            let id: String
        }
        let data: [ModelData]
    }
    
    private struct OllamaModelsResponse: Decodable {
        struct ModelData: Decodable {
            let name: String
        }
        let models: [ModelData]
    }
    
    private let session: URLSession
    
    public init(session: URLSession = .shared) {
        self.session = session
    }
    
    public func fetchCorrectionModels(for instance: CorrectionEngineInstance) async throws -> [CorrectionEngineModelInfo] {
        if instance.type == .anthropic {
            // Anthropic 没有官方开放拉取模型的规范 API，提供静态推荐列表
            return [
                CorrectionEngineModelInfo(id: "claude-3-7-sonnet-20250219", displayName: "Claude 3.7 Sonnet"),
                CorrectionEngineModelInfo(id: "claude-3-5-sonnet-20241022", displayName: "Claude 3.5 Sonnet"),
                CorrectionEngineModelInfo(id: "claude-3-5-haiku-20241022", displayName: "Claude 3.5 Haiku"),
                CorrectionEngineModelInfo(id: "claude-3-opus-20240229", displayName: "Claude 3 Opus")
            ]
        }
        
        let endpoint: String
        switch instance.type {
        case .localOllama:
            // Ollama 需要特别处理 /api/tags 端点
            var base = instance.baseURL
            if base.hasSuffix("/v1") {
                base = String(base.dropLast(3))
            }
            endpoint = base.hasSuffix("/") ? "\(base)api/tags" : "\(base)/api/tags"
        default:
            // OpenAI 及其实际兼容的框架
            endpoint = instance.baseURL.hasSuffix("/") ? "\(instance.baseURL)models" : "\(instance.baseURL)/models"
        }
        
        guard let url = URL(string: endpoint) else {
            throw DiscoveryError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        if !instance.apiKey.isEmpty && instance.type != .localOllama {
            request.setValue("Bearer \(instance.apiKey)", forHTTPHeaderField: "Authorization")
        }
        // Anthropic could have x-api-key, but we return static above anyway
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpRes = response as? HTTPURLResponse else {
            throw DiscoveryError.invalidResponse(statusCode: 0)
        }
        
        guard 200..<300 ~= httpRes.statusCode else {
            throw DiscoveryError.invalidResponse(statusCode: httpRes.statusCode)
        }
        
        // 解析
        if instance.type == .localOllama {
            let decoded = try JSONDecoder().decode(OllamaModelsResponse.self, from: data)
            return decoded.models.map { CorrectionEngineModelInfo(id: $0.name, displayName: $0.name) }
        } else {
            let decoded = try JSONDecoder().decode(OpenAIModelsResponse.self, from: data)
            return decoded.data.map { CorrectionEngineModelInfo(id: $0.id, displayName: $0.id) }
        }
    }
}
