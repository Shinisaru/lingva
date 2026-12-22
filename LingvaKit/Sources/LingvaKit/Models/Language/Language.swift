import Foundation

private struct DuplicatePhonemeError: LocalizedError, CustomStringConvertible {
    let id: String

    var description: String { "duplicate phoneme with id `\(id)`" }
    var errorDescription: String? { description }
}

public struct Language: Codable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let relations: [LanguageRelation]
    public let phonemes: Set<Phoneme>

    public init(id: String, name: String, relations: [LanguageRelation] = [], phonemes: Set<Phoneme> = []) {
        self.id = id
        self.name = name
        self.relations = relations
        self.phonemes = phonemes
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, relations, phonemes
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)

        id = try fields.decode(String.self, forKey: .id)
        name = try fields.decode(String.self, forKey: .name)
        relations = try fields.decodeIfPresent([LanguageRelation].self, forKey: .relations) ?? []

        var inventory = Set<Phoneme>()
        if fields.contains(.phonemes) {
            var entries = try fields.nestedUnkeyedContainer(forKey: .phonemes)
            while !entries.isAtEnd {
                let phoneme = try entries.decode(Phoneme.self)
                guard inventory.insert(phoneme).inserted else {
                    throw DuplicatePhonemeError(id: phoneme.id)
                }
            }
        }
        phonemes = inventory
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(name, forKey: .name)
        try fields.encode(relations, forKey: .relations)
        try fields.encode(phonemes.sorted { $0.id < $1.id }, forKey: .phonemes)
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
