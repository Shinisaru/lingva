import Foundation
import LingvaKit
import XCTest

final class WholeFormQueryTests: XCTestCase {
    func testCoverageAndLexicalErrorsPrecedeQueryErrors() throws {
        let fixture = try Fixture()
        let mixed = try fixture.reading(mixed: true)
        let noun = claim("noun", position: 0)
        let nounField = ["wholeForms", "0", "spokenPositions", "0"]
        let cases: [([Claim], [String])] = [
            ([], ["words", "0", "lexicalReference", "formID"]),
            ([claim("foreign", position: 0)], ["wholeForms", "0", "grammaticalWordID"]),
            ([claim("noun", position: 0, readingID: "different")], nounField + ["readingID"]),
            ([claim("noun", position: 2)], nounField + ["wordIndex"]),
            ([claim("noun", position: 1)], nounField),
            ([noun, noun], ["wholeForms", "1", "grammaticalWordID"])
        ]
        cases.forEach { claims, path in
            assertRejected(mixed, fixture, claims, at: path)
        }

        let wrongSpeech = try fixture.reading(speech: "target")
        assertRejected(wrongSpeech, fixture, [noun], at: ["words", "0", "lexicalReference", "formID"])
        let wrongCell = try fixture.reading(cellID: "foreign")
        assertRejected(wrongCell, fixture, [noun], at: ["words", "0", "lexicalReference", "cellID"])

        let whole = try fixture.reading()
        XCTAssertThrowsError(try fixture.words.inspectParadigmWithCoverage(
            on: "foreign", in: whole, language: fixture.language, wholeForms: [noun]
        )) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["wordID"])
        }
        let comparison = WordStructure.FeatureComparison(
            left: .init(wordID: "noun", category: "number"), right: .init(wordID: "foreign", category: "number"),
            relationship: .sameGroup
        )
        XCTAssertThrowsError(try fixture.words.checkFeaturesWithCoverage(
            fixture.number, on: "noun", in: whole, comparison: comparison, language: fixture.language, wholeForms: [noun]
        )) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["comparison", "right", "wordID"])
        }
    }

    func testExistingMethodsAndProjectionStillRequireDetailedEvidence() throws {
        let fixture = try Fixture()
        let mixed = try fixture.reading(mixed: true)
        let inspect = fixture.words.inspectParadigm
        let check = fixture.words.checkFeatures
        XCTAssertThrowsError(try inspect("noun", mixed)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
        }
        XCTAssertThrowsError(try check(fixture.number, "noun", mixed, nil)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
        }
        XCTAssertThrowsError(try fixture.words.projectDetailed(mixed, in: fixture.language, wholeForms: [claim("noun", position: 0)])) {
            XCTAssertEqual(($0 as? AnalyzedPhonologicalPhrase.ValidationError)?.path, ["forms", "0"])
        }
    }

    func testMissingUnknownAndPluralEvidenceBeforeAndAfterReload() throws {
        let fixture = try Fixture()
        let cases: [(Reading.Feature.Value?, [String], WordStructure.FeatureCheck.Outcome)] = [
            (nil, ["singular", "plural"], .insufficientInformation),
            (.unknown, ["singular", "plural"], .insufficientInformation),
            (.specified("pl"), ["plural"], .fits)
        ]
        try cases.forEach { value, candidates, outcome in
            let reading = try fixture.reading(number: value)
            let claims = [claim("noun", position: 0)]
            try fixture.withReopenedReading(reading, claims: claims) { words, reading, language, claims in
                let inspection = try words.inspectParadigmWithCoverage(on: "noun", in: reading, language: language, wholeForms: claims)
                XCTAssertEqual(inspection.candidates.map(\.id), candidates)
                XCTAssertEqual(inspection.entry?.id, "noun")
                XCTAssertEqual(inspection.formID, "syncretic")
                XCTAssertNil(inspection.selectedCell)
                XCTAssertNil(inspection.evidence["case"]?.value)
                let number = try words.checkFeaturesWithCoverage(
                    fixture.number, on: "noun", in: reading, language: language, wholeForms: claims
                )
                let evidence = number.requirement.evidence
                XCTAssertEqual(number.outcome, outcome)
                XCTAssertEqual(evidence, inspection.evidence["number"])
                XCTAssertEqual(evidence.value, value)
                XCTAssertEqual(evidence.occurrence.feature, value.map { .init(value: $0) })
                XCTAssertEqual(evidence.occurrence.path, ["words", "0", "features", "number"])
                XCTAssertNil(evidence.form?.feature)
                XCTAssertNil(evidence.cell)
                let caseCheck = try words.checkFeaturesWithCoverage(
                    .init(id: "case", require: "case"), on: "noun", in: reading, language: language, wholeForms: claims
                )
                XCTAssertEqual(caseCheck.outcome, .insufficientInformation)
                XCTAssertNil(caseCheck.requirement.evidence.value)
            }
        }
    }

    func testSelectedCellAndComparisonMatchDetailedQueries() throws {
        let fixture = try Fixture()
        try ["singular", "plural"].forEach { cell in
            let detailed = try fixture.reading(cellID: cell, mixed: true, detailedNoun: true)
            let mixed = try fixture.reading(cellID: cell, mixed: true)
            let comparison = WordStructure.FeatureComparison(
                left: .init(wordID: "noun", category: "number"), right: .init(wordID: "target", category: "number"),
                relationship: .sameGroup
            )
            let expected = try fixture.words.checkFeatures(fixture.number, on: "target", in: detailed, comparison: comparison)
            let inspection = try fixture.words.inspectParadigm(on: "noun", in: detailed)
            XCTAssertEqual(expected.outcome, cell == "plural" ? .fits : .conflicts)
            XCTAssertEqual(expected.comparison?.left.cell?.path,
                           ["entries", "0", "paradigm", cell == "plural" ? "1" : "0", "values", "number"])
            XCTAssertEqual(expected.comparison?.right.form?.path, ["entries", "1", "forms", "0", "features", "number"])
            try fixture.withReopenedReading(mixed, claims: [claim("noun", position: 0)]) { words, reading, language, claims in
                XCTAssertEqual(try words.inspectParadigmWithCoverage(on: "noun", in: reading, language: language, wholeForms: claims),
                               inspection)
                XCTAssertEqual(try words.checkFeaturesWithCoverage(
                    fixture.number, on: "target", in: reading, comparison: comparison, language: language, wholeForms: claims
                ), expected)
            }
            XCTAssertEqual(try fixture.words.inspectParadigmWithCoverage(
                on: "noun", in: detailed, language: fixture.language, wholeForms: []
            ), inspection)
            XCTAssertEqual(try fixture.words.checkFeaturesWithCoverage(
                fixture.number, on: "target", in: detailed, comparison: comparison, language: fixture.language, wholeForms: []
            ), expected)
        }
    }
}

private extension WholeFormQueryTests {
    typealias Claim = WordStructure.WholeFormCoverage
    typealias Reading = PreparedGrammaticalReading

    struct Fixture {
        let language: Language
        let number = WordStructure.FeatureRule(id: "number", require: "number")
        let words: WordStructure

        init() throws {
            let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
            let forms = try ["noun", "target"].map { id in
                try PhonologicalForm(id: id, syllables: [.init(nucleus: ["a"], stress: .unannotated)])
            }
            language = try Language(id: "query-test", name: "Synthetic query fixture",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
            let grammar = try Grammar(languageID: language.id, categories: ["case": ["a", "b"], "number": ["sg", "pl"]],
                                      morphemes: [.init(id: "opaque")])
            words = try WordStructure(grammar: grammar, entries: [
                .withParadigm(id: "noun", senses: [], forms: [.init(id: "syncretic", phonologicalFormIDs: ["noun"])], cells: [
                    .init(id: "singular", values: ["number": "sg", "case": "a"], formIDs: ["syncretic"]),
                    .init(id: "plural", values: ["number": "pl", "case": "b"], formIDs: ["syncretic"])
                ]),
                .init(id: "target", senses: [], forms: [
                    .init(id: "base", features: ["number": .init(value: .specified("pl"))], phonologicalFormIDs: ["target"])
                ])
            ])
        }
    }

    func assertRejected(
        _ reading: Reading, _ fixture: Fixture, _ claims: [Claim], at path: [String],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try fixture.words.inspectParadigmWithCoverage(
            on: "absent", in: reading, language: fixture.language, wholeForms: claims
        ), file: file, line: line) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path, file: file, line: line)
        }
        XCTAssertThrowsError(try fixture.words.checkFeaturesWithCoverage(
            .init(id: "", require: "absent"), on: "absent", in: reading, language: fixture.language, wholeForms: claims
        ), file: file, line: line) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func claim(_ wordID: String, position: Int, readingID: String = "reading") -> Claim {
        .init(grammaticalWordID: wordID, spokenPositions: [.init(readingID: readingID, wordIndex: position)])
    }
}

private extension WholeFormQueryTests.Fixture {
    func reading(
        cellID: String? = nil, number: WholeFormQueryTests.Reading.Feature.Value? = nil, speech: String = "noun",
        mixed: Bool = false, detailedNoun: Bool = false
    ) throws -> WholeFormQueryTests.Reading {
        typealias Reading = WholeFormQueryTests.Reading
        let reference: Reading.Word.LexicalReference = cellID.map {
            .selectingCell(entryID: "noun", cellID: $0, formID: "syncretic")
        } ?? .init(entryID: "noun", formID: "syncretic")
        let noun = Reading.Word.withLexicalReference(
            id: "noun", reference: reference, features: number.map { ["number": .init(value: $0)] } ?? [:]
        )
        let target = Reading.Word.withLexicalReference(id: "target", reference: .init(entryID: "target", formID: "base"))
        let phrase = try PhonologicalPhrase(id: "phrase", forms: mixed ? [speech, "target"] : [speech],
                                            boundaries: mixed ? [.word] : [])
        let parts = [(detailedNoun, "noun", 0), (mixed, "target", 1)].filter { $0.0 }.map { _, word, position in
            Reading.MorphemeOccurrence(id: word + "-token", morphemeID: "opaque", grammaticalWordID: word,
                                        spans: [.init(wordIndex: position, segments: 0..<1)])
        }
        return .init(id: "reading", languageID: language.id, phrase: phrase, words: mixed ? [noun, target] : [noun], morphemes: parts)
    }

    func withReopenedReading(
        _ reading: WholeFormQueryTests.Reading, claims: [WholeFormQueryTests.Claim],
        check: (WordStructure, WholeFormQueryTests.Reading, Language, [WholeFormQueryTests.Claim]) throws -> Void
    ) throws {
        let file = URL.temporaryDirectory.appendingPathComponent("whole-form-query-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, words: words, readings: [reading], wholeFormsByReadingID: [reading.id: claims]
        )
        let configuration = try LanguageConfiguration(entries: [.init(language: language, description: description)])
        try check(words, reading, language, claims)
        try configuration.save(to: file)
        let bytes = try Data(contentsOf: file)
        let reopened = try LanguageConfiguration.load(from: file)
        let entry = try XCTUnwrap(reopened.entries.first)
        let reopenedDescription = try XCTUnwrap(entry.description)
        let reopenedReading = try XCTUnwrap(reopenedDescription.readings.first)
        let reopenedClaims = try XCTUnwrap(reopenedDescription.wholeFormsByReadingID[reopenedReading.id])
        try check(XCTUnwrap(reopenedDescription.words), reopenedReading, entry.language, reopenedClaims)
        try reopened.save(to: file)
        XCTAssertEqual(try Data(contentsOf: file), bytes)
    }
}
