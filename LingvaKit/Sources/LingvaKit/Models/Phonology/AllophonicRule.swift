/// All conditions apply to the same occurrence of the target phoneme.
public struct AllophonicRule: Codable, Equatable {
    public enum Condition: Codable, Hashable {
        case firstInOnset
        case inStressedSyllable
        case neighbour(Neighbour, matches: PhonemeTest)
    }

    /// The adjacent occurrence in the given direction. Both occurrences must lie in the domain.
    public struct Neighbour: Codable, Hashable {
        public enum Direction: String, Codable, Hashable {
            case next, previous
        }

        public enum Domain: String, Codable, Hashable {
            case sameOnset, sameSyllable
        }

        private enum CodingKeys: String, CodingKey {
            case direction, domain
        }

        public let direction: Direction
        public let domain: Domain

        public init(direction: Direction, domain: Domain) {
            self.direction = direction
            self.domain = domain
        }

        public init(from decoder: Decoder) throws {
            let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
            self.init(
                direction: try fields.decode(Direction.self, forKey: .direction),
                domain: try fields.decode(Domain.self, forKey: .domain)
            )
        }
    }

    public enum PhonemeTest: Codable, Hashable {
        case consonantManner(Consonant.MannerOfArticulation)
        case id(Phoneme.ID)
        case nasality(Phoneme.Nasality)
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
            if !conditions.insert(condition).inserted {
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
        func requireOnly(_ payload: Set<CodingKeys>) throws {
            if let unexpected = fields.allKeys.first(where: { $0 != .kind && !payload.contains($0) }) {
                throw DecodingError.dataCorruptedError(
                    forKey: unexpected, in: fields,
                    debugDescription: "unexpected \(unexpected.stringValue) for \(kind.rawValue)"
                )
            }
        }

        switch kind {
        case .firstInOnset, .inStressedSyllable:
            try requireOnly([])
            self = kind == .firstInOnset ? .firstInOnset : .inStressedSyllable
        case .immediatelyAfterInSameOnset:
            try requireOnly([.phonemeID])
            self = .immediatelyAfterInSameOnset(phonemeID: try fields.decode(Phoneme.ID.self, forKey: .phonemeID))
        case .neighbour:
            try requireOnly([.neighbour, .matches])
            self = .neighbour(
                try fields.decode(AllophonicRule.Neighbour.self, forKey: .neighbour),
                matches: try fields.decode(AllophonicRule.PhonemeTest.self, forKey: .matches)
            )
        }
    }

    /// Constructs the equivalent neighbour condition for the original onset rule.
    static func immediatelyAfterInSameOnset(phonemeID: Phoneme.ID) -> Self {
        .neighbour(.init(direction: .previous, domain: .sameOnset), matches: .id(phonemeID))
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        switch self {
        case .firstInOnset, .inStressedSyllable: break
        case let .neighbour(neighbour, matches: test):
            try fields.encode(neighbour, forKey: .neighbour)
            try fields.encode(test, forKey: .matches)
        }
    }
}

public extension AllophonicRule.PhonemeTest {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .consonantManner:
            self = .consonantManner(try fields.decode(Consonant.MannerOfArticulation.self, forKey: .value))
        case .id:
            self = .id(try fields.decode(Phoneme.ID.self, forKey: .value))
        case .nasality:
            self = .nasality(try fields.decode(Phoneme.Nasality.self, forKey: .value))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        let (kind, value) = encodedFields
        try fields.encode(kind, forKey: .kind)
        try fields.encode(value, forKey: .value)
    }
}

extension AllophonicRule.Condition {
    var referencedPhonemeID: Phoneme.ID? {
        switch self {
        case let .neighbour(_, matches: .id(id)): id
        case .firstInOnset, .inStressedSyllable, .neighbour: nil
        }
    }
}

private extension AllophonicRule.Condition {
    enum CodingKeys: String, CodingKey {
        case kind, matches, neighbour, phonemeID
    }

    enum Kind: String, Codable {
        case firstInOnset, immediatelyAfterInSameOnset, inStressedSyllable, neighbour
    }

    var kind: Kind {
        switch self {
        case .firstInOnset: .firstInOnset
        case .inStressedSyllable: .inStressedSyllable
        case .neighbour: .neighbour
        }
    }

    var sortKey: (String, String, String, String, String) {
        switch self {
        case .firstInOnset, .inStressedSyllable:
            return (kind.rawValue, "", "", "", "")
        case let .neighbour(neighbour, matches: test):
            let (testKind, value) = test.encodedFields
            return (kind.rawValue, neighbour.direction.rawValue, neighbour.domain.rawValue, testKind.rawValue, value)
        }
    }
}

private extension AllophonicRule.PhonemeTest {
    enum CodingKeys: String, CodingKey {
        case kind, value
    }

    enum Kind: String, Codable {
        case consonantManner, id, nasality
    }

    var encodedFields: (Kind, String) {
        switch self {
        case let .consonantManner(manner): (.consonantManner, manner.rawValue)
        case let .id(id): (.id, id)
        case let .nasality(nasality): (.nasality, nasality.rawValue)
        }
    }
}
