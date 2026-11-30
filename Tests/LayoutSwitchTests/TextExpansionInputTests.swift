import AppKit
import ShortcutCore
import Testing
@testable import LayoutSwitch

@MainActor
struct TextExpansionInputTests {
    private let login = TextExpansion(trigger: "lgn", replacement: "my-super-long-login-name-for-a-some-site")

    @Test func consumesOnlyTheLastKeyAndItsRepeatAndRelease() {
        let input = InputFixture(rule: login)
        #expect(input.press(37, "l") == [false, false])
        #expect(input.press(5, "g") == [false, false])
        #expect(input.key(45, "n"))
        #expect(input.key(45, "n", repeating: true))
        #expect(input.key(45, "n", type: .keyUp))
        #expect(input.press(45, "n") == [false, false])
        #expect(input.attempts == [login])
    }

    @Test func failedReplacementPassesTheFinalKeyThrough() {
        let input = InputFixture(rule: login, accepts: false)
        input.pressLoginPrefix()
        #expect(input.press(45, "n") == [false, false])
        #expect(input.attempts == [login])
    }

    @Test func replacesOnlyTheTriggerInAnAppKitEditor() throws {
        _ = NSApplication.shared
        let editor = NSTextView(frame: NSRect(x: 0, y: 0, width: 320, height: 96))
        editor.string = "Логин: ."
        editor.setSelectedRange(NSRange(location: 7, length: 0))
        let subject = TextExpansionInput(expansions: [login], shortcuts: [.default])
        for (code, character) in [(37, "l"), (5, "g"), (45, "n")] {
            let key = try #require(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true))
            key.flags = []
            key.keyboardSetUnicodeString(stringLength: 1, unicodeString: Array(character.utf16))
            let consumed = subject.handle(type: .keyDown, event: key, pid: 42) { expansion in
                guard let prefix = ExpansionTextTarget.prefixRange(for: expansion.trigger,
                        selection: editor.selectedRange(), read: { (editor.string as NSString).substring(with: $0) }),
                      let events = ExpansionKeystrokes.make(for: expansion.replacement, copying: key) else { return false }
                editor.setSelectedRange(prefix)
                for event in events where event.type == .keyDown {
                    editor.interpretKeyEvents([NSEvent(cgEvent: event)!])
                }
                return true
            }
            #expect(consumed == (character == "n"))
            if !consumed { editor.interpretKeyEvents([try #require(NSEvent(cgEvent: key))]) }
        }
        #expect(editor.string == "Логин: my-super-long-login-name-for-a-some-site.")
    }

    @Test func expandsImmediatelyAfterClearingTheField() {
        let input = InputFixture(rule: login)
        input.pressLoginPrefix()
        #expect(input.press(0, "a", flags: .maskCommand) == [false, false])
        #expect(input.press(51, "\u{7f}") == [false, false])
        input.pressLoginPrefix()
        #expect(input.press(45, "n") == [true, true])
        #expect(input.attempts == [login])
    }

    @Test func backspacePreservesTheKnownPrefixWhenCorrectingATypo() {
        let input = InputFixture(rule: login)
        input.pressLoginPrefix()
        #expect(input.press(7, "x") == [false, false])
        #expect(input.press(51, "\u{7f}") == [false, false])
        #expect(input.press(45, "n") == [true, true])
        #expect(input.attempts == [login])
    }

    @Test func matchesTheGeneratedCharacterIncludingCase() {
        let input = InputFixture(rule: login)
        #expect(input.press(37, "L", flags: .maskShift) == [false, false])
        #expect(input.press(5, "g") == [false, false])
        #expect(input.press(45, "n") == [false, false])
        #expect(input.attempts.isEmpty)
    }

    @Test func switchingApplicationsOrClickingDiscardsPartialInput() {
        let input = InputFixture(rule: login)
        input.pressLoginPrefix()
        #expect(input.press(45, "n", pid: 43) == [false, false])

        input.pressLoginPrefix()
        let click = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown,
                            mouseCursorPosition: .zero, mouseButton: .left)!
        #expect(!input.handle(click, pid: 42))
        #expect(input.press(45, "n") == [false, false])
        #expect(input.attempts.isEmpty)
    }

    @Test func commandKeyAndExplicitResetDiscardPartialInput() {
        let input = InputFixture(rule: login)
        input.pressLoginPrefix()
        #expect(input.press(45, "n", flags: .maskCommand) == [false, false])
        #expect(input.press(45, "n") == [false, false])

        _ = input.press(49, " ")
        input.pressLoginPrefix()
        input.subject.reset()
        #expect(input.press(45, "n") == [false, false])
        #expect(input.attempts.isEmpty)
    }

    @Test func shiftKeyLayoutShortcutTakesPriorityOverMatchingExpansion() {
        let rule = TextExpansion(trigger: "lgN", replacement: "login")
        let plain = InputFixture(rule: rule)
        plain.pressLoginPrefix()
        #expect(plain.press(45, "N", flags: .maskShift) == [true, true])
        #expect(plain.attempts == [rule])

        let conflicting = InputFixture(rule: rule, shortcuts: [.init(modifiers: .shift, keyCode: 45)])
        conflicting.pressLoginPrefix()
        #expect(conflicting.press(45, "N", flags: .maskShift) == [false, false])
        #expect(conflicting.attempts.isEmpty)
    }

    @Test func replacementEventsKeepSurrogatePairsAndClearModifiers() throws {
        let original = try #require(CGEvent(keyboardEventSource: nil, virtualKey: 45, keyDown: true))
        original.flags = [.maskShift, .maskAlphaShift]
        let text = String(repeating: "я", count: 19) + "🚀" + String(repeating: "z", count: 24)
        let events = try #require(ExpansionKeystrokes.make(for: text, copying: original))
        #expect(events.count > 2)
        #expect(events.count.isMultiple(of: 2))
        var insertedText = ""
        for (index, event) in events.enumerated() {
            let isDown = index.isMultiple(of: 2)
            #expect(event.type == (isDown ? .keyDown : .keyUp))
            #expect(event.flags.isEmpty)
            if isDown {
                var units = [UniChar](repeating: 0, count: text.utf16.count)
                var length = 0
                event.keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &length,
                                               unicodeString: &units)
                insertedText += String(decoding: units.prefix(length), as: UTF16.self)
            }
        }
        #expect(insertedText == text)
        #expect(original.flags.contains(.maskShift))
    }
}

@MainActor
private final class InputFixture {
    let subject: TextExpansionInput
    private let accepts: Bool
    private(set) var attempts: [TextExpansion] = []

    init(rule: TextExpansion, shortcuts: [Shortcut] = [.default], accepts: Bool = true) {
        subject = TextExpansionInput(expansions: [rule], shortcuts: shortcuts)
        self.accepts = accepts
    }

    func pressLoginPrefix() {
        _ = press(37, "l")
        _ = press(5, "g")
    }

    func press(_ code: CGKeyCode, _ text: String, flags: CGEventFlags = [], pid: pid_t = 42) -> [Bool] {
        [key(code, text, flags: flags, pid: pid), key(code, text, type: .keyUp, flags: flags, pid: pid)]
    }

    func key(_ code: CGKeyCode, _ text: String, type: CGEventType = .keyDown,
             flags: CGEventFlags = [], repeating: Bool = false, pid: pid_t = 42) -> Bool {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: type == .keyDown)!
        event.flags = flags
        event.setIntegerValueField(.keyboardEventAutorepeat, value: repeating ? 1 : 0)
        let units = Array(text.utf16)
        event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        return handle(event, pid: pid)
    }

    func handle(_ event: CGEvent, pid: pid_t) -> Bool {
        subject.handle(type: event.type, event: event, pid: pid) { rule in
            attempts.append(rule)
            return accepts
        }
    }
}
