import Foundation
import LingvaKit
import XCTest

final class ProcessConfigurationTests: XCTestCase {
    func testMixedVarietiesPreserveStageOrderAndRulesOnReopening() throws {
        let staged = try makePhonology()
        let legacy = try Phonology(phonemes: staged.phonemes, surfaceProfiles: [
            "v_a": SurfaceProfile(rules: [.init(conditions: [], operation: .set(.quantity(.long)))])
        ])
        let languages = [
            Language(id: "old", name: "Local rules", phonology: legacy),
            Language(id: "staged", name: "Ordered rules", phonology: staged)
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try languages[0].save(to: url)
        XCTAssertEqual(try readFile(url)["schemaVersion"] as? Int, 11)
        try LanguageConfiguration(languages: languages).save(to: url)
        let bytes = try Data(contentsOf: url)
        let document = try readFile(url)
        XCTAssertEqual(document["schemaVersion"] as? Int, 12)
        let entries = try XCTUnwrap(document["data"] as? [Object])
        let oldPhonology = try XCTUnwrap(entries[0]["phonology"] as? Object)
        XCTAssertEqual(oldPhonology["processStages"] as? [String], [])
        let restored = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(restored.languages, languages)
        XCTAssertEqual(restored.languages[1].phonology.processStages.map(\.id), ["s_id", "sId"])
        try restored.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testDirectSnakeCaseCodingKeepsCollidingTargetAndStageIDsDistinct() throws {
        let phonology = try makePhonology()
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try decoder.decode(Phonology.self, from: encoder.encode(phonology))
        XCTAssertEqual(decoded, phonology)
        XCTAssertEqual(decoded.surfaceProfiles["v_a"]?.rules.first?.stageID, "sId")
        XCTAssertEqual(decoded.surfaceProfiles["vA"]?.rules.first?.stageID, "s_id")
    }

    func testTriggerAloneSelectsVersionTwelveAndOlderFilesRejectEachNewField() throws {
        let local = try makePhonology()
        let search = try XCTUnwrap(local.surfaceProfiles["v_a"]?.rules.first?.trigger)
        let rule = AllophonicRule.FeatureChange(conditions: [], trigger: search, operation: .copyFromTrigger(.nasality))
        let phonology = try Phonology(phonemes: local.phonemes, surfaceProfiles: ["v_a": SurfaceProfile(rules: [rule])])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Language(id: "only", name: "Nonlocal search", phonology: phonology).save(to: url)
        XCTAssertEqual(try readFile(url)["schemaVersion"] as? Int, 12)
        XCTAssertEqual(try Language.load(from: url).phonology, phonology)

        let operation = ["kind": "copyFromTrigger", "feature": "nasality"]
        let set: Object = ["kind": "set", "value": ["kind": "nasality", "value": "oral"]]
        let changes: [(Object, [String])] = [
            (["conditions": [], "operation": set, "stage": "s_id"], ["stage"]),
            (["conditions": [], "operation": set, "trigger": [:]], ["trigger"]),
            (["conditions": [], "operation": operation], ["operation", "kind"])
        ]
        try changes.forEach { rule, path in
            try checkError(at: ["surfaceProfiles", "v_a", "rules", "0"] + path, version: 11) { fields in
                fields.removeValue(forKey: "processStages")
                fields["surfaceProfiles"] = ["v_a": ["rules": [rule], "overrides": []]]
            }
        }
    }

    func testSwiftConstructionLocatesInvalidStagesSearchesAndMissingTriggers() throws {
        let base = try makePhonology()
        let stage = ProcessStage(id: "one", input: .underlying)
        func check(_ path: [String], line: UInt = #line, build: () throws -> Phonology) {
            XCTAssertThrowsError(try build(), line: line) { error in
                switch error as? LanguageConfigurationError {
                case let .invalidField(id, actual, reason):
                    XCTAssertNil(id, line: line)
                    XCTAssertEqual(actual, path, reason, line: line)
                default: XCTFail("Expected a located construction error, got \(error)", line: line)
                }
            }
        }
        check(["processStages", "1", "id"]) {
            try Phonology(phonemes: base.phonemes, surfaceProfiles: [:], processStages: [stage, stage])
        }
        let search = SegmentSearch(direction: .next, domain: .sameSyllable, eligible: .feature(.isVowel),
                                   transparent: [], blockers: [.memberOf("missing")])
        let unknownClass = AllophonicRule.FeatureChange(conditions: [], trigger: search, operation: .set(.quantity(.long)))
        let unknownStage = AllophonicRule.FeatureChange(conditions: [], stageID: "missing", operation: .set(.quantity(.long)))
        let invalid: [(AllophonicRule.FeatureChange, [String])] = [(unknownClass, ["trigger", "blockers", "0", "value"]), (unknownStage, ["stage"])]
        try invalid.forEach { rule, path in
            let profile = try SurfaceProfile(rules: [rule])
            check(["surfaceProfiles", "v_a", "rules", "0"] + path) {
                try Phonology(phonemes: base.phonemes, surfaceProfiles: ["v_a": profile], processStages: [stage])
            }
        }
        XCTAssertThrowsError(try SurfaceProfile(rules: [.init(conditions: [], operation: .copyFromTrigger(.nasality))]))
    }

    func testLoaderLocatesInvalidStageDeclarationsAndReferences() throws {
        try checkError(at: ["processStages", "2", "id"]) { fields in
            var stages = try XCTUnwrap(fields["processStages"] as? [Object])
            stages.append(try XCTUnwrap(stages.first))
            fields["processStages"] = stages
        }
        try checkError(at: ["processStages", "0", "input"]) {
            $0["processStages"] = [["id": "s_id", "input": "surface"]]
        }
        try checkError(at: ["processStages"]) { $0.removeValue(forKey: "processStages") }
        try checkError(at: ["processStages"], version: 11) { _ in }
        try checkRuleError(at: ["stage"]) { $0["stage"] = "other" }
    }

    func testLoaderPreservesAuthoredSearchMatcherIndicesAndGuardsTheOperation() throws {
        try checkRuleError(at: ["trigger", "eligible", "value"]) { rule in
            var trigger = try XCTUnwrap(rule["trigger"] as? Object)
            trigger["eligible"] = ["kind": "memberOf", "value": "missing"]
            rule["trigger"] = trigger
        }
        try ["blockers", "transparent"].forEach { key in
            try checkRuleError(at: ["trigger", key, "1", "value"]) { rule in
                var trigger = try XCTUnwrap(rule["trigger"] as? Object)
                trigger[key] = [["kind": "id", "value": "vA"], ["kind": "id", "value": "absent"]]
                rule["trigger"] = trigger
            }
            try checkRuleError(at: ["trigger", key, "1"]) { rule in
                var trigger = try XCTUnwrap(rule["trigger"] as? Object)
                let match = ["kind": "id", "value": "vA"]
                trigger[key] = [match, match]
                rule["trigger"] = trigger
            }
        }
        try checkRuleError(at: ["operation", "from"]) { rule in
            var operation = try XCTUnwrap(rule["operation"] as? Object)
            operation["from"] = ["direction": "next", "domain": "sameSyllable"]
            rule["operation"] = operation
        }
        try checkRuleError(at: ["trigger"]) { $0.removeValue(forKey: "trigger") }
    }
}

private extension ProcessConfigurationTests {
    typealias Object = [String: Any]

    func checkError(at path: [String], version: Int = 12, line: UInt = #line, _ edit: (inout Object) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Language(id: "staged", name: "Ordered rules", phonology: makePhonology()).save(to: url)
        var file = try readFile(url)
        var data = try XCTUnwrap(file["data"] as? Object)
        var phonology = try XCTUnwrap(data["phonology"] as? Object)
        try edit(&phonology)
        data["phonology"] = phonology
        file["data"] = data
        file["schemaVersion"] = version
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        XCTAssertThrowsError(try Language.load(from: url), line: line) { error in
            switch error as? LanguageConfigurationError {
            case let .invalidField(id, actual, reason):
                XCTAssertEqual(id, "staged", line: line)
                XCTAssertEqual(actual, ["data", "phonology"] + path, reason, line: line)
            default:
                XCTFail("Expected a located configuration error, got \(error)", line: line)
            }
        }
    }

    func checkRuleError(at path: [String], line: UInt = #line, _ edit: (inout Object) throws -> Void) throws {
        try checkError(at: ["surfaceProfiles", "v_a", "rules", "0"] + path, line: line) { phonology in
            var profiles = try XCTUnwrap(phonology["surfaceProfiles"] as? [String: Object])
            var profile = try XCTUnwrap(profiles["v_a"])
            var rules = try XCTUnwrap(profile["rules"] as? [Object])
            try edit(&rules[0])
            profile["rules"] = rules
            profiles["v_a"] = profile
            phonology["surfaceProfiles"] = profiles
        }
    }

    func makePhonology() throws -> Phonology {
        let inventory = ["v_a", "vA"].map(PhonemeFixture.vowel(id:))
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .feature(.isVowel),
                                   transparent: [.id("v_a")], blockers: [])
        let copy = AllophonicRule.FeatureChange(conditions: [], stageID: "sId", trigger: search, operation: .copyFromTrigger(.nasality))
        let set = AllophonicRule.FeatureChange(conditions: [], stageID: "s_id", operation: .set(.nasality(.nasal)))
        return try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }),
            surfaceProfiles: ["v_a": SurfaceProfile(rules: [copy]), "vA": SurfaceProfile(rules: [set])],
            processStages: [ProcessStage(id: "s_id", input: .underlying), ProcessStage(id: "sId", input: .previousStage)]
        )
    }

    func readFile(_ url: URL) throws -> Object {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
    }
}
