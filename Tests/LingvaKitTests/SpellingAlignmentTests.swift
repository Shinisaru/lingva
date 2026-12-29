import Foundation
import LingvaKit
import XCTest

final class SpellingAlignmentTests: XCTestCase {
    func testAlignmentRemainsTransientAcrossAConfigurationRoundTrip() throws {
        let (language, writing) = try speechFixture()
        let description = try LanguageDescription(language: language, writing: writing)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }

        try configuration.save(to: url)
        let original = try Data(contentsOf: url)
        let knee = alignment(on: "knee", groups: [.init(unitPositions: [0], target: .silent)])
        try writing.validateAlignment(knee, in: language)
        try configuration.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), original)
        let reopened = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first)
        XCTAssertEqual(reopened, entry)
        let reopenedWriting = try XCTUnwrap(reopened.description?.writing)
        try reopenedWriting.validateAlignment(knee, in: reopened.language)
    }

    func testAlternativeSpellingsKeepIndependentAlignmentScopes() throws {
        let (language, writing) = try speechFixture()
        XCTAssertEqual(writing.links(toSpokenForms: ["gray"]).map(\.spellingID), ["gray", "grey"])
        try ["gray", "grey"].forEach { link in
            try writing.validateAlignment(alignment(on: link, groups: [
                .init(unitPositions: [2, 3], target: .segments([span(on: link, segments: 2..<3)]))
            ]), in: language)
        }
        let foreign = alignment(on: "grey", groups: [
            .init(unitPositions: [2, 3], target: .segments([span(on: "gray", segments: 2..<3)]))
        ])
        assertInvalid(["groups", "0", "target", "spans", "0", "linkID"]) {
            try writing.validateAlignment(foreign, in: language)
        }
    }

    func testGroupedAndSeparateShipSpellingsCanExpressTheSameSegment() throws {
        let (language, writing) = try speechFixture()
        let spellings = writing.spellings(matching: "ship", in: "latin")
        XCTAssertEqual(spellings.map(\.unitIDs), [["sh", "i", "p"], ["s", "h", "i", "p"], nil])
        try [("grouped", [0]), ("separate", [0, 1])].forEach { link, positions in
            let sample = alignment(on: link, groups: [
                .init(unitPositions: positions, target: .segments([span(on: link, segments: 0..<1)]))
            ])
            try writing.validateAlignment(sample, in: language)
        }
    }

    func testKneeKeepsExplicitSilenceAndRepeatedLettersDistinctFromMissingEvidence() throws {
        let (language, writing) = try speechFixture()
        let vowel = Target.segments([span(on: "knee", segments: 1..<2)])
        let withSilentK = alignment(on: "knee", groups: [
            .init(unitPositions: [0], target: .silent),
            .init(unitPositions: [2, 3], target: vowel)
        ])
        let onlyFinalE = alignment(on: "knee", groups: [.init(unitPositions: [3], target: vowel)])
        try writing.validateAlignment(withSilentK, in: language)
        try writing.validateAlignment(onlyFinalE, in: language)
        try writing.validateAlignment(alignment(on: "knee", groups: []), in: language)

        XCTAssertEqual(withSilentK.groups.first { $0.unitPositions.contains(0) }?.target, .silent)
        XCTAssertEqual(withSilentK.groups.first { $0.unitPositions.contains(2) }?.target, vowel)
        XCTAssertEqual(withSilentK.groups.first { $0.unitPositions.contains(3) }?.target, vowel)
        XCTAssertNil(withSilentK.groups.first { $0.unitPositions.contains(1) })
        XCTAssertNil(onlyFinalE.groups.first { $0.unitPositions.contains(0) })
        XCTAssertNil(onlyFinalE.groups.first { $0.unitPositions.contains(2) })
        XCTAssertEqual(onlyFinalE.groups.first { $0.unitPositions.contains(3) }?.target, vowel)
    }

    func testMultipleReadingsUseOnlyExplicitSpeechSequencesForAlignment() throws {
        let language = try language()
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [])
        let system = WritingSystem(id: "latin", units: units(["r", "ea", "d"]), spellings: [
            .init(id: "read", text: "read", unitIDs: ["r", "ea", "d"])
        ])
        let readings = try ["reed", "red"].map { id in
            let phrase = try PhonologicalPhrase(id: id, forms: [id], boundaries: [])
            return PreparedGrammaticalReading(id: id, languageID: language.id, phrase: phrase, words: [.init(id: "verb")], morphemes: [
                .init(id: "verb-use", morphemeID: "stem", grammaticalWordID: "verb", spans: [.init(wordIndex: 0, segments: 0..<3)])
            ])
        }
        let links: [WritingDescription.Link] = [
            .init(id: "direct", systemID: system.id, spellingID: "read", spokenFormIDs: ["reed"]),
            .init(id: "joint", systemID: system.id, spellingID: "read", spokenFormIDs: ["red"], grammaticalReadingID: "red"),
            .init(id: "reading-only", systemID: system.id, spellingID: "read", grammaticalReadingID: "reed")
        ]
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
        XCTAssertEqual(writing.links(for: "read", in: system.id), links)
        XCTAssertEqual(writing.links(toReadingID: "reed").map(\.id), ["reading-only"])
        XCTAssertEqual(writing.links(toSpokenForms: ["reed"]).map(\.id), ["direct"])
        try ["direct", "joint"].forEach { id in
            try writing.validateAlignment(alignment(on: id, groups: [
                .init(unitPositions: [1], target: .segments([span(on: id, segments: 1..<2)]))
            ]), in: language)
        }
        assertInvalid(["linkID"]) {
            try writing.validateAlignment(alignment(on: "reading-only", groups: [
                .init(unitPositions: [1], target: .segments([span(on: "reading-only", segments: 1..<2)]))
            ]), in: language)
        }
    }

    func testRejectsDuplicateWrittenAndSpokenClaimsAtTheirLaterFields() throws {
        let (language, writing) = try speechFixture()
        let sound = Target.segments([span(on: "knee", segments: 0..<1)])
        let cases: [([Group], [String])] = [
            ([.init(unitPositions: [0, 0], target: .silent)], ["groups", "0", "unitPositions", "1"]),
            ([.init(unitPositions: [0], target: .silent), .init(unitPositions: [0], target: sound)], ["groups", "1", "unitPositions", "0"]),
            ([.init(unitPositions: [0], target: sound), .init(unitPositions: [0], target: .silent)], ["groups", "1", "unitPositions", "0"]),
            ([.init(unitPositions: [1], target: sound), .init(unitPositions: [2], target: sound)], ["groups", "1", "target", "spans", "0", "segments"]),
            ([.init(unitPositions: [1], target: .segments([
                span(on: "knee", segments: 0..<2), span(on: "knee", segments: 1..<2)
            ]))], ["groups", "0", "target", "spans", "1", "segments"])
        ]
        cases.forEach { groups, path in
            assertInvalid(path) { try writing.validateAlignment(alignment(on: "knee", groups: groups), in: language) }
        }
    }

    func testRejectsInvalidPositionsRangesAndEmptyGroupsAtTheirFields() throws {
        let (language, writing) = try speechFixture()
        let spanPath = ["groups", "0", "target", "spans", "0"]
        let cases: [(Group, [String])] = [
            (.init(unitPositions: [], target: .silent), ["groups", "0", "unitPositions"]),
            (.init(unitPositions: [-1], target: .silent), ["groups", "0", "unitPositions", "0"]),
            (.init(unitPositions: [4], target: .silent), ["groups", "0", "unitPositions", "0"]),
            (.init(unitPositions: [0], target: .segments([])), ["groups", "0", "target"])
        ] + [-1, 1].map { index in
            (.init(unitPositions: [1], target: .segments([span(on: "knee", formIndex: index, segments: 0..<1)])),
             spanPath + ["formIndex"])
        } + [(-1)..<1, 1..<1, 1..<3, 0..<Int.max].map { range in
            (.init(unitPositions: [1], target: .segments([span(on: "knee", segments: range)])), spanPath + ["segments"])
        }
        cases.forEach { group, path in
            assertInvalid(path) { try writing.validateAlignment(alignment(on: "knee", groups: [group]), in: language) }
        }
    }

    func testRejectsUnknownLinksMissingSegmentationAndForeignVarieties() throws {
        let (language, writing) = try speechFixture()
        let writingOnly = try WritingDescription(language: language, systems: writing.systems)
        XCTAssertEqual(writingOnly.spellings(matching: "knee", in: "latin").first?.unitIDs, ["k", "n", "e", "e"])
        assertInvalid(["linkID"]) {
            try writingOnly.validateAlignment(alignment(on: "knee", groups: []), in: language)
        }
        assertInvalid(["linkID"]) {
            try writing.validateAlignment(alignment(on: "unsegmented", groups: []), in: language)
        }
        let other = try self.language(id: "other-variety")
        assertInvalid(["languageID"]) {
            try writing.validateAlignment(alignment(on: "knee", groups: []), in: other)
        }
        assertInvalid(["languageID"]) {
            try writing.validateAlignment(.init(languageID: other.id, linkID: "knee", groups: []), in: language)
        }
        let edited = try self.language(missing: "ship")
        assertInvalid(["links", "0", "spokenFormIDs", "0"]) {
            try writing.validateAlignment(alignment(on: "grouped", groups: []), in: edited)
        }
    }

    func testRepeatedSpokenFormIDsAddressDistinctOccurrences() throws {
        let (language, writing) = try speechFixture()
        let groups: [Group] = [
            .init(unitPositions: [0, 1, 2], target: .segments([span(on: "repeated", formIndex: 0, segments: 0..<3)])),
            .init(unitPositions: [3, 4, 5], target: .segments([span(on: "repeated", formIndex: 1, segments: 0..<3)]))
        ]
        try writing.validateAlignment(alignment(on: "repeated", groups: groups), in: language)
        let crossing = Group(unitPositions: [0, 4], target: .segments([
            span(on: "repeated", formIndex: 0, segments: 0..<1), span(on: "repeated", formIndex: 1, segments: 1..<2)
        ]))
        try writing.validateAlignment(alignment(on: "repeated", groups: [crossing]), in: language)
    }

    func testUnicodeAlignmentUsesLogicalUnitsAndWholeUnderlyingFormBounds() throws {
        let language = try language()
        let system = WritingSystem(id: "logical-order", direction: .rightToLeft, units: units(["e", "\u{0301}", "n"]), spellings: [
            .init(id: "sample", text: "én", unitIDs: ["e", "\u{0301}", "n"])
        ])
        let writing = try WritingDescription(language: language, systems: [system], links: [
            .init(id: "logical", systemID: system.id, spellingID: "sample", spokenFormIDs: ["kneeknee"])
        ])
        XCTAssertEqual(writing.spellings(matching: "e\u{0301}n", in: system.id), system.spellings)
        try writing.validateAlignment(alignment(on: "logical", groups: [
            .init(unitPositions: [0, 1], target: .segments([span(on: "logical", segments: 3..<4)])),
            .init(unitPositions: [2], target: .segments([span(on: "logical", segments: 0..<1)]))
        ]), in: language)
        assertInvalid(["groups", "0", "target", "spans", "0", "segments"]) {
            try writing.validateAlignment(alignment(on: "logical", groups: [
                .init(unitPositions: [0], target: .segments([span(on: "logical", segments: 3..<5)]))
            ]), in: language)
        }
    }
}

private extension SpellingAlignmentTests {
    typealias Alignment = WritingDescription.SpellingAlignment
    typealias Group = Alignment.Group
    typealias Target = Alignment.Target

    func alignment(on link: String, groups: [Group]) -> Alignment {
        .init(languageID: "spelling-alignment", linkID: link, groups: groups)
    }

    func assertInvalid(
        _ path: [String], file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Void
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual((error as? WritingDescription.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func language(id: String = "spelling-alignment", missing: String? = nil) throws -> Language {
        // IDs denote the example phonemes. The shared fixtures supply placeholder features.
        let inventory = ["ʃ", "p", "n", "ɡ", "r", "d"].map(PhonemeFixture.consonant(id:)) +
            ["ɪ", "iː", "eɪ", "ɛ"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        let knee = try Syllable(nucleus: ["iː"], onset: ["n"], stress: .primary)
        let forms: [(String, [Syllable])] = [
            ("ship", [try .init(coda: ["p"], nucleus: ["ɪ"], onset: ["ʃ"], stress: .primary)]),
            ("knee", [knee]),
            ("kneeknee", [knee, try .init(nucleus: ["iː"], onset: ["n"], stress: .unannotated)]),
            ("gray", [try .init(nucleus: ["eɪ"], onset: ["ɡ", "r"], stress: .primary)]),
            ("reed", [try .init(coda: ["d"], nucleus: ["iː"], onset: ["r"], stress: .primary)]),
            ("red", [try .init(coda: ["d"], nucleus: ["ɛ"], onset: ["r"], stress: .primary)])
        ]
        let entries = try forms.filter { $0.0 != missing }.map { id, syllables in
            (id, try PhonologicalForm(id: id, syllables: syllables))
        }
        return try Language(id: id, name: "Spelling alignment controls", phonologicalForms: Dictionary(uniqueKeysWithValues: entries),
                            phonology: phonology)
    }

    func span(on link: String, formIndex: Int = 0, segments: Range<Int>) -> Alignment.SegmentSpan {
        .init(linkID: link, formIndex: formIndex, segments: segments)
    }

    func speechFixture() throws -> (Language, WritingDescription) {
        let language = try language()
        let system = WritingSystem(id: "latin", units: units(["sh", "s", "h", "i", "p", "k", "n", "e", "g", "r", "a", "y"]), spellings: [
            .init(id: "grouped", text: "ship", unitIDs: ["sh", "i", "p"]),
            .init(id: "separate", text: "ship", unitIDs: ["s", "h", "i", "p"]),
            .init(id: "knee", text: "knee", unitIDs: ["k", "n", "e", "e"]),
            .init(id: "gray", text: "gray", unitIDs: ["g", "r", "a", "y"]),
            .init(id: "grey", text: "grey", unitIDs: ["g", "r", "e", "y"]),
            .init(id: "repeated", text: "shipship", unitIDs: ["sh", "i", "p", "sh", "i", "p"]),
            .init(id: "unsegmented", text: "ship")
        ])
        let targets = [["ship"], ["ship"], ["knee"], ["gray"], ["gray"], ["ship", "ship"], ["ship"]]
        let links = zip(system.spellings, targets).map { spelling, target in
            WritingDescription.Link(id: spelling.id, systemID: system.id, spellingID: spelling.id, spokenFormIDs: target)
        }
        return (language, try WritingDescription(language: language, systems: [system], links: links))
    }

    func units(_ texts: [String]) -> [WritingSystem.Unit] {
        texts.map { .init(id: $0, text: $0) }
    }
}
