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
    private let openSettings: () -> Void
    private let menu = NSMenu()
    private let languageMenu = NSMenu()
    private let llmMenu = NSMenu()
    private let languageRootItem = NSMenuItem(title: "语言", action: nil, keyEquivalent: "")
    private let llmRootItem = NSMenuItem(title: "LLM Refinement", action: nil, keyEquivalent: "")
    private let llmToggleItem = NSMenuItem(title: "启用 LLM Refinement", action: nil, keyEquivalent: "")
    private let llmStatusItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var languageItems: [AppLanguage: NSMenuItem] = [:]
    private var settingsObserver: NSObjectProtocol?

    init(model: AppModel, openSettings: @escaping () -> Void) {
        self.model = model
        self.openSettings = openSettings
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
    }

    private func buildMenu() {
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
        for (language, item) in languageItems {
            item.state = model.settings.selectedLanguage == language ? .on : .off
        }

        llmToggleItem.state = model.settings.llmEnabled ? .on : .off
        llmStatusItem.title = "状态: \(model.settings.llmConfiguration != nil ? "已配置" : "未配置")"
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
