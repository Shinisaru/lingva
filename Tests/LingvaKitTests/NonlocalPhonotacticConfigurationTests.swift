import Foundation
import LingvaKit
import XCTest

final class NonlocalPhonotacticConfigurationTests: XCTestCase {
    func testBareProfileInfersRequiredPredecessorFields() throws {
        let phonology = try example()
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode(Phonology.self, from: encoder.encode(phonology)), phonology)

        var bare = try object(JSONEncoder().encode(phonology))
        bare.removeValue(forKey: "alternatingSecondaryStress")
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: JSONSerialization.data(withJSONObject: bare))) { error in
            guard case let DecodingError.keyNotFound(key, _) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(key.stringValue, "alternatingSecondaryStress")
        }
    }

    func testInvalidStandaloneRuleFieldsThrowAtTheDeclaredLocation() throws {
        let decoder = JSONDecoder()
        let encoder = JSONEncoder()
        let rule = try declaration()
        let data = try encoder.encode(rule)
        XCTAssertEqual(try decoder.decode(NonlocalPhonotacticRule.self, from: data), rule)
        let valid = try object(data)
        let malformed: [(Object, [String])] = [
            (["id": ""], ["id"]),
            (["minimumIntervening": -1], ["minimumIntervening"]),
            (["maximumIntervening": 0], ["maximumIntervening"]),
            (["effect": ["kind": "penalty", "weight": 0]], ["effect", "weight"]),
            (["effect": ["kind": "forbidden", "weight": 1]], ["effect", "weight"]),
            (["domain": "syllable"], ["domain"]),
            (["extra": true], ["extra"])
        ]
        try malformed.forEach { change, path in
            let bytes = try JSONSerialization.data(withJSONObject: valid.merging(change) { $1 })
            XCTAssertThrowsError(try decoder.decode(NonlocalPhonotacticRule.self, from: bytes)) { error in
                guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(context.codingPath.map(\.stringValue), path)
            }
        }
        XCTAssertThrowsError(try encoder.encode(NonlocalPhonotacticRule.Effect.penalty(0))) { error in
            guard case let EncodingError.invalidValue(_, context) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(context.codingPath.map(\.stringValue), ["weight"])
        }
    }

    func testStoredFormWordBanLocatesTypedRightOccurrence() throws {
        let file = temporaryURL()
        defer { try? FileManager.default.removeItem(at: file) }
        let sound = try Syllable(coda: ["b"], nucleus: ["a"], onset: ["b"], stress: .unstressed)
        let form = try PhonologicalForm(id: "007", syllables: [sound])
        let language = try Language(id: "test", name: "Test", phonologicalForms: [form.id: form], phonology: example())
        try language.save(to: file)
        var record = try object(Data(contentsOf: file))
        var entry = try XCTUnwrap(record["data"] as? Object)
        var forms = try XCTUnwrap(entry["phonologicalForms"] as? [String: Object])
        var altered = try XCTUnwrap(forms["007"])
        var syllables = try XCTUnwrap(altered["syllables"] as? [Object])
        syllables[0]["coda"] = ["m"]
        altered["syllables"] = syllables
        forms["007"] = altered
        entry["phonologicalForms"] = forms
        record["data"] = entry
        try JSONSerialization.data(withJSONObject: record).write(to: file)
        XCTAssertThrowsError(try Language.load(from: file)) { error in
            guard case let LanguageConfigurationError.invalidField(id, path, reason) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(id, "test")
            XCTAssertEqual(path, ["data", "phonologicalForms", "007", "syllables", "0", "coda", "0"])
            XCTAssertTrue(reason.contains("word-ban"))
        }
        entry.removeValue(forKey: "familyName")
        let bare = try JSONSerialization.data(withJSONObject: entry)
        XCTAssertThrowsError(try JSONDecoder().decode(Language.self, from: bare)) { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(context.codingPath.map(\.intValue), [nil, nil, nil, 0, nil, 0])
        }
    }

    func testVersionGateAndLocatedUnresolvedReferences() throws {
        let file = temporaryURL()
        defer { try? FileManager.default.removeItem(at: file) }
        let phonology = try example()
        try Language(id: "test", name: "Test", phonology: phonology).save(to: file)
        let document = try object(Data(contentsOf: file))
        let entry = try XCTUnwrap(document["data"] as? Object)
        let encodedProfile = try XCTUnwrap(entry["phonology"] as? Object)
        let rules = try XCTUnwrap(encodedProfile["nonlocalRules"] as? [Object])
        func check(_ declarations: Any?, version: Int = 22, path: [String]) throws {
            var profile = encodedProfile
            profile["nonlocalRules"] = declarations
            var mutatedEntry = entry
            mutatedEntry["phonology"] = profile
            var mutatedDocument = document
            mutatedDocument["schemaVersion"] = version
            mutatedDocument["data"] = mutatedEntry
            try JSONSerialization.data(withJSONObject: mutatedDocument).write(to: file)
            XCTAssertThrowsError(try Language.load(from: file)) { error in
                guard case let LanguageConfigurationError.invalidField(id, actual, _) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(id, "test")
                XCTAssertEqual(actual, ["data", "phonology", "nonlocalRules"] + path)
            }
        }
        try check(nil, path: [])
        try check(NSNull(), path: [])
        try check(rules, version: 21, path: [])
        let duplicate = rules + rules
        try check(duplicate, path: ["1", "id"])
        let reference = ["kind": "memberOf", "value": "missing"]
        let unresolved = ["id": "second", "right": reference] as Object
        try check(rules + [rules[0].merging(unresolved) { $1 }], path: ["1", "right", "value"])
    }
}

private extension NonlocalPhonotacticConfigurationTests {
    typealias Object = [String: Any]

    func declaration() throws -> NonlocalPhonotacticRule {
        try .init(id: "word-ban", domain: .word, left: .id("b"), right: .id("m"), order: .listed,
                  minimumIntervening: 1, maximumIntervening: 1, effect: .forbidden)
    }

    func example() throws -> Phonology {
        try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a"), "b": PhonemeFixture.consonant(id: "b"),
                                "m": PhonemeFixture.consonant(id: "m")], nonlocalRules: [declaration()])
    }

    func object(_ data: Data) throws -> Object {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? Object)
    }

    func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }
}
