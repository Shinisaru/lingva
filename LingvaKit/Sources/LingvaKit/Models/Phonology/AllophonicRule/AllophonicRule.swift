/// All conditions apply to the same occurrence of the target phoneme.
public struct AllophonicRule: Codable, Hashable, Sendable {
    public enum Condition: Codable, Hashable, Sendable {
        /// Matches the first (.start) or last (.end) segment occurrence in the phonological word.
        case atWordEdge(WordEdge)
        case firstInOnset
        case inConstituent(Syllable.Constituent)
        case inStressedSyllable
        case neighbour(Neighbour, matches: NeighbourMatch)
        case stress(StressLevel)
    }

    /// The adjacent occurrence in the given direction. Both occurrences must lie in the domain.
    public struct Neighbour: Codable, Hashable, Sendable {
        public enum Direction: String, Codable, Hashable, Sendable {
            case next, previous
        }

        public enum Domain: String, Codable, Hashable, Sendable {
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

    public typealias NeighbourMatch = Phoneme.Match

    @available(*, deprecated, renamed: "NeighbourMatch")
    public typealias PhonemeTest = NeighbourMatch

    /// A concrete syllable stress that can condition a rule.
    public enum StressLevel: String, CaseIterable, Codable, Hashable, Sendable {
        case primary, secondary, unstressed
    }

    public enum WordEdge: String, Codable, Hashable, Sendable {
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
        case let .stress(level):
            try fields.encode(level, forKey: .stress)
        }
    }
}

extension AllophonicRule.Condition {
    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]?) throws {
        try self.init(from: decoder) { condition, path in
            if let reason = condition.invalidReference(in: inventory, classes: classes) {
                throw DecodingError.dataCorrupted(.init(codingPath: path, debugDescription: reason))
            }
        }
    }

    init(from decoder: Decoder, onReference: (Self, [CodingKey]) throws -> Void) throws {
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
        case .stress:
            if let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 8 {
                throw DecodingError.dataCorruptedError(
                    forKey: .kind, in: fields, debugDescription: "exact stress requires configuration schema version 8 or later"
                )
            }
            try requireOnly([.stress])
            self = .stress(try fields.decode(AllophonicRule.StressLevel.self, forKey: .stress))
        }
        if referencedPhonemeID != nil || referencedClassID != nil {
            let field: [CodingKey] = kind == .immediatelyAfterInSameOnset
                ? [CodingKeys.phonemeID] : [CodingKeys.matches, FieldName(stringValue: "value")]
            try onReference(self, decoder.codingPath + field)
        }
    }
}

extension AllophonicRule.Condition {
    func invalidReference(in inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]?) -> String? {
        if let inventory, let id = referencedPhonemeID, inventory[id] == nil {
            return "unknown neighbour phoneme with id `\(id)`"
        }
        if let classes, let id = referencedClassID, classes[id] == nil {
            return "unknown neighbour phoneme class with id `\(id)`"
        }
        return nil
    }

    var referencedClassID: PhonemeClass.ID? {
        switch self {
        case let .neighbour(_, matches: .memberOf(id)): id
        default: nil
        }
    }

    var referencedPhonemeID: Phoneme.ID? {
        switch self {
        case let .neighbour(_, matches: .id(id)): id
        case .atWordEdge, .firstInOnset, .inConstituent, .inStressedSyllable, .neighbour, .stress: nil
        }
    }

    var testsExactStress: Bool {
        switch self {
        case .stress: true
        default: false
        }
    }
}

private extension AllophonicRule.Condition {
    enum CodingKeys: String, CodingKey {
        case constituent, edge, kind, matches, neighbour, phonemeID, stress
    }

    enum Kind: String, Codable {
        case atWordEdge, firstInOnset, immediatelyAfterInSameOnset, inConstituent, inStressedSyllable, neighbour, stress
    }

    var kind: Kind {
        switch self {
        case .atWordEdge: .atWordEdge
        case .firstInOnset: .firstInOnset
        case .inConstituent: .inConstituent
        case .inStressedSyllable: .inStressedSyllable
        case .neighbour: .neighbour
        case .stress: .stress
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
        case let .stress(level):
            return (kind.rawValue, level.rawValue, "", "", "", "")
        }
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
