import Foundation
import LingvaKit

@main
struct IntegratedUsage {
    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first
        let destination = path.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("integrated-usage-\(UUID().uuidString).json")
        if FileManager.default.fileExists(atPath: destination.path) { throw CocoaError(.fileWriteFileExists) }
        defer {
            if path == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let original = try LanguageConfiguration(entries: [makeQuestionEntry(), makeNeighborEntry()])
        try original.save(to: destination)
        let originalBytes = try Data(contentsOf: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == original.entries)
        try inspect(reopened, expectedActs: [.question, .request, nil])

        // Revise the interpretation whose intent was left open, using the reopened evidence.
        let oldEntry = reopened.entries[0]
        guard let description = oldEntry.description else { preconditionFailure("Expected the reopened description") }
        var interpretations = description.clauseReadings
        interpretations[2] = interpretations[2].withScopeAndActs(speechActs: [.init(clauseID: "main", primary: .request)])
        let revised = try replacingInterpretations(in: oldEntry, with: interpretations)
        try LanguageConfiguration(entries: [revised, reopened.entries[1]]).save(to: destination)

        let validBytes = try Data(contentsOf: destination)
        precondition(validBytes != originalBytes)
        let valid = try LanguageConfiguration.load(from: destination)
        let header = try JSONDecoder().decode(SchemaHeader.self, from: validBytes)
        precondition(header.schemaVersion == 31)
        precondition(valid.entries == [revised, reopened.entries[1]])
        precondition(valid.entries[0].description?.clauseReadings.prefix(2) == description.clauseReadings.prefix(2))
        try inspect(valid, expectedActs: [.question, .request, .request])

        // This ID is a clause in the other variety. Validate the candidate before saving it.
        interpretations[2] = interpretations[2].withScopeAndActs(speechActs: [.init(clauseID: "neighbor", primary: .request)])
        do {
            let invalid = try replacingInterpretations(in: valid.entries[0], with: interpretations)
            try LanguageConfiguration(entries: [invalid, valid.entries[1]]).save(to: destination)
            preconditionFailure("Expected the foreign clause reference to fail")
        } catch LanguageConfigurationError.invalidField(let owner, let field, let reason) {
            precondition(owner == oldEntry.language.id)
            precondition(field == ["description", "clauseReadings", "2", "speechActs", "0", "clauseID"])
            precondition(reason == "unknown clause `neighbor`")
            print("Rejected \(owner ?? "unknown variety") at \(field.joined(separator: "/")).")
        }
        let afterFailure = try Data(contentsOf: destination)
        let recovered = try LanguageConfiguration.load(from: destination)
        precondition(afterFailure == validBytes && recovered.entries == valid.entries)
        try inspect(recovered, expectedActs: [.question, .request, .request])
        print("Could you give it up? The same interrogative keeps its selected GIVE form, GIVE UP sense and separate object.")
        print("The initial ability question, request and open intent share the reading. The edit assigns a request to the open interpretation.")
        print("Explicit register checks give fit, conflict and missing evidence for each intent.")
        print("Both varieties and their typed relations survive. The rejected edit leaves the revised schema 31 file intact.")
    }
}

private extension IntegratedUsage {
    struct SchemaHeader: Decodable {
        let schemaVersion: Int
    }

    static let questionWords = ["could", "you", "give", "it", "up"]
    static let text = "Could you give it up?"

    static func inspect(_ configuration: LanguageConfiguration, expectedActs: [SpeechAct.Kind?]) throws {
        precondition(configuration.languages.map(\.id) == ["en-us-i01", "en-gb-i01"])
        precondition(configuration.languages.map(\.alias) == ["English", "English"])
        precondition(configuration.entries.map(\.familyName) == ["English examples", "English examples"])
        precondition(configuration.families.map { $0.members.map(\.id) } == [["en-us-i01", "en-gb-i01"]])
        precondition(configuration.languages.allSatisfy { $0.relations == [.init(kind: .dialectOf, targetLanguageID: "en")] })
        let entry = configuration.entries[0]
        let language = entry.language
        guard let description = entry.description, let clauses = description.clauses,
              let word = description.inspectDictionaryEntry("give"), let selected = word.uses.first,
              let reading = description.inspectDictionaryReading("utterance"),
              let sentence = description.lookupDictionarySpelling(text, in: "latin").first else {
            preconditionFailure("Expected reopened clause, dictionary and writing evidence")
        }
        let claims = description.wholeFormsByReadingID[reading.reading.id] ?? []
        precondition(selected.form?.id == "base" && selected.cell?.id == "bare")
        precondition(selected.wholeForm?.spokenPositions == [.init(readingID: "utterance", wordIndex: 2)])
        precondition(reading.reading.phrase.forms == questionWords)
        let speech = description.lookupDictionarySpeech(questionWords)
        precondition(speech.forms.isEmpty && speech.readings == [reading])
        precondition(description.lookupDictionarySpeech(["give"]).forms.map(\.form.id) == ["base"])
        precondition(sentence.links.count == 1 && sentence.links.first?.scope == .reading && sentence.links.first?.reading == reading)
        precondition(word.spellings.map(\.spelling.text) == [text] && word.spellings.flatMap(\.links).map(\.scope) == [.reading])
        precondition(reading.expressionUses.map(\.resolvedUse.sense.id) == Array(repeating: "relinquish", count: expectedActs.count))

        // This illustrative register policy belongs to the caller. Supply it after every reload.
        let restriction = UsageRestriction(id: "conversation", languageID: language.id, requirements: [
            .init(.register, allowedValues: ["conversation"])
        ])
        let links: [UsageRestriction.Link] = [
            .init(languageID: language.id, restrictionID: restriction.id, entryID: "give", formID: "base")
        ]
        let contexts: [UsageContext] = [
            .init(register: "conversation", participants: [.addressee: "listener"]),
            .init(register: "ceremony", participants: [.addressee: "listener"]),
            .init(participants: [.addressee: "listener"])
        ]
        let acts = try description.clauseReadings.map { interpretation in
            precondition(interpretation.grammarReading == reading.reading)
            guard let act = try description.resolveSavedSpeechActs(in: interpretation, language: language).first,
                  let scope = try description.resolveSavedScopes(in: interpretation, language: language).first else {
                preconditionFailure("Expected the saved act and event")
            }
            precondition(act.form == .interrogative && act.construction?.syntax.outcome == .fits)
            precondition(interpretation.scopeBindings.isEmpty && scope.scope == .unspecified)
            precondition(scope.event.roles.map(\.participant.id) == ["listener", "possession"])
            precondition(scope.event.roles.map(\.argument?.id) == ["subject", "object"])
            switch scope.event.predicate {
            case let .expression(use):
                precondition(use.sense.id == "relinquish" && use.components.map(\.word.id) == ["give", "up"])
                precondition(use.arguments.map(\.argument.realization) == [.overt(.word("it"))])
            case .word:
                preconditionFailure("Expected the GIVE UP expression predicate")
            }
            let outcomes = try contexts.map { context in
                let result = try clauses.checkUsageRestrictionWithCoverage(
                    restriction.id, restrictions: [restriction], links: links, for: "give", context: context,
                    in: interpretation, language: language, wholeForms: claims
                )
                precondition(result.check.participants[.addressee]?.id == "listener")
                return result.check.outcome
            }
            precondition(outcomes == [.fits, .conflicts, .insufficientInformation])
            return act.primary
        }
        precondition(acts == expectedActs)

        // The reused local IDs resolve to this variety's own lexical gloss, cell and reading.
        guard let neighbor = configuration.entries[1].description, let neighborWord = neighbor.inspectDictionaryEntry("give") else {
            preconditionFailure("Expected the neighboring variety's dictionary evidence")
        }
        precondition(neighborWord.languageID == "en-gb-i01" && neighborWord.entry.senses.first?.gloss == "hand over")
        precondition(neighborWord.uses.first?.form?.id == "base" && neighborWord.uses.first?.cell?.id == "imperative")
        precondition(neighbor.inspectDictionaryReading("utterance")?.reading.phrase.forms == ["give", "it"])
        precondition(neighbor.lookupDictionarySpelling("Give it.", in: "latin").first?.links.first?.scope == .reading)
        precondition(neighbor.lookupDictionarySpelling(text, in: "latin").isEmpty)
    }

    static func makeEntry(
        language: Language, clauses: ClauseStructure, reading: PreparedGrammaticalReading, interpretations: [ClauseReading], text: String,
        coverage: [String: [WordStructure.WholeFormCoverage]] = [:]
    ) throws -> LanguageConfiguration.Entry {
        let system = WritingSystem(id: "latin", direction: .leftToRight, spellings: [.init(id: "sentence", text: text)])
        let link = WritingDescription.Link(
            id: "sentence-link", systemID: system.id, spellingID: "sentence",
            spokenFormIDs: reading.phrase.forms, grammaticalReadingID: reading.id
        )
        let writing = try WritingDescription.withWholeFormCoverage(
            language: language, words: clauses.words, systems: [system], readings: [reading], links: [link], wholeFormsByReadingID: coverage
        )
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: [reading], clauseReadings: interpretations,
            writing: writing, wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description, familyName: "English examples")
    }

    static func makeLanguage(id: String, name: String, forms: [String]) throws -> Language {
        // Opaque segments keep the fixture focused on coverage and supplied interpretations.
        let segment = Phoneme(id: "token", kind: .vowel(.init(initialQuality: .init(
            height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let spoken = try forms.map { id in
            (id, try PhonologicalForm(id: id, syllables: [.init(nucleus: [segment.id], stress: .unannotated)]))
        }
        var language = try Language(
            id: id, name: name, phonologicalForms: Dictionary(uniqueKeysWithValues: spoken),
            phonology: .init(phonemes: [segment.id: segment]), relations: [.init(kind: .dialectOf, targetLanguageID: "en")]
        )
        language.alias = "English"
        return language
    }

    static func makeNeighborEntry() throws -> LanguageConfiguration.Entry {
        let surface = ["give", "it"]
        let language = try makeLanguage(id: "en-gb-i01", name: "UK English example", forms: surface)
        let clauses = try makeStructure(for: language, cell: "imperative", gloss: "hand over", question: false)
        let reading = try makeReading(surface, language: language, cell: "imperative", whole: false)
        let clause = ClauseReading.Clause(id: "neighbor", predicateWordID: "give", arguments: [
            .init(id: "object", relationID: "object", realization: .overt(.word("it")))
        ])
        let interpretation = ClauseReading(grammarReading: reading, clauses: [clause], wordOrder: surface)
        return try makeEntry(language: language, clauses: clauses, reading: reading, interpretations: [interpretation], text: "Give it.")
    }

    static func makeQuestionEntry() throws -> LanguageConfiguration.Entry {
        let language = try makeLanguage(id: "en-us-i01", name: "US English example", forms: questionWords)
        let clauses = try makeStructure(for: language, cell: "bare", gloss: "transfer possession", question: true)
        let reading = try makeReading(questionWords, language: language, cell: "bare", whole: true)
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "give", phraseID: "sentence", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("you"))),
            .init(id: "object", relationID: "object", realization: .overt(.word("it")))
        ], argumentsComplete: true)
        let event = ClauseReading.Event(id: "event", clauseID: clause.id, roles: [
            .init(roleID: "actor", participantID: "listener", argumentID: "subject"),
            .init(roleID: "affected", participantID: "possession", argumentID: "object")
        ])
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: clause.id, form: .interrogative, slots: [
            .init(slotID: "modal", occurrences: [.member(.word("could"))]),
            .init(slotID: "subject", occurrences: [.argument("subject")]),
            .init(slotID: "predicate", occurrences: [.member(.word("give"))]),
            .init(slotID: "object", occurrences: [.argument("object")]),
            .init(slotID: "particle", occurrences: [.member(.word("up"))])
        ])
        let use = MultiwordExpression.Use(id: "use", clauseID: clause.id, expressionID: "give-up", senseID: "relinquish", components: [
            .init(componentID: "verb", wordID: "give"), .init(componentID: "particle", wordID: "up")
        ], arguments: [.init(positionID: "object", argumentID: "object")])
        let interpretation = ClauseReading.withConstructionSelections(
            grammarReading: reading, clauses: [clause], phrases: [.init(id: "sentence", members: questionWords.map(ClauseReading.Member.word))],
            events: [event], participants: [.init(id: "listener"), .init(id: "possession")], wordOrder: questionWords,
            constructionSelections: [.init(patternID: "modal-question", assignment: assignment)]
        ).withMeaningSelections(expressionUses: [use], eventBindings: [.init(eventID: event.id, predicate: .expression(useID: use.id))])
        let claims: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: "give", spokenPositions: [.init(readingID: reading.id, wordIndex: 2)])
        ]
        return try makeEntry(
            language: language, clauses: clauses, reading: reading, interpretations: [
                interpretation.withScopeAndActs(speechActs: [.init(clauseID: clause.id, primary: .question)]),
                interpretation.withScopeAndActs(speechActs: [.init(clauseID: clause.id, primary: .request)]),
                interpretation
            ], text: text, coverage: [reading.id: claims]
        )
    }

    static func makeReading(
        _ surface: [String], language: Language, cell: String, whole: Bool
    ) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "spoken", forms: surface, boundaries: surface.dropFirst().map { _ in .word })
        let words: [PreparedGrammaticalReading.Word] = surface.map { id in
            switch id {
            case "give":
                .withLexicalReference(id: id, reference: .selectingCell(entryID: "give", cellID: cell, formID: "base", senseID: "transfer"))
            case "up":
                .withLexicalReference(id: id, reference: .init(entryID: "up", formID: "particle"))
            default:
                .init(id: id)
            }
        }
        let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence] = surface.enumerated().compactMap { index, id in
            if whole && id == "give" { return nil }
            return .init(id: "unit-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        return .init(id: "utterance", languageID: language.id, phrase: phrase, words: words, morphemes: morphemes)
    }

    static func makeStructure(for language: Language, cell: String, gloss: String, question: Bool) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": ["base"]], morphemes: [.init(id: "unit")])
        let give = WordEntry.withParadigm(id: "give", senses: [.init(id: "transfer", gloss: gloss)], forms: [
            .init(id: "base", phonologicalFormIDs: ["give"])
        ], cells: [.init(id: cell, values: ["verb-form": "base"], formIDs: ["base"])])
        if !question {
            return try ClauseStructure(words: .init(grammar: grammar, entries: [give]), relationIDs: ["object"], roleIDs: [])
        }
        let up = WordEntry(id: "up", senses: [], forms: [.init(id: "particle", phonologicalFormIDs: ["up"])])
        let pattern = ClauseStructure.ClausePattern(id: "modal-question", form: .interrogative, slots: [
            .init(id: "modal", allowedFillers: [.word]),
            .init(id: "subject", allowedFillers: [.word], relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.lexicalEntry("give")]),
            .init(id: "object", allowedFillers: [.word], relationID: "object"),
            .init(id: "particle", allowedFillers: [.lexicalEntry("up")])
        ], orderAlternatives: [.init(id: "modal-before-subject", constraints: [
            .init(earlierSlotID: "modal", laterSlotID: "subject"), .init(earlierSlotID: "subject", laterSlotID: "predicate"),
            .init(earlierSlotID: "predicate", laterSlotID: "object"), .init(earlierSlotID: "object", laterSlotID: "particle")
        ])])
        let clauses = try ClauseStructure.withPatterns(
            words: .init(grammar: grammar, entries: [give, up]), relationIDs: ["subject", "object"], roleIDs: ["actor", "affected"],
            clausePatterns: [pattern]
        )
        return try clauses.withExpressionDeclarations([.init(
            id: "give-up", senses: [.init(id: "relinquish", gloss: "give up possession")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )])
    }

    static func replacingInterpretations(
        in entry: LanguageConfiguration.Entry, with interpretations: [ClauseReading]
    ) throws -> LanguageConfiguration.Entry {
        guard let old = entry.description else { preconditionFailure("Expected a description to revise") }
        let updated = try LanguageDescription.withWholeFormCoverage(
            language: entry.language, words: old.words, clauses: old.clauses, readings: old.readings,
            clauseReadings: interpretations, writing: old.writing, wholeFormsByReadingID: old.wholeFormsByReadingID
        )
        return try .init(language: entry.language, description: updated, familyName: entry.familyName)
    }
}
