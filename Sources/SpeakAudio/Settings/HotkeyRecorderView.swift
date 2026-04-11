/**
 * [INPUT]: 依赖 SwiftUI，依赖 Support/Hotkey 模型，通过 AppKit 捕捉原始按键事件
 * [OUTPUT]: 对外提供 HotkeyRecorderView 组件，支持热键的录制与可视化
 * [POS]: Settings 模块的交互组件，负责将物理按键转化为配置模型
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI
import AppKit
import Carbon.HIToolbox

struct HotkeyRecorderView: View {
    @Binding var hotkey: Hotkey
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 12) {
            Text("唤起热键")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)

            Button {
                startRecording()
            } label: {
                Text(isRecording ? "请按下按键..." : hotkey.displayString)
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .frame(minWidth: 80)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(isRecording ? Color.accentColor.opacity(0.1) : Color(NSColor.controlBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isRecording ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hotkey Recorder")
            .accessibilityIdentifier("settings.basics.hotkeyRecorder.record")

            if !isRecording && hotkey != .default {
                Button {
                    hotkey = .default
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("重置为默认 Fn")
                .accessibilityIdentifier("settings.basics.hotkeyRecorder.reset")
            }
        }
        .accessibilityIdentifier("settings.basics.hotkeyRecorder")
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            // 处理 Fn (这是 flagsChanged)
            if event.type == .flagsChanged && event.keyCode == kVK_Function {
                if event.modifierFlags.contains(NSEvent.ModifierFlags.function) {
                    self.save(keyCode: Int(event.keyCode), modifiers: 0)
                    return nil
                }
                return event
            }
            
            // 处理普通按键 (必须有修饰键，或者是非功能键)
            if event.type == .keyDown {
                let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                
                // 如果只按下了修饰键本身，不予录制，等待 keyDown
                if isOnlyModifier(event.keyCode) { return nil }
                
                self.save(keyCode: Int(event.keyCode), modifiers: Int(modifiers.rawValue))
                return nil
            }
            
            return event
        }
    }

    private func stopRecording() {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        isRecording = false
    }

    private func save(keyCode: Int, modifiers: Int) {
        self.hotkey = Hotkey(keyCode: keyCode, modifiers: modifiers)
        self.stopRecording()
    }

    private func isOnlyModifier(_ keyCode: UInt16) -> Bool {
        let modifiers: [Int] = [
            kVK_Command, kVK_Shift, kVK_Option, kVK_Control,
            kVK_RightCommand, kVK_RightShift, kVK_RightOption, kVK_RightControl,
            kVK_CapsLock, kVK_Function
        ]
        return modifiers.contains(Int(keyCode))
    }
}
