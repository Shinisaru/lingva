public extension WordStructure {
    struct CellFeatureSource: Equatable, Sendable {
        public let path: [String]
        public let value: String?

        public init(value: String?, path: [String]) {
            self.path = path
            self.value = value
        }
    }

    struct FeatureCheck: Equatable, Sendable {
        public enum Outcome: Equatable, Sendable {
            case conflicts
            case fits
            case insufficientInformation
            case notApplicable
        }

        public let comparison: FeatureComparisonCheck?
        public let conditions: [FeatureMatch]
        public let outcome: Outcome
        public let readingID: String
        public let requirement: FeatureMatch
        public let ruleID: String
        public let wordID: String

        public init(
            ruleID: String, wordID: String, readingID: String, conditions: [FeatureMatch], requirement: FeatureMatch,
            comparison: FeatureComparisonCheck? = nil, outcome: Outcome
        ) {
            self.comparison = comparison
            self.conditions = conditions
            self.outcome = outcome
            self.readingID = readingID
            self.requirement = requirement
            self.ruleID = ruleID
            self.wordID = wordID
        }
    }

    struct FeatureComparison: Equatable, Sendable {
        public enum Relationship: Equatable, Sendable {
            case differentGroups
            case sameGroup
            case unknown
        }

        public let left: FeatureEndpoint
        /// An exhaustive, directional list for different keys. Omit for the same key.
        public let pairs: [FeaturePair]?
        public let relationship: Relationship
        public let right: FeatureEndpoint

        public init(left: FeatureEndpoint, right: FeatureEndpoint, relationship: Relationship, pairs: [FeaturePair]? = nil) {
            self.left = left
            self.pairs = pairs
            self.relationship = relationship
            self.right = right
        }
    }

    struct FeatureComparisonCheck: Equatable, Sendable {
        public let comparison: FeatureComparison
        public let left: FeatureEvidence
        public let outcome: FeatureCheck.Outcome
        public let right: FeatureEvidence

        public init(comparison: FeatureComparison, left: FeatureEvidence, right: FeatureEvidence, outcome: FeatureCheck.Outcome) {
            self.comparison = comparison
            self.left = left
            self.outcome = outcome
            self.right = right
        }
    }

    struct FeatureEndpoint: Equatable, Sendable {
        public let category: String
        public let wordID: String

        public init(wordID: String, category: String) {
            self.category = category
            self.wordID = wordID
        }
    }

    struct FeatureEvidence: Equatable, Sendable {
        /// A selected cell can supply a value but cannot express it.
        public let cell: CellFeatureSource?
        public let endpoint: FeatureEndpoint
        /// Nil when the occurrence has no explicitly selected form.
        public let form: FeatureSource?
        public let occurrence: FeatureSource

        public init(endpoint: FeatureEndpoint, occurrence: FeatureSource, form: FeatureSource? = nil) {
            self.init(endpoint: endpoint, occurrence: occurrence, form: form, cell: nil)
        }

        fileprivate init(endpoint: FeatureEndpoint, occurrence: FeatureSource, form: FeatureSource?, cell: CellFeatureSource?) {
            self.cell = cell
            self.endpoint = endpoint
            self.form = form
            self.occurrence = occurrence
        }
    }

    struct FeatureMatch: Equatable, Sendable {
        public let allowedValues: Set<String>?
        public let evidence: FeatureEvidence
        public let outcome: FeatureCheck.Outcome

        public init(allowedValues: Set<String>?, evidence: FeatureEvidence, outcome: FeatureCheck.Outcome) {
            self.allowedValues = allowedValues
            self.evidence = evidence
            self.outcome = outcome
        }
    }

    struct FeaturePair: Equatable, Sendable {
        public let left: String
        public let right: String

        public init(left: String, right: String) {
            self.left = left
            self.right = right
        }
    }

    struct FeatureRule: Equatable, Identifiable, Sendable {
        public let allowedValues: Set<String>?
        public let id: String
        public let require: String
        public let when: [String: Set<String>]

        public init(id: String, when: [String: Set<String>] = [:], require: String, allowedValues: Set<String>? = nil) {
            self.allowedValues = allowedValues
            self.id = id
            self.require = require
            self.when = when
        }
    }

    struct FeatureSource: Equatable, Sendable {
        /// Nil when this source has no assertion for the requested category.
        public let feature: PreparedGrammaticalReading.Feature?
        /// Coordinates of the feature, relative to the reading or to the word structure.
        public let path: [String]

        public init(feature: PreparedGrammaticalReading.Feature?, path: [String]) {
            self.feature = feature
            self.path = path
        }
    }

    /// Validates the complete reading before evaluating the requested rule and comparison.
    /// Individual results retain their evidence even when the overall query is outside scope.
    func checkFeatures(
        _ rule: FeatureRule, on wordID: String, in reading: PreparedGrammaticalReading, comparison: FeatureComparison? = nil
    ) throws -> FeatureCheck {
        try validate(reading)
        return try evaluateFeatureCheck(rule, on: wordID, in: reading, comparison: comparison)
    }

    /// Validates detailed spans and explicit whole-form claims before evaluating the rule and comparison.
    /// The result uses authored feature evidence, including values from any explicitly selected form or cell.
    func checkFeaturesWithCoverage(
        _ rule: FeatureRule, on wordID: String, in reading: PreparedGrammaticalReading, comparison: FeatureComparison? = nil,
        language: Language, wholeForms: [WholeFormCoverage]
    ) throws -> FeatureCheck {
        try validateCoverage(of: reading, in: language, wholeForms: wholeForms)
        return try evaluateFeatureCheck(rule, on: wordID, in: reading, comparison: comparison)
    }
}

public extension WordStructure.FeatureEvidence {
    /// Only the value is resolved. Each expression remains in its original source.
    var value: PreparedGrammaticalReading.Feature.Value? {
        Self.resolve(occurrence: occurrence.feature?.value, form: form?.feature?.value, cell: cell?.value)
    }
}

fileprivate extension WordStructure.FeatureEvidence {
    static func resolve(
        occurrence: PreparedGrammaticalReading.Feature.Value?, form: PreparedGrammaticalReading.Feature.Value?, cell: String?
    ) -> PreparedGrammaticalReading.Feature.Value? {
        if let occurrence, occurrence != .unknown { return occurrence }
        if let form, form != .unknown { return form }
        return cell.map(PreparedGrammaticalReading.Feature.Value.specified) ?? form ?? occurrence
    }
}

extension WordStructure {
    static func featureMatch(
        _ evidence: FeatureEvidence, allowed: Set<String>?, outsideScopeOnMismatch: Bool
    ) -> FeatureMatch {
        let mismatch: FeatureCheck.Outcome = outsideScopeOnMismatch ? .notApplicable : .conflicts
        let outcome: FeatureCheck.Outcome = switch evidence.value {
        case .inapplicable: mismatch
        case .unknown, .none: .insufficientInformation
        case let .specified(value): allowed?.contains(value) == false ? mismatch : .fits
        }
        return FeatureMatch(allowedValues: allowed, evidence: evidence, outcome: outcome)
    }

    func localFeatureValues(_ category: String, at path: [String]) throws -> Set<String> {
        guard let declared = grammar.categories[category] else {
            throw Grammar.ValidationError(path: path, reason: "unknown grammatical category `\(category)`")
        }
        return declared
    }

    func validateFeatureRule(_ rule: FeatureRule, at path: [String]) throws {
        if rule.id.isEmpty { throw Grammar.ValidationError(path: path + ["id"], reason: "empty feature rule ID") }
        try rule.when.sorted { $0.key < $1.key }.forEach { category, allowed in
            let field = path + ["when", category]
            try validateAllowedFeatureValues(allowed, declared: localFeatureValues(category, at: field), at: field)
        }
        let field = path + ["require"]
        let declared = try localFeatureValues(rule.require, at: field)
        if let allowed = rule.allowedValues {
            try validateAllowedFeatureValues(allowed, declared: declared, at: path + ["allowedValues"])
        }
    }
}

extension WordStructure {
    struct FeatureSite {
        struct Cell {
            let definition: WordEntry.ParadigmCell
            let path: [String]
        }

        struct Form {
            let definition: WordForm
            let path: [String]
        }

        struct Source {
            let features: [String: PreparedGrammaticalReading.Feature]
            let path: [String]
        }

        let cell: Cell?
        let entry: WordEntry?
        let form: Form?
        let occurrence: Source
        let wordID: String
    }

    func featureSite(_ wordID: String, in reading: PreparedGrammaticalReading, path: [String]) throws -> FeatureSite {
        guard let index = reading.words.firstIndex(where: { $0.id == wordID }) else {
            throw Grammar.ValidationError(path: path, reason: "unknown grammatical word `\(wordID)`")
        }
        let word = reading.words[index]
        let entryIndex = word.lexicalReference.flatMap { reference in entries.firstIndex(where: { $0.id == reference.entryID }) }
        return featureSite(for: word, at: index, entryIndex: entryIndex)
    }

    func lexicalFeatureValues(in reading: PreparedGrammaticalReading) -> [String: [String: PreparedGrammaticalReading.Feature.Value]] {
        let entryIndices = Dictionary(uniqueKeysWithValues: entries.enumerated().map { ($0.element.id, $0.offset) })
        return reading.words.enumerated().reduce(into: [:]) { result, row in
            let word = row.element
            let entryIndex = word.lexicalReference.flatMap { entryIndices[$0.entryID] }
            let site = featureSite(for: word, at: row.offset, entryIndex: entryIndex)
            result[word.id] = site.categories.reduce(into: [:]) { values, category in
                values[category] = site.value(for: category)
            }
        }
    }
}

private extension WordStructure {
    static func featureOutcome(
        conditions: [FeatureMatch], requirement: FeatureMatch, comparison: FeatureComparisonCheck?
    ) -> FeatureCheck.Outcome {
        let scope = conditions.map(\.outcome)
        if scope.contains(.notApplicable) || comparison?.outcome == .notApplicable { return .notApplicable }
        if scope.contains(.insufficientInformation) || comparison?.comparison.relationship == .unknown {
            return .insufficientInformation
        }
        if requirement.outcome == .conflicts || comparison?.outcome == .conflicts { return .conflicts }
        if requirement.outcome == .insufficientInformation || comparison?.outcome == .insufficientInformation {
            return .insufficientInformation
        }
        return .fits
    }

    static func sameGroupOutcome(
        _ comparison: FeatureComparison, left: FeatureEvidence, right: FeatureEvidence
    ) -> FeatureCheck.Outcome {
        switch comparison.relationship {
        case .differentGroups: return .notApplicable
        case .unknown: return .insufficientInformation
        case .sameGroup: break
        }
        switch (left.value, right.value) {
        case (.inapplicable, _), (_, .inapplicable): return .conflicts
        case let (.specified(first), .specified(second)):
            if let pairs = comparison.pairs {
                return pairs.contains(.init(left: first, right: second)) ? .fits : .conflicts
            }
            return first == second ? .fits : .conflicts
        default: return .insufficientInformation
        }
    }

    func compareFeatures(_ comparison: FeatureComparison, in reading: PreparedGrammaticalReading) throws -> FeatureComparisonCheck {
        let path = ["comparison"]
        let leftValues = try localFeatureValues(comparison.left.category, at: path + ["left", "category"])
        let rightValues = try localFeatureValues(comparison.right.category, at: path + ["right", "category"])
        let left = try featureSite(comparison.left.wordID, in: reading, path: path + ["left", "wordID"])
            .evidence(comparison.left.category)
        let right = try featureSite(comparison.right.wordID, in: reading, path: path + ["right", "wordID"])
            .evidence(comparison.right.category)
        if comparison.left == comparison.right {
            throw Grammar.ValidationError(path: path + ["right"], reason: "a feature comparison requires distinct endpoints")
        }
        if comparison.left.category == comparison.right.category {
            if comparison.pairs != nil {
                throw Grammar.ValidationError(path: path + ["pairs"], reason: "a correspondence requires different local categories")
            }
        } else {
            guard let pairs = comparison.pairs else {
                throw Grammar.ValidationError(path: path + ["pairs"], reason: "different local categories require an explicit correspondence")
            }
            try pairs.enumerated().forEach { index, pair in
                let field = path + ["pairs", String(index)]
                if !leftValues.contains(pair.left) {
                    throw Grammar.ValidationError(path: field + ["left"], reason: "undeclared left value `\(pair.left)`")
                }
                if !rightValues.contains(pair.right) {
                    throw Grammar.ValidationError(path: field + ["right"], reason: "undeclared right value `\(pair.right)`")
                }
            }
        }
        return FeatureComparisonCheck(comparison: comparison, left: left, right: right,
                                      outcome: Self.sameGroupOutcome(comparison, left: left, right: right))
    }

    func evaluateFeatureCheck(
        _ rule: FeatureRule, on wordID: String, in reading: PreparedGrammaticalReading, comparison: FeatureComparison?
    ) throws -> FeatureCheck {
        try validateFeatureRule(rule, at: ["rule"])
        let site = try featureSite(wordID, in: reading, path: ["wordID"])
        let conditions = rule.when.sorted { $0.key < $1.key }.map { category, allowed in
            Self.featureMatch(site.evidence(category), allowed: allowed, outsideScopeOnMismatch: true)
        }
        let requirement = Self.featureMatch(site.evidence(rule.require), allowed: rule.allowedValues, outsideScopeOnMismatch: false)
        let compared = try comparison.map { try compareFeatures($0, in: reading) }
        let outcome = Self.featureOutcome(conditions: conditions, requirement: requirement, comparison: compared)
        return FeatureCheck(ruleID: rule.id, wordID: wordID, readingID: reading.id, conditions: conditions,
                            requirement: requirement, comparison: compared, outcome: outcome)
    }

    func featureSite(for word: PreparedGrammaticalReading.Word, at index: Int, entryIndex: Int?) -> FeatureSite {
        let occurrence = FeatureSite.Source(features: word.features, path: ["words", String(index), "features"])
        guard let reference = word.lexicalReference, let entryIndex else {
            return FeatureSite(cell: nil, entry: nil, form: nil, occurrence: occurrence, wordID: word.id)
        }
        let entry = entries[entryIndex]
        let path = ["entries", String(entryIndex)]
        let cell = reference.cellID.flatMap { id -> FeatureSite.Cell? in
            guard let cells = entry.paradigm, let index = cells.firstIndex(where: { $0.id == id }) else { return nil }
            return .init(definition: cells[index], path: path + ["paradigm", String(index), "values"])
        }
        let form = reference.formID.flatMap { id -> FeatureSite.Form? in
            guard let index = entry.forms.firstIndex(where: { $0.id == id }) else { return nil }
            return .init(definition: entry.forms[index], path: path + ["forms", String(index)])
        }
        return FeatureSite(cell: cell, entry: entry, form: form, occurrence: occurrence, wordID: word.id)
    }

    func validateAllowedFeatureValues(_ allowed: Set<String>, declared: Set<String>, at path: [String]) throws {
        if allowed.isEmpty {
            throw Grammar.ValidationError(path: path, reason: "a feature check requires a nonempty set of allowed values")
        }
        if let value = allowed.subtracting(declared).min() {
            throw Grammar.ValidationError(path: path + [value], reason: "undeclared value `\(value)`")
        }
    }
}

extension WordStructure.FeatureSite {
    var categories: Set<String> {
        var result = Set(occurrence.features.keys)
        if let form { result.formUnion(form.definition.features.keys) }
        if let cell { result.formUnion(cell.definition.values.keys) }
        return result
    }

    func evidence(_ category: String) -> WordStructure.FeatureEvidence {
        let form = form.map { WordStructure.FeatureSource(feature: $0.definition.features[category], path: $0.path + ["features", category]) }
        let cell = cell.map { WordStructure.CellFeatureSource(value: $0.definition.values[category], path: $0.path + [category]) }
        return .init(endpoint: .init(wordID: wordID, category: category),
                     occurrence: .init(feature: occurrence.features[category], path: occurrence.path + [category]), form: form, cell: cell)
    }

    var formID: String? { form?.definition.id }

    func value(for category: String) -> PreparedGrammaticalReading.Feature.Value? {
        WordStructure.FeatureEvidence.resolve(occurrence: occurrence.features[category]?.value,
                                              form: form?.definition.features[category]?.value, cell: cell?.definition.values[category])
    }
}
