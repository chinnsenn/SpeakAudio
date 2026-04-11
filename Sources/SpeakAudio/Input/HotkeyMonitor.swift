/**
 * [INPUT]: 依赖 ApplicationServices 的 CGEvent tap，依赖 Support/Hotkey 模型
 * [OUTPUT]: 对外提供 HotkeyMonitor，全局监听并匹配用户自定义热键
 * [POS]: Input 模块的通用触发器，支持修饰键与组合键的精准识别与拦截
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

final class HotkeyMonitor: @unchecked Sendable {
    enum StartError: LocalizedError {
        case accessibilityDenied
        case inputMonitoringDenied
        case eventTapCreationFailed

        var errorDescription: String? {
            switch self {
            case .accessibilityDenied: "需要开启辅助功能权限"
            case .inputMonitoringDenied: "需要开启输入监控权限"
            case .eventTapCreationFailed: "无法建立全局热键监听"
            }
        }
    }

    var onPressChanged: (@Sendable (Bool) -> Void)?
    private(set) var hotkey: Hotkey = .default

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isPressed = false

    func update(hotkey: Hotkey) {
        self.hotkey = hotkey
        self.isPressed = false
    }

    func start() throws {
        guard eventTap == nil else { return }
        guard AXIsProcessTrusted() else { throw StartError.accessibilityDenied }
        guard CGPreflightListenEventAccess() else { throw StartError.inputMonitoringDenied }

        // 监听 按下、抬起 以及 修饰键变化 (Fn 属于修饰键变化)
        let mask = (1 << CGEventType.keyDown.rawValue) | 
                   (1 << CGEventType.keyUp.rawValue) | 
                   (1 << CGEventType.flagsChanged.rawValue)
        
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
            
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                monitor.reenableTapIfNeeded()
                return Unmanaged.passUnretained(event)
            }
            
            return monitor.handle(type: type, event: event)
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
        isPressed = false
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let keycode = event.getIntegerValueField(.keyboardEventKeycode)
        let eventFlags = event.flags
        let currentModifiers = flagsToModifiers(eventFlags)
        
        // [UNIFIED MATCH]: 检查当前按键与修饰位是否与设定的热键一致
        let keyMatched = (Int(keycode) == hotkey.keyCode)
        let modifiersMatched = (currentModifiers == hotkey.modifierFlags)
        
        if keyMatched && modifiersMatched {
            // [ATOMIC STATE]: 根据事件类型判定按下/抬起状态
            let isDown = (type == .keyDown) || (type == .flagsChanged && currentModifiers.contains(hotkey.modifierFlags))
            updateState(isDown: isDown)
            // [INTERCEPT]: 吞掉匹配的热键事件，阻止分发到焦点窗口
            return nil
        } else if isPressed {
            // [SAFETY RELAX]: 按住状态下修饰键或按键失效，触发抬起
            if !modifiersMatched || (type == .keyUp && keyMatched) {
                updateState(isDown: false)
                // [INTERCEPT]: 抬起事件同样拦截，保持对称
                return nil
            }
        }

        // [PASSTHROUGH]: 非热键事件透传，不影响正常输入
        return Unmanaged.passUnretained(event)
    }

    private func updateState(isDown: Bool) {
        if isDown != isPressed {
            isPressed = isDown
            print("[DEBUG] HotkeyMonitor: State -> \(isDown ? "DOWN" : "UP") | Key: \(hotkey.displayString)")
            onPressChanged?(isDown)
        }
    }

    private func flagsToModifiers(_ flags: CGEventFlags) -> NSEvent.ModifierFlags {
        var modifiers = NSEvent.ModifierFlags()
        if flags.contains(.maskCommand) { modifiers.insert(.command) }
        if flags.contains(.maskShift) { modifiers.insert(.shift) }
        if flags.contains(.maskAlternate) { modifiers.insert(.option) }
        if flags.contains(.maskControl) { modifiers.insert(.control) }
        // Fn/Globe 统一映射到 .function
        if flags.contains(.maskSecondaryFn) || flags.contains(CGEventFlags(rawValue: UInt64(NSEvent.ModifierFlags.function.rawValue))) { 
            modifiers.insert(.function) 
        }
        return modifiers
    }

    private func reenableTapIfNeeded() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }
}
