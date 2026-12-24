import Foundation
import LingvaKit
import XCTest

final class StressConditionTests: XCTestCase {
    func testCoverageRequiresAllConcreteStressLevels() throws {
        let all: [AllophonicRule.Condition] = [.stress(.primary), .stress(.secondary), .stress(.unstressed)]
        func diagnostics(_ conditions: [AllophonicRule.Condition]) throws -> [Phonology.Diagnostic] {
            try profile(Set(conditions.map { AllophonicRule(conditions: [$0], output: Phone("a")) })).authoringDiagnostics
        }

        XCTAssertEqual(try diagnostics(all), [.unreachableElsewhere(target: "a")])
        try all.forEach { omitted in
            XCTAssertTrue(try diagnostics(all.filter { $0 != omitted }).isEmpty)
        }
        XCTAssertEqual(try diagnostics([.stress(.unstressed), .inStressedSyllable]), [.unreachableElsewhere(target: "a")])
        let samePhone = try profile(Set(all.map { AllophonicRule(conditions: [$0], output: Phone("i")) }))
        let missing = try Syllable(nucleus: ["a"], stress: .unannotated)
        XCTAssertEqual(try samePhone.realize(missing).nucleus, [.realized(Phone("i"))])
    }

    func testExactStressAndBroadStressUseTheSameOccurrence() throws {
        let primary = AllophonicRule(conditions: [.stress(.primary)], output: Phone("e"))
        let secondary = AllophonicRule(conditions: [.stress(.secondary), .inStressedSyllable], output: Phone("i"))
        let phonology = try profile([primary, secondary])
        let checks: [(Syllable.Stress, PhoneRealization)] = [
            (.primary, .realized(Phone("e"))), (.secondary, .realized(Phone("i"))),
            (.unstressed, .realized(Phone("a"))), (.unannotated, .undetermined)
        ]
        let word = try checks.map { try Syllable(nucleus: ["a"], stress: $0.0) }
        XCTAssertEqual(try phonology.realize(phonologicalWord: word).map(\.nucleus), checks.map { [$0.1] })
        try zip(word, checks).forEach { syllable, check in
            XCTAssertEqual(try phonology.realize(syllable).nucleus, [check.1])
        }
    }

    func testExactStressCodingAndLegacyGuards() throws {
        let rule = AllophonicRule(conditions: [.stress(.primary)], output: Phone("e"))
        let vowels = PhonemeClass(id: "V", predicates: [.isVowel])
        let classRule = ClassAllophonicRule(conditions: [.stress(.secondary)], output: .fixed(Phone("i")))
        let classProfile = try Phonology(
            classRules: ["V": [classRule]], phonemeClasses: ["V": vowels], phonemes: ["a": PhonemeFixture.vowel(id: "a")]
        )
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try [profile([rule]), classProfile].forEach { phonology in
            let language = Language(id: "test", name: "Test", phonology: phonology)
            try language.save(to: url)
            let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            XCTAssertEqual(file["schemaVersion"] as? Int, 8)
            XCTAssertEqual(try Language.load(from: url), language)
        }

        let inventory = try JSONSerialization.jsonObject(with: JSONEncoder().encode(["a": PhonemeFixture.vowel(id: "a")]))
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(rule)) as? [String: Any])
        let conditions = try XCTUnwrap(payload["conditions"] as? [[String: String]])
        XCTAssertEqual(conditions, [["kind": "stress", "stress": "primary"]])
        let individual = ["phonemes": inventory, "allophonicRules": [payload.merging(["targetPhonemeID": "a"]) { _, rhs in rhs }]]
        let grouped: [String: Any] = [
            "phonemes": inventory, "toneIDs": [], "syllablePatterns": [:], "phonemeRules": [:], "elsewherePhones": [:],
            "phonemeClasses": try JSONSerialization.jsonObject(with: JSONEncoder().encode(["V": vowels])),
            "classRules": ["V": [try JSONSerialization.jsonObject(with: JSONEncoder().encode(classRule))]]
        ]
        let fixtures: [(Int, [String: Any], [String])] = [
            (2, individual, ["allophonicRules", "0", "conditions", "0", "kind"]),
            (7, grouped, ["classRules", "V", "0", "conditions", "0", "kind"])
        ]
        try fixtures.forEach { version, data, tail in
            var entry: [String: Any] = ["id": "test", "name": "Test", "phonology": data]
            if version == 7 { entry["phonologicalForms"] = [:] as [String: Any] }
            let file: [String: Any] = ["schemaVersion": version, "kind": "language", "data": entry]
            try JSONSerialization.data(withJSONObject: file).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) {
                switch $0 as? LanguageConfigurationError {
                case let .invalidField(languageID, path, reason):
                    XCTAssertEqual(languageID, "test")
                    XCTAssertEqual(path, ["data", "phonology"] + tail)
                    XCTAssertTrue(reason.contains("schema version 8"))
                default: XCTFail("Expected a located version error, got \($0)")
                }
            }
        }
    }

    func testIncompatibleStressConditionsReportUnreachableRules() throws {
        let conditions: [Set<AllophonicRule.Condition>] = [
            [.stress(.primary), .stress(.secondary)], [.inStressedSyllable, .stress(.unstressed)]
        ]
        try conditions.forEach { tests in
            let rule = AllophonicRule(conditions: tests, output: Phone("e"))
            XCTAssertEqual(try profile([rule]).authoringDiagnostics, [
                .unreachableRule(target: "a", rule: rule, reason: "no syllable stress satisfies all stress conditions")
            ])
        }
    }

    func testUnannotatedStressCannotBeAuthoredAsACondition() throws {
        let invalid = [
            #"{"kind":"stress","stress":"unannotated"}"#,
            #"{"kind":"stress"}"#,
            #"{"kind":"stress","stress":"primary","edge":"start"}"#,
            #"{"kind":"inStressedSyllable","stress":"primary"}"#
        ]
        try invalid.forEach { json in
            XCTAssertThrowsError(try JSONDecoder().decode(AllophonicRule.Condition.self, from: Data(json.utf8)))
        }
    }
}

private extension StressConditionTests {
    func profile(_ rules: Set<AllophonicRule>) throws -> Phonology {
        try Phonology(
            elsewherePhones: ["a": Phone("a")], phonemeRules: ["a": rules], phonemes: ["a": PhonemeFixture.vowel(id: "a")]
        )
    }
}
