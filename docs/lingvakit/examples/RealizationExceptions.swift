import LingvaKit

@main
struct RealizationExceptionsExample {
    static func main() throws {
        let language = try makeLanguage()
        let rule = WordStructure.RealizationRule(
            id: "plural-after-sibilant", category: "number", value: "plural",
            expected: .overt(phonemeIDs: ["ɪ", "z"], morphemeID: "plural-suffix")
        )
        let words = try makeWords(languageID: language.id, rule: rule)
        let miceReading = try makeReading(formID: "mice", languageID: language.id)
        let testReading = try makeReading(formID: "mouses-test", languageID: language.id, ending: 3..<5)
        let mice = try words.checkRealizationWithExceptions(ruleID: rule.id, on: "noun", in: miceReading, using: language)
        let test = try words.checkRealizationWithExceptions(ruleID: rule.id, on: "noun", in: testReading, using: language)

        let regularMice = try words.checkRealization(ruleID: rule.id, on: "noun", in: miceReading, using: language)
        let regularTest = try words.checkRealization(ruleID: rule.id, on: "noun", in: testReading, using: language)
        precondition(mice.regular == regularMice && test.regular == regularTest)
        precondition(mice.regular.outcome == .insufficientInformation && mice.regular.observed == .unresolved)
        precondition(mice.outcome == .licensedByException && mice.reason == .licensedByException)
        precondition(test.regular.outcome == .fits && test.outcome == .conflicts && test.reason == .replacementBlocks)
        precondition(mice.exceptionIDs == ["mouse-plural-replacement"] && test.exceptionIDs == mice.exceptionIDs)
        precondition(mice.unresolvedExceptionIDs.isEmpty && test.unresolvedExceptionIDs.isEmpty)

        print("Mice is licensed by mouse-plural-replacement. Its regular suffix check stays unresolved.")
        print("The deliberately regularized mouses fits the suffix rule. The same replacement blocks its use.")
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

private func makeLanguage() throws -> Language {
    let a = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let i = Vowel.Quality(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked)
    let u = Vowel.Quality(height: .nearClose, backness: .nearBack, rounding: .rounded, tongueRoot: .unmarked)
    let inventory = [
        consonant("m", manner: .stop, place: .bilabial, phonation: .modal, nasality: .nasal),
        consonant("s", manner: .fricative, place: .alveolar, phonation: .voiceless),
        consonant("z", manner: .fricative, place: .alveolar, phonation: .modal),
        vowel("aɪ", initial: a, offglide: [i]),
        vowel("aʊ", initial: a, offglide: [u]),
        vowel("ɪ", initial: i)
    ]
    let mice = try PhonologicalForm(id: "mice", syllables: [
        .init(coda: ["s"], nucleus: ["aɪ"], onset: ["m"], stress: .primary)
    ])
    let test = try PhonologicalForm(id: "mouses-test", syllables: [
        .init(coda: ["s"], nucleus: ["aʊ"], onset: ["m"], stress: .primary),
        .init(coda: ["z"], nucleus: ["ɪ"], stress: .unstressed)
    ])
    return try Language(
        id: "en-exception-example", name: "English plural exception example",
        phonologicalForms: [mice.id: mice, test.id: test],
        phonology: Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    )
}

private func makeReading(
    formID: String, languageID: Language.ID, ending: Range<Int>? = nil
) throws -> PreparedGrammaticalReading {
    let phrase = try PhonologicalPhrase(id: formID, forms: [formID], boundaries: [])
    let reference = PreparedGrammaticalReading.Word.LexicalReference.selectingCell(
        entryID: "mouse", cellID: "plural", formID: formID
    )
    var tokens: [PreparedGrammaticalReading.MorphemeOccurrence] = [
        .init(id: "stem-token", morphemeID: "mouse-stem", grammaticalWordID: "noun",
              spans: [.init(wordIndex: 0, segments: 0..<3)])
    ]
    var features: [String: PreparedGrammaticalReading.Feature] = [:]
    if let ending {
        tokens.append(.init(id: "ending-token", morphemeID: "plural-suffix", grammaticalWordID: "noun",
                            spans: [.init(wordIndex: 0, segments: ending)]))
        features["number"] = .init(value: .specified("plural"), realization: .morpheme("ending-token"))
    }
    let word = PreparedGrammaticalReading.Word.withLexicalReference(id: "noun", reference: reference, features: features)
    return .init(id: formID, languageID: languageID, phrase: phrase, words: [word], morphemes: tokens)
}

private func makeWords(languageID: Language.ID, rule: WordStructure.RealizationRule) throws -> WordStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["number": ["plural"]], morphemes: [
        .init(id: "mouse-stem"),
        .withLicensedBundles(id: "plural-suffix", licensedBundles: [["number": "plural"]])
    ])
    // Keep mice as a known whole form. The other form is a deliberately regularized test candidate.
    let mice = WordForm(id: "mice", phonologicalFormIDs: ["mice"])
    let test = WordForm(
        id: "mouses-test", features: ["number": .init(value: .specified("plural"), realization: .morpheme("ending"))],
        morphemes: [.init(id: "stem", morphemeID: "mouse-stem"), .init(id: "ending", morphemeID: "plural-suffix")],
        phonologicalFormIDs: ["mouses-test"]
    )
    let mouse = WordEntry.withParadigm(id: "mouse", senses: [], forms: [mice, test], cells: [
        .init(id: "plural", values: ["number": "plural"], formIDs: [mice.id, test.id])
    ])
    let replacement = WordStructure.RealizationException(
        id: "mouse-plural-replacement", entryID: mouse.id, cellID: "plural", formID: mice.id,
        ruleID: rule.id, effect: .replacement
    )
    return try .withRealizationExceptions(grammar: grammar, entries: [mouse], realizationRules: [rule],
                                          realizationExceptions: [replacement])
}

private func vowel(_ id: String, initial: Vowel.Quality, offglide: [Vowel.Quality] = []) -> Phoneme {
    .init(id: id, kind: .vowel(.init(initialQuality: initial, subsequentQualities: offglide)),
          phonation: .modal, nasality: .oral, quantity: .unmarked)
}
