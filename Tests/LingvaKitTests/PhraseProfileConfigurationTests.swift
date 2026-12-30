import Foundation
import LingvaKit
import XCTest

final class PhraseProfileConfigurationTests: XCTestCase {
    func testBareCodingAndSchemaFifteenRequireInheritedFields() throws {
        let phonology = try example()
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let bytes = try encoder.encode(phonology)
        XCTAssertEqual(try decoder.decode(Phonology.self, from: bytes), phonology)

        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        object.removeValue(forKey: "variation_rules")
        XCTAssertThrowsError(try decoder.decode(Phonology.self, from: JSONSerialization.data(withJSONObject: object))) { error in
            guard case let DecodingError.keyNotFound(key, _) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(key.stringValue, "variationRules")
        }
    }

    func testLoadingRejectsMissingAndOutOfVersionProfileFields() throws {
        try checkFile(version: 15, profile: nil, at: [])
        try checkFile(version: 14, profile: NSNull(), at: [])
        try checkFile(version: 15, profile: ["toneRules": [], "segmentRules": [], "accentLabels": []], at: ["boundaryLabels"])
        try checkFile(version: 15, profile: fields.merging(["segmentRules": [["target": ["id": "n"], "following": ["id": "p"],
                                                                              "output": ["id": "m"], "priority": 1]]]) { $1 },
                      at: ["segmentRules", "0", "priority"])
    }

    func testMixedVarietiesRoundTripWithExplicitNullForTheOlderVariety() throws {
        let variety = try example()
        let old = try Phonology(phonemes: variety.phonemes)
        let languages = [Language(id: "old", name: "Old", phonology: old), Language(id: "phrase", name: "Phrase", phonology: variety)]
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try LanguageConfiguration(languages: languages).save(to: file)
        let bytes = try Data(contentsOf: file)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        XCTAssertEqual(object["schemaVersion"] as? Int, 15)
        let records = try XCTUnwrap(object["data"] as? [Object])
        let first = try XCTUnwrap(records[0]["phonology"] as? Object)
        XCTAssertTrue(first["phrasePhonology"] is NSNull)
        let second = try XCTUnwrap(records[1]["phonology"] as? Object)
        let profile = try XCTUnwrap(second["phrasePhonology"] as? Object)
        XCTAssertEqual(profile["boundaryLabels"] as? [String], ["H%", "L%"])
        let reopened = try LanguageConfiguration.load(from: file)
        XCTAssertEqual(reopened.languages, languages)
        try reopened.save(to: file)
        XCTAssertEqual(try Data(contentsOf: file), bytes)
        try reopened.languages[0].save(to: file)
        let downlevel = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Object)
        XCTAssertEqual(downlevel["schemaVersion"] as? Int, 3)
    }

    func testOverlappingEdgeRulesAndInvalidLabelsAreLocated() throws {
        let segment: PhrasePhonology.SegmentRule = .init(target: Phone("n"), following: Phone("p"), output: Phone("m"))
        let other: PhrasePhonology.SegmentRule = .init(target: Phone("n"), following: Phone("p"), output: Phone("ŋ"))
        XCTAssertThrowsError(try PhrasePhonology(segmentRules: [segment, other])) { error in
            guard case let LanguageConfigurationError.invalidField(_, path, _) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(path, ["segmentRules", "1"])
        }
        let tone = ["target": "3", "following": "3", "output": "2"]
        try checkFile(version: 15, profile: fields.merging(["toneRules": [tone, tone]]) { $1 }, at: ["toneRules", "1"])
        try checkFile(version: 15, profile: fields.merging(["boundaryLabels": ["H%", "H%"]]) { $1 }, at: ["boundaryLabels", "1"])
        try checkFile(version: 15, profile: fields.merging(["accentLabels": ["H*", ""]]) { $1 }, at: ["accentLabels", "1"])
        XCTAssertThrowsError(try PhrasePhonology(boundaryLabels: [""]))
    }

    func testUnknownTargetTriggerAndOutputToneRetainTypedPositions() throws {
        let valid = ["target": "3", "following": "3", "output": "2"]
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(example())) as? Object)
        try ["target", "following", "output"].forEach { role in
            let invalid = ["target": "2", "following": "3", "output": "2"].merging([role: "missing"]) { $1 }
            let rules = [valid, invalid]
            let record = fields.merging(["toneRules": rules]) { $1 }
            let bytes = try JSONSerialization.data(withJSONObject: original.merging(["phrasePhonology": record]) { $1 })
            XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: bytes)) { error in
                guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue },
                               ["phrasePhonology", "toneRules", "1", role])
                XCTAssertEqual(context.codingPath.map(\.intValue), [nil, nil, 1, nil])
            }
            let profile = try JSONDecoder().decode(PhrasePhonology.self, from: JSONSerialization.data(withJSONObject: record))
            XCTAssertThrowsError(try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], toneIDs: ["2", "3"], phrasePhonology: profile)) { error in
                guard case let LanguageConfigurationError.invalidField(_, path, _) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(path, ["phrasePhonology", "toneRules", "1", role])
            }
        }
    }
}

private extension PhraseProfileConfigurationTests {
    typealias Object = [String: Any]

    func checkFile(version: Int, profile: Any?, at path: [String], line: UInt = #line) throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let language = try Language(id: "example", name: "Example", phonology: example())
        try language.save(to: file)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Object)
        var entry = try XCTUnwrap(object["data"] as? Object)
        var phonology = try XCTUnwrap(entry["phonology"] as? Object)
        phonology["phrasePhonology"] = profile
        if version < 15 { entry.removeValue(forKey: "phonologicalPhrases") }
        entry["phonology"] = phonology
        object["data"] = entry
        object["schemaVersion"] = version
        try JSONSerialization.data(withJSONObject: object).write(to: file)
        XCTAssertThrowsError(try Language.load(from: file), line: line) { error in
            guard case let LanguageConfigurationError.invalidField(id, actual, reason) = error else { return XCTFail("\(error)", line: line) }
            XCTAssertEqual(id, "example", line: line)
            XCTAssertEqual(actual, ["data", "phonology", "phrasePhonology"] + path, reason, line: line)
        }
    }

    func example() throws -> Phonology {
        let profile = try PhrasePhonology(
            accentLabels: ["H*"], boundaryLabels: ["L%", "H%"],
            segmentRules: [.init(target: Phone("n"), following: Phone("p"), output: Phone("m"))],
            toneRules: [.init(target: "3", following: "3", output: "2")]
        )
        return try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], toneIDs: ["2", "3"], phrasePhonology: profile)
    }

    var fields: Object { ["accentLabels": [], "boundaryLabels": [], "segmentRules": [], "toneRules": []] }
}
