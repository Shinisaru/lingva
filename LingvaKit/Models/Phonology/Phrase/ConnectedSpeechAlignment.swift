import Foundation

/// Correspondence from final phrase slots to the word-local realization or an inserted phone.
public struct ConnectedSpeechAlignment: Equatable, Sendable {
    /// A word occurrence and a segment offset within that occurrence, flattened onset–nucleus–coda.
    public struct Address: Hashable, Sendable {
        public let segment: Int
        public let word: Int

        public init(word: Int, segment: Int) {
            self.segment = segment
            self.word = word
        }
    }

    public struct Application: Equatable, Sendable {
        /// The index of the word following the edited juncture.
        public let boundary: Int
        public let ruleID: String

        public init(boundary: Int, ruleID: String) {
            self.boundary = boundary
            self.ruleID = ruleID
        }
    }

    public enum Origin: Hashable, Sendable {
        /// The zero-based word index identifies the occurrence that licensed the insertion.
        case inserted(ruleID: String, afterWord: Int)
        case wordOutput(Address)
    }

    public let applications: [Application]
    /// Origin of each final segment, grouped by the word that hosts it on the surface.
    public let origins: [[Origin]]
    /// Word-local source syllable indices for the final syllables of each word occurrence.
    public let syllableSources: [[Int]]

    public init(applications: [Application], origins: [[Origin]], syllableSources: [[Int]]) {
        self.applications = applications
        self.origins = origins
        self.syllableSources = syllableSources
    }
}

/// A juncture has no single supported structural reading. The boundary index identifies the
/// following word, or the count of visible words when context is open at the right edge.
public enum ConnectedSpeechError: Equatable, LocalizedError, Sendable {
    case ambiguous(boundary: Int, ruleID: String)
    case conflicting(boundary: Int, ruleIDs: [String])
    case unresolved(boundary: Int, ruleID: String)
}

public extension ConnectedSpeechError {
    var errorDescription: String? {
        switch self {
        case let .ambiguous(boundary, id):
            "connected speech rule `\(id)` has competing readings at boundary \(boundary)"
        case let .conflicting(boundary, ids):
            "connected speech rules \(ids.map { "`\($0)`" }.joined(separator: ", ")) conflict at boundary \(boundary)"
        case let .unresolved(boundary, id):
            "connected speech rule `\(id)` needs further context at boundary \(boundary)"
        }
    }
}
