/// All conditions apply to the same occurrence of the target phoneme.
public struct AllophonicRule: Codable, Hashable {
    public enum Condition: Codable, Hashable {
        /// Matches the first (.start) or last (.end) segment occurrence in the phonological word.
        case atWordEdge(WordEdge)
        case firstInOnset
        case inConstituent(Syllable.Constituent)
        case inStressedSyllable
        case neighbour(Neighbour, matches: NeighbourMatch)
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

    public enum NeighbourMatch: Codable, Hashable {
        case feature(Phoneme.Test)
        case id(Phoneme.ID)
        case memberOf(PhonemeClass.ID)
    }

    @available(*, deprecated, renamed: "NeighbourMatch")
    public typealias PhonemeTest = NeighbourMatch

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
        inventory: [Phoneme.ID: Phoneme]? = nil, classes: [PhonemeClass.ID: PhonemeClass]? = nil
    ) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self, allowingAdditionalKeys: allowingAdditionalKeys)
        self.init(
            conditions: try fields.decodeUniqueSet(
                of: Condition.self, forKey: .conditions, duplicateDescription: "duplicate allophonic condition"
            ) { try Condition(from: $0, inventory: inventory, classes: classes) },
            output: try fields.decode(Phone.self, forKey: .output)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(conditions.sortedForEncoding, forKey: .conditions)
        try fields.encode(output, forKey: .output)
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if output.id != other.output.id { return output.id < other.output.id }
        return conditions.precedesForEncoding(other.conditions)
    }

    var requiresClassSchema: Bool {
        conditions.contains { condition in
            switch condition {
            case let .neighbour(_, matches: match): match.requiresClassSchema
            default: false
            }
        }
    }
}

public extension AllophonicRule.Condition {
    init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil, classes: nil)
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
    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]?) throws {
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
                matches: try fields.decode(AllophonicRule.NeighbourMatch.self, forKey: .matches)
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
        if let classes, let id = referencedClassID, classes[id] == nil {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath + [CodingKeys.matches, FieldName(stringValue: "value")],
                debugDescription: "unknown neighbour phoneme class with id `\(id)`"
            ))
        }
    }
}

public extension AllophonicRule.NeighbourMatch {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        if (kind == .memberOf || kind == .feature), let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 5 {
            throw DecodingError.dataCorruptedError(
                forKey: .kind, in: fields, debugDescription: "this neighbour match requires configuration schema version 5 or later"
            )
        }
        switch kind {
        case .consonantManner, .consonantPrimaryPlace, .nasality: self = .feature(try Phoneme.Test(from: decoder))
        case .feature: self = .feature(try fields.decode(Phoneme.Test.self, forKey: .value))
        case .id: self = .id(try fields.decode(Phoneme.ID.self, forKey: .value))
        case .memberOf: self = .memberOf(try fields.decode(PhonemeClass.ID.self, forKey: .value))
        }
    }

    @available(*, deprecated, message: "Use .feature(.consonantManner(value))")
    static func consonantManner(_ value: Consonant.MannerOfArticulation) -> Self {
        .feature(.consonantManner(value))
    }

    @available(*, deprecated, message: "Use .feature(.consonantPrimaryPlace(value))")
    static func consonantPrimaryPlace(_ value: Consonant.PlaceOfArticulation) -> Self {
        .feature(.consonantPrimaryPlace(value))
    }

    @available(*, deprecated, message: "Use .feature(.nasality(value))")
    static func nasality(_ value: Phoneme.Nasality) -> Self {
        .feature(.nasality(value))
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .feature(test) where !requiresClassSchema:
            try test.encode(to: encoder)
        case let .feature(test):
            try fields.encode(Kind.feature, forKey: .kind)
            try fields.encode(test, forKey: .value)
        case let .id(id):
            try fields.encode(Kind.id, forKey: .kind)
            try fields.encode(id, forKey: .value)
        case let .memberOf(id):
            try fields.encode(Kind.memberOf, forKey: .kind)
            try fields.encode(id, forKey: .value)
        }
    }
}

extension AllophonicRule.Condition {
    var referencedClassID: PhonemeClass.ID? {
        switch self {
        case let .neighbour(_, matches: .memberOf(id)): id
        default: nil
        }
    }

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

    var sortKey: (String, String, String, String, String, String) {
        switch self {
        case let .atWordEdge(edge):
            return (kind.rawValue, edge.rawValue, "", "", "", "")
        case .firstInOnset, .inStressedSyllable:
            return (kind.rawValue, "", "", "", "", "")
        case let .inConstituent(constituent):
            return (kind.rawValue, constituent.rawValue, "", "", "", "")
        case let .neighbour(neighbour, matches: test):
            let (testKind, value, position) = test.sortKey
            return (kind.rawValue, neighbour.direction.rawValue, neighbour.domain.rawValue, testKind, value, position)
        }
    }
}

extension AllophonicRule.NeighbourMatch {
    func matches(_ phoneme: Phoneme, classes: [PhonemeClass.ID: PhonemeClass]) -> Bool {
        switch self {
        case let .feature(test): test.matches(phoneme)
        case let .id(id): phoneme.id == id
        case let .memberOf(id): classes[id]?.contains(phoneme) == true
        }
    }

    fileprivate var requiresClassSchema: Bool {
        switch self {
        case .feature(.consonantManner), .feature(.consonantPrimaryPlace), .feature(.nasality), .id: false
        case .feature, .memberOf: true
        }
    }

    fileprivate var sortKey: (String, String, String) {
        switch self {
        case let .feature(test): test.sortKey
        case let .id(id): (Kind.id.rawValue, id, "")
        case let .memberOf(id): (Kind.memberOf.rawValue, id, "")
        }
    }
}

private extension AllophonicRule.NeighbourMatch {
    enum CodingKeys: String, CodingKey {
        case kind, value
    }

    enum Kind: String, Codable {
        case consonantManner, consonantPrimaryPlace, feature, id, memberOf, nasality
    }
}

extension Set where Element == AllophonicRule.Condition {
    func precedesForEncoding(_ other: Self) -> Bool {
        sortedForEncoding.lexicographicallyPrecedes(other.sortedForEncoding) { $0.sortKey < $1.sortKey }
    }

    var sortedForEncoding: [Element] {
        sorted { $0.sortKey < $1.sortKey }
    }
}
