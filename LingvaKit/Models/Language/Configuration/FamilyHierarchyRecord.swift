struct FamilyHierarchyRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case families, legacyGroups
    }

    private let families: [StrictConfigurationRecord<FamilyRecord>]
    private let legacyGroups: [StrictConfigurationRecord<LegacyGroupRecord>]

    init(_ storage: LanguageFamilyHierarchy.Storage) {
        families = storage.records.map { .init(.init($0)) }
        legacyGroups = storage.legacyGroups.map { .init(.init($0)) }
    }

    func attach(to configuration: LanguageConfiguration) throws -> LanguageConfiguration {
        try configuration.withFamilyHierarchy(families: families.map { $0.value.makeFamily() },
                                              legacyGroups: legacyGroups.map { $0.value.makeLegacyGroup() })
    }
}

private struct FamilyRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, name, parentIDs
    }

    let id: String
    let name: String
    let parentIDs: [String]

    init(_ family: LanguageFamilyHierarchy.Family) {
        id = family.id
        name = family.name
        parentIDs = family.parentIDs
    }

    func makeFamily() -> LanguageFamilyHierarchy.Family {
        .init(id: id, name: name, parentIDs: parentIDs)
    }
}

private struct LegacyGroupRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case familyID, familyName
    }

    let familyID: String
    let familyName: String

    init(_ group: LanguageFamilyHierarchy.LegacyGroup) {
        familyID = group.familyID
        familyName = group.familyName
    }

    func makeLegacyGroup() -> LanguageFamilyHierarchy.LegacyGroup {
        .init(familyName: familyName, familyID: familyID)
    }
}
