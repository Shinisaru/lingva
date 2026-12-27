import Foundation

/// Variety-scoped categories, values and morphemes for prepared readings.
public struct Grammar: Equatable, Sendable {
    public struct Morpheme: Equatable, Identifiable, Sendable {
        public let id: String
        /// Exact combinations of category and value IDs this morpheme may express.
        /// An empty array leaves compatibility unspecified. An empty bundle permits no linked values.
        public let licensedBundles: [[String: String]]

        public init(id: String) {
            self.init(id: id, licensedBundles: [])
        }

        private init(id: String, licensedBundles: [[String: String]]) {
            self.id = id
            self.licensedBundles = licensedBundles
        }
    }

    public struct ValidationError: Equatable, LocalizedError {
        public let path: [String]
        public let reason: String

        public init(path: [String], reason: String) {
            self.path = path
            self.reason = reason
        }
    }

    /// Grammatical category IDs and their permitted value IDs in this variety.
    public let categories: [String: Set<String>]
    public let languageID: String
    public let morphemes: [String: Morpheme]

    public init(languageID: String, categories: [String: Set<String>], morphemes: [Morpheme]) throws {
        if languageID.isEmpty { throw ValidationError(path: ["languageID"], reason: "empty variety ID") }
        try categories.sorted(by: { $0.key < $1.key }).forEach { category, values in
            if category.isEmpty || values.isEmpty || values.contains("") {
                throw ValidationError(path: ["categories", category], reason: "a category requires a nonempty ID and nonempty value IDs")
            }
        }
        _ = try Self.checkedIDs(morphemes.map(\.id), path: "morphemes")
        try Self.validateBundles(in: morphemes, categories: categories)
        self.categories = categories
        self.languageID = languageID
        self.morphemes = Dictionary(uniqueKeysWithValues: morphemes.map { ($0.id, $0) })
    }
}

public extension Grammar {
    /// Checks local identities, references, address shape and grammatical expression in the supplied reading.
    /// Resolved forms are needed to check segment bounds and complete ownership.
    func validate(_ reading: PreparedGrammaticalReading) throws {
        if reading.languageID != languageID {
            throw ValidationError(path: ["languageID"], reason: "reading belongs to another variety")
        }
        if reading.id.isEmpty { throw ValidationError(path: ["id"], reason: "empty reading ID") }
        if reading.words.isEmpty { throw ValidationError(path: ["words"], reason: "a reading requires grammatical words") }
        if reading.morphemes.isEmpty {
            throw ValidationError(path: ["morphemes"], reason: "the supplied forms require overt morpheme occurrences")
        }
        let wordIDs = try Self.checkedIDs(reading.words.map(\.id), path: "words")
        _ = try Self.checkedIDs(reading.morphemes.map(\.id), path: "morphemes")
        try reading.morphemes.enumerated().forEach { index, occurrence in
            let path = ["morphemes", String(index)]
            if !wordIDs.contains(occurrence.grammaticalWordID) {
                throw ValidationError(path: path + ["grammaticalWordID"], reason: "unknown grammatical word `\(occurrence.grammaticalWordID)`")
            }
            if morphemes[occurrence.morphemeID] == nil {
                throw ValidationError(path: path + ["morphemeID"], reason: "unknown morpheme `\(occurrence.morphemeID)`")
            }
            try Self.validateAddresses(of: occurrence, in: reading, path: path)
        }
        try validateExpressions(in: reading)
    }
}

public extension Grammar.Morpheme {
    static func withLicensedBundles(id: String, licensedBundles: [[String: String]]) -> Self {
        Self(id: id, licensedBundles: licensedBundles)
    }
}

public extension Grammar.ValidationError {
    var errorDescription: String? { "\(path.joined(separator: "/")): \(reason)" }
}

private extension Grammar {
    static func checkedIDs(_ ids: [String], path: String) throws -> Set<String> {
        try ids.enumerated().reduce(into: Set<String>()) { seen, row in
            let field = [path, String(row.offset), "id"]
            if row.element.isEmpty { throw ValidationError(path: field, reason: "empty ID") }
            if !seen.insert(row.element).inserted {
                throw ValidationError(path: field, reason: "duplicate ID `\(row.element)`")
            }
        }
    }

    static func validateAddresses(
        of occurrence: PreparedGrammaticalReading.MorphemeOccurrence, in reading: PreparedGrammaticalReading, path: [String]
    ) throws {
        let wordIndices = reading.phrase.forms.indices
        if let host = occurrence.prosodicHost {
            if host.readingID != reading.id {
                throw ValidationError(path: path + ["prosodicHost", "readingID"], reason: "host belongs to another reading")
            }
            if !wordIndices.contains(host.wordIndex) {
                throw ValidationError(path: path + ["prosodicHost", "wordIndex"], reason: "host is outside the phrase")
            }
        }
        if occurrence.spans.isEmpty {
            throw ValidationError(path: path + ["spans"], reason: "an overt morpheme requires a segment span")
        }
        try occurrence.spans.enumerated().forEach { index, span in
            let field = path + ["spans", String(index)]
            if !wordIndices.contains(span.wordIndex) {
                throw ValidationError(path: field + ["wordIndex"], reason: "span word is outside the phrase")
            }
            if span.segments.isEmpty || span.segments.lowerBound < 0 {
                throw ValidationError(path: field + ["segments"], reason: "span must cover a nonempty range of input segments")
            }
        }
    }
}
