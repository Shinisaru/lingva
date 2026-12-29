public extension ClauseStructure {
    struct Cardinality: Equatable, Sendable {
        /// Nil leaves the upper bound open.
        public let maximum: Int?
        public let minimum: Int

        public init(minimum: Int, maximum: Int? = nil) {
            self.maximum = maximum
            self.minimum = minimum
        }
    }

    enum ClauseForm: Equatable, Sendable {
        case declarative
        case exclamative
        case imperative
        case interrogative
    }

    struct ClausePattern: Equatable, Identifiable, Sendable {
        /// Optional reference to an existing agreement construction of this variety.
        public let agreementConstructionID: String?
        /// Nil imposes no clause-form constraint.
        public let form: ClauseForm?
        public let id: String
        public let orderAlternatives: [OrderAlternative]
        public let slots: [Slot]

        public init(
            id: String, form: ClauseForm? = nil, agreementConstructionID: String? = nil,
            slots: [Slot], orderAlternatives: [OrderAlternative] = []
        ) {
            self.agreementConstructionID = agreementConstructionID
            self.form = form
            self.id = id
            self.orderAlternatives = orderAlternatives
            self.slots = slots
        }
    }

    /// The expression licensed for each slot occurrence. The reading supplies evidence separately.
    enum Expression: Equatable, Sendable {
        case overt
        case overtOrUnexpressed
        case unexpressed
    }

    /// A permitted overt filler. A slot can offer several alternatives.
    enum Filler: Hashable, Sendable {
        case lexicalEntry(String)
        case phrase(String)
        case word
    }

    struct OrderAlternative: Equatable, Identifiable, Sendable {
        /// The relative order requirements within this alternative hold together.
        public let constraints: [Precedence]
        public let id: String

        public init(id: String, constraints: [Precedence]) {
            self.constraints = constraints
            self.id = id
        }
    }

    struct PhrasePattern: Equatable, Identifiable, Sendable {
        public let id: String
        public let orderAlternatives: [OrderAlternative]
        public let slots: [Slot]

        public init(id: String, slots: [Slot], orderAlternatives: [OrderAlternative] = []) {
            self.id = id
            self.orderAlternatives = orderAlternatives
            self.slots = slots
        }
    }

    /// Relative order between overt contributions of slots in the same pattern.
    struct Precedence: Equatable, Hashable, Sendable {
        public let earlierSlotID: String
        public let laterSlotID: String

        public init(earlierSlotID: String, laterSlotID: String) {
            self.earlierSlotID = earlierSlotID
            self.laterSlotID = laterSlotID
        }
    }

    struct Slot: Equatable, Identifiable, Sendable {
        public let allowedFillers: [Filler]
        public let cardinality: Cardinality
        public let expression: Expression
        public let id: String
        /// A local grammatical relation for an argument slot in a clause pattern.
        public let relationID: String?

        public init(
            id: String, allowedFillers: [Filler], cardinality: Cardinality = .init(minimum: 1, maximum: 1),
            expression: Expression = .overt, relationID: String? = nil
        ) {
            self.allowedFillers = allowedFillers
            self.cardinality = cardinality
            self.expression = expression
            self.id = id
            self.relationID = relationID
        }
    }
}
