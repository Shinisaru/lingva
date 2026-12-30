public extension WritingDescription {
    struct StoredAlignment: Equatable, Sendable {
        public enum Target: Hashable, Sendable {
            case direct
            case reading(readingID: String, grammaticalWordID: String)
        }

        public let alignment: SpellingAlignment
        public let target: Target

        public init(alignment: SpellingAlignment, target: Target) {
            self.alignment = alignment
            self.target = target
        }
    }

    /// Checks a saved convention on direct speech using the caller's context and the link's saved direct alignment.
    func checkStoredSpellingConvention(
        _ conventionID: String, on linkID: String, unitPositions: [Int], context: SpellingConvention.Context, in language: Language
    ) throws -> SpellingConventionCheck {
        let convention = try storedConvention(conventionID)
        return try checkDirectSpelling(
            convention, on: linkID, unitPositions: unitPositions, context: context,
            alignment: storedAlignment(for: linkID, target: .direct), in: language, registeredReadings: registeredReadings
        )
    }
}

extension WritingDescription {
    func checkStoredReadingSpelling(
        _ conventionID: String, on linkID: String, grammaticalWordID: String, unitPositions: [Int],
        in language: Language, words: WordStructure, wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]
    ) throws -> ReadingSpellingConventionCheck {
        let convention = try storedConvention(conventionID)
        let readingsByID = registeredReadings
        guard let link = links.first(where: { $0.id == linkID }),
              let id = link.grammaticalReadingID, let reading = readingsByID[id] else {
            throw ValidationError(path: ["linkID"], reason: "a registered reading link is required")
        }
        let target = ReadingSpellingTarget(
            linkID: linkID, reading: reading, grammaticalWordID: grammaticalWordID, wholeForms: wholeFormsByReadingID[id] ?? []
        )
        return try Self.checkSelectedReadingSpelling(
            convention, for: target, unitPositions: unitPositions,
            alignment: storedAlignment(for: linkID, target: .reading(readingID: id, grammaticalWordID: grammaticalWordID)),
            in: language, words: words, systems: systems, links: links, registeredReadings: readingsByID
        )
    }

    func validateStoredSpelling(
        in language: Language, readingsByID: [String: PreparedGrammaticalReading],
        wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]
    ) throws {
        guard !conventions.isEmpty || !alignments.isEmpty else { return }
        let systemsByID = Dictionary(uniqueKeysWithValues: systems.map { ($0.id, SpellingSystemEvidence($0)) })
        let linkIndices = Dictionary(uniqueKeysWithValues: links.enumerated().map { ($0.element.id, $0.offset) })
        var conventionIDs: Set<String> = []
        try conventions.enumerated().forEach { index, convention in
            let path = ["conventions", String(index)]
            if !conventionIDs.insert(convention.id).inserted {
                throw ValidationError(path: path + ["id"], reason: "duplicate spelling convention ID")
            }
            try Self.validateSpellingConvention(
                convention, languageID: languageID, system: systemsByID[convention.systemID],
                linkForID: { id in linkIndices[id].map { links[$0] } }, in: language, registeredReadings: readingsByID, at: path
            )
        }

        var evidence = StoredAlignmentEvidence(readingsByID: readingsByID, wholeFormsByReadingID: wholeFormsByReadingID)
        var targetsByLink: [String: Set<StoredAlignment.Target>] = [:]
        try alignments.enumerated().forEach { index, record in
            let path = ["alignments", String(index)]
            let id = record.alignment.linkID
            guard let linkIndex = linkIndices[id] else {
                throw ValidationError(path: path + ["linkID"], reason: "unknown writing link")
            }
            if !targetsByLink[id, default: []].insert(record.target).inserted {
                throw ValidationError(path: path + ["target"], reason: "duplicate alignment for this link and target")
            }
            let link = links[linkIndex]
            let unitIndices = systemsByID[link.systemID]?.unitIndicesBySpellingID[link.spellingID]
            try validateStoredAlignment(record, link: link, linkIndex: linkIndex, unitIndices: unitIndices,
                                        in: language, evidence: &evidence, at: path)
        }
    }
}

private extension WritingDescription {
    /// Word ownership and segment counts derived once from an already validated registered reading.
    struct StoredReadingEvidence {
        let ownershipByWordID: [String: ReadingSpellingWordEvidence]
        let segmentCounts: [Int]

        init(reading: PreparedGrammaticalReading, wholeForms: [WordStructure.WholeFormCoverage], segmentCounts: [Int]) {
            let detailedByWord = Dictionary(grouping: reading.morphemes, by: \.grammaticalWordID)
            let wholeByWord = Dictionary(uniqueKeysWithValues: wholeForms.map { ($0.grammaticalWordID, Set($0.spokenPositions.map(\.wordIndex))) })
            ownershipByWordID = Dictionary(uniqueKeysWithValues: reading.words.map { word in
                let spans = detailedByWord[word.id, default: []].flatMap(\.spans)
                return (word.id, ReadingSpellingWordEvidence(spans: spans, wholePositions: wholeByWord[word.id, default: []]))
            })
            self.segmentCounts = segmentCounts
        }
    }

    struct StoredAlignmentEvidence {
        let readingsByID: [String: PreparedGrammaticalReading]
        let wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]

        private var countsByFormID: [PhonologicalForm.ID: Int] = [:]
        private var evidenceByReadingID: [String: StoredReadingEvidence] = [:]

        init(readingsByID: [String: PreparedGrammaticalReading], wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]) {
            self.readingsByID = readingsByID
            self.wholeFormsByReadingID = wholeFormsByReadingID
        }
    }

    var registeredReadings: [String: PreparedGrammaticalReading] {
        Dictionary(uniqueKeysWithValues: readings.map { ($0.id, $0) })
    }

    func storedAlignment(for linkID: String, target: StoredAlignment.Target) -> SpellingAlignment? {
        alignments.first { $0.alignment.linkID == linkID && $0.target == target }?.alignment
    }

    func storedConvention(_ id: String) throws -> SpellingConvention {
        guard let convention = conventions.first(where: { $0.id == id }) else {
            throw ValidationError(path: ["conventionID"], reason: "unknown stored spelling convention")
        }
        return convention
    }

    func validateStoredAlignment(
        _ record: StoredAlignment, link: Link, linkIndex: Int, unitIndices: Range<Int>?,
        in language: Language, evidence: inout StoredAlignmentEvidence, at path: [String]
    ) throws {
        do {
            switch record.target {
            case .direct:
                try validateDirectAlignmentBinding(record.alignment, in: language)
                let coordinates = try Self.directAlignmentCoordinates(for: link, unitIndices: unitIndices)
                let counts = try evidence.segmentCounts(for: coordinates.forms, linkIndex: linkIndex, in: language)
                try Self.validateResolvedAlignment(record.alignment, unitIndices: coordinates.units, segmentCounts: counts)
            case let .reading(readingID, wordID):
                guard link.grammaticalReadingID == readingID, let reading = evidence.readingsByID[readingID] else {
                    throw ValidationError(path: ["target", "readingID"], reason: "alignment must select the link's registered reading")
                }
                guard let unitIndices else {
                    throw ValidationError(path: ["linkID"], reason: "alignment requires an explicit written unit sequence")
                }
                let selected = try evidence.reading(reading, linkIndex: linkIndex, in: language)
                guard let ownership = selected.ownershipByWordID[wordID] else {
                    throw ValidationError(path: ["grammaticalWordID"], reason: "unknown word in the linked reading")
                }
                try ownership.validateSpokenMaterial()
                if record.alignment.languageID != language.id {
                    throw ValidationError(path: ["languageID"], reason: "alignment belongs to another variety")
                }
                try Self.validateResolvedAlignment(
                    record.alignment, unitIndices: unitIndices, segmentCounts: selected.segmentCounts, ownsSpan: ownership.owns
                )
            }
        } catch let error as ValidationError {
            let field = error.path == ["grammaticalWordID"] ? ["target"] + error.path : error.path
            throw ValidationError(path: path + field, reason: error.reason)
        }
    }
}

private extension WritingDescription.StoredAlignmentEvidence {
    mutating func reading(
        _ reading: PreparedGrammaticalReading, linkIndex: Int, in language: Language
    ) throws -> WritingDescription.StoredReadingEvidence {
        if let evidence = evidenceByReadingID[reading.id] { return evidence }
        let counts = try segmentCounts(for: reading.phrase.forms, linkIndex: linkIndex, in: language)
        let evidence = WritingDescription.StoredReadingEvidence(
            reading: reading, wholeForms: wholeFormsByReadingID[reading.id, default: []], segmentCounts: counts
        )
        evidenceByReadingID[reading.id] = evidence
        return evidence
    }

    mutating func segmentCounts(for forms: [PhonologicalForm.ID], linkIndex: Int, in language: Language) throws -> [Int] {
        try WritingDescription.alignmentSegmentCounts(for: forms, linkIndex: linkIndex, in: language, cached: &countsByFormID)
    }
}
