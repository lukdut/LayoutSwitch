import Foundation
import Testing
@testable import LayoutSwitch

struct ExpansionTextTargetTests {
    private func range(for trigger: String, after text: String) -> NSRange? {
        let document = text as NSString
        return ExpansionTextTarget.prefixRange(for: trigger,
                                               selection: NSRange(location: document.length, length: 0)) {
            document.substring(with: $0)
        }
    }

    @Test func selectsOnlyTheVisiblePrefix() {
        #expect(range(for: "lgn", after: "lg") == NSRange(location: 0, length: 2))
        #expect(range(for: "lgn", after: "Example: lg") == NSRange(location: 9, length: 2))
        #expect(range(for: "lgn", after: "lG") == nil)
        #expect(range(for: "lgn", after: "l") == nil)
        #expect(range(for: "lgn", after: "wronglg") == nil)
        #expect(range(for: "lgn", after: "_lg") == nil)
        #expect(range(for: "lgn", after: "𝟵lg") == nil)
    }

    @Test func usesActualUTF16OffsetsAndCanonicalSpelling() {
        #expect(range(for: "lgn", after: "😺lg") == NSRange(location: 2, length: 2))
        #expect(range(for: "вход", after: "👋 вхо") == NSRange(location: 3, length: 3))
        #expect(range(for: "éx", after: "e\u{301}") == NSRange(location: 0, length: 2))
        #expect(range(for: "e\u{301}x", after: "é") == NSRange(location: 0, length: 1))
        #expect(range(for: "lgn", after: "e\u{301}lg") == nil)
        // The requested window starts in a long combining sequence.
        let extendedLetter = "a" + String(repeating: "\u{301}", count: 20)
        #expect(range(for: "lgn", after: extendedLetter + "lg") == nil)
        #expect(range(for: "lgn", after: extendedLetter + " lg") != nil)
    }

    @Test func singleCharacterRulesRequireAnActualBoundary() {
        #expect(range(for: "x", after: "") == NSRange(location: 0, length: 0))
        #expect(range(for: "x", after: "word ") == NSRange(location: 5, length: 0))
        #expect(range(for: "x", after: "word") == nil)
    }

    @Test func ignoresSelectionsAndUnavailableOrTruncatedText() {
        var reads = 0
        #expect(ExpansionTextTarget.prefixRange(for: "lgn", selection: NSRange(location: 0, length: 2)) { _ in
            reads += 1
            return "lg"
        } == nil)
        #expect(reads == 0)
        let cursor = NSRange(location: 24_000, length: 0)
        let unavailable = ExpansionTextTarget.prefixRange(for: "lgn", selection: cursor) { range in
            #expect(range == NSRange(location: 23_990, length: 10))
            return nil
        }
        #expect(unavailable == nil)
        #expect(ExpansionTextTarget.prefixRange(for: "lgn", selection: cursor) { _ in "lg" } == nil)
    }
}
