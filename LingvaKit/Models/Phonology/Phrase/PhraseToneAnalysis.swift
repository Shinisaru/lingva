/// Authored tone occurrences and the operations that apply to them in one phrase reading.
public struct PhraseToneAnalysis: Codable, Equatable, Sendable {
    /// An input bearer addressed before word-level sequence processes.
    public enum Bearer: Codable, Hashable, Sendable {
        case mora(word: Int, syllable: Int, mora: Int)
        case syllable(word: Int, syllable: Int)
    }

    /// Dock floating grammatical occurrences on the final surviving source syllable of one word.
    /// A word with no surviving source syllable leaves these occurrences floating.
    public struct Docking: Codable, Equatable, Sendable {
        public enum Mode: String, Codable, Equatable, Sendable {
            case append, appendCoalescing, replace
        }

        public let mode: Mode
        public let occurrenceIDs: [Occurrence.ID]
        public let word: Int

        public init(word: Int, occurrenceIDs: [Occurrence.ID], mode: Mode) {
            self.mode = mode
            self.occurrenceIDs = occurrenceIDs
            self.word = word
        }
    }

    /// A single tone event. Several bearers can share it, and an empty association list leaves it floating.
    public struct Occurrence: Codable, Equatable, Identifiable, Sendable {
        public let bearers: [Bearer]
        public let id: String
        public let source: Source
        public let toneID: String

        public init(id: String, toneID: String, source: Source, bearers: [Bearer]) {
            self.bearers = bearers
            self.id = id
            self.source = source
            self.toneID = toneID
        }
    }

    public enum Source: String, Codable, Equatable, Sendable {
        case grammatical, lexical
    }

    private enum CodingKeys: String, CodingKey { case dockings, occurrences, sandhiCycles, tonelessBearers }

    public let dockings: [Docking]
    /// Occurrence order is the order of targets on a shared bearer.
    public let occurrences: [Occurrence]
    /// Supplied prosodic tier IDs, from fine to broad, one cycle per ID.
    public let sandhiCycles: [String]
    /// Explicit absences of tone. An unlisted bearer may be unannotated.
    public let tonelessBearers: [Bearer]

    public init(
        occurrences: [Occurrence] = [], tonelessBearers: [Bearer] = [], dockings: [Docking] = [], sandhiCycles: [String] = []
    ) {
        self.dockings = dockings
        self.occurrences = occurrences
        self.sandhiCycles = sandhiCycles
        self.tonelessBearers = tonelessBearers
    }
}

public extension PhraseToneAnalysis {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.init(
            occurrences: try fields.decode([Occurrence].self, forKey: .occurrences),
            tonelessBearers: try fields.decode([Bearer].self, forKey: .tonelessBearers),
            dockings: try fields.decode([Docking].self, forKey: .dockings),
            sandhiCycles: try fields.decode([String].self, forKey: .sandhiCycles)
        )
        do {
            try validate()
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath + PhonologicalPhrase.codingPath(for: Array(path.dropFirst())),
                debugDescription: reason
            ))
        }
    }

    func encode(to encoder: Encoder) throws {
        do {
            try validate()
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw EncodingError.invalidValue(self, .init(
                codingPath: encoder.codingPath + PhonologicalPhrase.codingPath(for: Array(path.dropFirst())),
                debugDescription: reason
            ))
        }
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(dockings, forKey: .dockings)
        try fields.encode(occurrences, forKey: .occurrences)
        try fields.encode(sandhiCycles, forKey: .sandhiCycles)
        try fields.encode(tonelessBearers, forKey: .tonelessBearers)
    }
}

extension PhraseToneAnalysis {
    func validate(forms: [PhonologicalForm], phonology: Phonology? = nil) throws {
        let lexicalTones = occurrences.enumerated().flatMap { row in
            row.element.bearers.enumerated().map {
                (bearer: $0.element, path: ["occurrences", String(row.offset), "bearers", String($0.offset)], pitched: true)
            }
        }
        let emptyBearers = tonelessBearers.enumerated().map {
            (bearer: $0.element, path: ["tonelessBearers", String($0.offset)], pitched: false)
        }
        if let phonology {
            try occurrences.enumerated().forEach { index, occurrence in
                if !phonology.toneIDs.contains(occurrence.toneID) {
                    throw Self.invalid(["occurrences", String(index), "tone"], "unknown tone `\(occurrence.toneID)`")
                }
            }
        }
        var knownPrefixes: [Bearer: MoraicAnalysis.KnownPrefix] = [:]
        try (lexicalTones + emptyBearers).forEach { annotation in
            let (word, syllable, mora) = annotation.bearer.indices
            let form = forms[word]
            if !form.syllables.indices.contains(syllable) {
                throw Self.invalid(annotation.path + ["syllable"], "syllable index is outside form `\(form.id)`")
            }
            let lexicalTone: PhonologicalForm.Tone? = switch annotation.bearer {
            case .syllable: form.syllableTones[syllable]
            case let .mora(_, _, index): form.moraTones[.init(syllableIndex: syllable, moraIndex: index)]
            }
            if let lexicalTone, annotation.pitched == (lexicalTone == .toneless) {
                throw Self.invalid(annotation.path, "phrase annotation conflicts with lexical tone status on this bearer")
            }
            guard let mora, let phonology else { return }
            let host = Bearer.syllable(word: word, syllable: syllable)
            let contains: Bool
            do {
                guard let analysis = phonology.moraicAnalysis else { throw ProsodyError.missingMoraicAnalysis }
                contains = try knownPrefixes[host, default: .init()].contains(
                    MoraAddress(syllableIndex: syllable, moraIndex: mora), in: form.syllables[syllable], analysis: analysis
                )
            } catch {
                throw Self.invalid(annotation.path + ["mora"], "cannot resolve a mora in form `\(form.id)`: \(error)")
            }
            if !contains {
                throw Self.invalid(annotation.path + ["mora"], "mora index is outside syllable \(syllable) of form `\(form.id)`")
            }
        }
    }

    func validate(phrasing: [PhonologicalPhrase.ProsodicTier]? = nil, wordCount: Int? = nil) throws {
        var ids: [Occurrence.ID: Occurrence] = [:]
        try occurrences.enumerated().forEach { index, occurrence in
            let row = ["occurrences", String(index)]
            if occurrence.id.isEmpty { throw Self.invalid(row + ["id"], "empty tone occurrence ID") }
            if ids.updateValue(occurrence, forKey: occurrence.id) != nil {
                throw Self.invalid(row + ["id"], "duplicate tone occurrence `\(occurrence.id)`")
            }
            if occurrence.toneID.isEmpty { throw Self.invalid(row + ["tone"], "empty tone ID") }
            try Self.validate(occurrence.bearers, at: row + ["bearers"], wordCount: wordCount)
        }
        try Self.validate(tonelessBearers, at: ["tonelessBearers"], wordCount: wordCount)
        let associated = Set(occurrences.flatMap(\.bearers))
        if let index = tonelessBearers.firstIndex(where: { associated.contains($0) }) {
            throw Self.invalid(["tonelessBearers", String(index)], "a bearer cannot be both toned and toneless")
        }
        var docked: Set<Occurrence.ID> = []
        try dockings.enumerated().forEach { index, docking in
            let row = ["dockings", String(index)]
            if docking.word < 0 || wordCount.map({ docking.word >= $0 }) == true {
                throw Self.invalid(row + ["word"], "word index is outside the phrase")
            }
            if docking.occurrenceIDs.isEmpty {
                throw Self.invalid(row + ["occurrences"], "docking requires at least one tone occurrence")
            }
            try docking.occurrenceIDs.enumerated().forEach { offset, id in
                let field = row + ["occurrences", String(offset)]
                guard let occurrence = ids[id] else { throw Self.invalid(field, "unknown tone occurrence `\(id)`") }
                if occurrence.source != .grammatical || !occurrence.bearers.isEmpty {
                    throw Self.invalid(field, "docking requires a floating grammatical tone occurrence")
                }
                if !docked.insert(id).inserted { throw Self.invalid(field, "tone occurrence `\(id)` is already docked") }
            }
        }
        let levels = phrasing.map { Dictionary(uniqueKeysWithValues: $0.enumerated().map { ($0.element.id, $0.offset) }) }
        var previousLevel = -1
        var seen: Set<String> = []
        try sandhiCycles.enumerated().forEach { index, id in
            let path = ["sandhiCycles", String(index)]
            if id.isEmpty { throw Self.invalid(path, "empty prosodic level ID") }
            if !seen.insert(id).inserted { throw Self.invalid(path, "duplicate sandhi cycle `\(id)`") }
            guard let levels else { return }
            guard let level = levels[id] else { throw Self.invalid(path, "unknown supplied prosodic level `\(id)`") }
            if level <= previousLevel { throw Self.invalid(path, "sandhi cycles must follow prosodic levels from fine to broad") }
            previousLevel = level
        }
    }
}

private extension PhraseToneAnalysis {
    static func invalid(_ path: [String], _ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: nil, path: ["toneAnalysis"] + path, reason: reason)
    }

    static func validate(_ bearers: [Bearer], at path: [String], wordCount: Int?) throws {
        var seen: Set<Bearer> = []
        try bearers.enumerated().forEach { index, bearer in
            let row = path + [String(index)]
            let (word, syllable, mora) = bearer.indices
            if word < 0 || wordCount.map({ word >= $0 }) == true {
                throw invalid(row + ["word"], "word index is outside the phrase")
            }
            if syllable < 0 { throw invalid(row + ["syllable"], "negative syllable index") }
            if let mora, mora < 0 { throw invalid(row + ["mora"], "negative mora index") }
            if !seen.insert(bearer).inserted { throw invalid(row, "duplicate tone bearer") }
        }
    }
}

public extension PhraseToneAnalysis.Bearer {
    init(from decoder: Decoder) throws {
        let tag = try decoder.container(keyedBy: CodingKeys.self).decode(Kind.self, forKey: .kind)
        switch tag {
        case .mora:
            let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
            self = .mora(word: try fields.decode(Int.self, forKey: .word),
                         syllable: try fields.decode(Int.self, forKey: .syllable),
                         mora: try fields.decode(Int.self, forKey: .mora))
        case .syllable:
            let fields = try decoder.strictContainer(keyedBy: SyllableKeys.self)
            self = .syllable(word: try fields.decode(Int.self, forKey: .word),
                             syllable: try fields.decode(Int.self, forKey: .syllable))
        }
    }

    func encode(to encoder: Encoder) throws {
        let (word, syllable, mora) = indices
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(mora == nil ? Kind.syllable : .mora, forKey: .kind)
        try fields.encodeIfPresent(mora, forKey: .mora)
        try fields.encode(syllable, forKey: .syllable)
        try fields.encode(word, forKey: .word)
    }
}

public extension PhraseToneAnalysis.Docking {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.init(word: try fields.decode(Int.self, forKey: .word),
                  occurrenceIDs: try fields.decode([PhraseToneAnalysis.Occurrence.ID].self, forKey: .occurrences),
                  mode: try fields.decode(Mode.self, forKey: .mode))
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(mode, forKey: .mode)
        try fields.encode(occurrenceIDs, forKey: .occurrences)
        try fields.encode(word, forKey: .word)
    }
}

public extension PhraseToneAnalysis.Occurrence {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.init(id: try fields.decode(String.self, forKey: .id),
                  toneID: try fields.decode(String.self, forKey: .tone),
                  source: try fields.decode(PhraseToneAnalysis.Source.self, forKey: .source),
                  bearers: try fields.decode([PhraseToneAnalysis.Bearer].self, forKey: .bearers))
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(bearers, forKey: .bearers)
        try fields.encode(id, forKey: .id)
        try fields.encode(source, forKey: .source)
        try fields.encode(toneID, forKey: .tone)
    }
}

extension PhraseToneAnalysis.Bearer {
    var indices: (word: Int, syllable: Int, mora: Int?) {
        switch self {
        case let .mora(word, syllable, mora): (word, syllable, mora)
        case let .syllable(word, syllable): (word, syllable, nil)
        }
    }
}

private extension PhraseToneAnalysis.Bearer {
    enum CodingKeys: String, CodingKey { case kind, mora, syllable, word }
    enum Kind: String, Codable { case mora, syllable }
    enum SyllableKeys: String, CodingKey { case kind, syllable, word }
}

private extension PhraseToneAnalysis.Docking {
    enum CodingKeys: String, CodingKey { case mode, occurrences, word }
}

private extension PhraseToneAnalysis.Occurrence {
    enum CodingKeys: String, CodingKey { case bearers, id, source, tone }
}
