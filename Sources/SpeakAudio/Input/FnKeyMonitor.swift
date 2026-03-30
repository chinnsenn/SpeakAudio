/**
 * [INPUT]: 依赖 ApplicationServices 的 CGEvent tap 与 Carbon 的 Fn keycode 常量
 * [OUTPUT]: 对外提供 FnKeyMonitor，全局监听并抑制 Fn 事件
 * [POS]: Input 模块的入口守门员，驱动录音会话起止
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import ApplicationServices
import Carbon.HIToolbox
import Foundation

final class FnKeyMonitor {
    enum StartError: LocalizedError {
        case accessibilityDenied
        case inputMonitoringDenied
        case eventTapCreationFailed

        var errorDescription: String? {
            switch self {
            case .accessibilityDenied:
                "需要开启辅助功能权限"
            case .inputMonitoringDenied:
                "需要开启输入监控权限"
            case .eventTapCreationFailed:
                "无法建立 Fn 全局监听"
            }
        }
    }

    var onPressChanged: (@Sendable (Bool) -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isFnDown = false

    func start() throws {
        guard eventTap == nil else { return }
        guard AXIsProcessTrusted() else {
            throw StartError.accessibilityDenied
        }
        guard CGPreflightListenEventAccess() else {
            throw StartError.inputMonitoringDenied
        }

        let mask = (1 << CGEventType.flagsChanged.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else {
                return Unmanaged.passUnretained(event)
            }

            let monitor = Unmanaged<FnKeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                monitor.reenableTapIfNeeded()
                return Unmanaged.passUnretained(event)
            }
            guard type == .flagsChanged else {
                return Unmanaged.passUnretained(event)
            }
            return monitor.handle(event: event)
        }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: userInfo
        ) else {
            throw StartError.eventTapCreationFailed
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        runLoopSource = nil
        eventTap = nil
        isFnDown = false
    }

    private func handle(event: CGEvent) -> Unmanaged<CGEvent>? {
        let keycode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        guard keycode == kVK_Function else {
            return Unmanaged.passUnretained(event)
        }

        let currentlyDown = event.flags.contains(.maskSecondaryFn)
        if currentlyDown != isFnDown {
            isFnDown = currentlyDown
            onPressChanged?(currentlyDown)
        }

        // 直接吞掉 Fn 事件，避免系统接管弹出 emoji 面板。
        return nil
    }

    private func reenableTapIfNeeded() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }
}
