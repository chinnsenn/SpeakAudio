/**
 * [INPUT]: 依赖 AppKit 生命周期，依赖 AppModel/StatusBar/Settings 进行装配
 * [OUTPUT]: 对外提供 AppDelegate，完成应用启动、权限预热、菜单栏初始化与权限完成后的重启
 * [POS]: App 模块的组装根节点，是全局对象依赖图的唯一创建者
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import ApplicationServices
import AppKit
import CoreGraphics
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusBarController: StatusBarController?
    private var onboardingWindowController: OnboardingWindowController?
    private var settingsWindowController: SettingsWindowController?
    private let permissionDiagnostics = PermissionDiagnostics()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let settings = AppSettings()
        let model = AppModel(settings: settings, diagnostics: permissionDiagnostics)
        self.model = model
        
        onboardingWindowController = OnboardingWindowController(
            diagnostics: permissionDiagnostics,
            onCompletion: { [weak self] in
                guard let self else { return }
                guard self.permissionDiagnostics.isFullyGranted else { return }
                self.relaunchApplication()
            }
        )

        settingsWindowController = SettingsWindowController(
            contentView: SettingsView(
                settings: settings,
                diagnostics: permissionDiagnostics,
                onTest: { [weak model] in
                    if let model = model {
                        do {
                            return try await model.testCorrectionEngineConfiguration()
                        } catch {
                            return "链路异常：\(error.localizedDescription)"
                        }
                    }
                    return "系统内部异常：环境未挂载"
                },
                onRequestPermissions: { [weak self] in
                    self?.settingsWindowController?.close()
                    self?.onboardingWindowController?.present()
                },
                onSave: {
                    // 实时同步已由 AppSettings.didSet 完成，此处无需额外动作
                    // 修复了输入 LLM 配置时窗口意外关闭的 Bug
                }
            )
        )

        statusBarController = StatusBarController(model: model, diagnostics: permissionDiagnostics) { [weak self] in
            self?.settingsWindowController?.present()
        } onShowOnboarding: { [weak self] in
            self?.onboardingWindowController?.present()
        }

        model.start()
        
        if !permissionDiagnostics.isFullyGranted {
            onboardingWindowController?.present()
        }
    }

    private func relaunchApplication() {
        let launcher = Process()

        if Bundle.main.bundleURL.pathExtension == "app" {
            launcher.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            launcher.arguments = ["-n", Bundle.main.bundleURL.path]
        } else if let executableURL = Bundle.main.executableURL {
            launcher.executableURL = executableURL
            launcher.arguments = Array(CommandLine.arguments.dropFirst())
        } else {
            return
        }

        do {
            try launcher.run()
            NSApp.terminate(nil)
        } catch {
            NSLog("Relaunch failed: %@", error.localizedDescription)
        }
    }
}
