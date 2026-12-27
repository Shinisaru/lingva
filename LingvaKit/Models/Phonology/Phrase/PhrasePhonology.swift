/// Variety-specific processes at adjacent word edges and labels for the intonational tier.
public struct PhrasePhonology: Codable, Equatable, Sendable {
    /// An exact progressive change at a juncture within a named level of phrasing.
    public struct ScopedSegmentRule: Codable, Hashable, Sendable {
        public let level: String
        public let output: Phone
        public let preceding: Phone
        public let target: Phone

        public init(level: String, target: Phone, preceding: Phone, output: Phone) {
            self.level = level
            self.output = output
            self.preceding = preceding
            self.target = target
        }
    }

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
        case accentLabels, boundaryLabels, connectedSpeechRules, scopedSegmentRules, segmentRules, toneRules, voicingAssimilation
    }

    public let accentLabels: Set<String>
    public let boundaryLabels: Set<String>
    public let connectedSpeechRules: [ConnectedSpeechRule]
    public let scopedSegmentRules: [ScopedSegmentRule]
    public let segmentRules: [SegmentRule]
    public let toneRules: [ToneRule]
    public let voicingAssimilation: VoicingAssimilation?

    public init(
        accentLabels: Set<String> = [], boundaryLabels: Set<String> = [],
        segmentRules: [SegmentRule] = [], toneRules: [ToneRule] = []
    ) throws {
        try self.init(accentLabels: accentLabels, boundaryLabels: boundaryLabels, segmentRules: segmentRules, toneRules: toneRules,
                      scopedSegmentRules: [])
    }

    public init(
        accentLabels: Set<String> = [], boundaryLabels: Set<String> = [],
        segmentRules: [SegmentRule] = [], toneRules: [ToneRule] = [],
        scopedSegmentRules: [ScopedSegmentRule] = [], voicingAssimilation: VoicingAssimilation? = nil
    ) throws {
        try self.init(
            accentLabels: accentLabels, boundaryLabels: boundaryLabels, segmentRules: segmentRules, toneRules: toneRules,
            scopedSegmentRules: scopedSegmentRules, voicingAssimilation: voicingAssimilation, connectedSpeechRules: []
        )
    }

    public init(
        accentLabels: Set<String> = [], boundaryLabels: Set<String> = [],
        segmentRules: [SegmentRule] = [], toneRules: [ToneRule] = [],
        scopedSegmentRules: [ScopedSegmentRule] = [], voicingAssimilation: VoicingAssimilation? = nil,
        connectedSpeechRules: [ConnectedSpeechRule]
    ) throws {
        let labels = [(CodingKeys.accentLabels, accentLabels), (.boundaryLabels, boundaryLabels)]
        if let (key, _) = labels.first(where: { $0.1.contains("") }) {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: [key.rawValue, "0"], reason: "empty intonation label")
        }
        if let issue = Self.duplicateContext(segmentRules: segmentRules, toneRules: toneRules) {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: [issue.key.rawValue, String(issue.index)], reason: issue.reason)
        }
        if let issue = Self.scopedContextIssue(scopedSegmentRules) {
            throw LanguageConfigurationError.invalidField(
                languageID: nil, path: issue.path.map { $0.intValue.map(String.init) ?? $0.stringValue }, reason: issue.reason
            )
        }
        if let issue = Self.connectedSpeechIssue(connectedSpeechRules) {
            throw LanguageConfigurationError.invalidField(
                languageID: nil, path: issue.path.map { $0.intValue.map(String.init) ?? $0.stringValue }, reason: issue.reason
            )
        }
        self.accentLabels = accentLabels
        self.boundaryLabels = boundaryLabels
        self.connectedSpeechRules = connectedSpeechRules
        self.scopedSegmentRules = scopedSegmentRules
        self.segmentRules = segmentRules
        self.toneRules = toneRules
        self.voicingAssimilation = voicingAssimilation
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, onConnectedSpeechFormReference: { _, _ in })
    }

    init(from decoder: Decoder, onConnectedSpeechFormReference: @escaping (PhonologicalForm.ID, [CodingKey]) -> Void) throws {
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
        let version = decoder.userInfo[.languageConfigurationVersion] as? Int
        if let version, version < 19 && fields.contains(.scopedSegmentRules) {
            throw DecodingError.dataCorruptedError(forKey: .scopedSegmentRules, in: fields,
                                                   debugDescription: "scopedSegmentRules requires configuration schema version 19")
        }
        if let version, version < 20 && fields.contains(.voicingAssimilation) {
            throw DecodingError.dataCorruptedError(forKey: .voicingAssimilation, in: fields,
                                                   debugDescription: "voicingAssimilation requires configuration schema version 20")
        }
        if let version, version < 23 && fields.contains(.connectedSpeechRules) {
            throw DecodingError.dataCorruptedError(forKey: .connectedSpeechRules, in: fields,
                                                   debugDescription: "connectedSpeechRules requires configuration schema version 23")
        }
        connectedSpeechRules = fields.contains(.connectedSpeechRules)
            ? try fields.decodeElements(forKey: .connectedSpeechRules) {
                try ConnectedSpeechRule(from: $0, onFormReference: onConnectedSpeechFormReference)
            } : []
        scopedSegmentRules = fields.contains(.scopedSegmentRules) ? try fields.decode([ScopedSegmentRule].self, forKey: .scopedSegmentRules) : []
        voicingAssimilation = fields.contains(.voicingAssimilation) ? try fields.decode(VoicingAssimilation.self, forKey: .voicingAssimilation) : nil
        if let issue = Self.duplicateContext(segmentRules: segmentRules, toneRules: toneRules) {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + [issue.key, FieldName(intValue: issue.index)],
                                                    debugDescription: issue.reason))
        }
        if let issue = Self.scopedContextIssue(scopedSegmentRules) {
            throw DecodingError.dataCorrupted(.init(codingPath: fields.codingPath + issue.path, debugDescription: issue.reason))
        }
        if let issue = Self.connectedSpeechIssue(connectedSpeechRules) {
            throw DecodingError.dataCorrupted(.init(codingPath: fields.codingPath + issue.path, debugDescription: issue.reason))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(accentLabels.sorted(), forKey: .accentLabels)
        try fields.encode(boundaryLabels.sorted(), forKey: .boundaryLabels)
        if !connectedSpeechRules.isEmpty { try fields.encode(connectedSpeechRules, forKey: .connectedSpeechRules) }
        if !scopedSegmentRules.isEmpty { try fields.encode(scopedSegmentRules, forKey: .scopedSegmentRules) }
        try fields.encode(segmentRules, forKey: .segmentRules)
        try fields.encode(toneRules, forKey: .toneRules)
        try fields.encodeIfPresent(voicingAssimilation, forKey: .voicingAssimilation)
    }
}

extension PhrasePhonology {
    static func declaresConnectedSpeech(in decoder: Decoder) throws -> Bool {
        try decoder.container(keyedBy: CodingKeys.self).contains(.connectedSpeechRules)
    }

    var minimumSchemaVersion: Int {
        if !connectedSpeechRules.isEmpty { return 23 }
        if voicingAssimilation != nil { return 20 }
        return scopedSegmentRules.isEmpty ? 15 : 19
    }

    func invalidConnectedSpeechForm(in forms: [PhonologicalForm.ID: PhonologicalForm]) -> (path: [CodingKey], reason: String)? {
        connectedSpeechRules.enumerated().lazy.compactMap { index, rule -> (path: [CodingKey], reason: String)? in
            let selections = [("preceding", rule.preceding), ("following", rule.following)]
            return selections.lazy.compactMap { field, selection -> (path: [CodingKey], reason: String)? in
                guard let id = selection.formIDs.filter({ forms[$0] == nil }).min() else { return nil }
                return ([CodingKeys.connectedSpeechRules, FieldName(intValue: index),
                         FieldName(stringValue: field), FieldName(stringValue: "forms")],
                        "unknown phonological form with id `\(id)`")
            }.first
        }.first
    }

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
    struct ScopedContext: Hashable {
        let level: String
        let preceding: Phone
        let target: Phone
    }

    static func connectedSpeechIssue(_ rules: [ConnectedSpeechRule]) -> (path: [CodingKey], reason: String)? {
        var ids: Set<ConnectedSpeechRule.ID> = []
        return rules.enumerated().lazy.compactMap { index, rule -> (path: [CodingKey], reason: String)? in
            if ids.insert(rule.id).inserted { return nil }
            return ([CodingKeys.connectedSpeechRules, FieldName(intValue: index), FieldName(stringValue: "id")],
                    "duplicate connected speech rule ID `\(rule.id)`")
        }.first
    }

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

    static func scopedContextIssue(_ rules: [ScopedSegmentRule]) -> (path: [CodingKey], reason: String)? {
        var contexts: Set<ScopedContext> = []
        return rules.enumerated().lazy.compactMap { index, rule -> (path: [CodingKey], reason: String)? in
            let path: [CodingKey] = [CodingKeys.scopedSegmentRules, FieldName(intValue: index)]
            if rule.level.isEmpty { return (path + [ScopedSegmentRuleField.level], "empty phrasing level") }
            let context = ScopedContext(level: rule.level, preceding: rule.preceding, target: rule.target)
            if !contexts.insert(context).inserted {
                return (path, "multiple scoped segment rules for the same level, target and preceding phone")
            }
            return nil
        }.first
    }
}

private enum PhraseRuleField: String, CodingKey {
    case following, output, target
}

private enum ScopedSegmentRuleField: String, CodingKey {
    case level, output, preceding, target
}

public extension PhrasePhonology.ScopedSegmentRule {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: ScopedSegmentRuleField.self)
        let level = try fields.decode(String.self, forKey: .level)
        if level.isEmpty {
            throw DecodingError.dataCorruptedError(forKey: .level, in: fields, debugDescription: "empty phrasing level")
        }
        try self.init(level: level, target: fields.decode(Phone.self, forKey: .target), preceding: fields.decode(Phone.self, forKey: .preceding),
                      output: fields.decode(Phone.self, forKey: .output))
    }

    func encode(to encoder: Encoder) throws {
        if level.isEmpty {
            throw EncodingError.invalidValue(level, .init(
                codingPath: encoder.codingPath + [ScopedSegmentRuleField.level], debugDescription: "empty phrasing level"
            ))
        }
        var fields = encoder.container(keyedBy: ScopedSegmentRuleField.self)
        try fields.encode(level, forKey: .level)
        try fields.encode(output, forKey: .output)
        try fields.encode(preceding, forKey: .preceding)
        try fields.encode(target, forKey: .target)
    }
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
