import Foundation

public struct LanguageConfiguration {
    public struct Entry: Codable, Equatable {
        public let description: LanguageDescription?
        public let familyName: String
        public let language: Language

        public init(language: Language, familyName: String = "") {
            self.description = nil
            self.familyName = familyName
            self.language = language
        }

        public init(language: Language, description: LanguageDescription, familyName: String = "") throws {
            try description.validate(in: language)
            self.description = description
            self.familyName = familyName
            self.language = language
        }

        public init(from decoder: Decoder) throws {
            try self.init(from: decoder, decodePhonology: nil)
        }

        fileprivate init(from decoder: Decoder, decodePhonology: ((Decoder) throws -> Phonology)?) throws {
            let fields = try decoder.container(keyedBy: FieldName.self)
            let hasDescription = fields.contains(Self.descriptionKey)
            if hasDescription, let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < Self.descriptionVersion {
                throw DecodingError.dataCorruptedError(forKey: Self.descriptionKey, in: fields,
                                                       debugDescription: "description requires configuration schema version 24")
            }
            language = try Language(from: decoder, allowingFamilyName: true, allowingDescription: hasDescription,
                                    decodePhonology: decodePhonology)
            familyName = try fields.decodeIfPresent(String.self, forKey: Self.familyNameKey) ?? ""
            do {
                if hasDescription {
                    let record = try fields.decode(StrictConfigurationRecord<LanguageDescriptionRecord>.self, forKey: Self.descriptionKey)
                    description = try record.value.makeDescription(language: language)
                } else {
                    description = nil
                }
            } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
                let entryPath = fields.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }
                throw LanguageConfigurationError.invalidField(languageID: language.id, path: entryPath + path, reason: reason)
            }
        }
    }

    public let entries: [Entry]

    static let constructionPersistenceVersion = 28
    static let familyHierarchyPersistenceVersion = 33
    static let grammarPersistenceVersion = 25
    static let meaningPersistenceVersion = 30
    static let morphologyPersistenceVersion = 26
    static let scopeAndActsPersistenceVersion = 31
    static let usagePersistenceVersion = 32
    static let wholeFormCoverageVersion = 27
    static let writingPersistenceVersion = 29

    let familyHierarchyStorage: LanguageFamilyHierarchy.Storage?

    public init(entries: [Entry]) throws {
        if entries.isEmpty {
            throw LanguageConfigurationError.emptyConfiguration
        }
        var ids: Set<Language.ID> = []
        try entries.enumerated().forEach { index, entry in
            let id = entry.language.id
            if !ids.insert(id).inserted {
                throw LanguageConfigurationError.invalidField(
                    languageID: id, path: ["data", String(index), "id"], reason: "duplicate language with id `\(id)`"
                )
            }
            let path = entries.count == 1 ? ["data"] : ["data", String(index)]
            try entry.language.validateConnectedSpeechForms(at: path)
        }
        self.init(validatedEntries: entries, familyHierarchyStorage: nil)
    }

    public init(languages: [Language]) throws {
        try self.init(entries: languages.map { Entry(language: $0) })
    }

    private init(validatedEntries: [Entry], familyHierarchyStorage: LanguageFamilyHierarchy.Storage?) {
        self.entries = validatedEntries
        self.familyHierarchyStorage = familyHierarchyStorage
    }

    public static func load(from url: URL) throws -> LanguageConfiguration {
        let bytes = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        do {
            let header = try decoder.decode(ConfigurationHeader.self, from: bytes)
            decoder.userInfo[.languageConfigurationVersion] = header.schemaVersion
            if (1...ConfigurationFile.currentVersion).contains(header.schemaVersion) {
                try ConfigurationKeyValidator.validate(in: bytes, version: header.schemaVersion)
            }
            let file = try decoder.decode(ConfigurationFile.self, from: bytes)
            return try file.makeConfiguration()
        } catch let error as DecodingError {
            throw LanguageConfigurationError(error, languageID: nil)
        }
    }

    public var families: [LanguageFamily] {
        let namedEntries = entries.filter { !$0.familyName.isEmpty }
        let entriesByName = Dictionary(grouping: namedEntries, by: \.familyName)
        return entriesByName.map { name, entries in
            LanguageFamily(id: name, members: entries.map(\.language))
        }.sorted { $0.id < $1.id }
    }

    /// The explicitly attached hierarchy, using this configuration's entries for membership.
    public var familyHierarchy: LanguageFamilyHierarchy? {
        familyHierarchyStorage.map { LanguageFamilyHierarchy(configuration: self, storage: $0) }
    }

    public var languages: [Language] {
        entries.map(\.language)
    }

    public func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let file = ConfigurationFile(configuration: self)
        encoder.userInfo[.languageConfigurationVersion] = file.schemaVersion
        try encoder.encode(file).write(to: url, options: .atomic)
    }

    /// Attaches validated family definitions and explicit mappings for the existing flat family labels.
    public func withFamilyHierarchy(
        families: [LanguageFamilyHierarchy.Family], legacyGroups: [LanguageFamilyHierarchy.LegacyGroup]
    ) throws -> Self {
        retainingFamilyHierarchy(try .init(configuration: self, families: families, legacyGroups: legacyGroups))
    }

    func retainingFamilyHierarchy(_ storage: LanguageFamilyHierarchy.Storage) -> Self {
        Self(validatedEntries: entries, familyHierarchyStorage: storage)
    }
}

public extension LanguageConfiguration.Entry {
    func encode(to encoder: Encoder) throws {
        try language.encode(to: encoder)
        var fields = encoder.container(keyedBy: FieldName.self)
        if let description {
            try fields.encode(StrictConfigurationRecord(LanguageDescriptionRecord(description)), forKey: Self.descriptionKey)
        }
        try fields.encode(familyName, forKey: Self.familyNameKey)
    }
}

fileprivate extension LanguageConfiguration.Entry {
    static var descriptionVersion: Int { 24 }

    var minimumSchemaVersion: Int {
        guard let description else { return language.minimumSchemaVersion }
        if description.hasStoredUsage {
            return max(language.minimumSchemaVersion, LanguageConfiguration.usagePersistenceVersion)
        }
        if description.hasStoredScopeAndActs {
            return max(language.minimumSchemaVersion, LanguageConfiguration.scopeAndActsPersistenceVersion)
        }
        if description.hasStoredMeanings {
            return max(language.minimumSchemaVersion, LanguageConfiguration.meaningPersistenceVersion)
        }
        if let writing = description.writing, !writing.alignments.isEmpty || !writing.conventions.isEmpty {
            return max(language.minimumSchemaVersion, LanguageConfiguration.writingPersistenceVersion)
        }
        if description.hasStoredConstructions {
            return max(language.minimumSchemaVersion, LanguageConfiguration.constructionPersistenceVersion)
        }
        if !description.wholeFormsByReadingID.isEmpty {
            return max(language.minimumSchemaVersion, LanguageConfiguration.wholeFormCoverageVersion)
        }
        if description.hasStoredMorphology {
            return max(language.minimumSchemaVersion, LanguageConfiguration.morphologyPersistenceVersion)
        }
        if let words = description.words, words.grammar.catalogUsage != nil || !words.featureRules.isEmpty {
            return max(language.minimumSchemaVersion, LanguageConfiguration.grammarPersistenceVersion)
        }
        return max(language.minimumSchemaVersion, Self.descriptionVersion)
    }
}

private extension LanguageConfiguration.Entry {
    static var descriptionKey: FieldName { FieldName(stringValue: "description") }
    static var familyNameKey: FieldName { FieldName(stringValue: "familyName") }
}

private extension LanguageDescription {
    var hasStoredMorphology: Bool {
        if let words, !words.realizationRules.isEmpty || !words.realizationExceptions.isEmpty || !words.derivations.isEmpty ||
            words.entries.contains(where: { $0.paradigm != nil }) {
            return true
        }
        return readings.contains { $0.words.contains { $0.lexicalReference?.cellID != nil } }
    }
}

private struct ConfigurationFile: Codable {
    private enum CodingKeys: String, CodingKey {
        case data, familyHierarchy, kind, schemaVersion
    }

    private enum Kind: String, Codable {
        case language, languages
    }

    static let currentVersion = LanguageConfiguration.familyHierarchyPersistenceVersion

    private let entries: [LanguageConfiguration.Entry]
    private let familyHierarchy: StrictConfigurationRecord<FamilyHierarchyRecord>?
    private let kind: Kind

    init(configuration: LanguageConfiguration) {
        entries = configuration.entries
        familyHierarchy = configuration.familyHierarchyStorage.map { .init(.init($0)) }
        kind = entries.count == 1 ? .language : .languages
    }

    init(from decoder: Decoder) throws {
        let header = try decoder.container(keyedBy: CodingKeys.self)
        let version = try header.decode(Int.self, forKey: .schemaVersion)
        if !(1...Self.currentVersion).contains(version) {
            throw LanguageConfigurationError.unsupportedVersion(version)
        }
        let rawKind = try header.decode(String.self, forKey: .kind)
        guard let kind = Kind(rawValue: rawKind) else {
            throw LanguageConfigurationError.unexpectedKind(expected: "language or languages", actual: rawKind)
        }

        let fields = version == 1 ? header : try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.kind = kind
        if fields.contains(.familyHierarchy) {
            if version < LanguageConfiguration.familyHierarchyPersistenceVersion {
                throw DecodingError.dataCorruptedError(
                    forKey: .familyHierarchy, in: fields, debugDescription: "familyHierarchy requires configuration schema version 33"
                )
            }
            familyHierarchy = try fields.decode(StrictConfigurationRecord<FamilyHierarchyRecord>.self, forKey: .familyHierarchy)
        } else {
            familyHierarchy = nil
        }
        switch version {
        case 1:
            entries = try Self.decodeEntries(VersionOneEntry.self, kind: kind, from: fields).map(\.entry)
        case 2:
            entries = try Self.decodeEntries(VersionTwoEntry.self, kind: kind, from: fields).map(\.entry)
        default:
            entries = try Self.decodeEntries(LanguageConfiguration.Entry.self, kind: kind, from: fields)
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(encoder.userInfo[.languageConfigurationVersion] as? Int ?? schemaVersion, forKey: .schemaVersion)
        try fields.encodeIfPresent(familyHierarchy, forKey: .familyHierarchy)
        if let entry = entries.first, kind == .language {
            try fields.encode(Kind.language, forKey: .kind)
            try fields.encode(entry, forKey: .data)
        } else {
            try fields.encode(Kind.languages, forKey: .kind)
            try fields.encode(entries, forKey: .data)
        }
    }

    func makeConfiguration() throws -> LanguageConfiguration {
        let configuration = try LanguageConfiguration(entries: entries)
        guard let familyHierarchy else { return configuration }
        do {
            return try familyHierarchy.value.attach(to: configuration)
        } catch let error as LanguageFamilyHierarchy.ValidationError {
            if error.path.first == "entries", let indexField = error.path.dropFirst().first,
               let index = Int(indexField), entries.indices.contains(index) {
                let prefix = kind == .language ? ["data"] : ["data", indexField]
                throw LanguageConfigurationError.invalidField(
                    languageID: entries[index].language.id, path: prefix + error.path.dropFirst(2), reason: error.reason
                )
            }
            throw LanguageConfigurationError.invalidField(languageID: nil, path: ["familyHierarchy"] + error.path, reason: error.reason)
        }
    }

    private static func decodeEntries<Entry: Decodable>(
        _ type: Entry.Type, kind: Kind, from fields: KeyedDecodingContainer<CodingKeys>
    ) throws -> [Entry] {
        func decode(_ decoder: Decoder) throws -> Entry {
            do {
                return try Entry(from: decoder)
            } catch let error as DecodingError {
                let id = try? decoder.container(keyedBy: FieldName.self).decode(String.self, forKey: .init(stringValue: "id"))
                throw LanguageConfigurationError(error, languageID: id)
            }
        }
        switch kind {
        case .language: return [try decode(fields.superDecoder(forKey: .data))]
        case .languages: return try fields.decodeElements(forKey: .data, using: decode)
        }
    }

    /// Select the earliest writable schema for the metadata and every entry.
    var schemaVersion: Int {
        let entryVersion = entries.lazy.map(\.minimumSchemaVersion).max() ?? Self.currentVersion
        return familyHierarchy == nil ? entryVersion : max(entryVersion, LanguageConfiguration.familyHierarchyPersistenceVersion)
    }
}

private struct ConfigurationHeader: Decodable {
    let schemaVersion: Int
}

/// Version 1 placed an optional array of full phoneme descriptions on the language itself.
private struct VersionOneEntry: Decodable {
    private enum CodingKeys: String, CodingKey {
        case alias, description, familyName, id, name, phonemes, phonologicalForms, phonologicalPhrases, phonology, relations
    }

    let entry: LanguageConfiguration.Entry

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        if fields.contains(.alias) {
            throw DecodingError.dataCorruptedError(
                forKey: .alias, in: fields, debugDescription: "alias requires configuration schema version 31"
            )
        }
        if fields.contains(.description) {
            throw DecodingError.dataCorruptedError(
                forKey: .description, in: fields, debugDescription: "description requires configuration schema version 24"
            )
        }
        if fields.contains(.phonologicalPhrases) {
            throw DecodingError.dataCorruptedError(
                forKey: .phonologicalPhrases, in: fields, debugDescription: "phonologicalPhrases requires configuration schema version 15"
            )
        }
        if fields.contains(.phonologicalForms) {
            throw DecodingError.dataCorruptedError(
                forKey: .phonologicalForms, in: fields, debugDescription: "phonologicalForms requires configuration schema version 6 or later"
            )
        }
        if fields.contains(.phonology) {
            throw DecodingError.dataCorruptedError(
                forKey: .phonology, in: fields, debugDescription: "phonology requires configuration schema version 2 or later"
            )
        }

        let phonemes = fields.contains(.phonemes) ? try fields.decode([Phoneme].self, forKey: .phonemes) : []
        if phonemes.isEmpty {
            throw DecodingError.dataCorruptedError(
                forKey: .phonemes, in: fields, debugDescription: LanguageConfigurationError.emptyPhonemeInventory.message
            )
        }
        let inventory = try phonemes.enumerated().reduce(into: [Phoneme.ID: Phoneme]()) { inventory, item in
            let (index, phoneme) = item
            if inventory.updateValue(phoneme, forKey: phoneme.id) != nil {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: fields.codingPath + [CodingKeys.phonemes, FieldName(intValue: index), CodingKeys.id],
                    debugDescription: LanguageConfigurationError.duplicatePhoneme(id: phoneme.id).message
                ))
            }
        }
        let language = try Language(
            id: fields.decode(String.self, forKey: .id),
            name: fields.decode(String.self, forKey: .name),
            phonology: Phonology(phonemes: inventory),
            relations: fields.decodeIfPresent([LanguageRelation].self, forKey: .relations) ?? []
        )
        entry = try LanguageConfiguration.Entry(
            language: language, familyName: fields.decodeIfPresent(String.self, forKey: .familyName) ?? ""
        )
    }
}

/// Version 2 stored the target ID on each entry in a flat array of rules.
private struct VersionTwoEntry: Decodable {
    private enum PhonologyKeys: String, CodingKey {
        case allophonicRules, phonemes
    }

    private struct TargetedRule {
        let rule: AllophonicRule
        let targetPhonemeID: Phoneme.ID

        init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]) throws {
            let key = FieldName(stringValue: "targetPhonemeID")
            let fields = try decoder.container(keyedBy: FieldName.self)
            targetPhonemeID = try fields.decode(Phoneme.ID.self, forKey: key)
            if inventory[targetPhonemeID] == nil {
                throw DecodingError.dataCorruptedError(
                    forKey: key, in: fields, debugDescription: "unknown target phoneme with id `\(targetPhonemeID)`"
                )
            }
            do {
                rule = try AllophonicRule(from: decoder, allowingAdditionalKeys: [key.stringValue], inventory: inventory)
            } catch let error as DecodingError {
                throw error.forTarget(targetPhonemeID)
            }
        }
    }

    let entry: LanguageConfiguration.Entry

    init(from decoder: Decoder) throws {
        entry = try LanguageConfiguration.Entry(from: decoder) { phonologyDecoder in
            let fields = try phonologyDecoder.strictContainer(keyedBy: PhonologyKeys.self)
            let inventory = try fields.decodePhonemeInventory(forKey: .phonemes)
            let rules = try fields.decodeElements(forKey: .allophonicRules) { try TargetedRule(from: $0, inventory: inventory) }
            let sets = try Dictionary(grouping: rules, by: \.targetPhonemeID).mapValues { entries in
                try AllophonicRuleSet(rules: Set(entries.map(\.rule)))
            }
            return try Phonology(allophonicRules: sets, phonemes: inventory)
        }
    }
}

extension CodingUserInfoKey {
    static let languageConfigurationVersion = CodingUserInfoKey(rawValue: "LingvaKit.languageConfigurationVersion")!
}

extension KeyedDecodingContainer {
    func decodePhonemeInventory(forKey key: Key) throws -> [Phoneme.ID: Phoneme] {
        let inventory = try decode([Phoneme.ID: Phoneme].self, forKey: key)
        if inventory.isEmpty {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: self, debugDescription: LanguageConfigurationError.emptyPhonemeInventory.message
            )
        }
        if let (entry, phoneme) = inventory.first(where: { $0.key != $0.value.id }) {
            throw DecodingError.dataCorrupted(.init(
                codingPath: codingPath + [key, FieldName(stringValue: entry), FieldName(stringValue: "id")],
                debugDescription: LanguageConfigurationError.phonemeIDMismatch(key: entry, id: phoneme.id).message
            ))
        }
        return inventory
    }
}
