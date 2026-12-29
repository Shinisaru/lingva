public extension ClauseStructure {
    struct ConstructionAssignment: Equatable, Sendable {
        public let clauseID: String
        /// The supplied form of this clause. Nil leaves the form unknown.
        public let form: ClauseForm?
        public let phraseAssignments: [PhraseAssignment]
        public let slots: [SlotAssignment]

        public init(
            clauseID: String, form: ClauseForm? = nil, slots: [SlotAssignment], phraseAssignments: [PhraseAssignment] = []
        ) {
            self.clauseID = clauseID
            self.form = form
            self.phraseAssignments = phraseAssignments
            self.slots = slots
        }
    }

    struct ConstructionCheck: Equatable, Sendable {
        public let assignment: ConstructionAssignment
        public let clause: ConstructionScopeCheck
        public let outcome: ConstructionOutcome
        public let phrases: [ConstructionScopeCheck]

        public init(
            assignment: ConstructionAssignment, clause: ConstructionScopeCheck,
            outcome: ConstructionOutcome, phrases: [ConstructionScopeCheck]
        ) {
            self.assignment = assignment
            self.clause = clause
            self.outcome = outcome
            self.phrases = phrases
        }
    }

    struct ConstructionFinding: Equatable, Sendable {
        public let occurrences: [SlotOccurrence]
        public let outcome: ConstructionOutcome
        public let path: [String]
        public let reason: String
        public let slotIDs: [String]

        public init(
            outcome: ConstructionOutcome, path: [String], reason: String,
            slotIDs: [String] = [], occurrences: [SlotOccurrence] = []
        ) {
            self.occurrences = occurrences
            self.outcome = outcome
            self.path = path
            self.reason = reason
            self.slotIDs = slotIDs
        }
    }

    struct ConstructionOrderCheck: Equatable, Identifiable, Sendable {
        public let findings: [ConstructionFinding]
        public let id: String
        public let outcome: ConstructionOutcome

        public init(id: String, outcome: ConstructionOutcome, findings: [ConstructionFinding]) {
            self.findings = findings
            self.id = id
            self.outcome = outcome
        }
    }

    enum ConstructionOutcome: Equatable, Sendable {
        case conflicts
        case fits
        case insufficientInformation
    }

    struct ConstructionScopeCheck: Equatable, Sendable {
        public let findings: [ConstructionFinding]
        public let orderAlternatives: [ConstructionOrderCheck]
        public let outcome: ConstructionOutcome
        public let patternID: String
        public let phraseID: String?

        public init(
            patternID: String, phraseID: String? = nil, outcome: ConstructionOutcome,
            findings: [ConstructionFinding], orderAlternatives: [ConstructionOrderCheck]
        ) {
            self.findings = findings
            self.orderAlternatives = orderAlternatives
            self.outcome = outcome
            self.patternID = patternID
            self.phraseID = phraseID
        }
    }

    struct PhraseAssignment: Equatable, Sendable {
        public let patternID: String
        public let phraseID: String
        public let slots: [SlotAssignment]

        public init(phraseID: String, patternID: String, slots: [SlotAssignment]) {
            self.patternID = patternID
            self.phraseID = phraseID
            self.slots = slots
        }
    }

    struct SelectedConstructionCheck: Equatable, Sendable {
        public let agreement: AgreementCheck
        public let clauseAgreementConstructionID: String?
        public let patternAgreementConstructionID: String?
        public let selection: ClauseReading.ConstructionSelection
        public let syntax: ConstructionCheck

        public init(
            agreement: AgreementCheck, clauseAgreementConstructionID: String?, patternAgreementConstructionID: String?,
            selection: ClauseReading.ConstructionSelection, syntax: ConstructionCheck
        ) {
            self.agreement = agreement
            self.clauseAgreementConstructionID = clauseAgreementConstructionID
            self.patternAgreementConstructionID = patternAgreementConstructionID
            self.selection = selection
            self.syntax = syntax
        }
    }

    struct SlotAssignment: Equatable, Sendable {
        public let occurrences: [SlotOccurrence]
        public let slotID: String

        public init(slotID: String, occurrences: [SlotOccurrence]) {
            self.occurrences = occurrences
            self.slotID = slotID
        }
    }

    enum SlotOccurrence: Hashable, Sendable {
        case argument(String)
        case member(ClauseReading.Member)
    }
}

public extension ClauseStructure.SelectedConstructionCheck {
    /// A pattern's explicit reference can differ from the selection used for agreement on the clause.
    var hasAgreementDiscrepancy: Bool {
        guard let patternAgreementConstructionID else { return false }
        return patternAgreementConstructionID != clauseAgreementConstructionID
    }
}
