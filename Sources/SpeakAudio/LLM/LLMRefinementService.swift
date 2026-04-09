/**
 * [INPUT]: 依赖 Foundation 的 URLSession，依赖 AppSettings 提供的 CorrectionEngineConfiguration
 * [OUTPUT]: 对外提供 LLMRefinementService 以保守纠错转录文本
 * [POS]: LLM 模块的网络边界，位于本地转录与最终注入之间
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

actor LLMRefinementService {
    private struct ChatResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String
            }
            let message: Message
        }
        let choices: [Choice]
    }

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func refine(text: String, configuration: CorrectionEngineConfiguration) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return text }

        // 获取对应的合成器并构造请求
        let composer = LLMRequestFactory.composer(for: configuration.type)
        let request = try composer.composeRequest(text: trimmed, config: configuration)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }

        // 目前大部分本地模型和云端 API 都兼容 OpenAI 的响应格式
        // 如果未来有完全不兼容的格式，可以在此处根据 configuration.type 进行分支处理
        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        let refined = decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines)
        return refined?.isEmpty == false ? refined! : text
    }
}
