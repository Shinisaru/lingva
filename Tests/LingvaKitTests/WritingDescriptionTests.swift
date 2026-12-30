import LingvaKit
import XCTest

final class WritingDescriptionTests: XCTestCase {
    func testCanonicalEquivalenceKeepsCombiningMarksAndSuppliedUnitIDs() throws {
        let system = WritingSystem(id: "sample", units: [.init(id: "e", text: "e"), .init(id: "acute", text: "\u{0301}")], spellings: [
            .init(id: "accented", text: "\u{00E9}", unitIDs: ["e", "acute"]),
            .init(id: "plain", text: "e", unitIDs: ["e"])
        ])
        let description = try WritingDescription(language: language(), systems: [system])

        XCTAssertEqual(description.spellings(matching: "e\u{0301}", in: system.id).map(\.id), ["accented"])
        XCTAssertEqual(description.spellings(matching: "\u{00E9}", in: system.id).first?.unitIDs, ["e", "acute"])
        XCTAssertEqual(description.spellings(matching: "e", in: system.id).map(\.id), ["plain"])
    }

    func testCompatibleJointLinkCanBeRetrievedByEitherTarget() throws {
        let language = try language()
        let words = try wordCatalog()
        let reading = try reading(forms: ["ta", "da", "ta"])
        let system = WritingSystem(id: "sample", spellings: [
            .init(id: "joint", text: "chch"),
            .init(id: "reading-only", text: "c"),
            .init(id: "speech-only", text: "h")
        ])
        let joint = Link(id: "joint-link", systemID: system.id, spellingID: "joint", spokenFormIDs: ["ta", "da", "ta"],
                         grammaticalReadingID: reading.id, context: "sample usage")
        let readingOnly = Link(id: "reading-link", systemID: system.id, spellingID: "reading-only", grammaticalReadingID: reading.id)
        let speechOnly = Link(id: "speech-link", systemID: system.id, spellingID: "speech-only", spokenFormIDs: ["ta", "ta", "da"])
        let description = try WritingDescription(language: language, words: words, systems: [system], readings: [reading],
                                                 links: [joint, readingOnly, speechOnly])

        XCTAssertEqual(description.links(for: "joint", in: system.id), [joint])
        XCTAssertEqual(description.links(for: "reading-only", in: system.id), [readingOnly])
        XCTAssertEqual(description.links(for: "speech-only", in: system.id), [speechOnly])
        XCTAssertEqual(description.links(toSpokenForms: ["ta", "da", "ta"]), [joint])
        XCTAssertEqual(description.links(toSpokenForms: ["ta", "ta", "da"]), [speechOnly])
        XCTAssertEqual(description.links(toSpokenForms: ["da", "ta", "ta"]), [])
        XCTAssertEqual(description.links(toReadingID: reading.id), [joint, readingOnly])
        XCTAssertEqual(description.links(toReadingID: "unknown"), [])
        XCTAssertEqual(description.links(for: "joint", in: system.id).first?.context, "sample usage")
    }

    func testDuplicateIdentifiersAreRejectedInTheirOwnScopes() throws {
        let language = try language()
        let system = WritingSystem(id: "sample", spellings: [.init(id: "base", text: "c")])
        let words = try wordCatalog()
        let reading = try reading(forms: ["ta"])
        let link = Link(id: "sample-link", systemID: system.id, spellingID: "base", spokenFormIDs: ["ta"])

        assertInvalid(path: ["systems", "1", "id"]) {
            try WritingDescription(language: language, systems: [system, system])
        }
        assertInvalid(path: ["systems", "0", "units", "1", "id"]) {
            let duplicateUnits = WritingSystem(id: "sample", units: [.init(id: "letter", text: "c"), .init(id: "letter", text: "h")])
            return try WritingDescription(language: language, systems: [duplicateUnits])
        }
        assertInvalid(path: ["systems", "0", "spellings", "1", "id"]) {
            let duplicateSpellings = WritingSystem(id: "sample", spellings: [.init(id: "base", text: "c"), .init(id: "base", text: "h")])
            return try WritingDescription(language: language, systems: [duplicateSpellings])
        }
        assertInvalid(path: ["readings", "1", "id"]) {
            try WritingDescription(language: language, words: words, systems: [system], readings: [reading, reading])
        }
        assertInvalid(path: ["links", "1", "id"]) {
            try WritingDescription(language: language, systems: [system], links: [link, link])
        }
    }

    func testEmptyVarietyAndSpokenFormIdentifiersAreRejectedAtTheWritingBoundary() throws {
        let system = WritingSystem(id: "sample", spellings: [.init(id: "base", text: "ch")])
        let unnamed = try language(id: "")
        assertInvalid(path: ["languageID"]) {
            try WritingDescription(language: unnamed, systems: [system])
        }

        let language = try language(secondFormID: "")
        let link = Link(id: "bad", systemID: system.id, spellingID: "base", spokenFormIDs: ["ta", ""])
        assertInvalid(path: ["links", "0", "spokenFormIDs", "1"]) {
            try WritingDescription(language: language, systems: [system], links: [link])
        }
        let reading = try reading(forms: [""])
        let words = try wordCatalog()
        assertInvalid(path: ["readings", "0", "forms", "0"]) {
            try WritingDescription(language: language, words: words, systems: [system], readings: [reading])
        }
    }

    func testForeignWordCatalogIsRejectedEvenWithoutReadings() throws {
        let language = try language()
        let foreignWords = try wordCatalog(languageID: "foreign")
        assertInvalid(path: ["words", "languageID"]) {
            try WritingDescription(language: language, words: foreignWords, systems: [.init(id: "sample")])
        }
    }

    func testJointLinkRejectsDifferentOrderOfTheSameSpokenForms() throws {
        let language = try language()
        let words = try wordCatalog()
        let reading = try reading(forms: ["ta", "da", "ta"])
        let system = WritingSystem(id: "sample", spellings: [.init(id: "base", text: "ch")])
        let conflict = Link(id: "conflict", systemID: system.id, spellingID: "base", spokenFormIDs: ["da", "ta", "ta"],
                            grammaticalReadingID: reading.id)

        assertInvalid(path: ["links", "0", "spokenFormIDs"]) {
            try WritingDescription(language: language, words: words, systems: [system], readings: [reading], links: [conflict])
        }
    }

    func testLinksResolveWithinTheirSelectedSystemAndDeclaredTargets() throws {
        let language = try language()
        let words = try wordCatalog()
        let reading = try reading(forms: ["ta"])
        let systems = [
            WritingSystem(id: "sample", spellings: [.init(id: "base", text: "ch")]),
            WritingSystem(id: "other", spellings: [.init(id: "other-base", text: "q")])
        ]
        let good = Link(id: "good", systemID: "sample", spellingID: "base", spokenFormIDs: ["ta"])
        let cases: [(Link, [String])] = [
            (.init(id: "bad", systemID: "missing", spellingID: "base", spokenFormIDs: ["ta"]), ["systemID"]),
            (.init(id: "bad", systemID: "sample", spellingID: "other-base", spokenFormIDs: ["ta"]), ["spellingID"]),
            (.init(id: "bad", systemID: "sample", spellingID: "base"), []),
            (.init(id: "bad", systemID: "sample", spellingID: "base", spokenFormIDs: []), ["spokenFormIDs"]),
            (.init(id: "bad", systemID: "sample", spellingID: "base", spokenFormIDs: ["ta", "missing"]), ["spokenFormIDs", "1"]),
            (.init(id: "bad", systemID: "sample", spellingID: "base", grammaticalReadingID: "missing"), ["grammaticalReadingID"])
        ]
        cases.forEach { link, field in
            assertInvalid(path: ["links", "1"] + field) {
                try WritingDescription(language: language, words: words, systems: systems, readings: [reading], links: [good, link])
            }
        }
    }

    func testReadingValidationKeepsTheAuthoredReadingAndOwnershipPath() throws {
        let language = try language()
        let words = try wordCatalog()
        let valid = try reading(forms: ["ta"])
        let invalid = PreparedGrammaticalReading(id: "invalid-reading", languageID: valid.languageID, phrase: valid.phrase,
                                                  words: valid.words, morphemes: [
            .init(id: "stem-0", morphemeID: "stem", grammaticalWordID: "word-0", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])

        assertInvalid(path: ["readings", "0"]) {
            try WritingDescription(language: language, systems: [], readings: [valid])
        }
        assertInvalid(path: ["readings", "1", "forms", "0", "segments", "1"]) {
            try WritingDescription(language: language, words: words, systems: [], readings: [valid, invalid])
        }
    }

    func testReadingValidationPointsToTheLanguagePhonologyRule() throws {
        let rule = GrammaticalPhoneRule(id: "bad-trigger", output: Phone("t"), precedingMorphemeID: "missing", target: .id("t"))
        let language = try language(rules: [rule])
        let words = try wordCatalog()
        let reading = try reading(forms: ["ta"])

        assertInvalid(path: ["phonology", "grammaticalRules", "0", "precedingMorphemeID"]) {
            try WritingDescription(language: language, words: words, systems: [], readings: [reading])
        }
    }

    func testSpellingSegmentationErrorsUseAuthoredIndexes() throws {
        let language = try language()
        let inventory: [WritingSystem.Unit] = [.init(id: "letter-c", text: "c"), .init(id: "digraph", text: "ch")]
        let valid = WritingSystem.Spelling(id: "valid", text: "ch", unitIDs: ["digraph"])
        let cases: [(WritingSystem.Spelling, [String])] = [
            (.init(id: "invalid", text: "chch", unitIDs: ["digraph", "missing"]), ["unitIDs", "1"]),
            (.init(id: "invalid", text: "chch", unitIDs: ["digraph", "letter-c"]), ["text"])
        ]
        cases.forEach { spelling, field in
            let system = WritingSystem(id: "sample", units: inventory, spellings: [valid, spelling])
            assertInvalid(path: ["systems", "0", "spellings", "1"] + field) {
                try WritingDescription(language: language, systems: [system])
            }
        }
    }

    func testSpellingsPreserveOptionalAndAlternativeSegmentations() throws {
        let language = try language()
        let system = WritingSystem(id: "sample", direction: .leftToRight, units: [
            .init(id: "letter-c", text: "c"), .init(id: "letter-h", text: "h"), .init(id: "digraph", text: "ch")
        ], spellings: [
            .init(id: "double", text: "chch", unitIDs: ["digraph", "digraph"]),
            .init(id: "split-first", text: "chch", unitIDs: ["letter-c", "letter-h", "digraph"]),
            .init(id: "unlinked", text: "qx")
        ])
        let other = WritingSystem(id: "other", units: [.init(id: "digraph", text: "q")], spellings: [
            .init(id: "double", text: "q", unitIDs: ["digraph"])
        ])
        let link = Link(id: "double-link", systemID: system.id, spellingID: "double", spokenFormIDs: ["ta"])
        let description = try WritingDescription(language: language, systems: [system, other], links: [link])

        XCTAssertEqual(description.systems.map(\.direction), [.leftToRight, nil])
        XCTAssertEqual(description.spellings(matching: "chch", in: system.id), Array(system.spellings.prefix(2)))
        XCTAssertEqual(description.spellings(matching: "chch", in: system.id).map(\.unitIDs), [
            ["digraph", "digraph"], ["letter-c", "letter-h", "digraph"]
        ])
        let unlinked = try XCTUnwrap(description.spellings(matching: "qx", in: system.id).first)
        XCTAssertEqual(unlinked.id, "unlinked")
        XCTAssertNil(unlinked.unitIDs)
        XCTAssertEqual(description.links(for: unlinked.id, in: system.id), [])
        XCTAssertEqual(description.spellings(matching: "q", in: other.id), other.spellings)
        XCTAssertEqual(description.links(for: "double", in: system.id), [link])
        XCTAssertEqual(description.links(for: "double", in: other.id), [])
        XCTAssertEqual(description.spellings(matching: "chch", in: "unknown"), [])
    }
}

private extension WritingDescriptionTests {
    typealias Link = WritingDescription.Link

    func assertInvalid(
        path: [String], file: StaticString = #filePath, line: UInt = #line, _ description: () throws -> WritingDescription
    ) {
        XCTAssertThrowsError(try description(), file: file, line: line) { error in
            XCTAssertEqual((error as? WritingDescription.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func language(id: String = "toy", secondFormID: String = "da", rules: [GrammaticalPhoneRule] = []) throws -> Language {
        let ta = try PhonologicalForm(id: "ta", syllables: [.init(nucleus: ["a"], onset: ["t"], stress: .unannotated)])
        let da = try PhonologicalForm(id: secondFormID, syllables: [.init(nucleus: ["a"], onset: ["d"], stress: .unannotated)])
        let phonology = try Phonology(phonemes: [
            "a": PhonemeFixture.vowel(id: "a"), "d": PhonemeFixture.consonant(id: "d"), "t": PhonemeFixture.consonant(id: "t")
        ], grammaticalRules: rules)
        return try Language(id: id, name: "Writing description fixture", phonologicalForms: [ta.id: ta, da.id: da], phonology: phonology)
    }

    func reading(forms: [PhonologicalForm.ID]) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "toy-phrase", forms: forms, boundaries: Array(repeating: .word, count: forms.count - 1))
        return PreparedGrammaticalReading(id: "toy-reading", languageID: "toy", phrase: phrase,
                                          words: forms.indices.map { .init(id: "word-\($0)") }, morphemes: forms.indices.map { index in
            .init(id: "stem-\(index)", morphemeID: "stem", grammaticalWordID: "word-\(index)",
                  spans: [.init(wordIndex: index, segments: 0..<2)])
        })
    }

    func wordCatalog(languageID: String = "toy") throws -> WordStructure {
        let grammar = try Grammar(languageID: languageID, categories: [:], morphemes: [.init(id: "stem")])
        return try WordStructure(grammar: grammar, entries: [])
    }
}
