/**
 * [INPUT]: 依赖 Foundation 的 URLSession，依赖 AppSettings 提供的 LLMConfiguration
 * [OUTPUT]: 对外提供 LLMRefinementService 以保守纠错转录文本
 * [POS]: LLM 模块的网络边界，位于本地转录与最终注入之间
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

actor LLMRefinementService {
    private struct Message: Codable {
        let role: String
        let content: String
    }

    private struct ChatRequest: Codable {
        let model: String
        let messages: [Message]
        let temperature: Double
    }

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

    func refine(text: String, configuration: LLMConfiguration) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return text }

        let endpoint = configuration.baseURL.appending(path: "chat/completions")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(configuration.apiKey)", forHTTPHeaderField: "Authorization")

        let payload = ChatRequest(
            model: configuration.model,
            messages: [
                Message(
                    role: "system",
                    content: """
                    你是一个极度保守的语音识别纠错器。
                    只允许修复明显的识别错误，例如中文谐音、专有技术词误写、英文术语被错误写成中文。
                    绝对不要改写、润色、总结、删减、扩写或重排内容。
                    如果输入看起来已经正确，必须原样返回，一字不改。
                    输出只能是修正后的最终文本，不要解释，不要加引号。
                    """
                ),
                Message(role: "user", content: trimmed)
            ],
            temperature: 0
        )
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        let refined = decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines)
        return refined?.isEmpty == false ? refined! : text
    }
}
