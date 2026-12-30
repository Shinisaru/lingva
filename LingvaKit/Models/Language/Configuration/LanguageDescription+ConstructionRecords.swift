struct DescriptionClausePatternRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case agreementConstructionID, form, id, orderAlternatives, slots
    }

    private let agreementConstructionID: String?
    private let form: DescriptionConstructionForm?
    private let id: String
    private let orderAlternatives: [StrictConfigurationRecord<DescriptionConstructionOrderRecord>]
    private let slots: [StrictConfigurationRecord<DescriptionConstructionSlotRecord>]

    init(_ pattern: ClauseStructure.ClausePattern) {
        agreementConstructionID = pattern.agreementConstructionID
        form = pattern.form.map(DescriptionConstructionForm.init)
        id = pattern.id
        orderAlternatives = pattern.orderAlternatives.map { .init(.init($0)) }
        slots = pattern.slots.map { .init(.init($0)) }
    }

    func makePattern() -> ClauseStructure.ClausePattern {
        .init(id: id, form: form?.value, agreementConstructionID: agreementConstructionID,
              slots: slots.map { $0.value.makeSlot() }, orderAlternatives: orderAlternatives.map { $0.value.makeOrder() })
    }
}

struct DescriptionConstructionSelectionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case assignment, patternID
    }

    private let assignment: StrictConfigurationRecord<DescriptionConstructionAssignmentRecord>
    private let patternID: String

    init(_ selection: ClauseReading.ConstructionSelection) {
        assignment = .init(.init(selection.assignment))
        patternID = selection.patternID
    }

    func makeSelection() -> ClauseReading.ConstructionSelection {
        .init(patternID: patternID, assignment: assignment.value.makeAssignment())
    }
}

struct DescriptionPhrasePatternRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, orderAlternatives, slots
    }

    private let id: String
    private let orderAlternatives: [StrictConfigurationRecord<DescriptionConstructionOrderRecord>]
    private let slots: [StrictConfigurationRecord<DescriptionConstructionSlotRecord>]

    init(_ pattern: ClauseStructure.PhrasePattern) {
        id = pattern.id
        orderAlternatives = pattern.orderAlternatives.map { .init(.init($0)) }
        slots = pattern.slots.map { .init(.init($0)) }
    }

    func makePattern() -> ClauseStructure.PhrasePattern {
        .init(id: id, slots: slots.map { $0.value.makeSlot() }, orderAlternatives: orderAlternatives.map { $0.value.makeOrder() })
    }
}

private struct DescriptionConstructionAssignmentRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case clauseID, form, phraseAssignments, slots
    }

    let clauseID: String
    let form: DescriptionConstructionForm?
    let phraseAssignments: [StrictConfigurationRecord<DescriptionPhraseAssignmentRecord>]
    let slots: [StrictConfigurationRecord<DescriptionSlotAssignmentRecord>]

    init(_ assignment: ClauseStructure.ConstructionAssignment) {
        clauseID = assignment.clauseID
        form = assignment.form.map(DescriptionConstructionForm.init)
        phraseAssignments = assignment.phraseAssignments.map { .init(.init($0)) }
        slots = assignment.slots.map { .init(.init($0)) }
    }

    func makeAssignment() -> ClauseStructure.ConstructionAssignment {
        .init(clauseID: clauseID, form: form?.value, slots: slots.map { $0.value.makeAssignment() },
              phraseAssignments: phraseAssignments.map { $0.value.makeAssignment() })
    }
}

private struct DescriptionConstructionCardinalityRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case maximum, minimum
    }

    let maximum: Int?
    let minimum: Int

    init(_ cardinality: ClauseStructure.Cardinality) {
        maximum = cardinality.maximum
        minimum = cardinality.minimum
    }

    func makeCardinality() -> ClauseStructure.Cardinality {
        .init(minimum: minimum, maximum: maximum)
    }
}

private enum DescriptionConstructionExpression: String, Codable {
    case overt, overtOrUnexpressed, unexpressed

    init(_ value: ClauseStructure.Expression) {
        switch value {
        case .overt: self = .overt
        case .overtOrUnexpressed: self = .overtOrUnexpressed
        case .unexpressed: self = .unexpressed
        }
    }

    var value: ClauseStructure.Expression {
        switch self {
        case .overt: .overt
        case .overtOrUnexpressed: .overtOrUnexpressed
        case .unexpressed: .unexpressed
        }
    }
}

private struct DescriptionConstructionFillerRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, kind
    }

    enum Kind: String, Codable {
        case lexicalEntry, phrase, word
    }

    let filler: ClauseStructure.Filler

    init(_ filler: ClauseStructure.Filler) {
        self.filler = filler
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .lexicalEntry: filler = .lexicalEntry(try fields.decode(String.self, forKey: .id))
        case .phrase: filler = .phrase(try fields.decode(String.self, forKey: .id))
        case .word:
            if fields.contains(.id) {
                throw DecodingError.dataCorruptedError(forKey: .id, in: fields, debugDescription: "a word filler has no ID")
            }
            filler = .word
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch filler {
        case let .lexicalEntry(id):
            try fields.encode(Kind.lexicalEntry, forKey: .kind)
            try fields.encode(id, forKey: .id)
        case let .phrase(id):
            try fields.encode(Kind.phrase, forKey: .kind)
            try fields.encode(id, forKey: .id)
        case .word:
            try fields.encode(Kind.word, forKey: .kind)
        }
    }
}

private enum DescriptionConstructionForm: String, Codable {
    case declarative, exclamative, imperative, interrogative

    init(_ value: ClauseStructure.ClauseForm) {
        switch value {
        case .declarative: self = .declarative
        case .exclamative: self = .exclamative
        case .imperative: self = .imperative
        case .interrogative: self = .interrogative
        }
    }

    var value: ClauseStructure.ClauseForm {
        switch self {
        case .declarative: .declarative
        case .exclamative: .exclamative
        case .imperative: .imperative
        case .interrogative: .interrogative
        }
    }
}

private struct DescriptionConstructionOrderRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case constraints, id
    }

    let constraints: [StrictConfigurationRecord<DescriptionConstructionPrecedenceRecord>]
    let id: String

    init(_ alternative: ClauseStructure.OrderAlternative) {
        constraints = alternative.constraints.map { .init(.init($0)) }
        id = alternative.id
    }

    func makeOrder() -> ClauseStructure.OrderAlternative {
        .init(id: id, constraints: constraints.map { $0.value.makePrecedence() })
    }
}

private struct DescriptionConstructionPrecedenceRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case earlierSlotID, laterSlotID
    }

    let earlierSlotID: String
    let laterSlotID: String

    init(_ precedence: ClauseStructure.Precedence) {
        earlierSlotID = precedence.earlierSlotID
        laterSlotID = precedence.laterSlotID
    }

    func makePrecedence() -> ClauseStructure.Precedence {
        .init(earlierSlotID: earlierSlotID, laterSlotID: laterSlotID)
    }
}

private struct DescriptionConstructionSlotRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case allowedFillers, cardinality, expression, id, relationID
    }

    let allowedFillers: [StrictConfigurationRecord<DescriptionConstructionFillerRecord>]
    let cardinality: StrictConfigurationRecord<DescriptionConstructionCardinalityRecord>
    let expression: DescriptionConstructionExpression
    let id: String
    let relationID: String?

    init(_ slot: ClauseStructure.Slot) {
        allowedFillers = slot.allowedFillers.map { .init(.init($0)) }
        cardinality = .init(.init(slot.cardinality))
        expression = .init(slot.expression)
        id = slot.id
        relationID = slot.relationID
    }

    func makeSlot() -> ClauseStructure.Slot {
        .init(id: id, allowedFillers: allowedFillers.map(\.value.filler), cardinality: cardinality.value.makeCardinality(),
              expression: expression.value, relationID: relationID)
    }
}

private struct DescriptionPhraseAssignmentRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case patternID, phraseID, slots
    }

    let patternID: String
    let phraseID: String
    let slots: [StrictConfigurationRecord<DescriptionSlotAssignmentRecord>]

    init(_ assignment: ClauseStructure.PhraseAssignment) {
        patternID = assignment.patternID
        phraseID = assignment.phraseID
        slots = assignment.slots.map { .init(.init($0)) }
    }

    func makeAssignment() -> ClauseStructure.PhraseAssignment {
        .init(phraseID: phraseID, patternID: patternID, slots: slots.map { $0.value.makeAssignment() })
    }
}

private struct DescriptionSlotAssignmentRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case occurrences, slotID
    }

    let occurrences: [StrictConfigurationRecord<DescriptionSlotOccurrenceRecord>]
    let slotID: String

    init(_ assignment: ClauseStructure.SlotAssignment) {
        occurrences = assignment.occurrences.map { .init(.init($0)) }
        slotID = assignment.slotID
    }

    func makeAssignment() -> ClauseStructure.SlotAssignment {
        .init(slotID: slotID, occurrences: occurrences.map { $0.value.makeOccurrence() })
    }
}

private struct DescriptionSlotOccurrenceRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, kind
    }

    enum Kind: String, Codable {
        case argument, phrase, word
    }

    let id: String
    let kind: Kind

    init(_ occurrence: ClauseStructure.SlotOccurrence) {
        switch occurrence {
        case let .argument(id): (self.id, kind) = (id, .argument)
        case let .member(.phrase(id)): (self.id, kind) = (id, .phrase)
        case let .member(.word(id)): (self.id, kind) = (id, .word)
        }
    }

    func makeOccurrence() -> ClauseStructure.SlotOccurrence {
        switch kind {
        case .argument: .argument(id)
        case .phrase: .member(.phrase(id))
        case .word: .member(.word(id))
        }
    }
}
