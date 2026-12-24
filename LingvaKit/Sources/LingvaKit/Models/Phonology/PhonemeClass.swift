/// A variety-local set of phonemes satisfying all of the authored feature tests.
public struct PhonemeClass: Codable, Equatable, Identifiable {
    private enum CodingKeys: String, CodingKey {
        case id, predicates
    }

    public let id: String
    public let predicates: Set<Phoneme.Test>

    public init(id: String, predicates: Set<Phoneme.Test>) {
        self.id = id
        self.predicates = predicates
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(
            id: fields.decode(String.self, forKey: .id),
            predicates: fields.decodeUniqueSet(of: Phoneme.Test.self, forKey: .predicates, duplicateDescription: "duplicate phoneme class predicate")
        )
    }

    /// An empty conjunction includes every phoneme in the inventory.
    public func contains(_ phoneme: Phoneme) -> Bool {
        predicates.allSatisfy { $0.matches(phoneme) }
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(predicates.sorted { $0.sortKey < $1.sortKey }, forKey: .predicates)
    }
}
