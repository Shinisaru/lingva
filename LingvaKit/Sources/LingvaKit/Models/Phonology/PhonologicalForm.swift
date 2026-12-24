import Foundation

/// A syllabified form with lexical tone associated to particular syllable occurrences.
public struct PhonologicalForm: Codable, Equatable, Identifiable {
    public enum Tone: Equatable {
        case specified(String)
        case toneless
    }

    private enum CodingKeys: String, CodingKey {
        case id, syllables, syllableTones
    }

    public let id: String
    public let syllables: PhonologicalWord
    /// An absent entry at a valid index means that the author has not annotated that occurrence.
    public let syllableTones: [Int: Tone]

    public init(id: String, syllables: PhonologicalWord, syllableTones: [Int: Tone] = [:]) throws {
        if syllables.isEmpty { throw EmptyPhonologicalWordError() }
        if let index = syllableTones.keys.first(where: { !syllables.indices.contains($0) }) {
            throw LanguageConfigurationError.formSyllableIndexOutOfRange(formID: id, index: index)
        }
        self.id = id
        self.syllables = syllables
        self.syllableTones = syllableTones
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, phonology: nil)
    }

    init(from decoder: Decoder, phonology: Phonology?) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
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
                var path: [CodingKey] = decoder.codingPath + [
                    CodingKeys.syllables, FieldName(intValue: error.syllableIndex), FieldName(stringValue: error.constituent.rawValue)
                ]
                if error.reason != .missingPhoneme { path.append(FieldName(intValue: error.position)) }
                throw DecodingError.dataCorrupted(.init(codingPath: path, debugDescription: error.localizedDescription))
            }
        }

        var annotated: Set<Int> = []
        let entries = try fields.decodeElements(forKey: .syllableTones) { item in
            let annotation = try item.strictContainer(keyedBy: AnnotationKeys.self)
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
            let tone: Tone
            switch try annotation.decode(AnnotationKind.self, forKey: .kind) {
            case .specified:
                let toneID = try annotation.decode(String.self, forKey: .toneID)
                if let phonology, !phonology.toneIDs.contains(toneID) {
                    throw DecodingError.dataCorruptedError(
                        forKey: .toneID, in: annotation,
                        debugDescription: LanguageConfigurationError.unknownFormTone(formID: formID, id: toneID).message
                    )
                }
                tone = .specified(toneID)
            case .toneless:
                if annotation.contains(.toneID) {
                    throw DecodingError.dataCorruptedError(forKey: .toneID, in: annotation, debugDescription: "unexpected toneID for toneless annotation")
                }
                tone = .toneless
            }
            return (index, tone)
        }
        self.id = formID
        self.syllables = word
        self.syllableTones = Dictionary(uniqueKeysWithValues: entries)
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(syllables, forKey: .syllables)
        var annotations = fields.nestedUnkeyedContainer(forKey: .syllableTones)
        try syllableTones.sorted { $0.key < $1.key }.forEach { index, tone in
            var annotation = annotations.nestedContainer(keyedBy: AnnotationKeys.self)
            try annotation.encode(index, forKey: .syllableIndex)
            switch tone {
            case let .specified(id):
                try annotation.encode(AnnotationKind.specified, forKey: .kind)
                try annotation.encode(id, forKey: .toneID)
            case .toneless:
                try annotation.encode(AnnotationKind.toneless, forKey: .kind)
            }
        }
    }

    /// Returns nil for an unannotated syllable, and throws for an invalid index.
    public func tone(at syllableIndex: Int) throws -> Tone? {
        if !syllables.indices.contains(syllableIndex) {
            throw LanguageConfigurationError.formSyllableIndexOutOfRange(formID: id, index: syllableIndex)
        }
        return syllableTones[syllableIndex]
    }

    func validate(in phonology: Phonology) throws {
        do {
            try phonology.validate(phonologicalWord: syllables)
        } catch let error as PhonotacticError {
            switch error.reason {
            case let .unknownPhoneme(phonemeID): throw LanguageConfigurationError.unknownFormPhoneme(formID: id, id: phonemeID)
            case .missingPhoneme, .unexpectedPhoneme: throw LanguageConfigurationError.invalidFormPlacement(formID: id, violation: error)
            }
        }
        try syllableTones.values.forEach { tone in
            switch tone {
            case let .specified(toneID) where !phonology.toneIDs.contains(toneID):
                throw LanguageConfigurationError.unknownFormTone(formID: id, id: toneID)
            case .specified, .toneless: break
            }
        }
    }
}

private extension PhonologicalForm {
    enum AnnotationKeys: String, CodingKey {
        case kind, syllableIndex, toneID
    }

    enum AnnotationKind: String, Codable {
        case specified, toneless
    }
}
