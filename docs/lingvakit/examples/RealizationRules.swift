import LingvaKit

@main
struct RealizationRulesExample {
    static func main() throws {
        let language = try makeLanguage()
        let words = try makeWords(languageID: language.id)
        let samples = [
            (entryID: "cat", spokenFormID: "cats", plural: true),
            (entryID: "hat", spokenFormID: "hats", plural: true),
            (entryID: "cat", spokenFormID: "cat-with-z", plural: true),
            (entryID: "cat", spokenFormID: "cat", plural: false)
        ]
        let results = try samples.map { sample in
            let reading = try makeReading(
                languageID: language.id, entryID: sample.entryID, spokenFormID: sample.spokenFormID, plural: sample.plural
            )
            let result = try words.checkRealization(ruleID: "plural-s", on: "noun", in: reading, using: language)
            if sample.plural {
                let number = try words.checkFeatures(.init(id: "plural-value", require: "number", allowedValues: ["plural"]),
                                                     on: "noun", in: reading)
                precondition(number.outcome == .fits)
            }
            return result
        }

        precondition(results.map(\.outcome) == [.fits, .fits, .conflicts, .notApplicable])
        let catsOrder = try words.check(entryID: "cat", formID: "plural", patternID: "plural-order")
        let hatsOrder = try words.check(entryID: "hat", formID: "plural", patternID: "plural-order-hat")
        precondition(catsOrder.outcome == .fits && hatsOrder.outcome == .insufficientInformation)

        let altered = results[2]
        switch altered.observed {
        case let .overt(marker)?:
            precondition(altered.target.form?.feature?.realization == .morpheme("ending"))
            precondition(altered.target.occurrence.feature?.realization == .morpheme(marker.occurrenceID))
            precondition(marker.morphemeID == "plural-suffix" && marker.phonemeIDs == ["z"])
            precondition(marker.spans == [.init(wordIndex: 0, segments: 3..<4)])
        default:
            preconditionFailure("Expected evidence from the linked ending")
        }

        print("Cats and hats fit the same marker rule. The order of the stored hats form is unrecorded.")
        print("The altered cats reading still supplies plural after the stem. Its linked marker /z/ conflicts with expected /s/.")
        print("Singular cat is outside the plural rule's scope.")
    }
}

private func makeLanguage() throws -> Language {
    let vowel = Phoneme(id: "æ", kind: .vowel(.init(initialQuality: .init(
        height: .nearOpen, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
    ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
    let inventory = [
        vowel,
        consonant("k", manner: .stop, place: .velar),
        consonant("h", manner: .fricative, place: .glottal),
        consonant("t", manner: .stop, place: .alveolar),
        consonant("s", manner: .fricative, place: .alveolar),
        consonant("z", manner: .fricative, place: .alveolar, phonation: .modal)
    ]
    let forms = try [
        makeSpokenForm(id: "cat", onset: "k", coda: ["t"]),
        makeSpokenForm(id: "cats", onset: "k", coda: ["t", "s"]),
        makeSpokenForm(id: "hats", onset: "h", coda: ["t", "s"]),
        makeSpokenForm(id: "cat-with-z", onset: "k", coda: ["t", "z"])
    ]
    let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    return try Language(id: "en-example", name: "English plural example",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
}

private func consonant(
    _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
    phonation: Phoneme.Phonation = .voiceless
) -> Phoneme {
    Phoneme(id: id, kind: .consonant(.init(
        manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated
    )), phonation: phonation, nasality: .oral, quantity: .unmarked)
}

private func makeReading(
    languageID: String, entryID: String, spokenFormID: String, plural: Bool
) throws -> PreparedGrammaticalReading {
    let phrase = try PhonologicalPhrase(id: spokenFormID, forms: [spokenFormID], boundaries: [])
    let formID = plural ? "plural" : "singular"
    let word = PreparedGrammaticalReading.Word.withLexicalReference(
        id: "noun", reference: .init(entryID: entryID, formID: formID),
        features: ["number": .init(value: .specified(formID), realization: plural ? .morpheme("ending-token") : .unasserted)]
    )
    var tokens: [PreparedGrammaticalReading.MorphemeOccurrence] = [
        .init(id: "stem-token", morphemeID: "\(entryID)-stem", grammaticalWordID: word.id,
              spans: [.init(wordIndex: 0, segments: 0..<3)])
    ]
    if plural {
        tokens.append(.init(id: "ending-token", morphemeID: "plural-suffix", grammaticalWordID: word.id,
                            spans: [.init(wordIndex: 0, segments: 3..<4)]))
    }
    return .init(id: spokenFormID, languageID: languageID, phrase: phrase, words: [word], morphemes: tokens)
}

private func makeSpokenForm(id: String, onset: String, coda: [String]) throws -> PhonologicalForm {
    try .init(id: id, syllables: [.init(coda: coda, nucleus: ["æ"], onset: [onset], stress: .primary)])
}

private func makeWords(languageID: String) throws -> WordStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["number": ["singular", "plural"]], morphemes: [
        .init(id: "cat-stem"), .init(id: "hat-stem"),
        .withLicensedBundles(id: "plural-suffix", licensedBundles: [["number": "plural"]])
    ])
    let entries = ["cat", "hat"].map { id in
        let stem = WordForm.Morpheme(id: "stem", morphemeID: "\(id)-stem")
        return WordEntry(id: id, senses: [], forms: [
            .init(id: "singular", features: ["number": .init(value: .specified("singular"))], morphemes: [stem]),
            .init(id: "plural", features: ["number": .init(value: .specified("plural"), realization: .morpheme("ending"))],
                  morphemes: [stem, .init(id: "ending", morphemeID: "plural-suffix")], order: id == "cat" ? ["stem", "ending"] : nil)
        ])
    }
    let order = WordStructure.Pattern(
        id: "plural-order", order: .before("cat-stem", "plural-suffix"), entryIDs: ["cat"], when: ["number": "plural"]
    )
    let hatOrder = WordStructure.Pattern(
        id: "plural-order-hat", order: .before("hat-stem", "plural-suffix"), entryIDs: ["hat"], when: ["number": "plural"]
    )
    return try .withRealizationRules(grammar: grammar, entries: entries, patterns: [order, hatOrder], realizationRules: [
        .init(id: "plural-s", category: "number", value: "plural", entryIDs: ["cat", "hat"],
              expected: .overt(phonemeIDs: ["s"], morphemeID: "plural-suffix"))
    ])
}
