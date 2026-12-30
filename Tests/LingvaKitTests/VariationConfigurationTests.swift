import Foundation
import LingvaKit
import XCTest

final class VariationConfigurationTests: XCTestCase {
    func testBareCodingPreservesCollidingLiteralTargetIDs() throws {
        let first = try AllophonicVariation(conditions: [], outputs: [Phone("p"), Phone("p̚")])
        let second = try AllophonicVariation(conditions: [.atWordEdge(.start)], outputs: [Phone("t"), Phone("tʰ")])
        let inventory = ["p_id": PhonemeFixture.consonant(id: "p_id"), "pId": PhonemeFixture.consonant(id: "pId")]
        let phonology = try Phonology(phonemes: inventory, variationRules: ["p_id": [first], "pId": [second]])
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let bytes = try encoder.encode(phonology)
        XCTAssertEqual(try decoder.decode(Phonology.self, from: bytes), phonology)

        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        object.removeValue(forKey: "sequence_rules")
        XCTAssertThrowsError(try decoder.decode(Phonology.self, from: JSONSerialization.data(withJSONObject: object)))
    }

    func testEffectiveRuleSetAllowsVariationWithoutFixedRulesAndPreservesElsewhere() throws {
        let rule = try variation()
        let rules = try AllophonicRuleSet(elsewhere: Phone("pʰ"), rules: [], variations: [rule])
        let phonology = try Phonology(allophonicRules: ["p": rules], phonemes: ["p": PhonemeFixture.consonant(id: "p")])
        XCTAssertEqual(phonology.variationRules, ["p": [rule]])
        XCTAssertTrue(phonology.phonemeRules.isEmpty)
        XCTAssertEqual(phonology.allophonicRules["p"], rules)
        XCTAssertEqual(try JSONDecoder().decode(AllophonicRuleSet.self, from: JSONEncoder().encode(rules)), rules)
        XCTAssertThrowsError(try AllophonicRuleSet(elsewhere: Phone("p"), rules: [], variations: []))
        try [Set<Phone>(), [Phone("p")]].forEach { outputs in
            XCTAssertThrowsError(try AllophonicVariation(conditions: [], outputs: outputs))
        }
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .set(.quantity(.long)))])
        XCTAssertThrowsError(try Phonology(phonemes: phonology.phonemes, surfaceProfiles: ["p": profile], variationRules: phonology.variationRules))
    }

    func testInMemoryReferencesUseTheCanonicalRuleAndConditionLocation() throws {
        let target = "p_id"
        let inventory = [target: PhonemeFixture.consonant(id: target), "i": PhonemeFixture.vowel(id: "i")]
        let valid = try AllophonicVariation(conditions: [], outputs: [Phone("a"), Phone("e")])
        let adjacent = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let expected = [target, "1", "conditions", "1", "matches", "value"]
        try [Phoneme.Match.id("ghost"), .memberOf("ghost")].forEach { match in
            let invalid = try AllophonicVariation(conditions: [.atWordEdge(.start), .neighbour(adjacent, matches: match)],
                                                  outputs: [Phone("p"), Phone("pʰ")])
            XCTAssertThrowsError(try Phonology(phonemes: inventory, variationRules: ["i": [valid], target: [invalid, valid]])) { error in
                guard case let .invalidField(id, path, reason) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
                XCTAssertNil(id)
                XCTAssertEqual(path, ["variationRules"] + expected)
                XCTAssertTrue(reason.contains("ghost"))
            }

            let serialized = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode([valid, invalid])) as? [Object])
            try check(path: expected, groups: [target: serialized], targetID: target)
            try check(path: [target, "0", "conditions", "1", "matches", "value"], groups: [target: Array(serialized.reversed())],
                      targetID: target)
        }
    }

    func testMixedVarietiesRoundTripAndSaveAtTheirOwnMinimumVersions() throws {
        let fixed = AllophonicRule(conditions: [], output: Phone("p"))
        let old = try Phonology(phonemeRules: ["p": [fixed]], phonemes: ["p": PhonemeFixture.consonant(id: "p")])
        let new = try Phonology(elsewherePhones: ["p": Phone("pʰ")], phonemes: old.phonemes, variationRules: ["p": [variation()]])
        let languages = [Language(id: "old", name: "Old", phonology: old), Language(id: "new", name: "New", phonology: new)]
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try LanguageConfiguration(languages: languages).save(to: file)
        let bytes = try Data(contentsOf: file)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        XCTAssertEqual(document["schemaVersion"] as? Int, 14)
        let entries = try XCTUnwrap(document["data"] as? [Object])
        let older = try XCTUnwrap(entries[0]["phonology"] as? Object)
        XCTAssertEqual((older["variationRules"] as? Object)?.count, 0)
        let loaded = try LanguageConfiguration.load(from: file)
        XCTAssertEqual(loaded.languages, languages)
        try loaded.save(to: file)
        XCTAssertEqual(try Data(contentsOf: file), bytes)
        try loaded.languages[0].save(to: file)
        let downlevel = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Object)
        XCTAssertEqual(downlevel["schemaVersion"] as? Int, 3)
    }

    func testVariationDeclarationErrorsPreserveAuthoredPaths() throws {
        let valid: Object = ["conditions": [], "outputs": [["id": "p"], ["id": "p̚"]]]
        try check(path: ["absent"], groups: ["absent": [valid]])
        try check(path: ["p"], groups: ["p": []])
        try check(path: ["p", "1"], groups: ["p": [valid, valid]])
        try check(path: ["p", "0", "outputs"], groups: ["p": [["conditions": [], "outputs": [["id": "p"]]]]])
        try check(path: ["p", "0", "outputs", "1"], groups: ["p": [["conditions": [], "outputs": [["id": "p"], ["id": "p"]]]]])
        try check(path: ["p", "0", "outputs", "1", "id"], groups: ["p": [["conditions": [], "outputs": [["id": "p"], ["id": "[p̚]"]]]]])
        let edge = ["kind": "atWordEdge", "edge": "end"]
        try check(path: ["p", "0", "conditions", "1"], groups: ["p": [valid.merging(["conditions": [edge, edge]]) { _, new in new }]])
        try ["id", "memberOf"].forEach { kind in
            let unknown: Object = ["kind": "neighbour", "neighbour": ["direction": "previous", "domain": "sameSyllable"],
                                   "matches": ["kind": kind, "value": "absent"]]
            try check(path: ["p", "0", "conditions", "0", "matches", "value"],
                      groups: ["p": [valid.merging(["conditions": [unknown]]) { _, new in new }]])
        }
        try check(path: ["p", "0", "typo"], groups: ["p": [valid.merging(["typo": 0]) { _, new in new }]])
    }

    func testVersionGateRejectsMissingNullAndPrematureVariationRules() throws {
        try check(path: [], groups: nil)
        try check(path: [], groups: NSNull())
        try check(path: [], groups: Object(), version: 13)

        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let old = try Phonology(allophonicRules: ["p": .init(rules: [.init(conditions: [], output: Phone("p"))])],
                                phonemes: ["p": PhonemeFixture.consonant(id: "p")])
        try Language(id: "old", name: "Old", phonology: old).save(to: file)
        var record = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Object)
        var language = try XCTUnwrap(record["data"] as? Object)
        var phonology = try XCTUnwrap(language["phonology"] as? Object)
        var groups = try XCTUnwrap(phonology["allophonicRules"] as? [String: Object])
        groups["p"]?["variations"] = []
        phonology["allophonicRules"] = groups
        language["phonology"] = phonology
        record["data"] = language
        try JSONSerialization.data(withJSONObject: record).write(to: file)
        XCTAssertThrowsError(try Language.load(from: file)) { error in
            guard case let .invalidField(_, path, _) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
            XCTAssertEqual(path, ["data", "phonology", "allophonicRules", "p", "variations"])
        }
    }
}

private extension VariationConfigurationTests {
    typealias Object = [String: Any]

    func check(path: [String], groups: Any?, targetID: String = "p", version: Int = 14, line: UInt = #line) throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let phonology = try Phonology(phonemes: [targetID: PhonemeFixture.consonant(id: targetID)], variationRules: [targetID: [variation()]])
        try Language(id: "example", name: "Example", phonology: phonology).save(to: file)
        var document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Object)
        var language = try XCTUnwrap(document["data"] as? Object)
        var fields = try XCTUnwrap(language["phonology"] as? Object)
        fields["variationRules"] = groups
        document["schemaVersion"] = version
        language["phonology"] = fields
        document["data"] = language
        try JSONSerialization.data(withJSONObject: document).write(to: file)
        XCTAssertThrowsError(try Language.load(from: file), line: line) { error in
            guard case let .invalidField(id, actual, reason) = error as? LanguageConfigurationError else {
                return XCTFail("\(error)", line: line)
            }
            XCTAssertEqual(id, "example", line: line)
            XCTAssertEqual(actual, ["data", "phonology", "variationRules"] + path, reason, line: line)
        }
    }

    func variation() throws -> AllophonicVariation {
        try AllophonicVariation(conditions: [.atWordEdge(.end)], outputs: [Phone("p"), Phone("p̚")])
    }
}
