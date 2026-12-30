/// The versioned file stores variety and prepared-reading identity once.
struct LanguageDescriptionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case clauseReadings, clauses, readings, words, writing
    }

    let clauseReadings: [StrictConfigurationRecord<DescriptionClauseReadingRecord>]
    let clauses: StrictConfigurationRecord<DescriptionClausesRecord>?
    let readings: [StrictConfigurationRecord<DescriptionReadingRecord>]
    let words: StrictConfigurationRecord<DescriptionWordsRecord>?
    let writing: StrictConfigurationRecord<DescriptionWritingRecord>?

    init(_ description: LanguageDescription) {
        clauseReadings = description.clauseReadings.map { StrictConfigurationRecord(DescriptionClauseReadingRecord($0)) }
        clauses = description.clauses.map { StrictConfigurationRecord(DescriptionClausesRecord($0)) }
        readings = description.readings.map {
            StrictConfigurationRecord(DescriptionReadingRecord($0, wholeForms: description.wholeFormsByReadingID[$0.id]))
        }
        words = description.words.map { StrictConfigurationRecord(DescriptionWordsRecord($0)) }
        writing = description.writing.map { StrictConfigurationRecord(DescriptionWritingRecord($0)) }
    }

    func makeDescription(language: Language) throws -> LanguageDescription {
        let wordStructure: WordStructure?
        do {
            wordStructure = try words?.value.makeWords(languageID: language.id)
        } catch let error as Grammar.ValidationError {
            throw invalid(language, ["words"] + wordFieldPath(for: error.path), error.reason)
        }
        let clauseStructure: ClauseStructure?
        if let clauses {
            guard let wordStructure else { throw invalid(language, ["clauses"], "clause structure requires word structure") }
            do {
                clauseStructure = try clauses.value.makeClauses(words: wordStructure)
            } catch let error as Grammar.ValidationError {
                throw invalid(language, ["clauses"] + error.path, error.reason)
            }
        } else {
            clauseStructure = nil
        }
        let prepared = readings.map { $0.value.makeReading(languageID: language.id) }
        let preparedByID = try LanguageDescription.indexReadings(prepared, languageID: language.id)
        let wholeFormsByReadingID = zip(prepared, readings).reduce(into: [String: [WordStructure.WholeFormCoverage]]()) { result, row in
            let wholeForms = row.1.value.makeWholeForms()
            if !wholeForms.isEmpty { result[row.0.id] = wholeForms }
        }
        func resolve(_ id: String, at path: [String]) throws -> PreparedGrammaticalReading {
            guard let reading = preparedByID[id] else { throw invalid(language, path, "unknown prepared reading `\(id)`") }
            return reading
        }
        let selectedClauses = try clauseReadings.enumerated().map { index, record in
            let reading = try resolve(record.value.readingID, at: ["clauseReadings", String(index), "readingID"])
            return record.value.makeClauseReading(reading: reading)
        }
        let written = try writing.map { record in
            let selected = try record.value.readingIDs.enumerated().map { index, id in
                try resolve(id, at: ["writing", "readingIDs", String(index)])
            }
            return record.value.makeWriting(languageID: language.id, readings: selected)
        }
        do {
            return try LanguageDescription.withWholeFormCoverage(
                language: language, words: wordStructure, clauses: clauseStructure, readings: prepared,
                clauseReadings: selectedClauses, writing: written, wholeFormsByReadingID: wholeFormsByReadingID
            )
        } catch LanguageConfigurationError.invalidField(let owner, let path, let reason) {
            throw LanguageConfigurationError.invalidField(languageID: owner, path: storedDescriptionPath(for: path), reason: reason)
        }
    }
}

private extension LanguageDescriptionRecord {
    func invalid(_ language: Language, _ path: [String], _ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: language.id, path: ["description"] + path, reason: reason)
    }

    func storedDescriptionPath(for path: [String]) -> [String] {
        let scope = ["description", "words", "realizationRules"]
        guard path.starts(with: scope), path.indices.contains(scope.count),
              let index = words?.value.realizationRuleIndex(for: path[scope.count]) else { return path }
        // The domain reports binding errors by rule ID; the file keeps rules in an array.
        var stored = path
        stored[scope.count] = String(index)
        return stored
    }

    func wordFieldPath(for path: [String]) -> [String] {
        guard path.last == "value" else { return path }
        // These declarations store each category's value directly as a string.
        let isPatternCondition = path.count == 5 && path[0] == "patterns" && path[2] == "when"
        let isLicensedBundle = path.count == 7 && path[0] == "grammar" && path[1] == "morphemes" && path[3] == "licensedBundles"
        return isPatternCondition || isLicensedBundle ? Array(path.dropLast()) : path
    }
}

protocol ConfigurationRecord: Codable {
    associatedtype CodingKeys: CodingKey & CaseIterable

    static var introducedFields: [(CodingKeys, Int)] { get }
    static var nonnullOptionalFields: [CodingKeys] { get }
}

extension ConfigurationRecord {
    static var introducedFields: [(CodingKeys, Int)] { [] }

    static var nonnullOptionalFields: [CodingKeys] { [] }
}

/// Applies the file's unknown-field checks to synthesized record layouts.
struct StrictConfigurationRecord<Record: ConfigurationRecord>: Codable {
    let value: Record

    init(_ value: Record) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let recordDecoder = try Self.bareAcronymDecoder(for: decoder)
        let fields = try recordDecoder.strictContainer(keyedBy: Record.CodingKeys.self)
        if let version = decoder.userInfo[.languageConfigurationVersion] as? Int {
            try Record.introducedFields.forEach { key, minimum in
                if version < minimum && fields.contains(key) {
                    throw DecodingError.dataCorruptedError(
                        forKey: key, in: fields, debugDescription: "\(key.stringValue) requires configuration schema version \(minimum)"
                    )
                }
            }
        }
        try Record.nonnullOptionalFields.forEach { key in
            if fields.contains(key), try fields.decodeNil(forKey: key) {
                throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: "\(key.stringValue) cannot be null")
            }
        }
        value = try Record(from: recordDecoder)
    }

    func encode(to encoder: Encoder) throws {
        try value.encode(to: encoder)
    }
}

private extension StrictConfigurationRecord {
    static func bareAcronymDecoder(for decoder: Decoder) throws -> Decoder {
        guard decoder.userInfo[.languageConfigurationVersion] == nil else { return decoder }
        let aliases = Record.CodingKeys.allCases.reduce(into: [String: String]()) { result, key in
            // Foundation's paired snake-case strategies turn a final ID into Id.
            let canonical = key.stringValue
            if canonical.hasSuffix("ID") {
                let alias = String(canonical.dropLast()) + "d"
                if Record.CodingKeys(stringValue: alias) == nil {
                    result[alias] = canonical
                }
            }
        }
        if aliases.isEmpty { return decoder }
        let fields = try decoder.container(keyedBy: FieldName.self)
        let supplied = fields.allKeys
        if !supplied.contains(where: { aliases[$0.stringValue] != nil }) { return decoder }
        let keys = try supplied.reduce(into: [String: FieldName]()) { result, field in
            let canonical = aliases[field.stringValue] ?? field.stringValue
            if canonical != field.stringValue, fields.contains(FieldName(stringValue: canonical)) {
                throw DecodingError.dataCorruptedError(forKey: field, in: fields,
                                                       debugDescription: "both `\(canonical)` and `\(field.stringValue)` are present")
            }
            result[canonical] = field
        }
        return BareDescriptionRecordDecoder(decoder: decoder, fields: fields, keys: keys)
    }
}

/// Translates fixed keys at a single record boundary. Child decoders and dynamic maps still use Foundation's decoding.
private struct BareDescriptionRecordDecoder: Decoder {
    let decoder: Decoder
    let fields: KeyedDecodingContainer<FieldName>
    let keys: [String: FieldName]

    var codingPath: [CodingKey] { decoder.codingPath }

    var userInfo: [CodingUserInfoKey: Any] { decoder.userInfo }

    func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        KeyedDecodingContainer(BareDescriptionRecordFields<Key>(fields: fields, keys: keys))
    }

    func singleValueContainer() throws -> SingleValueDecodingContainer {
        try decoder.singleValueContainer()
    }

    func unkeyedContainer() throws -> UnkeyedDecodingContainer {
        try decoder.unkeyedContainer()
    }
}

private struct BareDescriptionRecordFields<Key: CodingKey>: KeyedDecodingContainerProtocol {
    let fields: KeyedDecodingContainer<FieldName>
    let keys: [String: FieldName]

    var allKeys: [Key] { keys.keys.compactMap(Key.init(stringValue:)) }

    var codingPath: [CodingKey] { fields.codingPath }

    func contains(_ key: Key) -> Bool { keys[key.stringValue] != nil }

    func decode<Value: Decodable>(_ type: Value.Type, forKey key: Key) throws -> Value { try fields.decode(type, forKey: rawKey(key)) }

    func decodeNil(forKey key: Key) throws -> Bool { try fields.decodeNil(forKey: rawKey(key)) }

    func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type, forKey key: Key) throws -> KeyedDecodingContainer<NestedKey> {
        try fields.nestedContainer(keyedBy: type, forKey: rawKey(key))
    }

    func nestedUnkeyedContainer(forKey key: Key) throws -> UnkeyedDecodingContainer {
        try fields.nestedUnkeyedContainer(forKey: rawKey(key))
    }

    func superDecoder() throws -> Decoder { try fields.superDecoder() }

    func superDecoder(forKey key: Key) throws -> Decoder { try fields.superDecoder(forKey: rawKey(key)) }

    private func rawKey(_ key: Key) -> FieldName {
        keys[key.stringValue] ?? FieldName(stringValue: key.stringValue)
    }
}
