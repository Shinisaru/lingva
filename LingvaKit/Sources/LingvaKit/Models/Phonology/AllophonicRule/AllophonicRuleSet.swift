/// The ordinary rules and optional elsewhere phone for one inventory phoneme.
public struct AllophonicRuleSet: Codable, Equatable {
    private enum CodingKeys: String, CodingKey {
        case elsewhere, rules, variations
    }

    public let elsewhere: Phone?
    public let rules: Set<AllophonicRule>
    public let variations: Set<AllophonicVariation>

    public init(elsewhere: Phone? = nil, rules: Set<AllophonicRule>) throws {
        try self.init(elsewhere: elsewhere, rules: rules, variations: [])
    }

    public init(elsewhere: Phone? = nil, rules: Set<AllophonicRule>, variations: Set<AllophonicVariation>) throws {
        if rules.isEmpty && variations.isEmpty {
            throw LanguageConfigurationError.emptyAllophonicRuleSet
        }
        self.elsewhere = elsewhere
        self.rules = rules
        self.variations = variations
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil, allowingVariations: true)
    }

    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?, classes: [PhonemeClass.ID: PhonemeClass]? = nil,
         allowingVariations: Bool = false) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let rules = try fields.decodeUniqueSet(
            of: AllophonicRule.self, forKey: .rules, duplicateDescription: "duplicate allophonic rule"
        ) { try AllophonicRule(from: $0, allowingAdditionalKeys: [], inventory: inventory, classes: classes) }
        if fields.contains(.variations) && !allowingVariations {
            throw DecodingError.dataCorruptedError(forKey: .variations, in: fields, debugDescription: "legacy rule sets cannot declare variations")
        }
        let variations = fields.contains(.variations)
            ? try fields.decodeUniqueSet(of: AllophonicVariation.self, forKey: .variations, duplicateDescription: "duplicate allophonic variation")
            : []
        if rules.isEmpty && variations.isEmpty {
            throw DecodingError.dataCorruptedError(
                forKey: .rules, in: fields, debugDescription: LanguageConfigurationError.emptyAllophonicRuleSet.message
            )
        }
        try self.init(
            elsewhere: fields.contains(.elsewhere) ? fields.decode(Phone.self, forKey: .elsewhere) : nil,
            rules: rules, variations: variations
        )
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encodeIfPresent(elsewhere, forKey: .elsewhere)
        try fields.encode(rules.sorted { $0.precedesForEncoding($1) }, forKey: .rules)
        if !variations.isEmpty { try fields.encode(variations.sorted { $0.precedesForEncoding($1) }, forKey: .variations) }
    }
}
