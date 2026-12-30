/// Variety-scoped grammatical relations, semantic roles, agreement constructions and syntax patterns.
public struct ClauseStructure: Equatable, Sendable {
    public struct Agreement: Equatable, Sendable {
        public let categories: Set<String>
        /// The first eligible controller rule takes precedence.
        public let controllers: [Controller]
        /// A fallback when all controller rules are known to be ineligible.
        public let defaultValues: [String: String]?

        public init(categories: Set<String>, controllers: [Controller], defaultValues: [String: String]? = nil) {
            self.categories = categories
            self.controllers = controllers
            self.defaultValues = defaultValues
        }
    }

    public struct AgreementCheck: Equatable, Sendable {
        public enum Outcome: Equatable, Sendable {
            case conflicts
            case fits
            case insufficientInformation
            case notApplicable
        }

        public enum Source: Equatable, Sendable {
            case argument(String)
            case defaultValues
        }

        public let expected: [String: String]
        public let outcome: Outcome
        public let source: Source?

        public init(outcome: Outcome, source: Source? = nil, expected: [String: String] = [:]) {
            self.expected = expected
            self.outcome = outcome
            self.source = source
        }
    }

    public struct Construction: Equatable, Identifiable, Sendable {
        public let agreement: Agreement?
        public let id: String

        public init(id: String, agreement: Agreement? = nil) {
            self.agreement = agreement
            self.id = id
        }
    }

    public struct Controller: Equatable, Sendable {
        public let relationID: String
        public let when: [String: String]

        public init(relationID: String, when: [String: String] = [:]) {
            self.relationID = relationID
            self.when = when
        }
    }

    public let clausePatterns: [ClausePattern]
    public let constructions: [Construction]
    public let expressions: [MultiwordExpression]
    public let phrasePatterns: [PhrasePattern]
    public let relationIDs: Set<String>
    public let roleIDs: Set<String>
    public let usageRestrictionLinks: [UsageRestriction.Link]
    public let usageRestrictions: [UsageRestriction]
    public let words: WordStructure

    // Assigned once after the declaration checks establish the existing error precedence.
    private var retainedUsageIndex: UsageRestrictionIndex?

    public init(words: WordStructure, relationIDs: Set<String>, roleIDs: Set<String>, constructions: [Construction] = []) throws {
        try self.init(words: words, relationIDs: relationIDs, roleIDs: roleIDs, constructions: constructions,
                      phrasePatterns: [], clausePatterns: [], expressions: [])
    }

    init(
        words: WordStructure, relationIDs: Set<String>, roleIDs: Set<String>, constructions: [Construction],
        phrasePatterns: [PhrasePattern], clausePatterns: [ClausePattern], expressions: [MultiwordExpression],
        usageRestrictions: [UsageRestriction] = [], usageRestrictionLinks: [UsageRestriction.Link] = []
    ) throws {
        self.clausePatterns = clausePatterns
        self.constructions = constructions
        self.expressions = expressions
        self.phrasePatterns = phrasePatterns
        self.relationIDs = relationIDs
        self.roleIDs = roleIDs
        self.usageRestrictionLinks = usageRestrictionLinks
        self.usageRestrictions = usageRestrictions
        self.words = words
        try validateDeclarations()
        if !phrasePatterns.isEmpty || !clausePatterns.isEmpty {
            try validateConstructionDeclarations(phrasePatterns: phrasePatterns, clausePatterns: clausePatterns)
        }
        if !expressions.isEmpty {
            try validateExpressionDeclarations(expressions)
        }
        if !usageRestrictions.isEmpty || !usageRestrictionLinks.isEmpty {
            retainedUsageIndex = try buildStoredUsageRestrictionIndex()
        }
    }
}

public extension ClauseStructure {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.clausePatterns == rhs.clausePatterns &&
            lhs.constructions == rhs.constructions &&
            lhs.expressions == rhs.expressions &&
            lhs.phrasePatterns == rhs.phrasePatterns &&
            lhs.relationIDs == rhs.relationIDs &&
            lhs.roleIDs == rhs.roleIDs &&
            lhs.usageRestrictionLinks == rhs.usageRestrictionLinks &&
            lhs.usageRestrictions == rhs.usageRestrictions &&
            lhs.words == rhs.words
    }

    /// Validates and retains the reusable phrase and clause patterns owned by this structure's variety.
    static func withPatterns(
        words: WordStructure, relationIDs: Set<String>, roleIDs: Set<String>, constructions: [Construction] = [],
        phrasePatterns: [PhrasePattern] = [], clausePatterns: [ClausePattern] = []
    ) throws -> Self {
        try Self(words: words, relationIDs: relationIDs, roleIDs: roleIDs, constructions: constructions,
                 phrasePatterns: phrasePatterns, clausePatterns: clausePatterns, expressions: [])
    }

    /// Validates and retains reusable expression declarations alongside this variety's existing clause structure.
    func withExpressionDeclarations(_ declarations: [MultiwordExpression]) throws -> Self {
        try Self(words: words, relationIDs: relationIDs, roleIDs: roleIDs, constructions: constructions,
                 phrasePatterns: phrasePatterns, clausePatterns: clausePatterns, expressions: declarations,
                 usageRestrictions: usageRestrictions, usageRestrictionLinks: usageRestrictionLinks)
    }

    /// Validates and retains shared usage definitions and links for this structure's variety.
    func withUsageRestrictions(_ restrictions: [UsageRestriction], links: [UsageRestriction.Link]) throws -> Self {
        try Self(words: words, relationIDs: relationIDs, roleIDs: roleIDs, constructions: constructions,
                 phrasePatterns: phrasePatterns, clausePatterns: clausePatterns, expressions: expressions,
                 usageRestrictions: restrictions, usageRestrictionLinks: links)
    }
}

extension ClauseStructure {
    func storedUsageRestrictionIndex() throws -> UsageRestrictionIndex {
        try retainedUsageIndex ?? buildStoredUsageRestrictionIndex()
    }
}
