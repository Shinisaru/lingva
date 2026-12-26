import Foundation
import LingvaKit
import XCTest

final class SequenceConfigurationTests: XCTestCase {
    func testBareCodingPreservesLiteralIDsAndRequiresTheInheritedSchemaFields() throws {
        let phonology = try example()
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let saved = try encoder.encode(phonology)
        let restored = try decoder.decode(Phonology.self, from: saved)
        XCTAssertEqual(restored.sequenceRules, phonology.sequenceRules)
        XCTAssertEqual(restored, phonology)
        var record = try XCTUnwrap(JSONSerialization.jsonObject(with: saved) as? Object)
        record.removeValue(forKey: "process_stages")
        XCTAssertThrowsError(try decoder.decode(Phonology.self, from: JSONSerialization.data(withJSONObject: record)))
    }

    func testInvalidMaterialPlacementAndMorasIdentifyTheirLocalOffset() throws {
        let badRows: [(String, Object, [String])] = [
            ("material", ["kind": "input", "segment": 2], ["segment"]),
            ("material", ["kind": "phone", "phone": ["id": "p"], "sources": [1, 1]], ["sources", "1"]),
            ("material", ["kind": "phone", "phone": ["id": "p"], "sources": [-1]], ["sources", "0"]),
            ("placement", ["kind": "input", "segment": -1], ["segment"]),
            ("placement", ["kind": "inSyllable", "segment": 2, "constituent": "nucleus"], ["segment"]),
            ("placement", ["kind": "newSyllable", "group": -1, "constituent": "nucleus"], ["group"]),
            ("moras", ["kind": "inherit", "segment": -1], ["segment"]),
            ("moras", ["kind": "specified", "origins": [["kind": "input", "segment": 2, "mora": 0]]], ["origins", "0", "segment"]),
            ("moras", ["kind": "specified", "origins": [["kind": "input", "segment": 1, "mora": 3]]], ["origins", "0", "mora"]),
            ("moras", ["kind": "specified", "origins": [["kind": "new", "mora": 0]]], ["origins", "0", "mora"])
        ]
        try badRows.forEach { key, payload, path in
            try checkRule(at: ["output", "1", key] + path) { rule in
                var rows = try XCTUnwrap(rule["output"] as? [Object])
                rows[1][key] = payload
                rule["output"] = rows
            }
        }
        let invalid = SequenceRule.Output(material: .input(0), placement: .input(1), moras: .specified([]))
        XCTAssertThrowsError(try SequenceRule(id: "bad", pattern: [.feature(.isVowel)], output: [invalid])) { error in
            switch error as? LanguageConfigurationError {
            case let .invalidField(_, path, _): XCTAssertEqual(path, ["output", "0", "placement", "segment"])
            default: XCTFail("Expected a located construction error")
            }
        }
    }

    func testMixedVarietyCollectionPreservesOrderAndMinimumWritableVersion() throws {
        let newest = try example()
        let old = try Phonology(phonemes: newest.phonemes, surfaceProfiles: [:], processStages: [ProcessStage(id: "stage", input: .underlying)])
        let languages = [Language(id: "old", name: "Old", phonology: old), Language(id: "new", name: "New", phonology: newest)]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try LanguageConfiguration(languages: languages).save(to: url)
        let bytes = try Data(contentsOf: url)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        XCTAssertEqual(file["schemaVersion"] as? Int, 13)
        let records = try XCTUnwrap(file["data"] as? [Object])
        let oldRecord = try XCTUnwrap(records[0]["phonology"] as? Object)
        XCTAssertEqual(oldRecord["sequenceRules"] as? [String], [])
        let loaded = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(loaded.languages, languages)
        XCTAssertEqual(loaded.languages[1].phonology.sequenceRules.map(\.id), ["r_id", "rId"])
        try loaded.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        try loaded.languages[0].save(to: url)
        let downlevel = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        XCTAssertEqual(downlevel["schemaVersion"] as? Int, 12)
    }

    func testNewSyllableGroupsRequireAContiguousNucleusAndOrderedRoles() throws {
        let cases: [([String], [String])] = [
            (["onset", "coda"], ["1", "placement", "constituent"]),
            (["nucleus", "onset"], ["1", "placement", "constituent"]),
            (["nucleus", "existing", "coda"], ["2", "placement", "group"])
        ]
        try cases.forEach { roles, path in
            try checkRule(at: ["output"] + path) { rule in
                rule["output"] = roles.map { role -> Object in
                    let placement: Object = role == "existing" ? ["kind": "input", "segment": 0]
                        : ["kind": "newSyllable", "group": 7, "constituent": role]
                    return ["material": ["kind": "input", "segment": 0], "placement": placement,
                            "moras": ["kind": "specified", "origins": []] as Object]
                }
            }
        }
    }

    func testRuleDeclarationsRequireReferencesFlagsAndCorrectPayloads() throws {
        try check(at: ["sequenceRules", "0", "output", "2", "moras", "origins", "0"]) { $0["moraicAnalysis"] = NSNull() }
        try checkRule(at: ["pattern"]) { $0["pattern"] = [] }
        try checkRule(at: ["atStart"]) { $0.removeValue(forKey: "atStart") }
        try checkRule(at: ["atEnd"]) { $0["atEnd"] = NSNull() }
        try ["id", "memberOf"].forEach { kind in
            try checkRule(at: ["pattern", "0", "value"]) { $0["pattern"] = [["kind": kind, "value": "absent"], ["kind": "id", "value": "vA"]] }
        }
        try checkRule(at: ["output", "0", "material", "sources"]) { rule in
            var rows = try XCTUnwrap(rule["output"] as? [Object])
            rows[0]["material"] = ["kind": "input", "segment": 0, "sources": [0]]
            rule["output"] = rows
        }
        try checkRule(at: ["output", "0", "placement", "typo"]) { rule in
            var rows = try XCTUnwrap(rule["output"] as? [Object])
            rows[0]["placement"] = ["kind": "input", "segment": 0, "typo": 0]
            rule["output"] = rows
        }
    }

    func testRulesAreVersionedAndHaveUniqueIDs() throws {
        try check(at: ["sequenceRules"], version: 12) { _ in }
        try check(at: ["sequenceRules"]) { $0.removeValue(forKey: "sequenceRules") }
        try check(at: ["sequenceRules"]) { $0["sequenceRules"] = NSNull() }
        try check(at: ["sequenceRules", "2", "id"]) { fields in
            var rules = try XCTUnwrap(fields["sequenceRules"] as? [Object])
            rules.append(rules[0])
            fields["sequenceRules"] = rules
        }
    }
}

private extension SequenceConfigurationTests {
    typealias Object = [String: Any]

    func check(at path: [String], version: Int = 13, line: UInt = #line, _ edit: (inout Object) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Language(id: "seq", name: "Sequence", phonology: example()).save(to: url)
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        var language = try XCTUnwrap(file["data"] as? Object)
        var phonology = try XCTUnwrap(language["phonology"] as? Object)
        try edit(&phonology)
        language["phonology"] = phonology
        file["data"] = language
        file["schemaVersion"] = version
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        XCTAssertThrowsError(try Language.load(from: url), line: line) { error in
            switch error as? LanguageConfigurationError {
            case let .invalidField(id, actual, reason):
                XCTAssertEqual(id, "seq", line: line)
                XCTAssertEqual(actual, ["data", "phonology"] + path, reason, line: line)
            default: XCTFail("Expected a located error, got \(error)", line: line)
            }
        }
    }

    func checkRule(at path: [String], line: UInt = #line, _ edit: (inout Object) throws -> Void) throws {
        try check(at: ["sequenceRules", "0"] + path, line: line) { fields in
            var rules = try XCTUnwrap(fields["sequenceRules"] as? [Object])
            try edit(&rules[0])
            fields["sequenceRules"] = rules
        }
    }

    func example() throws -> Phonology {
        let inventory = ["v_a", "vA"].map(PhonemeFixture.vowel(id:))
        let replacement = try SequenceRule(id: "r_id", pattern: [.id("v_a"), .id("vA")], atStart: true, output: [
            .init(material: .input(0), placement: .input(0), moras: .inherit(0)),
            .init(material: .phone(Phone("e"), sources: [0, 1]), placement: .inSyllable(of: 1, constituent: .coda), moras: .specified([])),
            .init(material: .phone(Phone("a"), sources: []), placement: .newSyllable(group: 0, constituent: .nucleus),
                  moras: .specified([.input(segment: 1, mora: 0), .new]))
        ])
        let deletion = try SequenceRule(id: "rId", pattern: [.memberOf("vowels")], atEnd: true, output: [])
        return try Phonology(phonemeClasses: ["vowels": .init(id: "vowels", predicates: [.isVowel])],
                             phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }),
                             moraicAnalysis: .init(nucleusMoras: ["v_a": .one, "vA": .one], moraicCodas: []),
                             sequenceRules: [replacement, deletion])
    }
}
