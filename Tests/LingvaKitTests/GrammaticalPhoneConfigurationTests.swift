import Foundation
import LingvaKit
import XCTest

final class GrammaticalPhoneConfigurationTests: XCTestCase {
    func testGrammaticalRulesRoundTripAtVersionsSeventeenAndEighteen() throws {
        let rule = GrammaticalPhoneRule(id: "007", output: Phone("g"), precedingMorphemeID: "ei_his", target: .id("k"))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let cases: [(Int, PrimaryStressRule?)] = [(17, nil), (18, .fixed(edge: .end, offset: 1))]
        try cases.forEach { version, stressRule in
            let language = try language(rules: [rule], stressRule: stressRule)
            try language.save(to: url)
            let bytes = try Data(contentsOf: url)
            typealias Object = [String: Any]
            var file = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
            XCTAssertEqual(file["schemaVersion"] as? Int, version)
            let reopened = try Language.load(from: url)
            XCTAssertEqual(reopened, language)
            XCTAssertEqual(reopened.phonology.grammaticalRules, [rule])
            try reopened.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
            XCTAssertEqual(try decoder.decode(Language.self, from: encoder.encode(language)), language)

            var data = try XCTUnwrap(file["data"] as? Object)
            var profile = try XCTUnwrap(data["phonology"] as? Object)
            var rules = try XCTUnwrap(profile["grammaticalRules"] as? [Object])
            XCTAssertEqual(rules[0]["precedingMorphemeID"] as? String, "ei_his")
            rules[0]["precedingMorphemeId"] = rules[0].removeValue(forKey: "precedingMorphemeID")
            profile["grammaticalRules"] = rules
            data["phonology"] = profile
            file["data"] = data
            try JSONSerialization.data(withJSONObject: file).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                guard case let LanguageConfigurationError.invalidField(id, path, _) = error else {
                    return XCTFail("Unexpected error: \(error)")
                }
                XCTAssertEqual(id, "test")
                XCTAssertEqual(path, ["data", "phonology", "grammaticalRules", "0", "precedingMorphemeId"])
            }
        }
    }

    func testInvalidGrammaticalRuleReferencesAndSchemaGuardsIdentifyTheirFields() throws {
        let rule = GrammaticalPhoneRule(id: "valid", output: Phone("g"), precedingMorphemeID: "his", target: .id("k"))
        let reference = GrammaticalPhoneRule(id: "bad", output: rule.output, precedingMorphemeID: "her", target: .memberOf("missing"))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language(rules: [rule]).save(to: url)
        typealias Object = [String: Any]
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        let data = try XCTUnwrap(file["data"] as? Object)
        let model = try XCTUnwrap(data["phonology"] as? Object)
        let invalid: [(Int, Any?, [String])] = try [
            (17, JSONSerialization.jsonObject(with: JSONEncoder().encode([rule, reference])), ["1", "target", "value"]),
            (17, JSONSerialization.jsonObject(with: JSONEncoder().encode([rule, rule])), ["1", "id"]),
            (17, nil, []),
            (16, model["grammaticalRules"], [])
        ]
        try invalid.forEach { version, rules, tail in
            var profile = model
            profile["grammaticalRules"] = rules
            var entry = data
            entry["phonology"] = profile
            var document = file
            document["schemaVersion"] = version
            document["data"] = entry
            try JSONSerialization.data(withJSONObject: document).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                guard case let LanguageConfigurationError.invalidField(id, path, _) = error else {
                    return XCTFail("Unexpected error: \(error)")
                }
                XCTAssertEqual(id, "test")
                XCTAssertEqual(path, ["data", "phonology", "grammaticalRules"] + tail)
            }
        }
    }

    func testStandaloneGrammaticalRuleAcceptsSnakeCaseAndRejectsConflictingSpellings() throws {
        let rule = GrammaticalPhoneRule(id: "standalone", output: Phone("g"), precedingMorphemeID: "his", target: .id("k"))
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let encoded = try encoder.encode(rule)
        XCTAssertEqual(try decoder.decode(GrammaticalPhoneRule.self, from: encoded), rule)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object["precedingMorphemeID"] = "her"
        XCTAssertThrowsError(try decoder.decode(GrammaticalPhoneRule.self, from: JSONSerialization.data(withJSONObject: object))) { error in
            guard case DecodingError.dataCorrupted(let context) = error else { return XCTFail("Unexpected error: \(error)") }
            XCTAssertEqual(context.codingPath.map(\.stringValue), ["precedingMorphemeId"])
        }
    }
}

private extension GrammaticalPhoneConfigurationTests {
    func language(rules: [GrammaticalPhoneRule], stressRule: PrimaryStressRule? = nil) throws -> Language {
        let phonology = try Phonology(phonemes: ["k": PhonemeFixture.consonant(id: "k")],
                                      primaryStressRule: stressRule, grammaticalRules: rules)
        return Language(id: "test", name: "Test", phonology: phonology)
    }
}
