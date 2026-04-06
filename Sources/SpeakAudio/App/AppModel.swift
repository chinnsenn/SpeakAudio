/**
 * [INPUT]: 依赖设置、热键、转录、悬浮窗、LLM 与注入服务
 * [OUTPUT]: 对外提供 AppModel，驱动从 Fn 按住到文字注入的完整状态机
 * [POS]: App 模块的单一真相源，兄弟文件都围绕它装配或呈现
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import Observation

@MainActor
@Observable
final class AppModel {
    private enum SessionState: Equatable {
        case idle
        case recording(text: String, level: CGFloat)
        case refining(text: String)
        case injecting(text: String)
        case transientMessage(text: String)
    }

    let settings: AppSettings
    private let diagnostics: PermissionDiagnostics

    private let speechService = SpeechRecognitionService()
    private let fnMonitor = FnKeyMonitor()
    private let overlay: NotchOverlayController
    private let injector = TextInjector()
    private let llm = LLMRefinementService()

    private var sessionState: SessionState = .idle

    init(settings: AppSettings, diagnostics: PermissionDiagnostics) {
        self.settings = settings
        self.diagnostics = diagnostics
        self.overlay = NotchOverlayController(settings: settings)
        fnMonitor.onPressChanged = { [weak self] isDown in
            Task { @MainActor [weak self] in
                if isDown {
                    await self?.beginCapture()
                } else {
                    await self?.endCapture()
                }
            }
        }
    }

    func start() {
        do {
            try fnMonitor.start()
        } catch let error as FnKeyMonitor.StartError {
            let message = diagnostics.items.first(where: { $0.id == "accessibility" })?.state == .stale 
                ? "辅助功能权限失效，请在设置中重置"
                : (error.errorDescription ?? "Fn 全局监听启动失败")
            showTransientMessage(message)
            hideOverlaySoon()
        } catch {
            showTransientMessage("Fn 全局监听启动失败")
            hideOverlaySoon()
        }
    }

    func select(language: AppLanguage) {
        settings.selectedLanguage = language
    }

    func toggleLLM() {
        settings.llmEnabled.toggle()
    }

    func testLLMConfiguration() async throws -> String {
        guard let configuration = settings.llmConfiguration else {
            throw NSError(domain: "LLMError", code: 1, userInfo: [NSLocalizedDescriptionKey: "配置凭据缺失"])
        }

        // 发送极简探针，仅为了打通 TCP/TLS 及 API 认证链路
        let _ = try await llm.refine(text: "Hello", configuration: configuration)
        return "端点握手成功"
    }

    private func beginCapture() async {
        guard case .idle = sessionState else { return }

        transition(to: .recording(text: "准备听写…", level: 0.05))

        do {
            try await speechService.start(
                language: settings.selectedLanguage,
                onLevel: { [weak self] level in
                    Task { @MainActor [weak self] in
                        self?.updateRecordingLevel(level)
                    }
                },
                onText: { [weak self] text in
                    Task { @MainActor [weak self] in
                        self?.updateRecordingText(text)
                    }
                }
            )
        } catch SpeechRecognitionService.SpeechError.audioPermissionDenied {
            showTransientMessage("需要麦克风权限")
            hideOverlaySoon()
        } catch SpeechRecognitionService.SpeechError.speechPermissionDenied {
            showTransientMessage("需要语音识别权限")
            hideOverlaySoon()
        } catch {
            showTransientMessage("无法启动语音识别")
            hideOverlaySoon()
        }
    }

    private func hideOverlaySoon() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            if case .transientMessage = self.sessionState {
                self.transition(to: .idle)
            }
        }
    }

    private func endCapture() async {
        guard case .recording = sessionState else { return }

        let transcript = await speechService.stop().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !transcript.isEmpty else {
            transition(to: .idle)
            return
        }

        var finalText = transcript
        if settings.llmEnabled, let configuration = settings.llmConfiguration {
            transition(to: .refining(text: "正在谨慎校正识别结果…"))
            do {
                finalText = try await llm.refine(text: transcript, configuration: configuration)
            } catch {
                finalText = transcript
            }
        }

        transition(to: .injecting(text: "正在插入：\(finalText)"))
        do {
            try await injector.inject(text: finalText)
            try? await Task.sleep(for: .milliseconds(120))
            transition(to: .idle)
        } catch let error as TextInjector.InjectionError {
            let message = (error == .accessibilityDenied && diagnostics.items.first(where: { $0.id == "accessibility" })?.state == .stale)
                ? "辅助功能权限失效，请重置"
                : (error.errorDescription ?? "文字插入失败")
            showTransientMessage(message)
            hideOverlaySoon()
        } catch {
            showTransientMessage("文字插入失败")
            hideOverlaySoon()
        }
    }

    private func updateRecordingLevel(_ level: CGFloat) {
        guard case let .recording(text, _) = sessionState else { return }
        transition(to: .recording(text: text, level: level))
    }

    private func updateRecordingText(_ text: String) {
        guard case let .recording(_, level) = sessionState else { return }
        let visibleText = text.isEmpty ? "正在聆听…" : text
        transition(to: .recording(text: visibleText, level: level))
    }

    private func showTransientMessage(_ text: String) {
        transition(to: .transientMessage(text: text))
    }

    private func transition(to newState: SessionState) {
        sessionState = newState
        render(state: newState)
    }

    private func render(state: SessionState) {
        switch state {
        case .idle:
            overlay.update(state: .idle)
        case let .recording(text, level):
            overlay.update(state: .recording(text: text, level: level))
        case let .refining(text):
            overlay.update(state: .processing(text: text))
        case let .injecting(text):
            overlay.update(state: .processing(text: text))
        case let .transientMessage(text):
            overlay.update(state: .processing(text: text))
        }
    }
}
