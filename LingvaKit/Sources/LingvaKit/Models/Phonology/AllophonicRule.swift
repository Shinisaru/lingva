/// All conditions apply to the same occurrence of the target phoneme.
public struct AllophonicRule: Codable, Equatable {
    public enum Condition: Codable, Hashable {
        case firstInOnset
        case immediatelyAfterInSameOnset(phonemeID: Phoneme.ID)
        case inStressedSyllable
    }

    private enum CodingKeys: String, CodingKey {
        case conditions, output, targetPhonemeID
    }

    public let conditions: Set<Condition>
    public let output: Phone
    public let targetPhonemeID: Phoneme.ID

    public init(conditions: Set<Condition>, output: Phone, targetPhonemeID: Phoneme.ID) {
        self.conditions = conditions
        self.output = output
        self.targetPhonemeID = targetPhonemeID
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        var entries = try fields.nestedUnkeyedContainer(forKey: .conditions)
        var conditions: Set<Condition> = []
        while !entries.isAtEnd {
            let entry = try entries.superDecoder()
            let condition = try Condition(from: entry)
            guard conditions.insert(condition).inserted else {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: entry.codingPath, debugDescription: "duplicate allophonic condition"
                ))
            }
        }
        self.init(
            conditions: conditions,
            output: try fields.decode(Phone.self, forKey: .output),
            targetPhonemeID: try fields.decode(Phoneme.ID.self, forKey: .targetPhonemeID)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(conditions.sorted { $0.sortKey < $1.sortKey }, forKey: .conditions)
        try fields.encode(output, forKey: .output)
        try fields.encode(targetPhonemeID, forKey: .targetPhonemeID)
    }
}

public extension AllophonicRule.Condition {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        if kind != .immediatelyAfterInSameOnset && fields.contains(.phonemeID) {
            throw DecodingError.dataCorruptedError(
                forKey: .phonemeID, in: fields, debugDescription: "unexpected phonemeID for \(kind.rawValue)"
            )
        }
        switch kind {
        case .firstInOnset: self = .firstInOnset
        case .immediatelyAfterInSameOnset:
            self = .immediatelyAfterInSameOnset(phonemeID: try fields.decode(Phoneme.ID.self, forKey: .phonemeID))
        case .inStressedSyllable: self = .inStressedSyllable
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        try fields.encodeIfPresent(referencedPhonemeID, forKey: .phonemeID)
    }
}

extension AllophonicRule.Condition {
    var referencedPhonemeID: Phoneme.ID? {
        switch self {
        case .firstInOnset, .inStressedSyllable: nil
        case .immediatelyAfterInSameOnset(let id): id
        }
    }
}

private extension AllophonicRule.Condition {
    enum CodingKeys: String, CodingKey {
        case kind, phonemeID
    }

    enum Kind: String, Codable {
        case firstInOnset, immediatelyAfterInSameOnset, inStressedSyllable
    }

    var kind: Kind {
        switch self {
        case .firstInOnset: .firstInOnset
        case .immediatelyAfterInSameOnset: .immediatelyAfterInSameOnset
        case .inStressedSyllable: .inStressedSyllable
        }
    }

    var sortKey: (String, String) {
        (kind.rawValue, referencedPhonemeID ?? "")
    }
}
