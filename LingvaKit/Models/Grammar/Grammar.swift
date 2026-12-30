import Foundation

/// Variety-scoped categories, values and morphemes for prepared readings.
public struct Grammar: Equatable, Sendable {
    public struct CatalogUsage: Equatable, Sendable {
        public let catalog: GrammaticalCatalog
        public let selections: [String: CategorySelection]

        public init(catalog: GrammaticalCatalog, selections: [String: CategorySelection]) {
            self.catalog = catalog
            self.selections = selections
        }
    }

    public struct CategorySelection: Equatable, Sendable {
        public let localID: String
        public let role: String?
        public let scope: String?
        public let shared: GrammaticalCatalog.CategoryKey
        public let values: [ValueSelection]

        public init(
            localID: String, shared: GrammaticalCatalog.CategoryKey, role: String? = nil, scope: String? = nil,
            values: [ValueSelection] = []
        ) {
            self.localID = localID
            self.role = role
            self.scope = scope
            self.shared = shared
            self.values = values
        }
    }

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
        public let languageID: String?
        public let path: [String]
        public let reason: String

        public init(path: [String], reason: String) {
            self.init(languageID: nil, path: path, reason: reason)
        }

        fileprivate init(languageID: String?, path: [String], reason: String) {
            self.languageID = languageID
            self.path = path
            self.reason = reason
        }
    }

    public struct ValueSelection: Equatable, Sendable {
        public let localID: String
        public let refinement: String?
        public let shared: GrammaticalCatalog.ValueKey?

        public init(localID: String, shared: GrammaticalCatalog.ValueKey? = nil, refinement: String? = nil) {
            self.localID = localID
            self.refinement = refinement
            self.shared = shared
        }
    }

    /// Authored catalog information for this variety, if supplied.
    public let catalogUsage: CatalogUsage?
    /// Grammatical category IDs and their permitted value IDs in this variety.
    public let categories: [String: Set<String>]
    public let languageID: String
    public let morphemes: [String: Morpheme]

    public init(languageID: String, categories: [String: Set<String>], morphemes: [Morpheme]) throws {
        try self.init(languageID: languageID, categories: categories, morphemes: morphemes, catalogUsage: nil)
    }

    private init(
        languageID: String, categories: [String: Set<String>], morphemes: [Morpheme], catalogUsage: CatalogUsage?
    ) throws {
        if languageID.isEmpty { throw ValidationError(path: ["languageID"], reason: "empty variety ID") }
        try categories.sorted(by: { $0.key < $1.key }).forEach { category, values in
            if category.isEmpty || values.isEmpty || values.contains("") {
                throw ValidationError(path: ["categories", category], reason: "a category requires a nonempty ID and nonempty value IDs")
            }
        }
        _ = try Self.checkedIDs(morphemes.map(\.id), path: "morphemes")
        try Self.validateBundles(in: morphemes, categories: categories)
        self.catalogUsage = catalogUsage
        self.categories = categories
        self.languageID = languageID
        self.morphemes = Dictionary(uniqueKeysWithValues: morphemes.map { ($0.id, $0) })
    }
}

public extension Grammar {
    /// Attaches descriptive catalog information without changing the locally permitted values.
    static func withCatalog(
        languageID: String, categories: [String: Set<String>], morphemes: [Morpheme],
        catalog: GrammaticalCatalog, selections: [CategorySelection]
    ) throws -> Self {
        do {
            let indexed = try indexSelections(selections, categories: categories, catalog: catalog)
            let usage = indexed.isEmpty && catalog == .builtIn ? nil : CatalogUsage(catalog: catalog, selections: indexed)
            return try Self(languageID: languageID, categories: categories, morphemes: morphemes, catalogUsage: usage)
        } catch let error as ValidationError {
            throw ValidationError(languageID: languageID, path: error.path, reason: error.reason)
        }
    }

    /// Checks local identities, references, address shape and grammatical expression in the supplied reading.
    /// Resolved forms are needed to check segment bounds and complete ownership.
    func validate(_ reading: PreparedGrammaticalReading) throws {
        try validateReading(reading, requiresOvertMorphemes: true)
    }
}

public extension Grammar.Morpheme {
    static func withLicensedBundles(id: String, licensedBundles: [[String: String]]) -> Self {
        Self(id: id, licensedBundles: licensedBundles)
    }
}

public extension Grammar.ValidationError {
    var errorDescription: String? {
        let location = "\(path.joined(separator: "/")): \(reason)"
        return languageID.map { "variety `\($0)` at \(location)" } ?? location
    }
}

extension Grammar {
    func validateReading(_ reading: PreparedGrammaticalReading, requiresOvertMorphemes: Bool) throws {
        if reading.languageID != languageID {
            throw ValidationError(path: ["languageID"], reason: "reading belongs to another variety")
        }
        if reading.id.isEmpty { throw ValidationError(path: ["id"], reason: "empty reading ID") }
        if reading.words.isEmpty { throw ValidationError(path: ["words"], reason: "a reading requires grammatical words") }
        if requiresOvertMorphemes && reading.morphemes.isEmpty {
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

    static func indexSelections(
        _ selections: [CategorySelection], categories: [String: Set<String>], catalog: GrammaticalCatalog
    ) throws -> [String: CategorySelection] {
        let indexed = try selections.enumerated().reduce(into: [String: CategorySelection]()) { index, item in
            let (offset, selection) = item
            let path = ["selections", String(offset)]
            if index[selection.localID] != nil {
                throw ValidationError(path: path + ["localID"], reason: "duplicate selection for local category `\(selection.localID)`")
            }
            guard let localValues = categories[selection.localID] else {
                throw ValidationError(path: path + ["localID"], reason: "unknown local category `\(selection.localID)`")
            }
            if catalog.categories[selection.shared] == nil {
                throw ValidationError(path: path + ["shared"], reason: "unknown shared category")
            }
            try validateSelections(selection, localValues: localValues, catalog: catalog, path: path)
            index[selection.localID] = selection
        }
        try validateRoles(selections)
        return indexed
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

    static func validateRoles(_ selections: [CategorySelection]) throws {
        let counts = selections.reduce(into: [GrammaticalCatalog.CategoryKey: Int]()) { $0[$1.shared, default: 0] += 1 }
        var scopesByRole: [GrammaticalCatalog.CategoryKey: [String: Set<String?>]] = [:]
        try selections.enumerated().forEach { offset, selection in
            let path = ["selections", String(offset)]
            if selection.role == "" || (selection.role == nil && counts[selection.shared, default: 0] > 1) {
                throw ValidationError(path: path + ["role"], reason: "supply a nonempty role for each use of a shared category")
            }
            if selection.scope == "" {
                throw ValidationError(path: path + ["scope"], reason: "a supplied scope must be nonempty")
            }
            if let role = selection.role {
                let scopes = scopesByRole[selection.shared]?[role] ?? []
                if scopes.contains(nil) || scopes.contains(selection.scope) || (selection.scope == nil && !scopes.isEmpty) {
                    throw ValidationError(path: path + ["role"], reason: "duplicate use of this shared category and role in overlapping scopes")
                }
                scopesByRole[selection.shared, default: [:]][role, default: []].insert(selection.scope)
            }
        }
    }

    static func validateSelections(
        _ selection: CategorySelection, localValues: Set<String>, catalog: GrammaticalCatalog, path: [String]
    ) throws {
        _ = try selection.values.enumerated().reduce(into: Set<String>()) { ids, item in
            let (offset, value) = item
            let field = path + ["values", String(offset)]
            if !ids.insert(value.localID).inserted {
                throw ValidationError(path: field + ["localID"], reason: "duplicate selection for local value `\(value.localID)`")
            }
            if !localValues.contains(value.localID) {
                throw ValidationError(path: field + ["localID"], reason: "unknown local value `\(value.localID)`")
            }
            if let shared = value.shared {
                if shared.category != selection.shared {
                    throw ValidationError(path: field + ["shared"], reason: "shared value belongs to another category")
                }
                if catalog.values[shared] == nil {
                    throw ValidationError(path: field + ["shared"], reason: "unknown shared value")
                }
            }
        }
    }
}
