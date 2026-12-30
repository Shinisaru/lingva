import Foundation
import LingvaKit

@main
struct DictionaryExpressionsExample {
    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first
        let destination = path.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("dictionary-expressions-\(UUID().uuidString).json")
        defer {
            if path == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let entry = try makeEntry()
        let original = inspect(entry)
        try LanguageConfiguration(entries: [entry]).save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        guard let loaded = reopened.entries.first else { preconditionFailure("Expected the saved variety") }
        precondition(inspect(loaded) == original)
        print("GIVE leads to GIVE UP and to GIVE BACK, which has no recorded example.")
        print("UP leads to both recorded uses of GIVE UP in the same sentence.")
        print("The uses select ‘\(original[0].resolvedUse.sense.gloss)’ and ‘\(original[1].resolvedUse.sense.gloss)’.")
        print("Gave keeps GIVE's lexical sense and past cell. It fills the separate object.")
        print("The second use has no event binding. Entry, spelling and speech lookup agree after reload.")
    }
}

private extension DictionaryExpressionsExample {
    static func inspect(_ entry: LanguageConfiguration.Entry) -> [LanguageDescription.DictionaryExpressionUse] {
        guard let description = entry.description, let give = description.inspectDictionaryEntry("give"),
              let up = description.inspectDictionaryEntry("up"), let reading = description.inspectDictionaryReading("giving"),
              let spelling = description.lookupDictionarySpelling("she gave it up", in: "latin").first else {
            preconditionFailure("Expected dictionary entry, reading and spelling evidence")
        }
        let uses = reading.expressionUses
        precondition(give.expressions.map(\.declaration.id) == ["give-up", "give-back"])
        precondition(give.expressions[0].uses == uses && give.expressions[1].uses.isEmpty)
        precondition(up.expressions.map(\.declaration.id) == ["give-up"] && up.expressions[0].uses == uses)
        precondition(uses.map(\.interpretationIndex) == [0, 1])
        precondition(uses.map(\.resolvedUse.sense.id) == ["abandon", "relinquish"])
        precondition(uses.map { $0.eventMeanings.map(\.binding.eventID) } == [["giving-up"], []])
        precondition(uses.allSatisfy {
            $0.componentUses.map(\.word.id) == ["gave", "up"] &&
                $0.componentUses.first?.cell?.id == "past" &&
                $0.componentUses.first?.senses == .selected(.init(id: "transfer", gloss: "transfer possession")) &&
                $0.resolvedUse.arguments.map(\.argument.realization) == [.overt(.word("it"))]
        })
        precondition(spelling.links.first?.scope == .reading && spelling.links.first?.reading == reading)
        precondition(description.lookupDictionarySpeech(["she", "gave", "it", "up"]).readings == [reading])
        return uses
    }

    static func makeEntry() throws -> LanguageConfiguration.Entry {
        let ids = ["she", "gave", "it", "up"]
        let language = try makeLanguage(ids: ids)
        let clauses = try makeStructure(languageID: language.id)
        let phrase = try PhonologicalPhrase(id: "utterance", forms: ids, boundaries: [.word, .word, .word])
        let reading = PreparedGrammaticalReading(id: "giving", languageID: language.id, phrase: phrase, words: [
            .init(id: "she"),
            .withLexicalReference(id: "gave", reference: .selectingCell(entryID: "give", cellID: "past", formID: "gave", senseID: "transfer")),
            .init(id: "it"),
            .withLexicalReference(id: "up", reference: .init(entryID: "up", formID: "up"))
        ], morphemes: ids.enumerated().filter { $0.element != "gave" }.map { position, id in
            .init(id: "use-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: position, segments: 0..<1)])
        })
        let coverage: [String: [WordStructure.WholeFormCoverage]] = [
            reading.id: [.init(grammaticalWordID: "gave", spokenPositions: [.init(readingID: reading.id, wordIndex: 1)])]
        ]
        let system = WritingSystem(id: "latin", spellings: [.init(id: "sentence", text: "she gave it up")])
        let link = WritingDescription.Link(id: "sentence-link", systemID: system.id, spellingID: "sentence", grammaticalReadingID: reading.id)
        let writing = try WritingDescription.withWholeFormCoverage(language: language, words: clauses.words, systems: [system],
                                                                  readings: [reading], links: [link], wholeFormsByReadingID: coverage)
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: [reading],
            clauseReadings: [makeInterpretation(reading, senseID: "abandon", bindEvent: true),
                             makeInterpretation(reading, senseID: "relinquish", bindEvent: false)],
            writing: writing, wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description)
    }

    static func makeInterpretation(_ reading: PreparedGrammaticalReading, senseID: String, bindEvent: Bool) -> ClauseReading {
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("she"))),
            .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
        ])
        let order = reading.words.map(\.id)
        let interpretation = ClauseReading(
            grammarReading: reading, clauses: [clause], phrases: [.init(id: "sentence", members: order.map(ClauseReading.Member.word))],
            events: [.init(id: "giving-up", clauseID: clause.id, roles: [
                .init(roleID: "affected", participantID: "referent", argumentID: "theme")
            ])], participants: [.init(id: "referent", label: bindEvent ? "the effort" : "the possession")], wordOrder: order
        )
        let use = MultiwordExpression.Use(id: "use", clauseID: clause.id, expressionID: "give-up", senseID: senseID,
                                         components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
                                         arguments: [.init(positionID: "object", argumentID: "theme")])
        return interpretation.withMeaningSelections(expressionUses: [use], eventBindings: bindEvent
            ? [.init(eventID: "giving-up", predicate: .expression(useID: use.id))]
            : [])
    }

    static func makeLanguage(ids: [String]) throws -> Language {
        let segment = Phoneme(id: "token", kind: .vowel(.init(initialQuality: .init(
            height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let forms = try ids.map { id in
            (id, try PhonologicalForm(id: id, syllables: [.init(nucleus: [segment.id], stress: .unannotated)]))
        }
        return try .init(id: "en-dictionary-expressions", name: "English expression lookup example",
                         phonologicalForms: Dictionary(uniqueKeysWithValues: forms), phonology: .init(phonemes: [segment.id: segment]))
    }

    static func makeStructure(languageID: String) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: languageID, categories: ["tense": ["past"]], morphemes: [.init(id: "unit")])
        let give = WordEntry.withParadigm(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
            .init(id: "gave", phonologicalFormIDs: ["gave"])
        ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])])
        let up = WordEntry(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
        let back = WordEntry(id: "back", senses: [], forms: [])
        let words = try WordStructure(grammar: grammar, entries: [give, up, back])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: ["affected"])
        let verb = MultiwordExpression.Component(id: "verb", entryID: give.id)
        let object = MultiwordExpression.ArgumentPosition(id: "object", relationID: "object")
        let giveUp = MultiwordExpression(
            id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort"), .init(id: "relinquish", gloss: "give up possession")],
            components: [verb, .init(id: "particle", entryID: up.id)], argumentPositions: [object]
        )
        let giveBack = MultiwordExpression(id: "give-back", senses: [.init(id: "return", gloss: "return something")],
                                          components: [verb, .init(id: "particle", entryID: back.id)], argumentPositions: [object])
        return try clauses.withExpressionDeclarations([giveUp, giveBack])
    }
}
