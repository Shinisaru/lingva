import Foundation

/// A syllabified form with lexical tones and exceptional phones attached to underlying occurrences.
///
/// Standalone construction and decoding check the syllable index and reject negative mora indices.
/// Embedding the form in a `Language` validates the upper mora bound and tone IDs against that variety's phonology.
public struct PhonologicalForm: Codable, Equatable, Identifiable {
    public struct PhoneException: Equatable, Sendable {
        public let phone: Phone
        public let phonemeID: Phoneme.ID

        public init(phonemeID: Phoneme.ID, phone: Phone) {
            self.phone = phone
            self.phonemeID = phonemeID
        }
    }

    public enum Tone: Equatable {
        case specified(String)
        case toneless
    }

    public let id: String
    public let moraTones: [MoraAddress: Tone]
    /// Keys count input segments from zero across the complete word, before any sequence changes.
    public let phoneExceptions: [Int: PhoneException]
    public let syllables: PhonologicalWord
    /// An absent entry at a valid index means that the author has not annotated that occurrence.
    public let syllableTones: [Int: Tone]

    public init(id: String, syllables: PhonologicalWord, syllableTones: [Int: Tone] = [:]) throws {
        try self.init(id: id, syllables: syllables, syllableTones: syllableTones, moraTones: [:])
    }

    public init(
        id: String, syllables: PhonologicalWord, syllableTones: [Int: Tone] = [:], moraTones: [MoraAddress: Tone]
    ) throws {
        try self.init(id: id, syllables: syllables, syllableTones: syllableTones, moraTones: moraTones, phoneExceptions: [:])
    }

    public init(
        id: String, syllables: PhonologicalWord, syllableTones: [Int: Tone] = [:], moraTones: [MoraAddress: Tone] = [:],
        phoneExceptions: [Int: PhoneException]
    ) throws {
        if syllables.isEmpty { throw EmptyPhonologicalWordError() }
        if let index = syllableTones.keys.first(where: { !syllables.indices.contains($0) }) {
            throw LanguageConfigurationError.formSyllableIndexOutOfRange(formID: id, index: index)
        }
        var validator = MoraToneValidator(phonology: nil, syllables: syllables, syllableTones: syllableTones)
        try validator.validate(moraTones, formID: id)
        if !phoneExceptions.isEmpty {
            let inputs = syllables.flatMap { $0.onset + $0.nucleus + $0.coda }
            try phoneExceptions.sorted { $0.key < $1.key }.enumerated().forEach { row, entry in
                let (index, exception) = entry
                if let issue = exception.issue(at: index, in: inputs) {
                    throw LanguageConfigurationError.invalidField(
                        languageID: nil, path: ["phonologicalForms", id, "phoneExceptions", String(row), issue.field.stringValue],
                        reason: issue.reason
                    )
                }
            }
        }
        self.id = id
        self.phoneExceptions = phoneExceptions
        self.moraTones = moraTones
        self.syllables = syllables
        self.syllableTones = syllableTones
    }

    public init(from decoder: Decoder) throws {
        try self.init(record: Record(from: decoder), phonology: nil)
    }

    init(record: Record, phonology: Phonology?, requiresMoraTones: Bool? = nil, requiresPhoneExceptions: Bool? = nil) throws {
        let fields = record.fields
        let usesExceptions = record.version.map { $0 >= 14 } ?? requiresPhoneExceptions ?? fields.contains(.phoneExceptions)
        if !usesExceptions && fields.contains(.phoneExceptions) {
            throw DecodingError.dataCorruptedError(
                forKey: .phoneExceptions, in: fields, debugDescription: "phoneExceptions requires configuration schema version 14"
            )
        }
        if usesExceptions && !fields.contains(.phoneExceptions) {
            throw DecodingError.keyNotFound(CodingKeys.phoneExceptions, .init(
                codingPath: fields.codingPath, debugDescription: "version 14 requires a phoneExceptions array for every form"
            ))
        }
        let usesMoraTones = record.version.map { $0 >= 8 } ?? requiresMoraTones ?? (usesExceptions || fields.contains(.moraTones))
        if !usesMoraTones && fields.contains(.moraTones) {
            throw DecodingError.dataCorruptedError(
                forKey: .moraTones, in: fields, debugDescription: "moraTones requires configuration schema version 8 or later"
            )
        }
        let formID = try fields.decode(String.self, forKey: .id)
        let word: PhonologicalWord = try fields.decodeElements(forKey: .syllables) { item in
            do {
                return try Syllable(from: item)
            } catch Syllable.ValidationError.emptyNucleus {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: item.codingPath + [FieldName(stringValue: "nucleus")],
                    debugDescription: Syllable.ValidationError.emptyNucleus.localizedDescription
                ))
            }
        }
        if word.isEmpty {
            throw DecodingError.dataCorruptedError(forKey: .syllables, in: fields, debugDescription: EmptyPhonologicalWordError().localizedDescription)
        }

        if let phonology {
            do {
                try phonology.validate(phonologicalWord: word)
            } catch let error as PhonotacticError {
                var path: [CodingKey] = fields.codingPath + [
                    CodingKeys.syllables, FieldName(intValue: error.syllableIndex), FieldName(stringValue: error.constituent.rawValue)
                ]
                if error.reason != .missingPhoneme { path.append(FieldName(intValue: error.position)) }
                throw DecodingError.dataCorrupted(.init(codingPath: path, debugDescription: error.localizedDescription))
            } catch let error as NonlocalPhonotacticError {
                let path: [CodingKey] = fields.codingPath + [
                    CodingKeys.syllables, FieldName(intValue: error.right.syllableIndex),
                    FieldName(stringValue: error.right.constituent.rawValue), FieldName(intValue: error.right.position)
                ]
                throw DecodingError.dataCorrupted(.init(codingPath: path, debugDescription: error.localizedDescription))
            }
        }

        var annotated: Set<Int> = []
        let entries = try fields.decodeElements(forKey: .syllableTones) { item in
            let annotation = try item.strictContainer(keyedBy: AnnotationKeys.self)
            if annotation.contains(.moraIndex) {
                throw DecodingError.dataCorruptedError(forKey: .moraIndex, in: annotation, debugDescription: "unexpected moraIndex for syllable tone")
            }
            let index = try annotation.decode(Int.self, forKey: .syllableIndex)
            if !word.indices.contains(index) {
                throw DecodingError.dataCorruptedError(
                    forKey: .syllableIndex, in: annotation,
                    debugDescription: LanguageConfigurationError.formSyllableIndexOutOfRange(formID: formID, index: index).message
                )
            }
            if !annotated.insert(index).inserted {
                throw DecodingError.dataCorruptedError(
                    forKey: .syllableIndex, in: annotation, debugDescription: "duplicate tone annotation for syllable at index \(index)"
                )
            }
            let toneKey = try Self.toneKey(in: annotation, decoder: item)
            let tone = try Self.decodeTone(from: annotation, key: toneKey)
            switch tone {
            case let .specified(toneID) where phonology?.toneIDs.contains(toneID) == false:
                throw DecodingError.dataCorruptedError(
                    forKey: toneKey, in: annotation,
                    debugDescription: LanguageConfigurationError.unknownToneAtSyllable(formID: formID, syllableIndex: index, id: toneID).message
                )
            case .specified, .toneless: break
            }
            return (index, tone)
        }
        let syllableTones = Dictionary(uniqueKeysWithValues: entries)
        let moraTones = usesMoraTones
            ? try Self.decodeMoraTones(from: fields, formID: formID, syllables: word, syllableTones: syllableTones, phonology: phonology)
            : [:]
        self.phoneExceptions = usesExceptions ? try Self.decodeExceptions(from: fields, word: word) : [:]
        self.id = formID
        self.moraTones = moraTones
        self.syllables = word
        self.syllableTones = syllableTones
    }

    public func encode(to encoder: Encoder) throws {
        try encode(to: encoder, version: encoder.userInfo[.languageConfigurationVersion] as? Int ?? minimumSchemaVersion)
    }

    /// Returns nil for an unannotated syllable, and throws for an invalid index.
    public func tone(at syllableIndex: Int) throws -> Tone? {
        if !syllables.indices.contains(syllableIndex) {
            throw LanguageConfigurationError.formSyllableIndexOutOfRange(formID: id, index: syllableIndex)
        }
        return syllableTones[syllableIndex]
    }

    func encode(to encoder: Encoder, version: Int) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(syllables, forKey: .syllables)
        var annotations = fields.nestedUnkeyedContainer(forKey: .syllableTones)
        try syllableTones.sorted { $0.key < $1.key }.forEach { index, tone in
            var annotation = annotations.nestedContainer(keyedBy: AnnotationKeys.self)
            try annotation.encode(index, forKey: .syllableIndex)
            try Self.encode(tone, into: &annotation)
        }
        if version >= 14 {
            var exceptions = fields.nestedUnkeyedContainer(forKey: .phoneExceptions)
            try phoneExceptions.sorted { $0.key < $1.key }.forEach { index, exception in
                var row = exceptions.nestedContainer(keyedBy: ExceptionKeys.self)
                try row.encode(index, forKey: .inputIndex)
                try row.encode(exception.phone, forKey: .phone)
                try row.encode(exception.phonemeID, forKey: .phonemeID)
            }
        }
        if version >= 8 {
            var moras = fields.nestedUnkeyedContainer(forKey: .moraTones)
            try moraTones.sortedByAddress.forEach { address, tone in
                var annotation = moras.nestedContainer(keyedBy: AnnotationKeys.self)
                try annotation.encode(address.moraIndex, forKey: .moraIndex)
                try annotation.encode(address.syllableIndex, forKey: .syllableIndex)
                try Self.encode(tone, into: &annotation)
            }
        }
    }

    var minimumSchemaVersion: Int {
        if !phoneExceptions.isEmpty { return 14 }
        return moraTones.isEmpty ? 6 : 8
    }

    func validate(in phonology: Phonology) throws {
        do {
            try phonology.validate(phonologicalWord: syllables)
        } catch let error as PhonotacticError {
            throw LanguageConfigurationError.invalidFormPlacement(formID: id, violation: error)
        } catch let error as NonlocalPhonotacticError {
            let path = ["phonologicalForms", id, "syllables", String(error.right.syllableIndex),
                        error.right.constituent.rawValue, String(error.right.position)]
            throw LanguageConfigurationError.invalidField(languageID: nil, path: path, reason: error.localizedDescription)
        }
        try syllableTones.sorted { $0.key < $1.key }.forEach { index, tone in
            switch tone {
            case let .specified(toneID) where !phonology.toneIDs.contains(toneID):
                throw LanguageConfigurationError.unknownToneAtSyllable(formID: id, syllableIndex: index, id: toneID)
            case .specified, .toneless: break
            }
        }
        var validator = MoraToneValidator(phonology: phonology, syllables: syllables, syllableTones: syllableTones)
        try validator.validate(moraTones, formID: id)
    }
}

extension PhonologicalForm {
    /// The keyed container preserves the original row indices until language-specific validation.
    /// Decoding a native string dictionary first keeps the form IDs literal under key-conversion strategies.
    struct Record: Decodable {
        fileprivate let fields: KeyedDecodingContainer<CodingKeys>
        fileprivate let version: Int?

        init(from decoder: Decoder) throws {
            fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
            version = decoder.userInfo[.languageConfigurationVersion] as? Int
        }
    }
}

fileprivate extension PhonologicalForm {
    enum CodingKeys: String, CodingKey {
        case id, moraTones, phoneExceptions, syllables, syllableTones
    }

    enum ExceptionKeys: String, CodingKey {
        case inputIndex, phone
        case phonemeID = "phoneme"
    }
}

private extension PhonologicalForm {
    enum AnnotationKeys: String, CodingKey {
        case kind, moraIndex, syllableIndex, toneID
        case convertedToneID = "toneId"
    }

    enum AnnotationKind: String, Codable {
        case specified, toneless
    }

    static func decodeExceptions(from fields: KeyedDecodingContainer<CodingKeys>, word: PhonologicalWord) throws -> [Int: PhoneException] {
        let inputs = word.flatMap { $0.onset + $0.nucleus + $0.coda }
        var indices: Set<Int> = []
        let entries = try fields.decodeElements(forKey: .phoneExceptions) { item in
            let row = try item.strictContainer(keyedBy: ExceptionKeys.self)
            let index = try row.decode(Int.self, forKey: .inputIndex)
            if !indices.insert(index).inserted {
                throw DecodingError.dataCorruptedError(forKey: .inputIndex, in: row, debugDescription: "duplicate phone exception at input index \(index)")
            }
            let exception = try PhoneException(phonemeID: row.decode(Phoneme.ID.self, forKey: .phonemeID), phone: row.decode(Phone.self, forKey: .phone))
            if let issue = exception.issue(at: index, in: inputs) {
                throw DecodingError.dataCorruptedError(forKey: issue.field, in: row, debugDescription: issue.reason)
            }
            return (index, exception)
        }
        return Dictionary(uniqueKeysWithValues: entries)
    }

    static func decodeMoraTones(
        from fields: KeyedDecodingContainer<CodingKeys>, formID: String, syllables: PhonologicalWord,
        syllableTones: [Int: Tone], phonology: Phonology?
    ) throws -> [MoraAddress: Tone] {
        var validator = MoraToneValidator(phonology: phonology, syllables: syllables, syllableTones: syllableTones)
        var bearers: Set<MoraAddress> = []
        let entries = try fields.decodeElements(forKey: .moraTones) { item in
            let annotation = try item.strictContainer(keyedBy: AnnotationKeys.self)
            let address = try MoraAddress(
                syllableIndex: annotation.decode(Int.self, forKey: .syllableIndex),
                moraIndex: annotation.decode(Int.self, forKey: .moraIndex)
            )
            if !bearers.insert(address).inserted {
                throw DecodingError.dataCorruptedError(
                    forKey: .moraIndex, in: annotation, debugDescription: "duplicate tone annotation at syllable \(address.syllableIndex), mora \(address.moraIndex)"
                )
            }
            let toneKey = try Self.toneKey(in: annotation, decoder: item)
            let tone = try Self.decodeTone(from: annotation, key: toneKey)
            if let issue = validator.issue(at: address, tone: tone) {
                let path: [CodingKey]
                switch issue {
                case let .analysis(.missingMoraCount(_, syllableIndex, position)):
                    path = fields.codingPath + [
                        CodingKeys.syllables, FieldName(intValue: syllableIndex), FieldName(stringValue: "nucleus"), FieldName(intValue: position)
                    ]
                case .analysis, .moraIndexOutOfRange: path = item.codingPath + [AnnotationKeys.moraIndex]
                case .overlapsSyllableTone, .syllableIndexOutOfRange: path = item.codingPath + [AnnotationKeys.syllableIndex]
                case .unknownTone: path = item.codingPath + [toneKey]
                }
                throw DecodingError.dataCorrupted(.init(
                    codingPath: path, debugDescription: LanguageConfigurationError.invalidMoraTone(formID: formID, address: address, reason: issue).message
                ))
            }
            return (address, tone)
        }
        return Dictionary(uniqueKeysWithValues: entries)
    }

    static func decodeTone(from annotation: KeyedDecodingContainer<AnnotationKeys>, key: AnnotationKeys) throws -> Tone {
        switch try annotation.decode(AnnotationKind.self, forKey: .kind) {
        case .specified:
            return .specified(try annotation.decode(String.self, forKey: key))
        case .toneless:
            if annotation.contains(key) {
                throw DecodingError.dataCorruptedError(forKey: key, in: annotation, debugDescription: "unexpected toneID for toneless annotation")
            }
            return .toneless
        }
    }

    static func encode(_ tone: Tone, into annotation: inout KeyedEncodingContainer<AnnotationKeys>) throws {
        switch tone {
        case let .specified(id):
            try annotation.encode(AnnotationKind.specified, forKey: .kind)
            try annotation.encode(id, forKey: .toneID)
        case .toneless:
            try annotation.encode(AnnotationKind.toneless, forKey: .kind)
        }
    }

    /// Foundation's snake-case decoder maps tone_id to toneId. Versioned files use the exact schema key.
    static func toneKey(in annotation: KeyedDecodingContainer<AnnotationKeys>, decoder: Decoder) throws -> AnnotationKeys {
        guard annotation.contains(.convertedToneID) else { return .toneID }
        if decoder.userInfo[.languageConfigurationVersion] != nil || annotation.contains(.toneID) {
            throw DecodingError.dataCorruptedError(forKey: .convertedToneID, in: annotation, debugDescription: "unexpected toneId field")
        }
        return .convertedToneID
    }
}

private extension PhonologicalForm.PhoneException {
    func issue(at index: Int, in inputs: [Phoneme.ID]) -> (field: PhonologicalForm.ExceptionKeys, reason: String)? {
        if !inputs.indices.contains(index) { return (.inputIndex, "input index \(index) is outside the form") }
        if inputs[index] != phonemeID { return (.phonemeID, "expected phoneme \(phonemeID) at input index \(index), found \(inputs[index])") }
        return nil
    }
}

private struct MoraToneValidator {
    let phonology: Phonology?
    let syllables: PhonologicalWord
    let syllableTones: [Int: PhonologicalForm.Tone]
    var knownPrefixes: [Int: MoraicAnalysis.KnownPrefix] = [:]

    mutating func issue(at address: MoraAddress, tone: PhonologicalForm.Tone) -> LanguageConfigurationError.MoraToneIssue? {
        let index = address.syllableIndex
        if !syllables.indices.contains(index) { return .syllableIndexOutOfRange }
        if address.moraIndex < 0 { return .moraIndexOutOfRange }
        if syllableTones[index] != nil { return .overlapsSyllableTone }
        guard let phonology else { return nil }

        guard let analysis = phonology.moraicAnalysis else { return .analysis(.missingMoraicAnalysis) }
        do {
            let contains = try knownPrefixes[index, default: .init()].contains(
                address, in: syllables[index], analysis: analysis
            )
            if !contains { return .moraIndexOutOfRange }
        } catch {
            return .analysis(error)
        }
        switch tone {
        case let .specified(id) where !phonology.toneIDs.contains(id): return .unknownTone(id: id)
        case .specified, .toneless: return nil
        }
    }

    mutating func validate(_ tones: [MoraAddress: PhonologicalForm.Tone], formID: String) throws {
        try tones.sortedByAddress.forEach { address, tone in
            if let reason = issue(at: address, tone: tone) {
                throw LanguageConfigurationError.invalidMoraTone(formID: formID, address: address, reason: reason)
            }
        }
    }
}

private extension Dictionary where Key == MoraAddress, Value == PhonologicalForm.Tone {
    var sortedByAddress: [Element] {
        sorted { ($0.key.syllableIndex, $0.key.moraIndex) < ($1.key.syllableIndex, $1.key.moraIndex) }
    }
}
