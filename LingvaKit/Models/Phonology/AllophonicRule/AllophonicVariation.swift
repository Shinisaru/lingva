/// One rule licensing an unordered set of phone realizations in a shared context.
public struct AllophonicVariation: Codable, Hashable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case conditions, outputs
    }

    public let conditions: Set<AllophonicRule.Condition>
    public let outputs: Set<Phone>

    private static let outputCountError = "an allophonic variation must license at least two distinct phones"

    public init(conditions: Set<AllophonicRule.Condition>, outputs: Set<Phone>) throws {
        if outputs.count < 2 {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: ["outputs"], reason: Self.outputCountError)
        }
        self.conditions = conditions
        self.outputs = outputs
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder) { _, _ in }
    }

    init(from decoder: Decoder, onReference: @escaping (AllophonicRule.Condition, [CodingKey]) throws -> Void) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        conditions = try fields.decodeUniqueSet(
            of: AllophonicRule.Condition.self, forKey: .conditions, duplicateDescription: "duplicate allophonic condition"
        ) { try AllophonicRule.Condition(from: $0, onReference: onReference) }
        outputs = try fields.decodeUniqueSet(of: Phone.self, forKey: .outputs, duplicateDescription: "duplicate alternative phone")
        if outputs.count < 2 {
            throw DecodingError.dataCorruptedError(forKey: .outputs, in: fields, debugDescription: Self.outputCountError)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(conditions.sortedForEncoding, forKey: .conditions)
        try fields.encode(outputs.sorted { $0.id < $1.id }, forKey: .outputs)
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if outputs != other.outputs { return outputs.map(\.id).sorted().lexicographicallyPrecedes(other.outputs.map(\.id).sorted()) }
        return conditions.precedesForEncoding(other.conditions)
    }
}

/// Preserves authored condition paths until the inventory and the target's literal dictionary key are known.
private struct AuthoredVariation: Decodable {
    let references: [(condition: AllophonicRule.Condition, path: [CodingKey])]
    let rule: AllophonicVariation

    init(from decoder: Decoder) throws {
        var references: [(AllophonicRule.Condition, [CodingKey])] = []
        rule = try AllophonicVariation(from: decoder) { references.append(($0, $1)) }
        self.references = references
    }
}

extension KeyedDecodingContainer {
    func decodeVariations(
        forKey key: Key, inventory: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]
    ) throws -> [Phoneme.ID: Set<AllophonicVariation>] {
        let groups = try decode([Phoneme.ID: [AuthoredVariation]].self, forKey: key)
        return try groups.reduce(into: [:]) { result, group in
            let path = codingPath + [key, FieldName(stringValue: group.key)]
            if inventory[group.key] == nil {
                throw DecodingError.dataCorrupted(.init(codingPath: path, debugDescription: "unknown target phoneme with id `\(group.key)`"))
            }
            if group.value.isEmpty {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: path, debugDescription: LanguageConfigurationError.emptyAllophonicRuleSet.message
                ))
            }
            result[group.key] = try group.value.enumerated().reduce(into: Set<AllophonicVariation>()) { rules, element in
                let (index, declaration) = element
                if !rules.insert(declaration.rule).inserted {
                    throw DecodingError.dataCorrupted(.init(
                        codingPath: path + [FieldName(intValue: index)], debugDescription: "duplicate allophonic variation"
                    ))
                }
                try declaration.references.forEach { condition, referencePath in
                    if let reason = condition.invalidReference(in: inventory, classes: classes) {
                        throw DecodingError.dataCorrupted(.init(codingPath: path + referencePath.dropFirst(path.count), debugDescription: reason))
                    }
                }
            }
        }
    }
}
