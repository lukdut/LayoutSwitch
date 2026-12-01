import AppKit
import Testing
@testable import LayoutSwitch

@MainActor
struct MonitoringRecoveryTests {
    @Test func workspaceChangesRecheckSecureInputBeforeTheNextTimerTick() throws {
        var secure = false
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        // Keep monitoring paused so the test never installs an event tap.
        defaults.setVolatileDomain(["settings": try JSONEncoder().encode(SavedSettings(enabled: false))],
                                   forName: UserDefaults.argumentDomain)
        let model = AppModel(defaults: defaults, secureInputEnabled: { secure })
        model.start()
        defer { model.stop() }

        let workspace = NSWorkspace.shared.notificationCenter
        secure = true
        workspace.post(name: NSWorkspace.didActivateApplicationNotification, object: nil)
        #expect(model.secureInputActive)
        // An app can quit while another process still holds Secure Input.
        workspace.post(name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        #expect(model.secureInputActive)

        secure = false
        workspace.post(name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        #expect(!model.secureInputActive)
        #expect(model.secureInputOwner == nil)
        #expect(model.status == .paused)
    }
}
