import Foundation
import LingvaKit

@main
struct SavedMeaningsExample {
    static func main() throws {
        let output = CommandLine.arguments.dropFirst().first
        let destination = output.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("saved-meanings-\(UUID().uuidString).json")
        defer {
            if output == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let language = try makeLanguage()
        let clauses = try makeClauses(languageID: language.id)
        let detailed = try makePreparedReading(languageID: language.id, wholeGave: false)
        let mixed = try makePreparedReading(languageID: language.id, wholeGave: true)
        let coverage: [String: [WordStructure.WholeFormCoverage]] = [
            mixed.id: [.init(grammaticalWordID: "gave", spokenPositions: [.init(readingID: mixed.id, wordIndex: 1)])]
        ]
        let choices: [(PreparedGrammaticalReading, String, String, Bool)] = [
            (detailed, "abandon", "the effort", true),
            (mixed, "abandon", "the effort", true),
            (mixed, "relinquish", "the possession", true),
            (mixed, "relinquish", "the possession", false)
        ]
        let interpretations = choices.map { interpret($0.0, senseID: $0.1, objectLabel: $0.2, bindEvent: $0.3) }
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: [detailed, mixed],
            clauseReadings: interpretations, wholeFormsByReadingID: coverage
        )
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        try LanguageConfiguration(entries: [entry]).save(to: destination)
        let original = try Data(contentsOf: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == [entry])
        guard let saved = reopened.entries.first, let savedDescription = saved.description else {
            preconditionFailure("Expected a saved language description")
        }
        let results = try savedDescription.clauseReadings.map {
            try inspect($0, in: savedDescription, language: saved.language)
        }
        precondition(results == [
            "With detailed coverage for gave, GIVE UP selects ‘abandon an effort’. The affected participant is the effort.",
            "With whole-form coverage for gave, GIVE UP selects ‘abandon an effort’. The affected participant is the effort.",
            "With whole-form coverage for gave, GIVE UP selects ‘give up possession’. The affected participant is the possession.",
            "With whole-form coverage for gave, GIVE UP selects ‘give up possession’. The event binding is omitted."
        ])

        let reversed = try LanguageDescription.withWholeFormCoverage(
            language: saved.language, clauses: savedDescription.clauses, readings: savedDescription.readings,
            clauseReadings: Array(savedDescription.clauseReadings.reversed()),
            wholeFormsByReadingID: savedDescription.wholeFormsByReadingID
        )
        let reversedEntry = try LanguageConfiguration.Entry(language: saved.language, description: reversed)
        try LanguageConfiguration(entries: [reversedEntry]).save(to: destination)
        let reordered = try LanguageConfiguration.load(from: destination)
        precondition(reordered.entries == [reversedEntry])
        guard let reorderedEntry = reordered.entries.first, let reorderedDescription = reorderedEntry.description else {
            preconditionFailure("Expected reordered interpretations")
        }
        let reorderedResults = try reorderedDescription.clauseReadings.map {
            try inspect($0, in: reorderedDescription, language: reorderedEntry.language)
        }
        precondition(reorderedResults == Array(results.reversed()))

        try reopened.save(to: destination)
        let savedAgain = try Data(contentsOf: destination)
        precondition(savedAgain == original)
        results.forEach { print($0) }
        print("Gave keeps GIVE's past cell. It fills the separate object in each use.")
        print("The same selections and roles reopen after reversing the interpretations.")
    }
}

private extension SavedMeaningsExample {
    static func inspect(_ reading: ClauseReading, in description: LanguageDescription, language: Language) throws -> String {
        let resolved = try description.resolveSavedMeanings(in: reading, language: language)
        guard resolved.expressionUses.count == 1, let use = resolved.expressionUses.first else {
            preconditionFailure("Expected the saved GIVE UP use")
        }
        precondition(use.components.map(\.word.id) == ["gave", "up"])
        precondition(use.components.first?.word.lexicalReference == .selectingCell(entryID: "give", cellID: "past", formID: "gave"))
        precondition(use.arguments.map(\.argument.realization) == [.overt(.word("it"))])
        let syntax = try description.checkSavedConstructions(in: reading, language: language)
        precondition(syntax.map(\.syntax.outcome) == [.fits])

        let coverage = description.wholeFormsByReadingID[reading.grammarReading.id]
        let form = coverage == nil ? "detailed" : "whole-form"
        let summary = "With \(form) coverage for gave, GIVE UP selects ‘\(use.sense.gloss)’."
        guard let meaning = resolved.eventMeanings.first else {
            return summary + " The event binding is omitted."
        }
        precondition(resolved.eventMeanings.count == 1)
        precondition(meaning.predicate == .expression(use))
        precondition(meaning.roles.map(\.role.roleID) == ["actor", "affected"])
        precondition(meaning.roles.map(\.argument?.id) == ["subject", "theme"])
        precondition(meaning.roles.map(\.participant.id) == ["woman", "referent"])
        guard let label = meaning.roles.last?.participant.label else {
            preconditionFailure("Expected the affected participant's label")
        }
        return summary + " The affected participant is \(label)."
    }

    static func interpret(_ reading: PreparedGrammaticalReading, senseID: String, objectLabel: String, bindEvent: Bool) -> ClauseReading {
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("she"))),
            .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
        ], argumentsComplete: true)
        let syntax = ClauseStructure.ConstructionAssignment(clauseID: clause.id, slots: [
            .init(slotID: "subject", occurrences: [.argument("subject")]),
            .init(slotID: "verb", occurrences: [.member(.word("gave"))]),
            .init(slotID: "object", occurrences: [.argument("theme")]),
            .init(slotID: "particle", occurrences: [.member(.word("up"))])
        ])
        let event = ClauseReading.Event(id: "event", clauseID: clause.id, roles: [
            .init(roleID: "actor", participantID: "woman", argumentID: "subject"),
            .init(roleID: "affected", participantID: "referent", argumentID: "theme")
        ])
        let interpretation = ClauseReading.withConstructionSelections(
            grammarReading: reading, clauses: [clause],
            phrases: [.init(id: "sentence", members: [.word("she"), .word("gave"), .word("it"), .word("up")])],
            events: [event], participants: [.init(id: "woman", label: "the woman"), .init(id: "referent", label: objectLabel)],
            wordOrder: reading.words.map(\.id), constructionSelections: [.init(patternID: "particle-order", assignment: syntax)]
        )
        let use = MultiwordExpression.Use(
            id: "use", clauseID: clause.id, expressionID: "give-up", senseID: senseID,
            components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
            arguments: [.init(positionID: "object", argumentID: "theme")]
        )
        let bindings: [EventMeaning.Binding] = bindEvent ? [.init(eventID: event.id, predicate: .expression(useID: use.id))] : []
        return interpretation.withMeaningSelections(expressionUses: [use], eventBindings: bindings)
    }

    static func makeClauses(languageID: Language.ID) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: languageID, categories: ["tense": ["past"]], morphemes: [.init(id: "word-unit")])
        let give = WordEntry.withParadigm(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
            .init(id: "gave", phonologicalFormIDs: ["gave"])
        ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])])
        let up = WordEntry(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
        let words = try WordStructure(grammar: grammar, entries: [give, up])
        let pattern = ClauseStructure.ClausePattern(id: "particle-order", slots: [
            .init(id: "subject", allowedFillers: [.word], relationID: "subject"),
            .init(id: "verb", allowedFillers: [.lexicalEntry("give")]),
            .init(id: "object", allowedFillers: [.word], relationID: "object"),
            .init(id: "particle", allowedFillers: [.lexicalEntry("up")])
        ], orderAlternatives: [.init(id: "object-before-particle", constraints: [
            .init(earlierSlotID: "verb", laterSlotID: "object"),
            .init(earlierSlotID: "object", laterSlotID: "particle")
        ])])
        let clauses = try ClauseStructure.withPatterns(
            words: words, relationIDs: ["subject", "object"], roleIDs: ["actor", "affected"], clausePatterns: [pattern]
        )
        let expression = MultiwordExpression(
            id: "give-up",
            senses: [.init(id: "abandon", gloss: "abandon an effort"), .init(id: "relinquish", gloss: "give up possession")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        return try clauses.withExpressionDeclarations([expression])
    }

    static func makeLanguage() throws -> Language {
        // The example uses an opaque segment to focus on occurrence coverage and meaning.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let placeholder = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                                  quantity: .unmarked)
        let phonology = try Phonology(phonemes: [placeholder.id: placeholder])
        let forms = try ["she", "gave", "it", "up"].map {
            try PhonologicalForm(id: $0, syllables: [.init(nucleus: [placeholder.id], stress: .unannotated)])
        }
        return try Language(id: "en-saved-meanings", name: "English meaning example",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
    }

    static func makePreparedReading(languageID: Language.ID, wholeGave: Bool) throws -> PreparedGrammaticalReading {
        let id = wholeGave ? "whole-gave" : "detailed"
        let order = ["she", "gave", "it", "up"]
        let phrase = try PhonologicalPhrase(id: "spoken-\(id)", forms: order, boundaries: [.word, .word, .word])
        return PreparedGrammaticalReading(id: id, languageID: languageID, phrase: phrase, words: [
            .init(id: "she"), .withLexicalReference(id: "gave", reference: .selectingCell(entryID: "give", cellID: "past", formID: "gave")),
            .init(id: "it"), .withLexicalReference(id: "up", reference: .init(entryID: "up", formID: "up"))
        ], morphemes: order.enumerated().compactMap { index, wordID in
            if wholeGave && wordID == "gave" { return nil }
            return .init(id: "m-\(wordID)", morphemeID: "word-unit", grammaticalWordID: wordID,
                         spans: [.init(wordIndex: index, segments: 0..<1)])
        })
    }
}
