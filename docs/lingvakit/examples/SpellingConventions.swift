import LingvaKit

@main
struct SpellingConventionsExample {
    static func main() throws {
        let language = try makeLanguage()
        let writing = try makeWriting(in: language)
        // The z alternative and x exception are invented local authoring choices.
        let rule = WritingDescription.SpellingConvention(
            id: "plural-ending", languageID: language.id, systemID: "latin", entryIDs: ["CAT", "BUS"],
            conditions: ["number": "plural"], alternatives: [
                .init(unitTexts: ["s"], target: .segments(["s"])),
                .init(unitTexts: ["e", "s"], target: .segments(["ɪ", "z"])),
                .init(unitTexts: ["z"], target: .segments(["s"]))
            ], exceptions: [
                .init(id: "cat-x", entryID: "CAT", linkID: "catx", alternatives: [
                    .init(unitTexts: ["x"], target: .segments(["s"]))
                ])
            ]
        )

        let results = try [
            (link: "cats", entry: "CAT", positions: [3], span: 3..<4),
            (link: "buses", entry: "BUS", positions: [3, 4], span: 3..<5),
            (link: "buss", entry: "BUS", positions: [3], span: 3..<5),
            (link: "catz", entry: "CAT", positions: [3], span: 3..<4),
            (link: "catx", entry: "CAT", positions: [3], span: 3..<4)
        ].map { sample in
            let alignment = WritingDescription.SpellingAlignment(languageID: language.id, linkID: sample.link, groups: [
                .init(unitPositions: sample.positions, target: .segments([
                    .init(linkID: sample.link, formIndex: 0, segments: sample.span)
                ]))
            ])
            let context = WritingDescription.SpellingConvention.Context(entryID: sample.entry, features: ["number": .specified("plural")])
            return try writing.checkSpellingConvention(rule, on: sample.link, unitPositions: sample.positions,
                                                       context: context, alignment: alignment, in: language)
        }

        precondition(results.map(\.outcome) == [.fits, .fits, .conflicts, .fits, .fits])
        precondition(results[3].reason == .matchesAlternative(2))
        precondition(results[4].exceptionID == "cat-x")

        let missing = try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3],
                                                         context: .init(entryID: "CAT"), in: language)
        precondition(missing.reason == .unresolvedConditions(["number"]))
        let noAlignment = try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3],
                                                             context: .init(entryID: "CAT", features: ["number": .specified("plural")]),
                                                             in: language)
        precondition(noAlignment.reason == .missingAlignment([3]))

        print("Cats and buses fit the supplied plural ending convention. Buss conflicts as a candidate for BUS.")
        print("The invented local catz spelling fits an alternative. Catx fits the exception for CAT on that link.")
        print("An unrecorded number or an omitted alignment leaves the check unresolved.")
    }

    private static func consonant(
        _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
        phonation: Phoneme.Phonation = .voiceless
    ) -> Phoneme {
        .init(id: id, kind: .consonant(.init(
            manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified
        )), phonation: phonation, nasality: .oral, quantity: .unmarked)
    }

    private static func makeLanguage() throws -> Language {
        let inventory = [
            consonant("k", manner: .stop, place: .velar),
            consonant("t", manner: .stop, place: .alveolar),
            consonant("s", manner: .fricative, place: .alveolar),
            consonant("b", manner: .stop, place: .bilabial, phonation: .modal),
            consonant("z", manner: .fricative, place: .alveolar, phonation: .modal),
            vowel("æ", height: .nearOpen, backness: .front),
            vowel("ʌ", height: .openMid, backness: .central),
            vowel("ɪ", height: .nearClose, backness: .nearFront)
        ]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        let cats = try PhonologicalForm(id: "cats", syllables: [.init(coda: ["t", "s"], nucleus: ["æ"], onset: ["k"], stress: .primary)])
        let buses = try PhonologicalForm(id: "buses", syllables: [
            .init(coda: ["s"], nucleus: ["ʌ"], onset: ["b"], stress: .primary),
            .init(coda: ["z"], nucleus: ["ɪ"], stress: .unannotated)
        ])
        return try Language(id: "en-conventions", name: "English spelling controls",
                            phonologicalForms: [cats.id: cats, buses.id: buses], phonology: phonology)
    }

    private static func makeWriting(in language: Language) throws -> WritingDescription {
        let units = ["c", "a", "t", "s", "b", "u", "e", "z", "x"].map { WritingSystem.Unit(id: $0, text: $0) }
        let spellings = ["cats", "buses", "buss", "catz", "catx"].map { text in
            WritingSystem.Spelling(id: text, text: text, unitIDs: text.map(String.init))
        }
        let system = WritingSystem(id: "latin", units: units, spellings: spellings)
        let links = [("cats", "cats"), ("buses", "buses"), ("buss", "buses"), ("catz", "cats"), ("catx", "cats")].map { spelling, form in
            WritingDescription.Link(id: spelling, systemID: system.id, spellingID: spelling, spokenFormIDs: [form])
        }
        return try WritingDescription(language: language, systems: [system], links: links)
    }

    private static func vowel(_ id: String, height: Vowel.Height, backness: Vowel.Backness) -> Phoneme {
        .init(id: id, kind: .vowel(.init(initialQuality: .init(height: height, backness: backness, rounding: .unrounded,
                                                            tongueRoot: .unmarked))),
              phonation: .modal, nasality: .oral, quantity: .unmarked)
    }
}
