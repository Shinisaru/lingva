/// All conditions apply to the same occurrence of the target phoneme.
public struct AllophonicRule: Codable, Hashable {
    public enum Condition: Codable, Hashable {
        /// Matches the first (.start) or last (.end) segment occurrence in the phonological word.
        case atWordEdge(WordEdge)
        case firstInOnset
        case inConstituent(Syllable.Constituent)
        case inStressedSyllable
        case neighbour(Neighbour, matches: PhonemeTest)
    }

    /// The adjacent occurrence in the given direction. Both occurrences must lie in the domain.
    public struct Neighbour: Codable, Hashable {
        public enum Direction: String, Codable, Hashable {
            case next, previous
        }

        public enum Domain: String, Codable, Hashable {
            case sameOnset, samePhonologicalWord, sameSyllable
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
        /// Matches any one of a consonant's primary places of articulation.
        case consonantPrimaryPlace(Consonant.PlaceOfArticulation)
        case id(Phoneme.ID)
        case nasality(Phoneme.Nasality)
    }

    public enum WordEdge: String, Codable, Hashable {
        case end, start
    }

    private enum CodingKeys: String, CodingKey {
        case conditions, output
    }

    public let conditions: Set<Condition>
    public let output: Phone

    public init(conditions: Set<Condition>, output: Phone) {
        self.conditions = conditions
        self.output = output
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, allowingAdditionalKeys: [])
    }

    init(
        from decoder: Decoder, allowingAdditionalKeys: Set<String>,
        inventory: [Phoneme.ID: Phoneme]? = nil
    ) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self, allowingAdditionalKeys: allowingAdditionalKeys)
        self.init(
            conditions: try fields.decodeUniqueSet(
                of: Condition.self, forKey: .conditions, duplicateDescription: "duplicate allophonic condition"
            ) { try Condition(from: $0, inventory: inventory) },
            output: try fields.decode(Phone.self, forKey: .output)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(sortedConditions, forKey: .conditions)
        try fields.encode(output, forKey: .output)
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if output.id != other.output.id { return output.id < other.output.id }
        return sortedConditions.lexicographicallyPrecedes(other.sortedConditions) { $0.sortKey < $1.sortKey }
    }

    private var sortedConditions: [Condition] {
        conditions.sorted { $0.sortKey < $1.sortKey }
    }
}

public extension AllophonicRule.Condition {
    init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil)
    }

    /// Constructs the equivalent neighbour condition for the original onset rule.
    static func immediatelyAfterInSameOnset(phonemeID: Phoneme.ID) -> Self {
        .neighbour(.init(direction: .previous, domain: .sameOnset), matches: .id(phonemeID))
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        switch self {
        case let .atWordEdge(edge):
            try fields.encode(edge, forKey: .edge)
        case .firstInOnset, .inStressedSyllable: break
        case let .inConstituent(constituent):
            try fields.encode(constituent, forKey: .constituent)
        case let .neighbour(neighbour, matches: test):
            try fields.encode(neighbour, forKey: .neighbour)
            try fields.encode(test, forKey: .matches)
        }
    }
}

extension AllophonicRule.Condition {
    fileprivate init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?) throws {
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
        case .atWordEdge:
            try requireOnly([.edge])
            self = .atWordEdge(try fields.decode(AllophonicRule.WordEdge.self, forKey: .edge))
        case .firstInOnset, .inStressedSyllable:
            try requireOnly([])
            self = kind == .firstInOnset ? .firstInOnset : .inStressedSyllable
        case .immediatelyAfterInSameOnset:
            try requireOnly([.phonemeID])
            self = .immediatelyAfterInSameOnset(phonemeID: try fields.decode(Phoneme.ID.self, forKey: .phonemeID))
        case .inConstituent:
            try requireOnly([.constituent])
            self = .inConstituent(try fields.decode(Syllable.Constituent.self, forKey: .constituent))
        case .neighbour:
            try requireOnly([.neighbour, .matches])
            self = .neighbour(
                try fields.decode(AllophonicRule.Neighbour.self, forKey: .neighbour),
                matches: try fields.decode(AllophonicRule.PhonemeTest.self, forKey: .matches)
            )
        }
        if let inventory, let id = referencedPhonemeID, inventory[id] == nil {
            let field: [CodingKey] = kind == .immediatelyAfterInSameOnset
                ? [CodingKeys.phonemeID] : [CodingKeys.matches, FieldName(stringValue: "value")]
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath + field,
                debugDescription: "unknown neighbour phoneme with id `\(id)`"
            ))
        }
    }
}

public extension AllophonicRule.PhonemeTest {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .consonantManner:
            self = .consonantManner(try fields.decode(Consonant.MannerOfArticulation.self, forKey: .value))
        case .consonantPrimaryPlace:
            self = .consonantPrimaryPlace(try fields.decode(Consonant.PlaceOfArticulation.self, forKey: .value))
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
        case .atWordEdge, .firstInOnset, .inConstituent, .inStressedSyllable, .neighbour: nil
        }
    }
}

private extension AllophonicRule.Condition {
    enum CodingKeys: String, CodingKey {
        case constituent, edge, kind, matches, neighbour, phonemeID
    }

    enum Kind: String, Codable {
        case atWordEdge, firstInOnset, immediatelyAfterInSameOnset, inConstituent, inStressedSyllable, neighbour
    }

    var kind: Kind {
        switch self {
        case .atWordEdge: .atWordEdge
        case .firstInOnset: .firstInOnset
        case .inConstituent: .inConstituent
        case .inStressedSyllable: .inStressedSyllable
        case .neighbour: .neighbour
        }
    }

    var sortKey: (String, String, String, String, String) {
        switch self {
        case let .atWordEdge(edge):
            return (kind.rawValue, edge.rawValue, "", "", "")
        case .firstInOnset, .inStressedSyllable:
            return (kind.rawValue, "", "", "", "")
        case let .inConstituent(constituent):
            return (kind.rawValue, constituent.rawValue, "", "", "")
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
        case consonantManner, consonantPrimaryPlace, id, nasality
    }

    var encodedFields: (Kind, String) {
        switch self {
        case let .consonantManner(manner): (.consonantManner, manner.rawValue)
        case let .consonantPrimaryPlace(place): (.consonantPrimaryPlace, place.rawValue)
        case let .id(id): (.id, id)
        case let .nasality(nasality): (.nasality, nasality.rawValue)
        }
    }
}
