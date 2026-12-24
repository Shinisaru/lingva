/// A primary stress assignment over an already syllabified phonological word.
public enum PrimaryStressRule: Codable, Equatable {
    private enum CodingKeys: String, CodingKey {
        case allowFinal, kind
    }

    private enum Kind: String, Codable {
        case initial, initialIfHeavyOtherwiseSecond
    }

    case initial
    case initialIfHeavyOtherwiseSecond(allowFinal: Bool)

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .initial:
            if fields.contains(.allowFinal) {
                throw DecodingError.dataCorruptedError(forKey: .allowFinal, in: fields, debugDescription: "unexpected allowFinal for initial")
            }
            self = .initial
        case .initialIfHeavyOtherwiseSecond:
            self = .initialIfHeavyOtherwiseSecond(allowFinal: try fields.decode(Bool.self, forKey: .allowFinal))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .initial:
            try fields.encode(Kind.initial, forKey: .kind)
        case let .initialIfHeavyOtherwiseSecond(allowFinal):
            try fields.encode(Kind.initialIfHeavyOtherwiseSecond, forKey: .kind)
            try fields.encode(allowFinal, forKey: .allowFinal)
        }
    }
}

public enum LexicalStressPolicy {
    /// Honor explicit stress annotations. Successful assignment marks the selected syllable primary
    /// and fills every remaining unannotated syllable as unstressed.
    case preserve
    /// Derive primary stress from the variety's rule and mark every other syllable unstressed.
    case replace
}

public enum SyllableWeightCriterion: String, Codable {
    case longVowel, longVowelOrCoda
}
