/**
 * [INPUT]: 依赖 SwiftUI App 生命周期与 AppDelegate 适配器
 * [OUTPUT]: 对外提供 SpeakAudioApp 可执行入口
 * [POS]: App 模块的最外层启动点，只负责把控制权交给 AppDelegate
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import SwiftUI

@main
struct SpeakAudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
