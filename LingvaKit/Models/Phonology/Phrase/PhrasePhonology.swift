/// Variety-specific processes at adjacent word edges and labels for the intonational tier.
public struct PhrasePhonology: Codable, Equatable, Sendable {
    public struct SegmentRule: Codable, Hashable, Sendable {
        public let following: Phone
        public let output: Phone
        public let target: Phone

        public init(target: Phone, following: Phone, output: Phone) {
            self.following = following
            self.output = output
            self.target = target
        }
    }

    public struct ToneRule: Codable, Hashable, Sendable {
        public let following: String
        public let output: String
        public let target: String

        public init(target: String, following: String, output: String) {
            self.following = following
            self.output = output
            self.target = target
        }
    }

    private enum CodingKeys: String, CodingKey {
        case accentLabels, boundaryLabels, segmentRules, toneRules
    }

    public let accentLabels: Set<String>
    public let boundaryLabels: Set<String>
    public let segmentRules: [SegmentRule]
    public let toneRules: [ToneRule]

    public init(
        accentLabels: Set<String> = [], boundaryLabels: Set<String> = [],
        segmentRules: [SegmentRule] = [], toneRules: [ToneRule] = []
    ) throws {
        let labels = [(CodingKeys.accentLabels, accentLabels), (.boundaryLabels, boundaryLabels)]
        if let (key, _) = labels.first(where: { $0.1.contains("") }) {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: [key.rawValue, "0"], reason: "empty intonation label")
        }
        if let issue = Self.duplicateContext(segmentRules: segmentRules, toneRules: toneRules) {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: [issue.key.rawValue, String(issue.index)], reason: issue.reason)
        }
        self.accentLabels = accentLabels
        self.boundaryLabels = boundaryLabels
        self.segmentRules = segmentRules
        self.toneRules = toneRules
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        func labels(_ key: CodingKeys) throws -> Set<String> {
            try fields.decodeUniqueSet(of: String.self, forKey: key, duplicateDescription: "duplicate intonation label") { item in
                let label = try String(from: item)
                if label.isEmpty {
                    throw DecodingError.dataCorrupted(.init(codingPath: item.codingPath, debugDescription: "empty intonation label"))
                }
                return label
            }
        }
        accentLabels = try labels(.accentLabels)
        boundaryLabels = try labels(.boundaryLabels)
        segmentRules = try fields.decode([SegmentRule].self, forKey: .segmentRules)
        toneRules = try fields.decode([ToneRule].self, forKey: .toneRules)
        if let issue = Self.duplicateContext(segmentRules: segmentRules, toneRules: toneRules) {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + [issue.key, FieldName(intValue: issue.index)],
                                                    debugDescription: issue.reason))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(accentLabels.sorted(), forKey: .accentLabels)
        try fields.encode(boundaryLabels.sorted(), forKey: .boundaryLabels)
        try fields.encode(segmentRules, forKey: .segmentRules)
        try fields.encode(toneRules, forKey: .toneRules)
    }
}

extension PhrasePhonology {
    /// Each reference addresses the ordered rule and the specific role of the unknown tone.
    func invalidToneReference(in toneIDs: Set<String>) -> (path: [CodingKey], reason: String)? {
        toneRules.enumerated().lazy.compactMap { index, rule -> (path: [CodingKey], reason: String)? in
            let roles: [(PhraseRuleField, String)] = [(.target, rule.target), (.following, rule.following), (.output, rule.output)]
            return roles.first(where: { !toneIDs.contains($0.1) }).map { key, tone in
                ([CodingKeys.toneRules, FieldName(intValue: index), key], "unknown tone with id `\(tone)`")
            }
        }.first
    }
}

private extension PhrasePhonology {
    private static func duplicateContext(
        segmentRules: [SegmentRule], toneRules: [ToneRule]
    ) -> (key: CodingKeys, index: Int, reason: String)? {
        func duplicate<Rule, Value: Hashable>(in rules: [Rule], target: KeyPath<Rule, Value>, following: KeyPath<Rule, Value>) -> Int? {
            var followingByTarget: [Value: Set<Value>] = [:]
            return rules.indices.first { index in
                let rule = rules[index]
                return !followingByTarget[rule[keyPath: target], default: []].insert(rule[keyPath: following]).inserted
            }
        }
        if let index = duplicate(in: segmentRules, target: \.target, following: \.following) {
            return (.segmentRules, index, "multiple phrase segment rules for the same target and following phone")
        }
        if let index = duplicate(in: toneRules, target: \.target, following: \.following) {
            return (.toneRules, index, "multiple phrase tone rules for the same target and following tone")
        }
        return nil
    }
}

private enum PhraseRuleField: String, CodingKey {
    case following, output, target
}

public extension PhrasePhonology.SegmentRule {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: PhraseRuleField.self)
        try self.init(target: fields.decode(Phone.self, forKey: .target), following: fields.decode(Phone.self, forKey: .following),
                      output: fields.decode(Phone.self, forKey: .output))
    }
}

public extension PhrasePhonology.ToneRule {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: PhraseRuleField.self)
        try self.init(target: fields.decode(String.self, forKey: .target), following: fields.decode(String.self, forKey: .following),
                      output: fields.decode(String.self, forKey: .output))
    }
}
