import Foundation
import LingvaKit
import XCTest

final class SequenceAuthoringRegressionTests: XCTestCase {
    func testCodableErrorsKeepNumericSurfaceProfileIDsAsStringKeys() throws {
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .set(.quantity(.long)))])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], surfaceProfiles: ["a": profile])
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(phonology)) as? [String: Any])
        let profiles = try XCTUnwrap(object["surfaceProfiles"] as? [String: Any])
        object["surfaceProfiles"] = ["42": try XCTUnwrap(profiles["a"])]
        let data = try JSONSerialization.data(withJSONObject: object)
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: data)) { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("Expected an unknown target error, got \(error)") }
            XCTAssertEqual(context.codingPath.map(\.stringValue), ["surfaceProfiles", "42"])
            XCTAssertEqual(context.codingPath.map(\.intValue), [nil, nil])
        }
    }

    func testCodableOutputOffsetErrorsPreserveArrayIndices() throws {
        let invalidOffsets: [Any] = [1, "1"]
        try invalidOffsets.forEach { offset in
            let rule: [String: Any] = [
                "id": "42", "pattern": [["kind": "id", "value": "a"]], "atStart": false, "atEnd": false,
                "output": [["material": ["kind": "input", "segment": offset],
                            "placement": ["kind": "input", "segment": 0], "moras": ["kind": "inherit", "segment": 0]]]
            ]
            let data = try JSONSerialization.data(withJSONObject: rule)
            XCTAssertThrowsError(try JSONDecoder().decode(SequenceRule.self, from: data)) { error in
                let context: DecodingError.Context
                switch error {
                case let DecodingError.dataCorrupted(value): context = value
                case let DecodingError.typeMismatch(_, value): context = value
                default: return XCTFail("Expected an offset decoding error, got \(error)")
                }
                XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue },
                               ["output", "0", "material", "segment"])
                XCTAssertEqual(context.codingPath.map(\.intValue), [nil, 0, nil, nil])
            }
        }
    }

    func testCodableUnknownSequenceReferenceReportsTheRuleAndPatternIndices() throws {
        let valid = try SequenceRule(id: "rule", pattern: [.id("a")], output: [])
        let invalid = try SequenceRule(id: "rule", pattern: [.id("42")], output: [])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], sequenceRules: [valid])
        let encoder = JSONEncoder()
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(phonology)) as? [String: Any])
        object["sequenceRules"] = try JSONSerialization.jsonObject(with: encoder.encode([invalid]))
        let data = try JSONSerialization.data(withJSONObject: object)
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: data)) { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("Expected an invalid reference error, got \(error)") }
            XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue },
                           ["sequenceRules", "0", "pattern", "0", "value"])
            XCTAssertEqual(context.codingPath.map(\.intValue), [nil, 0, nil, 0, nil])
        }
    }

    func testUnreachableSequenceSlotsWarnAfterReloadAndClearWithMatchingInventory() throws {
        let classes = ["consonants": PhonemeClass(id: "consonants", predicates: [.isConsonant])]
        let rules = [
            try SequenceRule(id: "cluster", pattern: [.feature(.isConsonant), .id("a"), .memberOf("consonants")], output: []),
            try SequenceRule(id: "final", pattern: [.memberOf("consonants")], atEnd: true, output: [])
        ]
        let vowel = PhonemeFixture.vowel(id: "a")
        let phonology = try Phonology(phonemeClasses: classes, phonemes: [vowel.id: vowel], sequenceRules: rules)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Language(id: "profile", name: "Profile", phonology: phonology).save(to: url)
        XCTAssertEqual(try Language.load(from: url).phonology.authoringDiagnostics, [
            .unreachableSequenceSlot(ruleID: "cluster", index: 0), .unreachableSequenceSlot(ruleID: "cluster", index: 2),
            .unreachableSequenceSlot(ruleID: "final", index: 0)
        ])

        let consonant = PhonemeFixture.consonant(id: "p")
        let expanded = try Phonology(phonemeClasses: classes, phonemes: [vowel.id: vowel, consonant.id: consonant], sequenceRules: rules)
        XCTAssertEqual(expanded.authoringDiagnostics, [])
    }
}
