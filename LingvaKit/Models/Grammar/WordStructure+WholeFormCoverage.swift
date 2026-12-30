public extension WordStructure {
    /// The spoken occurrences supplied for a grammatical word's selected whole lexical form.
    struct WholeFormCoverage: Equatable, Sendable {
        public let grammaticalWordID: String
        /// Addresses in increasing phrase order, one for each of the selected form's phonological form IDs.
        public let spokenPositions: [PreparedGrammaticalReading.WordAddress]

        public init(grammaticalWordID: String, spokenPositions: [PreparedGrammaticalReading.WordAddress]) {
            self.grammaticalWordID = grammaticalWordID
            self.spokenPositions = spokenPositions
        }
    }

    /// Requests a morpheme projection with the explicit coverage in view.
    /// Fully validates the reading and reports the first whole-form position if segmentation is missing.
    func projectDetailed(
        _ reading: PreparedGrammaticalReading, in language: Language, wholeForms: [WholeFormCoverage]
    ) throws -> Grammar.Projection {
        let coverage = try validatedWholeForms(in: reading, language: language, wholeForms: wholeForms)
        if let first = coverage.claimedPositions.min() {
            throw AnalyzedPhonologicalPhrase.ValidationError(
                path: ["forms", String(first)], reason: "whole-form coverage supplies no morpheme segmentation"
            )
        }
        return try project(reading, in: language)
    }

    /// Checks lexical and grammatical evidence and exact coverage by whole forms and detailed spans.
    /// The supplied coverage is local to this operation and supplies no morpheme or feature realization.
    func validateCoverage(
        of reading: PreparedGrammaticalReading, in language: Language, wholeForms: [WholeFormCoverage]
    ) throws {
        _ = try validatedWholeForms(in: reading, language: language, wholeForms: wholeForms)
    }
}

extension WordStructure {
    func validatedWholeForms(
        in reading: PreparedGrammaticalReading, language: Language, wholeForms: [WholeFormCoverage]
    ) throws -> (positionsByWord: [String: [Int]], claimedPositions: Set<Int>) {
        try grammar.validateReading(reading, requiresOvertMorphemes: false)
        try grammar.validateBinding(to: language)
        let forms = try reading.phrase.resolvedForms(in: language.phonologicalForms, profile: language.phonology.phrasePhonology,
                                                     phonology: language.phonology)
        let detailedOwners = try AnalyzedPhonologicalPhrase.detailedSegmentOwners(
            in: forms, morphemes: reading.authoredPhonologyOccurrences
        )
        let whole = try Self.indexWholeForms(wholeForms, in: reading, detailedOwners: detailedOwners)
        try validateReferences(in: reading, wholeFormPositions: whole.positionsByWord)
        try detailedOwners.enumerated().forEach { index, owners in
            if !whole.claimedPositions.contains(index), let gap = owners.firstIndex(where: { $0 == nil }) {
                throw AnalyzedPhonologicalPhrase.ValidationError(
                    path: ["forms", String(index), "segments", String(gap)], reason: "input segment has no morpheme owner"
                )
            }
        }
        return whole
    }
}

private extension WordStructure {
    static func indexWholeForms(
        _ wholeForms: [WholeFormCoverage], in reading: PreparedGrammaticalReading, detailedOwners: [[Int?]]
    ) throws -> (positionsByWord: [String: [Int]], claimedPositions: Set<Int>) {
        let words = Set(reading.words.map(\.id))
        var positionsByWord: [String: [Int]] = [:]
        var claimedPositions: Set<Int> = []
        try wholeForms.enumerated().forEach { index, claim in
            let path = ["wholeForms", String(index)]
            let id = claim.grammaticalWordID
            if !words.contains(id) {
                throw Grammar.ValidationError(path: path + ["grammaticalWordID"], reason: "unknown grammatical word")
            }
            if positionsByWord[id] != nil {
                throw Grammar.ValidationError(path: path + ["grammaticalWordID"], reason: "duplicate whole-form claim for this word")
            }
            if claim.spokenPositions.isEmpty {
                throw Grammar.ValidationError(path: path + ["spokenPositions"], reason: "a whole form requires at least one spoken position")
            }
            positionsByWord[id] = try claim.spokenPositions.enumerated().map { position, address in
                let field = path + ["spokenPositions", String(position)]
                let wordIndex = address.wordIndex
                if address.readingID != reading.id {
                    throw Grammar.ValidationError(path: field + ["readingID"], reason: "spoken position belongs to another reading")
                }
                if !detailedOwners.indices.contains(wordIndex) {
                    throw Grammar.ValidationError(path: field + ["wordIndex"], reason: "spoken position is outside the phrase")
                }
                if detailedOwners[wordIndex].contains(where: { $0 != nil }) {
                    throw Grammar.ValidationError(path: field, reason: "spoken position overlaps a morpheme span")
                }
                if !claimedPositions.insert(wordIndex).inserted {
                    throw Grammar.ValidationError(path: field, reason: "spoken position already has a whole-form owner")
                }
                if position > 0 && claim.spokenPositions[position - 1].wordIndex > wordIndex {
                    throw Grammar.ValidationError(path: field, reason: "spoken positions must follow phrase order")
                }
                return wordIndex
            }
        }
        return (positionsByWord, claimedPositions)
    }
}
