import Foundation

public struct LanguageConfiguration {
    public struct Entry: Codable, Equatable {
        public let familyName: String
        public let language: Language
        private static let familyNameKey = FieldName(stringValue: "familyName")

        public init(language: Language, familyName: String = "") {
            self.familyName = familyName
            self.language = language
        }

        public init(from decoder: Decoder) throws {
            language = try Language(from: decoder, allowingFamilyName: true)
            let fields = try decoder.container(keyedBy: FieldName.self)
            familyName = try fields.decodeIfPresent(String.self, forKey: Self.familyNameKey) ?? ""
        }
    }

    public let entries: [Entry]

    public init(entries: [Entry]) throws {
        if entries.isEmpty {
            throw LanguageConfigurationError.emptyConfiguration
        }
        self.entries = entries
    }

    public init(languages: [Language]) throws {
        try self.init(entries: languages.map { Entry(language: $0) })
    }

    public static func load(from url: URL) throws -> LanguageConfiguration {
        let bytes = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        let header = try decoder.decode(ConfigurationHeader.self, from: bytes)
        if header.schemaVersion == ConfigurationFile.currentVersion {
            try ConfigurationKeyValidator.validate(in: bytes)
        }
        let file = try decoder.decode(ConfigurationFile.self, from: bytes)
        return try LanguageConfiguration(entries: file.entries)
    }

    public var families: [LanguageFamily] {
        let namedEntries = entries.filter { !$0.familyName.isEmpty }
        let entriesByName = Dictionary(grouping: namedEntries, by: \.familyName)
        return entriesByName.map { name, entries in
            LanguageFamily(id: name, members: entries.map(\.language))
        }.sorted { $0.id < $1.id }
    }

    public var languages: [Language] {
        entries.map(\.language)
    }

    public func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(ConfigurationFile(entries: entries)).write(to: url, options: .atomic)
    }
}

public extension LanguageConfiguration.Entry {
    func encode(to encoder: Encoder) throws {
        try language.encode(to: encoder)
        var fields = encoder.container(keyedBy: FieldName.self)
        try fields.encode(familyName, forKey: Self.familyNameKey)
    }
}

private struct ConfigurationFile: Codable {
    private enum CodingKeys: String, CodingKey {
        case data, kind, schemaVersion
    }

    private enum Kind: String, Codable {
        case language, languages
    }

    static let currentVersion = 2
    let entries: [LanguageConfiguration.Entry]

    init(entries: [LanguageConfiguration.Entry]) {
        self.entries = entries
    }

    init(from decoder: Decoder) throws {
        let header = try decoder.container(keyedBy: CodingKeys.self)
        let version = try header.decode(Int.self, forKey: .schemaVersion)
        guard version == 1 || version == Self.currentVersion else {
            throw LanguageConfigurationError.unsupportedVersion(version)
        }
        let rawKind = try header.decode(String.self, forKey: .kind)
        guard let kind = Kind(rawValue: rawKind) else {
            throw LanguageConfigurationError.unexpectedKind(expected: "language or languages", actual: rawKind)
        }

        if version == 1 {
            entries = try Self.decodeEntries(LegacyEntry.self, kind: kind, from: header).map(\.entry)
        } else {
            let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
            entries = try Self.decodeEntries(LanguageConfiguration.Entry.self, kind: kind, from: fields)
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(Self.currentVersion, forKey: .schemaVersion)
        if entries.count == 1, let entry = entries.first {
            try fields.encode(Kind.language, forKey: .kind)
            try fields.encode(entry, forKey: .data)
        } else {
            try fields.encode(Kind.languages, forKey: .kind)
            try fields.encode(entries, forKey: .data)
        }
    }

    private static func decodeEntries<Entry: Decodable>(
        _ type: Entry.Type, kind: Kind, from fields: KeyedDecodingContainer<CodingKeys>
    ) throws -> [Entry] {
        switch kind {
        case .language: [try fields.decode(type, forKey: .data)]
        case .languages: try fields.decode([Entry].self, forKey: .data)
        }
    }
}

private struct ConfigurationHeader: Decodable {
    let schemaVersion: Int
}

/// Version 1 placed an optional array of full phoneme descriptions on the language itself.
private struct LegacyEntry: Decodable {
    private enum CodingKeys: String, CodingKey {
        case familyName, id, name, phonemes, phonology, relations
    }

    let entry: LanguageConfiguration.Entry

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        if fields.contains(.phonology) {
            throw DecodingError.dataCorruptedError(
                forKey: .phonology, in: fields, debugDescription: "phonology requires configuration schema version 2"
            )
        }

        var inventory: [Phoneme.ID: Phoneme] = [:]
        if fields.contains(.phonemes) {
            var values = try fields.nestedUnkeyedContainer(forKey: .phonemes)
            while !values.isAtEnd {
                let phoneme = try values.decode(Phoneme.self)
                guard inventory.updateValue(phoneme, forKey: phoneme.id) == nil else {
                    throw LanguageConfigurationError.duplicatePhoneme(id: phoneme.id)
                }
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
