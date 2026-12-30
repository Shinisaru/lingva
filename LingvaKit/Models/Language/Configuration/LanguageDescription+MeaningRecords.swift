struct DescriptionEventBindingRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case eventID, predicate
    }

    private let eventID: String
    private let predicate: StrictConfigurationRecord<DescriptionEventPredicateRecord>

    init(_ binding: EventMeaning.Binding) {
        eventID = binding.eventID
        predicate = .init(.init(binding.predicate))
    }

    func makeBinding() -> EventMeaning.Binding {
        .init(eventID: eventID, predicate: predicate.value.selection)
    }
}

struct DescriptionExpressionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case argumentPositions, components, id, senses
    }

    private let argumentPositions: [StrictConfigurationRecord<DescriptionExpressionPositionRecord>]
    private let components: [StrictConfigurationRecord<DescriptionExpressionComponentRecord>]
    private let id: String
    private let senses: [StrictConfigurationRecord<DescriptionExpressionSenseRecord>]

    init(_ expression: MultiwordExpression) {
        argumentPositions = expression.argumentPositions.map { .init(.init($0)) }
        components = expression.components.map { .init(.init($0)) }
        id = expression.id
        senses = expression.senses.map { .init(.init($0)) }
    }

    func makeExpression() -> MultiwordExpression {
        .init(id: id, senses: senses.map { $0.value.makeSense() }, components: components.map { $0.value.makeComponent() },
              argumentPositions: argumentPositions.map { $0.value.makePosition() })
    }
}

struct DescriptionExpressionUseRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case arguments, clauseID, components, expressionID, id, senseID
    }

    private let arguments: [StrictConfigurationRecord<DescriptionExpressionArgumentBindingRecord>]
    private let clauseID: String
    private let components: [StrictConfigurationRecord<DescriptionExpressionComponentBindingRecord>]
    private let expressionID: String
    private let id: String
    private let senseID: String

    init(_ use: MultiwordExpression.Use) {
        arguments = use.arguments.map { .init(.init($0)) }
        clauseID = use.clauseID
        components = use.components.map { .init(.init($0)) }
        expressionID = use.expressionID
        id = use.id
        senseID = use.senseID
    }

    func makeUse() -> MultiwordExpression.Use {
        .init(id: id, clauseID: clauseID, expressionID: expressionID, senseID: senseID,
              components: components.map { $0.value.makeBinding() }, arguments: arguments.map { $0.value.makeBinding() })
    }
}

private struct DescriptionEventPredicateRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, senseID, useID, wordID
    }

    enum Kind: String, Codable {
        case expression, word
    }

    let selection: EventMeaning.Predicate

    init(_ selection: EventMeaning.Predicate) {
        self.selection = selection
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .expression:
            try [CodingKeys.senseID, .wordID].forEach { key in
                if fields.contains(key) {
                    throw DecodingError.dataCorruptedError(
                        forKey: key, in: fields, debugDescription: "an expression predicate selects a use by ID"
                    )
                }
            }
            selection = .expression(useID: try fields.decode(String.self, forKey: .useID))
        case .word:
            if fields.contains(.useID) {
                throw DecodingError.dataCorruptedError(forKey: .useID, in: fields, debugDescription: "a word predicate selects a word and sense")
            }
            selection = .word(wordID: try fields.decode(String.self, forKey: .wordID), senseID: try fields.decode(String.self, forKey: .senseID))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch selection {
        case let .expression(useID):
            try fields.encode(Kind.expression, forKey: .kind)
            try fields.encode(useID, forKey: .useID)
        case let .word(wordID, senseID):
            try fields.encode(Kind.word, forKey: .kind)
            try fields.encode(senseID, forKey: .senseID)
            try fields.encode(wordID, forKey: .wordID)
        }
    }
}

private struct DescriptionExpressionArgumentBindingRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case argumentID, positionID
    }

    let argumentID: String
    let positionID: String

    init(_ binding: MultiwordExpression.ArgumentBinding) {
        argumentID = binding.argumentID
        positionID = binding.positionID
    }

    func makeBinding() -> MultiwordExpression.ArgumentBinding {
        .init(positionID: positionID, argumentID: argumentID)
    }
}

private struct DescriptionExpressionComponentBindingRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case componentID, wordID
    }

    let componentID: String
    let wordID: String

    init(_ binding: MultiwordExpression.ComponentBinding) {
        componentID = binding.componentID
        wordID = binding.wordID
    }

    func makeBinding() -> MultiwordExpression.ComponentBinding {
        .init(componentID: componentID, wordID: wordID)
    }
}

private struct DescriptionExpressionComponentRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case entryID, id
    }

    let entryID: String
    let id: String

    init(_ component: MultiwordExpression.Component) {
        entryID = component.entryID
        id = component.id
    }

    func makeComponent() -> MultiwordExpression.Component {
        .init(id: id, entryID: entryID)
    }
}

private struct DescriptionExpressionPositionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, relationID
    }

    let id: String
    let relationID: String?

    init(_ position: MultiwordExpression.ArgumentPosition) {
        id = position.id
        relationID = position.relationID
    }

    func makePosition() -> MultiwordExpression.ArgumentPosition {
        .init(id: id, relationID: relationID)
    }
}

private struct DescriptionExpressionSenseRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case gloss, id
    }

    let gloss: String
    let id: String

    init(_ sense: MultiwordExpression.Sense) {
        gloss = sense.gloss
        id = sense.id
    }

    func makeSense() -> MultiwordExpression.Sense {
        .init(id: id, gloss: gloss)
    }
}
