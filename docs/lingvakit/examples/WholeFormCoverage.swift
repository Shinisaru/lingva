import LingvaKit

@main
struct WholeFormCoverageExample {
    static func main() throws {
        let language = try makeLanguage()
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "she-stem")])
        let went = WordForm(id: "went", features: ["tense": .init(value: .specified("past"))], phonologicalFormIDs: ["went"])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "go", senses: [], forms: [.init(id: "go", phonologicalFormIDs: ["go"]), went]),
            .init(id: "she", senses: [], forms: [
                .init(id: "she", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"])
            ])
        ])
        let predicate = Reading.Word.withLexicalReference(id: "predicate", reference: .init(entryID: "go", formID: went.id))
        let single = try makeReading(id: "went-on-its-own", languageID: language.id, forms: ["went"], words: [predicate])
        try words.validateCoverage(of: single, in: language, wholeForms: [claim("predicate", in: single, at: 0)])
        precondition(went.morphemes == nil && went.features["tense"]?.realization == .unasserted)
        print("Went covers position 0. Tense is past and its expression is unasserted.")

        let subject = Reading.Word.withLexicalReference(id: "subject", reference: .init(entryID: "she", formID: "she"))
        let mixed = try makeReading(id: "she-went", languageID: language.id, forms: ["she", "went"], words: [subject, predicate],
                                    morphemes: [
                                        .init(id: "she-use", morphemeID: "she-stem", grammaticalWordID: subject.id,
                                              spans: [.init(wordIndex: 0, segments: 0..<2)])
                                    ])
        let mixedCoverage = [claim("predicate", in: mixed, at: 1)]
        try words.validateCoverage(of: mixed, in: language, wholeForms: mixedCoverage)
        print("She went passes with a detailed subject and a whole-form predicate.")
        do {
            _ = try words.projectDetailed(mixed, in: language, wholeForms: mixedCoverage)
            preconditionFailure("Went has no supplied segment owners by morpheme")
        } catch let error as AnalyzedPhonologicalPhrase.ValidationError {
            precondition(error.path == ["forms", "1"])
            print("Detailed projection needs segmentation at \(error.path.joined(separator: "/")).")
        }

        let repetitions = ["first", "second"].map { id in
            Reading.Word.withLexicalReference(id: id, reference: .init(entryID: "go", formID: "go"))
        }
        let repeated = try makeReading(id: "go-go", languageID: language.id, forms: ["go", "go"], words: repetitions)
        try words.validateCoverage(of: repeated, in: language, wholeForms: [
            claim("first", in: repeated, at: 0), claim("second", in: repeated, at: 1)
        ])
        print("Go, go uses the same form at two distinct positions.")
    }
}

private typealias Reading = PreparedGrammaticalReading

private func claim(_ wordID: String, in reading: Reading, at position: Int) -> WordStructure.WholeFormCoverage {
    .init(grammaticalWordID: wordID, spokenPositions: [.init(readingID: reading.id, wordIndex: position)])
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
        consonant("ɡ", manner: .stop, place: .velar, phonation: .modal),
        consonant("n", manner: .stop, place: .alveolar, phonation: .modal, nasality: .nasal),
        consonant("ʃ", manner: .fricative, place: .postalveolar, phonation: .voiceless),
        consonant("t", manner: .stop, place: .alveolar, phonation: .voiceless),
        consonant("w", manner: .approximant, place: .velar, phonation: .modal),
        vowel("ɛ", height: .openMid, backness: .front),
        vowel("i", height: .close, backness: .front),
        vowel("oʊ", height: .closeMid, backness: .back, rounding: .rounded, glide: .init(
            height: .nearClose, backness: .nearBack, rounding: .rounded, tongueRoot: .unmarked
        ))
    ]
    let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    let forms: [PhonologicalForm] = try [
        .init(id: "go", syllables: [.init(nucleus: ["oʊ"], onset: ["ɡ"], stress: .primary)]),
        .init(id: "she", syllables: [.init(nucleus: ["i"], onset: ["ʃ"], stress: .unannotated)]),
        .init(id: "went", syllables: [.init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)])
    ]
    return try Language(id: "en-whole-form-example", name: "English example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func makeReading(
    id: String, languageID: String, forms: [String], words: [Reading.Word], morphemes: [Reading.MorphemeOccurrence] = []
) throws -> Reading {
    let phrase = try PhonologicalPhrase(id: id, forms: forms, boundaries: Array(repeating: .word, count: forms.count - 1))
    return .init(id: id, languageID: languageID, phrase: phrase, words: words, morphemes: morphemes)
}

private func vowel(
    _ id: String, height: Vowel.Height, backness: Vowel.Backness, rounding: Vowel.LipRounding = .unrounded,
    glide: Vowel.Quality? = nil
) -> Phoneme {
    let initial = Vowel.Quality(height: height, backness: backness, rounding: rounding, tongueRoot: .unmarked)
    let quality = Vowel(initialQuality: initial, subsequentQualities: glide.map { [$0] } ?? [])
    return Phoneme(id: id, kind: .vowel(quality), phonation: .modal, nasality: .oral, quantity: .unmarked)
}
