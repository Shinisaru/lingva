import Foundation
import LingvaKit

@main
struct SavedMorphologyExample {
    static func main() throws {
        let output = CommandLine.arguments.dropFirst().first
        let destination = output.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("saved-morphology-\(UUID().uuidString).json")
        defer {
            if output == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let entry = try makeEntry()
        try LanguageConfiguration(entries: [entry]).save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == [entry])
        guard let saved = reopened.entries.first, let description = saved.description, let words = description.words,
              let miceReading = description.readings.first(where: { $0.id == "mice" }),
              let competitorReading = description.readings.first(where: { $0.id == "mouses-test" }),
              let wroteReading = description.readings.first(where: { $0.id == "wrote" }) else {
            preconditionFailure("Expected the saved morphology and readings")
        }

        let regular = try words.checkRealization(ruleID: "regular-plural", on: "word", in: competitorReading, using: saved.language)
        let mice = try words.checkRealizationWithExceptions(
            ruleID: "regular-plural", on: "word", in: miceReading, using: saved.language
        )
        let competitor = try words.checkRealizationWithExceptions(
            ruleID: "regular-plural", on: "word", in: competitorReading, using: saved.language
        )
        let writerBase = try words.directBase(of: "writer")
        let past = try words.inspectParadigm(on: "word", in: wroteReading)
        precondition(miceReading.words.first?.lexicalReference?.cellID == "plural")
        precondition(mice.outcome == .licensedByException && mice.exceptionIDs == ["mouse-plural"])
        precondition(regular.outcome == .fits && competitor.regular == regular && competitor.reason == .replacementBlocks)
        precondition(past.entry?.id == "write" && past.selectedCell?.id == "past" && past.formID == "wrote")
        precondition(writerBase?.id == "write")

        print("Mice reopens in the plural cell with the replacement that licenses it.")
        print("The regularized test candidate fits the regular rule, and the replacement blocks it.")
        print("Wrote reopens as a past form of WRITE. WRITER has WRITE as its direct base.")
    }
}

private func consonant(
    _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
    phonation: Phoneme.Phonation, nasality: Phoneme.Nasality = .oral
) -> Phoneme {
    .init(id: id, kind: .consonant(.init(
        manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated
    )), phonation: phonation, nasality: nasality, quantity: .unmarked)
}

private func makeEntry() throws -> LanguageConfiguration.Entry {
    let language = try makeLanguage()
    let words = try makeWords(languageID: language.id)
    let readings = try [
        makeReading(form: "mice", entry: "mouse", cell: "plural", languageID: language.id),
        makeReading(form: "mouses-test", entry: "mouse", cell: "plural", languageID: language.id, suffix: 3..<5),
        makeReading(form: "wrote", entry: "write", cell: "past", languageID: language.id)
    ]
    let description = try LanguageDescription(language: language, words: words, readings: readings)
    return try LanguageConfiguration.Entry(language: language, description: description)
}

private func makeLanguage() throws -> Language {
    let open = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let nearFront = Vowel.Quality(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked)
    let nearBack = Vowel.Quality(height: .nearClose, backness: .nearBack, rounding: .rounded, tongueRoot: .unmarked)
    let closeMidBack = Vowel.Quality(height: .closeMid, backness: .back, rounding: .rounded, tongueRoot: .unmarked)
    let inventory = [
        consonant("m", manner: .stop, place: .bilabial, phonation: .modal, nasality: .nasal),
        consonant("ɹ", manner: .approximant, place: .alveolar, phonation: .modal),
        consonant("s", manner: .fricative, place: .alveolar, phonation: .voiceless),
        consonant("t", manner: .stop, place: .alveolar, phonation: .voiceless),
        consonant("z", manner: .fricative, place: .alveolar, phonation: .modal),
        vowel("aɪ", initial: open, offglide: [nearFront]),
        vowel("aʊ", initial: open, offglide: [nearBack]),
        vowel("oʊ", initial: closeMidBack, offglide: [nearBack]),
        vowel("ɪ", initial: nearFront)
    ]
    let forms = try [
        PhonologicalForm(id: "mice", syllables: [.init(coda: ["s"], nucleus: ["aɪ"], onset: ["m"], stress: .primary)]),
        PhonologicalForm(id: "mouses-test", syllables: [
            .init(coda: ["s"], nucleus: ["aʊ"], onset: ["m"], stress: .primary),
            .init(coda: ["z"], nucleus: ["ɪ"], stress: .unstressed)
        ]),
        PhonologicalForm(id: "wrote", syllables: [.init(coda: ["t"], nucleus: ["oʊ"], onset: ["ɹ"], stress: .primary)])
    ]
    return try Language(
        id: "en-morphology-example", name: "English morphology example",
        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
        phonology: Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    )
}

private func makeReading(
    form: String, entry: String, cell: String, languageID: Language.ID, suffix: Range<Int>? = nil
) throws -> PreparedGrammaticalReading {
    let phrase = try PhonologicalPhrase(id: form, forms: [form], boundaries: [])
    let reference = PreparedGrammaticalReading.Word.LexicalReference.selectingCell(entryID: entry, cellID: cell, formID: form)
    var occurrences: [PreparedGrammaticalReading.MorphemeOccurrence] = [
        .init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "word",
              spans: [.init(wordIndex: 0, segments: 0..<3)])
    ]
    var features: [String: PreparedGrammaticalReading.Feature] = [:]
    if let suffix {
        occurrences.append(.init(id: "suffix-use", morphemeID: "plural-suffix", grammaticalWordID: "word",
                                 spans: [.init(wordIndex: 0, segments: suffix)]))
        features["number"] = .init(value: .specified("plural"), realization: .morpheme("suffix-use"))
    }
    let word = PreparedGrammaticalReading.Word.withLexicalReference(id: "word", reference: reference, features: features)
    return .init(id: form, languageID: languageID, phrase: phrase, words: [word], morphemes: occurrences)
}

private func makeWords(languageID: Language.ID) throws -> WordStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["number": ["plural"], "tense": ["past"]], morphemes: [
        .init(id: "stem"), .withLicensedBundles(id: "plural-suffix", licensedBundles: [["number": "plural"]])
    ])
    let mouse = WordEntry.withParadigm(id: "mouse", senses: [], forms: [
        .init(id: "mice", phonologicalFormIDs: ["mice"]),
        .init(id: "mouses-test", features: ["number": .init(value: .specified("plural"), realization: .morpheme("ending"))],
              morphemes: [.init(id: "root", morphemeID: "stem"), .init(id: "ending", morphemeID: "plural-suffix")],
              phonologicalFormIDs: ["mouses-test"])
    ], cells: [.init(id: "plural", values: ["number": "plural"], formIDs: ["mice", "mouses-test"])])
    let write = WordEntry.withParadigm(id: "write", senses: [.init(id: "action", gloss: "write")], forms: [
        .init(id: "write"), .init(id: "wrote", phonologicalFormIDs: ["wrote"])
    ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["wrote"])])
    let writer = WordEntry(id: "writer", senses: [.init(id: "person", gloss: "one who writes")], forms: [.init(id: "writer")])
    let words = try WordStructure.withRealizationExceptions(
        grammar: grammar, entries: [mouse, write, writer],
        realizationRules: [
            .init(id: "regular-plural", category: "number", value: "plural", entryIDs: [mouse.id],
                  expected: .overt(phonemeIDs: ["ɪ", "z"], morphemeID: "plural-suffix"))
        ],
        realizationExceptions: [
            .init(id: "mouse-plural", entryID: mouse.id, cellID: "plural", formID: "mice", ruleID: "regular-plural", effect: .replacement)
        ]
    )
    return try words.replacingDerivations([.init(baseEntryID: write.id, derivedEntryID: writer.id)])
}

private func vowel(_ id: String, initial: Vowel.Quality, offglide: [Vowel.Quality] = []) -> Phoneme {
    .init(id: id, kind: .vowel(.init(initialQuality: initial, subsequentQualities: offglide)),
          phonation: .modal, nasality: .oral, quantity: .unmarked)
}
