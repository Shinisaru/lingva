public extension WritingDescription {
    /// Selects one word occurrence in the reading addressed by an authored spelling link.
    struct ReadingSpellingTarget: Equatable, Sendable {
        public let grammaticalWordID: String
        public let linkID: String
        public let reading: PreparedGrammaticalReading
        public let wholeForms: [WordStructure.WholeFormCoverage]

        public init(
            linkID: String, reading: PreparedGrammaticalReading, grammaticalWordID: String,
            wholeForms: [WordStructure.WholeFormCoverage] = []
        ) {
            self.grammaticalWordID = grammaticalWordID
            self.linkID = linkID
            self.reading = reading
            self.wholeForms = wholeForms
        }
    }

    struct ReadingSpellingConventionCheck: Equatable, Sendable {
        public let check: SpellingConventionCheck
        public let grammaticalWordID: String
        public let readingID: String
        /// The effective sequence supplied by the reading. The result's link retains its authored targets.
        public let spokenFormIDs: [PhonologicalForm.ID]

        public init(
            check: SpellingConventionCheck, readingID: String, grammaticalWordID: String, spokenFormIDs: [PhonologicalForm.ID]
        ) {
            self.check = check
            self.grammaticalWordID = grammaticalWordID
            self.readingID = readingID
            self.spokenFormIDs = spokenFormIDs
        }
    }

    /// Checks the selected group using grammatical evidence from the selected word in a validated reading.
    static func checkReadingSpellingConvention(
        _ convention: SpellingConvention, for target: ReadingSpellingTarget, unitPositions: [Int],
        alignment: SpellingAlignment? = nil, in language: Language, words: WordStructure,
        systems: [WritingSystem], links: [Link]
    ) throws -> ReadingSpellingConventionCheck {
        try checkSelectedReadingSpelling(convention, for: target, unitPositions: unitPositions, alignment: alignment,
                                         in: language, words: words, systems: systems, links: links, registeredReadings: nil)
    }

    /// Validates alignment spans against the underlying occurrences owned by the selected word.
    /// The span's form index addresses the full linked reading, including repeated spoken-form IDs.
    static func validateReadingAlignment(
        _ alignment: SpellingAlignment, for target: ReadingSpellingTarget, in language: Language, words: WordStructure,
        systems: [WritingSystem], links: [Link]
    ) throws {
        let scope = try readingSpellingScope(for: target, in: language, words: words, systems: systems, links: links)
        try scope.validate(alignment, in: language)
    }
}

extension WritingDescription {
    struct ReadingSpellingWordEvidence {
        let detailedSpans: [Int: [PreparedGrammaticalReading.Span]]
        let wholePositions: Set<Int>

        init(spans: [PreparedGrammaticalReading.Span], wholePositions: Set<Int>) {
            detailedSpans = Dictionary(grouping: spans, by: \.wordIndex)
            self.wholePositions = wholePositions
        }
    }

    static func checkSelectedReadingSpelling(
        _ convention: SpellingConvention, for target: ReadingSpellingTarget, unitPositions: [Int],
        alignment: SpellingAlignment?, in language: Language, words: WordStructure, systems: [WritingSystem], links: [Link],
        registeredReadings: [String: PreparedGrammaticalReading]?
    ) throws -> ReadingSpellingConventionCheck {
        let scope = try readingSpellingScope(for: target, in: language, words: words, systems: systems, links: links)
        try validateSpellingConvention(convention, languageID: target.reading.languageID, systems: systems, links: links,
                                       in: language, reading: target.reading, registeredReadings: registeredReadings)
        let evidence = try words.featureSite(target.grammaticalWordID, in: target.reading, path: ["grammaticalWordID"])
        let features = evidence.categories.reduce(into: [String: PreparedGrammaticalReading.Feature.Value]()) { result, category in
            result[category] = evidence.value(for: category)
        }
        let context = SpellingConvention.Context(entryID: evidence.entry?.id, features: features)
        let alignment = alignment ?? .init(languageID: language.id, linkID: target.linkID, groups: [])
        try withConventionAlignmentDiagnostics { try scope.validate(alignment, in: language) }
        let check = try evaluateSpellingConvention(
            convention, link: scope.link, system: scope.system, unitIDs: scope.unitIDs, formIDs: scope.formIDs,
            unitPositions: unitPositions, context: context, alignment: alignment, in: language
        )
        return .init(check: check, readingID: target.reading.id, grammaticalWordID: target.grammaticalWordID,
                     spokenFormIDs: scope.formIDs)
    }
}

private extension WritingDescription {
    struct ReadingSpellingScope {
        let formIDs: [PhonologicalForm.ID]
        let link: Link
        let linkIndex: Int
        let ownership: ReadingSpellingWordEvidence
        let system: WritingSystem
        let unitIDs: [String]
    }

    static func readingSpellingScope(
        for target: ReadingSpellingTarget, in language: Language, words: WordStructure, systems: [WritingSystem], links: [Link]
    ) throws -> ReadingSpellingScope {
        var ids: Set<String> = []
        try links.enumerated().forEach { index, link in
            if link.id.isEmpty || !ids.insert(link.id).inserted {
                throw ValidationError(path: ["links", String(index), "id"], reason: "link ID must be nonempty and unique")
            }
        }
        guard let linkIndex = links.firstIndex(where: { $0.id == target.linkID }) else {
            throw ValidationError(path: ["linkID"], reason: "unknown writing link")
        }
        let link = links[linkIndex]
        do {
            try validateReadingLinks([link], to: target.reading, in: language, words: words, systems: systems,
                                     wholeForms: target.wholeForms)
        } catch let error as ValidationError {
            if error.path.starts(with: ["links", "0"]) {
                throw ValidationError(path: ["links", String(linkIndex)] + error.path.dropFirst(2), reason: error.reason)
            }
            throw error
        }
        guard let system = systems.first(where: { $0.id == link.systemID }),
              let unitIDs = system.spellings.first(where: { $0.id == link.spellingID })?.unitIDs else {
            throw ValidationError(path: ["linkID"], reason: "alignment requires an explicit written unit sequence")
        }
        if !target.reading.words.contains(where: { $0.id == target.grammaticalWordID }) {
            throw ValidationError(path: ["grammaticalWordID"], reason: "unknown word in the linked reading")
        }
        let whole = target.wholeForms.first { $0.grammaticalWordID == target.grammaticalWordID }
        let wholePositions = Set(whole?.spokenPositions.map(\.wordIndex) ?? [])
        let spans = target.reading.morphemes.filter { $0.grammaticalWordID == target.grammaticalWordID }.flatMap(\.spans)
        let ownership = ReadingSpellingWordEvidence(spans: spans, wholePositions: wholePositions)
        try ownership.validateSpokenMaterial()
        return ReadingSpellingScope(formIDs: target.reading.phrase.forms, link: link, linkIndex: linkIndex,
                                    ownership: ownership, system: system, unitIDs: unitIDs)
    }
}

extension WritingDescription.ReadingSpellingWordEvidence {
    func owns(_ span: WritingDescription.SpellingAlignment.SegmentSpan) -> Bool {
        if wholePositions.contains(span.formIndex) { return true }
        let ownedCount = detailedSpans[span.formIndex, default: []].reduce(0) { count, piece in
            count + piece.segments.clamped(to: span.segments).count
        }
        return ownedCount == span.segments.count
    }

    func validateSpokenMaterial() throws {
        if wholePositions.isEmpty && detailedSpans.isEmpty {
            throw WritingDescription.ValidationError(path: ["grammaticalWordID"], reason: "the selected grammatical word has no spoken material")
        }
    }
}

private extension WritingDescription.ReadingSpellingScope {
    func validate(_ alignment: WritingDescription.SpellingAlignment, in language: Language) throws {
        if alignment.languageID != language.id {
            throw WritingDescription.ValidationError(path: ["languageID"], reason: "alignment belongs to another variety")
        }
        if alignment.linkID != link.id {
            throw WritingDescription.ValidationError(path: ["linkID"], reason: "alignment belongs to another writing link")
        }
        try WritingDescription.validateResolvedAlignment(
            alignment, unitIndices: unitIDs.indices, formIDs: formIDs, linkIndex: linkIndex, in: language, ownsSpan: ownership.owns
        )
    }
}
