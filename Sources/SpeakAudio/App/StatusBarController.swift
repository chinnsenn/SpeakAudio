/**
 * [INPUT]: 依赖 AppKit 菜单栏 API，依赖 AppModel 与 AppSettings 提供状态和动作
 * [OUTPUT]: 对外提供 StatusBarController，构建菜单栏图标和菜单树
 * [POS]: App 模块的用户入口，暴露语言切换、LLM 菜单、设置与退出
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import AppKit

@MainActor
final class StatusBarController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let model: AppModel
    private let diagnostics: PermissionDiagnostics
    private let openSettings: () -> Void
    private let onShowOnboarding: () -> Void
    
    private let menu = NSMenu()
    private let languageMenu = NSMenu()
    private let llmMenu = NSMenu()
    private let languageRootItem = NSMenuItem(title: "语言", action: nil, keyEquivalent: "")
    private let llmRootItem = NSMenuItem(title: "LLM Refinement", action: nil, keyEquivalent: "")
    private let llmToggleItem = NSMenuItem(title: "启用 LLM Refinement", action: nil, keyEquivalent: "")
    private let llmStatusItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let permissionWarningItem = NSMenuItem(title: "⚠️ 系统权限缺失", action: #selector(handleShowOnboarding), keyEquivalent: "")
    
    private var languageItems: [AppLanguage: NSMenuItem] = [:]
    private var settingsObserver: NSObjectProtocol?
    @ObservationIgnored private var diagnosticsObservation: Any?

    init(model: AppModel, diagnostics: PermissionDiagnostics, openSettings: @escaping () -> Void, onShowOnboarding: @escaping () -> Void) {
        self.model = model
        self.diagnostics = diagnostics
        self.openSettings = openSettings
        self.onShowOnboarding = onShowOnboarding
        super.init()
        configure()
    }

    deinit {
        if let settingsObserver {
            NotificationCenter.default.removeObserver(settingsObserver)
        }
    }

    private func configure() {
        statusItem.button?.image = NSImage(systemSymbolName: "waveform.badge.mic", accessibilityDescription: "SpeakAudio")
        statusItem.button?.imagePosition = .imageOnly
        permissionWarningItem.target = self
        
        buildMenu()
        refreshMenuState()

        settingsObserver = NotificationCenter.default.addObserver(
            forName: AppSettings.didChangeNotification,
            object: model.settings,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshMenuState()
            }
        }
        
        diagnosticsObservation = withObservationTracking({
            _ = diagnostics.isFullyGranted
        }, onChange: {
            Task { @MainActor [weak self] in
                self?.refreshMenuState()
                self?.reobserveDiagnostics()
            }
        })
    }
    
    private func reobserveDiagnostics() {
        diagnosticsObservation = withObservationTracking({
            _ = diagnostics.isFullyGranted
        }, onChange: {
            Task { @MainActor [weak self] in
                self?.refreshMenuState()
                self?.reobserveDiagnostics()
            }
        })
    }

    private func buildMenu() {
        if !diagnostics.isFullyGranted {
            menu.addItem(permissionWarningItem)
            menu.addItem(.separator())
        }
        
        languageRootItem.submenu = languageMenu
        llmRootItem.submenu = llmMenu
        menu.addItem(languageRootItem)
        menu.addItem(llmRootItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(handleOpenSettings), keyEquivalent: ",").configured(target: self))
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(handleQuit), keyEquivalent: "q").configured(target: self))
        statusItem.menu = menu

        for language in AppLanguage.allCases {
            let item = NSMenuItem(
                title: language.title,
                action: #selector(handleSelectLanguage(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = language
            languageItems[language] = item
            languageMenu.addItem(item)
        }

        llmToggleItem.action = #selector(handleToggleLLM)
        llmToggleItem.target = self
        llmMenu.addItem(llmToggleItem)

        llmStatusItem.isEnabled = false
        llmMenu.addItem(llmStatusItem)
        llmMenu.addItem(NSMenuItem(title: "Settings…", action: #selector(handleOpenSettings), keyEquivalent: "").configured(target: self))
    }

    private func refreshMenuState() {
        // 更新图标状态：如果缺少权限且没有红灯提示，加一点颜色区分
        let tintColor: NSColor? = diagnostics.isFullyGranted ? nil : .systemOrange
        let image = NSImage(systemSymbolName: "waveform.badge.mic", accessibilityDescription: "SpeakAudio")
        if let tintColor {
            image?.isTemplate = false
            image?.lockFocus()
            tintColor.set()
            let rect = NSRect(origin: .zero, size: image!.size)
            rect.fill(using: .sourceAtop)
            image?.unlockFocus()
        } else {
            image?.isTemplate = true
        }
        statusItem.button?.image = image

        // 动态插入或移除警告项
        if diagnostics.isFullyGranted {
            if menu.items.contains(permissionWarningItem) {
                menu.removeItem(permissionWarningItem)
                if menu.items.first?.isSeparatorItem == true {
                    menu.removeItem(at: 0)
                }
            }
        } else {
            if !menu.items.contains(permissionWarningItem) {
                menu.insertItem(permissionWarningItem, at: 0)
                menu.insertItem(.separator(), at: 1)
            }
        }

        for (language, item) in languageItems {
            item.state = model.settings.selectedLanguage == language ? .on : .off
        }

        llmToggleItem.state = model.settings.llmEnabled ? .on : .off
        llmStatusItem.title = "状态: \(model.settings.llmConfiguration != nil ? "已配置" : "未配置")"
    }

    @objc
    private func handleShowOnboarding() {
        onShowOnboarding()
    }

    @objc
    private func handleSelectLanguage(_ sender: NSMenuItem) {
        guard let language = sender.representedObject as? AppLanguage else { return }
        model.select(language: language)
        refreshMenuState()
    }

    @objc
    private func handleToggleLLM() {
        model.toggleLLM()
        refreshMenuState()
    }

    @objc
    private func handleOpenSettings() {
        openSettings()
        refreshMenuState()
    }

    @objc
    private func handleQuit() {
        NSApp.terminate(nil)
    }
}

private extension NSMenuItem {
    func configured(target: AnyObject) -> NSMenuItem {
        self.target = target
        return self
    }
}
