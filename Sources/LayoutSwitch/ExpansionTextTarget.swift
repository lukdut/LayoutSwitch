import ApplicationServices
import Foundation
import ShortcutCore

enum ExpansionTextTarget {
    // This runs inside the event tap. A slow or unresponsive editor should
    // receive the original keystroke without holding up the keyboard.
    private static let timeout: Float = 0.02

    static func prepareApplication(_ pid: pid_t) {
        // Chromium starts exposing web content on demand. Electron also
        // supports this explicit request, which can take effect asynchronously.
        let app = AXUIElementCreateApplication(pid)
        guard AXUIElementSetMessagingTimeout(app, timeout) == .success else { return }
        var role: CFTypeRef?
        _ = AXUIElementCopyAttributeValue(app, kAXRoleAttribute as CFString, &role)
        _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    static func selectPrefix(of expansion: TextExpansion, in pid: pid_t) -> Bool {
        guard pid > 0 else { return false }
        let app = AXUIElementCreateApplication(pid)
        var focused: CFTypeRef?
        guard AXUIElementSetMessagingTimeout(app, timeout) == .success,
              AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return false }
        let element = focused as! AXUIElement
        guard AXUIElementSetMessagingTimeout(element, timeout) == .success,
              isEditableText(element), let selection = selection(in: element) else { return false }
        let prefix = prefixRange(for: expansion.trigger, selection: selection) { range in
            var value: CFTypeRef?
            guard let parameter = rangeValue(range),
                  AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString,
                                                             parameter, &value) == .success else { return nil }
            return value as? String
        }
        guard let prefix else { return false }
        if prefix.length == 0 { return true }
        guard let range = rangeValue(prefix) else { return false }
        return AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, range) == .success
    }

    private static func isEditableText(_ element: AXUIElement) -> Bool {
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) == .success,
              let role = role as? String, [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role)
        else { return false }
        var subrole: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole)
        if status == .success {
            guard let subrole = subrole as? String, subrole != kAXSecureTextFieldSubrole else { return false }
        } else if status != .attributeUnsupported && status != .noValue {
            return false
        }
        // Query writability without requesting the contents of the field.
        var writable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &writable) == .success
            && writable.boolValue
    }

    private static func selection(in element: AXUIElement) -> NSRange? {
        // An editor with multiple carets may insert the replacement at all of them.
        var count = 0
        let status = AXUIElementGetAttributeValueCount(element, kAXSelectedTextRangesAttribute as CFString, &count)
        if status == .success {
            guard count <= 1 else { return nil }
        } else if status != .attributeUnsupported && status != .noValue {
            return nil
        }
        var value: CFTypeRef?
        var range = CFRange()
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID(),
              AXValueGetValue(value as! AXValue, .cfRange, &range) else { return nil }
        return NSRange(location: range.location, length: range.length)
    }

    private static func rangeValue(_ range: NSRange) -> AXValue? {
        var range = CFRange(location: range.location, length: range.length)
        return AXValueCreate(.cfRange, &range)
    }

    /// AX uses UTF-16 offsets. Match complete graphemes, then use the length of
    /// the editor's spelling, which can have a different normalization.
    static func prefixRange(for trigger: String, selection: NSRange, read: (NSRange) -> String?) -> NSRange? {
        let caret = selection.location
        guard !trigger.isEmpty, caret >= 0, caret != NSNotFound, selection.length == 0 else { return nil }
        let expected = trigger.dropLast()
        // Allow for canonical decomposition and a bounded look behind the word.
        let requested = min(caret, String(expected).decomposedStringWithCanonicalMapping.utf16.count + 8)
        let window = NSRange(location: caret - requested, length: requested)
        guard let context = requested == 0 ? "" : read(window),
              context.utf16.count == requested else { return nil }
        let suffix = context.suffix(expected.count)
        guard suffix == expected else { return nil }
        let before = context[..<suffix.startIndex]
        if let previous = before.last {
            // The first grapheme of a truncated AX range can lack its base or
            // the high surrogate. Never use it to establish a word boundary.
            guard (window.location == 0 || !before.dropLast().isEmpty),
                  !TextExpansion.isWordCharacter(previous) else { return nil }
        } else if window.location != 0 {
            return nil
        }
        let length = suffix.utf16.count
        return NSRange(location: caret - length, length: length)
    }
}
