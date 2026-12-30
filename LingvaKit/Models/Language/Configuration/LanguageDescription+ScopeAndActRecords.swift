struct DescriptionScopeBindingRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case eventID, scope
    }

    private let eventID: String
    private let scope: StrictConfigurationRecord<DescriptionScopeSelectionRecord>

    init(_ binding: MeaningScope.Binding) {
        eventID = binding.eventID
        scope = .init(.init(binding.scope))
    }

    func makeBinding() -> MeaningScope.Binding {
        .init(eventID: eventID, scope: scope.value.selection)
    }
}

struct DescriptionSpeechActRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case clauseID, primary
    }

    private let clauseID: String
    private let primary: String

    init(_ assignment: SpeechAct.Assignment) {
        clauseID = assignment.clauseID
        primary = assignment.primary.rawValue
    }

    func makeAssignment() -> SpeechAct.Assignment {
        .init(clauseID: clauseID, primary: .init(rawValue: primary))
    }
}

private struct DescriptionScopeAnalysisRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case operators, root
    }

    let operators: [StrictConfigurationRecord<DescriptionScopeOperatorRecord>]
    let root: StrictConfigurationRecord<DescriptionScopeOperandRecord>

    init(_ analysis: MeaningScope.Analysis) {
        operators = analysis.operators.map { .init(.init($0)) }
        root = .init(.init(analysis.root))
    }

    func makeAnalysis() -> MeaningScope.Analysis {
        .init(root: root.value.makeOperand(), operators: operators.map { $0.value.makeOperator() })
    }
}

private struct DescriptionScopeOperandRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, kind
    }

    enum Kind: String, Codable {
        case event, operation
    }

    let id: String
    let kind: Kind

    init(_ operand: MeaningScope.Operand) {
        switch operand {
        case let .event(id): (self.id, kind) = (id, .event)
        case let .operation(id): (self.id, kind) = (id, .operation)
        }
    }

    func makeOperand() -> MeaningScope.Operand {
        switch kind {
        case .event: .event(id)
        case .operation: .operation(id)
        }
    }
}

private struct DescriptionScopeOperatorRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, kind, operand
    }

    enum Kind: String, Codable {
        case negation, obligation
    }

    let id: String
    let kind: Kind
    let operand: StrictConfigurationRecord<DescriptionScopeOperandRecord>?

    init(_ operation: MeaningScope.Operator) {
        id = operation.id
        switch operation.kind {
        case .negation: kind = .negation
        case .obligation: kind = .obligation
        }
        operand = operation.operand.map { .init(.init($0)) }
    }

    func makeOperator() -> MeaningScope.Operator {
        let operatorKind: MeaningScope.Kind = switch kind {
        case .negation: .negation
        case .obligation: .obligation
        }
        return .init(id: id, kind: operatorKind, operand: operand?.value.makeOperand())
    }
}

private struct DescriptionScopeSelectionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case analyses, kind
    }

    enum Kind: String, Codable {
        case analyses, unspecified
    }

    let selection: MeaningScope.Selection

    init(_ selection: MeaningScope.Selection) {
        self.selection = selection
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .analyses:
            let analyses = try fields.decode([StrictConfigurationRecord<DescriptionScopeAnalysisRecord>].self, forKey: .analyses)
            selection = .analyses(analyses.map { $0.value.makeAnalysis() })
        case .unspecified:
            if fields.contains(.analyses) {
                throw DecodingError.dataCorruptedError(
                    forKey: .analyses, in: fields, debugDescription: "unspecified scope has no analyses"
                )
            }
            selection = .unspecified
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch selection {
        case let .analyses(analyses):
            try fields.encode(Kind.analyses, forKey: .kind)
            try fields.encode(analyses.map { StrictConfigurationRecord(DescriptionScopeAnalysisRecord($0)) }, forKey: .analyses)
        case .unspecified:
            try fields.encode(Kind.unspecified, forKey: .kind)
        }
    }
}
