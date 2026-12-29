struct DescriptionParadigmCellRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case availability, formIDs, id, values
    }

    private enum Availability: String, Codable {
        case available, unavailable
    }

    private let availability: Availability
    private let formIDs: [String]
    private let id: String
    private let values: DescriptionLiteralMap<String>

    init(_ cell: WordEntry.ParadigmCell) {
        self.availability = switch cell.availability {
        case .available: .available
        case .unavailable: .unavailable
        }
        self.formIDs = cell.formIDs
        self.id = cell.id
        self.values = DescriptionLiteralMap(cell.values)
    }
}

extension DescriptionParadigmCellRecord {
    func makeCell() -> WordEntry.ParadigmCell {
        .init(id: id, values: values.value, formIDs: formIDs, availability: availability == .available ? .available : .unavailable)
    }
}

struct DescriptionRealizationRuleRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case category, entryIDs, expected, id, value, when
    }

    let id: String

    private let category: String
    private let entryIDs: [String]?
    private let expected: StrictConfigurationRecord<DescriptionRealizationExpectationRecord>
    private let value: String
    private let when: DescriptionLiteralMap<String>

    init(_ rule: WordStructure.RealizationRule) {
        self.id = rule.id
        self.category = rule.category
        self.entryIDs = rule.entryIDs?.sorted()
        self.expected = StrictConfigurationRecord(DescriptionRealizationExpectationRecord(rule.expected))
        self.value = rule.value
        self.when = DescriptionLiteralMap(rule.when)
    }
}

extension DescriptionRealizationRuleRecord {
    static var nonnullOptionalFields: [CodingKeys] { [.entryIDs] }

    func makeRule(entryIDs: Set<String>, at path: [String]) throws -> WordStructure.RealizationRule {
        let restriction = try self.entryIDs.map { ids in
            try ids.enumerated().reduce(into: Set<String>()) { result, item in
                let field = path + ["entryIDs", String(item.offset)]
                if !result.insert(item.element).inserted {
                    throw Grammar.ValidationError(path: field, reason: "duplicate entry ID `\(item.element)`")
                }
                if !entryIDs.contains(item.element) {
                    throw Grammar.ValidationError(path: field, reason: "unknown entry `\(item.element)`")
                }
            }
        }
        return .init(id: id, category: category, value: value, entryIDs: restriction, when: when.value,
                     expected: expected.value.expectation)
    }
}

struct DescriptionRealizationExceptionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case cellID, effect, entryID, formID, id, ruleID
    }

    private enum Effect: String, Codable {
        case additional, replacement
    }

    private let cellID: String
    private let effect: Effect
    private let entryID: String
    private let formID: String
    private let id: String
    private let ruleID: String

    init(_ exception: WordStructure.RealizationException) {
        self.cellID = exception.cellID
        self.effect = switch exception.effect {
        case .additional: .additional
        case .replacement: .replacement
        }
        self.entryID = exception.entryID
        self.formID = exception.formID
        self.id = exception.id
        self.ruleID = exception.ruleID
    }
}

extension DescriptionRealizationExceptionRecord {
    func makeException() -> WordStructure.RealizationException {
        .init(id: id, entryID: entryID, cellID: cellID, formID: formID, ruleID: ruleID,
              effect: effect == .additional ? .additional : .replacement)
    }
}

struct DescriptionDerivationRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case baseEntryID, derivedEntryID
    }

    private let baseEntryID: String
    private let derivedEntryID: String

    init(_ derivation: WordStructure.Derivation) {
        self.baseEntryID = derivation.baseEntryID
        self.derivedEntryID = derivation.derivedEntryID
    }
}

extension DescriptionDerivationRecord {
    func makeDerivation() -> WordStructure.Derivation {
        .init(baseEntryID: baseEntryID, derivedEntryID: derivedEntryID)
    }
}

private struct DescriptionRealizationExpectationRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, morphemeID, phonemeIDs
    }

    private enum Kind: String, Codable {
        case overt, zero
    }

    let expectation: WordStructure.RealizationRule.Expectation

    init(_ expectation: WordStructure.RealizationRule.Expectation) {
        self.expectation = expectation
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .overt:
            let phonemeIDs = try fields.decode([Phoneme.ID].self, forKey: .phonemeIDs)
            if fields.contains(.morphemeID), try fields.decodeNil(forKey: .morphemeID) {
                throw DecodingError.dataCorruptedError(forKey: .morphemeID, in: fields, debugDescription: "morphemeID cannot be null")
            }
            self.expectation = .overt(phonemeIDs: phonemeIDs, morphemeID: try fields.decodeIfPresent(String.self, forKey: .morphemeID))
        case .zero:
            if fields.contains(.phonemeIDs) {
                throw DecodingError.dataCorruptedError(forKey: .phonemeIDs, in: fields,
                                                      debugDescription: "only an overt expectation has phonemeIDs")
            }
            if fields.contains(.morphemeID) {
                throw DecodingError.dataCorruptedError(forKey: .morphemeID, in: fields,
                                                      debugDescription: "only an overt expectation has a morphemeID")
            }
            self.expectation = .zero
        }
    }
}

extension DescriptionRealizationExpectationRecord {
    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch expectation {
        case let .overt(phonemeIDs, morphemeID):
            try fields.encode(Kind.overt, forKey: .kind)
            try fields.encodeIfPresent(morphemeID, forKey: .morphemeID)
            try fields.encode(phonemeIDs, forKey: .phonemeIDs)
        case .zero:
            try fields.encode(Kind.zero, forKey: .kind)
        }
    }
}
