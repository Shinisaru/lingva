import Foundation
import LingvaKit
import XCTest

final class GeneralStressConfigurationTests: XCTestCase {
    func testInvalidInMemoryStressDeclarationIdentifiesTheField() throws {
        let cases: [(PrimaryStressRule, [String])] = [
            (.fixed(edge: .start, offset: -1), ["offset"]),
            (.weightSensitive(edge: .end, window: 0, fallbackOffset: 0, weight: .longVowel), ["window"]),
            (.weightSensitive(edge: .end, window: 2, fallbackOffset: 2, weight: .longVowel), ["fallbackOffset"]),
            (.weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: .matchingCoda([.memberOf("missing")])),
             ["weight", "codas", "0", "value"]),
            (.weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: .matchingCoda([.id("missing")])),
             ["weight", "codas", "0", "value"]),
            (.weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: .matchingCoda([])),
             ["weight", "codas"])
        ]
        try cases.forEach { rule, path in
            XCTAssertThrowsError(try Phonology(phonemes: inventory, primaryStressRule: rule)) { error in
                guard case let .invalidField(languageID, actual, _) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
                XCTAssertNil(languageID)
                XCTAssertEqual(actual, ["primaryStressRule"] + path)
            }
        }
        let rule = PrimaryStressRule.weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: .longVowel)
        XCTAssertThrowsError(try Phonology(phonemes: inventory, primaryStressRule: rule, weightCriterion: .longVowel)) { error in
            guard case let .invalidField(_, actual, _) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
            XCTAssertEqual(actual, ["weightCriterion"])
        }
        XCTAssertThrowsError(try Phonology(phonemes: inventory, alternatingSecondaryStress: true)) { error in
            guard case let .invalidField(_, actual, _) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
            XCTAssertEqual(actual, ["alternatingSecondaryStress"])
        }
    }

    func testNewStressFieldsRequireVersionEighteenAndRejectInvalidInput() throws {
        let url = makeURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let rule = PrimaryStressRule.weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: .longVowelOrMatchingCoda([.id("n")]))
        let variety = Language(id: "prosody", name: "Prosody", phonology: try Phonology(phonemes: inventory, primaryStressRule: rule))
        try variety.save(to: url)
        let file = try document(at: url)
        let entry = try XCTUnwrap(file["data"] as? JSON)
        let base = try XCTUnwrap(entry["phonology"] as? JSON)
        let stressRule = try XCTUnwrap(base["primaryStressRule"] as? JSON)
        let weight = try XCTUnwrap(stressRule["weight"] as? JSON)

        func check(
            _ replacement: Any, path: [String], version: Int = 18, removeSecondary: Bool = false, line: UInt = #line
        ) throws {
            var profile = base
            profile["primaryStressRule"] = replacement
            if removeSecondary { profile.removeValue(forKey: "alternatingSecondaryStress") }
            var changed = file
            changed["schemaVersion"] = version
            changed["data"] = entry.merging(["phonology": profile]) { _, new in new }
            try JSONSerialization.data(withJSONObject: changed).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url), line: line) { error in
                guard case let .invalidField(id, actual, _) = error as? LanguageConfigurationError else {
                    return XCTFail("\(error)", line: line)
                }
                XCTAssertEqual(id, variety.id, line: line)
                XCTAssertEqual(actual, ["data", "phonology"] + path, line: line)
            }
        }

        try check(stressRule, path: ["alternatingSecondaryStress"], version: 17)
        try check(stressRule, path: ["primaryStressRule", "kind"], version: 17, removeSecondary: true)
        try check(stressRule, path: ["alternatingSecondaryStress"], removeSecondary: true)
        try check(stressRule.merging(["window": 0]) { _, new in new }, path: ["primaryStressRule", "window"])
        try check(stressRule.merging(["fallbackOffset": 2]) { _, new in new }, path: ["primaryStressRule", "fallbackOffset"])
        let coda = ["kind": "id", "value": "n"]
        let unknownCoda = weight.merging(["codas": [["kind": "id", "value": "zzz"], coda]]) { _, new in new }
        try check(stressRule.merging(["weight": unknownCoda]) { _, new in new }, path: ["primaryStressRule", "weight", "codas", "0", "value"])
        let repeatedCoda = weight.merging(["codas": [coda, coda]]) { _, new in new }
        try check(stressRule.merging(["weight": repeatedCoda]) { _, new in new }, path: ["primaryStressRule", "weight", "codas", "1"])
        try check(["kind": "initial", "offset": 1], path: ["primaryStressRule", "offset"])
    }

    func testStandaloneStressEncodingRejectsInvalidFields() throws {
        let encoder = JSONEncoder()
        let invalidRules: [(PrimaryStressRule, [String])] = [
            (.fixed(edge: .start, offset: -1), ["offset"]),
            (.weightSensitive(edge: .end, window: 0, fallbackOffset: 0, weight: .longVowel), ["window"]),
            (.weightSensitive(edge: .end, window: 2, fallbackOffset: 2, weight: .longVowel), ["fallbackOffset"]),
            (.weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: .matchingCoda([])), ["weight", "codas"])
        ]
        try invalidRules.forEach { rule, path in
            XCTAssertThrowsError(try encoder.encode(rule)) { error in
                guard case let EncodingError.invalidValue(_, context) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(context.codingPath.map(\.stringValue), path)
            }
        }
        try [PrimaryStressRule.Weight.matchingCoda([]), .longVowelOrMatchingCoda([])].forEach { weight in
            XCTAssertThrowsError(try encoder.encode(weight)) { error in
                guard case let EncodingError.invalidValue(_, context) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(context.codingPath.map(\.stringValue), ["codas"])
            }
        }

        let validWeight = PrimaryStressRule.Weight.matchingCoda([.id("n")])
        let validRule = PrimaryStressRule.weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: validWeight)
        let decoder = JSONDecoder()
        XCTAssertEqual(try decoder.decode(PrimaryStressRule.Weight.self, from: encoder.encode(validWeight)), validWeight)
        XCTAssertEqual(try decoder.decode(PrimaryStressRule.self, from: encoder.encode(validRule)), validRule)
    }

    func testVersionEighteenRoundTripsAndEarlierProfilesRetainTheirMinimumVersion() throws {
        let url = makeURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let plain = Language(id: "legacy", name: "Legacy",
                             phonology: try Phonology(phonemes: inventory, primaryStressRule: .initialIfHeavyOtherwiseSecond(allowFinal: false),
                                                     weightCriterion: .longVowelOrCoda))
        let weighted = Language(id: "window", name: "Window", phonology: try Phonology(
            phonemes: inventory, primaryStressRule: .weightSensitive(edge: .start, window: 3, fallbackOffset: 2, weight: .longVowel)
        ))
        let rhythmic = Language(id: "rhythm", name: "Rhythm", phonology: try Phonology(
            phonemes: inventory, primaryStressRule: .fixed(edge: .end, offset: 1), alternatingSecondaryStress: true
        ))
        try LanguageConfiguration(languages: [plain, weighted, rhythmic]).save(to: url)
        let saved = try document(at: url)
        XCTAssertEqual(saved["schemaVersion"] as? Int, 18)
        let records = try XCTUnwrap(saved["data"] as? [JSON])
        let first = try XCTUnwrap(records[0]["phonology"] as? JSON)
        XCTAssertEqual(first["alternatingSecondaryStress"] as? Bool, false)
        XCTAssertEqual(first["weightCriterion"] as? String, "longVowelOrCoda")
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.languages, [plain, weighted, rhythmic])
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode(Language.self, from: encoder.encode(weighted)), weighted)

        let singleton = try Syllable(nucleus: ["a"], stress: .unannotated)
        let restored = reopened.languages[2].phonology
        let result = try restored.assigningStress(to: Array(repeating: singleton, count: 4), lexicalStress: .replace)
        XCTAssertEqual(result.map(\.stress), [.secondary, .unstressed, .primary, .unstressed])
        try plain.save(to: url)
        XCTAssertEqual(try document(at: url)["schemaVersion"] as? Int, 8)
        XCTAssertEqual(try Language.load(from: url), plain)
    }
}

private extension GeneralStressConfigurationTests {
    typealias JSON = [String: Any]

    var inventory: [Phoneme.ID: Phoneme] {
        ["a": PhonemeFixture.vowel(id: "a"), "n": PhonemeFixture.consonant(id: "n")]
    }

    func document(at url: URL) throws -> JSON {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? JSON)
    }

    func makeURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }
}
