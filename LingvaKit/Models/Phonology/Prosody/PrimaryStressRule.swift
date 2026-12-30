/// A primary stress assignment over an already syllabified phonological word.
public enum PrimaryStressRule: Codable, Equatable {
    public enum Edge: String, Codable {
        case end, start
    }

    /// A declaration of what makes a syllable heavy in a weight-sensitive window.
    public enum Weight: Codable, Equatable {
        case longVowel
        case longVowelOrMatchingCoda(Set<Phoneme.Match>)
        case matchingCoda(Set<Phoneme.Match>)
    }

    case fixed(edge: Edge, offset: Int)
    case initial
    case initialIfHeavyOtherwiseSecond(allowFinal: Bool)
    /// Scan from the given edge for the first heavy syllable, using the fallback if none is heavy.
    case weightSensitive(edge: Edge, window: Int, fallbackOffset: Int, weight: Weight)
}

public extension PrimaryStressRule {
    init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil, classes: [:])
    }

    func encode(to encoder: Encoder) throws {
        if let (key, reason) = parameterIssue {
            throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath + [key], debugDescription: reason))
        }
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .fixed(edge, offset):
            try fields.encode(Kind.fixed, forKey: .kind)
            try fields.encode(edge, forKey: .edge)
            try fields.encode(offset, forKey: .offset)
        case .initial:
            try fields.encode(Kind.initial, forKey: .kind)
        case let .initialIfHeavyOtherwiseSecond(allowFinal):
            try fields.encode(Kind.initialIfHeavyOtherwiseSecond, forKey: .kind)
            try fields.encode(allowFinal, forKey: .allowFinal)
        case let .weightSensitive(edge, window, fallbackOffset, weight):
            try fields.encode(Kind.weightSensitive, forKey: .kind)
            try fields.encode(edge, forKey: .edge)
            try fields.encode(fallbackOffset, forKey: .fallbackOffset)
            try fields.encode(weight, forKey: .weight)
            try fields.encode(window, forKey: .window)
        }
    }
}

extension PrimaryStressRule {
    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        let allowedKeys: Set<CodingKeys> = switch kind {
        case .fixed: [.edge, .kind, .offset]
        case .initial: [.kind]
        case .initialIfHeavyOtherwiseSecond: [.allowFinal, .kind]
        case .weightSensitive: [.edge, .fallbackOffset, .kind, .weight, .window]
        }
        if let key = fields.allKeys.filter({ !allowedKeys.contains($0) }).min(by: { $0.rawValue < $1.rawValue }) {
            throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: "unexpected \(key.rawValue) for \(kind.rawValue)")
        }
        if (kind == .fixed || kind == .weightSensitive),
           let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 18 {
            throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "this stress rule requires configuration schema version 18")
        }

        switch kind {
        case .fixed:
            self = try .fixed(edge: fields.decode(Edge.self, forKey: .edge), offset: fields.decode(Int.self, forKey: .offset))
        case .initial:
            self = .initial
        case .initialIfHeavyOtherwiseSecond:
            self = try .initialIfHeavyOtherwiseSecond(allowFinal: fields.decode(Bool.self, forKey: .allowFinal))
        case .weightSensitive:
            let weight = try Weight(from: fields.superDecoder(forKey: .weight), inventory: inventory, classes: classes)
            self = try .weightSensitive(edge: fields.decode(Edge.self, forKey: .edge), window: fields.decode(Int.self, forKey: .window),
                                        fallbackOffset: fields.decode(Int.self, forKey: .fallbackOffset), weight: weight)
        }
        if let (key, reason) = parameterIssue {
            throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: reason)
        }
    }

    var requiresExpandedSchema: Bool {
        switch self {
        case .fixed, .weightSensitive: true
        case .initial, .initialIfHeavyOtherwiseSecond: false
        }
    }

    var weight: Weight? {
        switch self {
        case let .weightSensitive(_, _, _, weight): weight
        case .fixed, .initial, .initialIfHeavyOtherwiseSecond: nil
        }
    }

    func validate(inventory: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]) throws {
        let root = ["primaryStressRule"]
        if let (key, reason) = parameterIssue {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: root + [key.rawValue], reason: reason)
        }
        guard let selectors = weight?.codaMatches else { return }
        let path = root + ["weight", "codas"]
        if selectors.isEmpty {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: path, reason: Weight.emptyCodaSelectorsReason)
        }
        try selectors.sorted { $0.sortKey < $1.sortKey }.enumerated().forEach { index, match in
            if let reason = Weight.invalidReference(match, inventory: inventory, classes: classes) {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: path + [String(index), "value"], reason: reason)
            }
        }
    }
}

private extension PrimaryStressRule {
    enum CodingKeys: String, CodingKey {
        case allowFinal, edge, fallbackOffset, kind, offset, weight, window
    }

    enum Kind: String, Codable {
        case fixed, initial, initialIfHeavyOtherwiseSecond, weightSensitive
    }

    var parameterIssue: (CodingKeys, String)? {
        switch self {
        case let .fixed(_, offset) where offset < 0:
            (.offset, "stress offset must be nonnegative")
        case let .weightSensitive(_, window, _, _) where window < 1:
            (.window, "the stress window must contain at least one syllable")
        case let .weightSensitive(_, window, fallbackOffset, _) where fallbackOffset < 0 || fallbackOffset >= window:
            (.fallbackOffset, "the fallback offset must be inside the stress window")
        default:
            nil
        }
    }
}

public extension PrimaryStressRule.Weight {
    init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil, classes: [:])
    }

    func encode(to encoder: Encoder) throws {
        if codaMatches?.isEmpty == true {
            throw EncodingError.invalidValue(
                self, .init(codingPath: encoder.codingPath + [CodingKeys.codas], debugDescription: Self.emptyCodaSelectorsReason)
            )
        }
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .longVowel:
            try fields.encode(Kind.longVowel, forKey: .kind)
        case let .longVowelOrMatchingCoda(matches):
            try fields.encode(Kind.longVowelOrMatchingCoda, forKey: .kind)
            try fields.encode(matches.sorted { $0.sortKey < $1.sortKey }, forKey: .codas)
        case let .matchingCoda(matches):
            try fields.encode(Kind.matchingCoda, forKey: .kind)
            try fields.encode(matches.sorted { $0.sortKey < $1.sortKey }, forKey: .codas)
        }
    }
}

extension PrimaryStressRule.Weight {
    var codaMatches: Set<Phoneme.Match>? {
        switch self {
        case .longVowel: nil
        case let .longVowelOrMatchingCoda(matches), let .matchingCoda(matches): matches
        }
    }
}

private extension PrimaryStressRule.Weight {
    enum CodingKeys: String, CodingKey {
        case codas, kind
    }

    enum Kind: String, Codable {
        case longVowel, longVowelOrMatchingCoda, matchingCoda
    }

    static var emptyCodaSelectorsReason: String { "a coda weight criterion needs at least one selector" }

    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        if kind == .longVowel {
            if fields.contains(.codas) {
                throw DecodingError.dataCorruptedError(forKey: .codas, in: fields, debugDescription: "longVowel uses no coda selectors")
            }
            self = .longVowel
            return
        }
        let selectors = try fields.decodeUniqueSet(of: Phoneme.Match.self, forKey: .codas, duplicateDescription: "duplicate coda weight selector") { item in
            let selector = try Phoneme.Match(from: item)
            if let inventory, let reason = Self.invalidReference(selector, inventory: inventory, classes: classes) {
                throw DecodingError.dataCorrupted(.init(codingPath: item.codingPath + [FieldName(stringValue: "value")], debugDescription: reason))
            }
            return selector
        }
        if selectors.isEmpty {
            throw DecodingError.dataCorruptedError(forKey: .codas, in: fields, debugDescription: Self.emptyCodaSelectorsReason)
        }
        self = kind == .matchingCoda ? .matchingCoda(selectors) : .longVowelOrMatchingCoda(selectors)
    }

    static func invalidReference(
        _ match: Phoneme.Match, inventory: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]
    ) -> String? {
        switch match {
        case let .id(id) where inventory[id] == nil: "unknown phoneme `\(id)`"
        case let .memberOf(id) where classes[id] == nil: "unknown phoneme class `\(id)`"
        case .feature, .id, .memberOf: nil
        }
    }
}

public enum LexicalStressPolicy {
    /// Honor explicit stress annotations and derive regular stress in unannotated syllables.
    case preserve
    /// Derive primary and any configured secondary stress without using lexical annotations.
    case replace
}

public enum SyllableWeightCriterion: String, Codable {
    case longVowel, longVowelOrCoda
}
