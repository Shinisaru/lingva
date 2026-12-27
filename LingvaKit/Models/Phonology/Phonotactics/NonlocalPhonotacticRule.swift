/// A forbidden pair or additive preference over an underlying word or supplied root.
public struct NonlocalPhonotacticRule: Codable, Equatable, Identifiable, Sendable {
    public enum Domain: String, Codable, Equatable, Sendable {
        case root, word
    }

    public enum Effect: Codable, Equatable, Sendable {
        case forbidden
        case penalty(Int)
    }

    public enum Order: String, Codable, Equatable, Sendable {
        case either, listed
    }

    public let domain: Domain
    public let effect: Effect
    public let id: String
    public let left: Phoneme.Match
    /// Zero counts adjacent members in the selected domain.
    public let maximumIntervening: Int
    public let minimumIntervening: Int
    public let order: Order
    public let right: Phoneme.Match

    public init(
        id: String, domain: Domain, left: Phoneme.Match, right: Phoneme.Match, order: Order,
        minimumIntervening: Int, maximumIntervening: Int, effect: Effect
    ) throws {
        if id.isEmpty {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: ["id"], reason: "a nonlocal rule needs an ID")
        }
        if minimumIntervening < 0 {
            throw LanguageConfigurationError.invalidField(
                languageID: nil, path: ["minimumIntervening"], reason: "the minimum intervening count must be nonnegative"
            )
        }
        if maximumIntervening < minimumIntervening {
            throw LanguageConfigurationError.invalidField(
                languageID: nil, path: ["maximumIntervening"], reason: "the maximum intervening count must be at least the minimum"
            )
        }
        try effect.validate()
        self.domain = domain
        self.effect = effect
        self.id = id
        self.left = left
        self.maximumIntervening = maximumIntervening
        self.minimumIntervening = minimumIntervening
        self.order = order
        self.right = right
    }
}

public extension NonlocalPhonotacticRule {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        do {
            try self.init(
                id: fields.decode(String.self, forKey: .id), domain: fields.decode(Domain.self, forKey: .domain),
                left: fields.decode(Phoneme.Match.self, forKey: .left), right: fields.decode(Phoneme.Match.self, forKey: .right),
                order: fields.decode(Order.self, forKey: .order), minimumIntervening: fields.decode(Int.self, forKey: .minimumIntervening),
                maximumIntervening: fields.decode(Int.self, forKey: .maximumIntervening), effect: fields.decode(Effect.self, forKey: .effect)
            )
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw DecodingError.dataCorrupted(.init(codingPath: fields.codingPath + FieldName.indexedPath(path), debugDescription: reason))
        }
    }
}

public extension NonlocalPhonotacticRule.Effect {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .forbidden:
            if fields.contains(.weight) {
                throw DecodingError.dataCorruptedError(forKey: .weight, in: fields, debugDescription: "a forbidden pair has no weight")
            }
            self = .forbidden
        case .penalty:
            let weight = try fields.decode(Int.self, forKey: .weight)
            if weight < 1 {
                throw DecodingError.dataCorruptedError(forKey: .weight, in: fields, debugDescription: Self.invalidWeight)
            }
            self = .penalty(weight)
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .forbidden:
            try fields.encode(Kind.forbidden, forKey: .kind)
        case let .penalty(weight):
            if weight < 1 {
                throw EncodingError.invalidValue(
                    weight, .init(codingPath: fields.codingPath + [CodingKeys.weight], debugDescription: Self.invalidWeight)
                )
            }
            try fields.encode(Kind.penalty, forKey: .kind)
            try fields.encode(weight, forKey: .weight)
        }
    }
}

extension Array where Element == NonlocalPhonotacticRule {
    func validateDeclarations(phonemes: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]) throws {
        var ids: Set<NonlocalPhonotacticRule.ID> = []
        try enumerated().forEach { index, rule in
            let path = ["nonlocalRules", String(index)]
            if !ids.insert(rule.id).inserted {
                throw LanguageConfigurationError.invalidField(
                    languageID: nil, path: path + ["id"], reason: "duplicate nonlocal rule ID `\(rule.id)`"
                )
            }
            try [("left", rule.left), ("right", rule.right)].forEach { key, match in
                switch match {
                case let .id(id) where phonemes[id] == nil:
                    throw LanguageConfigurationError.invalidField(
                        languageID: nil, path: path + [key, "value"], reason: "unknown phoneme with id `\(id)`"
                    )
                case let .memberOf(id) where classes[id] == nil:
                    throw LanguageConfigurationError.invalidField(
                        languageID: nil, path: path + [key, "value"], reason: "unknown phoneme class with id `\(id)`"
                    )
                case .feature, .id, .memberOf: break
                }
            }
        }
    }
}

private extension NonlocalPhonotacticRule {
    enum CodingKeys: String, CodingKey {
        case domain, effect, id, left, maximumIntervening, minimumIntervening, order, right
    }
}

private extension NonlocalPhonotacticRule.Effect {
    enum CodingKeys: String, CodingKey {
        case kind, weight
    }

    enum Kind: String, Codable {
        case forbidden, penalty
    }

    static var invalidWeight: String { "a nonlocal penalty weight must be positive" }

    func validate() throws {
        switch self {
        case let .penalty(weight) where weight < 1:
            throw LanguageConfigurationError.invalidField(languageID: nil, path: ["effect", "weight"], reason: Self.invalidWeight)
        case .forbidden, .penalty: break
        }
    }
}
