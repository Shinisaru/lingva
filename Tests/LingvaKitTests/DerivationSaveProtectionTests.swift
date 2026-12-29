import Foundation
import LingvaKit
import XCTest

final class DerivationSaveProtectionTests: XCTestCase {
    func testDirectEntryEncodingRejectsDerivationsWithoutReadings() throws {
        let language = try language(id: "direct-derivation")
        let baseline = try version25Words(in: language)
        let linked = try baseline.replacingDerivations([link])
        let entry = try configurationEntry(in: language, words: linked)

        assertInvalidField(in: language.id, at: ["description", "words", "derivations"]) {
            _ = try JSONEncoder().encode(entry)
        }
    }

    func testEarlierSaveDiagnosticsTakePrecedenceWhenDerivationsArePresent() throws {
        let language = try language(id: "earlier-guards")
        let baseline = try version25Words(in: language)
        let rule = WordStructure.RealizationRule(id: "number", category: "number", value: "pl", expected: .zero)
        let paradigm = WordEntry.withParadigm(
            id: link.baseEntryID, senses: [], forms: [.init(id: "plural")],
            cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["plural"])]
        )
        let entries = [paradigm, .init(id: link.derivedEntryID, senses: [], forms: [])]
        let withRule = try WordStructure.withRealizationRules(
            grammar: baseline.grammar, entries: baseline.entries, realizationRules: [rule]
        )
        let withParadigm = try WordStructure.withRealizationRules(
            grammar: baseline.grammar, entries: entries, realizationRules: [rule]
        )
        let withException = try WordStructure.withRealizationExceptions(
            grammar: baseline.grammar, entries: entries, realizationRules: [rule], realizationExceptions: [
                .init(id: "additional-plural", entryID: paradigm.id, cellID: "plural", formID: "plural",
                      ruleID: rule.id, effect: .additional)
            ]
        )
        let cases = [
            (withRule, ["realizationRules"]),
            (withParadigm, ["entries", "0", "paradigm"]),
            (withException, ["realizationExceptions"])
        ]
        try cases.forEach { words, field in
            let linked = try words.replacingDerivations([link])
            let entry = try configurationEntry(in: language, words: linked)
            assertInvalidField(in: language.id, at: ["description", "words"] + field) {
                _ = try JSONEncoder().encode(entry)
            }
        }
    }

    func testMixedFileRejectsDerivationsSuppliedThroughClausesBeforeReplacingDestination() throws {
        let first = try LanguageConfiguration.Entry(language: language(id: "first-variety"), familyName: "family")
        let language = try language(id: "clause-variety")
        let words = try version25Words(in: language)
        let baselineClauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let baseline = try LanguageConfiguration.Entry(
            language: language, description: .init(language: language, clauses: baselineClauses), familyName: "family"
        )
        let linkedClauses = try ClauseStructure(
            words: words.replacingDerivations([link]), relationIDs: [], roleIDs: []
        )
        let linked = try LanguageConfiguration.Entry(
            language: language, description: .init(language: language, clauses: linkedClauses), familyName: "family"
        )
        let configuration = try LanguageConfiguration(entries: [first, linked])
        XCTAssertEqual(linked.description?.words?.derivations, [link])

        try withDirectory { directory in
            let destination = directory.appendingPathComponent("mixed.json")
            let original = try saveVersion25([first, baseline], to: destination)
            assertInvalidField(in: language.id, at: ["data", "1", "description", "words", "derivations"]) {
                try configuration.save(to: destination)
            }
            XCTAssertEqual(try Data(contentsOf: destination), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [first, baseline])
        }
    }

    func testSingleFileRejectsDerivationsAndRemovingThemRestoresVersion25Bytes() throws {
        let language = try language(id: "single-variety")
        let words = try version25Words(in: language)
        let baseline = try configurationEntry(in: language, words: words)
        let linked = try words.replacingDerivations([link])
        let blocked = try LanguageConfiguration(entries: [configurationEntry(in: language, words: linked)])

        try withDirectory { directory in
            let destination = directory.appendingPathComponent("single.json")
            let original = try saveVersion25([baseline], to: destination)
            assertInvalidField(in: language.id, at: ["data", "description", "words", "derivations"]) {
                try blocked.save(to: destination)
            }
            XCTAssertEqual(try Data(contentsOf: destination), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [baseline])

            let cleared = try linked.replacingDerivations([])
            let restored = try configurationEntry(in: language, words: cleared)
            XCTAssertEqual(try saveVersion25([restored], to: destination), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [baseline])
            XCTAssertEqual(linked.derivations, [link])
        }
    }
}

private extension DerivationSaveProtectionTests {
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

    func configurationEntry(in language: Language, words: WordStructure) throws -> LanguageConfiguration.Entry {
        try .init(language: language, description: .init(language: language, words: words))
    }

    func language(id: String) throws -> Language {
        let quality = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "i", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        return try Language(id: id, name: id, phonology: Phonology(phonemes: [vowel.id: vowel]))
    }

    var link: WordStructure.Derivation { .init(baseEntryID: "base", derivedEntryID: "derived") }

    func saveVersion25(_ entries: [LanguageConfiguration.Entry], to destination: URL) throws -> Data {
        try LanguageConfiguration(entries: entries).save(to: destination)
        let bytes = try Data(contentsOf: destination)
        XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, 25)
        return bytes
    }

    func version25Words(in language: Language) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [])
        let entries = [link.baseEntryID, link.derivedEntryID].map { WordEntry(id: $0, senses: [], forms: []) }
        return try WordStructure.withFeatureRules(
            grammar: grammar, entries: entries, featureRules: [.init(id: "plural-use", require: "number", allowedValues: ["pl"])]
        )
    }

    func withDirectory(_ body: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try body(directory)
    }
}
