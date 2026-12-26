/// Scans away from a target, crossing transparent occurrences to find the nearest eligible trigger.
public struct SegmentSearch: Codable, Hashable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case blockers, direction, domain, eligible, transparent
    }

    public let blockers: Set<Phoneme.Match>
    public let direction: AllophonicRule.Neighbour.Direction
    public let domain: AllophonicRule.Neighbour.Domain
    public let eligible: Phoneme.Match
    public let transparent: Set<Phoneme.Match>

    public init(
        direction: AllophonicRule.Neighbour.Direction, domain: AllophonicRule.Neighbour.Domain,
        eligible: Phoneme.Match, transparent: Set<Phoneme.Match>, blockers: Set<Phoneme.Match>
    ) {
        self.blockers = blockers
        self.direction = direction
        self.domain = domain
        self.eligible = eligible
        self.transparent = transparent
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, onReference: { _, _ in })
    }

    init(from decoder: Decoder, onReference: @escaping (Phoneme.Match, [CodingKey]) -> Void) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        func decodeMatch(_ item: Decoder) throws -> Phoneme.Match {
            let match = try Phoneme.Match(from: item)
            onReference(match, item.codingPath + [FieldName(stringValue: "value")])
            return match
        }
        try self.init(
            direction: fields.decode(AllophonicRule.Neighbour.Direction.self, forKey: .direction),
            domain: fields.decode(AllophonicRule.Neighbour.Domain.self, forKey: .domain),
            eligible: decodeMatch(fields.superDecoder(forKey: .eligible)),
            transparent: fields.decodeUniqueSet(of: Phoneme.Match.self, forKey: .transparent, using: decodeMatch),
            blockers: fields.decodeUniqueSet(of: Phoneme.Match.self, forKey: .blockers, using: decodeMatch)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(orderedBlockers, forKey: .blockers)
        try fields.encode(direction, forKey: .direction)
        try fields.encode(domain, forKey: .domain)
        try fields.encode(eligible, forKey: .eligible)
        try fields.encode(orderedTransparent, forKey: .transparent)
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if direction != other.direction { return direction.rawValue < other.direction.rawValue }
        if domain != other.domain { return domain.rawValue < other.domain.rawValue }
        if eligible != other.eligible { return eligible.sortKey < other.eligible.sortKey }
        if blockers != other.blockers {
            return orderedBlockers.lexicographicallyPrecedes(other.orderedBlockers) { $0.sortKey < $1.sortKey }
        }
        return orderedTransparent.lexicographicallyPrecedes(other.orderedTransparent) { $0.sortKey < $1.sortKey }
    }

    func visitMatchers(_ visit: (Phoneme.Match, [String]) throws -> Void) rethrows {
        try visit(eligible, ["eligible", "value"])
        try orderedBlockers.enumerated().forEach { try visit($1, ["blockers", String($0), "value"]) }
        try orderedTransparent.enumerated().forEach { try visit($1, ["transparent", String($0), "value"]) }
    }

    private var orderedBlockers: [Phoneme.Match] { blockers.sorted { $0.sortKey < $1.sortKey } }

    private var orderedTransparent: [Phoneme.Match] { transparent.sorted { $0.sortKey < $1.sortKey } }
}
