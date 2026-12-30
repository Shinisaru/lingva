import Foundation

public struct Language: Codable, Equatable, Identifiable {
    public struct UnknownFormError: LocalizedError, Equatable {
        public let formID: PhonologicalForm.ID

        public init(formID: PhonologicalForm.ID) {
            self.formID = formID
        }
    }

    public struct UnknownPhraseError: LocalizedError, Equatable {
        public let phraseID: PhonologicalPhrase.ID

        public init(phraseID: PhonologicalPhrase.ID) {
            self.phraseID = phraseID
        }
    }

    private enum CodingKeys: String, CodingKey {
        case alias, id, name, phonologicalForms, phonologicalPhrases, phonology, relations
    }

    public let id: String
    public let name: String
    public let phonologicalForms: [PhonologicalForm.ID: PhonologicalForm]
    public let phonologicalPhrases: [PhonologicalPhrase.ID: PhonologicalPhrase]
    public let phonology: Phonology
    public let relations: [LanguageRelation]

    /// An optional informal name for this variety.
    public var alias: String?

    public init(id: String, name: String, phonology: Phonology, relations: [LanguageRelation] = []) {
        self.id = id
        self.name = name
        self.phonologicalForms = [:]
        self.phonologicalPhrases = [:]
        self.phonology = phonology
        self.relations = relations
    }

    public init(
        id: String, name: String, phonologicalForms: [PhonologicalForm.ID: PhonologicalForm],
        phonology: Phonology, relations: [LanguageRelation] = []
    ) throws {
        try self.init(id: id, name: name, phonologicalForms: phonologicalForms, phonologicalPhrases: [:],
                      phonology: phonology, relations: relations)
    }

    public init(
        id: String, name: String, phonologicalForms: [PhonologicalForm.ID: PhonologicalForm],
        phonologicalPhrases: [PhonologicalPhrase.ID: PhonologicalPhrase], phonology: Phonology, relations: [LanguageRelation] = []
    ) throws {
        try phonologicalForms.forEach { key, form in
            if key != form.id { throw LanguageConfigurationError.formIDMismatch(key: key, id: form.id) }
            do {
                try form.validate(in: phonology)
            } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
                throw LanguageConfigurationError.invalidField(languageID: id, path: path, reason: reason)
            }
        }
        self.id = id
        self.name = name
        self.phonologicalForms = phonologicalForms
        self.phonologicalPhrases = phonologicalPhrases
        self.phonology = phonology
        self.relations = relations
        try validateConnectedSpeechForms()
        do {
            try Self.validate(phrases: phonologicalPhrases, forms: phonologicalForms, in: phonology)
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw LanguageConfigurationError.invalidField(languageID: id, path: ["phonologicalPhrases"] + path, reason: reason)
        }
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, allowingFamilyName: false)
    }

    init(
        from decoder: Decoder,
        allowingFamilyName: Bool,
        allowingDescription: Bool = false,
        decodePhonology: ((Decoder) throws -> Phonology)? = nil
    ) throws {
        var entryFields: Set<String> = allowingFamilyName ? ["familyName"] : []
        if allowingDescription { entryFields.insert("description") }
        let fields = try decoder.strictContainer(
            keyedBy: CodingKeys.self, allowingAdditionalKeys: entryFields
        )
        let version = decoder.userInfo[.languageConfigurationVersion] as? Int
        if let version, version < LanguageConfiguration.scopeAndActsPersistenceVersion, fields.contains(.alias) {
            throw DecodingError.dataCorruptedError(
                forKey: .alias, in: fields, debugDescription: "alias requires configuration schema version 31"
            )
        }
        alias = try fields.decodeIfPresent(String.self, forKey: .alias)
        id = try fields.decode(String.self, forKey: .id)
        name = try fields.decode(String.self, forKey: .name)
        var connectedSpeechReferences: [(formID: PhonologicalForm.ID, path: [CodingKey])] = []
        let phonologyDecoder = try fields.superDecoder(forKey: .phonology)
        let localPhonology = if let decodePhonology {
            try decodePhonology(phonologyDecoder)
        } else {
            try Phonology(from: phonologyDecoder) { id, path in connectedSpeechReferences.append((id, path)) }
        }
        phonology = localPhonology
        let usesForms: Bool
        let usesMoraTones: Bool
        let usesPhoneExceptions: Bool
        let usesPhrases: Bool
        if let version {
            usesPhrases = version >= 15
            usesPhoneExceptions = version >= 14
            usesForms = version >= 6
            usesMoraTones = version >= 8
        } else {
            // Bare Codable values have no file header. Either v6 field identifies the pair.
            let inventory = try fields.nestedContainer(keyedBy: FieldName.self, forKey: .phonology)
            let toneKey = FieldName(stringValue: "toneIDs")
            usesPhrases = inventory.contains(FieldName(stringValue: "phrasePhonology"))
            usesForms = inventory.contains(toneKey)
            usesPhoneExceptions = inventory.contains(FieldName(stringValue: "variationRules"))
            usesMoraTones = inventory.contains(FieldName(stringValue: "moraicAnalysis"))
            if fields.contains(.phonologicalForms) && !usesForms {
                throw DecodingError.keyNotFound(toneKey, .init(
                    codingPath: inventory.codingPath, debugDescription: "phonologies with authored forms must declare toneIDs"
                ))
            }
        }
        if usesForms {
            do {
                let records = try fields.decode([PhonologicalForm.ID: PhonologicalForm.Record].self, forKey: .phonologicalForms)
                phonologicalForms = try records.reduce(into: [:]) { result, entry in
                    let (key, record) = entry
                    let form = try PhonologicalForm(
                        record: record, phonology: localPhonology, requiresMoraTones: usesMoraTones, requiresPhoneExceptions: usesPhoneExceptions
                    )
                    if key != form.id {
                        throw DecodingError.dataCorrupted(.init(
                            codingPath: fields.codingPath + [CodingKeys.phonologicalForms, FieldName(stringValue: key), FieldName(stringValue: "id")],
                            debugDescription: LanguageConfigurationError.formIDMismatch(key: key, id: form.id).message
                        ))
                    }
                    result[key] = form
                }
            } catch let error as DecodingError {
                throw error.preservingLiteralKey(at: fields.codingPath.count + 1)
            }
        } else {
            if fields.contains(.phonologicalForms) {
                throw DecodingError.dataCorruptedError(
                    forKey: .phonologicalForms, in: fields, debugDescription: "phonologicalForms requires configuration schema version 6 or later"
                )
            }
            phonologicalForms = [:]
        }
        let decodedForms = phonologicalForms
        if let reference = connectedSpeechReferences.first(where: { decodedForms[$0.formID] == nil }) {
            throw DecodingError.dataCorrupted(.init(
                codingPath: reference.path, debugDescription: "unknown phonological form with id `\(reference.formID)`"
            ))
        }
        if usesPhrases {
            do {
                phonologicalPhrases = try fields.decode([PhonologicalPhrase.ID: PhonologicalPhrase].self, forKey: .phonologicalPhrases)
            } catch let error as DecodingError {
                throw error.preservingLiteralKey(at: fields.codingPath.count + 1)
            }
            if version == nil && phonologicalPhrases.values.contains(where: { $0.toneAnalysis != nil }) {
                let inventory = try fields.nestedContainer(keyedBy: FieldName.self, forKey: .phonology)
                let stressKey = FieldName(stringValue: "alternatingSecondaryStress")
                if !inventory.contains(stressKey) {
                    throw DecodingError.keyNotFound(stressKey, .init(
                        codingPath: inventory.codingPath, debugDescription: "phrase tone analysis requires alternatingSecondaryStress"
                    ))
                }
            }
            do {
                try Self.validate(phrases: phonologicalPhrases, forms: phonologicalForms, in: localPhonology)
            } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
                let key = FieldName(stringValue: path[0])
                throw DecodingError.dataCorrupted(.init(
                    codingPath: fields.codingPath + [CodingKeys.phonologicalPhrases, key] + PhonologicalPhrase.codingPath(for: Array(path.dropFirst())),
                    debugDescription: reason
                ))
            }
        } else {
            if fields.contains(.phonologicalPhrases) {
                throw DecodingError.dataCorruptedError(
                    forKey: .phonologicalPhrases, in: fields, debugDescription: "phonologicalPhrases requires configuration schema version 15"
                )
            }
            phonologicalPhrases = [:]
        }
        relations = try fields.decodeIfPresent([LanguageRelation].self, forKey: .relations) ?? []
    }
}

public extension Language {
    /// Loads the language and its phonology. Use `LanguageConfiguration.load(from:)` to retain the complete entry.
    static func load(from url: URL) throws -> Language {
        let entries = try LanguageConfiguration.load(from: url).entries
        guard entries.count == 1, let entry = entries.first else {
            throw LanguageConfigurationError.expectedSingleLanguage(actual: entries.count)
        }
        return entry.language
    }

    func encode(to encoder: Encoder) throws {
        if let issue = phonology.phrasePhonology?.invalidConnectedSpeechForm(in: phonologicalForms) {
            throw EncodingError.invalidValue(self, .init(
                codingPath: encoder.codingPath + [CodingKeys.phonology, FieldName(stringValue: "phrasePhonology")] + issue.path,
                debugDescription: issue.reason
            ))
        }
        let version = encoder.userInfo[.languageConfigurationVersion] as? Int ?? minimumSchemaVersion
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encodeIfPresent(alias, forKey: .alias)
        try fields.encode(id, forKey: .id)
        try fields.encode(name, forKey: .name)
        if version >= 6 {
            let forms = phonologicalForms.mapValues { VersionedForm(form: $0, version: version) }
            try fields.encode(forms, forKey: .phonologicalForms)
        }
        if version >= 15 { try fields.encode(phonologicalPhrases, forKey: .phonologicalPhrases) }
        try phonology.encode(to: fields.superEncoder(forKey: .phonology), version: version)
        try fields.encode(relations, forKey: .relations)
    }

    /// Looks up a stored form and realizes its phones, including occurrence-specific exceptions.
    func realize(formID: PhonologicalForm.ID) throws -> [SyllableRealization] {
        let word = try openFormEvaluation(form(withID: formID), includingProsody: false)
        return phonology.openRightPhones(word.trace.syllables, completions: word.finalCompletions)
    }

    func save(to url: URL) throws {
        try LanguageConfiguration(languages: [self]).save(to: url)
    }

    /// The form ID is scoped to this language and is the reference a lexicon entry can store.
    func trace(formID: PhonologicalForm.ID) throws -> WordRealizationTrace {
        try phonology.openRightTrace(openFormEvaluation(form(withID: formID), includingProsody: true))
    }
}

public extension Language.UnknownFormError {
    var errorDescription: String? { "unknown phonological form with id `\(formID)`" }
}

public extension Language.UnknownPhraseError {
    var errorDescription: String? { "unknown phonological phrase with id `\(phraseID)`" }
}

extension Language {
    var minimumSchemaVersion: Int {
        max(phonologicalPhrases.values.map(\.minimumSchemaVersion).max() ?? 3,
            phonologicalForms.values.map(\.minimumSchemaVersion).max() ?? 3, phonology.minimumSchemaVersion,
            alias == nil ? 3 : LanguageConfiguration.scopeAndActsPersistenceVersion)
    }

    func validateConnectedSpeechForms(at path: [String] = []) throws {
        if let issue = phonology.phrasePhonology?.invalidConnectedSpeechForm(in: phonologicalForms) {
            throw LanguageConfigurationError.invalidField(
                languageID: id, path: path + ["phonology", "phrasePhonology"] + issue.path.map {
                    $0.intValue.map(String.init) ?? $0.stringValue
                }, reason: issue.reason
            )
        }
    }
}

private extension Language {
    static func validate(phrases: [PhonologicalPhrase.ID: PhonologicalPhrase], forms: [PhonologicalForm.ID: PhonologicalForm],
                         in phonology: Phonology) throws {
        try phrases.forEach { key, phrase in
            if key != phrase.id {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: [key, "id"], reason: "phrase at key `\(key)` has id `\(phrase.id)`")
            }
            do {
                try phrase.validateReading(forms: forms, phonology: phonology)
            } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: [key] + path, reason: reason)
            }
        }
    }

    func form(withID id: PhonologicalForm.ID) throws -> PhonologicalForm {
        guard let value = phonologicalForms[id] else { throw UnknownFormError(formID: id) }
        return value
    }
}

private struct VersionedForm: Encodable {
    let form: PhonologicalForm
    let version: Int

    func encode(to encoder: Encoder) throws {
        try form.encode(to: encoder, version: version)
    }
}
