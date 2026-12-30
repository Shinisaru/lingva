/// An ordered sequence of form references with one explicit juncture between adjacent words.
/// Addresses count occurrences within this reading, so the same form may occur several times.
public struct PhonologicalPhrase: Codable, Equatable, Identifiable, Sendable {
    public enum Anchor: Codable, Hashable, Sendable {
        /// Zero is the left edge, forms.count the right edge, and an interior index precedes that word.
        case boundary(Int)
        /// A word edge in a named tier, including the tier's implicit outer edges.
        case prosodicEdge(level: String, index: Int)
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

    /// Word junctures that partition this reading into groups at one named level.
    public struct ProsodicTier: Codable, Equatable, Sendable {
        /// Interior edges only. The first and last edges of the reading are implicit.
        public let breaks: Set<Int>
        public let id: String

        public init(id: String, breaks: Set<Int>) {
            self.breaks = breaks
            self.id = id
        }
    }

    private enum CodingKeys: String, CodingKey {
        case boundaries, forms, id, intonation, phrasing, toneAnalysis
    }

    public let boundaries: [Boundary]
    public let forms: [PhonologicalForm.ID]
    public let id: String
    public let intonation: [Event]
    /// Ordered from the most finely divided level to the broadest.
    public let phrasing: [ProsodicTier]
    public let toneAnalysis: PhraseToneAnalysis?

    public init(id: String, forms: [PhonologicalForm.ID], boundaries: [Boundary], intonation: [Event] = []) throws {
        try self.init(id: id, forms: forms, boundaries: boundaries, intonation: intonation, phrasing: [])
    }

    public init(
        id: String, forms: [PhonologicalForm.ID], boundaries: [Boundary], intonation: [Event] = [],
        phrasing: [ProsodicTier]
    ) throws {
        try self.init(id: id, forms: forms, boundaries: boundaries, intonation: intonation, phrasing: phrasing, toneAnalysis: nil)
    }

    public init(
        id: String, forms: [PhonologicalForm.ID], boundaries: [Boundary], intonation: [Event] = [],
        phrasing: [ProsodicTier] = [], toneAnalysis: PhraseToneAnalysis?
    ) throws {
        try self.init(id: id, forms: forms, boundaries: boundaries, intonation: intonation,
                      phrasing: phrasing, breakOrder: nil, toneAnalysis: toneAnalysis)
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        if fields.contains(.phrasing), let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 19 {
            throw DecodingError.dataCorruptedError(
                forKey: .phrasing, in: fields, debugDescription: "phrasing requires configuration schema version 19"
            )
        }
        if fields.contains(.toneAnalysis), let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 21 {
            throw DecodingError.dataCorruptedError(
                forKey: .toneAnalysis, in: fields, debugDescription: "toneAnalysis requires configuration schema version 21"
            )
        }
        do {
            let tiers = fields.contains(.phrasing)
                ? try fields.decodeElements(forKey: .phrasing, using: ProsodicTier.decodeOrdered)
                : []
            try self.init(id: fields.decode(String.self, forKey: .id),
                          forms: fields.decode([PhonologicalForm.ID].self, forKey: .forms),
                          boundaries: fields.decode([Boundary].self, forKey: .boundaries),
                          intonation: fields.decode([Event].self, forKey: .intonation),
                          phrasing: tiers.map(\.tier), breakOrder: tiers.map(\.breaks),
                          toneAnalysis: fields.contains(.toneAnalysis) ? fields.decode(PhraseToneAnalysis.self, forKey: .toneAnalysis) : nil)
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + Self.codingPath(for: path), debugDescription: reason))
        }
    }

    private init(
        id: String, forms: [PhonologicalForm.ID], boundaries: [Boundary], intonation: [Event],
        phrasing: [ProsodicTier], breakOrder: [[Int]]?, toneAnalysis: PhraseToneAnalysis?
    ) throws {
        if forms.isEmpty { throw Self.invalid(["forms"], "a phrase must contain at least one word") }
        if boundaries.count != forms.count - 1 {
            throw Self.invalid(["boundaries"], "a phrase needs one boundary between each pair of adjacent words")
        }
        let tiers = try Self.validatedTiers(phrasing, wordCount: forms.count, breakOrder: breakOrder)
        try toneAnalysis?.validate(phrasing: phrasing, wordCount: forms.count)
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
            case let .prosodicEdge(level, edge):
                guard let breaks = tiers[level] else {
                    throw Self.invalid(row + ["anchor", "level"], "unknown prosodic level `\(level)`")
                }
                if edge != 0 && edge != forms.count && !breaks.contains(edge) {
                    throw Self.invalid(row + ["anchor", "index"], "index is not an edge of prosodic level `\(level)`")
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
        self.phrasing = phrasing
        self.toneAnalysis = toneAnalysis
    }
}

public extension PhonologicalPhrase {
    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(boundaries, forKey: .boundaries)
        try fields.encode(forms, forKey: .forms)
        try fields.encode(id, forKey: .id)
        try fields.encode(intonation, forKey: .intonation)
        if !phrasing.isEmpty { try fields.encode(phrasing, forKey: .phrasing) }
        try fields.encodeIfPresent(toneAnalysis, forKey: .toneAnalysis)
    }

    /// Validates each occurrence and its accent or boundary label in the owning variety.
    func validate(forms inventory: [PhonologicalForm.ID: PhonologicalForm], profile: PhrasePhonology?) throws {
        _ = try resolvedForms(in: inventory, profile: profile)
    }

    /// Also validates tone IDs and input mora coordinates against the owning variety.
    func validateReading(forms inventory: [PhonologicalForm.ID: PhonologicalForm], phonology: Phonology) throws {
        _ = try resolvedForms(in: inventory, profile: phonology.phrasePhonology, phonology: phonology)
    }
}

extension PhonologicalPhrase {
    /// All numeric path components inside one phrase are array indices.
    static func codingPath(for path: [String]) -> [CodingKey] {
        path.map { component in Int(component).map(FieldName.init(intValue:)) ?? FieldName(stringValue: component) }
    }

    /// The schema version needed by this phrase when embedded in a language.
    var minimumSchemaVersion: Int {
        if toneAnalysis != nil { return 21 }
        return phrasing.isEmpty ? 15 : 19
    }

    /// True for a juncture within one group, false at a group edge, or nil when the level is unsupplied.
    func allowsJuncture(_ boundary: Int, in level: String) -> Bool? {
        guard (1..<forms.count).contains(boundary) else { return nil }
        return phrasing.first { $0.id == level }.map { !$0.breaks.contains(boundary) }
    }

    func resolvedForms(
        in inventory: [PhonologicalForm.ID: PhonologicalForm], profile: PhrasePhonology?, phonology: Phonology? = nil
    ) throws -> [PhonologicalForm] {
        let words = try forms.enumerated().map { index, id in
            guard let form = inventory[id] else { throw Self.invalid(["forms", String(index)], "unknown phonological form with id `\(id)`") }
            return form
        }
        try intonation.enumerated().forEach { index, event in
            let row = ["intonation", String(index)]
            switch event.anchor {
            case .boundary, .prosodicEdge:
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
        try toneAnalysis?.validate(forms: words, phonology: phonology)
        return words
    }
}

private extension PhonologicalPhrase {
    static func invalid(_ path: [String], _ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: nil, path: path, reason: reason)
    }

    static func validatedTiers(
        _ tiers: [ProsodicTier], wordCount: Int, breakOrder: [[Int]]?
    ) throws -> [String: Set<Int>] {
        try tiers.enumerated().reduce(into: [:]) { result, entry in
            let (index, tier) = entry
            let row = ["phrasing", String(index)]
            if tier.id.isEmpty {
                throw invalid(row + ["id"], "a prosodic level must have a nonempty ID")
            }
            if result[tier.id] != nil {
                throw invalid(row + ["id"], "duplicate prosodic level `\(tier.id)`")
            }
            let breaks = breakOrder?[index] ?? tier.breaks.sorted()
            let breakPath = row + ["breaks"]
            if let offset = breaks.firstIndex(where: { !(1..<wordCount).contains($0) }) {
                let path = breakOrder == nil ? breakPath : breakPath + [String(offset)]
                throw invalid(path, "prosodic break \(breaks[offset]) is not an interior word juncture")
            }
            if index > 0, let offset = breaks.firstIndex(where: { !tiers[index - 1].breaks.contains($0) }) {
                let path = breakOrder == nil ? breakPath : breakPath + [String(offset)]
                throw invalid(path, "a broader level must place its breaks at edges of the finer level")
            }
            result[tier.id] = tier.breaks
        }
    }
}

public extension PhonologicalPhrase.Anchor {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .boundary:
            let boundary = try decoder.strictContainer(keyedBy: BoundaryKeys.self)
            self = .boundary(try boundary.decode(Int.self, forKey: .index))
        case .prosodicEdge:
            if let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 19 {
                throw DecodingError.dataCorruptedError(
                    forKey: .kind, in: fields, debugDescription: "prosodicEdge requires configuration schema version 19"
                )
            }
            let edge = try decoder.strictContainer(keyedBy: ProsodicEdgeKeys.self)
            self = try .prosodicEdge(level: edge.decode(String.self, forKey: .level), index: edge.decode(Int.self, forKey: .index))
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
        case let .prosodicEdge(level, index):
            try fields.encode(Kind.prosodicEdge, forKey: .kind)
            try fields.encode(index, forKey: .index)
            try fields.encode(level, forKey: .level)
        case let .syllable(word, syllable):
            try fields.encode(Kind.syllable, forKey: .kind)
            try fields.encode(syllable, forKey: .syllable)
            try fields.encode(word, forKey: .word)
        }
    }
}

extension PhonologicalPhrase.Anchor {
    var boundaryIndex: Int? {
        switch self {
        case let .boundary(index), let .prosodicEdge(_, index): index
        case .syllable: nil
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

public extension PhonologicalPhrase.ProsodicTier {
    init(from decoder: Decoder) throws {
        self = try Self.decodeOrdered(from: decoder).tier
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(breaks.sorted(), forKey: .breaks)
        try fields.encode(id, forKey: .id)
    }
}

private extension PhonologicalPhrase.Anchor {
    enum BoundaryKeys: String, CodingKey { case index, kind }
    enum CodingKeys: String, CodingKey { case index, kind, level, syllable, word }
    enum Kind: String, Codable { case boundary, prosodicEdge, syllable }
    enum ProsodicEdgeKeys: String, CodingKey { case index, kind, level }
    enum SyllableKeys: String, CodingKey { case kind, syllable, word }
}

private extension PhonologicalPhrase.Event {
    enum CodingKeys: String, CodingKey { case anchor, label }
}

fileprivate extension PhonologicalPhrase.ProsodicTier {
    private enum CodingKeys: String, CodingKey { case breaks, id }

    static func decodeOrdered(from decoder: Decoder) throws -> (tier: Self, breaks: [Int]) {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let id = try fields.decode(String.self, forKey: .id)
        let breaks = try fields.decode([Int].self, forKey: .breaks)
        let unique = try breaks.enumerated().reduce(into: Set<Int>()) { values, entry in
            if !values.insert(entry.element).inserted {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: fields.codingPath + [CodingKeys.breaks, FieldName(intValue: entry.offset)],
                    debugDescription: "duplicate value `\(entry.element)` in breaks"
                ))
            }
        }
        return (Self(id: id, breaks: unique), breaks)
    }
}
