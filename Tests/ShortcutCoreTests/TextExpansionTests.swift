import Testing
import ShortcutCore

struct TextExpansionTests {
    private let login = TextExpansion(trigger: "lgn", replacement: "my-super-long-login-name-for-a-some-site")

    private func type(_ text: String, into recognizer: inout TextExpansionRecognizer) -> [TextExpansion] {
        text.compactMap { recognizer.type($0) }
    }

    @Test func matchesOnFinalCharacterAtStartOfWord() {
        var recognizer = TextExpansionRecognizer(expansions: [login])
        #expect(type("lg", into: &recognizer).isEmpty)
        #expect(recognizer.type("n") == login)
        #expect(type("lgn", into: &recognizer).isEmpty)
        #expect(type(",lgn lgn\nlgn", into: &recognizer) == [login, login, login])
    }

    @Test func respectsCaseAndUnicodeWordBoundaries() {
        let cyrillic = TextExpansion(trigger: "Адрес_1", replacement: "Невский проспект")
        var recognizer = TextExpansionRecognizer(expansions: [login, cyrillic])
        #expect(type("LGN алфlgn _lgn 1lgn адрес_1", into: &recognizer).isEmpty)
        #expect(type("(Адрес_1)", into: &recognizer) == [cyrillic])
    }

    @Test func backspaceRestoresAPrefixAfterAMistakeOrSeparator() {
        var recognizer = TextExpansionRecognizer(expansions: [login])
        #expect(type("lxy", into: &recognizer).isEmpty)
        recognizer.backspace()
        recognizer.backspace()
        #expect(recognizer.type("g") == nil)
        recognizer.backspace()
        #expect(type("g  ", into: &recognizer).isEmpty)
        recognizer.backspace()
        recognizer.backspace()
        #expect(recognizer.type("n") == login)
    }

    @Test func unknownPositionRequiresANewBoundary() {
        var recognizer = TextExpansionRecognizer(expansions: [login])
        #expect(type("lg", into: &recognizer).isEmpty)
        recognizer.reset()
        #expect(type("nlgn", into: &recognizer).isEmpty)
        #expect(recognizer.type(" ") == nil)
        recognizer.backspace()
        #expect(type("lgn", into: &recognizer).isEmpty)
        #expect(type(" lgn", into: &recognizer) == [login])
        recognizer.reset(atWordStart: true)
        #expect(type("lgn", into: &recognizer) == [login])
        recognizer.reset(atWordStart: true)
        recognizer.backspace()
        #expect(type("lgn", into: &recognizer).isEmpty)
    }

    @Test func replacementEndingWithASeparatorAllowsAnotherAbbreviation() {
        let rule = TextExpansion(trigger: "ss", replacement: "ss ")
        var recognizer = TextExpansionRecognizer(expansions: [rule])
        #expect(type("ssss", into: &recognizer) == [rule, rule])
    }

    @Test func validityAndConflictingPrefixes() {
        #expect(login.isValid)
        #expect(!TextExpansion.isValidTrigger(""))
        #expect(!TextExpansion.isValidTrigger("l gn"))
        #expect(!TextExpansion.isValidTrigger("lg!"))
        #expect(!TextExpansion(trigger: "lgn", replacement: "").isValid)
        for trigger in ["l", "lgn", "lgn2"] {
            #expect(login.conflicts(with: TextExpansion(trigger: trigger, replacement: "other")))
        }
        for trigger in ["LGN", "lg2", "xlgny"] {
            #expect(!login.conflicts(with: TextExpansion(trigger: trigger, replacement: "other")))
        }
    }
}
