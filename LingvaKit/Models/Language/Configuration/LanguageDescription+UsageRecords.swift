struct DescriptionUsageRestrictionLinkRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case entryID, formID, restrictionID
    }

    static let nonnullOptionalFields: [CodingKeys] = [.formID]

    private let entryID: String
    private let formID: String?
    private let restrictionID: String

    init(_ link: UsageRestriction.Link) {
        entryID = link.entryID
        formID = link.formID
        restrictionID = link.restrictionID
    }

    func makeLink(languageID: Language.ID) -> UsageRestriction.Link {
        .init(languageID: languageID, restrictionID: restrictionID, entryID: entryID, formID: formID)
    }
}

struct DescriptionUsageRestrictionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, requirements
    }

    private let id: String
    private let requirements: [StrictConfigurationRecord<DescriptionUsageRequirementRecord>]

    init(_ restriction: UsageRestriction) {
        id = restriction.id
        requirements = restriction.requirements.map { .init(.init($0)) }
    }

    func makeRestriction(languageID: Language.ID) -> UsageRestriction {
        .init(id: id, languageID: languageID, requirements: requirements.map { $0.value.makeRequirement() })
    }
}

struct DescriptionUsageSelectionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case context, restrictionID, wordID
    }

    private let context: StrictConfigurationRecord<DescriptionUsageContextRecord>
    private let restrictionID: String
    private let wordID: String

    init(_ selection: UsageRestriction.Selection) {
        context = .init(.init(selection.context))
        restrictionID = selection.restrictionID
        wordID = selection.wordID
    }

    func makeSelection() -> UsageRestriction.Selection {
        .init(restrictionID: restrictionID, wordID: wordID, context: context.value.makeContext())
    }
}

private struct DescriptionUsageContextRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case addresseeCount, participants, politeness, register
    }

    static let nonnullOptionalFields: [CodingKeys] = [.addresseeCount, .participants, .politeness, .register]

    let addresseeCount: String?
    let participants: StrictConfigurationRecord<DescriptionUsageRoleValuesRecord>?
    let politeness: StrictConfigurationRecord<DescriptionUsageRoleValuesRecord>?
    let register: String?

    init(_ context: UsageContext) {
        addresseeCount = context.addresseeCount
        participants = context.participants.isEmpty ? nil : .init(.init(context.participants))
        politeness = context.politeness.isEmpty ? nil : .init(.init(context.politeness))
        register = context.register
    }

    func makeContext() -> UsageContext {
        .init(register: register, addresseeCount: addresseeCount,
              participants: participants?.value.makeValues() ?? [:], politeness: politeness?.value.makeValues() ?? [:])
    }
}

private struct DescriptionUsageDimensionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, role
    }

    enum Kind: String, Codable {
        case addresseeCount, politeness, register
    }

    let dimension: UsageCondition.Dimension

    init(_ dimension: UsageCondition.Dimension) {
        self.dimension = dimension
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        if kind != .politeness, fields.contains(.role) {
            throw DecodingError.dataCorruptedError(forKey: .role, in: fields, debugDescription: "only politeness specifies a role")
        }
        switch kind {
        case .addresseeCount: dimension = .addresseeCount
        case .politeness:
            let value = try fields.decode(String.self, forKey: .role)
            guard let role = UsageContext.Role(rawValue: value) else {
                throw DecodingError.dataCorruptedError(forKey: .role, in: fields, debugDescription: "unknown usage role `\(value)`")
            }
            dimension = .politeness(role)
        case .register: dimension = .register
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch dimension {
        case .addresseeCount:
            try fields.encode(Kind.addresseeCount, forKey: .kind)
        case let .politeness(role):
            try fields.encode(Kind.politeness, forKey: .kind)
            try fields.encode(role.rawValue, forKey: .role)
        case .register:
            try fields.encode(Kind.register, forKey: .kind)
        }
    }
}

private struct DescriptionUsageRequirementRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case allowedValues, dimension
    }

    let allowedValues: Set<String>
    let dimension: StrictConfigurationRecord<DescriptionUsageDimensionRecord>

    init(_ requirement: UsageCondition.Requirement) {
        allowedValues = requirement.allowedValues
        dimension = .init(.init(requirement.dimension))
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        allowedValues = try fields.decodeUniqueSet(of: String.self, forKey: .allowedValues)
        dimension = try fields.decode(StrictConfigurationRecord<DescriptionUsageDimensionRecord>.self, forKey: .dimension)
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(allowedValues.sorted(), forKey: .allowedValues)
        try fields.encode(dimension, forKey: .dimension)
    }

    func makeRequirement() -> UsageCondition.Requirement {
        .init(dimension.value.dimension, allowedValues: allowedValues)
    }
}

private struct DescriptionUsageRoleValuesRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case addressee, referent, speaker
    }

    static let nonnullOptionalFields: [CodingKeys] = [.addressee, .referent, .speaker]

    let addressee: String?
    let referent: String?
    let speaker: String?

    init(_ values: [UsageContext.Role: String]) {
        addressee = values[.addressee]
        referent = values[.referent]
        speaker = values[.speaker]
    }

    func makeValues() -> [UsageContext.Role: String] {
        [.addressee: addressee, .referent: referent, .speaker: speaker].compactMapValues { $0 }
    }
}
