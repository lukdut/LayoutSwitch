import CoreFoundation
import Testing
@testable import LayoutSwitch

@MainActor
struct KeyboardMonitorTests {
    @Test func repeatedInterruptionsReconcileOnceOutsideTheCallback() {
        let monitor = KeyboardMonitor()
        var reconciliations = 0
        monitor.onInterruption = { reconciliations += 1 }

        monitor.interrupt()
        monitor.interrupt()
        #expect(reconciliations == 0)
        drainMainRunLoopBlocks()
        #expect(reconciliations == 1)
    }

    @Test func stoppingCancelsPendingInterruptionRecovery() {
        let monitor = KeyboardMonitor()
        var reconciliations = 0
        monitor.onInterruption = { reconciliations += 1 }

        monitor.interrupt()
        monitor.stop()
        drainMainRunLoopBlocks()
        #expect(reconciliations == 0)
    }

    private func drainMainRunLoopBlocks() {
        let loop = CFRunLoopGetMain()
        CFRunLoopPerformBlock(loop, CFRunLoopMode.defaultMode.rawValue) { CFRunLoopStop(loop) }
        CFRunLoopRunInMode(.defaultMode, 1, false)
    }
}
