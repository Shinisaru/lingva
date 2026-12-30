/// Authored entries and word-form rules for a variety.
public struct WordStructure: Equatable, Sendable {
    public struct Check: Equatable, Sendable {
        public enum Outcome: Equatable, Sendable {
            case conflicts
            case fits
            case insufficientInformation
            case licensedByException
            case notApplicable
        }

        public let exceptionIDs: [String]
        public let outcome: Outcome
        public let patternOutcome: Outcome

        public init(outcome: Outcome, patternOutcome: Outcome, exceptionIDs: [String] = []) {
            self.exceptionIDs = exceptionIDs
            self.outcome = outcome
            self.patternOutcome = patternOutcome
        }
    }

    public struct Exception: Equatable, Identifiable, Sendable {
        public enum Effect: Equatable, Sendable {
            case additional
            case replacement
        }

        public let effect: Effect
        public let entryID: String
        public let formID: String
        public let id: String
        public let patternID: String

        public init(id: String, entryID: String, formID: String, patternID: String, effect: Effect) {
            self.effect = effect
            self.entryID = entryID
            self.formID = formID
            self.id = id
            self.patternID = patternID
        }
    }

    public struct Pattern: Equatable, Identifiable, Sendable {
        public enum Order: Equatable, Sendable {
            /// All contributions of the first morpheme precede those of the second.
            case before(String, String)
            /// Either ordering is licensed when one morpheme entirely precedes the other.
            case eitherOrder(String, String)
        }

        public let entryIDs: Set<String>?
        public let id: String
        public let order: Order
        public let when: [String: String]

        public init(id: String, order: Order, entryIDs: Set<String>? = nil, when: [String: String] = [:]) {
            self.entryIDs = entryIDs
            self.id = id
            self.order = order
            self.when = when
        }
    }

    public let entries: [WordEntry]
    public let exceptions: [Exception]
    /// Named feature rules available for explicit checks, keyed by their local IDs.
    public let featureRules: [String: FeatureRule]
    public let grammar: Grammar
    public let patterns: [Pattern]
    /// Named alternatives for selected cells and forms in this variety.
    public let realizationExceptions: [String: RealizationException]
    /// Named checks of grammatical expression, keyed by their local IDs.
    public let realizationRules: [String: RealizationRule]
    private(set) var derivationIndex: DerivationIndex = .empty

    public init(grammar: Grammar, entries: [WordEntry], patterns: [Pattern] = [], exceptions: [Exception] = []) throws {
        try self.init(grammar: grammar, entries: entries, patterns: patterns, exceptions: exceptions, featureRules: [])
    }

    private init(
        grammar: Grammar, entries: [WordEntry], patterns: [Pattern], exceptions: [Exception],
        featureRules: [FeatureRule], realizationRules: [RealizationRule] = [], realizationExceptions: [RealizationException] = []
    ) throws {
        self.entries = entries
        self.exceptions = exceptions
        self.featureRules = try featureRules.enumerated().reduce(into: [:]) { index, item in
            let (offset, rule) = item
            if index[rule.id] != nil {
                throw Grammar.ValidationError(path: ["featureRules", String(offset), "id"], reason: "duplicate feature rule ID `\(rule.id)`")
            }
            index[rule.id] = rule
        }
        self.grammar = grammar
        self.patterns = patterns
        self.realizationExceptions = try Self.indexRealizationExceptions(realizationExceptions)
        self.realizationRules = try Self.indexRealizationRules(realizationRules)
        try validateDeclarations()
        try featureRules.enumerated().forEach { index, rule in
            try validateFeatureRule(rule, at: ["featureRules", String(index)])
        }
        try validateRealizationRules(realizationRules)
        try validateRealizationExceptions(realizationExceptions)
    }
}

public extension WordStructure {
    /// Creates a word structure with named feature rules. Checking a rule is a separate operation.
    static func withFeatureRules(
        grammar: Grammar, entries: [WordEntry], patterns: [Pattern] = [], exceptions: [Exception] = [], featureRules: [FeatureRule]
    ) throws -> Self {
        try Self(grammar: grammar, entries: entries, patterns: patterns, exceptions: exceptions, featureRules: featureRules)
    }

    /// Creates a word structure with named realization rules and their explicitly scoped alternatives.
    static func withRealizationExceptions(
        grammar: Grammar, entries: [WordEntry], patterns: [Pattern] = [], exceptions: [Exception] = [],
        featureRules: [FeatureRule] = [], realizationRules: [RealizationRule], realizationExceptions: [RealizationException]
    ) throws -> Self {
        try Self(grammar: grammar, entries: entries, patterns: patterns, exceptions: exceptions, featureRules: featureRules,
                 realizationRules: realizationRules, realizationExceptions: realizationExceptions)
    }

    /// Creates a word structure with named realization rules alongside order and feature rules.
    static func withRealizationRules(
        grammar: Grammar, entries: [WordEntry], patterns: [Pattern] = [], exceptions: [Exception] = [],
        featureRules: [FeatureRule] = [], realizationRules: [RealizationRule]
    ) throws -> Self {
        try Self(grammar: grammar, entries: entries, patterns: patterns, exceptions: exceptions,
                 featureRules: featureRules, realizationRules: realizationRules)
    }

    /// Checks one declared pattern against a known form and reports applicable exceptions separately.
    func check(entryID: String, formID: String, patternID: String) throws -> Check {
        guard let entry = entries.first(where: { $0.id == entryID }) else {
            throw Grammar.ValidationError(path: ["entryID"], reason: "unknown entry `\(entryID)`")
        }
        guard let form = entry.forms.first(where: { $0.id == formID }) else {
            throw Grammar.ValidationError(path: ["formID"], reason: "unknown form `\(formID)` on entry `\(entryID)`")
        }
        guard let pattern = patterns.first(where: { $0.id == patternID }) else {
            throw Grammar.ValidationError(path: ["patternID"], reason: "unknown pattern `\(patternID)`")
        }
        return check(form, on: entry, against: pattern)
    }

    /// Validates lexical references and retains the existing grammar-to-phonology handoff.
    func project(_ reading: PreparedGrammaticalReading, in language: Language) throws -> Grammar.Projection {
        let projection = try grammar.project(reading, in: language)
        try validateReferences(in: reading)
        return projection
    }

    /// Validates a replacement set of direct links and returns a copy with those links.
    func replacingDerivations(_ derivations: [Derivation]) throws -> Self {
        var copy = self
        copy.derivationIndex = try DerivationIndex.validated(derivations, entries: entries)
        return copy
    }

    /// Validates both the grammatical reading and any supplied lexical references.
    func validate(_ reading: PreparedGrammaticalReading) throws {
        try grammar.validate(reading)
        try validateReferences(in: reading)
    }
}
