/**
 * [INPUT]: 依赖 AppKit 剪贴板/NSWorkspace、Carbon 输入源 API、CGEvent 键盘事件、AX 能力探测与 AXManualAccessibility 激活
 * [OUTPUT]: 对外提供 TextInjector，将文本安全注入当前聚焦输入框
 * [POS]: Input 模块的最终出口，负责 Electron AX 激活、焦点检测（系统级+应用级）、输入源切换与粘贴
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

    // ─── Focused Input Detection ────────────────────────────────────────

    private static func hasFocusedInputElement() -> Bool {
        // Electron / Chromium 默认不暴露完整 AX 树，必须先激活
        activateAccessibilityTreeIfNeeded()

        let system = AXUIElementCreateSystemWide()
        var focusedObject: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            system, kAXFocusedUIElementAttribute as CFString, &focusedObject
        )

        if status == .success, let focusedObject {
            let element = unsafeBitCast(focusedObject, to: AXUIElement.self)
            if isEditableElement(element) { return true }
            if findEditableDescendant(of: element, maxDepth: 4) { return true }
        }

        // 系统级查询失败（Electron 常见）→ app 级查询
        return appLevelFocusCheck()
    }

    // ─── Electron AX Tree Activation ────────────────────────────────────
    // Chromium 出于性能考虑懒加载 AX 树，需要手动激活

    private static func activateAccessibilityTreeIfNeeded() {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return }
        let appElement = AXUIElementCreateApplication(frontApp.processIdentifier)
        // 对非 Electron 应用调用无副作用，对 Electron 应用激活完整 AX 树
        AXUIElementSetAttributeValue(
            appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue
        )
    }

    // ─── App-Level Focus Fallback ───────────────────────────────────────
    // 某些应用的焦点元素只能通过 app 级查询获取

    private static func appLevelFocusCheck() -> Bool {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return false }
        let appElement = AXUIElementCreateApplication(frontApp.processIdentifier)

        var focusedRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef
        )
        guard status == .success, let focusedRef else { return false }

        let element = unsafeBitCast(focusedRef, to: AXUIElement.self)
        if isEditableElement(element) { return true }
        return findEditableDescendant(of: element, maxDepth: 4)
    }

    // ─── Capability-Based Editability Probe ─────────────────────────────
    // 哲学：不问 "你是谁（role）"，只问 "你能接受文字吗（settable value）"

    private static func isEditableElement(_ element: AXUIElement) -> Bool {
        // 最可靠的信号：Value 属性可写 = 接受文字输入
        var settable: DarwinBoolean = false
        let settableStatus = AXUIElementIsAttributeSettable(
            element, kAXValueAttribute as CFString, &settable
        )
        if settableStatus == .success, settable.boolValue { return true }

        // 辅助信号：SelectedTextRange 存在 = 文本编辑区域
        if attributeExists(kAXSelectedTextRangeAttribute as CFString, on: element) {
            return true
        }

        // 角色兜底：某些框架的 Value 不报 settable，但角色明确
        let role = stringAttribute(kAXRoleAttribute as CFString, on: element) ?? ""
        return role == kAXTextFieldRole as String
            || role == kAXTextAreaRole as String
            || role == "AXSearchField"
            || role == kAXComboBoxRole as String
            || role == "AXWebArea"  // Electron / WebKit 编辑区域
    }

    // ─── Recursive Descendant Search ────────────────────────────────────
    // 限制深度避免在庞大 AX 树中爆炸

    private static func findEditableDescendant(of element: AXUIElement, maxDepth: Int) -> Bool {
        guard maxDepth > 0 else { return false }

        var childrenRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            element, kAXChildrenAttribute as CFString, &childrenRef
        )
        guard status == .success, let childrenRef else { return false }

        let children = unsafeBitCast(childrenRef, to: CFArray.self) as [AnyObject]
        for child in children {
            let childElement = unsafeBitCast(child, to: AXUIElement.self)
            if isEditableElement(childElement) { return true }
            if findEditableDescendant(of: childElement, maxDepth: maxDepth - 1) {
                return true
            }
        }
        return false
    }

    private static func attributeExists(_ attribute: CFString, on element: AXUIElement) -> Bool {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        return status == .success && value != nil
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
