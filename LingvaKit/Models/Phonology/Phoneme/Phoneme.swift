import Foundation

public struct Phoneme: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: Codable, Equatable, Sendable {
        case consonant(Consonant)
        case vowel(Vowel)
    }

    /// Selects an inventory member by identity, description, or class membership.
    public enum Match: Codable, Hashable, Sendable {
        case feature(Test)
        case id(Phoneme.ID)
        case memberOf(PhonemeClass.ID)
    }

    public enum Nasality: String, Codable, Sendable {
        case oral, nasal
        /// The inventory leaves the segment's overall nasality unspecified.
        case unspecified
    }

    public enum Phonation: String, Codable, Sendable {
        case voiceless, modal, breathy, creaky
        /// The inventory leaves the segment's overall phonation unspecified.
        case unspecified
    }

    public enum SegmentalQuantity: String, Codable, Sendable {
        /// The inventory makes no length assertion about this segment.
        case unmarked
        case short, long, overlong
    }

    /// A comparison with one property of the phoneme's inventory description.
    public enum Test: Codable, Hashable, Sendable {
        case consonant(Consonant.Test)
        case isConsonant
        case isVowel
        case nasality(Nasality)
        case phonation(Phonation)
        case quantity(SegmentalQuantity)
        case vowel(Vowel.Test)
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, phonation, nasality, quantity
    }

    public let id: String
    public let kind: Kind
    public let nasality: Nasality
    public let phonation: Phonation
    public let quantity: SegmentalQuantity

    public init(id: String, kind: Kind, phonation: Phonation, nasality: Nasality, quantity: SegmentalQuantity) {
        self.id = id
        self.kind = kind
        self.phonation = phonation
        self.nasality = nasality
        self.quantity = quantity
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.init(
            id: try fields.decode(String.self, forKey: .id),
            kind: try fields.decode(Kind.self, forKey: .kind),
            phonation: try fields.decode(Phonation.self, forKey: .phonation),
            nasality: try fields.decode(Nasality.self, forKey: .nasality),
            quantity: try fields.decode(SegmentalQuantity.self, forKey: .quantity)
        )
        if let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 10 {
            if nasality == .unspecified {
                throw DecodingError.dataCorruptedError(
                    forKey: .nasality, in: fields, debugDescription: "unspecified nasality requires configuration schema version 10 or later"
                )
            }
            if phonation == .unspecified {
                throw DecodingError.dataCorruptedError(
                    forKey: .phonation, in: fields, debugDescription: "unspecified phonation requires configuration schema version 10 or later"
                )
            }
        }
    }

    public static func == (lhs: Phoneme, rhs: Phoneme) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    func hasSameDescription(as other: Phoneme) -> Bool {
        id == other.id && kind == other.kind && nasality == other.nasality
            && phonation == other.phonation && quantity == other.quantity
    }
}

public extension Phoneme.Kind {
    private enum CodingKeys: String, CodingKey {
        case consonant, vowel
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        guard fields.allKeys.count == 1, let key = fields.allKeys.first else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath,
                debugDescription: "phoneme kind must contain exactly one of consonant or vowel"
            ))
        }
        switch key {
        case .consonant:
            self = .consonant(try fields.decode(Consonant.self, forKey: key))
        case .vowel:
            self = .vowel(try fields.decode(Vowel.self, forKey: key))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .consonant(let consonant):
            try fields.encode(consonant, forKey: .consonant)
        case .vowel(let vowel):
            try fields.encode(vowel, forKey: .vowel)
        }
    }
}
