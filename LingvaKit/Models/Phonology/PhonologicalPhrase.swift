/// An ordered sequence of form references with one explicit juncture between adjacent words.
/// Addresses count occurrences within this reading, so the same form may occur several times.
public struct PhonologicalPhrase: Codable, Equatable, Identifiable, Sendable {
    public enum Anchor: Codable, Hashable, Sendable {
        /// Zero is the left edge, forms.count the right edge, and an interior index precedes that word.
        case boundary(Int)
        /// Syllable coordinates refer to the authored form, before word-level sequence changes.
        case syllable(word: Int, syllable: Int)
    }

    public enum Boundary: String, Codable, Equatable, Sendable {
        case prosodicBreak, word
    }

    public struct Event: Codable, Hashable, Sendable {
        public let anchor: Anchor
        public let label: String

        public init(label: String, anchor: Anchor) {
            self.anchor = anchor
            self.label = label
        }
    }

    private enum CodingKeys: String, CodingKey {
        case boundaries, forms, id, intonation
    }

    public let boundaries: [Boundary]
    public let forms: [PhonologicalForm.ID]
    public let id: String
    public let intonation: [Event]

    public init(id: String, forms: [PhonologicalForm.ID], boundaries: [Boundary], intonation: [Event] = []) throws {
        if forms.isEmpty { throw Self.invalid(["forms"], "a phrase must contain at least one word") }
        if boundaries.count != forms.count - 1 {
            throw Self.invalid(["boundaries"], "a phrase needs one boundary between each pair of adjacent words")
        }
        var events: Set<Event> = []
        try intonation.enumerated().forEach { index, event in
            let row = ["intonation", String(index)]
            if event.label.isEmpty { throw Self.invalid(row + ["label"], "empty intonation label") }
            if !events.insert(event).inserted { throw Self.invalid(row, "duplicate intonation event") }
            switch event.anchor {
            case let .boundary(edge):
                if !(0...forms.count).contains(edge) {
                    throw Self.invalid(row + ["anchor", "index"], "boundary index is outside the phrase")
                }
                if edge > 0 && edge < forms.count && boundaries[edge - 1] != .prosodicBreak {
                    throw Self.invalid(row + ["anchor", "index"], "an interior boundary tone requires a prosodic break")
                }
            case let .syllable(word, syllable):
                if !forms.indices.contains(word) { throw Self.invalid(row + ["anchor", "word"], "word index is outside the phrase") }
                if syllable < 0 { throw Self.invalid(row + ["anchor", "syllable"], "negative syllable index") }
            }
        }
        self.boundaries = boundaries
        self.forms = forms
        self.id = id
        self.intonation = intonation
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        do {
            try self.init(id: fields.decode(String.self, forKey: .id),
                          forms: fields.decode([PhonologicalForm.ID].self, forKey: .forms),
                          boundaries: fields.decode([Boundary].self, forKey: .boundaries),
                          intonation: fields.decode([Event].self, forKey: .intonation))
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + Self.codingPath(for: path), debugDescription: reason))
        }
    }
}

public extension PhonologicalPhrase {
    /// Validates each occurrence and its accent or boundary label in the owning variety.
    func validate(forms inventory: [PhonologicalForm.ID: PhonologicalForm], profile: PhrasePhonology?) throws {
        _ = try resolvedForms(in: inventory, profile: profile)
    }
}

extension PhonologicalPhrase {
    /// All numeric path components inside one phrase are array indices.
    static func codingPath(for path: [String]) -> [CodingKey] {
        path.map { component in Int(component).map(FieldName.init(intValue:)) ?? FieldName(stringValue: component) }
    }

    func resolvedForms(in inventory: [PhonologicalForm.ID: PhonologicalForm], profile: PhrasePhonology?) throws -> [PhonologicalForm] {
        let words = try forms.enumerated().map { index, id in
            guard let form = inventory[id] else { throw Self.invalid(["forms", String(index)], "unknown phonological form with id `\(id)`") }
            return form
        }
        try intonation.enumerated().forEach { index, event in
            let row = ["intonation", String(index)]
            switch event.anchor {
            case .boundary:
                if profile?.boundaryLabels.contains(event.label) != true {
                    throw Self.invalid(row + ["label"], "unknown boundary label `\(event.label)`")
                }
            case let .syllable(word, syllable):
                if !words[word].syllables.indices.contains(syllable) {
                    throw Self.invalid(row + ["anchor", "syllable"], "syllable index is outside form `\(words[word].id)`")
                }
                if profile?.accentLabels.contains(event.label) != true {
                    throw Self.invalid(row + ["label"], "unknown accent label `\(event.label)`")
                }
            }
        }
        return words
    }
}

private extension PhonologicalPhrase {
    static func invalid(_ path: [String], _ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: nil, path: path, reason: reason)
    }
}

public extension PhonologicalPhrase.Anchor {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .boundary:
            let boundary = try decoder.strictContainer(keyedBy: BoundaryKeys.self)
            self = .boundary(try boundary.decode(Int.self, forKey: .index))
        case .syllable:
            let syllable = try decoder.strictContainer(keyedBy: SyllableKeys.self)
            self = try .syllable(word: syllable.decode(Int.self, forKey: .word), syllable: syllable.decode(Int.self, forKey: .syllable))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .boundary(index):
            try fields.encode(Kind.boundary, forKey: .kind)
            try fields.encode(index, forKey: .index)
        case let .syllable(word, syllable):
            try fields.encode(Kind.syllable, forKey: .kind)
            try fields.encode(syllable, forKey: .syllable)
            try fields.encode(word, forKey: .word)
        }
    }
}

public extension PhonologicalPhrase.Event {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.init(label: try fields.decode(String.self, forKey: .label),
                  anchor: try fields.decode(PhonologicalPhrase.Anchor.self, forKey: .anchor))
    }
}

private extension PhonologicalPhrase.Anchor {
    enum BoundaryKeys: String, CodingKey { case index, kind }
    enum CodingKeys: String, CodingKey { case index, kind, syllable, word }
    enum Kind: String, Codable { case boundary, syllable }
    enum SyllableKeys: String, CodingKey { case kind, syllable, word }
}

private extension PhonologicalPhrase.Event {
    enum CodingKeys: String, CodingKey { case anchor, label }
}
