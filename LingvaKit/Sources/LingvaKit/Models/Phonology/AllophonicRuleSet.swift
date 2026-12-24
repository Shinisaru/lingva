/// The ordinary rules and optional elsewhere phone for one inventory phoneme.
public struct AllophonicRuleSet: Codable, Equatable {
    private enum CodingKeys: String, CodingKey {
        case elsewhere, rules
    }

    public let elsewhere: Phone?
    public let rules: Set<AllophonicRule>

    public init(elsewhere: Phone? = nil, rules: Set<AllophonicRule>) throws {
        if rules.isEmpty {
            throw LanguageConfigurationError.emptyAllophonicRuleSet
        }
        self.elsewhere = elsewhere
        self.rules = rules
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil)
    }

    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]? = nil) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let rules = try fields.decodeUniqueSet(
            of: AllophonicRule.self, forKey: .rules, duplicateDescription: "duplicate allophonic rule"
        ) { try AllophonicRule(from: $0, allowingAdditionalKeys: [], inventory: inventory, classes: classes) }
        if rules.isEmpty {
            throw DecodingError.dataCorruptedError(
                forKey: .rules, in: fields, debugDescription: LanguageConfigurationError.emptyAllophonicRuleSet.message
            )
        }
        try self.init(
            elsewhere: fields.contains(.elsewhere) ? fields.decode(Phone.self, forKey: .elsewhere) : nil,
            rules: rules
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encodeIfPresent(elsewhere, forKey: .elsewhere)
        try fields.encode(rules.sorted { $0.precedesForEncoding($1) }, forKey: .rules)
    }
}
