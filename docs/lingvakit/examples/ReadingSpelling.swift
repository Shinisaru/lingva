import LingvaKit

@main
struct ReadingSpellingExample {
    static func main() throws {
        let language = try makeLanguage()
        let uses = ["base", "past", "participle"]
        let entry = WordEntry.withParadigm(id: "read", senses: [], forms: [
            .init(id: "base", phonologicalFormIDs: ["riːd"]),
            .init(id: "shared", phonologicalFormIDs: ["rɛd"])
        ], cells: uses.map { use in
            .init(id: use, values: ["verb-form": use], formIDs: [use == "base" ? "base" : "shared"])
        })
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": Set(uses)], morphemes: [.init(id: "read")])
        let words = try WordStructure(grammar: grammar, entries: [entry])
        let system = WritingSystem(id: "latin", units: ["r", "ea", "d"].map { .init(id: $0, text: $0) }, spellings: [
            .init(id: "read", text: "read", unitIDs: ["r", "ea", "d"])
        ])

        let readings = try uses.map { use in
            let form = use == "base" ? "riːd" : "rɛd"
            let phrase = try PhonologicalPhrase(id: "speech-\(use)", forms: [form], boundaries: [])
            let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence] = use == "past" ? [] : [
                .init(id: "stem", morphemeID: "read", grammaticalWordID: "verb", spans: [.init(wordIndex: 0, segments: 0..<3)])
            ]
            return PreparedGrammaticalReading(id: use, languageID: language.id, phrase: phrase, words: [
                .withLexicalReference(id: "verb", reference: .selectingCell(entryID: entry.id, cellID: use,
                                                                          formID: use == "base" ? "base" : "shared"))
            ], morphemes: morphemes)
        }
        let links = readings.map { reading in
            WritingDescription.Link(id: reading.id, systemID: system.id, spellingID: "read",
                                    spokenFormIDs: reading.id == "base" ? reading.phrase.forms : nil, grammaticalReadingID: reading.id)
        }

        let results = try readings.map { reading in
            let whole: [WordStructure.WholeFormCoverage] = reading.id == "past" ? [
                .init(grammaticalWordID: "verb", spokenPositions: [.init(readingID: reading.id, wordIndex: 0)])
            ] : []
            let target = WritingDescription.ReadingSpellingTarget(linkID: reading.id, reading: reading, grammaticalWordID: "verb",
                                                                 wholeForms: whole)
            let vowel = reading.id == "base" ? "iː" : "ɛ"
            let convention = WritingDescription.SpellingConvention(
                id: "ea-\(reading.id)", languageID: language.id, systemID: system.id, entryIDs: [entry.id],
                conditions: ["verb-form": reading.id], alternatives: [.init(unitTexts: ["ea"], target: .segments([vowel]))]
            )
            let alignment = WritingDescription.SpellingAlignment(languageID: language.id, linkID: target.linkID, groups: [
                .init(unitPositions: [1], target: .segments([.init(linkID: target.linkID, formIndex: 0, segments: 1..<2)]))
            ])
            let result = try WritingDescription.checkReadingSpellingConvention(convention, for: target, unitPositions: [1], alignment: alignment,
                                                                       in: language, words: words, systems: [system], links: links)
            precondition(result.check.outcome == .fits)
            precondition(result.check.context.features["verb-form"] == .specified(reading.id))
            print("\(result.readingID) read: ea aligns to /\(vowel)/.")
            return result
        }
        precondition(results[1].spokenFormIDs == results[2].spokenFormIDs)
        precondition(results[1].check.link.spokenFormIDs == nil && results[2].check.link.spokenFormIDs == nil)
        print("Past and participle have the same supplied pronunciation and distinct grammatical uses.")
    }

    private static func makeLanguage() throws -> Language {
        let r = Phoneme(id: "r", kind: .consonant(.init(
            manner: .approximant, primaryPlace: .postalveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated
        )), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let d = Phoneme(id: "d", kind: .consonant(.init(
            manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated
        )), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let i = vowel("iː", height: .close, quantity: .long)
        let e = vowel("ɛ", height: .openMid)
        let phonology = try Phonology(phonemes: [r.id: r, d.id: d, i.id: i, e.id: e])
        let forms = try [i.id, e.id].map { id in
            let form = try PhonologicalForm(id: "r\(id)d", syllables: [.init(coda: ["d"], nucleus: [id], onset: ["r"], stress: .primary)])
            return (form.id, form)
        }
        return try Language(id: "en-reading-spelling", name: "English read examples",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: forms), phonology: phonology)
    }

    private static func vowel(_ id: String, height: Vowel.Height, quantity: Phoneme.SegmentalQuantity = .unmarked) -> Phoneme {
        .init(id: id, kind: .vowel(.init(initialQuality: .init(height: height, backness: .front, rounding: .unrounded,
                                                            tongueRoot: .unmarked))),
              phonation: .modal, nasality: .oral, quantity: quantity)
    }
}
