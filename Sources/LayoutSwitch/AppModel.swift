import AppKit
import Carbon
import Combine
import OSLog
import ServiceManagement
import ShortcutCore

enum MonitorStatus: Equatable {
    case running, paused, needsPermission, secureInput, recording, inactiveSession, failed

    var title: String {
        switch self {
        case .running: return "Переключение включено"
        case .paused: return "На паузе"
        case .needsPermission: return "Нужен доступ к мониторингу ввода"
        case .secureInput: return "macOS защищает ввод"
        case .recording: return "Запись сочетания"
        case .inactiveSession: return "Ожидание активного сеанса"
        case .failed: return "Не удалось включить мониторинг"
        }
    }
}

struct LayoutSwitchTimings {
    let inputSource: InputSourceSelectionTimings
    let publishMS: Double
}

@MainActor
final class AppModel: ObservableObject {
    private static let monitoringLog = Logger(subsystem: "local.masos.LayoutSwitch", category: "Monitoring")
    @Published private(set) var settings: SavedSettings
    @Published private(set) var sources: [InputSource] = []
    @Published private(set) var currentSource: InputSource?
    @Published private(set) var status = MonitorStatus.needsPermission
    @Published private(set) var hasPermission = false
    @Published private(set) var secureInputActive = false
    @Published private(set) var secureInputOwner: String?
    @Published private(set) var hasExpansionPermission = false
    @Published private(set) var expansionsRunning = false
    @Published private(set) var isRecording = false
    @Published private(set) var recordingHint = ""
    @Published private(set) var recordingShortcut: Shortcut?
    @Published private(set) var shortcutError: String?
    @Published private(set) var loginStatus = SMAppService.mainApp.status
    @Published var errorMessage: String?
    var onChange: (() -> Void)?

    private let defaults: UserDefaults
    private let secureInputEnabled: () -> Bool
    private let inputSources = InputSourceManager()
    private let monitor = KeyboardMonitor()
    private let recorder = ShortcutRecorder()
    private var healthTimer: Timer?
    private var observations: [(NotificationCenter, NSObjectProtocol)] = []
    private var sessionAvailable = true
    private var lastLoggedStatus: MonitorStatus?

    var selectedIDs: [String] {
        InputSourceCycle.candidates(available: sources.map(\.id), selected: settings.selectedSourceIDs)
    }
    var canSwitch: Bool { selectedIDs.count >= 2 }
    var usesAllSources: Bool { settings.selectedSourceIDs == nil }
    var secureInputTitle: String {
        secureInputOwner.map { "Защищённый ввод · возможный источник — \($0)" } ?? "Защищённый ввод"
    }
    var unavailableSourceCount: Int {
        (settings.selectedSourceIDs ?? []).filter { id in !sources.contains { $0.id == id } }.count
    }
    var loginEnabled: Bool { loginStatus == .enabled || loginStatus == .requiresApproval }
    var shortcutSummary: String { settings.shortcuts.map(\.displayName).joined(separator: " / ") }

    init(defaults: UserDefaults = .standard, secureInputEnabled: @escaping () -> Bool = IsSecureEventInputEnabled) {
        self.defaults = defaults
        self.secureInputEnabled = secureInputEnabled
        let settings = defaults.data(forKey: "settings")
            .flatMap { try? JSONDecoder().decode(SavedSettings.self, from: $0) } ?? SavedSettings()
        self.settings = settings

        monitor.onTrigger = { [weak self] in self?.switchLayout() }
        monitor.onInterruption = { [weak self] in self?.reconcileMonitoring() }
        recorder.onHint = { [weak self] in self?.recordingHint = $0 }
        recorder.onComplete = { [weak self] shortcut in
            guard let self else { return }
            let previous = self.recordingShortcut
            self.isRecording = false
            self.recordingShortcut = nil
            if let shortcut {
                if let error = self.settings.setShortcut(shortcut, replacing: previous) {
                    switch error {
                    case .duplicate: self.shortcutError = "Такое сочетание уже добавлено."
                    case .invalid: self.shortcutError = "Это сочетание не поддерживается."
                    case .missing: self.shortcutError = "Редактируемое сочетание уже удалено."
                    }
                } else {
                    self.shortcutError = nil
                    self.persist()
                }
            }
            self.reconcileMonitoring()
        }
    }

    func start() {
        refreshSources()
        reconcileMonitoring()
        observe(DistributedNotificationCenter.default(),
                NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)) {
            [weak self] in self?.refreshCurrentSource()
        }
        observe(DistributedNotificationCenter.default(),
                NSNotification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String)) {
            [weak self] in self?.refreshSources()
        }
        observe(NotificationCenter.default, NSApplication.didBecomeActiveNotification) { [weak self] in
            self?.refreshSources()
            self?.reconcileMonitoring()
        }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.didActivateApplicationNotification) { [weak self] in
            guard let self else { return }
            let wasRunning = self.monitor.isRunning
            self.reconcileMonitoring()
            // A newly started tap already prepared the frontmost application.
            if wasRunning { self.monitor.frontmostApplicationChanged() }
        }
        observe(workspace, NSWorkspace.didTerminateApplicationNotification) { [weak self] in
            self?.reconcileMonitoring()
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            observe(workspace, name) { [weak self] in
                self?.sessionAvailable = false
                self?.recorder.cancel()
                self?.reconcileMonitoring()
            }
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            observe(workspace, name) { [weak self] in
                self?.sessionAvailable = true
                self?.monitor.stop()
                self?.refreshSources()
                self?.reconcileMonitoring()
            }
        }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.reconcileMonitoring() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        healthTimer = timer
    }

    func stop() {
        healthTimer?.invalidate()
        healthTimer = nil
        recorder.cancel()
        monitor.stop()
        for (center, token) in observations { center.removeObserver(token) }
        observations.removeAll()
    }

    func setEnabled(_ enabled: Bool) {
        settings.enabled = enabled
        persist()
        reconcileMonitoring()
    }

    func restoreDefaultShortcut() {
        guard !isRecording else { return }
        settings.restoreDefaultShortcut()
        shortcutError = nil
        persist()
        monitor.stop()
        reconcileMonitoring()
    }

    func removeShortcut(_ shortcut: Shortcut) {
        guard !isRecording, settings.removeShortcut(shortcut) else { return }
        shortcutError = nil
        persist()
        monitor.stop()
        reconcileMonitoring()
    }

    func saveTextExpansion(_ expansion: TextExpansion) -> SavedSettings.TextExpansionError? {
        if let error = settings.setTextExpansion(expansion) { return error }
        persist()
        monitor.stop()
        reconcileMonitoring()
        return nil
    }

    func removeTextExpansion(id: UUID) {
        settings.removeTextExpansion(id: id)
        persist()
        monitor.stop()
        reconcileMonitoring()
    }

    func setIncluded(_ id: String, included: Bool) {
        var selection = Set(settings.selectedSourceIDs ?? sources.map(\.id))
        if included { selection.insert(id) } else { selection.remove(id) }
        let unavailable = (settings.selectedSourceIDs ?? []).filter { !sources.map(\.id).contains($0) }
        settings.selectedSourceIDs = (sources.map(\.id) + unavailable).filter { selection.contains($0) }
        persist()
        monitor.stop()
        reconcileMonitoring()
    }

    func useAllSources() {
        settings.selectedSourceIDs = nil
        persist()
        monitor.stop()
        reconcileMonitoring()
    }

    func refreshSources() {
        inputSources.refresh()
        publishInputSources()
    }

    private func refreshCurrentSource() {
        inputSources.refreshCurrent()
        if let id = inputSources.currentID, !inputSources.sources.contains(where: { $0.id == id }) {
            inputSources.refresh()
        }
        publishInputSources()
    }

    private func publishInputSources() {
        if currentSource?.id != inputSources.currentID { monitor.resetTextContext() }
        monitor.usesKeyboardLayout = inputSources.current?.isInputMethod == false
        guard sources != inputSources.sources || currentSource != inputSources.current else { return }
        if sources != inputSources.sources { sources = inputSources.sources }
        if currentSource != inputSources.current { currentSource = inputSources.current }
        onChange?()
    }

    @discardableResult
    func switchLayout(to sourceID: String? = nil) -> LayoutSwitchTimings? {
        guard !isRecording else { return nil }
        // KeyboardMonitor checks Secure Input before dispatching a shortcut.
        // Manual menu selection uses only the macOS input-source API.
        let error: String?
        if let sourceID {
            error = inputSources.selectSource(id: sourceID)
        } else {
            error = inputSources.selectNext(selectedIDs: settings.selectedSourceIDs)
        }
        let publishStartedAt = DispatchTime.now().uptimeNanoseconds
        if errorMessage != error { errorMessage = error }
        publishInputSources()
        return LayoutSwitchTimings(inputSource: inputSources.lastSelectionTimings,
                                   publishMS: Double(DispatchTime.now().uptimeNanoseconds - publishStartedAt) / 1_000_000)
    }

    func startRecording(replacing shortcut: Shortcut? = nil) {
        guard !isRecording, let window = NSApp.keyWindow else { return }
        if let shortcut, !settings.shortcuts.contains(shortcut) { return }
        recordingShortcut = shortcut
        shortcutError = nil
        recordingHint = ""
        isRecording = true
        reconcileMonitoring()
        recorder.start(in: window)
    }

    func cancelRecording() { recorder.cancel() }

    func requestPermission() {
        _ = CGRequestListenEventAccess()
        reconcileMonitoring()
    }

    func requestExpansionPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        reconcileMonitoring()
    }

    func openAccessibilitySettings() {
        openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func retryMonitoring() {
        monitor.stop()
        reconcileMonitoring()
    }

    func openPrivacySettings() {
        openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    func openKeyboardSettings() {
        openSettings("x-apple.systempreferences:com.apple.Keyboard-Settings.extension")
    }

    func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            errorMessage = nil
        } catch {
            errorMessage = "Не удалось изменить автозапуск: \(error.localizedDescription)"
        }
        loginStatus = SMAppService.mainApp.status
        onChange?()
    }

    func reconcileMonitoring() {
        let permission = CGPreflightListenEventAccess()
        if hasPermission != permission { hasPermission = permission }
        let secure = secureInputEnabled()
        let owner = secure && sessionAvailable ? SecureInputOwner.currentName() : nil
        let secureInfoChanged = secureInputActive != secure || secureInputOwner != owner
        if secureInputActive != secure {
            secureInputActive = secure
            Self.monitoringLog.notice("Secure Input enabled: \(secure, privacy: .public)")
        }
        if secureInputOwner != owner { secureInputOwner = owner }
        let expansionPermission = !settings.textExpansions.isEmpty && AXIsProcessTrusted()
        if hasExpansionPermission != expansionPermission {
            hasExpansionPermission = expansionPermission
            monitor.stop()
        }
        let login = SMAppService.mainApp.status
        if loginStatus != login { loginStatus = login }
        let next: MonitorStatus
        if !sessionAvailable { next = .inactiveSession }
        else if isRecording { next = .recording }
        else if !settings.enabled { next = .paused }
        else if !permission { next = .needsPermission }
        else if secure { next = .secureInput }
        else if monitor.isRunning || monitor.start(shortcuts: settings.shortcuts,
                expansions: expansionPermission ? settings.textExpansions : []) { next = .running }
        else { next = .failed }
        if next != .running { monitor.stop() }
        if expansionsRunning != monitor.expansionsRunning { expansionsRunning = monitor.expansionsRunning }
        let statusChanged = status != next
        if statusChanged { status = next }
        if statusChanged || secureInfoChanged { onChange?() }
        if lastLoggedStatus != next {
            lastLoggedStatus = next
            Self.monitoringLog.notice("Monitoring status: \(String(describing: next), privacy: .public)")
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: "settings") }
        errorMessage = nil
        onChange?()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name,
                         action: @escaping @MainActor () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        }
        observations.append((center, token))
    }

    private func openSettings(_ url: String) {
        if let url = URL(string: url) { NSWorkspace.shared.open(url) }
    }
}
