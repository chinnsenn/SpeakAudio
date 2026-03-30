/**
 * [INPUT]: 依赖 AppKit 剪贴板、Carbon 输入源 API 与 CGEvent 键盘事件
 * [OUTPUT]: 对外提供 TextInjector，将文本安全注入当前聚焦输入框
 * [POS]: Input 模块的最终出口，负责输入源切换、粘贴与恢复现场
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

@MainActor
final class TextInjector {
    enum InjectionError: LocalizedError {
        case accessibilityDenied
        case noFocusedInput
        case pasteShortcutUnavailable

        var errorDescription: String? {
            switch self {
            case .accessibilityDenied:
                "需要开启辅助功能权限"
            case .noFocusedInput:
                "请先聚焦一个可输入的文本框"
            case .pasteShortcutUnavailable:
                "无法发送粘贴快捷键"
            }
        }
    }

    func inject(text: String) async throws {
        guard !text.isEmpty else { return }
        guard AXIsProcessTrusted() else {
            throw InjectionError.accessibilityDenied
        }
        guard Self.hasFocusedInputElement() else {
            throw InjectionError.noFocusedInput
        }

        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot.capture(from: pasteboard)
        let originalSource = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
        let shouldSwitch = Self.isCJKInputSource(originalSource)
        let asciiSource = shouldSwitch ? Self.findASCIISource() : nil

        defer {
            snapshot.restore(to: pasteboard)
            if let originalSource {
                TISSelectInputSource(originalSource)
            }
        }

        if let asciiSource {
            TISSelectInputSource(asciiSource)
            try? await Task.sleep(for: .milliseconds(120))
        }

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        try? await Task.sleep(for: .milliseconds(40))
        guard Self.postPasteShortcut() else {
            throw InjectionError.pasteShortcutUnavailable
        }
        try? await Task.sleep(for: .milliseconds(120))
    }

    private static func postPasteShortcut() -> Bool {
        guard
            let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
            let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else {
            return false
        }

        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }

    private static func hasFocusedInputElement() -> Bool {
        let system = AXUIElementCreateSystemWide()
        var focusedObject: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedObject)
        guard status == .success, let focusedObject else { return false }

        let element = unsafeBitCast(focusedObject, to: AXUIElement.self)
        if isEditableTextElement(element) {
            return true
        }

        var focusedWindowObject: CFTypeRef?
        let windowStatus = AXUIElementCopyAttributeValue(system, kAXFocusedWindowAttribute as CFString, &focusedWindowObject)
        guard windowStatus == .success, let focusedWindowObject else { return false }
        let window = unsafeBitCast(focusedWindowObject, to: AXUIElement.self)
        return isEditableTextElement(window)
    }

    private static func isEditableTextElement(_ element: AXUIElement) -> Bool {
        if booleanAttribute(kAXFocusedAttribute as CFString, on: element) == true,
           booleanAttribute(kAXEnabledAttribute as CFString, on: element) != false,
           attributeExists(kAXSelectedTextRangeAttribute as CFString, on: element) {
            return true
        }

        let role = stringAttribute(kAXRoleAttribute as CFString, on: element) ?? ""
        return role == kAXTextFieldRole as String
            || role == kAXTextAreaRole as String
            || role == "AXSearchField"
            || role == kAXComboBoxRole as String
    }

    private static func attributeExists(_ attribute: CFString, on element: AXUIElement) -> Bool {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        return status == .success && value != nil
    }

    private static func booleanAttribute(_ attribute: CFString, on element: AXUIElement) -> Bool? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success, let value else { return nil }
        return (value as? Bool)
    }

    private static func stringAttribute(_ attribute: CFString, on element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success, let value else { return nil }
        return value as? String
    }

    private static func findASCIISource() -> TISInputSource? {
        let properties = [kTISPropertyInputSourceIsASCIICapable: true] as CFDictionary
        guard let list = TISCreateInputSourceList(properties, false)?.takeRetainedValue() as? [TISInputSource] else {
            return nil
        }

        return list.first {
            let sourceID = stringProperty(kTISPropertyInputSourceID, from: $0) ?? ""
            return sourceID.contains("ABC") || sourceID.contains("US")
        } ?? list.first
    }

    private static func isCJKInputSource(_ source: TISInputSource?) -> Bool {
        guard let source else { return false }
        if let languages = stringArrayProperty(kTISPropertyInputSourceLanguages, from: source) {
            return languages.contains { $0.hasPrefix("zh") || $0.hasPrefix("ja") || $0.hasPrefix("ko") }
        }

        let sourceID = stringProperty(kTISPropertyInputSourceID, from: source) ?? ""
        return sourceID.localizedCaseInsensitiveContains("Pinyin")
            || sourceID.localizedCaseInsensitiveContains("Kotoeri")
            || sourceID.localizedCaseInsensitiveContains("Korean")
    }

    private static func stringProperty(_ key: CFString, from source: TISInputSource) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }

    private static func stringArrayProperty(_ key: CFString, from source: TISInputSource) -> [String]? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFArray>.fromOpaque(pointer).takeUnretainedValue() as? [String]
    }
}

private struct PasteboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    static func capture(from pasteboard: NSPasteboard) -> PasteboardSnapshot {
        let items = pasteboard.pasteboardItems?.map { item in
            Dictionary(uniqueKeysWithValues: item.types.compactMap { type in
                item.data(forType: type).map { (type, $0) }
            })
        } ?? []
        return PasteboardSnapshot(items: items)
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }

        let restoredItems = items.map { dataMap -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, data) in dataMap {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(restoredItems)
    }
}
