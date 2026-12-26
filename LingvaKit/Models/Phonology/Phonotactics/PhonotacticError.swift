import Foundation

/// A zero-based location in a supplied syllabification. A missing segment is located
/// immediately after the final supplied member of its constituent.
public struct PhonotacticError: Equatable, LocalizedError {
    public struct Location: Equatable, Sendable {
        public let constituent: Syllable.Constituent
        public let position: Int
        public let syllableIndex: Int

        public init(syllableIndex: Int, constituent: Syllable.Constituent, position: Int) {
            self.constituent = constituent
            self.position = position
            self.syllableIndex = syllableIndex
        }
    }

    public enum Reason: Equatable, Sendable {
        /// The main error location identifies the right occurrence of the forbidden pair.
        case forbiddenJuncture(declarationIndex: Int, left: Location)
        case missingPhoneme
        case unexpectedPhoneme(Phoneme.ID)
        case unknownPhoneme(Phoneme.ID)
    }

    public let constituent: Syllable.Constituent
    public let position: Int
    public let reason: Reason
    public let syllableIndex: Int

    public init(syllableIndex: Int, constituent: Syllable.Constituent, position: Int, reason: Reason) {
        self.constituent = constituent
        self.position = position
        self.reason = reason
        self.syllableIndex = syllableIndex
    }

    public var errorDescription: String? {
        let location = "syllable \(syllableIndex), \(constituent.rawValue) position \(position)"
        switch reason {
        case let .forbiddenJuncture(index, left):
            return "forbiddenJunctures[\(index)] forbids the pair from syllable \(left.syllableIndex), \(left.constituent.rawValue) position \(left.position) to \(location)"
        case .missingPhoneme: return "\(location) requires another phoneme to complete an allowed pattern"
        case let .unexpectedPhoneme(id): return "phoneme `\(id)` at \(location) fits no allowed pattern"
        case let .unknownPhoneme(id): return "unknown phoneme `\(id)` at \(location)"
        }
    }
}
