import AppKit
import Darwin
import IOKit

enum SecureInputOwner {
    static func currentName() -> String? {
        let root = IORegistryGetRootEntry(kIOMainPortDefault)
        guard root != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(root) }

        // macOS may omit the owner. Its PID is meaningful only in our active session.
        let value = IORegistryEntryCreateCFProperty(root, "IOConsoleUsers" as CFString,
                                                    kCFAllocatorDefault, 0)
        guard let sessions = value?.takeRetainedValue() as? [[String: Any]],
              let pid = ownerPID(in: sessions, userID: geteuid()) else { return nil }
        if let app = NSRunningApplication(processIdentifier: pid) {
            guard !app.isTerminated else { return nil }
            if let name = app.localizedName, !name.isEmpty { return name }
        }

        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let length = path.withUnsafeMutableBytes {
            proc_pidpath(pid, $0.baseAddress, UInt32($0.count))
        }
        guard length > 0 else { return nil }
        return URL(fileURLWithPath: String(cString: path)).lastPathComponent
    }

    static func ownerPID(in sessions: [[String: Any]], userID: uid_t) -> pid_t? {
        let active = sessions.filter {
            $0[kCGSessionOnConsoleKey as String] as? Bool == true &&
            $0[kCGSessionUserIDKey as String] as? uid_t == userID
        }
        guard active.count == 1,
              let number = active[0]["kCGSSessionSecureInputPID"] as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID(),
              let pid = number as? pid_t, pid > 0 else { return nil }
        return pid
    }
}
