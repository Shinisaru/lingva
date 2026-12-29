import Foundation
import LingvaKit
import XCTest

final class RealizationExceptionSaveProtectionTests: XCTestCase {
    func testDirectEntryEncodingRejectsAnUnusedException() throws {
        let language = try language(id: "unused-exception")
        let description = try LanguageDescription(language: language, words: exceptionWords(in: language))
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        assertInvalidField(in: language.id, at: ["description", "words", "realizationExceptions"]) {
            _ = try JSONEncoder().encode(entry)
        }
    }

    func testEmptyExceptionCollectionPreservesEarlierSaveGuards() throws {
        let language = try language(id: "empty-exceptions")
        let paradigm = try exceptionWords(in: language, exceptions: [])
        let rulesOnly = try WordStructure.withRealizationExceptions(
            grammar: paradigm.grammar, entries: [], realizationRules: Array(paradigm.realizationRules.values),
            realizationExceptions: []
        )
        let expected = [
            (paradigm, ["words", "entries", "0", "paradigm"]),
            (rulesOnly, ["words", "realizationRules"])
        ]
        try expected.forEach { words, field in
            let description = try LanguageDescription(language: language, words: words)
            let entry = try LanguageConfiguration.Entry(language: language, description: description)
            assertInvalidField(in: language.id, at: ["description"] + field) {
                _ = try JSONEncoder().encode(entry)
            }
        }
    }

    func testEmptyExceptionCollectionPreservesVersion25Bytes() throws {
        let language = try language(id: "version-25")
        let baseline = try version25Entry(in: language)
        let words = try XCTUnwrap(baseline.description?.words)
        let compatibleWords = try WordStructure.withRealizationExceptions(
            grammar: words.grammar, entries: words.entries, featureRules: Array(words.featureRules.values),
            realizationRules: [], realizationExceptions: []
        )
        let description = try LanguageDescription(language: language, words: compatibleWords)
        let compatible = try LanguageConfiguration.Entry(language: language, description: description)

        try withDirectory { directory in
            let baselineURL = directory.appendingPathComponent("baseline.json")
            let compatibleURL = directory.appendingPathComponent("compatible.json")
            let baselineBytes = try saveVersion25([baseline], to: baselineURL)
            XCTAssertEqual(try saveVersion25([compatible], to: compatibleURL), baselineBytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: compatibleURL).entries, [baseline])
        }
    }

    func testMixedFileRejectsExceptionSuppliedThroughClausesBeforeReplacingDestination() throws {
        let first = try version25Entry(in: language(id: "first-variety"))
        let language = try language(id: "clause-exception")
        let second = try version25Entry(in: language)
        let clauses = try ClauseStructure(words: exceptionWords(in: language), relationIDs: [], roleIDs: [])
        let description = try LanguageDescription(language: language, clauses: clauses)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [first, entry])

        try assertRejectedSave(configuration, preserving: [first, second], variety: language.id,
                               path: ["data", "1", "description", "words", "realizationExceptions"])
    }

    func testSingleFileRejectsExceptionOnSelectedCellBeforeReplacingDestination() throws {
        let language = try language(id: "selected-exception")
        let baseline = try version25Entry(in: language)
        let description = try LanguageDescription(language: language, words: exceptionWords(in: language),
                                                  readings: [selectedReading(in: language)])
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])

        try assertRejectedSave(configuration, preserving: [baseline], variety: language.id,
                               path: ["data", "description", "words", "realizationExceptions"])
    }
}

private extension RealizationExceptionSaveProtectionTests {
    struct Header: Decodable {
        let schemaVersion: Int
    }

    func assertInvalidField(
        in variety: String, at path: [String], file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Void
    ) {
        XCTAssertThrowsError(try body(), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actualPath, _):
                XCTAssertEqual(languageID, variety, file: file, line: line)
                XCTAssertEqual(actualPath, path, file: file, line: line)
            default:
                XCTFail("Expected invalidField, got \(error)", file: file, line: line)
            }
        }
    }

    func assertRejectedSave(
        _ configuration: LanguageConfiguration, preserving baseline: [LanguageConfiguration.Entry], variety: String,
        path: [String], file: StaticString = #filePath, line: UInt = #line
    ) throws {
        try withDirectory { directory in
            let destination = directory.appendingPathComponent("existing.json")
            let original = try saveVersion25(baseline, to: destination)
            assertInvalidField(in: variety, at: path, file: file, line: line) {
                try configuration.save(to: destination)
            }
            XCTAssertEqual(try Data(contentsOf: destination), original, file: file, line: line)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, baseline, file: file, line: line)
        }
    }

    func exceptionWords(
        in language: Language,
        exceptions: [WordStructure.RealizationException] = [
            .init(id: "replacement", entryID: "noun", cellID: "plural", formID: "irregular",
                  ruleID: "plural-marker", effect: .replacement)
        ]
    ) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [.init(id: "stem")])
        let entry = WordEntry.withParadigm(
            id: "noun", senses: [], forms: [.init(id: "irregular")],
            cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["irregular"])]
        )
        return try WordStructure.withRealizationExceptions(
            grammar: grammar, entries: [entry],
            realizationRules: [
                .init(id: "plural-marker", category: "number", value: "pl", expected: .overt(phonemeIDs: ["i"]))
            ],
            realizationExceptions: exceptions
        )
    }

    func language(id: String) throws -> Language {
        let quality = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "i", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        let syllable = try Syllable(nucleus: [vowel.id], stress: .primary)
        let form = try PhonologicalForm(id: "spoken", syllables: [syllable])
        return try Language(id: id, name: id, phonologicalForms: [form.id: form], phonology: phonology)
    }

    func saveVersion25(_ entries: [LanguageConfiguration.Entry], to destination: URL) throws -> Data {
        try LanguageConfiguration(entries: entries).save(to: destination)
        let bytes = try Data(contentsOf: destination)
        XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, 25)
        return bytes
    }

    func selectedReading(in language: Language) throws -> PreparedGrammaticalReading {
        let reference = PreparedGrammaticalReading.Word.LexicalReference.selectingCell(
            entryID: "noun", cellID: "plural", formID: "irregular"
        )
        return PreparedGrammaticalReading(
            id: "reading", languageID: language.id,
            phrase: try PhonologicalPhrase(id: "phrase", forms: ["spoken"], boundaries: []),
            words: [.withLexicalReference(id: "word", reference: reference)],
            morphemes: [.init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "word",
                              spans: [.init(wordIndex: 0, segments: 0..<1)])]
        )
    }

    func version25Entry(in language: Language) throws -> LanguageConfiguration.Entry {
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let grammar = try Grammar.withCatalog(
            languageID: language.id, categories: ["number": ["pl"]], morphemes: [], catalog: .builtIn,
            selections: [.init(localID: "number", shared: number, values: [.init(localID: "pl", shared: number.builtInValue("plural"))])]
        )
        let words = try WordStructure.withFeatureRules(
            grammar: grammar, entries: [], featureRules: [.init(id: "plural-use", require: "number", allowedValues: ["pl"])]
        )
        let description = try LanguageDescription(language: language, words: words)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func withDirectory(_ body: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try body(directory)
    }
}
