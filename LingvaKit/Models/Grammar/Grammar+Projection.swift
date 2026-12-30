public extension Grammar {
    /// A validated phonology overlay and its correspondence to the prepared reading.
    struct Projection: Equatable, Sendable {
        public let analysis: AnalyzedPhonologicalPhrase
        /// Local occurrence IDs in the order used by analyzed phonology traces.
        public let morphemeOccurrenceIDs: [String]
        public let reading: PreparedGrammaticalReading
        private let overlayIndices: [String: Int]

        public init(grammar: Grammar, reading: PreparedGrammaticalReading, language: Language) throws {
            try grammar.validate(reading)
            try grammar.validateBinding(to: language)
            let phrase = reading.phrase
            let forms = try phrase.resolvedForms(in: language.phonologicalForms, profile: language.phonology.phrasePhonology,
                                                 phonology: language.phonology)
            let authored = reading.authoredPhonologyOccurrences
            // Validate coverage before sorting so error indices still address the supplied reading.
            _ = try AnalyzedPhonologicalPhrase.segmentOwners(in: forms, morphemes: authored)
            let spans = authored.map { $0.spans.sorted(by: Self.precedes) }
            let order = authored.indices.sorted { Self.precedes(spans[$0][0], spans[$1][0]) }
            self.analysis = try AnalyzedPhonologicalPhrase(phrase: phrase, morphemes: order.map { index in
                let occurrence = authored[index]
                return .init(grammaticalWordID: occurrence.grammaticalWordID, morphemeID: occurrence.morphemeID,
                             prosodicHost: occurrence.prosodicHost, spans: spans[index])
            })
            self.morphemeOccurrenceIDs = order.map { reading.morphemes[$0].id }
            self.reading = reading
            self.overlayIndices = Dictionary(uniqueKeysWithValues: morphemeOccurrenceIDs.enumerated().map { ($0.element, $0.offset) })
        }
    }

    /// Validates the prepared reading and prepares it for the supplied language's analyzed phrase APIs.
    func project(_ reading: PreparedGrammaticalReading, in language: Language) throws -> Projection {
        try Projection(grammar: self, reading: reading, language: language)
    }
}

public extension Grammar.Projection {
    /// The trace occurrence index for a reading-local morpheme occurrence ID.
    func overlayIndex(for occurrenceID: String) -> Int? {
        overlayIndices[occurrenceID]
    }
}

extension Grammar {
    func validateBinding(to language: Language) throws {
        if languageID != language.id {
            throw ValidationError(path: ["languageID"], reason: "phonology belongs to another variety")
        }
        try language.phonology.grammaticalRules.enumerated().forEach { index, rule in
            if morphemes[rule.precedingMorphemeID] == nil {
                throw ValidationError(path: ["grammaticalRules", String(index), "precedingMorphemeID"],
                                      reason: "unknown morpheme `\(rule.precedingMorphemeID)`")
            }
        }
    }
}

extension PreparedGrammaticalReading {
    var authoredPhonologyOccurrences: [AnalyzedPhonologicalPhrase.MorphemeOccurrence] {
        morphemes.map { occurrence in
            .init(grammaticalWordID: occurrence.grammaticalWordID, morphemeID: occurrence.morphemeID,
                  prosodicHost: occurrence.prosodicHost?.wordIndex, spans: occurrence.spans.map {
                      .init(wordIndex: $0.wordIndex, segments: $0.segments)
                  })
        }
    }
}

private extension Grammar.Projection {
    static func precedes(_ left: AnalyzedPhonologicalPhrase.Span, _ right: AnalyzedPhonologicalPhrase.Span) -> Bool {
        (left.wordIndex, left.segments.lowerBound) < (right.wordIndex, right.segments.lowerBound)
    }
}
