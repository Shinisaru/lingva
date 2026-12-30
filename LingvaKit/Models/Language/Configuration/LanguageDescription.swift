/// The authored models and examples associated with one variety in a language configuration.
public struct LanguageDescription: Equatable, Sendable {
    public let clauseReadings: [ClauseReading]
    public let clauses: ClauseStructure?
    public let languageID: Language.ID
    public let readings: [PreparedGrammaticalReading]
    /// Authored whole-form claims, keyed by their registered prepared reading ID.
    public let wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]
    public let words: WordStructure?
    public let writing: WritingDescription?

    /// Derived once from this description's validated clause declarations.
    let savedDictionaryUsageByEntry: [String: [DictionaryUsageLink]]

    /// Clause and writing records refer to the prepared readings in `readings`.
    /// If `clauses` supplies the word structure, `words` can be omitted.
    public init(
        language: Language, words: WordStructure? = nil, clauses: ClauseStructure? = nil,
        readings: [PreparedGrammaticalReading] = [], clauseReadings: [ClauseReading] = [], writing: WritingDescription? = nil
    ) throws {
        try self.init(language: language, words: words, clauses: clauses, readings: readings, clauseReadings: clauseReadings,
                      writing: writing, wholeFormsByReadingID: [:])
    }

    private init(
        language: Language, words: WordStructure?, clauses: ClauseStructure?,
        readings: [PreparedGrammaticalReading], clauseReadings: [ClauseReading], writing: WritingDescription?,
        wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]
    ) throws {
        if let words, let clauses, clauses.words != words {
            throw LanguageConfigurationError.invalidField(languageID: language.id, path: ["description", "clauses"],
                                                          reason: "clause and word structures disagree")
        }
        self.clauseReadings = clauseReadings
        self.clauses = clauses
        self.languageID = language.id
        self.readings = readings
        self.wholeFormsByReadingID = wholeFormsByReadingID.filter { !$0.value.isEmpty }
        self.words = clauses?.words ?? words
        self.writing = writing
        self.savedDictionaryUsageByEntry = clauses.map {
            Self.dictionaryUsageByEntry($0.usageRestrictions, links: $0.usageRestrictionLinks)
        } ?? [:]
        if !wholeFormsByReadingID.isEmpty {
            let readingIDs = Set(readings.map(\.id))
            if let foreign = wholeFormsByReadingID.keys.filter({ !readingIDs.contains($0) }).min() {
                throw invalid(["wholeFormsByReadingID", foreign], "unknown prepared reading `\(foreign)`")
            }
        }
        try validate(in: language)
    }
}

public extension LanguageDescription {
    /// Validates shared readings with their authored coverage and keeps it available for saving.
    static func withWholeFormCoverage(
        language: Language, words: WordStructure? = nil, clauses: ClauseStructure? = nil,
        readings: [PreparedGrammaticalReading] = [], clauseReadings: [ClauseReading] = [], writing: WritingDescription? = nil,
        wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]
    ) throws -> Self {
        try Self(language: language, words: words, clauses: clauses, readings: readings, clauseReadings: clauseReadings,
                 writing: writing, wholeFormsByReadingID: wholeFormsByReadingID)
    }

    /// Recomputes syntax and agreement for the selections attached to a registered interpretation.
    func checkSavedConstructions(in reading: ClauseReading, language: Language) throws -> [ClauseStructure.SelectedConstructionCheck] {
        if languageID != language.id {
            throw invalid([], "the description requires the same nonempty variety ID as its language")
        }
        guard let clauses, clauseReadings.contains(reading) else {
            throw invalid(["clauseReadings"], "unknown clause interpretation")
        }
        let evidence = try clauseEvidence(for: reading, with: clauses, in: language)
        return try clauses.selectedConstructionChecks(in: reading, evidence: evidence)
    }

    /// Recomputes the explicitly selected usage checks of a registered interpretation in their authored order.
    func checkSavedUsage(in reading: ClauseReading, language: Language) throws -> [UsageRestrictionCheck] {
        if languageID != language.id {
            throw invalid([], "the description requires the same nonempty variety ID as its language")
        }
        guard let clauses, clauseReadings.contains(reading) else {
            throw invalid(["clauseReadings"], "unknown clause interpretation")
        }
        _ = try clauseEvidence(for: reading, with: clauses, in: language)
        guard !reading.usageSelections.isEmpty else { return [] }
        return try clauses.checkStoredUsage(in: reading, index: clauses.storedUsageRestrictionIndex())
    }

    /// Checks a saved convention using one word in the linked reading and the description's registered coverage.
    func checkStoredReadingSpellingConvention(
        _ conventionID: String, on linkID: String, grammaticalWordID: String, unitPositions: [Int], in language: Language
    ) throws -> WritingDescription.ReadingSpellingConventionCheck {
        if languageID != language.id {
            throw invalid([], "the description requires the same nonempty variety ID as its language")
        }
        guard let writing, let words else {
            throw invalid(["writing"], "a reading spelling check requires writing and word structure")
        }
        return try writing.checkStoredReadingSpelling(
            conventionID, on: linkID, grammaticalWordID: grammaticalWordID, unitPositions: unitPositions,
            in: language, words: words, wholeFormsByReadingID: wholeFormsByReadingID
        )
    }

    /// Resolves the expression uses and event predicates saved with a registered interpretation.
    func resolveSavedMeanings(in reading: ClauseReading, language: Language) throws -> ClauseReading.ResolvedMeanings {
        if languageID != language.id {
            throw invalid([], "the description requires the same nonempty variety ID as its language")
        }
        guard let clauses, clauseReadings.contains(reading) else {
            throw invalid(["clauseReadings"], "unknown clause interpretation")
        }
        let evidence = try clauseEvidence(for: reading, with: clauses, in: language)
        guard reading.hasMeaningSelections else { return .init(expressionUses: [], eventMeanings: []) }
        return try clauses.resolveStoredMeanings(in: reading, evidence: evidence, index: .init(clauses))
    }

    /// Resolves scope for the saved event bindings of a registered interpretation.
    func resolveSavedScopes(in reading: ClauseReading, language: Language) throws -> [MeaningScope] {
        let meanings = try resolveSavedMeanings(in: reading, language: language)
        return try ClauseStructure.resolveValidatedScopes(reading.scopeBindings, events: meanings.eventMeanings)
    }

    /// Resolves saved primary acts together with construction evidence in a registered interpretation.
    func resolveSavedSpeechActs(in reading: ClauseReading, language: Language) throws -> [SpeechAct] {
        if languageID != language.id {
            throw invalid([], "the description requires the same nonempty variety ID as its language")
        }
        guard let clauses, clauseReadings.contains(reading) else {
            throw invalid(["clauseReadings"], "unknown clause interpretation")
        }
        let evidence = try clauseEvidence(for: reading, with: clauses, in: language)
        let constructions = try clauses.selectedConstructionChecks(in: reading, evidence: evidence)
        return try ClauseStructure.resolveValidatedSpeechActs(reading.speechActs, in: reading, constructions: constructions)
    }
}

extension LanguageDescription {
    static func indexReadings(
        _ readings: [PreparedGrammaticalReading], languageID: Language.ID
    ) throws -> [String: PreparedGrammaticalReading] {
        try readings.enumerated().reduce(into: [:]) { index, row in
            if index.updateValue(row.element, forKey: row.element.id) != nil {
                throw LanguageConfigurationError.invalidField(
                    languageID: languageID, path: ["description", "readings", String(row.offset), "id"],
                    reason: "duplicate prepared reading ID `\(row.element.id)`"
                )
            }
        }
    }

    var hasStoredConstructions: Bool {
        clauses?.clausePatterns.isEmpty == false || clauses?.phrasePatterns.isEmpty == false ||
            clauseReadings.contains { !$0.constructionSelections.isEmpty }
    }

    var hasStoredMeanings: Bool {
        clauses?.expressions.isEmpty == false || clauseReadings.contains(where: \.hasMeaningSelections)
    }

    var hasStoredScopeAndActs: Bool {
        clauseReadings.contains { !$0.scopeBindings.isEmpty || !$0.speechActs.isEmpty }
    }

    var hasStoredUsage: Bool {
        clauses?.usageRestrictions.isEmpty == false || clauses?.usageRestrictionLinks.isEmpty == false ||
            clauseReadings.contains { !$0.usageSelections.isEmpty }
    }

    func validate(in language: Language) throws {
        if languageID != language.id || languageID.isEmpty {
            throw invalid([], "the description requires the same nonempty variety ID as its language")
        }
        if let words {
            if words.grammar.languageID != language.id {
                throw invalid(["words", "grammar"], "word structure belongs to another variety")
            }
            do {
                try words.grammar.validateBinding(to: language)
            } catch let error as Grammar.ValidationError {
                throw LanguageConfigurationError.invalidField(languageID: languageID, path: ["phonology"] + error.path,
                                                               reason: error.reason)
            }
            try validateFormReferences(words, in: language)
            do {
                try words.validateRealizationBinding(to: language)
            } catch let error as Grammar.ValidationError {
                throw invalid(["words"] + error.path, error.reason)
            }
        } else if !readings.isEmpty {
            throw invalid(["readings"], "prepared readings require word structure")
        }

        let readingsByID = try Self.indexReadings(readings, languageID: languageID)
        if let words {
            try readings.enumerated().forEach { index, reading in
                try validateReading(reading, words: words, in: language, path: ["readings", String(index)],
                                    wholeForms: wholeFormsByReadingID[reading.id])
            }
        }
        if let clauses {
            let meaningIndex = clauseReadings.contains(where: \.hasMeaningSelections) ? ClauseStructure.StoredMeaningIndex(clauses) : nil
            let usageIndex = try clauseReadings.contains { !$0.usageSelections.isEmpty } ? clauses.storedUsageRestrictionIndex() : nil
            try clauseReadings.enumerated().forEach { index, reading in
                let path = ["clauseReadings", String(index)]
                try validateSharedReading(reading.grammarReading, readingsByID: readingsByID, path: path + ["readingID"])
                do {
                    let evidence = try clauseEvidence(for: reading, with: clauses, in: language)
                    let constructions = try clauses.selectedConstructionChecks(in: reading, evidence: evidence)
                    var events: [EventMeaning] = []
                    if let meaningIndex, reading.hasMeaningSelections {
                        events = try clauses.resolveStoredMeanings(in: reading, evidence: evidence, index: meaningIndex).eventMeanings
                    }
                    if !reading.scopeBindings.isEmpty {
                        _ = try ClauseStructure.resolveValidatedScopes(reading.scopeBindings, events: events)
                    }
                    if !reading.speechActs.isEmpty {
                        _ = try ClauseStructure.resolveValidatedSpeechActs(reading.speechActs, in: reading, constructions: constructions)
                    }
                    if let usageIndex, !reading.usageSelections.isEmpty {
                        _ = try clauses.checkStoredUsage(in: reading, index: usageIndex)
                    }
                } catch let error as Grammar.ValidationError {
                    throw invalid(path + error.path, error.reason)
                }
            }
        } else if !clauseReadings.isEmpty {
            throw invalid(["clauseReadings"], "clause readings require clause structure")
        }
        if let writing {
            if writing.languageID != language.id {
                throw invalid(["writing"], "writing belongs to another variety")
            }
            try writing.readings.enumerated().forEach { index, reading in
                try validateSharedReading(reading, readingsByID: readingsByID, path: ["writing", "readingIDs", String(index)])
            }
            do {
                try writing.validate(in: language, words: words, wholeFormsByReadingID: wholeFormsByReadingID)
            } catch let error as WritingDescription.ValidationError {
                if error.path.first == "readings", let index = error.path.dropFirst().first {
                    throw invalid(["writing", "readingIDs", index], error.reason)
                }
                throw invalid(["writing"] + error.path, error.reason)
            }
        }
    }
}

private extension LanguageDescription {
    func clauseEvidence(
        for reading: ClauseReading, with clauses: ClauseStructure, in language: Language
    ) throws -> ClauseStructure.ReadingEvidence {
        if let wholeForms = wholeFormsByReadingID[reading.grammarReading.id] {
            return try clauses.validatedReadingEvidence(in: reading, language: language, wholeForms: wholeForms)
        }
        return try clauses.validatedReadingEvidence(in: reading)
    }

    func invalid(_ path: [String], _ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: languageID, path: ["description"] + path, reason: reason)
    }

    func validateFormReferences(_ words: WordStructure, in language: Language) throws {
        do {
            try words.entries.enumerated().forEach { entryIndex, entry in
                try entry.forms.enumerated().forEach { formIndex, form in
                    try form.validatePhonologicalFormReferences(in: language, path: ["entries", String(entryIndex), "forms", String(formIndex)])
                }
            }
        } catch let error as Grammar.ValidationError {
            throw invalid(["words"] + error.path, error.reason)
        }
    }

    func validateReading(
        _ reading: PreparedGrammaticalReading, words: WordStructure, in language: Language, path: [String],
        wholeForms: [WordStructure.WholeFormCoverage]?
    ) throws {
        try reading.phrase.forms.enumerated().forEach { index, id in
            if id.isEmpty {
                throw invalid(path + ["phrase", "forms", String(index)], "empty phonological form ID")
            }
        }
        do {
            if let wholeForms {
                try words.validateCoverage(of: reading, in: language, wholeForms: wholeForms)
            } else {
                _ = try words.project(reading, in: language)
            }
        } catch let error as Grammar.ValidationError {
            if error.path == ["languageID"] { throw invalid(path, error.reason) }
            throw invalid(path + error.path, error.reason)
        } catch let error as AnalyzedPhonologicalPhrase.ValidationError {
            if error.path.first == "forms" {
                let reason = error.path.count == 4 ? "input segment \(error.path[3]) has no morpheme owner" : error.reason
                throw invalid(path + ["phrase"] + error.path.prefix(2), reason)
            }
            throw invalid(path + error.path, error.reason)
        } catch LanguageConfigurationError.invalidField(_, let field, let reason) {
            throw invalid(path + ["phrase"] + field, reason)
        }
    }

    func validateSharedReading(_ reading: PreparedGrammaticalReading, readingsByID: [String: PreparedGrammaticalReading],
                               path: [String]) throws {
        guard let registered = readingsByID[reading.id] else {
            throw invalid(path, "unknown prepared reading `\(reading.id)`")
        }
        if registered != reading {
            throw invalid(path, "supplied reading disagrees with prepared reading `\(reading.id)`")
        }
    }
}
