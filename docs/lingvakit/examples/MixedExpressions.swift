import LingvaKit

@main
struct MixedExpressions {
    static func main() throws {
        let language = try makeLanguage()
        let clauses = try makeClauses(languageID: language.id)
        let reading = try makeReading(languageID: language.id)
        let coverage: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: "gave", spokenPositions: [.init(readingID: reading.grammarReading.id, wordIndex: 1)])
        ]
        let declaration = MultiwordExpression(
            id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        let selection = MultiwordExpression.Use(
            id: "use", clauseID: "main", expressionID: declaration.id, senseID: "abandon",
            components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
            arguments: [.init(positionID: "object", argumentID: "theme")]
        )
        let results = try clauses.resolveExpressionUsesWithCoverage(
            [selection], declarations: [declaration], in: reading, language: language, wholeForms: coverage
        )
        guard let resolved = results.first else { preconditionFailure("Expected the selected expression use") }
        precondition(resolved.components.map(\.word.id) == ["gave", "up"])
        precondition(resolved.components.first?.word.lexicalReference == .selectingCell(entryID: "give", cellID: "past", formID: "gave"))
        precondition(resolved.arguments.first?.argument.realization == .overt(.word("it")))
        print("GIVE UP selects ‘\(resolved.sense.gloss)’. Whole-form gave retains the past selection on GIVE.")
        print("The intervening word it supplies the separate object.")

        let pattern = ClauseStructure.ClausePattern(id: "particle-order", slots: [
            .init(id: "subject", allowedFillers: [.word], relationID: "subject"),
            .init(id: "verb", allowedFillers: [.lexicalEntry("give")]),
            .init(id: "object", allowedFillers: [.word], relationID: "object"),
            .init(id: "particle", allowedFillers: [.lexicalEntry("up")])
        ], orderAlternatives: [.init(id: "object-before-particle", constraints: [
            .init(earlierSlotID: "verb", laterSlotID: "object"),
            .init(earlierSlotID: "object", laterSlotID: "particle")
        ])])
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: "main", slots: [
            .init(slotID: "subject", occurrences: [.argument("actor")]),
            .init(slotID: "verb", occurrences: [.member(.word("gave"))]),
            .init(slotID: "object", occurrences: [.argument("theme")]),
            .init(slotID: "particle", occurrences: [.member(.word("up"))])
        ])
        let syntax = try clauses.checkConstructionWithCoverage(
            pattern, assignment: assignment, in: reading, language: language, wholeForms: coverage
        )
        let agreement = try clauses.checkAgreementWithCoverage(
            in: reading, clauseID: "main", language: language, wholeForms: coverage
        )
        precondition(syntax.outcome == .fits && agreement.outcome == .notApplicable)
        print("The supplied order fits. The past construction has no agreement rule.")

        let unselected = try clauses.resolveExpressionUsesWithCoverage(
            [], declarations: [declaration], in: reading, language: language, wholeForms: coverage
        )
        precondition(unselected.isEmpty)
        print("The same reading without a supplied use yields no expression selection.")
    }
}

private func makeClauses(languageID: String) throws -> ClauseStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["tense": ["past"]], morphemes: [.init(id: "word-unit")])
    let give = WordEntry.withParadigm(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
        .init(id: "gave", phonologicalFormIDs: ["gave"])
    ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])])
    let up = WordEntry(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
    let words = try WordStructure(grammar: grammar, entries: [give, up])
    return try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [], constructions: [.init(id: "past")])
}

private func makeLanguage() throws -> Language {
    // Opaque segments keep the example focused on the expression and its coverage.
    let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let placeholder = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
    let phonology = try Phonology(phonemes: [placeholder.id: placeholder])
    let forms = try ["she", "gave", "it", "up"].map {
        try PhonologicalForm(id: $0, syllables: [.init(nucleus: [placeholder.id], stress: .unannotated)])
    }
    return try Language(id: "mixed-expression-example", name: "English expression example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeReading(languageID: String) throws -> ClauseReading {
    let ids = ["she", "gave", "it", "up"]
    let phrase = try PhonologicalPhrase(id: "spoken", forms: ids, boundaries: [.word, .word, .word])
    let prepared = PreparedGrammaticalReading(id: "prepared", languageID: languageID, phrase: phrase, words: [
        .init(id: "she"), .withLexicalReference(id: "gave", reference: .selectingCell(entryID: "give", cellID: "past", formID: "gave")),
        .init(id: "it"), .withLexicalReference(id: "up", reference: .init(entryID: "up", formID: "up"))
    ], morphemes: ids.enumerated().compactMap { index, id in
        id == "gave" ? nil : .init(id: "m-\(id)", morphemeID: "word-unit", grammaticalWordID: id,
                                  spans: [.init(wordIndex: index, segments: 0..<1)])
    })
    let clause = ClauseReading.Clause(id: "main", predicateWordID: "gave", phraseID: "sentence",
                                      constructionID: "past", arguments: [
                                          .init(id: "actor", relationID: "subject", realization: .overt(.word("she"))),
                                          .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
                                      ], argumentsComplete: true)
    return .init(grammarReading: prepared, clauses: [clause], phrases: [
        .init(id: "sentence", members: [.word("she"), .phrase("predicate-group")]),
        .init(id: "predicate-group", members: [.word("gave"), .phrase("object"), .word("up")]),
        .init(id: "object", members: [.word("it")], headWordID: "it")
    ], wordOrder: ids)
}
