import Foundation

public struct Language: Codable, Equatable, Identifiable {
    private enum CodingKeys: String, CodingKey {
        case id, name, phonology, relations
    }

    public let id: String
    public let name: String
    public let phonology: Phonology
    public let relations: [LanguageRelation]

    public init(id: String, name: String, phonology: Phonology, relations: [LanguageRelation] = []) {
        self.id = id
        self.name = name
        self.phonology = phonology
        self.relations = relations
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, allowingFamilyName: false)
    }

    init(
        from decoder: Decoder,
        allowingFamilyName: Bool,
        decodePhonology: (Decoder) throws -> Phonology = Phonology.init(from:)
    ) throws {
        let fields = try decoder.strictContainer(
            keyedBy: CodingKeys.self, allowingAdditionalKeys: allowingFamilyName ? ["familyName"] : []
        )
        id = try fields.decode(String.self, forKey: .id)
        name = try fields.decode(String.self, forKey: .name)
        phonology = try decodePhonology(fields.superDecoder(forKey: .phonology))
        relations = try fields.decodeIfPresent([LanguageRelation].self, forKey: .relations) ?? []
    }
}

public extension Language {
    static func load(from url: URL) throws -> Language {
        let entries = try LanguageConfiguration.load(from: url).entries
        guard entries.count == 1, let entry = entries.first else {
            throw LanguageConfigurationError.expectedSingleLanguage(actual: entries.count)
        }
        return entry.language
    }

    func save(to url: URL) throws {
        try LanguageConfiguration(languages: [self]).save(to: url)
    }
}
