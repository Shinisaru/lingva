import Foundation

public enum LanguageConfigurationError: Error, Equatable {
    case unsupportedVersion(Int)
    case unexpectedKind(expected: String, actual: String)
    case emptyConfiguration
    case expectedSingleLanguage(actual: Int)
}

public struct LanguageConfiguration {
    /// A language and the family name associated with it in this configuration.
    public struct Entry: Codable, Equatable {
        public let language: Language
        public let familyName: String

        public init(language: Language, familyName: String = "") {
            self.language = language
            self.familyName = familyName
        }

        private enum CodingKeys: String, CodingKey {
            case familyName
        }

        public init(from decoder: Decoder) throws {
            language = try Language(from: decoder)
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            familyName = try fields.decodeIfPresent(String.self, forKey: .familyName) ?? ""
        }

        public func encode(to encoder: Encoder) throws {
            try language.encode(to: encoder)
            var fields = encoder.container(keyedBy: CodingKeys.self)
            try fields.encode(familyName, forKey: .familyName)
        }
    }

    public let entries: [Entry]

    public init(entries: [Entry]) throws {
        guard !entries.isEmpty else {
            throw LanguageConfigurationError.emptyConfiguration
        }
        self.entries = entries
    }

    public init(languages: [Language]) throws {
        try self.init(entries: languages.map { Entry(language: $0) })
    }

    public var languages: [Language] {
        entries.map(\.language)
    }

    public var families: [LanguageFamily] {
        let namedEntries = entries.filter { !$0.familyName.isEmpty }
        let entriesByName = Dictionary(grouping: namedEntries, by: \.familyName)
        return entriesByName.map { name, entries in
            LanguageFamily(id: name, members: entries.map(\.language))
        }.sorted { $0.id < $1.id }
    }

    private enum Kind: String {
        case language
        case languages
    }

    private static let schemaVersion = 1

    private struct Header: Decodable {
        let schemaVersion: Int
        let kind: String
    }

    private struct File<Payload: Codable>: Codable {
        let schemaVersion: Int
        let kind: String
        let data: Payload
    }

    public static func load(from url: URL) throws -> LanguageConfiguration {
        let bytes = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: bytes)

        guard header.schemaVersion == schemaVersion else {
            throw LanguageConfigurationError.unsupportedVersion(header.schemaVersion)
        }
        guard let kind = Kind(rawValue: header.kind) else {
            throw LanguageConfigurationError.unexpectedKind(
                expected: "language or languages",
                actual: header.kind
            )
        }

        switch kind {
        case .language:
            let file = try decoder.decode(File<Entry>.self, from: bytes)
            return try LanguageConfiguration(entries: [file.data])
        case .languages:
            let file = try decoder.decode(File<[Entry]>.self, from: bytes)
            return try LanguageConfiguration(entries: file.data)
        }
    }

    public func save(to url: URL) throws {
        if entries.count == 1, let entry = entries.first {
            try Self.save(entry, kind: .language, to: url)
        } else {
            try Self.save(entries, kind: .languages, to: url)
        }
    }

    private static func save<Payload: Codable>(_ payload: Payload, kind: Kind, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let file = File(schemaVersion: schemaVersion, kind: kind.rawValue, data: payload)
        try encoder.encode(file).write(to: url, options: .atomic)
    }
}
