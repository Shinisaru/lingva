import LingvaKit
import XCTest

final class WritingArabicTests: XCTestCase {
    func testArabicAmbiguousSpellingAndVocalizedVariantsKeepTheirPairedLinks() throws {
        let description = try arabicWriting(in: arabicLanguage())
        let unmarked = description.spellings(matching: "كتب", in: "arabic")
        XCTAssertEqual(unmarked.map(\.id), ["unmarked"])
        let shared = description.links(for: "unmarked", in: "arabic")
        XCTAssertEqual(shared.map(\.id).sorted(), ["plain-kataba", "plain-kutiba", "plain-kutubun"])

        [
            ("kataba", "كَتَبَ"), ("kutiba", "كُتِبَ"), ("kutubun", "كُتُبٌ")
        ].forEach { spoken, text in
            let spellingID = "vocalized-\(spoken)"
            let readingID = "analysis-\(spoken)"
            XCTAssertEqual(description.spellings(matching: text, in: "arabic").map(\.id), [spellingID])

            let marked = description.links(for: spellingID, in: "arabic")
            XCTAssertEqual(marked.map(\.id), ["marked-\(spoken)"])
            XCTAssertEqual(marked.first?.spokenFormIDs, [spoken])
            XCTAssertEqual(marked.first?.grammaticalReadingID, readingID)
            let pair = shared.first { $0.id == "plain-\(spoken)" }
            XCTAssertEqual(pair?.spokenFormIDs, [spoken])
            XCTAssertEqual(pair?.grammaticalReadingID, readingID)

            let relatedSpellingIDs = ["unmarked", spellingID]
            XCTAssertEqual(description.links(toSpokenForms: [spoken]).map(\.spellingID).sorted(), relatedSpellingIDs)
            XCTAssertEqual(description.links(toReadingID: readingID).map(\.spellingID).sorted(), relatedSpellingIDs)
        }
    }

    func testArabicLinksPreserveSelectedLexicalFormsAndGrammaticalValues() throws {
        let language = try arabicLanguage()
        let description = try arabicWriting(in: language)
        let byID = Dictionary(uniqueKeysWithValues: description.readings.map { ($0.id, $0) })
        let cases = [
            ("kataba", "write", "perfect-active", ["k", "a", "t", "a", "b", "a"],
             ["aspect": "perfective", "voice": "active"], ["aspect": "vowels.active", "voice": "vowels.active"]),
            ("kutiba", "write", "perfect-passive", ["k", "u", "t", "i", "b", "a"],
             ["aspect": "perfective", "voice": "passive"], ["aspect": "vowels.passive", "voice": "vowels.passive"]),
            ("kutubun", "book", "plural-nominative", ["k", "u", "t", "u", "b", "u", "n"],
             ["case": "nominative", "definiteness": "indefinite", "number": "plural"],
             ["case": "ending.un", "definiteness": "ending.un", "number": "vowels.plural"])
        ]
        try cases.forEach { spoken, entry, form, segments, values, exponents in
            let link = try XCTUnwrap(description.links(for: "unmarked", in: "arabic").first { $0.id == "plain-\(spoken)" })
            let readingID = try XCTUnwrap(link.grammaticalReadingID)
            let reading = try XCTUnwrap(byID[readingID])
            let token = try XCTUnwrap(reading.words.first)
            let phonologicalForm = try XCTUnwrap(language.phonologicalForms[spoken])
            XCTAssertEqual(phonologicalForm.syllables.flatMap { $0.onset + $0.nucleus + $0.coda }, segments)
            XCTAssertEqual(reading.phrase.forms, [spoken])
            XCTAssertEqual(token.lexicalReference, .init(entryID: entry, formID: form, senseID: "sense"))
            XCTAssertEqual(token.features.mapValues(\.value), values.mapValues { .specified($0) })
            let occurrences = Dictionary(uniqueKeysWithValues: reading.morphemes.map { ($0.id, $0.morphemeID) })
            let assertedExponents = token.features.compactMapValues { feature -> String? in
                switch feature.realization {
                case let .morpheme(id): occurrences[id]
                case .unasserted, .zero: nil
                }
            }
            XCTAssertEqual(assertedExponents, exponents)
            XCTAssertEqual(reading.morphemes.first(where: { $0.morphemeID == "root.ktb" })?.spans, [
                .init(wordIndex: 0, segments: 0..<1), .init(wordIndex: 0, segments: 2..<3), .init(wordIndex: 0, segments: 4..<5)
            ])
        }
    }

    func testArabicRightToLeftSpellingRetainsLogicalUnitOrderAndCombiningMarks() throws {
        let description = try arabicWriting(in: arabicLanguage())
        let system = try XCTUnwrap(description.systems.first { $0.id == "arabic" })
        XCTAssertEqual(system.direction, .rightToLeft)

        let cases: [(String, [String], [UInt32])] = [
            ("unmarked", ["kaf", "ta", "ba"], [0x0643, 0x062A, 0x0628]),
            ("vocalized-kataba", ["kaf", "fatha", "ta", "fatha", "ba", "fatha"], [0x0643, 0x064E, 0x062A, 0x064E, 0x0628, 0x064E]),
            ("vocalized-kutiba", ["kaf", "damma", "ta", "kasra", "ba", "fatha"], [0x0643, 0x064F, 0x062A, 0x0650, 0x0628, 0x064E]),
            ("vocalized-kutubun", ["kaf", "damma", "ta", "damma", "ba", "dammatan"], [0x0643, 0x064F, 0x062A, 0x064F, 0x0628, 0x064C])
        ]
        try cases.forEach { id, units, scalars in
            let spelling = try XCTUnwrap(system.spellings.first { $0.id == id })
            XCTAssertEqual(spelling.unitIDs, units)
            XCTAssertEqual(spelling.text.unicodeScalars.map(\.value), scalars)
            XCTAssertEqual(spelling.text.count, 3)
        }
    }
}

private extension WritingArabicTests {
    func arabicLanguage() throws -> Language {
        // The inventory is a fixture for resolving segment IDs, with no supplied realization rules.
        let inventory = ["k", "t", "b", "n"].map(PhonemeFixture.consonant(id:)) + ["a", "i", "u"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        let forms = try [
            PhonologicalForm(id: "kataba", syllables: [
                .init(nucleus: ["a"], onset: ["k"], stress: .unannotated),
                .init(nucleus: ["a"], onset: ["t"], stress: .unannotated),
                .init(nucleus: ["a"], onset: ["b"], stress: .unannotated)
            ]),
            PhonologicalForm(id: "kutiba", syllables: [
                .init(nucleus: ["u"], onset: ["k"], stress: .unannotated),
                .init(nucleus: ["i"], onset: ["t"], stress: .unannotated),
                .init(nucleus: ["a"], onset: ["b"], stress: .unannotated)
            ]),
            PhonologicalForm(id: "kutubun", syllables: [
                .init(nucleus: ["u"], onset: ["k"], stress: .unannotated),
                .init(nucleus: ["u"], onset: ["t"], stress: .unannotated),
                .init(coda: ["n"], nucleus: ["u"], onset: ["b"], stress: .unannotated)
            ])
        ]
        return try Language(id: "ar", name: "Arabic writing fixture",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
    }

    func arabicWriting(in language: Language) throws -> WritingDescription {
        // Béland and Mimouni (2001), Table 1, p. 83.
        // https://eoa.umontreal.ca/wp-content/uploads/sites/32/publicationsBelandR_dyslexiaArabicMimouni.pdf#page=7
        let fixtures = [
            ArabicSpellingFixture(entryID: "write", lexicalFormID: "perfect-active", spokenID: "kataba",
                                  values: ["aspect": "perfective", "voice": "active"]),
            ArabicSpellingFixture(entryID: "write", lexicalFormID: "perfect-passive", spokenID: "kutiba",
                                  values: ["aspect": "perfective", "voice": "passive"]),
            ArabicSpellingFixture(entryID: "book", lexicalFormID: "plural-nominative", spokenID: "kutubun",
                                  values: ["case": "nominative", "definiteness": "indefinite", "number": "plural"])
        ]
        let grammar = try Grammar(languageID: "ar", categories: [
            "aspect": ["perfective"], "case": ["nominative"], "definiteness": ["indefinite"], "number": ["plural"], "voice": ["active", "passive"]
        ], morphemes: ["root.ktb", "vowels.active", "vowels.passive", "vowels.plural", "ending.un"].map { .init(id: $0) })
        let entries = ["write", "book"].map { id in
            WordEntry(id: id, senses: [.init(id: "sense", gloss: id)],
                      forms: fixtures.filter { $0.entryID == id }.map(\.lexicalForm))
        }
        let words = try WordStructure(grammar: grammar, entries: entries)
        let readings = try fixtures.map { try $0.reading() }
        let links = fixtures.flatMap { fixture -> [WritingDescription.Link] in
            let spoken = fixture.spokenID
            return [
                .init(id: "plain-\(spoken)", systemID: "arabic", spellingID: "unmarked", spokenFormIDs: [spoken],
                      grammaticalReadingID: "analysis-\(spoken)"),
                .init(id: "marked-\(spoken)", systemID: "arabic", spellingID: "vocalized-\(spoken)", spokenFormIDs: [spoken],
                      grammaticalReadingID: "analysis-\(spoken)")
            ]
        }
        let system = WritingSystem(id: "arabic", direction: .rightToLeft, units: [
            .init(id: "kaf", text: "ك"), .init(id: "ta", text: "ت"), .init(id: "ba", text: "ب"),
            .init(id: "fatha", text: "\u{064E}"), .init(id: "damma", text: "\u{064F}"),
            .init(id: "kasra", text: "\u{0650}"), .init(id: "dammatan", text: "\u{064C}")
        ], spellings: [
            .init(id: "unmarked", text: "كتب", unitIDs: ["kaf", "ta", "ba"]),
            .init(id: "vocalized-kataba", text: "كَتَبَ", unitIDs: ["kaf", "fatha", "ta", "fatha", "ba", "fatha"]),
            .init(id: "vocalized-kutiba", text: "كُتِبَ", unitIDs: ["kaf", "damma", "ta", "kasra", "ba", "fatha"]),
            .init(id: "vocalized-kutubun", text: "كُتُبٌ", unitIDs: ["kaf", "damma", "ta", "damma", "ba", "dammatan"])
        ])
        return try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
    }
}

private struct ArabicSpellingFixture {
    let entryID: String
    let lexicalFormID: String
    let spokenID: String
    let values: [String: String]
}

private extension ArabicSpellingFixture {
    var lexicalForm: WordForm {
        WordForm(id: lexicalFormID, features: features(suffix: "-form"),
                 morphemes: parts.map { .init(id: "\($0.partID)-form", morphemeID: $0.morphemeID) }, phonologicalFormIDs: [spokenID])
    }

    var parts: [(partID: String, morphemeID: String, material: [Range<Int>])] {
        let root = ("root", "root.ktb", [0..<1, 2..<3, 4..<5])
        if entryID == "book" {
            return [root, ("vowels", "vowels.plural", [1..<2, 3..<4]), ("ending", "ending.un", [5..<7])]
        }
        return [root, ("vowels", "vowels.\(values["voice", default: "active"])", [1..<2, 3..<4, 5..<6])]
    }

    func features(suffix: String) -> [String: PreparedGrammaticalReading.Feature] {
        Dictionary(uniqueKeysWithValues: values.map { category, value in
            let part = category == "case" || category == "definiteness" ? "ending" : "vowels"
            return (category, .init(value: .specified(value), realization: .morpheme(part + suffix)))
        })
    }

    func reading() throws -> PreparedGrammaticalReading {
        let id = "analysis-\(spokenID)"
        let phrase = try PhonologicalPhrase(id: id, forms: [spokenID], boundaries: [])
        return PreparedGrammaticalReading(id: id, languageID: "ar", phrase: phrase, words: [
            .withLexicalReference(id: "token", reference: .init(entryID: entryID, formID: lexicalFormID, senseID: "sense"),
                                  features: features(suffix: "-token"))
        ], morphemes: parts.map { part in
            .init(id: "\(part.partID)-token", morphemeID: part.morphemeID, grammaticalWordID: "token", spans: part.material.map {
                .init(wordIndex: 0, segments: $0)
            })
        })
    }
}
