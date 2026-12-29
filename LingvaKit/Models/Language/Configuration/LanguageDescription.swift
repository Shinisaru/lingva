/// The authored models and examples associated with one variety in a language configuration.
public struct LanguageDescription: Equatable, Sendable {
    public let clauseReadings: [ClauseReading]
    public let clauses: ClauseStructure?
    public let languageID: Language.ID
    public let readings: [PreparedGrammaticalReading]
    public let words: WordStructure?
    public let writing: WritingDescription?

    /// Clause and writing records refer to the prepared readings in `readings`.
    /// If `clauses` supplies the word structure, `words` can be omitted.
    public init(
        language: Language, words: WordStructure? = nil, clauses: ClauseStructure? = nil,
        readings: [PreparedGrammaticalReading] = [], clauseReadings: [ClauseReading] = [], writing: WritingDescription? = nil
    ) throws {
        if let words, let clauses, clauses.words != words {
            throw LanguageConfigurationError.invalidField(languageID: language.id, path: ["description", "clauses"],
                                                          reason: "clause and word structures disagree")
        }
        self.clauseReadings = clauseReadings
        self.clauses = clauses
        self.languageID = language.id
        self.readings = readings
        self.words = clauses?.words ?? words
        self.writing = writing
        try validate(in: language)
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
                try validateReading(reading, words: words, in: language, path: ["readings", String(index)])
            }
        }
        if let clauses {
            try clauseReadings.enumerated().forEach { index, reading in
                let path = ["clauseReadings", String(index)]
                try validateSharedReading(reading.grammarReading, readingsByID: readingsByID, path: path + ["readingID"])
                do {
                    try clauses.validate(reading)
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
                try writing.validate(in: language, words: words)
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
    func invalid(_ path: [String], _ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: languageID, path: ["description"] + path, reason: reason)
    }

    func validateFormReferences(_ words: WordStructure, in language: Language) throws {
        try words.entries.enumerated().forEach { entryIndex, entry in
            try entry.forms.enumerated().forEach { formIndex, form in
                try form.phonologicalFormIDs?.enumerated().forEach { index, id in
                    if id.isEmpty || language.phonologicalForms[id] == nil {
                        throw invalid(["words", "entries", String(entryIndex), "forms", String(formIndex), "phonologicalFormIDs", String(index)],
                                      id.isEmpty ? "empty phonological form ID" : "unknown phonological form `\(id)`")
                    }
                }
            }
        }
    }

    func validateReading(_ reading: PreparedGrammaticalReading, words: WordStructure, in language: Language, path: [String]) throws {
        try reading.phrase.forms.enumerated().forEach { index, id in
            if id.isEmpty {
                throw invalid(path + ["phrase", "forms", String(index)], "empty phonological form ID")
            }
        }
        do {
            _ = try words.project(reading, in: language)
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
