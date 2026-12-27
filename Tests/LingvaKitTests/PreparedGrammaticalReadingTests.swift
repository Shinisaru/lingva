import LingvaKit
import XCTest

final class PreparedGrammaticalReadingTests: XCTestCase {
    func testCatalogPreservesVarietyCategoriesAndMorphemeIdentities() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["singular", "plural"]],
                                  morphemes: [.init(id: "stem"), .init(id: "suffix")])
        XCTAssertEqual(grammar.languageID, "toy")
        XCTAssertEqual(grammar.categories, ["number": ["singular", "plural"]])
        XCTAssertEqual(grammar.morphemes["stem"]?.id, "stem")
        XCTAssertEqual(grammar.morphemes["suffix"]?.id, "suffix")
        XCTAssertEqual(Set(grammar.morphemes.keys), ["stem", "suffix"])
    }

    func testCatalogRejectsEmptyAndDuplicateIdentities() throws {
        let cases: [([String: Set<String>], [Grammar.Morpheme], [String])] = [
            (["": ["singular"]], [], ["categories", ""]),
            (["number": []], [], ["categories", "number"]),
            (["number": [""]], [], ["categories", "number"]),
            ([:], [.init(id: "")], ["morphemes", "0", "id"]),
            ([:], [.init(id: "stem"), .init(id: "stem")], ["morphemes", "1", "id"])
        ]
        try cases.forEach { categories, morphemes, path in
            XCTAssertThrowsError(try Grammar(languageID: "toy", categories: categories, morphemes: morphemes)) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, path)
            }
        }
    }

    func testChintangMembershipSpansAndHostsAreIndependent() throws {
        // Bickel et al. (2007), §6.1, examples (50a–b) and (50′a–b).
        let grammar = try chintangGrammar()
        let first = try chintangReading(switched: false)
        let second = try chintangReading(switched: true)
        try grammar.validate(first)
        try grammar.validate(second)

        XCTAssertEqual(first.phrase.forms, ["kha", "u", "ya", "cepte"])
        XCTAssertEqual(second.phrase.forms, ["ya", "kha", "u", "cepte"])
        try [(first, 2), (second, 0)].forEach { reading, ya in
            XCTAssertEqual(reading.words.map(\.id), ["verb"])
            XCTAssertEqual(reading.morphemes.map(\.grammaticalWordID), Array(repeating: "verb", count: 4))

            let stems = reading.morphemes.filter { $0.morphemeID == "stem" }
            XCTAssertEqual(stems.count, 1)
            let stem = try XCTUnwrap(stems.first)
            XCTAssertEqual(stem.spans, [.init(wordIndex: ya, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)])
            XCTAssertNil(stem.prosodicHost)
            let suffix = try XCTUnwrap(reading.morphemes.first { $0.morphemeID == "e" })
            XCTAssertEqual(suffix.spans, [.init(wordIndex: 3, segments: 4..<5)])
            XCTAssertNil(suffix.prosodicHost)
        }

        let firstPrefix = try XCTUnwrap(first.morphemes.first { $0.morphemeID == "u" })
        let secondPrefix = try XCTUnwrap(second.morphemes.first { $0.morphemeID == "u" })
        XCTAssertEqual(firstPrefix.spans, [.init(wordIndex: 1, segments: 0..<1)])
        XCTAssertEqual(secondPrefix.spans, [.init(wordIndex: 2, segments: 0..<1)])
        XCTAssertEqual(firstPrefix.prosodicHost, .init(readingID: "50a", wordIndex: 2))
        XCTAssertEqual(secondPrefix.prosodicHost, .init(readingID: "50b", wordIndex: 3))

        let firstKha = try XCTUnwrap(first.morphemes.first { $0.morphemeID == "kha" })
        let secondKha = try XCTUnwrap(second.morphemes.first { $0.morphemeID == "kha" })
        XCTAssertEqual(firstKha.spans, [.init(wordIndex: 0, segments: 0..<2)])
        XCTAssertEqual(secondKha.spans, [.init(wordIndex: 1, segments: 0..<2)])
        XCTAssertEqual(firstKha.prosodicHost, .init(readingID: "50a", wordIndex: 1))
        XCTAssertEqual(secondKha.prosodicHost, .init(readingID: "50b", wordIndex: 2))
    }

    func testChintangRejectsForeignAndOutOfRangeHosts() throws {
        let grammar = try chintangGrammar()
        let cases = [
            (Reading.WordAddress(readingID: "50a", wordIndex: 3), "readingID"),
            (.init(readingID: "50b", wordIndex: 4), "wordIndex")
        ]
        try cases.forEach { host, field in
            let reading = try chintangReading(switched: true, host: host)
            assertInvalid(reading, in: grammar, at: ["morphemes", "1", "prosodicHost", field])
        }
    }

    func testChintangStructuralValidationAcceptsALocalHostDifferentFromThePublishedAnalysis() throws {
        let grammar = try chintangGrammar()
        let reading = try chintangReading(switched: true, host: .init(readingID: "50b", wordIndex: 0))
        try grammar.validate(reading)
        let prefix = try XCTUnwrap(reading.morphemes.first { $0.morphemeID == "u" })
        XCTAssertEqual(prefix.prosodicHost, .init(readingID: "50b", wordIndex: 0))
        XCTAssertNotEqual(prefix.prosodicHost, .init(readingID: "50b", wordIndex: 3))
    }

    func testHostReferencesUseReadingIdentityWhenReadingsShareAPhrase() throws {
        let grammar = try toyGrammar()
        let phrase = try PhonologicalPhrase(id: "shared-phrase", forms: ["base"], boundaries: [])

        func reading(id: String, hostReadingID: String) -> Reading {
            Reading(id: id, languageID: "toy", phrase: phrase, words: [.init(id: "word")], morphemes: [
                .init(id: "stem-1", morphemeID: "stem", grammaticalWordID: "word",
                      spans: [.init(wordIndex: 0, segments: 0..<1)], prosodicHost: .init(readingID: hostReadingID, wordIndex: 0))
            ])
        }

        let first = reading(id: "first-reading", hostReadingID: "first-reading")
        let second = reading(id: "second-reading", hostReadingID: "second-reading")
        try grammar.validate(first)
        try grammar.validate(second)

        [first.id, phrase.id].forEach { foreignID in
            assertInvalid(reading(id: second.id, hostReadingID: foreignID), in: grammar,
                          at: ["morphemes", "0", "prosodicHost", "readingID"])
        }
    }

    func testReadingRejectsDuplicateOccurrenceIdentities() throws {
        let grammar = try toyGrammar()
        let valid = try toyReading()
        let duplicateWord = try toyReading(words: [valid.words[0], valid.words[0]])
        let duplicateMorpheme = try toyReading(morphemes: [valid.morphemes[0], valid.morphemes[0]])
        assertInvalid(duplicateWord, in: grammar, at: ["words", "1", "id"])
        assertInvalid(duplicateMorpheme, in: grammar, at: ["morphemes", "1", "id"])
    }

    func testReadingRejectsInvalidSpanAddresses() throws {
        let grammar = try toyGrammar()
        let cases: [([Reading.Span], [String])] = [
            ([], ["spans"]),
            ([.init(wordIndex: 0, segments: 0..<0)], ["spans", "0", "segments"]),
            ([.init(wordIndex: 0, segments: -1..<1)], ["spans", "0", "segments"]),
            ([.init(wordIndex: -1, segments: 0..<1)], ["spans", "0", "wordIndex"]),
            ([.init(wordIndex: 2, segments: 0..<1)], ["spans", "0", "wordIndex"])
        ]
        try cases.forEach { spans, suffix in
            let valid = try toyReading()
            let malformed = Reading.MorphemeOccurrence(id: "second-stem", morphemeID: "stem", grammaticalWordID: "second", spans: spans)
            let reading = try toyReading(morphemes: [valid.morphemes[0], malformed])
            assertInvalid(reading, in: grammar, at: ["morphemes", "1"] + suffix)
        }
    }

    func testReadingRejectsUnknownAndForeignReferences() throws {
        let grammar = try toyGrammar()
        let valid = try toyReading()
        let unknownOwner = Reading.MorphemeOccurrence(
            id: "first-stem", morphemeID: "stem", grammaticalWordID: "absent", spans: [.init(wordIndex: 0, segments: 0..<1)]
        )
        let unknownMorpheme = Reading.MorphemeOccurrence(
            id: "first-stem", morphemeID: "absent", grammaticalWordID: "first", spans: [.init(wordIndex: 0, segments: 0..<1)]
        )
        assertInvalid(try toyReading(languageID: "other"), in: grammar, at: ["languageID"])
        assertInvalid(try toyReading(morphemes: [unknownOwner, valid.morphemes[1]]), in: grammar,
                      at: ["morphemes", "0", "grammaticalWordID"])
        assertInvalid(try toyReading(morphemes: [unknownMorpheme, valid.morphemes[1]]), in: grammar,
                      at: ["morphemes", "0", "morphemeID"])
    }

    func testRepeatedFormsAndMorphemeIdentitiesPreserveDistinctOccurrences() throws {
        let grammar = try toyGrammar()
        let reading = try toyReading()
        try grammar.validate(reading)
        XCTAssertEqual(reading.phrase.forms, ["base", "base"])
        XCTAssertEqual(reading.words.map(\.id), ["first", "second"])
        XCTAssertEqual(reading.morphemes.map(\.id), ["first-stem", "second-stem"])
        XCTAssertEqual(reading.morphemes.map(\.morphemeID), ["stem", "stem"])
        XCTAssertEqual(reading.morphemes.map(\.grammaticalWordID), ["first", "second"])
        XCTAssertEqual(reading.morphemes.map(\.spans), [
            [.init(wordIndex: 0, segments: 0..<1)],
            [.init(wordIndex: 1, segments: 0..<1)]
        ])
    }
}

private extension PreparedGrammaticalReadingTests {
    typealias Reading = PreparedGrammaticalReading

    func assertInvalid(_ reading: Reading, in grammar: Grammar, at path: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try grammar.validate(reading), file: file, line: line) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func chintangGrammar() throws -> Grammar {
        try Grammar(languageID: "ctn", categories: [:], morphemes: ["kha", "u", "stem", "e"].map { .init(id: $0) })
    }

    func chintangReading(switched: Bool, host: Reading.WordAddress? = nil) throws -> Reading {
        let id = switched ? "50b" : "50a"
        let forms = switched ? ["ya", "kha", "u", "cepte"] : ["kha", "u", "ya", "cepte"]
        let kha = switched ? 1 : 0
        let u = switched ? 2 : 1
        let ya = switched ? 0 : 2
        let phrase = try PhonologicalPhrase(id: id, forms: forms, boundaries: Array(repeating: .word, count: 3))
        return Reading(id: id, languageID: "ctn", phrase: phrase, words: [.init(id: "verb")], morphemes: [
            .init(id: "kha-1", morphemeID: "kha", grammaticalWordID: "verb", spans: [.init(wordIndex: kha, segments: 0..<2)],
                  prosodicHost: .init(readingID: id, wordIndex: u)),
            .init(id: "u-1", morphemeID: "u", grammaticalWordID: "verb", spans: [.init(wordIndex: u, segments: 0..<1)],
                  prosodicHost: host ?? .init(readingID: id, wordIndex: switched ? 3 : 2)),
            .init(id: "stem-1", morphemeID: "stem", grammaticalWordID: "verb",
                  spans: [.init(wordIndex: ya, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)]),
            .init(id: "e-1", morphemeID: "e", grammaticalWordID: "verb", spans: [.init(wordIndex: 3, segments: 4..<5)])
        ])
    }

    func toyGrammar() throws -> Grammar {
        try Grammar(languageID: "toy", categories: [:], morphemes: [.init(id: "stem")])
    }

    func toyReading(languageID: String = "toy", words: [Reading.Word]? = nil,
                    morphemes: [Reading.MorphemeOccurrence]? = nil) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "repetition", forms: ["base", "base"], boundaries: [.word])
        return Reading(id: "repetition", languageID: languageID, phrase: phrase,
                       words: words ?? [.init(id: "first"), .init(id: "second")], morphemes: morphemes ?? [
            .init(id: "first-stem", morphemeID: "stem", grammaticalWordID: "first", spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(id: "second-stem", morphemeID: "stem", grammaticalWordID: "second", spans: [.init(wordIndex: 1, segments: 0..<1)])
        ])
    }
}
