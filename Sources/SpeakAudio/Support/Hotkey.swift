/**
 * [INPUT]: 依赖 Carbon.HIToolbox 的虚拟键值常量，依赖 AppKit 的修饰键定义
 * [OUTPUT]: 对外提供 Hotkey 结构体，支持 Codable 与 UI 友好字符串表示
 * [POS]: Support 模块的基础模型，定义全局热键的内存形态
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit
import Carbon.HIToolbox
import Foundation

struct Hotkey: Codable, Equatable, Sendable {
    let keyCode: Int
    let modifiers: Int // NSEvent.ModifierFlags.rawValue

    static let `default` = Hotkey(keyCode: kVK_Function, modifiers: 0)

    var modifierFlags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: UInt(modifiers))
    }

    var isFnOnly: Bool {
        keyCode == kVK_Function
    }

    /// 转换成用户可读的字符串，如 "⌘⌥S" 或 "Fn"
    var displayString: String {
        if isFnOnly { return "Fn" }
        
        var str = ""
        let flags = modifierFlags
        if flags.contains(.control) { str += "⌃" }
        if flags.contains(.option) { str += "⌥" }
        if flags.contains(.shift) { str += "⇧" }
        if flags.contains(.command) { str += "⌘" }
        
        str += keyName(for: keyCode)
        return str
    }

    private func keyName(for keyCode: Int) -> String {
        switch keyCode {
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Space: return "␣"
        case kVK_Delete: return "⌫"
        case kVK_Escape: return "⎋"
        case kVK_Command: return "⌘"
        case kVK_Shift: return "⇧"
        case kVK_CapsLock: return "⇪"
        case kVK_Option: return "⌥"
        case kVK_Control: return "⌃"
        case kVK_RightShift: return "⇧"
        case kVK_RightOption: return "⌥"
        case kVK_RightControl: return "⌃"
        case kVK_VolumeUp: return "🔊"
        case kVK_VolumeDown: return "🔉"
        case kVK_Mute: return "🔇"
        default:
            if let char = keyCodeToChar(keyCode) {
                return char.uppercased()
            }
            return "K\(keyCode)"
        }
    }

    private func keyCodeToChar(_ keyCode: Int) -> String? {
        let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue()
        let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        let dataPtr = unsafeBitCast(layoutData, to: CFData.self)
        let rawData = CFDataGetBytePtr(dataPtr)

        var deadKeyState: UInt32 = 0
        let maxLength = 4
        var unicodeString = [UniChar](repeating: 0, count: maxLength)
        var actualLength = 0

        let result = UCKeyTranslate(
            unsafeBitCast(rawData, to: UnsafePointer<UCKeyboardLayout>.self),
            UInt16(keyCode),
            UInt16(kUCKeyActionDisplay),
            0,
            UInt32(LMGetKbdType()),
            UInt32(kUCKeyTranslateNoDeadKeysBit),
            &deadKeyState,
            maxLength,
            &actualLength,
            &unicodeString
        )

        guard result == noErr else { return nil }
        return String(utf16CodeUnits: unicodeString, count: actualLength)
    }
}
