import Foundation

public struct TextExpansion: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let trigger: String
    public let replacement: String

    public init(id: UUID = UUID(), trigger: String, replacement: String) {
        self.id = id
        self.trigger = trigger
        self.replacement = replacement
    }

    public static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    public static func isValidTrigger(_ trigger: String) -> Bool {
        !trigger.isEmpty && trigger.allSatisfy(isWordCharacter)
    }

    public var isValid: Bool {
        Self.isValidTrigger(trigger) && !replacement.isEmpty
    }

    /// With immediate expansion, a shorter trigger would always fire first.
    public func conflicts(with other: Self) -> Bool {
        trigger.hasPrefix(other.trigger) || other.trigger.hasPrefix(trigger)
    }
}
