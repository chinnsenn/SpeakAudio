/**
 * [INPUT]: 依赖 AVFoundation 的音频输入与 Speech 的流式识别
 * [OUTPUT]: 对外提供 SpeechRecognitionService，输出实时文本与平滑 RMS 电平
 * [POS]: Audio 模块的核心引擎，被 AppModel 调度驱动整个语音输入链路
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
        stopCurrentTask()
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

        stopCurrentTask()

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            request.append(buffer)
            let level = self.lock.withLock { state in
                state.session?.pushLevel(from: buffer) ?? 0.05
            }
            onLevel(level)
        }

        audioEngine.prepare()
        try audioEngine.start()

        let recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }

            if let result {
                let text = result.bestTranscription.formattedString
                let finishedText = self.lock.withLock { state in
                    state.session?.recordPartialText(text, isFinal: result.isFinal)
                }
                onText(text)
                if let finishedText {
                    self.resumeSession(with: finishedText)
                }
            }

            if error != nil {
                let fallback = self.lock.withLock { state in
                    state.session?.consumePartialText() ?? ""
                }
                self.resumeSession(with: fallback)
            }
        }

        lock.withLock { state in
            state.session = RecognitionSession(request: request, task: recognitionTask)
        }
    }

    func stop() async -> String {
        let snapshot = lock.withLock { state in
            SessionSnapshot(
                request: state.session?.request,
                partialText: state.session?.partialText ?? ""
            )
        }

        snapshot.request?.endAudio()
        finishAudioGraph()

        let finalized = await withTaskGroup(of: String.self) { group in
            group.addTask { [weak self] in
                await withCheckedContinuation { continuation in
                    guard let self else {
                        continuation.resume(returning: snapshot.partialText)
                        return
                    }
                    self.lock.withLock { state in
                        guard let session = state.session else {
                            continuation.resume(returning: snapshot.partialText)
                            return
                        }
                        session.finalContinuation = continuation
                    }
                }
            }
            group.addTask {
                try? await Task.sleep(for: .milliseconds(900))
                return snapshot.partialText
            }

            let result = await group.next() ?? snapshot.partialText
            group.cancelAll()
            return result
        }

        stopCurrentTask()
        return finalized
    }

    private func stopCurrentTask() {
        let session = lock.withLock { state -> RecognitionSession? in
            defer { state.session = nil }
            return state.session
        }

        session?.task.cancel()
        if let text = session?.consumePartialText() {
            session?.finalContinuation?.resume(returning: text)
            session?.finalContinuation = nil
        }
        finishAudioGraph()
    }

    private func finishAudioGraph() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
    }

    private func resumeSession(with text: String) {
        let session = lock.withLock { state -> RecognitionSession? in
            defer { state.session = nil }
            return state.session
        }
        session?.finalContinuation?.resume(returning: text)
        session?.finalContinuation = nil
        session?.task.cancel()
        finishAudioGraph()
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

private struct SessionSnapshot {
    let request: SFSpeechAudioBufferRecognitionRequest?
    let partialText: String
}

private final class RecognitionSession {
    let request: SFSpeechAudioBufferRecognitionRequest
    let task: SFSpeechRecognitionTask
    var partialText = ""
    var level: CGFloat = 0
    var finalContinuation: CheckedContinuation<String, Never>?

    init(request: SFSpeechAudioBufferRecognitionRequest, task: SFSpeechRecognitionTask) {
        self.request = request
        self.task = task
    }

    func pushLevel(from buffer: AVAudioPCMBuffer) -> CGFloat {
        let next = SpeechRecognitionService.makeSmoothedLevel(from: buffer, previous: level)
        level = next
        return next
    }

    func recordPartialText(_ text: String, isFinal: Bool) -> String? {
        partialText = text
        return isFinal ? text : nil
    }

    func consumePartialText() -> String {
        partialText
    }
}
