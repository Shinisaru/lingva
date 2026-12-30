import LingvaKit

@main
struct SpeechActsExample {
    private static let order = ["could", "you", "close", "the", "door"]

    static func main() throws {
        let language = try makeLanguage()
        let clauses = try makeStructure(languageID: language.id)
        let detailed = try makeReading(languageID: language.id, wholeClose: false)
        let mixed = try makeReading(languageID: language.id, wholeClose: true)
        let wholeForms: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: "close", spokenPositions: [.init(readingID: mixed.grammarReading.id, wordIndex: 2)])
        ]
        let candidates: [(SpeechAct.Kind?, String)] = [
            (.question, "Question about ability"), (.request, "Request"), (nil, "Unspecified intent")
        ]
        print("Could you close the door?")
        try candidates.forEach { primary, label in
            let assignments: [SpeechAct.Assignment] = primary.map { [.init(clauseID: "main", primary: $0)] } ?? []
            let acts = try clauses.resolveSpeechActs(assignments, in: detailed)
            let coveredActs = try clauses.resolveSpeechActs(assignments, in: mixed, language: language, wholeForms: wholeForms)
            precondition(acts == coveredActs)
            precondition(acts.count == 1 && acts.first?.primary == primary)
            precondition(acts.first?.form == .interrogative && acts.first?.construction?.syntax.outcome == .fits)
            print("\(label) · interrogative")
        }
        try showUsageIndependence(using: clauses, in: detailed)
    }

    private static func makeLanguage() throws -> Language {
        // Placeholder segments keep the example focused on clause evidence and intent.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let segment = Phoneme(id: "unit", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
        let phonology = try Phonology(phonemes: [segment.id: segment])
        let forms = try order.map { id in
            try PhonologicalForm(id: id, syllables: [.init(nucleus: [segment.id], stress: .unannotated)])
        }
        return try Language(id: "speech-act-example", name: "Speech act example",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
    }

    private static func makeReading(languageID: String, wholeClose: Bool) throws -> ClauseReading {
        let speech = try PhonologicalPhrase(id: "speech", forms: order, boundaries: order.dropFirst().map { _ in .word })
        let prepared = PreparedGrammaticalReading(id: "prepared", languageID: languageID, phrase: speech, words: order.map { id in
            id == "could" || id == "close" ? .withLexicalReference(id: id, reference: .init(entryID: id, formID: id)) : .init(id: id)
        }, morphemes: order.enumerated().compactMap { index, id in
            wholeClose && id == "close" ? nil : .init(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id,
                                                        spans: [.init(wordIndex: index, segments: 0..<1)])
        })
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "close", phraseID: "sentence")
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: clause.id, form: .interrogative, slots: [
            .init(slotID: "predicate", occurrences: [.member(.word("close"))])
        ])
        return .withConstructionSelections(
            grammarReading: prepared, clauses: [clause], phrases: [.init(id: "sentence", members: order.map(ClauseReading.Member.word))],
            participants: [.init(id: "listener")], wordOrder: order,
            constructionSelections: [.init(patternID: "yes-no", assignment: assignment)]
        )
    }

    private static func makeStructure(languageID: String) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: languageID, categories: [:], morphemes: [.init(id: "unit")])
        let entries = ["could", "close"].map { id in
            WordEntry(id: id, senses: [], forms: [.init(id: id, phonologicalFormIDs: [id])])
        }
        let words = try WordStructure(grammar: grammar, entries: entries)
        let question = ClauseStructure.ClausePattern(id: "yes-no", form: .interrogative, slots: [
            .init(id: "predicate", allowedFillers: [.word], cardinality: .init(minimum: 1, maximum: 1))
        ])
        return try .withPatterns(words: words, relationIDs: [], roleIDs: [], clausePatterns: [question])
    }

    private static func showUsageIndependence(using clauses: ClauseStructure, in reading: ClauseReading) throws {
        let condition = UsageCondition(languageID: reading.grammarReading.languageID, entryID: "could", formID: "could", requirements: [
            .init(.register, allowedValues: ["formal"]), .init(.politeness(.addressee), allowedValues: ["deferential"])
        ])
        let control: [SpeechAct.Assignment] = [.init(clauseID: "main", primary: .request)]
        let request = try clauses.resolveSpeechActs(control, in: reading)
        let contexts: [(String, String, [UsageCheck.Outcome])] = [
            ("formal", "deferential", [.fits, .fits]), ("casual", "deferential", [.conflicts, .fits]),
            ("formal", "familiar", [.fits, .conflicts])
        ]
        try contexts.forEach { register, politeness, expected in
            let context = UsageContext(register: register, participants: [.addressee: "listener"], politeness: [.addressee: politeness])
            let usage = try clauses.checkUsage(condition, for: "could", context: context, in: reading)
            let acts = try clauses.resolveSpeechActs(control, in: reading)
            precondition(usage.requirementChecks.map(\.outcome) == expected)
            precondition(acts == request)
        }
        print("The authored request stays fixed when register or addressee politeness changes.")
    }
}
