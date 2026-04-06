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
        let keycode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        
        let matched: Bool
        let isDown: Bool
        
        if hotkey.isFnOnly {
            // 特殊处理 Fn: 它只在 flagsChanged 中出现，且没有独立的 keyDown/Up
            matched = (keycode == kVK_Function)
            isDown = flags.contains(.maskSecondaryFn)
        } else {
            // 处理常规组合键
            matched = (keycode == hotkey.keyCode)
            // 检查修饰键是否完全匹配
            let eventModifiers = flagsToModifiers(flags)
            let modifiersMatch = (eventModifiers == hotkey.modifierFlags)
            
            if matched && modifiersMatch {
                isDown = (type == .keyDown)
            } else {
                // 如果当前正在按住，但松开了修饰键，也视为抬起
                if isPressed && type == .flagsChanged && !modifiersMatch {
                    updateState(isDown: false)
                }
                return Unmanaged.passUnretained(event)
            }
        }

        if matched {
            updateState(isDown: isDown)
            // 如果成功匹配并处理，拦截事件防止透传到系统其他应用
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func updateState(isDown: Bool) {
        if isDown != isPressed {
            isPressed = isDown
            onPressChanged?(isDown)
        }
    }

    private func flagsToModifiers(_ flags: CGEventFlags) -> NSEvent.ModifierFlags {
        var modifiers = NSEvent.ModifierFlags()
        if flags.contains(.maskCommand) { modifiers.insert(NSEvent.ModifierFlags.command) }
        if flags.contains(.maskShift) { modifiers.insert(NSEvent.ModifierFlags.shift) }
        if flags.contains(.maskAlternate) { modifiers.insert(NSEvent.ModifierFlags.option) }
        if flags.contains(.maskControl) { modifiers.insert(NSEvent.ModifierFlags.control) }
        return modifiers
    }

    private func reenableTapIfNeeded() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }
}
