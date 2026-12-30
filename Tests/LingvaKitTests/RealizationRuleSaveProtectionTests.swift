import Foundation
import LingvaKit
import XCTest

final class RealizationRuleSaveProtectionTests: XCTestCase {
    func testBareEntryRoundTripsRulesWithoutReadingsOrParadigms() throws {
        let language = try language(id: "bare-rules")
        let description = try LanguageDescription(language: language, words: ruleWords(in: language))
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let encoded = try JSONEncoder().encode(entry)

        XCTAssertEqual(try JSONDecoder().decode(LanguageConfiguration.Entry.self, from: encoded), entry)
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry)), entry)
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
            let original = try save([baseline], version: 25, to: baselineURL)
            XCTAssertEqual(try save([compatible], version: 25, to: compatibleURL), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: compatibleURL).entries, [baseline])
        }
    }

    func testMalformedRulesInCollectionReportExactFieldAndVariety() throws {
        let baseline = try version25Entry(id: "first-variety")
        let language = try language(id: "second-variety")
        let description = try LanguageDescription(language: language, words: ruleWords(in: language))
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        try withDirectory { directory in
            let destination = directory.appendingPathComponent("valid.json")
            let original = try save([baseline, entry], version: 26, to: destination)
            let cases: [(index: Int, path: [String], set: (inout [String: Any]) -> Void)] = [
                (0, ["expected", "phonemeIDs", "1"], {
                    $0["expected"] = ["kind": "overt", "phonemeIDs": ["i", "absent"], "morphemeID": "marker"]
                }),
                (0, ["entryIDs", "1"], { $0["entryIDs"] = ["noun", "noun"] }),
                (0, ["entryIDs", "1"], { $0["entryIDs"] = ["noun", "absent-entry"] }),
                (1, ["expected", "phonemeIDs"], { $0["expected"] = ["kind": "zero", "phonemeIDs": NSNull()] }),
                (1, ["expected", "morphemeID"], { $0["expected"] = ["kind": "zero", "morphemeID": "marker"] })
            ]

            try cases.enumerated().forEach { offset, test in
                var root = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
                var entries = try XCTUnwrap(root["data"] as? [[String: Any]])
                var description = try XCTUnwrap(entries[1]["description"] as? [String: Any])
                var words = try XCTUnwrap(description["words"] as? [String: Any])
                var rules = try XCTUnwrap(words["realizationRules"] as? [[String: Any]])
                test.set(&rules[test.index])
                words["realizationRules"] = rules
                description["words"] = words
                entries[1]["description"] = description
                root["data"] = entries
                let malformed = directory.appendingPathComponent("malformed-\(offset).json")
                try JSONSerialization.data(withJSONObject: root).write(to: malformed)
                let field = ["data", "1", "description", "words", "realizationRules", String(test.index)] + test.path
                XCTAssertThrowsError(try LanguageConfiguration.load(from: malformed)) { error in
                    switch error {
                    case let LanguageConfigurationError.invalidField(languageID, actualPath, _):
                        XCTAssertEqual(languageID, language.id)
                        XCTAssertEqual(actualPath, field)
                    default:
                        XCTFail("Expected invalidField at \(field), got \(error)")
                    }
                }
            }

            XCTAssertEqual(try Data(contentsOf: destination), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [baseline, entry])
        }
    }

    func testMixedFileRoundTripsRulesSuppliedThroughClauses() throws {
        let baseline = try version25Entry(id: "saved-grammar")
        let language = try language(id: "clause-rules")
        let clauses = try ClauseStructure(words: ruleWords(in: language), relationIDs: [], roleIDs: [])
        let description = try LanguageDescription(language: language, clauses: clauses)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        try withDirectory { directory in
            let destination = directory.appendingPathComponent("mixed.json")
            let bytes = try save([baseline, entry], version: 26, to: destination)
            let reopened = try LanguageConfiguration.load(from: destination)

            XCTAssertEqual(reopened.entries, [baseline, entry])
            XCTAssertEqual(reopened.entries[1].description?.clauses?.words.realizationRules, clauses.words.realizationRules)
            XCTAssertEqual(try save(reopened.entries, version: 26, to: destination), bytes)
        }
    }
}

private extension RealizationRuleSaveProtectionTests {
    struct Header: Decodable {
        let schemaVersion: Int
    }

    func language(id: String) throws -> Language {
        let quality = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "i", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        return try Language(id: id, name: id, phonology: Phonology(phonemes: [vowel.id: vowel]))
    }

    func ruleWords(in language: Language) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [.init(id: "marker")])
        return try WordStructure.withRealizationRules(
            grammar: grammar, entries: [.init(id: "noun", senses: [], forms: [])],
            realizationRules: [
                .init(id: "plural-marker", category: "number", value: "pl", entryIDs: ["noun"],
                      expected: .overt(phonemeIDs: ["i", "i"], morphemeID: "marker")),
                .init(id: "zero-marker", category: "number", value: "pl", expected: .zero)
            ]
        )
    }

    func save(_ entries: [LanguageConfiguration.Entry], version: Int, to destination: URL) throws -> Data {
        try LanguageConfiguration(entries: entries).save(to: destination)
        let bytes = try Data(contentsOf: destination)
        XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, version)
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
