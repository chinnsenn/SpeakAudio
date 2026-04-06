/**
 * [INPUT]: 依赖 AVFoundation 的音频输入与 Speech 的流式识别
 * [OUTPUT]: 对外提供 SpeechRecognitionService，输出实时文本与平滑 RMS 电平
 * [POS]: Audio 模块的核心引擎，被 AppModel 调度，增加 AVAudioSession 隔离配置
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AVFoundation
import Foundation
import os.lock
import Speech

final class SpeechRecognitionService: @unchecked Sendable {
    enum SpeechError: Error {
        case recognizerUnavailable
        case audioPermissionDenied
        case speechPermissionDenied
    }
    private let audioEngine = AVAudioEngine()
    private let lock = OSAllocatedUnfairLock(initialState: ServiceState())

    deinit {
        stop()
    }

    func requestPermissions() async -> Bool {
        let micAllowed = await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { allowed in
                continuation.resume(returning: allowed)
            }
        }

        let speechAllowed = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }

        return micAllowed && speechAllowed
    }

    func start(
        language: AppLanguage,
        onLevel: @escaping @Sendable (CGFloat) -> Void,
        onText: @escaping @Sendable (String) -> Void
    ) async throws {
        guard permissionsGranted() else {
            throw missingPermissionError()
        }

        guard let recognizer = SFSpeechRecognizer(locale: language.locale), recognizer.isAvailable else {
            throw SpeechError.recognizerUnavailable
        }

        stop()

        let inputNode = audioEngine.inputNode
        // [NEW]: 开启 macOS 的硬件级回声消除与环境降噪
        // 通过 Voice Processing 引导系统识别音频，从而过滤扬声器回馈。
        try inputNode.setVoiceProcessingEnabled(true)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true

        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            
            let currentLevel = self.lock.withLock { state -> CGFloat in
                guard let session = state.session else { return 0.05 }
                
                // [NEW]: 250ms "点火延迟" (Ignition Lag)
                // 等待硬件回声消除模型建立（AEC Convergence），期间的音频不喂给识别引擎。
                let elapsed = Date().timeIntervalSince(session.startTime)
                if elapsed > 0.25 {
                    request.append(buffer)
                }
                
                return session.pushLevel(from: buffer)
            }
            onLevel(currentLevel)
        }

        audioEngine.prepare()
        try audioEngine.start()

        let recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            if let result {
                let text = result.bestTranscription.formattedString
                self.lock.withLock { state in
                    state.session?.updateText(text)
                }
                onText(text)
            }
        }

        lock.withLock { state in
            state.session = RecognitionSession(request: request, task: recognitionTask)
        }
    }

    /// [REFACTORED]: 瞬时停止并返回快照，不再等待闭包回调
    @discardableResult
    func stop() -> String {
        let session = lock.withLock { state -> RecognitionSession? in
            defer { state.session = nil }
            return state.session
        }

        guard let session else { return "" }

        // 1. 立即获取当前文字快照
        let finalText = session.currentText

        // 2. 暴力切断引擎与任务
        session.request.endAudio()
        session.task.cancel()
        
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)

        return finalText
    }

    private func permissionsGranted() -> Bool {
        AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
            && SFSpeechRecognizer.authorizationStatus() == .authorized
    }

    private func missingPermissionError() -> SpeechError {
        if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized {
            return .audioPermissionDenied
        }
        return .speechPermissionDenied
    }

    fileprivate static func makeSmoothedLevel(from buffer: AVAudioPCMBuffer, previous: CGFloat) -> CGFloat {
        guard let channelData = buffer.floatChannelData?.pointee else { return previous * 0.85 }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return previous * 0.85 }

        var sum: Float = 0
        for index in 0..<frameCount {
            let sample = channelData[index]
            sum += sample * sample
        }

        let rms = sqrt(sum / Float(frameCount))
        let normalized = min(max(CGFloat(rms) * 8.5, 0.05), 1.0)
        let blend: CGFloat = normalized > previous ? 0.40 : 0.15
        return previous + (normalized - previous) * blend
    }
}

private struct ServiceState {
    var session: RecognitionSession?
}

private final class RecognitionSession {
    let request: SFSpeechAudioBufferRecognitionRequest
    let task: SFSpeechRecognitionTask
    let startTime = Date()
    private(set) var currentText = ""
    private var level: CGFloat = 0

    init(request: SFSpeechAudioBufferRecognitionRequest, task: SFSpeechRecognitionTask) {
        self.request = request
        self.task = task
    }

    func updateText(_ text: String) {
        currentText = text
    }

    func pushLevel(from buffer: AVAudioPCMBuffer) -> CGFloat {
        let next = SpeechRecognitionService.makeSmoothedLevel(from: buffer, previous: level)
        level = next
        return next
    }
}
