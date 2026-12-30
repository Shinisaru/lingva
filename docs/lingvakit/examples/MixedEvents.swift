import LingvaKit

@main
struct MixedEvents {
    static func main() throws {
        let language = try makeLanguage()
        let clauses = try makeClauses(languageID: language.id)
        let reading = try makeReading(languageID: language.id)
        let claims: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: "gave", spokenPositions: [.init(readingID: reading.grammarReading.id, wordIndex: 1)])
        ]
        let declaration = MultiwordExpression(
            id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        let use = MultiwordExpression.Use(
            id: "give-up-use", clauseID: "main", expressionID: declaration.id, senseID: "abandon",
            components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
            arguments: [.init(positionID: "object", argumentID: "theme")]
        )
        let binding = EventMeaning.Binding(eventID: "abandoning", predicate: .expression(useID: use.id))
        let meanings = try clauses.resolveEventMeaningsWithCoverage(
            [binding], expressionUses: [use], expressionDeclarations: [declaration], in: reading, language: language, wholeForms: claims
        )
        guard let meaning = meanings.first else { preconditionFailure("Expected the explicitly bound event") }
        let expression: MultiwordExpression.ResolvedUse
        switch meaning.predicate {
        case let .expression(use): expression = use
        case .word: preconditionFailure("Expected the supplied GIVE UP use")
        }
        precondition(expression.components.first?.word.lexicalReference == .selectingCell(entryID: "give", cellID: "past", formID: "gave"))
        precondition(expression.arguments.first?.argument.realization == .overt(.word("it")))
        print("The event selects GIVE UP’s ‘\(expression.sense.gloss)’ sense.")
        print("Whole-form gave retains the past selection on GIVE. It fills the separate object.")
        ["actor", "affected"].forEach { id in
            guard let role = meaning.roles.first(where: { $0.role.roleID == id }), let argument = role.argument,
                  let label = role.participant.label else {
                preconditionFailure("Expected the authored participant and argument")
            }
            print("\(id) = \(label), grammatical relation = \(argument.relationID)")
        }

        let unbound = try clauses.resolveEventMeaningsWithCoverage(
            [], expressionUses: [use], expressionDeclarations: [declaration], in: reading, language: language, wholeForms: claims
        )
        precondition(unbound.isEmpty)
        print("The authored event and expression still need an explicit binding to return a meaning.")
    }
}

private func makeClauses(languageID: String) throws -> ClauseStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["tense": ["past"]], morphemes: [.init(id: "word-unit")])
    let give = WordEntry.withParadigm(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
        .init(id: "gave", phonologicalFormIDs: ["gave"])
    ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])])
    let up = WordEntry(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
    let words = try WordStructure(grammar: grammar, entries: [give, up])
    return try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: ["actor", "affected"])
}

private func makeLanguage() throws -> Language {
    // Opaque segments keep the example focused on authored meaning and occurrence coverage.
    let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let placeholder = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
    let phonology = try Phonology(phonemes: [placeholder.id: placeholder])
    let forms = try ["she", "gave", "it", "up"].map {
        try PhonologicalForm(id: $0, syllables: [.init(nucleus: [placeholder.id], stress: .unannotated)])
    }
    return try Language(id: "mixed-event-example", name: "English event example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeReading(languageID: String) throws -> ClauseReading {
    let order = ["she", "gave", "it", "up"]
    let phrase = try PhonologicalPhrase(id: "spoken", forms: order, boundaries: [.word, .word, .word])
    let prepared = PreparedGrammaticalReading(id: "prepared", languageID: languageID, phrase: phrase, words: [
        .init(id: "she"), .withLexicalReference(id: "gave", reference: .selectingCell(entryID: "give", cellID: "past", formID: "gave")),
        .init(id: "it"), .withLexicalReference(id: "up", reference: .init(entryID: "up", formID: "up"))
    ], morphemes: order.enumerated().compactMap { index, id in
        id == "gave" ? nil : .init(id: "m-\(id)", morphemeID: "word-unit", grammaticalWordID: id,
                                  spans: [.init(wordIndex: index, segments: 0..<1)])
    })
    let clause = ClauseReading.Clause(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [
        .init(id: "subject", relationID: "subject", realization: .overt(.word("she"))),
        .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
    ], argumentsComplete: true)
    return .init(grammarReading: prepared, clauses: [clause], phrases: [
        .init(id: "sentence", members: [.word("she"), .phrase("predicate-group")]),
        .init(id: "predicate-group", members: [.word("gave"), .word("it"), .word("up")])
    ], events: [
        .init(id: "abandoning", clauseID: "main", roles: [
            .init(roleID: "actor", participantID: "woman", argumentID: "subject"),
            .init(roleID: "affected", participantID: "effort", argumentID: "theme")
        ])
    ], participants: [.init(id: "woman", label: "the woman"), .init(id: "effort", label: "the effort")], wordOrder: order)
}
