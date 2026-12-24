import Foundation
import LingvaKit
import XCTest

final class ProsodyConfigurationTests: XCTestCase {
    func testRealizationUsesExplicitlyAssignedStressAfterReopeningAForm() throws {
        let profile = try Phonology(
            elsewherePhones: ["a": Phone("a")],
            phonemeRules: ["a": [.init(conditions: [.stress(.primary)], output: Phone("ɑ"))]],
            phonemes: ["a": PhonemeFixture.vowel(id: "a")], primaryStressRule: .initial
        )
        let syllable = try Syllable(nucleus: ["a"], stress: .unannotated)
        let form = try PhonologicalForm(id: "repeat", syllables: [syllable, syllable])
        let language = try Language(id: "test", name: "Test", phonologicalForms: [form.id: form], phonology: profile)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let loaded = try Language.load(from: url)
        let word = try XCTUnwrap(loaded.phonologicalForms[form.id]?.syllables)
        XCTAssertEqual(try loaded.phonology.realize(phonologicalWord: word).map(\.nucleus), [[.undetermined], [.undetermined]])
        let stressed = try loaded.phonology.assigningStress(to: word, lexicalStress: .preserve)
        XCTAssertEqual(try loaded.phonology.realize(phonologicalWord: stressed).map(\.nucleus),
                       [[.realized(Phone("ɑ"))], [.realized(Phone("a"))]])
    }

    func testMixedVarietiesRoundTripWithIndependentProsodicProfiles() throws {
        let inventory = ["a": PhonemeFixture.vowel(id: "a")]
        let form = try PhonologicalForm(id: "a", syllables: [.init(nucleus: ["a"], stress: .unannotated)])
        let plain = try Language(id: "plain", name: "Plain", phonologicalForms: [form.id: form], phonology: Phonology(phonemes: inventory))
        let weighted = try Language(
            id: "weighted", name: "Weighted", phonologicalForms: [form.id: form],
            phonology: Phonology(phonemes: inventory, primaryStressRule: .initialIfHeavyOtherwiseSecond(allowFinal: false),
                                weightCriterion: .longVowelOrCoda)
        )
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        let configuration = try LanguageConfiguration(languages: [plain, weighted])
        try configuration.save(to: url)
        let bytes = try Data(contentsOf: url)
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(record["schemaVersion"] as? Int, 8)
        let entries = try XCTUnwrap(record["data"] as? [[String: Any]])
        let plainProfile = try XCTUnwrap(entries[0]["phonology"] as? [String: Any])
        XCTAssertTrue(plainProfile["weightCriterion"] is NSNull)
        XCTAssertTrue(plainProfile["primaryStressRule"] is NSNull)
        XCTAssertTrue(plainProfile["moraicAnalysis"] is NSNull)
        try entries.forEach { entry in
            let forms = try XCTUnwrap(entry["phonologicalForms"] as? [String: [String: Any]])
            XCTAssertEqual(forms["a"]?["moraTones"] as? [String], [])
        }
        let loaded = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(loaded.languages, configuration.languages)
        try loaded.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        XCTAssertEqual(try JSONDecoder().decode(Language.self, from: JSONEncoder().encode(weighted)), weighted)
        try plain.save(to: url)
        let legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(legacy["schemaVersion"] as? Int, 6)
    }

    func testProfileRequiresAWeightCriterionForWeightSensitiveStress() throws {
        let inventory = ["a": PhonemeFixture.vowel(id: "a")]
        XCTAssertThrowsError(try Phonology(phonemes: inventory, primaryStressRule: .initialIfHeavyOtherwiseSecond(allowFinal: true))) {
            XCTAssertEqual($0 as? LanguageConfigurationError, .missingWeightCriterion)
        }
        XCTAssertNoThrow(try Phonology(phonemes: inventory, primaryStressRule: .initial))
        XCTAssertNoThrow(try Phonology(phonemes: inventory, weightCriterion: .longVowel))
    }

    func testSnakeCaseDecoderReportsTheLiteralUnknownNucleusID() throws {
        let profile = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a")],
            moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: [])
        )
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(profile)) as? [String: Any])
        object["moraicAnalysis"] = ["nucleus_moras": ["unknown_id": 1], "moraic_codas": []] as [String: Any]
        let data = try JSONSerialization.data(withJSONObject: object)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertThrowsError(try decoder.decode(Phonology.self, from: data)) { error in
            switch error {
            case let DecodingError.dataCorrupted(context):
                XCTAssertEqual(context.codingPath.map(\.stringValue), ["moraicAnalysis", "nucleusMoras", "unknown_id"])
            default: XCTFail("Expected an unknown nucleus ID, received \(error)")
            }
        }
    }

    func testSnakeCaseEncodingPreservesFormIDsInVersionSixAndEight() throws {
        let inventory = ["a": PhonemeFixture.vowel(id: "a")]
        let syllable = try Syllable(nucleus: ["a"], stress: .unannotated)
        let first = try PhonologicalForm(id: "wordID", syllables: [syllable])
        let second = try PhonologicalForm(id: "wordId", syllables: [syllable, syllable])
        let profiles = try [(6, Phonology(phonemes: inventory)), (8, Phonology(phonemes: inventory, primaryStressRule: .initial))]
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        try profiles.forEach { version, profile in
            let language = try Language(
                id: "variety", name: "Variety", phonologicalForms: [first.id: first, second.id: second], phonology: profile
            )
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(language)) as? [String: Any])
            let forms = try XCTUnwrap(object["phonological_forms"] as? [String: [String: Any]])
            XCTAssertEqual(Set(forms.keys), ["wordID", "wordId"])
            try [first, second].forEach { expected in
                let record = try XCTUnwrap(forms[expected.id])
                XCTAssertEqual(record["id"] as? String, expected.id)
                XCTAssertEqual((record["syllables"] as? [[String: Any]])?.count, expected.syllables.count)
                if version == 8 {
                    XCTAssertEqual(record["mora_tones"] as? [String], [])
                } else {
                    XCTAssertNil(record["mora_tones"])
                }
            }
        }
    }

    func testSnakeCaseRoundTripPreservesMoraCountIDs() throws {
        let analysis = MoraicAnalysis(nucleusMoras: ["aa_bb": .two, "aaBb": .one], moraicCodas: ["aa_bb"])
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let bytes = try encoder.encode(analysis)
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(record["nucleus_moras"] as? [String: Int], ["aa_bb": 2, "aaBb": 1])
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode(MoraicAnalysis.self, from: bytes), analysis)
    }

    func testVersionEightProfilesReportTheFieldToCorrect() throws {
        let profile = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a")],
            moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: []),
            primaryStressRule: .initialIfHeavyOtherwiseSecond(allowFinal: false), weightCriterion: .longVowel
        )
        let language = Language(id: "source", name: "Source", phonology: profile)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let entry = try XCTUnwrap(file["data"] as? [String: Any])
        let phonology = try XCTUnwrap(entry["phonology"] as? [String: Any])

        func check(_ mutation: [String: Any], path: [String], version: Int = 8, line: UInt = #line) throws {
            var changed = file
            changed["schemaVersion"] = version
            changed["data"] = entry.merging(["phonology": mutation]) { _, new in new }
            try JSONSerialization.data(withJSONObject: changed).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url), line: line) { error in
                switch error as? LanguageConfigurationError {
                case let .invalidField(languageID, actualPath, reason):
                    XCTAssertEqual(languageID, language.id, line: line)
                    XCTAssertEqual(actualPath, ["data", "phonology"] + path, reason, line: line)
                default: XCTFail("Expected a located error, received \(error)", line: line)
                }
            }
        }

        try ["weightCriterion", "primaryStressRule", "moraicAnalysis"].forEach { key in
            try check(phonology.filter { $0.key != key }, path: [key])
            let oldProfile = phonology.filter { !["weightCriterion", "primaryStressRule", "moraicAnalysis"].contains($0.key) || $0.key == key }
            try check(oldProfile, path: [key], version: 7)
        }
        try check(phonology.merging(["weightCriterion": NSNull()]) { _, new in new }, path: ["weightCriterion"])
        let analysis = try XCTUnwrap(phonology["moraicAnalysis"] as? [String: Any])
        let invalid: [(String, Any, [String])] = [
            ("nucleusMoras", ["foreign": 1], ["nucleusMoras", "foreign"]),
            ("nucleusMoras", ["a": 0], ["nucleusMoras", "a"]),
            ("moraicCodas", ["a", "missing"], ["moraicCodas", "1"]),
            ("moraicCodas", ["a", "a"], ["moraicCodas", "1"]),
            ("unexpected", true, ["unexpected"])
        ]
        try invalid.forEach { key, value, path in
            let changed = analysis.merging([key: value]) { _, new in new }
            try check(phonology.merging(["moraicAnalysis": changed]) { _, new in new }, path: ["moraicAnalysis"] + path)
        }
    }
}
