import AppKit
import Carbon
import ShortcutCore

@MainActor
final class TextExpansionInput {
    private var recognizer: TextExpansionRecognizer
    private let shortcuts: [Shortcut]
    private var targetPID: pid_t?
    private var suppressedKeys: Set<CGKeyCode> = []

    init(expansions: [TextExpansion], shortcuts: [Shortcut]) {
        recognizer = TextExpansionRecognizer(expansions: expansions)
        self.shortcuts = shortcuts
    }

    func reset() {
        // The actual boundary is verified in the focused field before replacement.
        recognizer.reset(atWordStart: true)
        targetPID = nil
        suppressedKeys.removeAll()
    }

    func handle(type: CGEventType, event: CGEvent, pid: pid_t,
                replace: (TextExpansion) -> Bool) -> Bool {
        if targetPID != pid {
            reset()
            targetPID = pid
        }
        guard pid > 0, pid != ProcessInfo.processInfo.processIdentifier else { return false }
        let code = CGKeyCode(clamping: event.getIntegerValueField(.keyboardEventKeycode))
        if type == .keyUp { return suppressedKeys.remove(code) != nil }
        let modifiers = Modifiers(cgFlags: event.flags, functionDown: event.flags.contains(.maskSecondaryFn))
        if type == .flagsChanged {
            if !modifiers.subtracting(.shift).isEmpty { recognizer.reset(atWordStart: true) }
            return false
        }
        guard type == .keyDown else {
            recognizer.reset(atWordStart: true)
            return false
        }
        let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        if isRepeat && suppressedKeys.contains(code) { return true }
        suppressedKeys.remove(code)
        guard modifiers.subtracting(.shift).isEmpty,
              !shortcuts.contains(Shortcut(modifiers: modifiers, keyCode: code)) else {
            recognizer.reset(atWordStart: true)
            return false
        }
        if code == kVK_Delete && modifiers.isEmpty {
            recognizer.backspace(assumeWordStartIfUnknown: true)
            return false
        }
        guard let text = NSEvent(cgEvent: event)?.characters, text.count == 1,
              let character = text.first, !character.isNewline,
              !character.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
            recognizer.reset(atWordStart: true)
            return false
        }
        guard let expansion = recognizer.type(character) else { return false }
        guard !isRepeat, replace(expansion) else {
            recognizer.reset(atWordStart: true)
            return false
        }
        suppressedKeys.insert(code)
        return true
    }
}

enum ExpansionKeystrokes {
    /// Some text clients accept only short Unicode payloads per key event.
    /// Prepare every event before changing the target's selection.
    static func make(for text: String, copying original: CGEvent) -> [CGEvent]? {
        var chunks: [[UniChar]] = []
        var units: [UniChar] = []
        for scalar in text.unicodeScalars {
            if units.count + scalar.utf16.count > 20 {
                chunks.append(units)
                units.removeAll(keepingCapacity: true)
            }
            units.append(contentsOf: scalar.utf16)
        }
        if !units.isEmpty { chunks.append(units) }
        var events: [CGEvent] = []
        for chunk in chunks {
            guard let down = original.copy() else { return nil }
            down.flags = []
            down.setIntegerValueField(.keyboardEventKeycode, value: 0)
            down.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
            guard let up = down.copy() else { return nil }
            up.type = .keyUp
            events.append(contentsOf: [down, up])
        }
        return events.isEmpty ? nil : events
    }
}
