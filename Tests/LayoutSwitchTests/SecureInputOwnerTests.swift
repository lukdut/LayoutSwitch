import Foundation
import Testing
@testable import LayoutSwitch

struct SecureInputOwnerTests {
    private func session(_ uid: uid_t, active: Bool, pid: NSNumber?) -> [String: Any] {
        var result: [String: Any] = ["kCGSSessionUserIDKey": uid, "kCGSSessionOnConsoleKey": active]
        result["kCGSSessionSecureInputPID"] = pid
        return result
    }

    @Test func findsOnlyTheActiveSessionOfTheCurrentUser() {
        let sessions = [session(501, active: false, pid: 10),
                        session(502, active: true, pid: 20),
                        session(501, active: true, pid: 30)]
        #expect(SecureInputOwner.ownerPID(in: sessions, userID: 501) == 30)
        #expect(SecureInputOwner.ownerPID(in: sessions, userID: 503) == nil)
    }

    @Test func ambiguousOrInvalidOwnersAreUnknown() {
        let active = session(501, active: true, pid: 30)
        #expect(SecureInputOwner.ownerPID(in: [active, active], userID: 501) == nil)
        let invalid: [NSNumber?] = [nil, 0, -1, NSNumber(value: true), NSNumber(value: UInt32.max)]
        for pid in invalid {
            #expect(SecureInputOwner.ownerPID(in: [session(501, active: true, pid: pid)], userID: 501) == nil)
        }
    }
}
