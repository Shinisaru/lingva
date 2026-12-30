import LingvaKit

@main
struct WholeFormReadingsExample {
    static func main() throws {
        let language = try makeLanguage()
        let words = try makeWords(languageID: language.id)
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [])
        let system = WritingSystem(id: "latin", spellings: [.init(id: "she-went", text: "She went")])

        let mixed = try makeReading(languageID: language.id, wholeSubject: false)
        let wholePredicate = [claim("predicate", in: mixed, at: 1)]
        try clauses.validateCoverage(of: mixed, in: language, wholeForms: wholePredicate)
        let link = WritingDescription.Link(
            id: "spelling-with-reading", systemID: system.id, spellingID: "she-went",
            spokenFormIDs: ["she", "went"], grammaticalReadingID: mixed.grammarReading.id
        )
        try WritingDescription.validateReadingLinks([link], to: mixed.grammarReading, in: language, words: words,
                                                    systems: [system], wholeForms: wholePredicate)
        print("She went passes clause and spelling validation with went at spoken position 1.")

        let wholeSubjectReading = try makeReading(languageID: language.id, wholeSubject: true)
        let wholeSubject = [claim("subject", in: wholeSubjectReading, at: 0)]
        try clauses.validateCoverage(of: wholeSubjectReading, in: language, wholeForms: wholeSubject)
        print("Whole-form she makes its subject phrase overt at spoken position 0.")

        do {
            _ = try words.projectDetailed(mixed.grammarReading, in: language, wholeForms: wholePredicate)
            preconditionFailure("Expected went to require segmentation for a detailed overlay")
        } catch let error as AnalyzedPhonologicalPhrase.ValidationError {
            precondition(error.path == ["forms", "1"])
            print("Detailed projection still needs segmentation at \(error.path.joined(separator: "/")).")
        }
    }
}

private typealias Reading = PreparedGrammaticalReading

private func claim(_ wordID: String, in reading: ClauseReading, at position: Int) -> WordStructure.WholeFormCoverage {
    .init(grammaticalWordID: wordID, spokenPositions: [.init(readingID: reading.grammarReading.id, wordIndex: position)])
}

private func consonant(
    _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
    phonation: Phoneme.Phonation, nasality: Phoneme.Nasality = .oral
) -> Phoneme {
    let quality = Consonant(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified)
    return Phoneme(id: id, kind: .consonant(quality), phonation: phonation, nasality: nasality, quantity: .unmarked)
}

private func makeLanguage() throws -> Language {
    let inventory = [
        consonant("n", manner: .stop, place: .alveolar, phonation: .modal, nasality: .nasal),
        consonant("ʃ", manner: .fricative, place: .postalveolar, phonation: .voiceless),
        consonant("t", manner: .stop, place: .alveolar, phonation: .voiceless),
        consonant("w", manner: .approximant, place: .velar, phonation: .modal),
        vowel("ɛ", height: .openMid),
        vowel("i", height: .close)
    ]
    let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    let forms: [PhonologicalForm] = try [
        .init(id: "she", syllables: [.init(nucleus: ["i"], onset: ["ʃ"], stress: .unannotated)]),
        .init(id: "went", syllables: [.init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)])
    ]
    return try Language(id: "en-whole-form-clauses", name: "English example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeReading(languageID: String, wholeSubject: Bool) throws -> ClauseReading {
    let id = wholeSubject ? "whole-subject" : "whole-predicate"
    let phrase = try PhonologicalPhrase(id: id, forms: ["she", "went"], boundaries: [.word])
    let subject = Reading.Word.withLexicalReference(
        id: "subject", reference: .init(entryID: "she", formID: wholeSubject ? "she-whole" : "she-detailed")
    )
    let predicate = Reading.Word.withLexicalReference(
        id: "predicate", reference: .init(entryID: "go", formID: wholeSubject ? "went-detailed" : "went-whole")
    )
    // For the detailed control, the whole spoken realization of GO belongs to one stem occurrence.
    let detailed: Reading.MorphemeOccurrence = wholeSubject
        ? .init(id: "overt-predicate", morphemeID: "went-stem", grammaticalWordID: predicate.id,
                spans: [.init(wordIndex: 1, segments: 0..<4)])
        : .init(id: "overt-subject", morphemeID: "she-stem", grammaticalWordID: subject.id,
                spans: [.init(wordIndex: 0, segments: 0..<2)])
    let reading = Reading(id: id, languageID: languageID, phrase: phrase, words: [subject, predicate], morphemes: [detailed])
    return ClauseReading(grammarReading: reading, clauses: [
        .init(id: "main", predicateWordID: predicate.id, phraseID: "clause", arguments: [
            .init(id: "subject-argument", relationID: "subject", realization: .overt(.phrase("subject-phrase")))
        ])
    ], phrases: [
        .init(id: "clause", members: [.phrase("subject-phrase"), .word(predicate.id)]),
        .init(id: "subject-phrase", members: [.word(subject.id)], headWordID: subject.id)
    ], wordOrder: [subject.id, predicate.id])
}

private func makeWords(languageID: String) throws -> WordStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["tense": ["past"]],
                              morphemes: [.init(id: "she-stem"), .init(id: "went-stem")])
    let past = Reading.Feature(value: .specified("past"))
    return try WordStructure(grammar: grammar, entries: [
        .init(id: "she", senses: [], forms: [
            .init(id: "she-whole", phonologicalFormIDs: ["she"]),
            .init(id: "she-detailed", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"])
        ]),
        .init(id: "go", senses: [], forms: [
            .init(id: "went-whole", features: ["tense": past], phonologicalFormIDs: ["went"]),
            .init(id: "went-detailed", features: ["tense": past], morphemes: [.init(id: "stem", morphemeID: "went-stem")],
                  phonologicalFormIDs: ["went"])
        ])
    ])
}

private func vowel(_ id: String, height: Vowel.Height) -> Phoneme {
    let quality = Vowel.Quality(height: height, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    return Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .unmarked)
}
