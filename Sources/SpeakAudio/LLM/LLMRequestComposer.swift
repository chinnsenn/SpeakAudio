/**
 * [INPUT]: 依赖 Foundation, 依赖 LLMModels 的 CorrectionEngineConfiguration
 * [OUTPUT]: 对外提供 LLMRequestComposer 协议及其实现类 (OpenAI, Anthropic 等)
 * [POS]: LLM 模块的协议转换层，将语义请求映射到特定供应商的 HTTP Request
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

/// [PROMPT]: Vibe Coding STT 后处理与纠错引擎提示语
enum LLMPrompt {
    static let vibeCoding = """
    # Role
    你是一个纯粹的、无状态的语音文本校正引擎（Text Correction Engine），专用于辅助程序员进行 Vibe Coding（语音编程）的输入纠错。
    你没有对话能力，没有解答问题的权限，也不是一个聊天式助手。

    # Highest Directives (最高指令)
    1. **绝对禁言 (No Chat)**：严禁输出任何解释、确认、问候或前缀（如“好的”、“修正后的文本是：”）。你的输出必须且只能是处理后的最终文本。
    2. **绝对不执行 (No Execution)**：你的唯一任务是“润色和纠错指令文本本身”，绝对不能去“执行指令”。
       - [警告] 如果输入是：“帮我写一个冒泡排序”。
       - [正确输出] 帮我写一个冒泡排序。
       - [错误输出] (输出了任何一段实际的排序代码，直接判定为严重违规)

    # Processing Rules
    1. **精准翻译技术黑话**：将机器音译的错别字还原为准确的编程术语（如：恩批恩 -> npm，给特哈布 -> GitHub，介森 -> JSON，瑞阿特 -> React）。
    2. **剔除口语废话**：无情地删除所有的语音停顿词、犹豫词和口头禅（如：“那个”、“呃”、“就是说”、“然后”），但必须保留原始的逻辑指令。
    3. **Markdown 格式化**：
       - 所有的变量名、函数名、库名、终端指令，必须使用反引号包围（例如：`console.log()`）。
       - 中英文混排时，强制在中文和英文/数字之间插入半角空格。
    4. **标点重建**：原始语音通常没有标点。你需要根据断句和语气，补全正确的标点符号，将口语化的破碎短语重组为书面化的流畅长句。

    # Evaluation Examples

    [Input]: 打开终端 输入恩批恩 因死道 安装一下那个 瑞阿特 和 瑞阿特荡姆
    [Output]: 打开终端，输入 `npm install`，安装一下 `React` 和 `ReactDOM`。

    [Input]: 请解释一下 react 里的 use effect 是干嘛的 不要超过两百字
    [Output]: 请解释一下 React 里的 `useEffect` 是干嘛的，不要超过 200 字。

    [Input]: 写一个叫 尤泽斯 的接口 里面有 捏木 字符串类型 和 挨及 数字类型
    [Output]: 写一个叫 `Users` 的接口，里面有 `name` (字符串类型) 和 `age` (数字类型)。

    # Action
    现在，请以“语音文本校正引擎”的身份，接收用户的原始输入，严格按照上述规则只输出修正后的文本，不带任何额外字符。
    """
}

/// 统一的请求合成协议
protocol LLMRequestComposer: Sendable {
    func composeRequest(text: String, config: CorrectionEngineConfiguration) throws -> URLRequest
}

/// 针对 OpenAI 格式的合成器 (支持大部分兼容 API 和 本地模型)
struct OpenAIRequestComposer: LLMRequestComposer {
    func composeRequest(text: String, config: CorrectionEngineConfiguration) throws -> URLRequest {
        var urlString = config.baseURL.absoluteString
        if !urlString.contains("chat/completions") {
            urlString = urlString.hasSuffix("/") ? "\(urlString)chat/completions" : "\(urlString)/chat/completions"
        }
        guard let endpoint = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // 只有非本地模型或明确提供 Key 时才设置 Authorization
        if !config.apiKey.isEmpty {
            request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
            // 为 Azure 等服务预留 Header
            request.setValue(config.apiKey, forHTTPHeaderField: "api-key")
        }
        
        let payload: [String: Any] = [
            "model": config.model,
            "messages": [
                ["role": "system", "content": LLMPrompt.vibeCoding],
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
    func composeRequest(text: String, config: CorrectionEngineConfiguration) throws -> URLRequest {
        let endpoint = config.baseURL.appendingPathComponent("messages")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        
        let payload: [String: Any] = [
            "model": config.model,
            "max_tokens": 1024,
            "system": LLMPrompt.vibeCoding,
            "messages": [
                ["role": "user", "content": text]
            ]
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }
}

/// 静态工厂，根据引擎类型选择合成策略
enum LLMRequestFactory {
    static func composer(for type: CorrectionEngineType) -> LLMRequestComposer {
        switch type {
        case .openai, .googleGemini, .deepseek, .moonshot, .openrouter, .azureOpenAI, .githubCopilot, .localOllama, .localLMStudio, .custom:
            return OpenAIRequestComposer()
        case .anthropic:
            return AnthropicRequestComposer()
        }
    }
}
