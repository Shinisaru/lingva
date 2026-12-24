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
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(
            elsewhere: fields.contains(.elsewhere) ? fields.decode(Phone.self, forKey: .elsewhere) : nil,
            rules: fields.decodeUniqueSet(
                of: AllophonicRule.self, forKey: .rules, duplicateDescription: "duplicate allophonic rule"
            )
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encodeIfPresent(elsewhere, forKey: .elsewhere)
        try fields.encode(rules.sorted { $0.precedesForEncoding($1) }, forKey: .rules)
    }
}
