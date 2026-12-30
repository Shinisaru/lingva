/// A variety-specific ban on two adjacent underlying phonemes at a constituent boundary.
public struct ForbiddenJuncture: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Hashable, Sendable {
        case codaOnset, nucleusCoda, onsetNucleus
    }

    /// The span of participating syllables starts or ends at the specified edge of the word.
    public enum Scope: String, Codable, Hashable, Sendable {
        case anywhere, wordFinal, wordInitial
    }

    private enum CodingKeys: String, CodingKey {
        case kind, left, right, scope
    }

    public let kind: Kind
    public let left: Phoneme.Match
    public let right: Phoneme.Match
    public let scope: Scope

    public init(kind: Kind, left: Phoneme.Match, right: Phoneme.Match, scope: Scope = .anywhere) {
        self.kind = kind
        self.left = left
        self.right = right
        self.scope = scope
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(kind: fields.decode(Kind.self, forKey: .kind), left: fields.decode(Phoneme.Match.self, forKey: .left),
                      right: fields.decode(Phoneme.Match.self, forKey: .right), scope: fields.decode(Scope.self, forKey: .scope))
    }
}

extension Array where Element == ForbiddenJuncture {
    func validateDeclarations(phonemes: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]) throws {
        var seen: Set<ForbiddenJuncture> = []
        try enumerated().forEach { index, declaration in
            let path = ["forbiddenJunctures", String(index)]
            if !seen.insert(declaration).inserted {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: path, reason: "duplicate forbidden juncture")
            }
            try [("left", declaration.left), ("right", declaration.right)].forEach { key, match in
                let field = path + [key, "value"]
                switch match {
                case let .id(id) where phonemes[id] == nil:
                    throw LanguageConfigurationError.invalidField(languageID: nil, path: field, reason: "unknown phoneme with id `\(id)`")
                case let .memberOf(id) where classes[id] == nil:
                    throw LanguageConfigurationError.invalidField(languageID: nil, path: field, reason: "unknown phoneme class with id `\(id)`")
                case .feature, .id, .memberOf: break
                }
            }
        }
    }
}
