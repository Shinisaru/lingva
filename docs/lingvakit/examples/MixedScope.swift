import LingvaKit

@main
struct MixedScope {
    static func main() throws {
        let language = try makeLanguage()
        let clauses = try makeClauses(languageID: language.id)
        let event = EventMeaning.Binding(eventID: "leaving", predicate: .word(wordID: "leave", senseID: "depart"))
        let prohibition = MeaningScope.Analysis(root: .operation("outer"), operators: [
            .init(id: "outer", kind: .obligation, operand: .operation("inner")),
            .init(id: "inner", kind: .negation, operand: .event(event.eventID))
        ])
        let waiver = MeaningScope.Analysis(root: .operation("outer"), operators: [
            .init(id: "inner", kind: .obligation, operand: .event(event.eventID)),
            .init(id: "outer", kind: .negation, operand: .operation("inner"))
        ])
        let first = try makeReading(id: "prohibition", words: ["you", "must", "not", "leave"], languageID: language.id)
        let second = try makeReading(id: "waiver", words: ["you", "don't", "have", "to", "leave"], languageID: language.id)
        let results = try [
            (first, prohibition, "You must not leave. Leaving is prohibited."),
            (second, waiver, "You don’t have to leave. The stated obligation is absent.")
        ].map { sample, analysis, message in
            let meanings = try clauses.resolveMeaningScopesWithCoverage(
                [.init(eventID: event.eventID, scope: .analyses([analysis]))], eventBindings: [event],
                in: sample.reading, language: language, wholeForms: sample.claims
            )
            guard let meaning = meanings.first else { preconditionFailure("Expected the bound event") }
            precondition(meaning.scope == .analyses([analysis]))
            precondition(meaning.event.roles.first?.participant.id == "listener")
            print(message)
            return meaning.event
        }
        let bare = MeaningScope.Analysis(root: .event(event.eventID))
        let alternatives = [prohibition, waiver, bare]
        let unspecified = try clauses.resolveMeaningScopesWithCoverage(
            [], eventBindings: [event], in: first.reading, language: language, wholeForms: first.claims
        )
        let selected = try clauses.resolveMeaningScopesWithCoverage(
            [.init(eventID: event.eventID, scope: .analyses(alternatives))], eventBindings: [event],
            in: first.reading, language: language, wholeForms: first.claims
        )
        precondition(unspecified == [.init(event: results[0], scope: .unspecified)])
        precondition(selected == [.init(event: results[0], scope: .analyses(alternatives))])
        print("Unspecified scope stays open. Explicit alternatives retain their order, including the bare event.")
    }
}

private func makeClauses(languageID: String) throws -> ClauseStructure {
    let grammar = try Grammar(languageID: languageID, categories: [:], morphemes: [.init(id: "word-unit")])
    let leave = WordEntry(id: "leave", senses: [.init(id: "depart", gloss: "depart")], forms: [
        .init(id: "leave", phonologicalFormIDs: ["leave"])
    ])
    let words = try WordStructure(grammar: grammar, entries: [leave])
    return try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: ["actor"])
}

private func makeLanguage() throws -> Language {
    // Opaque segments keep the example focused on the supplied scope structure.
    let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let placeholder = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
    let phonology = try Phonology(phonemes: [placeholder.id: placeholder])
    let forms = try ["you", "must", "not", "don't", "have", "to", "leave"].map {
        try PhonologicalForm(id: $0, syllables: [.init(nucleus: [placeholder.id], stress: .unannotated)])
    }
    return try Language(id: "mixed-scope-example", name: "English scope example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeReading(
    id: String, words: [String], languageID: String
) throws -> (claims: [WordStructure.WholeFormCoverage], reading: ClauseReading) {
    let phrase = try PhonologicalPhrase(id: id, forms: words, boundaries: words.dropFirst().map { _ in .word })
    let reading = PreparedGrammaticalReading(id: id, languageID: languageID, phrase: phrase, words: words.map {
        $0 == "leave" ? .withLexicalReference(id: $0, reference: .init(entryID: "leave", formID: "leave", senseID: "depart")) : .init(id: $0)
    }, morphemes: words.enumerated().compactMap { index, word in
        if word == "leave" { return nil }
        return .init(id: "m-\(word)", morphemeID: "word-unit", grammaticalWordID: word, spans: [.init(wordIndex: index, segments: 0..<1)])
    })
    let clause = ClauseReading(grammarReading: reading, clauses: [
        .init(id: "main", predicateWordID: "leave", arguments: [
            .init(id: "subject", relationID: "subject", realization: .overt(.word("you")))
        ])
    ], events: [
        .init(id: "leaving", clauseID: "main", roles: [.init(roleID: "actor", participantID: "listener", argumentID: "subject")])
    ], participants: [.init(id: "listener")], wordOrder: words)
    guard let position = words.firstIndex(of: "leave") else { preconditionFailure("Expected a spoken predicate") }
    return ([.init(grammaticalWordID: "leave", spokenPositions: [.init(readingID: id, wordIndex: position)])], clause)
}
