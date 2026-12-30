/// An ordinary allophonic rule targeting every member of an inventory class.
public struct ClassAllophonicRule: Codable, Hashable {
    public enum Output: Codable, Hashable {
        case byMember([Phoneme.ID: Phone])
        case fixed(Phone)
    }

    private enum CodingKeys: String, CodingKey {
        case conditions, output
    }

    public let conditions: Set<AllophonicRule.Condition>
    public let output: Output

    public init(conditions: Set<AllophonicRule.Condition>, output: Output) {
        self.conditions = conditions
        self.output = output
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil, classes: nil)
    }

    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]?) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.init(
            conditions: try fields.decodeUniqueSet(
                of: AllophonicRule.Condition.self, forKey: .conditions, duplicateDescription: "duplicate allophonic condition"
            ) { try AllophonicRule.Condition(from: $0, inventory: inventory, classes: classes) },
            output: try fields.decode(Output.self, forKey: .output)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(conditions.sortedForEncoding, forKey: .conditions)
        try fields.encode(output, forKey: .output)
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if output != other.output { return output.sortKey.lexicographicallyPrecedes(other.output.sortKey) }
        return conditions.precedesForEncoding(other.conditions)
    }
}

public extension ClassAllophonicRule.Output {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        guard fields.allKeys.count == 1, let key = fields.allKeys.first else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath, debugDescription: "class rule output must contain exactly one of byMember or fixed"
            ))
        }
        switch key {
        case .byMember: self = .byMember(try fields.decode([Phoneme.ID: Phone].self, forKey: key))
        case .fixed: self = .fixed(try fields.decode(Phone.self, forKey: key))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .byMember(phones): try fields.encode(phones, forKey: .byMember)
        case let .fixed(phone): try fields.encode(phone, forKey: .fixed)
        }
    }
}

private extension ClassAllophonicRule.Output {
    enum CodingKeys: String, CodingKey {
        case byMember, fixed
    }

    var sortKey: [String] {
        switch self {
        case let .byMember(phones):
            [CodingKeys.byMember.rawValue] + phones.sorted { $0.key < $1.key }.flatMap { [$0.key, $0.value.id] }
        case let .fixed(phone): [CodingKeys.fixed.rawValue, phone.id]
        }
    }
}
