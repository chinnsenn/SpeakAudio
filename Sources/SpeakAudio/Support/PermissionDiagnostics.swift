/**
 * [INPUT]: 依赖 ApplicationServices/CoreGraphics/AVFoundation/Speech 的系统权限查询与请求 API
 * [OUTPUT]: 对外提供 PermissionDiagnostics 与 PermissionItem，供设置页展示权限状态
 * [POS]: Support 的环境诊断器，为 Fn 监听、注入与语音识别提供运行前真相
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import ApplicationServices
import AVFoundation
import CoreGraphics
import Foundation
import Observation
import Speech

struct PermissionItem: Identifiable, Equatable {
    enum State: Equatable {
        case granted
        case missing

        var title: String {
            switch self {
            case .granted:
                "已允许"
            case .missing:
                "未允许"
            }
        }
    }

    let id: String
    let title: String
    let detail: String
    let state: State
}

@MainActor
@Observable
final class PermissionDiagnostics {
    var items: [PermissionItem] = []

    init() {
        refresh()
    }

    func refresh() {
        items = [
            PermissionItem(
                id: "accessibility",
                title: "辅助功能",
                detail: "全局监听 Fn 与访问焦点输入框都依赖它。",
                state: AXIsProcessTrusted() ? .granted : .missing
            ),
            PermissionItem(
                id: "input-monitoring",
                title: "输入监控",
                detail: "全局拦截 Fn 键事件需要它。",
                state: CGPreflightListenEventAccess() ? .granted : .missing
            ),
            PermissionItem(
                id: "event-posting",
                title: "事件发送",
                detail: "模拟 Cmd+V 粘贴需要它。",
                state: CGPreflightPostEventAccess() ? .granted : .missing
            ),
            PermissionItem(
                id: "microphone",
                title: "麦克风",
                detail: "按住 Fn 录音需要它。",
                state: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized ? .granted : .missing
            ),
            PermissionItem(
                id: "speech-recognition",
                title: "语音识别",
                detail: "Apple Speech 流式转录需要它。",
                state: SFSpeechRecognizer.authorizationStatus() == .authorized ? .granted : .missing
            )
        ]
    }

    func requestMissingPermissions() {
        let accessibilityOptions = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(accessibilityOptions)
        _ = CGRequestListenEventAccess()
        _ = CGRequestPostEventAccess()

        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        SFSpeechRecognizer.requestAuthorization { _ in }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.refresh()
        }
    }
}
