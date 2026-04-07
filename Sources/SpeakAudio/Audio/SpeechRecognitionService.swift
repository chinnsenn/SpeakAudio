/**
 * [INPUT]: 依赖 AVFoundation 的音频输入与 Speech 的流式识别
 * [OUTPUT]: 对外提供 SpeechRecognitionService，输出实时文本与平滑 RMS 电平
 * [POS]: Audio 模块的核心引擎，采用极简隔离的会话生命周期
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
    
    private let stateLock = OSAllocatedUnfairLock(initialState: ServiceState())
    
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
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            throw SpeechError.audioPermissionDenied
        }
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            throw SpeechError.speechPermissionDenied
        }

        guard let recognizer = SFSpeechRecognizer(locale: language.locale), recognizer.isAvailable else {
            throw SpeechError.recognizerUnavailable
        }

        // [CLEANUP]: 启动前销毁任何可能残留的旧会话
        stop()

        // [ISOLATION]: 每次启动创建一个全新的会话与专属 AVAudioEngine，彻底杜绝图污染
        let session = RecognitionSession()
        let engine = session.audioEngine
        let inputNode = engine.inputNode
        let request = session.request

        let format = inputNode.outputFormat(forBus: 0)
        
        // 移除 Voice Processing，回归原生采集流以保证兼容性
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            session.append(buffer: buffer)
            
            let level = session.pushLevel(from: buffer)
            onLevel(level)
        }

        engine.prepare()
        try engine.start()

        let task = recognizer.recognitionTask(with: request) { result, error in
            if let result {
                let text = result.bestTranscription.formattedString
                session.updateText(text)
                onText(text)
            }
            if let error {
                print("[DEBUG] SpeechService: Task error/end -> \(error.localizedDescription)")
            }
        }
        
        session.task = task
        
        stateLock.withLock { state in
            state.activeSession = session
        }
    }

    @discardableResult
    func stop() -> String {
        let sessionToStop = stateLock.withLock { state -> RecognitionSession? in
            let session = state.activeSession
            state.activeSession = nil
            return session
        }

        guard let session = sessionToStop else { return "" }
        
        // 瞬间提取当前结果
        let finalText = session.currentText
        
        // [GRACEFUL TEARDOWN]: 让内部对象自我销毁硬件连接
        session.stop()
        
        return finalText
    }
}

private struct ServiceState {
    var activeSession: RecognitionSession?
}

// 独占完整生命周期的录音状态实体
private final class RecognitionSession: @unchecked Sendable {
    let audioEngine = AVAudioEngine()
    let request = SFSpeechAudioBufferRecognitionRequest()
    var task: SFSpeechRecognitionTask?
    
    // [STATE MACHINE]: 在底层隔离自己的属性突变，不受上层业务干扰
    private let internalLock = OSAllocatedUnfairLock(initialState: SessionData())

    init() {
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
    }

    var currentText: String {
        internalLock.withLock { $0.text }
    }

    func updateText(_ newText: String) {
        internalLock.withLock { $0.text = newText }
    }

    func append(buffer: AVAudioPCMBuffer) {
        request.append(buffer)
    }

    func pushLevel(from buffer: AVAudioPCMBuffer) -> CGFloat {
        internalLock.withLock { state in
            let next = makeSmoothedLevel(from: buffer, previous: state.level)
            state.level = next
            return next
        }
    }

    func stop() {
        request.endAudio()
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        // 使用 finish 让遗留数据安全结算，不暴力取消
        task?.finish()
    }
    
    private func makeSmoothedLevel(from buffer: AVAudioPCMBuffer, previous: CGFloat) -> CGFloat {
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

private struct SessionData {
    var text: String = ""
    var level: CGFloat = 0.05
}
