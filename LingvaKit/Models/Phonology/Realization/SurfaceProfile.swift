/// The feature-changing allophonic rules and transcription exceptions of one inventory target.
public struct SurfaceProfile: Codable, Equatable, Sendable {
    public struct Transcription: Codable, Hashable, Sendable {
        public let phone: Phone
        public let values: Set<SurfaceFeatureValue>

        public init(values: Set<SurfaceFeatureValue>, phone: Phone) {
            self.phone = phone
            self.values = values
        }
    }

    private enum CodingKeys: String, CodingKey {
        case overrides, rules
    }

    public let overrides: Set<Transcription>
    public let rules: Set<AllophonicRule.FeatureChange>

    public init(rules: Set<AllophonicRule.FeatureChange>, overrides: Set<Transcription> = []) throws {
        if rules.isEmpty {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: ["rules"], reason: Self.emptyRulesMessage)
        }
        let sortedRules = rules.sorted { $0.precedesForEncoding($1) }
        try sortedRules.enumerated().forEach { index, rule in
            if rule.operation.requiresTrigger && rule.trigger == nil {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: ["rules", String(index), "trigger"],
                                                             reason: "copyFromTrigger requires a trigger")
            }
            switch rule.operation {
            case let .set(value) where !value.isConcrete:
                throw LanguageConfigurationError.invalidField(languageID: nil, path: ["rules", String(index), "operation", "value", "value"],
                                                             reason: "set requires a concrete feature value")
            default: break
            }
        }
        let features = Set(rules.map(\.operation.feature))
        var seen: Set<Set<SurfaceFeatureValue>> = []
        try overrides.sorted { $0.precedesForEncoding($1) }.enumerated().forEach { index, row in
            if let issue = row.validationIssue(features: features, seen: &seen) {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: ["overrides", String(index), "values"], reason: issue)
            }
        }
        self.overrides = overrides
        self.rules = rules
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, onReference: { _, _ in })
    }

    init(from decoder: Decoder, onReference: @escaping (SurfaceRuleReference, [CodingKey]) -> Void) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        rules = try fields.decodeUniqueSet(of: AllophonicRule.FeatureChange.self, forKey: .rules, duplicateDescription: "duplicate feature change") {
            try AllophonicRule.FeatureChange(from: $0, onReference: onReference)
        }
        if rules.isEmpty {
            throw DecodingError.dataCorruptedError(forKey: .rules, in: fields, debugDescription: Self.emptyRulesMessage)
        }
        let features = Set(rules.map(\.operation.feature))
        var seen: Set<Set<SurfaceFeatureValue>> = []
        overrides = Set(try fields.decodeElements(forKey: .overrides) { item in
            let row = try Transcription(from: item)
            if let issue = row.validationIssue(features: features, seen: &seen) {
                throw DecodingError.dataCorrupted(.init(codingPath: item.codingPath + [FieldName(stringValue: "values")], debugDescription: issue))
            }
            return row
        })
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(overrides.sorted { $0.precedesForEncoding($1) }, forKey: .overrides)
        try fields.encode(rules.sorted { $0.precedesForEncoding($1) }, forKey: .rules)
    }

    var features: Set<SurfaceFeature> { Set(rules.map(\.operation.feature)) }
}

private extension SurfaceProfile {
    static var emptyRulesMessage: String { "a surface profile must contain at least one feature change" }
}

public extension SurfaceProfile.Transcription {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        var features: Set<SurfaceFeature> = []
        values = Set(try fields.decodeElements(forKey: .values) { item in
            let value = try SurfaceFeatureValue(from: item)
            if !features.insert(value.feature).inserted {
                throw DecodingError.dataCorrupted(.init(codingPath: item.codingPath + [FieldName(stringValue: "kind")],
                                                        debugDescription: "duplicate transcription feature \(value.feature.rawValue)"))
            }
            return value
        })
        phone = try fields.decode(Phone.self, forKey: .phone)
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        if Set(values.map(\.feature)).count != values.count {
            throw EncodingError.invalidValue(values, .init(codingPath: encoder.codingPath + [CodingKeys.values],
                                                           debugDescription: "each transcription feature must have exactly one value"))
        }
        try fields.encode(phone, forKey: .phone)
        try fields.encode(orderedValues, forKey: .values)
    }
}

private extension SurfaceProfile.Transcription {
    enum CodingKeys: String, CodingKey {
        case phone, values
    }

    var orderedValues: [SurfaceFeatureValue] {
        values.sorted { $0.sortKey.lexicographicallyPrecedes($1.sortKey) }
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if values == other.values { return phone.id < other.phone.id }
        return orderedValues.lexicographicallyPrecedes(other.orderedValues) { $0.sortKey.lexicographicallyPrecedes($1.sortKey) }
    }

    func validationIssue(features: Set<SurfaceFeature>, seen: inout Set<Set<SurfaceFeatureValue>>) -> String? {
        if values.count != features.count || Set(values.map(\.feature)) != features {
            return "a transcription must specify exactly one value for each of \(features.map(\.rawValue).sorted().joined(separator: ", "))"
        }
        if values.contains(.primaryPlaces([])) { return "primary places must be nonempty" }
        if !seen.insert(values).inserted { return "duplicate transcription for the same feature values" }
        return nil
    }
}
