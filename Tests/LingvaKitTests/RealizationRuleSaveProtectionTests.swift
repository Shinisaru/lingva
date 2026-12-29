import Foundation
import LingvaKit
import XCTest

final class RealizationRuleSaveProtectionTests: XCTestCase {
    func testBareEntryRejectsRealizationRulesWithoutReadingsOrParadigms() throws {
        let language = try language(id: "bare-rules")
        let description = try LanguageDescription(language: language, words: ruleWords(in: language))
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        assertInvalidField(in: language.id, at: ["description", "words", "realizationRules"]) {
            _ = try JSONEncoder().encode(entry)
        }
    }

    func testEmptyRuleCollectionPreservesVersion25Bytes() throws {
        let baseline = try version25Entry(id: "saved-grammar")
        let description = try XCTUnwrap(baseline.description)
        let words = try XCTUnwrap(description.words)
        let compatibleWords = try WordStructure.withRealizationRules(
            grammar: words.grammar, entries: words.entries,
            featureRules: Array(words.featureRules.values), realizationRules: []
        )
        let compatibleDescription = try LanguageDescription(language: baseline.language, words: compatibleWords)
        let compatible = try LanguageConfiguration.Entry(language: baseline.language, description: compatibleDescription)

        try withDirectory { directory in
            let baselineURL = directory.appendingPathComponent("baseline.json")
            let compatibleURL = directory.appendingPathComponent("compatible.json")
            let original = try saveVersion25(baseline, to: baselineURL)
            XCTAssertEqual(try saveVersion25(compatible, to: compatibleURL), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: compatibleURL).entries, [baseline])
        }
    }

    func testMixedFileRejectsRulesSuppliedThroughClausesBeforeReplacingTheDestination() throws {
        let baseline = try version25Entry(id: "saved-grammar")
        let language = try language(id: "clause-rules")
        let clauses = try ClauseStructure(words: ruleWords(in: language), relationIDs: [], roleIDs: [])
        let description = try LanguageDescription(language: language, clauses: clauses)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let mixed = try LanguageConfiguration(entries: [baseline, entry])

        try assertRejectedSave(mixed, preserving: baseline, variety: language.id,
                               path: ["data", "1", "description", "words", "realizationRules"])
    }

    func testParadigmDiagnosticStillTakesPrecedenceWhenRulesArePresent() throws {
        let language = try language(id: "combined-unsaved")
        let paradigm = WordEntry.withParadigm(
            id: "noun", senses: [], forms: [.init(id: "base")],
            cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["base"])]
        )
        let description = try LanguageDescription(language: language, words: ruleWords(in: language, entries: [paradigm]))
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        assertInvalidField(in: language.id, at: ["description", "words", "entries", "0", "paradigm"]) {
            _ = try JSONEncoder().encode(entry)
        }
    }

    func testSingleFileRejectsRulesBeforeReplacingTheDestination() throws {
        let language = try language(id: "single-rules")
        let baseline = try version25Entry(id: language.id)
        let description = try LanguageDescription(language: language, words: ruleWords(in: language))
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])

        try assertRejectedSave(configuration, preserving: baseline, variety: language.id,
                               path: ["data", "description", "words", "realizationRules"])
    }
}

private extension RealizationRuleSaveProtectionTests {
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
        _ configuration: LanguageConfiguration, preserving baseline: LanguageConfiguration.Entry, variety: String,
        path: [String], file: StaticString = #filePath, line: UInt = #line
    ) throws {
        try withDirectory { directory in
            let destination = directory.appendingPathComponent("existing.json")
            let original = try saveVersion25(baseline, to: destination)
            assertInvalidField(in: variety, at: path, file: file, line: line) {
                try configuration.save(to: destination)
            }
            XCTAssertEqual(try Data(contentsOf: destination), original, file: file, line: line)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [baseline], file: file, line: line)
        }
    }

    func language(id: String) throws -> Language {
        let quality = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "i", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        return try Language(id: id, name: id, phonology: Phonology(phonemes: [vowel.id: vowel]))
    }

    func ruleWords(in language: Language, entries: [WordEntry] = []) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [.init(id: "marker")])
        return try WordStructure.withRealizationRules(
            grammar: grammar, entries: entries,
            realizationRules: [
                .init(id: "plural-marker", category: "number", value: "pl", expected: .overt(phonemeIDs: ["i"], morphemeID: "marker"))
            ]
        )
    }

    func saveVersion25(_ entry: LanguageConfiguration.Entry, to destination: URL) throws -> Data {
        try LanguageConfiguration(entries: [entry]).save(to: destination)
        let bytes = try Data(contentsOf: destination)
        XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, 25)
        return bytes
    }

    func version25Entry(id: String) throws -> LanguageConfiguration.Entry {
        let language = try language(id: id)
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let grammar = try Grammar.withCatalog(
            languageID: id, categories: ["number": ["pl"]], morphemes: [], catalog: .builtIn,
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
