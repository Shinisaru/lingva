import Foundation
import LingvaKit

@main
struct SavedScopeAndActs {
    static func main() throws {
        let output = CommandLine.arguments.dropFirst().first
        let destination = output.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("saved-scope-and-acts-\(UUID().uuidString).json")
        defer {
            if output == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let language = try makeLanguage()
        var ukEnglish = Language(id: "en-gb", name: "UK English", phonology: language.phonology)
        ukEnglish.alias = "English"
        let ukEntry = LanguageConfiguration.Entry(language: ukEnglish, familyName: "English varieties")
        let clauses = try makeClauses(languageID: language.id)
        let prohibition = MeaningScope.Analysis(root: .operation("outer"), operators: [
            .init(id: "outer", kind: .obligation, operand: .operation("inner")),
            .init(id: "inner", kind: .negation, operand: .event(eventID))
        ])
        let waiver = MeaningScope.Analysis(root: .operation("outer"), operators: [
            .init(id: "outer", kind: .negation, operand: .operation("inner")),
            .init(id: "inner", kind: .obligation, operand: .event(eventID))
        ])
        let bare = MeaningScope.Analysis(root: .event(eventID))
        let prohibiting = try makePreparedReading(
            id: "prohibition", surface: ["you", "must", "not", "leave"], languageID: language.id
        )
        let waiving = try makePreparedReading(
            id: "waiver", surface: ["you", "don't", "have", "to", "leave"], wholeWord: "leave", languageID: language.id
        )
        let asking = try makePreparedReading(id: "question", surface: questionWords, wholeWord: "give", languageID: language.id)
        let question = makeQuestion(asking.reading)
        let custom = SpeechAct.Kind(rawValue: "clarification")
        let interpretations = [
            makeLeavingInterpretation(prohibiting.reading, scope: .analyses([prohibition])),
            makeLeavingInterpretation(waiving.reading, scope: .analyses([waiver, bare])),
            question.withScopeAndActs(scopeBindings: [.init(eventID: eventID, scope: .analyses([bare]))],
                                      speechActs: [.init(clauseID: "main", primary: .question)]),
            question.withScopeAndActs(scopeBindings: [.init(eventID: eventID, scope: .unspecified)],
                                      speechActs: [.init(clauseID: "main", primary: .request)]),
            question.withScopeAndActs(),
            question.withScopeAndActs(speechActs: [.init(clauseID: "main", primary: custom)])
        ]
        let entry = try makeEntry(
            language: language, clauses: clauses, readings: [prohibiting.reading, waiving.reading, asking.reading],
            interpretations: interpretations, coverage: [waiving.reading.id: waiving.claims, asking.reading.id: asking.claims]
        )
        try LanguageConfiguration(entries: [entry, ukEntry]).save(to: destination)
        let original = try Data(contentsOf: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == [entry, ukEntry])
        precondition(reopened.languages.map(\.alias) == ["English", "English"])
        precondition(reopened.families.first?.members.map(\.id) == [language.id, ukEnglish.id])
        let results = try inspect(reopened)
        precondition(results.count == interpretations.count)
        precondition(results.map(\.scope.scope) == [
            .analyses([prohibition]), .analyses([waiver, bare]), .analyses([bare]), .unspecified, .unspecified, .unspecified
        ])
        precondition(results.map(\.act.primary) == [nil, nil, .question, .request, nil, custom])
        precondition(results.dropFirst(2).allSatisfy { $0.act.form == .interrogative && $0.act.construction?.syntax.outcome == .fits })

        guard let saved = reopened.entries.first, let description = saved.description, let savedClauses = description.clauses else {
            preconditionFailure("Expected the reopened clause structure")
        }
        let reorderedEntry = try makeEntry(
            language: saved.language, clauses: savedClauses, readings: description.readings,
            interpretations: Array(description.clauseReadings.reversed()), coverage: description.wholeFormsByReadingID
        )
        try LanguageConfiguration(entries: [reorderedEntry, ukEntry]).save(to: destination)
        let reordered = try LanguageConfiguration.load(from: destination)
        precondition(reordered.entries == [reorderedEntry, ukEntry])
        let reorderedResults = try inspect(reordered)
        precondition(reorderedResults == Array(results.reversed()))

        try reopened.save(to: destination)
        let savedAgain = try Data(contentsOf: destination)
        precondition(savedAgain == original)
        print("You must not leave. Obligation scopes over negation, so leaving is prohibited.")
        print("You don’t have to leave. Negation scopes over obligation, so the stated requirement to leave is absent.")
        print("The bare event alternative and the order of the supplied analyses survive reopening.")
        print("Could you give it up? The same interrogative retains each selected act. One interpretation leaves intent open.")
        print("Reversing the interpretations preserves each scope and act. US English and UK English both retain the alias English.")
    }
}

private extension SavedScopeAndActs {
    struct Inspection: Equatable {
        let act: SpeechAct
        let scope: MeaningScope
    }

    static let eventID = "event"
    static let questionWords = ["could", "you", "give", "it", "up"]

    static func inspect(_ configuration: LanguageConfiguration) throws -> [Inspection] {
        guard let entry = configuration.entries.first, let description = entry.description else {
            preconditionFailure("Expected the saved grammatical description")
        }
        let questions = description.clauseReadings.filter { $0.grammarReading.id == "question" }
        precondition(questions.count == 4 && questions.allSatisfy { $0.grammarReading == questions.first?.grammarReading })
        precondition(questions.contains { $0.scopeBindings.isEmpty && $0.speechActs.isEmpty })
        precondition(questions.contains { $0.scopeBindings.first?.scope == .unspecified && $0.speechActs.first?.primary == .request })

        return try description.clauseReadings.map { interpretation in
            let scopes = try description.resolveSavedScopes(in: interpretation, language: entry.language)
            let acts = try description.resolveSavedSpeechActs(in: interpretation, language: entry.language)
            guard scopes.count == 1, acts.count == 1, let scope = scopes.first, let act = acts.first else {
                preconditionFailure("Expected one bound event and one clause per interpretation")
            }
            precondition(scope.event.event.id == eventID)
            if interpretation.grammarReading.id == "question" {
                switch scope.event.predicate {
                case let .expression(use):
                    precondition(use.sense.id == "relinquish")
                    precondition(use.components.map(\.word.id) == ["give", "up"])
                    precondition(use.arguments.map(\.argument.realization) == [.overt(.word("it"))])
                case .word:
                    preconditionFailure("Expected the GIVE UP expression predicate")
                }
                precondition(scope.event.roles.map(\.argument?.id) == ["subject", "object"])
                precondition(act.form == .interrogative)
            } else {
                switch scope.event.predicate {
                case let .word(word, sense):
                    precondition(word.id == "leave" && sense.id == "depart")
                case .expression:
                    preconditionFailure("Expected the LEAVE word predicate")
                }
            }
            return Inspection(act: act, scope: scope)
        }
    }

    static func makeClauses(languageID: Language.ID) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: languageID, categories: [:], morphemes: [.init(id: "word-unit")])
        let entries = [
            WordEntry(id: "leave", senses: [.init(id: "depart", gloss: "depart")], forms: [
                .init(id: "leave", phonologicalFormIDs: ["leave"])
            ]),
            WordEntry(id: "give", senses: [], forms: [.init(id: "give", phonologicalFormIDs: ["give"])]),
            WordEntry(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
        ]
        let words = try WordStructure(grammar: grammar, entries: entries)
        let question = ClauseStructure.ClausePattern(id: "yes-no", form: .interrogative, slots: [
            .init(id: "subject", allowedFillers: [.word], relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.lexicalEntry("give")]),
            .init(id: "object", allowedFillers: [.word], relationID: "object"),
            .init(id: "particle", allowedFillers: [.lexicalEntry("up")])
        ], orderAlternatives: [.init(id: "object-before-particle", constraints: [
            .init(earlierSlotID: "predicate", laterSlotID: "object"),
            .init(earlierSlotID: "object", laterSlotID: "particle")
        ])])
        let clauses = try ClauseStructure.withPatterns(
            words: words, relationIDs: ["subject", "object"], roleIDs: ["actor", "affected"], clausePatterns: [question]
        )
        let giveUp = MultiwordExpression(
            id: "give-up", senses: [.init(id: "relinquish", gloss: "give up possession")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        return try clauses.withExpressionDeclarations([giveUp])
    }

    static func makeEntry(
        language: Language, clauses: ClauseStructure, readings: [PreparedGrammaticalReading], interpretations: [ClauseReading],
        coverage: [String: [WordStructure.WholeFormCoverage]]
    ) throws -> LanguageConfiguration.Entry {
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: readings, clauseReadings: interpretations, wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description, familyName: "English varieties")
    }

    static func makeLanguage() throws -> Language {
        // Opaque segments isolate interpretation and coverage from phonetic modeling.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let segment = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
        let phonology = try Phonology(phonemes: [segment.id: segment])
        let forms = try ["you", "must", "not", "leave", "don't", "have", "to", "could", "give", "it", "up"].map {
            try PhonologicalForm(id: $0, syllables: [.init(nucleus: [segment.id], stress: .unannotated)])
        }
        var language = try Language(id: "en-us", name: "US English",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        language.alias = "English"
        return language
    }

    static func makeLeavingInterpretation(_ reading: PreparedGrammaticalReading, scope: MeaningScope.Selection) -> ClauseReading {
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "leave", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("you")))
        ])
        let event = ClauseReading.Event(id: eventID, clauseID: clause.id, roles: [
            .init(roleID: "actor", participantID: "listener", argumentID: "subject")
        ])
        return ClauseReading(grammarReading: reading, clauses: [clause], events: [event], participants: [.init(id: "listener")],
                             wordOrder: reading.words.map(\.id))
            .withMeaningSelections(eventBindings: [.init(eventID: eventID, predicate: .word(wordID: "leave", senseID: "depart"))])
            .withScopeAndActs(scopeBindings: [.init(eventID: eventID, scope: scope)])
    }

    static func makePreparedReading(
        id: String, surface: [String], wholeWord: String? = nil, languageID: Language.ID
    ) throws -> (reading: PreparedGrammaticalReading, claims: [WordStructure.WholeFormCoverage]) {
        let phrase = try PhonologicalPhrase(id: "spoken-\(id)", forms: surface, boundaries: surface.dropFirst().map { _ in .word })
        let words: [PreparedGrammaticalReading.Word] = surface.map { word in
            switch word {
            case "leave": .withLexicalReference(id: word, reference: .init(entryID: word, formID: word, senseID: "depart"))
            case "give", "up": .withLexicalReference(id: word, reference: .init(entryID: word, formID: word))
            default: .init(id: word)
            }
        }
        let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence] = surface.enumerated().compactMap { index, word in
            word == wholeWord ? nil : .init(id: "m-\(word)", morphemeID: "word-unit", grammaticalWordID: word,
                                           spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        let prepared = PreparedGrammaticalReading(id: id, languageID: languageID, phrase: phrase, words: words, morphemes: morphemes)
        let claims: [WordStructure.WholeFormCoverage] = wholeWord.map { word in
            guard let index = surface.firstIndex(of: word) else { preconditionFailure("Expected the whole word in the phrase") }
            return [.init(grammaticalWordID: word, spokenPositions: [.init(readingID: id, wordIndex: index)])]
        } ?? []
        return (prepared, claims)
    }

    static func makeQuestion(_ reading: PreparedGrammaticalReading) -> ClauseReading {
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "give", phraseID: "sentence", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("you"))),
            .init(id: "object", relationID: "object", realization: .overt(.word("it")))
        ], argumentsComplete: true)
        let event = ClauseReading.Event(id: eventID, clauseID: clause.id, roles: [
            .init(roleID: "actor", participantID: "listener", argumentID: "subject"),
            .init(roleID: "affected", participantID: "possession", argumentID: "object")
        ])
        let syntax = ClauseStructure.ConstructionAssignment(clauseID: clause.id, form: .interrogative, slots: [
            .init(slotID: "subject", occurrences: [.argument("subject")]),
            .init(slotID: "predicate", occurrences: [.member(.word("give"))]),
            .init(slotID: "object", occurrences: [.argument("object")]),
            .init(slotID: "particle", occurrences: [.member(.word("up"))])
        ])
        let use = MultiwordExpression.Use(id: "use", clauseID: clause.id, expressionID: "give-up", senseID: "relinquish", components: [
            .init(componentID: "verb", wordID: "give"), .init(componentID: "particle", wordID: "up")
        ], arguments: [.init(positionID: "object", argumentID: "object")])
        return ClauseReading.withConstructionSelections(
            grammarReading: reading, clauses: [clause],
            phrases: [.init(id: "sentence", members: questionWords.map(ClauseReading.Member.word))],
            events: [event], participants: [.init(id: "listener"), .init(id: "possession")], wordOrder: questionWords,
            constructionSelections: [.init(patternID: "yes-no", assignment: syntax)]
        ).withMeaningSelections(expressionUses: [use], eventBindings: [.init(eventID: eventID, predicate: .expression(useID: use.id))])
    }
}
