import Foundation
import LingvaKit
import XCTest

final class MoraToneTests: XCTestCase {
    func testInvalidMoraReferencesReportTheirFormAndBearer() throws {
        let syllable = try longSyllable()
        let address = MoraAddress(syllableIndex: 1, moraIndex: 1)
        let profile = try phonology()
        let withoutAnalysis = try Phonology(phonemes: inventory, toneIDs: ["H"])
        let withoutCount = try Phonology(
            phonemes: inventory, syllablePatterns: [:], toneIDs: ["H"],
            moraicAnalysis: MoraicAnalysis(nucleusMoras: [:], moraicCodas: [])
        )
        let outOfRange = MoraAddress(syllableIndex: 1, moraIndex: 2)
        let cases: [(Phonology, MoraAddress, PhonologicalForm.Tone, LanguageConfigurationError.MoraToneIssue)] = [
            (profile, outOfRange, .toneless, .moraIndexOutOfRange),
            (profile, address, .specified("L"), .unknownTone(id: "L")),
            (withoutAnalysis, address, .toneless, .analysis(.missingMoraicAnalysis)),
            (withoutCount, address, .toneless, .analysis(.missingMoraCount(phonemeID: "aa", syllableIndex: 1, position: 0)))
        ]
        try cases.forEach { profile, address, tone, expected in
            let form = try PhonologicalForm(id: "f", syllables: [syllable, syllable], moraTones: [address: tone])
            XCTAssertThrowsError(try language(with: form, phonology: profile)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidMoraTone(formID: "f", address: address, reason: expected))
            }
        }

        let invalid: [(MoraAddress, LanguageConfigurationError.MoraToneIssue)] = [
            (.init(syllableIndex: -1, moraIndex: 0), .syllableIndexOutOfRange),
            (.init(syllableIndex: 2, moraIndex: 0), .syllableIndexOutOfRange),
            (.init(syllableIndex: 0, moraIndex: -1), .moraIndexOutOfRange),
            (address, .overlapsSyllableTone)
        ]
        try invalid.forEach { address, expected in
            XCTAssertThrowsError(try PhonologicalForm(
                id: "f", syllables: [syllable, syllable], syllableTones: [1: .toneless], moraTones: [address: .toneless]
            )) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidMoraTone(formID: "f", address: address, reason: expected))
            }
        }
    }

    func testLugandaLongVowelPreservesToneOnItsFirstMora() throws {
        // Hyman & Katamba (2010), §2, (9): the underlying /náa/ in /a-bá-náa-láb-ílíl-á/.
        let syllable = try longSyllable()
        let first = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let second = MoraAddress(syllableIndex: 0, moraIndex: 1)
        let form = try PhonologicalForm(id: "naa", syllables: [syllable], moraTones: [second: .toneless, first: .specified("H")])
        let repeated = try PhonologicalForm(
            id: "synthetic", syllables: [syllable, syllable, syllable], syllableTones: [2: .toneless],
            moraTones: [.init(syllableIndex: 1, moraIndex: 1): .specified("H")]
        )
        let language = try Language(
            id: "lg", name: "Luganda", phonologicalForms: [form.id: form, repeated.id: repeated], phonology: phonology()
        )
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let bytes = try Data(contentsOf: url)
        let restored = try Language.load(from: url)
        XCTAssertEqual(language, restored)
        XCTAssertEqual(restored.phonologicalForms["naa"]?.moraTones, [first: .specified("H"), second: .toneless])
        XCTAssertNil(restored.phonologicalForms["synthetic"]?.moraTones[.init(syllableIndex: 1, moraIndex: 0)])
        XCTAssertEqual(restored.phonologicalForms["synthetic"]?.moraTones[.init(syllableIndex: 1, moraIndex: 1)], .specified("H"))
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(record["schemaVersion"] as? Int, 8)
        let entry = try XCTUnwrap(record["data"] as? [String: Any])
        let forms = try XCTUnwrap(entry["phonologicalForms"] as? [String: [String: Any]])
        let tones = try XCTUnwrap(forms["naa"]?["moraTones"] as? [[String: Any]])
        XCTAssertEqual(tones.compactMap { $0["moraIndex"] as? Int }, [0, 1])
        try restored.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        XCTAssertEqual(try JSONDecoder().decode(Language.self, from: JSONEncoder().encode(language)), language)
        XCTAssertEqual(try JSONDecoder().decode(PhonologicalForm.self, from: JSONEncoder().encode(form)), form)
    }

    func testMoraToneFilesLocateMalformedAnnotationsAndRejectEarlierVersions() throws {
        let profile = try phonology()
        let syllable = try longSyllable()
        let form = try PhonologicalForm(id: "f", syllables: [syllable, syllable])
        let entry = try jsonRecord(language(with: form, phonology: profile))
        var valid: [String: Any] = try jsonRecord(form)
        let base = ["data", "phonologicalForms", "f"]
        let tonePath = base + ["moraTones", "0"]
        let tone: [String: Any] = ["kind": "specified", "toneID": "H", "syllableIndex": 1, "moraIndex": 1]
        valid["moraTones"] = [tone]

        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        func file(_ form: [String: Any], in language: [String: Any], version: Int) throws {
            var entry = language
            entry["phonologicalForms"] = ["f": form]
            let root: [String: Any] = ["data": entry, "kind": "language", "schemaVersion": version]
            try JSONSerialization.data(withJSONObject: root).write(to: url)
        }
        func assertInvalid(_ path: [String], line: UInt = #line) {
            XCTAssertThrowsError(try Language.load(from: url), line: line) {
                switch $0 as? LanguageConfigurationError {
                case let .invalidField(languageID, actualPath, reason):
                    XCTAssertEqual(languageID, "lg", line: line)
                    XCTAssertEqual(actualPath, path, reason, line: line)
                default: XCTFail("Expected a located field error, got \($0)", line: line)
                }
            }
        }
        try file(valid, in: entry, version: 8)
        XCTAssertNoThrow(try Language.load(from: url))
        let changes: [(String, Any, [String])] = [
            ("moraIndex", 2, tonePath + ["moraIndex"]), ("syllableIndex", -1, tonePath + ["syllableIndex"]),
            ("toneID", "bad", tonePath + ["toneID"]), ("kind", "toneless", tonePath + ["toneID"]),
            ("extra", true, tonePath + ["extra"])
        ]
        try changes.forEach { key, value, path in
            var annotation = tone
            annotation[key] = value
            try file(valid.merging(["moraTones": [annotation]]) { _, new in new }, in: entry, version: 8)
            assertInvalid(path)
        }
        try file(valid.merging(["moraTones": [tone, tone]]) { _, new in new }, in: entry, version: 8)
        assertInvalid(base + ["moraTones", "1", "moraIndex"])
        try file(valid.merging(["syllableTones": [["kind": "toneless", "syllableIndex": 1]]]) { _, new in new }, in: entry, version: 8)
        assertInvalid(tonePath + ["syllableIndex"])
        try file(valid.filter { $0.key != "moraTones" }, in: entry, version: 8)
        assertInvalid(base + ["moraTones"])

        var noAnalysis = entry
        var local = try XCTUnwrap(entry["phonology"] as? [String: Any])
        local["moraicAnalysis"] = NSNull()
        noAnalysis["phonology"] = local
        try file(valid, in: noAnalysis, version: 8)
        assertInvalid(tonePath + ["moraIndex"])

        let withoutCount = try Phonology(
            phonemes: inventory, syllablePatterns: [:], toneIDs: ["H"],
            moraicAnalysis: MoraicAnalysis(nucleusMoras: [:], moraicCodas: [])
        )
        try file(valid, in: jsonRecord(language(with: form, phonology: withoutCount)), version: 8)
        assertInvalid(base + ["syllables", "1", "nucleus", "0"])

        let oldProfile = try Phonology(phonemes: inventory, syllablePatterns: [.onset: [[.id("n")]]], toneIDs: ["H"])
        let oldEntry = try jsonRecord(language(with: form, phonology: oldProfile))
        try file(valid, in: oldEntry, version: 7)
        assertInvalid(base + ["moraTones"])
    }
}

private extension MoraToneTests {
    var inventory: [String: Phoneme] {
        let vowel = Vowel(initialQuality: .init(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked))
        let nasal = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        return [
            "aa": .init(id: "aa", kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .long),
            "n": .init(id: "n", kind: .consonant(nasal), phonation: .modal, nasality: .nasal, quantity: .unmarked)
        ]
    }

    func jsonRecord<T: Encodable>(_ value: T) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }

    func language(with form: PhonologicalForm, phonology: Phonology) throws -> Language {
        try Language(id: "lg", name: "Luganda", phonologicalForms: [form.id: form], phonology: phonology)
    }

    func longSyllable() throws -> Syllable {
        try Syllable(nucleus: ["aa"], onset: ["n"], stress: .unannotated)
    }

    func phonology() throws -> Phonology {
        try Phonology(
            phonemes: inventory, syllablePatterns: [:], toneIDs: ["H"],
            moraicAnalysis: MoraicAnalysis(nucleusMoras: ["aa": .two], moraicCodas: [])
        )
    }
}
