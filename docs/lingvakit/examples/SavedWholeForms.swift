import Foundation
import LingvaKit

@main
struct SavedWholeFormsExample {
    static func main() throws {
        let output = CommandLine.arguments.dropFirst().first
        let destination = output.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("saved-whole-forms-\(UUID().uuidString).json")
        defer {
            if output == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let entry = try makeEntry()
        try LanguageConfiguration(entries: [entry]).save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == [entry])
        guard let saved = reopened.entries.first, let description = saved.description,
              let reading = description.readings.first, let clauses = description.clauses,
              let clauseReading = description.clauseReadings.first, let writing = description.writing,
              let wholeForms = description.wholeFormsByReadingID[reading.id] else {
            preconditionFailure("Expected the saved reading, clause, writing, and coverage")
        }

        precondition(clauseReading.grammarReading == reading && writing.readings == [reading])
        let links = writing.links(toReadingID: reading.id)
        precondition(links.count == 1 && links.first?.spellingID == "she-went")
        let expectedCoverage: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: "predicate", spokenPositions: [.init(readingID: reading.id, wordIndex: 1)])
        ]
        precondition(wholeForms == expectedCoverage)
        try clauses.validateCoverage(of: clauseReading, in: saved.language, wholeForms: wholeForms)
        try WritingDescription.validateReadingLinks(
            links, to: reading, in: saved.language, words: clauses.words, systems: writing.systems, wholeForms: wholeForms
        )
        print("Reopened She went with one registered reading shared by the clause and spelling link.")
        print("The detailed span covers she. The saved whole form covers went at spoken position 1.")

        do {
            _ = try clauses.words.projectDetailed(reading, in: saved.language, wholeForms: wholeForms)
            preconditionFailure("Expected went to require segmentation for a detailed overlay")
        } catch let error as AnalyzedPhonologicalPhrase.ValidationError {
            precondition(error.path == ["forms", "1"])
            print("Detailed projection still needs segmentation at \(error.path.joined(separator: "/")).")
        }
    }
}

private typealias Reading = PreparedGrammaticalReading

private func consonant(
    _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
    phonation: Phoneme.Phonation, nasality: Phoneme.Nasality = .oral,
    additionalPlaces: Set<Consonant.PlaceOfArticulation> = []
) -> Phoneme {
    .init(id: id, kind: .consonant(.init(
        manner: manner, primaryPlace: place, additionalPrimaryPlaces: additionalPlaces,
        airstream: .pulmonicEgressive, aspiration: .unspecified
    )), phonation: phonation, nasality: nasality, quantity: .unmarked)
}

private func makeClauseReading(in language: Language) throws -> ClauseReading {
    let phrase = try PhonologicalPhrase(id: "she-went", forms: ["she", "went"], boundaries: [.word])
    let subject = Reading.Word.withLexicalReference(id: "subject", reference: .init(entryID: "she", formID: "she"))
    let predicate = Reading.Word.withLexicalReference(
        id: "predicate", reference: .selectingCell(entryID: "go", cellID: "past", formID: "went")
    )
    let reading = Reading(id: "she-went", languageID: language.id, phrase: phrase, words: [subject, predicate], morphemes: [
        .init(id: "subject-use", morphemeID: "she-stem", grammaticalWordID: subject.id, spans: [.init(wordIndex: 0, segments: 0..<2)])
    ])
    return ClauseReading(grammarReading: reading, clauses: [
        .init(id: "main", predicateWordID: predicate.id, phraseID: "clause", arguments: [
            .init(id: "subject-argument", relationID: "subject", realization: .overt(.phrase("subject-phrase")))
        ])
    ], phrases: [
        .init(id: "clause", members: [.phrase("subject-phrase"), .word(predicate.id)]),
        .init(id: "subject-phrase", members: [.word(subject.id)], headWordID: subject.id)
    ], wordOrder: [subject.id, predicate.id])
}

private func makeEntry() throws -> LanguageConfiguration.Entry {
    let language = try makeLanguage()
    let words = try makeWords(languageID: language.id)
    let clauses = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [])
    let clauseReading = try makeClauseReading(in: language)
    let reading = clauseReading.grammarReading
    let coverage: [String: [WordStructure.WholeFormCoverage]] = [
        reading.id: [.init(grammaticalWordID: "predicate", spokenPositions: [.init(readingID: reading.id, wordIndex: 1)])]
    ]
    let system = WritingSystem(id: "latin", spellings: [.init(id: "she-went", text: "She went")])
    let link = WritingDescription.Link(
        id: "spelling-with-reading", systemID: system.id, spellingID: "she-went",
        spokenFormIDs: reading.phrase.forms, grammaticalReadingID: reading.id
    )
    let writing = try WritingDescription.withWholeFormCoverage(
        language: language, words: words, systems: [system], readings: [reading], links: [link], wholeFormsByReadingID: coverage
    )
    let description = try LanguageDescription.withWholeFormCoverage(
        language: language, words: words, clauses: clauses, readings: [reading],
        clauseReadings: [clauseReading], writing: writing, wholeFormsByReadingID: coverage
    )
    return try LanguageConfiguration.Entry(language: language, description: description)
}

private func makeLanguage() throws -> Language {
    let inventory = [
        consonant("n", manner: .stop, place: .alveolar, phonation: .modal, nasality: .nasal),
        consonant("ʃ", manner: .fricative, place: .postalveolar, phonation: .voiceless),
        consonant("t", manner: .stop, place: .alveolar, phonation: .voiceless),
        consonant("w", manner: .approximant, place: .velar, phonation: .modal, additionalPlaces: [.bilabial]),
        vowel("ɛ", height: .openMid),
        vowel("i", height: .close)
    ]
    let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    let forms: [PhonologicalForm] = try [
        .init(id: "she", syllables: [.init(nucleus: ["i"], onset: ["ʃ"], stress: .unannotated)]),
        .init(id: "went", syllables: [.init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)])
    ]
    return try Language(id: "en-saved-whole-forms", name: "English example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeWords(languageID: Language.ID) throws -> WordStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["tense": ["past"]], morphemes: [.init(id: "she-stem")])
    let she = WordEntry(id: "she", senses: [], forms: [
        .init(id: "she", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"])
    ])
    let go = WordEntry.withParadigm(id: "go", senses: [], forms: [
        .init(id: "went", phonologicalFormIDs: ["went"])
    ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["went"])])
    return try WordStructure(grammar: grammar, entries: [she, go])
}

private func vowel(_ id: String, height: Vowel.Height) -> Phoneme {
    let quality = Vowel.Quality(height: height, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    return .init(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .unmarked)
}
