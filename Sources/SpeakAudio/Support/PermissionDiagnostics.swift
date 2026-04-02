/**
 * [INPUT]: 依赖 ApplicationServices/CoreGraphics/AVFoundation/Speech 的系统权限查询与请求 API
 * [OUTPUT]: 对外提供 PermissionDiagnostics 与 PermissionItem，供设置页与 Onboarding 展示权限状态
 * [POS]: Support 的环境诊断器，为 Fn 监听、注入与语音识别提供运行前真相
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import ApplicationServices
import AVFoundation
import Foundation
import Observation
import Speech

struct PermissionItem: Identifiable, Equatable {
    enum State: Equatable {
        case granted
        case missing
        case stale // 授权已在系统列表，但 API 实际不可用（需重置）

        var title: String {
            switch self {
            case .granted: return "已允许"
            case .missing: return "未允许"
            case .stale: return "需重置"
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
    
    var isFullyGranted: Bool {
        items.allSatisfy { $0.state == .granted }
    }

    init() {
        refresh()
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: NSApplication.didBecomeActiveNotification,
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func appDidBecomeActive() {
        refresh()
    }

    func refresh() {
        items = [
            PermissionItem(
                id: "accessibility",
                title: "辅助功能",
                detail: "全局监听快捷键与访问焦点输入框依赖它。",
                state: checkAccessibilityAccess()
            ),
            PermissionItem(
                id: "microphone",
                title: "麦克风",
                detail: "捕获您的语音输入依赖它。",
                state: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized ? .granted : .missing
            ),
            PermissionItem(
                id: "speech-recognition",
                title: "语音识别",
                detail: "将您的语音在本地端初步转义依赖它。",
                state: SFSpeechRecognizer.authorizationStatus() == .authorized ? .granted : .missing
            )
        ]
    }

    private func checkAccessibilityAccess() -> PermissionItem.State {
        // 第一层：基础 API 状态
        let isTrusted = AXIsProcessTrusted()
        
        // 第二层：Truth Probe (真相同构探针)
        // 即使 AXIsProcessTrusted 返回 true，系统数据库也可能失效
        // 我们通过尝试读取一个最基础的系统级属性来探测
        let systemWide = AXUIElementCreateSystemWide()
        var focusedElement: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedElement)
        
        if isTrusted {
            // 如果 API 宣称授权，但实际调用返回 apiDisabled 或拒绝，则判定为 stale
            if status == .apiDisabled || status == .failure {
                return .stale
            }
            return .granted
        } else {
            return .missing
        }
    }

    func requestAccessibility() {
        if checkAccessibilityAccess() == .stale {
            openSystemAccessibilitySettings()
            return
        }
        
        let accessibilityOptions = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(accessibilityOptions)
        scheduleRefresh()
    }

    func openSystemAccessibilitySettings() {
        let urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }

    func requestMicrophone() {
        AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
            self?.scheduleRefresh()
        }
    }

    func requestSpeechRecognition() {
        SFSpeechRecognizer.requestAuthorization { [weak self] _ in
            self?.scheduleRefresh()
        }
    }
    
    private func scheduleRefresh() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            self.refresh()
        }
    }
}
