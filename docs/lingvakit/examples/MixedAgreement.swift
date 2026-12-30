import LingvaKit

@main
struct MixedAgreementExample {
    static func main() throws {
        let language = try makeLanguage()
        let clauses = try makeClauses(languageID: language.id)
        let pattern = ClauseStructure.ClausePattern(id: "declarative-order", form: .declarative, agreementConstructionID: "present", slots: [
            .init(id: "subject-slot", allowedFillers: [.word], relationID: "subject"),
            .init(id: "predicate-slot", allowedFillers: [.lexicalEntry("run")])
        ], orderAlternatives: [.init(id: "subject-first", constraints: [
            .init(earlierSlotID: "subject-slot", laterSlotID: "predicate-slot")
        ])])
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: "main", form: .declarative, slots: [
            .init(slotID: "subject-slot", occurrences: [.argument("subject-argument")]),
            .init(slotID: "predicate-slot", occurrences: [.member(.word("verb"))])
        ])

        let cases: [(String, String, Bool, ClauseStructure.ConstructionOutcome, ClauseStructure.AgreementCheck.Outcome)] = [
            ("she", "runs", false, .fits, .fits), ("they", "run", false, .fits, .fits),
            ("she", "run", false, .fits, .conflicts), ("they", "runs", false, .fits, .conflicts),
            ("she", "runs", true, .conflicts, .fits)
        ]
        try cases.forEach { subject, verb, reversed, expectedOrder, expectedAgreement in
            let sample = try makeReading(subject: subject, verb: verb, reversed: reversed, languageID: language.id)
            let syntax = try clauses.checkConstructionWithCoverage(
                pattern, assignment: assignment, in: sample.clause, language: language, wholeForms: sample.coverage
            )
            let agreement = try clauses.checkAgreementWithCoverage(
                in: sample.clause, clauseID: "main", language: language, wholeForms: sample.coverage
            )
            precondition(syntax.clause.orderAlternatives.map(\.outcome) == [expectedOrder])
            precondition(agreement.outcome == expectedAgreement && agreement.source == .argument("subject-argument"))
            let label = sample.clause.grammarReading.phrase.forms.joined(separator: " ")
            let expectedNumber = agreement.expected["number"] ?? "unknown"
            print("\(label) — order \(expectedOrder), agreement \(agreement.outcome), expected number \(expectedNumber)")
        }
    }
}

private func makeClauses(languageID: String) throws -> ClauseStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["number": ["sg", "pl"], "tense": ["present"]],
                              morphemes: [.init(id: "pronoun-material")])
    let pronouns = [("she", "sg"), ("they", "pl")].map { id, number in
        WordEntry.withParadigm(id: id, senses: [], forms: [.init(id: id, phonologicalFormIDs: [id])],
                               cells: [.init(id: number, values: ["number": number], formIDs: [id])])
    }
    let verbs = [("runs", "sg"), ("run", "pl")].map { id, number in
        WordForm(id: id, features: ["number": .init(value: .specified(number)), "tense": .init(value: .specified("present"))],
                 phonologicalFormIDs: [id])
    }
    let words = try WordStructure(grammar: grammar, entries: pronouns + [.init(id: "run", senses: [], forms: verbs)])
    return try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [], constructions: [
        .init(id: "present", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
    ])
}

private func makeLanguage() throws -> Language {
    // Opaque single-segment inputs keep the example focused on clause and agreement evidence.
    let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let placeholder = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
    let phonology = try Phonology(phonemes: [placeholder.id: placeholder])
    let forms = try ["she", "they", "run", "runs"].map {
        try PhonologicalForm(id: $0, syllables: [.init(nucleus: [placeholder.id], stress: .unannotated)])
    }
    return try Language(id: "en-d45-example", name: "English agreement example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeReading(
    subject: String, verb: String, reversed: Bool, languageID: String
) throws -> (clause: ClauseReading, coverage: [WordStructure.WholeFormCoverage]) {
    let forms = reversed ? [verb, subject] : [subject, verb]
    let id = forms.joined(separator: "-")
    let phrase = try PhonologicalPhrase(id: id, forms: forms, boundaries: [.word])
    let subjectPosition = reversed ? 1 : 0
    let verbPosition = reversed ? 0 : 1
    let selectedCell = subject == "she" ? "sg" : "pl"
    let reading = PreparedGrammaticalReading(id: id, languageID: languageID, phrase: phrase, words: [
        .withLexicalReference(id: "subject", reference: .selectingCell(entryID: subject, cellID: selectedCell, formID: subject)),
        .withLexicalReference(id: "verb", reference: .init(entryID: "run", formID: verb))
    ], morphemes: [
        .init(id: "pronoun-use", morphemeID: "pronoun-material", grammaticalWordID: "subject",
              spans: [.init(wordIndex: subjectPosition, segments: 0..<1)])
    ])
    let clause = ClauseReading(grammarReading: reading, clauses: [
        .init(id: "main", predicateWordID: "verb", constructionID: "present", arguments: [
            .init(id: "subject-argument", relationID: "subject", realization: .overt(.word("subject")))
        ], argumentsComplete: true)
    ], wordOrder: reversed ? ["verb", "subject"] : ["subject", "verb"])
    return (clause, [.init(grammaticalWordID: "verb", spokenPositions: [.init(readingID: reading.id, wordIndex: verbPosition)])])
}
