import Foundation
import LingvaKit

@main
struct SavedSpellingExample {
    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first
        let destination = path.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("saved-spelling-\(UUID().uuidString).json")
        defer {
            if path == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let plural = try makePluralEntry()
        let reading = try makeReadingEntry()
        let configuration = try LanguageConfiguration(entries: [plural, reading])
        try configuration.save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == configuration.entries)
        try checkPluralEntry(reopened.entries[0])
        try checkReadingEntry(reopened.entries[1])
    }
}

private extension SavedSpellingExample {
    static func checkPluralEntry(_ entry: LanguageConfiguration.Entry) throws {
        guard let writing = entry.description?.writing else { preconditionFailure("Missing saved writing") }
        precondition(entry.description?.words == nil)
        let results = try [
            (link: "cats", entry: "CAT", positions: [3]),
            (link: "buses", entry: "BUS", positions: [3, 4]),
            (link: "buss", entry: "BUS", positions: [3]),
            (link: "catx", entry: "CAT", positions: [3])
        ].map { sample in
            try writing.checkStoredSpellingConvention(
                "plural-ending", on: sample.link, unitPositions: sample.positions,
                context: .init(entryID: sample.entry, features: ["number": .specified("plural")]), in: entry.language
            )
        }
        precondition(results.map(\.reason) == [
            .matchesAlternative(0), .matchesAlternative(1), .correspondenceMismatch, .matchesAlternative(0)
        ])
        precondition(results.last?.exceptionID == "cat-x")
        let unresolved = try writing.checkStoredSpellingConvention(
            "plural-ending", on: "cats", unitPositions: [3], context: .init(entryID: "CAT"), in: entry.language
        )
        precondition(unresolved.reason == .unresolvedConditions(["number"]))
        print("Saved plural convention: cats and buses fit. Buss conflicts. The local catx exception fits.")
        print("With number omitted from the supplied context, cats has an unresolved condition.")
    }

    static func checkReadingEntry(_ entry: LanguageConfiguration.Entry) throws {
        guard let description = entry.description, let writing = description.writing else {
            preconditionFailure("Missing saved readings or writing")
        }
        let uses = ["base", "past", "participle"]
        let single = try uses.map { use in
            try description.checkStoredReadingSpellingConvention(
                "read-vowel", on: use, grammaticalWordID: "verb", unitPositions: [1], in: entry.language
            )
        }
        precondition(single.map(\.readingID) == uses)
        precondition(single.map { $0.check.context.features["verb-form"] } == uses.map { .specified($0) })
        precondition(single.map(\.check.observed) == [.segments(["iː"]), .segments(["ɛ"]), .segments(["ɛ"])])
        precondition(single.map(\.check.outcome) == [.fits, .fits, .fits])
        precondition(single.map(\.check.exceptionID) == [nil, "past-vowel", nil])
        precondition(single.map(\.check.link.spokenFormIDs) == [["riːd"], nil, nil])
        let repeated = try [(word: "first", position: 1), (word: "second", position: 5)].map { selected in
            try description.checkStoredReadingSpellingConvention(
                "read-vowel", on: "repeated", grammaticalWordID: selected.word,
                unitPositions: [selected.position], in: entry.language
            )
        }
        precondition(repeated.map(\.grammaticalWordID) == ["first", "second"])
        precondition(repeated.allSatisfy { $0.spokenFormIDs == ["rɛd", "rɛd"] && $0.check.outcome == .fits })
        let otherWord = try description.checkStoredReadingSpellingConvention(
            "read-vowel", on: "repeated", grammaticalWordID: "first", unitPositions: [5], in: entry.language
        )
        precondition(otherWord.check.reason == .missingAlignment([5]))
        let baseSpeech = try writing.checkStoredSpellingConvention(
            "read-vowel", on: "base", unitPositions: [1], context: .init(entryID: "read"), in: entry.language
        )
        precondition(baseSpeech.reason == .missingAlignment([1]))
        let knee = try ["knee-silent", "knee-partial"].map { link in
            try description.checkStoredReadingSpellingConvention(
                "knee-k", on: link, grammaticalWordID: "noun", unitPositions: [0], in: entry.language
            )
        }
        precondition(knee.map(\.check.reason) == [.matchesAlternative(0), .missingAlignment([0])])
        precondition(knee.map(\.check.observed) == [.silent, nil])
        print("Saved read uses: base /iː/, past /ɛ/, and participle /ɛ/. The past exception stayed on its link.")
        print("The two words on one read read link retain separate alignments, including the whole second word.")
        print("On the joint base link the direct alignment covers r and the reading alignment covers ea.")
        print("Saved knee evidence: explicit silence fits for k. With that group omitted, k has missing alignment.")
    }

    static func consonant(
        _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
        phonation: Phoneme.Phonation = .voiceless, nasality: Phoneme.Nasality = .oral
    ) -> Phoneme {
        .init(id: id, kind: .consonant(.init(
            manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified
        )), phonation: phonation, nasality: nasality, quantity: .unmarked)
    }

    static func makePluralEntry() throws -> LanguageConfiguration.Entry {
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
        let cats = try PhonologicalForm(id: "cats", syllables: [.init(coda: ["t", "s"], nucleus: ["æ"], onset: ["k"], stress: .primary)])
        let buses = try PhonologicalForm(id: "buses", syllables: [
            .init(coda: ["s"], nucleus: ["ʌ"], onset: ["b"], stress: .primary),
            .init(coda: ["z"], nucleus: ["ɪ"], stress: .unannotated)
        ])
        let language = try Language(
            id: "en-saved-plurals", name: "English plural spelling example", phonologicalForms: [cats.id: cats, buses.id: buses],
            phonology: Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        )
        let samples = [
            (spelling: "cats", speech: "cats", positions: [3], span: 3..<4),
            (spelling: "buses", speech: "buses", positions: [3, 4], span: 3..<5),
            (spelling: "buss", speech: "buses", positions: [3], span: 3..<5),
            (spelling: "catx", speech: "cats", positions: [3], span: 3..<4)
        ]
        let system = WritingSystem(
            id: "latin", units: ["c", "a", "t", "s", "b", "u", "e", "x"].map { .init(id: $0, text: $0) },
            spellings: samples.map { .init(id: $0.spelling, text: $0.spelling, unitIDs: $0.spelling.map(String.init)) }
        )
        let rule = WritingDescription.SpellingConvention(
            id: "plural-ending", languageID: language.id, systemID: system.id, entryIDs: ["CAT", "BUS"],
            conditions: ["number": "plural"], alternatives: [
                .init(unitTexts: ["s"], target: .segments(["s"])),
                .init(unitTexts: ["e", "s"], target: .segments(["ɪ", "z"]))
            ], exceptions: [
                .init(id: "cat-x", entryID: "CAT", linkID: "catx", alternatives: [
                    .init(unitTexts: ["x"], target: .segments(["s"]))
                ])
            ]
        )
        let writing = try WritingDescription.withSpellingEvidence(
            language: language, systems: [system], links: samples.map {
                .init(id: $0.spelling, systemID: system.id, spellingID: $0.spelling, spokenFormIDs: [$0.speech])
            }, conventions: [rule], alignments: samples.map {
                segmentAlignment(language, linkID: $0.spelling, positions: $0.positions, span: $0.span, target: .direct)
            }
        )
        let description = try LanguageDescription(language: language, writing: writing)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    static func makeReadingEntry() throws -> LanguageConfiguration.Entry {
        let language = try makeReadingLanguage()
        let uses = ["base", "past", "participle"]
        let entry = WordEntry.withParadigm(id: "read", senses: [], forms: [
            .init(id: "base", phonologicalFormIDs: ["riːd"]),
            .init(id: "shared", phonologicalFormIDs: ["rɛd"])
        ], cells: uses.map { use in
            .init(id: use, values: ["verb-form": use], formIDs: [use == "base" ? "base" : "shared"])
        })
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": Set(uses)], morphemes: [
            .init(id: "stem")
        ])
        let words = try WordStructure(grammar: grammar, entries: [entry])
        let single = try uses.map { use in
            let phrase = try PhonologicalPhrase(id: "speech-\(use)", forms: [use == "base" ? "riːd" : "rɛd"], boundaries: [])
            return PreparedGrammaticalReading(id: use, languageID: language.id, phrase: phrase,
                                             words: [readWord("verb", use: use)], morphemes: use == "past" ? [] : [
                .init(id: "verb-stem", morphemeID: "stem", grammaticalWordID: "verb",
                      spans: [.init(wordIndex: 0, segments: 0..<3)])
            ])
        }
        let repeated = PreparedGrammaticalReading(
            id: "repeated", languageID: language.id,
            phrase: try PhonologicalPhrase(id: "speech-repeated", forms: ["rɛd", "rɛd"], boundaries: [.word]),
            words: [readWord("first", use: "past"), readWord("second", use: "participle")], morphemes: [
                .init(id: "first-stem", morphemeID: "stem", grammaticalWordID: "first", spans: [.init(wordIndex: 0, segments: 0..<3)])
            ]
        )
        let knee = PreparedGrammaticalReading(
            id: "knee", languageID: language.id,
            phrase: try PhonologicalPhrase(id: "speech-knee", forms: ["niː"], boundaries: []),
            words: [.init(id: "noun")], morphemes: [
                .init(id: "noun-stem", morphemeID: "stem", grammaticalWordID: "noun", spans: [.init(wordIndex: 0, segments: 0..<2)])
            ]
        )
        let readings = single + [repeated, knee]
        let coverage: [String: [WordStructure.WholeFormCoverage]] = [
            "past": [.init(grammaticalWordID: "verb", spokenPositions: [.init(readingID: "past", wordIndex: 0)])],
            "repeated": [.init(grammaticalWordID: "second", spokenPositions: [.init(readingID: "repeated", wordIndex: 1)])]
        ]
        let writing = try makeReadingWriting(language: language, words: words, readings: readings, coverage: coverage)
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, words: words, readings: readings, writing: writing, wholeFormsByReadingID: coverage
        )
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    static func makeReadingLanguage() throws -> Language {
        let inventory = [
            consonant("r", manner: .approximant, place: .postalveolar, phonation: .modal),
            consonant("d", manner: .stop, place: .alveolar, phonation: .modal),
            consonant("n", manner: .stop, place: .alveolar, phonation: .modal, nasality: .nasal),
            vowel("iː", height: .close, backness: .front, quantity: .long),
            vowel("ɛ", height: .openMid, backness: .front)
        ]
        let forms = try [
            PhonologicalForm(id: "riːd", syllables: [.init(coda: ["d"], nucleus: ["iː"], onset: ["r"], stress: .primary)]),
            PhonologicalForm(id: "rɛd", syllables: [.init(coda: ["d"], nucleus: ["ɛ"], onset: ["r"], stress: .primary)]),
            PhonologicalForm(id: "niː", syllables: [.init(nucleus: ["iː"], onset: ["n"], stress: .primary)])
        ]
        return try Language(
            id: "en-saved-readings", name: "English reading-based spelling example",
            phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
            phonology: Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        )
    }

    static func makeReadingWriting(
        language: Language, words: WordStructure, readings: [PreparedGrammaticalReading],
        coverage: [String: [WordStructure.WholeFormCoverage]]
    ) throws -> WritingDescription {
        let system = WritingSystem(id: "latin", units: ["r", "ea", "d", " ", "k", "n", "e"].map { .init(id: $0, text: $0) }, spellings: [
            .init(id: "read", text: "read", unitIDs: ["r", "ea", "d"]),
            .init(id: "repeated", text: "read read", unitIDs: ["r", "ea", "d", " ", "r", "ea", "d"]),
            .init(id: "knee", text: "knee", unitIDs: ["k", "n", "e", "e"])
        ])
        let singleLinks = ["base", "past", "participle"].map { use in
            WritingDescription.Link(id: use, systemID: system.id, spellingID: "read",
                                    spokenFormIDs: use == "base" ? ["riːd"] : nil, grammaticalReadingID: use)
        }
        let links = singleLinks + [
            .init(id: "repeated", systemID: system.id, spellingID: "repeated", grammaticalReadingID: "repeated"),
            .init(id: "knee-silent", systemID: system.id, spellingID: "knee", grammaticalReadingID: "knee"),
            .init(id: "knee-partial", systemID: system.id, spellingID: "knee", grammaticalReadingID: "knee")
        ]
        let pastVowel = WritingDescription.SpellingConvention.Alternative(unitTexts: ["ea"], target: .segments(["ɛ"]))
        let read = WritingDescription.SpellingConvention(
            id: "read-vowel", languageID: language.id, systemID: system.id, entryIDs: ["read"],
            alternatives: [.init(unitTexts: ["ea"], target: .segments(["iː"])), pastVowel],
            exceptions: [.init(id: "past-vowel", entryID: "read", linkID: "past", alternatives: [pastVowel])]
        )
        let silent = WritingDescription.SpellingConvention(
            id: "knee-k", languageID: language.id, systemID: system.id, alternatives: [.init(unitTexts: ["k"], target: .silent)]
        )
        let singleAlignments = ["base", "past", "participle"].map { use in
            segmentAlignment(language, linkID: use, positions: [1], span: 1..<2,
                             target: .reading(readingID: use, grammaticalWordID: "verb"))
        }
        let alignments = singleAlignments + [
            segmentAlignment(language, linkID: "base", positions: [0], span: 0..<1, target: .direct),
            segmentAlignment(language, linkID: "repeated", positions: [1], span: 1..<2,
                             target: .reading(readingID: "repeated", grammaticalWordID: "first")),
            segmentAlignment(language, linkID: "repeated", positions: [5], formIndex: 1, span: 1..<2,
                             target: .reading(readingID: "repeated", grammaticalWordID: "second")),
            .init(alignment: .init(languageID: language.id, linkID: "knee-silent", groups: [
                .init(unitPositions: [0], target: .silent)
            ]), target: .reading(readingID: "knee", grammaticalWordID: "noun")),
            segmentAlignment(language, linkID: "knee-partial", positions: [3], span: 1..<2,
                             target: .reading(readingID: "knee", grammaticalWordID: "noun"))
        ]
        return try WritingDescription.withSpellingEvidence(
            language: language, words: words, systems: [system], readings: readings, links: links,
            wholeFormsByReadingID: coverage, conventions: [read, silent], alignments: alignments
        )
    }

    static func readWord(_ id: String, use: String) -> PreparedGrammaticalReading.Word {
        .withLexicalReference(id: id, reference: .selectingCell(entryID: "read", cellID: use, formID: use == "base" ? "base" : "shared"))
    }

    static func segmentAlignment(
        _ language: Language, linkID: String, positions: [Int], formIndex: Int = 0, span: Range<Int>,
        target: WritingDescription.StoredAlignment.Target
    ) -> WritingDescription.StoredAlignment {
        .init(alignment: .init(languageID: language.id, linkID: linkID, groups: [
            .init(unitPositions: positions, target: .segments([.init(linkID: linkID, formIndex: formIndex, segments: span)]))
        ]), target: target)
    }

    static func vowel(
        _ id: String, height: Vowel.Height, backness: Vowel.Backness, quantity: Phoneme.SegmentalQuantity = .unmarked
    ) -> Phoneme {
        .init(id: id, kind: .vowel(.init(initialQuality: .init(height: height, backness: backness, rounding: .unrounded,
                                                            tongueRoot: .unmarked))),
              phonation: .modal, nasality: .oral, quantity: quantity)
    }
}
