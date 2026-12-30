/// Selects a phone for the first segment of a morpheme after a specific morpheme.
public struct GrammaticalPhoneRule: Codable, Equatable, Identifiable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case convertedPrecedingMorphemeID = "precedingMorphemeId"
        case id, output, precedingMorphemeID, target
    }

    public let id: String
    public let output: Phone
    public let precedingMorphemeID: String
    public let target: Phoneme.Match

    public init(id: String, output: Phone, precedingMorphemeID: String, target: Phoneme.Match) {
        self.id = id
        self.output = output
        self.precedingMorphemeID = precedingMorphemeID
        self.target = target
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let precedingMorphemeKey: CodingKeys
        if fields.contains(.convertedPrecedingMorphemeID) {
            if decoder.userInfo[.languageConfigurationVersion] != nil || fields.contains(.precedingMorphemeID) {
                throw DecodingError.dataCorruptedError(forKey: .convertedPrecedingMorphemeID, in: fields,
                                                       debugDescription: "unexpected precedingMorphemeId field")
            }
            precedingMorphemeKey = .convertedPrecedingMorphemeID
        } else {
            precedingMorphemeKey = .precedingMorphemeID
        }
        try self.init(id: fields.decode(String.self, forKey: .id), output: fields.decode(Phone.self, forKey: .output),
                      precedingMorphemeID: fields.decode(String.self, forKey: precedingMorphemeKey),
                      target: fields.decode(Phoneme.Match.self, forKey: .target))
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(output, forKey: .output)
        try fields.encode(precedingMorphemeID, forKey: .precedingMorphemeID)
        try fields.encode(target, forKey: .target)
    }
}

extension Array where Element == GrammaticalPhoneRule {
    func validateDeclarations(phonemes: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]) throws {
        var ids: Set<GrammaticalPhoneRule.ID> = []
        try enumerated().forEach { index, rule in
            let path = ["grammaticalRules", String(index)]
            func invalid(_ tail: [String], _ reason: String) -> LanguageConfigurationError {
                .invalidField(languageID: nil, path: path + tail, reason: reason)
            }
            if rule.id.isEmpty { throw invalid(["id"], "empty grammatical phone rule ID") }
            if !ids.insert(rule.id).inserted { throw invalid(["id"], "duplicate grammatical phone rule ID `\(rule.id)`") }
            if rule.precedingMorphemeID.isEmpty { throw invalid(["precedingMorphemeID"], "empty preceding morpheme ID") }
            switch rule.target {
            case let .id(id) where phonemes[id] == nil:
                throw invalid(["target", "value"], "unknown phoneme with id `\(id)`")
            case let .memberOf(id) where classes[id] == nil:
                throw invalid(["target", "value"], "unknown phoneme class with id `\(id)`")
            case .id, .memberOf, .feature: break
            }
        }
    }
}
