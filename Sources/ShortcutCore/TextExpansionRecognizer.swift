/// Tracks a path through configured triggers without retaining typed text.
public struct TextExpansionRecognizer {
    private struct Node {
        let parent: Int?
        var children: [Character: Int] = [:]
        var expansion: TextExpansion?
    }

    private struct Position {
        var node: Int?
        var unmatched = 0

        var isAtWordStart: Bool { node == 0 && unmatched == 0 }
    }

    private var nodes = [Node(parent: nil)]
    private var position = Position(node: 0)
    private var previousWord: (position: Position, separators: Int)?

    public init(expansions: [TextExpansion]) {
        for expansion in expansions where expansion.isValid {
            var node = 0
            for character in expansion.trigger {
                if let child = nodes[node].children[character] {
                    node = child
                } else {
                    let child = nodes.count
                    nodes.append(Node(parent: node))
                    nodes[node].children[character] = child
                    node = child
                }
            }
            if nodes[node].expansion == nil { nodes[node].expansion = expansion }
        }
    }

    /// Discard context after cursor movement, a focus change, or an interruption.
    /// An unknown cursor position requires a fresh word boundary.
    public mutating func reset(atWordStart: Bool = false) {
        position = Position(node: atWordStart ? 0 : nil)
        previousWord = nil
    }

    public mutating func type(_ character: Character) -> TextExpansion? {
        guard TextExpansion.isWordCharacter(character) else {
            if position.isAtWordStart && previousWord != nil {
                previousWord?.separators += 1
            } else {
                previousWord = (position, 1)
            }
            position = Position(node: 0)
            return nil
        }

        guard let node = position.node else { return nil }
        guard position.unmatched == 0, let child = nodes[node].children[character] else {
            position.unmatched += 1
            return nil
        }
        position.node = child
        guard let expansion = nodes[child].expansion else { return nil }
        // Replacement text never feeds another trigger. Its final character
        // determines whether the user can immediately start another word.
        let endsWord = expansion.replacement.last.map(TextExpansion.isWordCharacter) == true
        reset(atWordStart: !endsWord)
        return expansion
    }

    /// Only assume a boundary after deleting past tracked text when the caller
    /// can verify the word boundary in the actual field before replacing it.
    public mutating func backspace(assumeWordStartIfUnknown: Bool = false) {
        if position.unmatched > 0 {
            position.unmatched -= 1
        } else if let node = position.node, let parent = nodes[node].parent {
            position.node = parent
        } else if position.isAtWordStart, let previousWord {
            if previousWord.separators > 1 {
                self.previousWord?.separators -= 1
            } else {
                position = previousWord.position
                self.previousWord = nil
            }
        } else {
            reset()
        }
        if position.node == nil && assumeWordStartIfUnknown {
            position.node = 0
        }
    }
}
