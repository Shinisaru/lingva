/// Variety-scoped grammatical relations, semantic roles and agreement constructions.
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

    public let constructions: [Construction]
    public let relationIDs: Set<String>
    public let roleIDs: Set<String>
    public let words: WordStructure

    public init(words: WordStructure, relationIDs: Set<String>, roleIDs: Set<String>, constructions: [Construction] = []) throws {
        self.constructions = constructions
        self.relationIDs = relationIDs
        self.roleIDs = roleIDs
        self.words = words
        try validateDeclarations()
    }
}
