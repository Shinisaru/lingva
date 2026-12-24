import Foundation

public struct Language: Codable, Equatable, Identifiable {
    private enum CodingKeys: String, CodingKey {
        case id, name, phonologicalForms, phonology, relations
    }

    public let id: String
    public let name: String
    public let phonologicalForms: [PhonologicalForm.ID: PhonologicalForm]
    public let phonology: Phonology
    public let relations: [LanguageRelation]

    public init(id: String, name: String, phonology: Phonology, relations: [LanguageRelation] = []) {
        self.id = id
        self.name = name
        self.phonologicalForms = [:]
        self.phonology = phonology
        self.relations = relations
    }

    public init(
        id: String, name: String, phonologicalForms: [PhonologicalForm.ID: PhonologicalForm],
        phonology: Phonology, relations: [LanguageRelation] = []
    ) throws {
        try phonologicalForms.forEach { key, form in
            if key != form.id { throw LanguageConfigurationError.formIDMismatch(key: key, id: form.id) }
            try form.validate(in: phonology)
        }
        self.id = id
        self.name = name
        self.phonologicalForms = phonologicalForms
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
        let localPhonology = try decodePhonology(fields.superDecoder(forKey: .phonology))
        phonology = localPhonology
        let version = decoder.userInfo[.languageConfigurationVersion] as? Int
        let usesForms: Bool
        let usesMoraTones: Bool
        if let version {
            usesForms = version >= 6
            usesMoraTones = version >= 8
        } else {
            // Bare Codable values have no file header. Either v6 field identifies the pair.
            let inventory = try fields.nestedContainer(keyedBy: FieldName.self, forKey: .phonology)
            let toneKey = FieldName(stringValue: "toneIDs")
            usesForms = inventory.contains(toneKey)
            usesMoraTones = inventory.contains(FieldName(stringValue: "moraicAnalysis"))
            if fields.contains(.phonologicalForms) && !usesForms {
                throw DecodingError.keyNotFound(toneKey, .init(
                    codingPath: inventory.codingPath, debugDescription: "phonologies with authored forms must declare toneIDs"
                ))
            }
        }
        if usesForms {
            let forms = try fields.nestedContainer(keyedBy: FieldName.self, forKey: .phonologicalForms)
            phonologicalForms = try forms.allKeys.reduce(into: [:]) { result, key in
                let form = try PhonologicalForm(
                    from: forms.superDecoder(forKey: key), phonology: localPhonology, requiresMoraTones: usesMoraTones
                )
                if key.stringValue != form.id {
                    throw DecodingError.dataCorrupted(.init(
                        codingPath: forms.codingPath + [key, FieldName(stringValue: "id")],
                        debugDescription: LanguageConfigurationError.formIDMismatch(key: key.stringValue, id: form.id).message
                    ))
                }
                result[key.stringValue] = form
            }
        } else {
            if fields.contains(.phonologicalForms) {
                throw DecodingError.dataCorruptedError(
                    forKey: .phonologicalForms, in: fields, debugDescription: "phonologicalForms requires configuration schema version 6 or later"
                )
            }
            phonologicalForms = [:]
        }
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

    func encode(to encoder: Encoder) throws {
        let version = encoder.userInfo[.languageConfigurationVersion] as? Int ?? minimumSchemaVersion
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(name, forKey: .name)
        if version >= 6 {
            let forms = phonologicalForms.mapValues { VersionedForm(form: $0, version: version) }
            try fields.encode(forms, forKey: .phonologicalForms)
        }
        try phonology.encode(to: fields.superEncoder(forKey: .phonology), version: version)
        try fields.encode(relations, forKey: .relations)
    }

    func save(to url: URL) throws {
        try LanguageConfiguration(languages: [self]).save(to: url)
    }
}

extension Language {
    var minimumSchemaVersion: Int {
        max(phonologicalForms.isEmpty ? 3 : 6, phonology.minimumSchemaVersion)
    }
}

private struct VersionedForm: Encodable {
    let form: PhonologicalForm
    let version: Int

    func encode(to encoder: Encoder) throws {
        try form.encode(to: encoder, version: version)
    }
}
