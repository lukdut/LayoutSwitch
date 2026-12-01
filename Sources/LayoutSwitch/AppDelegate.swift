import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let model = AppModel()
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var statusSymbol: String?
    private weak var monitoringMenuItem: NSMenuItem?
    private weak var secureInputMenuItem: NSMenuItem?
    private weak var systemShortcutMenuItem: NSMenuItem?
    private var shortcutMenuItems: [NSMenuItem] = []
    private var sourceMenuItems: [String: NSMenuItem] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A second copy would receive the same gesture and switch twice.
        if let identifier = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            .contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
                .first { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }?
                .activate(options: [.activateAllWindows])
            NSApp.terminate(nil)
            return
        }
        NSApp.setActivationPolicy(.accessory)
        configureApplicationMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageLeading
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu
        model.onChange = { [weak self] in self?.updateStatusItem() }
        model.start()
        updateStatusItem()
        if !model.hasPermission || CommandLine.arguments.contains("--show-settings") ||
            !UserDefaults.standard.bool(forKey: "hasOpenedSettings") {
            showSettings()
        }
    }

    func applicationWillTerminate(_ notification: Notification) { model.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        sourceMenuItems.removeAll()
        menu.removeAllItems()
        model.reconcileMonitoring()
        model.refreshSources()
        for source in model.sources {
            let item = addItem(source.name, action: #selector(selectLayout(_:)), to: menu)
            sourceMenuItems[source.id] = item
            item.representedObject = source.id
            item.state = source.id == model.currentSource?.id ? .on : .off
            item.isEnabled = !model.isRecording
        }
        addItem("Добавить раскладку в macOS…", action: #selector(openKeyboardSettings), to: menu)
        menu.addItem(.separator())
        let next = addItem("Следующая раскладка", action: #selector(switchLayout), to: menu)
        next.isEnabled = model.canSwitch && !model.isRecording
        if !model.canSwitch && model.sources.count >= 2 {
            addItem("Для переключения по кругу отметьте две раскладки в настройках", to: menu)
        }
        menu.addItem(.separator())
        monitoringMenuItem = addItem(model.status.title, to: menu)
        secureInputMenuItem = addItem(model.secureInputTitle, to: menu)
        systemShortcutMenuItem = addItem("Смена раскладки в macOS — по умолчанию Ctrl + Пробел", to: menu)
        shortcutMenuItems = model.settings.shortcuts.map { addItem("Сочетание: \($0.displayName)", to: menu) }
        updateMonitoringMenuItems()
        if let error = model.errorMessage { addItem(error, to: menu) }
        addItem(model.settings.enabled ? "Приостановить" : "Возобновить", action: #selector(toggleEnabled), to: menu)
        menu.addItem(.separator())
        addItem("Настройки…", action: #selector(showSettings), key: ",", to: menu)
        menu.addItem(.separator())
        addItem("Завершить LayoutSwitch", action: #selector(quit), key: "q", to: menu)
    }

    func windowWillClose(_ notification: Notification) { model.cancelRecording() }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 790),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                  backing: .buffered, defer: false)
            window.title = "LayoutSwitch — Настройки"
            window.contentView = NSHostingView(rootView: SettingsView(model: model))
            window.minSize = NSSize(width: 600, height: 640)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            window.setFrameAutosaveName("LayoutSwitchSettings")
            settingsWindow = window
        }
        model.refreshSources()
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        UserDefaults.standard.set(true, forKey: "hasOpenedSettings")
    }

    @objc private func toggleEnabled() { model.setEnabled(!model.settings.enabled) }
    @objc private func switchLayout() { model.switchLayout() }
    @objc private func selectLayout(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        model.switchLayout(to: id)
    }
    @objc private func openKeyboardSettings() { model.openKeyboardSettings() }
    @objc private func quit() { NSApp.terminate(nil) }

    private func updateMonitoringMenuItems() {
        monitoringMenuItem?.title = model.status.title
        monitoringMenuItem?.isHidden = model.status == .secureInput
        secureInputMenuItem?.title = model.secureInputTitle
        secureInputMenuItem?.isHidden = !model.secureInputActive
        systemShortcutMenuItem?.isHidden = !model.secureInputActive
        for item in shortcutMenuItems { item.isHidden = model.secureInputActive }
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }
        // The menu can remain open through a Secure Input transition or a shortcut switch.
        // Update the existing items so the highlighted command stays in place.
        updateMonitoringMenuItems()
        for (sourceID, item) in sourceMenuItems {
            let state: NSControl.StateValue = sourceID == model.currentSource?.id ? .on : .off
            if item.state != state { item.state = state }
        }
        let symbol: String
        switch model.status {
        case .running: symbol = "keyboard"
        case .paused, .recording: symbol = "pause.circle"
        default: symbol = "keyboard.badge.ellipsis"
        }
        if statusSymbol != symbol {
            statusSymbol = symbol
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "LayoutSwitch")
                ?? NSImage(systemSymbolName: "keyboard", accessibilityDescription: "LayoutSwitch")
            button.image?.isTemplate = true
        }
        let title = " \(model.currentSource?.badge ?? "—")"
        if button.title != title { button.title = title }
        let toolTip = model.secureInputActive ? "LayoutSwitch · \(model.secureInputTitle)"
            : "LayoutSwitch · \(model.status.title) · \(model.shortcutSummary)"
        if button.toolTip != toolTip { button.toolTip = toolTip }
    }

    @discardableResult
    private func addItem(_ title: String, action: Selector? = nil, key: String = "", to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        item.isEnabled = action != nil
        menu.addItem(item)
        return item
    }

    private func configureApplicationMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        addItem("Настройки…", action: #selector(showSettings), key: ",", to: appMenu)
        appMenu.addItem(.separator())
        addItem("Завершить LayoutSwitch", action: #selector(quit), key: "q", to: appMenu)
        appItem.submenu = appMenu
        main.addItem(appItem)
        let editMenu = NSMenu(title: "Правка")
        for (title, selector, key) in [
            ("Вырезать", #selector(NSText.cut(_:)), "x"),
            ("Скопировать", #selector(NSText.copy(_:)), "c"),
            ("Вставить", #selector(NSText.paste(_:)), "v"),
            ("Выбрать всё", #selector(NSText.selectAll(_:)), "a"),
        ] {
            editMenu.addItem(withTitle: title, action: selector, keyEquivalent: key)
        }
        let editItem = NSMenuItem()
        editItem.submenu = editMenu
        main.addItem(editItem)
        NSApp.mainMenu = main
    }
}
