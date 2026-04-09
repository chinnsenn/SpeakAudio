/**
 * [INPUT]: 依赖设置、热键、转录、悬浮窗、LLM 与注入服务
 * [OUTPUT]: 对外提供 AppModel，驱动从 Fn 按住到文字注入的完整状态机
 * [POS]: App 模块的单一真相源，遵循“线性原子会话”重构原则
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
        case processing(text: String)
        case transientMessage(text: String)
    }

    let settings: AppSettings
    private let diagnostics: PermissionDiagnostics

    private let speechService = SpeechRecognitionService()
    private let hotkeyMonitor = HotkeyMonitor()
    private let overlay: NotchOverlayController
    private let injector = TextInjector()
    private let llm = LLMRefinementService()

    private var sessionState: SessionState = .idle

    init(settings: AppSettings, diagnostics: PermissionDiagnostics) {
        self.settings = settings
        self.diagnostics = diagnostics
        self.overlay = NotchOverlayController()
        
        hotkeyMonitor.update(hotkey: settings.hotkey)
        hotkeyMonitor.onPressChanged = { [weak self] isDown in
            Task { @MainActor [weak self] in
                if isDown {
                    await self?.handlePressDown()
                } else {
                    await self?.handlePressUp()
                }
            }
        }

        // 订阅设置变更，确保热键即时同步
        settings.onDidChange = { [weak self] in
            guard let self else { return }
            self.hotkeyMonitor.update(hotkey: self.settings.hotkey)
        }
    }

    func start() {
        do {
            try hotkeyMonitor.start()
        } catch let error as HotkeyMonitor.StartError {
            let message = diagnostics.items.first(where: { $0.id == "accessibility" })?.state == .stale 
                ? "辅助功能权限失效，请在设置中重置"
                : (error.errorDescription ?? "全局热键监听启动失败")
            showTransientMessage(message)
            hideOverlaySoon()
        } catch {
            showTransientMessage("全局热键监听启动失败")
            hideOverlaySoon()
        }
    }

    func updateHotkey(_ hotkey: Hotkey) {
        settings.hotkey = hotkey
        hotkeyMonitor.update(hotkey: hotkey)
    }

    func select(language: AppLanguage) {
        settings.selectedLanguage = language
    }

    func toggleCorrectionEngine() {
        settings.correctionEngineEnabled.toggle()
    }

    func testCorrectionEngineConfiguration() async throws -> String {
        guard let configuration = settings.correctionEngineConfiguration else {
            throw NSError(domain: "LLMError", code: 1, userInfo: [NSLocalizedDescriptionKey: "配置凭据缺失"])
        }
        let _ = try await llm.refine(text: "Hello", configuration: configuration)
        return "校正引擎连接成功"
    }

    // ─── Session Lifecycle ─────────────────────────────────────────────

    private func handlePressDown() async {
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

    private func handlePressUp() async {
        // [GUARD]: 必须处于录音状态才能结束
        guard case .recording = sessionState else { return }

        // 1. [ATOMIC]: 立即切断音频，拿到瞬时快照
        let rawText = speechService.stop().trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !rawText.isEmpty else {
            transition(to: .idle)
            return
        }

        // 2. [STATE]: 进入处理模式，防止后续任何输入干扰
        transition(to: .processing(text: "正在精准修正…"))

        var finalText = rawText
        if settings.correctionEngineEnabled, let configuration = settings.correctionEngineConfiguration {
            do {
                finalText = try await llm.refine(text: rawText, configuration: configuration)
            } catch {
                finalText = rawText // LLM 宕机回退到原始文本
            }
        }

        // 3. [INJECT]: 最终注入
        transition(to: .processing(text: "正在插入：\(finalText)"))
        do {
            try await injector.inject(text: finalText)
            try? await Task.sleep(for: .milliseconds(150))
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

    // ─── State Management ─────────────────────────────────────────────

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

    private func hideOverlaySoon() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.0))
            if case .transientMessage = sessionState {
                transition(to: .idle)
            }
        }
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
        case let .processing(text):
            overlay.update(state: .processing(text: text))
        case let .transientMessage(text):
            overlay.update(state: .processing(text: text))
        }
    }
}
