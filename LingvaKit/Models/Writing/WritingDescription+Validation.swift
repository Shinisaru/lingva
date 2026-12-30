public extension WritingDescription {
    /// Validates spelling links to one reading using explicit whole-form and detailed coverage.
    /// Each link selects the supplied reading. The validation consumes the coverage in memory.
    static func validateReadingLinks(
        _ links: [Link], to reading: PreparedGrammaticalReading, in language: Language, words: WordStructure,
        systems: [WritingSystem], wholeForms: [WordStructure.WholeFormCoverage]
    ) throws {
        try validateBinding(to: language, words: words)
        _ = try checkedIDs(systems.map(\.id), path: ["systems"])
        _ = try checkedIDs([reading.id], path: ["readings"])
        _ = try checkedIDs(links.map(\.id), path: ["links"])
        let spellingIDs = try validatedSpellingIDs(in: systems)
        try validateReading(reading, words: words, in: language, path: ["readings", "0"], wholeForms: wholeForms)
        let readingsByID = [reading.id: reading]
        try links.enumerated().forEach { index, link in
            let path = ["links", String(index)]
            if link.grammaticalReadingID == nil {
                throw ValidationError(path: path + ["grammaticalReadingID"], reason: "a reading link must select the supplied reading")
            }
            try validateLink(link, spellingIDs: spellingIDs, readings: readingsByID, in: language, path: path)
        }
    }
}

extension WritingDescription {
    func validate(in language: Language, words: WordStructure?) throws {
        try validate(in: language, words: words, wholeFormsByReadingID: [:])
    }

    func validate(
        in language: Language, words: WordStructure?, wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]
    ) throws {
        try Self.validateBinding(to: language, words: words)
        _ = try Self.checkedIDs(systems.map(\.id), path: ["systems"])
        _ = try Self.checkedIDs(readings.map(\.id), path: ["readings"])
        _ = try Self.checkedIDs(links.map(\.id), path: ["links"])
        let spellingIDs = try Self.validatedSpellingIDs(in: systems)
        let readingsByID = Dictionary(uniqueKeysWithValues: readings.map { ($0.id, $0) })
        try readings.enumerated().forEach { index, reading in
            let path = ["readings", String(index)]
            guard let words else { throw ValidationError(path: path, reason: "a grammatical reading requires the variety's word structure") }
            let wholeForms = wholeFormsByReadingID[reading.id].flatMap { $0.isEmpty ? nil : $0 }
            try Self.validateReading(reading, words: words, in: language, path: path, wholeForms: wholeForms)
        }
        try links.enumerated().forEach { index, link in
            try Self.validateLink(link, spellingIDs: spellingIDs, readings: readingsByID, in: language,
                                  path: ["links", String(index)])
        }
        try validateStoredSpelling(in: language, readingsByID: readingsByID, wholeFormsByReadingID: wholeFormsByReadingID)
    }
}

private extension WritingDescription {
    static func checkedIDs(_ ids: [String], path: [String]) throws -> Set<String> {
        try ids.enumerated().reduce(into: Set<String>()) { seen, row in
            let field = path + [String(row.offset), "id"]
            if row.element.isEmpty { throw ValidationError(path: field, reason: "empty ID") }
            if !seen.insert(row.element).inserted {
                throw ValidationError(path: field, reason: "duplicate ID `\(row.element)`")
            }
        }
    }

    static func validateBinding(to language: Language, words: WordStructure?) throws {
        if language.id.isEmpty {
            throw ValidationError(path: ["languageID"], reason: "empty variety ID")
        }
        if let words, words.grammar.languageID != language.id {
            throw ValidationError(path: ["words", "languageID"], reason: "word structure belongs to another variety")
        }
    }

    static func validateLink(
        _ link: Link, spellingIDs: [String: Set<String>], readings: [String: PreparedGrammaticalReading],
        in language: Language, path: [String]
    ) throws {
        guard let spellings = spellingIDs[link.systemID] else {
            throw ValidationError(path: path + ["systemID"], reason: "unknown writing system")
        }
        if !spellings.contains(link.spellingID) {
            throw ValidationError(path: path + ["spellingID"], reason: "unknown spelling in the selected writing system")
        }
        if link.spokenFormIDs == nil && link.grammaticalReadingID == nil {
            throw ValidationError(path: path, reason: "a link needs a spoken form sequence or a grammatical reading")
        }
        if let forms = link.spokenFormIDs {
            if forms.isEmpty {
                throw ValidationError(path: path + ["spokenFormIDs"], reason: "a supplied spoken form sequence cannot be empty")
            }
            try Self.validateSpokenForms(forms, in: language, path: path + ["spokenFormIDs"])
        }
        if let id = link.grammaticalReadingID {
            guard let reading = readings[id] else {
                throw ValidationError(path: path + ["grammaticalReadingID"], reason: "unknown grammatical reading")
            }
            if let forms = link.spokenFormIDs, forms != reading.phrase.forms {
                throw ValidationError(path: path + ["spokenFormIDs"], reason: "spoken form sequence disagrees with the linked reading")
            }
        }
    }

    static func validateReading(
        _ reading: PreparedGrammaticalReading, words: WordStructure, in language: Language, path: [String],
        wholeForms: [WordStructure.WholeFormCoverage]? = nil
    ) throws {
        try validateSpokenForms(reading.phrase.forms, in: language, path: path + ["forms"])
        do {
            if let wholeForms {
                try words.validateCoverage(of: reading, in: language, wholeForms: wholeForms)
            } else {
                _ = try words.project(reading, in: language)
            }
        } catch let error as Grammar.ValidationError {
            let prefix = error.path.first == "grammaticalRules" ? ["phonology"] : path
            throw ValidationError(path: prefix + error.path, reason: error.reason)
        } catch let error as AnalyzedPhonologicalPhrase.ValidationError {
            throw ValidationError(path: path + error.path, reason: error.reason)
        } catch LanguageConfigurationError.invalidField(_, let field, let reason) {
            throw ValidationError(path: path + field, reason: reason)
        }
    }

    static func validateSpokenForms(_ forms: [PhonologicalForm.ID], in language: Language, path: [String]) throws {
        try forms.enumerated().forEach { index, id in
            let field = path + [String(index)]
            if id.isEmpty { throw ValidationError(path: field, reason: "empty phonological form ID") }
            if language.phonologicalForms[id] == nil {
                throw ValidationError(path: field, reason: "unknown phonological form `\(id)`")
            }
        }
    }

    static func validateSystem(_ system: WritingSystem, path: [String]) throws -> Set<String> {
        _ = try checkedIDs(system.units.map(\.id), path: path + ["units"])
        let spellingIDs = try checkedIDs(system.spellings.map(\.id), path: path + ["spellings"])
        let units = Dictionary(uniqueKeysWithValues: system.units.map { ($0.id, $0.text) })
        try system.units.enumerated().forEach { index, unit in
            if unit.text.isEmpty {
                throw ValidationError(path: path + ["units", String(index), "text"], reason: "empty written unit")
            }
        }
        try system.spellings.enumerated().forEach { index, spelling in
            let field = path + ["spellings", String(index)]
            if spelling.text.isEmpty { throw ValidationError(path: field + ["text"], reason: "empty spelling") }
            guard let sequence = spelling.unitIDs else { return }
            let text = try sequence.enumerated().reduce(into: "") { text, unit in
                guard let part = units[unit.element] else {
                    throw ValidationError(path: field + ["unitIDs", String(unit.offset)], reason: "unknown written unit")
                }
                text.append(part)
            }
            if text != spelling.text {
                throw ValidationError(path: field + ["text"], reason: "text disagrees with its supplied written units")
            }
        }
        return spellingIDs
    }

    static func validatedSpellingIDs(in systems: [WritingSystem]) throws -> [String: Set<String>] {
        try systems.enumerated().reduce(into: [String: Set<String>]()) { result, row in
            result[row.element.id] = try Self.validateSystem(row.element, path: ["systems", String(row.offset)])
        }
    }
}
