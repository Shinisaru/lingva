import Foundation
import LingvaKit

@main
struct SavedConstructionsExample {
    static func main() throws {
        let output = CommandLine.arguments.dropFirst().first
        let destination = output.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("saved-constructions-\(UUID().uuidString).json")
        defer {
            if output == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let language = try makeLanguage()
        let clauses = try makeClauses(languageID: language.id)
        let mixed = try makeReading(in: language, verb: "run", verbMorphemes: [])
        let detailed = try makeReading(in: language, verb: "runs", verbMorphemes: [
            .init(id: "run-base", morphemeID: "run-stem", grammaticalWordID: "verb",
                  spans: [.init(wordIndex: 1, segments: 0..<3)]),
            .init(id: "runs-ending", morphemeID: "present-ending", grammaticalWordID: "verb",
                  spans: [.init(wordIndex: 1, segments: 3..<4)])
        ])
        let coverage: [String: [WordStructure.WholeFormCoverage]] = [
            mixed.id: [.init(grammaticalWordID: "verb", spokenPositions: [.init(readingID: mixed.id, wordIndex: 1)])]
        ]
        let interpretations = [
            interpret(mixed, as: .subjectFirst),
            interpret(mixed, as: .predicateFirst),
            interpret(detailed, as: .subjectFirst)
        ]

        let results = try [interpretations, Array(interpretations.reversed())].map { order in
            let description = try LanguageDescription.withWholeFormCoverage(
                language: language, clauses: clauses, readings: [mixed, detailed],
                clauseReadings: order, wholeFormsByReadingID: coverage
            )
            let entry = try LanguageConfiguration.Entry(language: language, description: description)
            try LanguageConfiguration(entries: [entry]).save(to: destination)
            let reopened = try LanguageConfiguration.load(from: destination)
            precondition(reopened.entries == [entry])
            guard let saved = reopened.entries.first, let savedDescription = saved.description else {
                preconditionFailure("Expected the saved construction description")
            }
            return try savedDescription.clauseReadings.map { reading in
                try inspect(reading, in: savedDescription, language: saved.language)
            }
        }
        precondition(results[1] == Array(results[0].reversed()))
        results[0].forEach { print($0) }
        print("Reversing the interpretation list preserves each selection, nested assignment and check result.")
    }

    private static func inspect(_ reading: ClauseReading, in description: LanguageDescription, language: Language) throws -> String {
        let checks = try description.checkSavedConstructions(in: reading, language: language)
        guard checks.count == 1, let check = checks.first,
              let pattern = Pattern(rawValue: check.selection.patternID) else {
            preconditionFailure("Expected exactly one saved pattern selection per interpretation")
        }
        let expectedOrder: ClauseStructure.ConstructionOutcome = pattern == .subjectFirst ? .fits : .conflicts
        let expectedAgreement: ClauseStructure.AgreementCheck.Outcome = reading.grammarReading.id == "she-runs" ? .fits : .conflicts
        precondition(check.syntax.clause.orderAlternatives.map(\.outcome) == [expectedOrder])
        precondition(check.agreement.outcome == expectedAgreement && check.agreement.source == .argument("subject-argument"))
        precondition(check.syntax.phrases.map(\.patternID) == ["pronoun-phrase"])
        precondition(check.patternAgreementConstructionID == pattern.agreementConstructionID)
        precondition(check.clauseAgreementConstructionID == "subject-number")
        precondition(check.hasAgreementDiscrepancy == (pattern == .predicateFirst))
        let label = reading.grammarReading.phrase.forms.joined(separator: " ")
        let clauseAgreement = check.clauseAgreementConstructionID ?? "omitted"
        let patternAgreement = check.patternAgreementConstructionID ?? "omitted"
        let discrepancy = check.hasAgreementDiscrepancy ? " The agreement references differ." : ""
        return "For \(label) with \(pattern.rawValue), order \(expectedOrder) and agreement \(expectedAgreement)"
            + " (pattern reference \(patternAgreement), clause selection \(clauseAgreement))." + discrepancy
    }
}

private enum Pattern: String, CaseIterable {
    case predicateFirst = "predicate-first"
    case subjectFirst = "subject-first"
}

private extension Pattern {
    var agreementConstructionID: String { self == .subjectFirst ? "subject-number" : "plural-default" }
    var predicateSlotID: String { self == .subjectFirst ? "predicate" : "initial-predicate" }
    var subjectSlotID: String { self == .subjectFirst ? "subject" : "following-subject" }

    func declaration() -> ClauseStructure.ClausePattern {
        let order = self == .subjectFirst
            ? ClauseStructure.Precedence(earlierSlotID: subjectSlotID, laterSlotID: predicateSlotID)
            : ClauseStructure.Precedence(earlierSlotID: predicateSlotID, laterSlotID: subjectSlotID)
        return .init(id: rawValue, form: .declarative, agreementConstructionID: agreementConstructionID, slots: [
            .init(id: subjectSlotID, allowedFillers: [.phrase("pronoun-phrase")], relationID: "subject"),
            .init(id: predicateSlotID, allowedFillers: [.lexicalEntry("run")])
        ], orderAlternatives: [.init(id: rawValue, constraints: [order])])
    }
}

private func consonant(
    _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
    phonation: Phoneme.Phonation, nasality: Phoneme.Nasality = .oral
) -> Phoneme {
    .init(id: id, kind: .consonant(.init(
        manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified
    )), phonation: phonation, nasality: nasality, quantity: .unmarked)
}

private func interpret(_ reading: PreparedGrammaticalReading, as pattern: Pattern) -> ClauseReading {
    let subject = ClauseReading.Argument(id: "subject-argument", relationID: "subject",
                                        realization: .overt(.phrase("subject-phrase")), features: ["number": .specified("sg")])
    let clause = ClauseReading.Clause(id: "main", predicateWordID: "verb", constructionID: "subject-number",
                                      arguments: [subject], argumentsComplete: true)
    let assignment = ClauseStructure.ConstructionAssignment(clauseID: clause.id, form: .declarative, slots: [
        .init(slotID: pattern.subjectSlotID, occurrences: [.argument(subject.id)]),
        .init(slotID: pattern.predicateSlotID, occurrences: [.member(.word("verb"))])
    ], phraseAssignments: [
        .init(phraseID: "subject-phrase", patternID: "pronoun-phrase", slots: [
            .init(slotID: "head", occurrences: [.member(.word("subject"))])
        ])
    ])
    return ClauseReading.withConstructionSelections(
        grammarReading: reading, clauses: [clause],
        phrases: [.init(id: "subject-phrase", members: [.word("subject")], headWordID: "subject")],
        wordOrder: ["subject", "verb"],
        constructionSelections: [.init(patternID: pattern.rawValue, assignment: assignment)]
    )
}

private func makeClauses(languageID: Language.ID) throws -> ClauseStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["number": ["sg", "pl"]], morphemes: [
        .init(id: "she-stem"), .init(id: "run-stem"), .init(id: "present-ending")
    ])
    let she = WordEntry(id: "she", senses: [], forms: [
        .init(id: "she", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"])
    ])
    let run = WordEntry(id: "run", senses: [], forms: [
        .init(id: "run", features: ["number": .init(value: .specified("pl"))], phonologicalFormIDs: ["run"]),
        .init(id: "runs", features: ["number": .init(value: .specified("sg"))],
              morphemes: [.init(id: "base", morphemeID: "run-stem"), .init(id: "ending", morphemeID: "present-ending")],
              phonologicalFormIDs: ["runs"])
    ])
    let words = try WordStructure(grammar: grammar, entries: [she, run])
    return try ClauseStructure.withPatterns(words: words, relationIDs: ["subject"], roleIDs: [], constructions: [
        .init(id: "subject-number", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")])),
        .init(id: "plural-default", agreement: .init(categories: ["number"], controllers: [], defaultValues: ["number": "pl"]))
    ], phrasePatterns: [
        .init(id: "pronoun-phrase", slots: [.init(id: "head", allowedFillers: [.lexicalEntry("she")])])
    ], clausePatterns: Pattern.allCases.map { $0.declaration() })
}

private func makeLanguage() throws -> Language {
    let inventory = [
        consonant("n", manner: .stop, place: .alveolar, phonation: .modal, nasality: .nasal),
        consonant("z", manner: .fricative, place: .alveolar, phonation: .modal),
        consonant("ʃ", manner: .fricative, place: .postalveolar, phonation: .voiceless),
        consonant("ɹ", manner: .approximant, place: .alveolar, phonation: .modal),
        vowel("i", height: .close, backness: .front),
        vowel("ʌ", height: .openMid, backness: .back)
    ]
    let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    let forms: [PhonologicalForm] = try [
        .init(id: "she", syllables: [.init(nucleus: ["i"], onset: ["ʃ"], stress: .unannotated)]),
        .init(id: "run", syllables: [.init(coda: ["n"], nucleus: ["ʌ"], onset: ["ɹ"], stress: .primary)]),
        .init(id: "runs", syllables: [.init(coda: ["n", "z"], nucleus: ["ʌ"], onset: ["ɹ"], stress: .primary)])
    ]
    return try Language(id: "en-saved-constructions", name: "English construction example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeReading(
    in language: Language, verb: String, verbMorphemes: [PreparedGrammaticalReading.MorphemeOccurrence]
) throws -> PreparedGrammaticalReading {
    let id = "she-\(verb)"
    let phrase = try PhonologicalPhrase(id: id, forms: ["she", verb], boundaries: [.word])
    return .init(id: id, languageID: language.id, phrase: phrase, words: [
        .withLexicalReference(id: "subject", reference: .init(entryID: "she", formID: "she")),
        .withLexicalReference(id: "verb", reference: .init(entryID: "run", formID: verb))
    ], morphemes: [
        .init(id: "she-use", morphemeID: "she-stem", grammaticalWordID: "subject", spans: [.init(wordIndex: 0, segments: 0..<2)])
    ] + verbMorphemes)
}

private func vowel(_ id: String, height: Vowel.Height, backness: Vowel.Backness) -> Phoneme {
    let quality = Vowel.Quality(height: height, backness: backness, rounding: .unrounded, tongueRoot: .unmarked)
    return .init(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .unmarked)
}
