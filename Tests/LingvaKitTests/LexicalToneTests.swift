import Foundation
import LingvaKit
import XCTest

final class LexicalToneTests: XCTestCase {
    func testAuthoredFormErrorsLocateRepeatedUnknownReferences() throws {
        let phonology = try Phonology(phonemes: inventory, toneIDs: ["M"])
        let syllable = try Syllable(nucleus: ["i"], stress: .unannotated)
        let invalid = try Syllable(nucleus: ["i", "q", "q"], stress: .unannotated)
        let badSegments = try PhonologicalForm(id: "segments", syllables: [syllable, syllable, invalid])
        let badTones = try PhonologicalForm(
            id: "tones", syllables: Array(repeating: syllable, count: 4),
            syllableTones: [3: .specified("X"), 0: .toneless, 2: .specified("X")]
        )

        let expected = PhonotacticError(syllableIndex: 2, constituent: .nucleus, position: 1, reason: .unknownPhoneme("q"))
        let examples: [(PhonologicalForm, LanguageConfigurationError)] = [
            (badSegments, .invalidFormPlacement(formID: "segments", violation: expected)),
            (badTones, .unknownToneAtSyllable(formID: "tones", syllableIndex: 2, id: "X"))
        ]
        try examples.forEach { form, error in
            XCTAssertThrowsError(try Language(id: "yo", name: "Yoruba", phonologicalForms: [form.id: form], phonology: phonology)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, error)
            }
        }
    }

    func testAuthoredFormsRejectInvalidReferencesAndBearersOnConstruction() throws {
        let phonology = try Phonology(phonemes: inventory, toneIDs: ["M"])
        let bi = try Syllable(nucleus: ["i"], onset: ["b"], stress: .unannotated)
        XCTAssertThrowsError(try PhonologicalForm(id: "empty", syllables: []))
        try [-1, 1].forEach { index in
            XCTAssertThrowsError(try PhonologicalForm(id: "invalid", syllables: [bi], syllableTones: [index: .toneless]))
        }

        let foreign = try Syllable(nucleus: ["u"], stress: .unannotated)
        let badTone = try PhonologicalForm(id: "bi", syllables: [bi], syllableTones: [0: .specified("L")])
        let badPhoneme = try PhonologicalForm(id: "u", syllables: [foreign])
        let valid = try PhonologicalForm(id: "bi", syllables: [bi])
        try [[badTone.id: badTone], [badPhoneme.id: badPhoneme], ["other": valid]].forEach { forms in
            XCTAssertThrowsError(try Language(id: "yo", name: "Yoruba", phonologicalForms: forms, phonology: phonology))
        }
    }

    func testDeclaredContourCategoryRoundTripsOnOneSyllableOccurrence() throws {
        let bi = try Syllable(nucleus: ["i"], onset: ["b"], stress: .unannotated)
        let form = try PhonologicalForm(id: "example", syllables: [bi, bi], syllableTones: [1: .specified("rising")])
        let language = try Language(
            id: "test", name: "Contour example", phonologicalForms: [form.id: form],
            phonology: Phonology(phonemes: inventory, toneIDs: ["rising"])
        )
        try withURL { url in
            try language.save(to: url)
            let loaded = try Language.load(from: url)
            XCTAssertEqual(loaded, language)
            let restored = try XCTUnwrap(loaded.phonologicalForms[form.id])
            XCTAssertNil(try restored.tone(at: 0))
            XCTAssertEqual(try restored.tone(at: 1), .specified("rising"))
        }
    }

    func testDirectLanguageCodingKeepsBothVersionSixFieldsForAFormOnlyLanguage() throws {
        let phonology = try Phonology(phonemes: inventory)
        let syllable = try Syllable(nucleus: ["i"], stress: .unannotated)
        let form = try PhonologicalForm(id: "f", syllables: [syllable])
        let language = try Language(id: "yo", name: "Yoruba", phonologicalForms: [form.id: form], phonology: phonology)
        let bytes = try JSONEncoder().encode(language)
        let decoder = JSONDecoder()
        XCTAssertEqual(try decoder.decode(Language.self, from: bytes), language)

        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        var missingForms = record
        XCTAssertNotNil(missingForms.removeValue(forKey: "phonologicalForms"))
        var missingTones = record
        var local = try XCTUnwrap(missingTones["phonology"] as? [String: Any])
        XCTAssertEqual(local.removeValue(forKey: "toneIDs") as? [String], [])
        missingTones["phonology"] = local

        try [missingForms, missingTones].forEach { invalid in
            let bytes = try JSONSerialization.data(withJSONObject: invalid)
            XCTAssertThrowsError(try decoder.decode(Language.self, from: bytes))
        }
    }

    func testDistinctVarietiesCanReuseFormAndPhonemeIDs() throws {
        let phonology = try Phonology(phonemes: inventory, toneIDs: ["H", "L"])
        let bi = try Syllable(nucleus: ["i"], onset: ["b"], stress: .unannotated)
        let languages = try [("north", "H"), ("south", "L")].map { id, tone in
            let form = try PhonologicalForm(id: "f", syllables: [bi], syllableTones: [0: .specified(tone)])
            return try Language(id: id, name: id, phonologicalForms: [form.id: form], phonology: phonology)
        }
        try withURL { url in
            try LanguageConfiguration(languages: languages).save(to: url)
            XCTAssertEqual(try LanguageConfiguration.load(from: url).languages, languages)
        }
    }

    func testFormOrToneAloneSelectsVersionSixAndMixedEntriesHaveLocalInventories() throws {
        let plain = try Phonology(phonemes: inventory)
        let tones = try Phonology(phonemes: inventory, toneIDs: ["rising"])
        let bi = try Syllable(nucleus: ["i"], onset: ["b"], stress: .unannotated)
        let form = try PhonologicalForm(id: "f", syllables: [bi])
        let withForm = try Language(id: "forms", name: "Forms only", phonologicalForms: [form.id: form], phonology: plain)
        let withTones = Language(id: "tones", name: "Tones only", phonology: tones)
        let legacy = Language(id: "legacy", name: "Earlier features", phonology: plain)

        try withURL { url in
            try [(withForm, 6), (withTones, 6), (legacy, 3)].forEach { language, version in
                try language.save(to: url)
                XCTAssertEqual(try readJSON(at: url)["schemaVersion"] as? Int, version)
                XCTAssertEqual(try Language.load(from: url), language)
            }
            let languages = [withTones, withForm, legacy]
            try LanguageConfiguration(languages: languages).save(to: url)
            let saved = try readJSON(at: url)
            let entries = try XCTUnwrap(saved["data"] as? [[String: Any]])
            XCTAssertEqual(try LanguageConfiguration.load(from: url).languages, languages)
            try entries.forEach { entry in
                XCTAssertNotNil(entry["phonologicalForms"] as? [String: Any])
                let phonology = try XCTUnwrap(entry["phonology"] as? [String: Any])
                XCTAssertNotNil(phonology["toneIDs"] as? [String])
            }

            // "rising" is declared by the first language only.
            let foreignTone: [[String: Any]] = [["syllableIndex": 0, "kind": "specified", "toneID": "rising"]]
            var changed = entries
            let forms = try XCTUnwrap(changed[1]["phonologicalForms"] as? [String: [String: Any]])
            let record = try XCTUnwrap(forms["f"])
            changed[1]["phonologicalForms"] = ["f": record.merging(["syllableTones": foreignTone]) { _, new in new }]
            let mutated = saved.merging(["data": changed]) { _, new in new }
            try JSONSerialization.data(withJSONObject: mutated).write(to: url)
            assertInvalid(at: url, language: "forms", path: ["data", "1", "phonologicalForms", "f", "syllableTones", "0", "toneID"])
        }
    }

    func testLegacyConfigurationsAcquireEmptyFormsAndToneInventory() throws {
        let phonemes = try json(inventory)
        let collections = #""classRules":{},"elsewherePhones":{},"phonemeClasses":{},"phonemeRules":{}"#
        let versions = [
            (1, #""phonemes":\#(try json(Array(inventory.values)))"#),
            (2, #""phonology":{"phonemes":\#(phonemes),"allophonicRules":[]}"#),
            (3, #""phonology":{"phonemes":\#(phonemes),"allophonicRules":{}}"#),
            (4, #""phonology":{"phonemes":\#(phonemes),"allophonicRules":{}}"#),
            (5, #""phonology":{"phonemes":\#(phonemes),\#(collections)}"#)
        ]
        try withURL { url in
            try versions.forEach { version, fields in
                let file = #"{"schemaVersion":\#(version),"kind":"language","data":{"id":"yo","name":"Yoruba",\#(fields)}}"#
                try Data(file.utf8).write(to: url)
                let language = try Language.load(from: url)
                XCTAssertEqual(Set(language.phonology.phonemes.keys), ["b", "i"])
                XCTAssertTrue(language.phonologicalForms.isEmpty)
                XCTAssertTrue(language.phonology.toneIDs.isEmpty)
            }
        }
    }

    func testSparseUnknownToneReportsSourceEntryAndBearerSyllable() throws {
        let phonology = try Phonology(phonemes: inventory, toneIDs: ["M"])
        let syllable = try Syllable(nucleus: ["i"], stress: .unannotated)
        let form = try PhonologicalForm(id: "f", syllables: Array(repeating: syllable, count: 3), syllableTones: [2: .specified("M")])
        let language = try Language(id: "yo", name: "Yoruba", phonologicalForms: [form.id: form], phonology: phonology)
        try withURL { url in
            try language.save(to: url)
            var file = try readJSON(at: url)
            var entry = try XCTUnwrap(file["data"] as? [String: Any])
            var profile = try XCTUnwrap(entry["phonology"] as? [String: Any])
            profile["toneIDs"] = []
            entry["phonology"] = profile
            file["data"] = entry
            try JSONSerialization.data(withJSONObject: file).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                    languageID: "yo", path: ["data", "phonologicalForms", "f", "syllableTones", "0", "toneID"],
                    reason: "form `f` refers to unknown tone `M` at syllable 2"
                ))
            }
        }
    }

    func testVersionFiveRejectsBothVersionSixFields() throws {
        let original = #"""
            {"schemaVersion":5,"kind":"language","data":{"id":"yo","name":"Yoruba","phonology":{
                "phonemes":\#(try json(inventory)),"phonemeClasses":{},"classRules":{},"phonemeRules":{},"elsewherePhones":{}}}}
            """#
        let changes = [
            (#""phonology":{"#, #""phonologicalForms":{},"phonology":{"#, ["data", "phonologicalForms"]),
            (#""phonemes":"#, #""toneIDs":[],"phonemes":"#, ["data", "phonology", "toneIDs"])
        ]
        try withURL { url in
            try changes.forEach { field, added, path in
                let file = original.replacingOccurrences(of: field, with: added)
                XCTAssertNotEqual(file, original)
                try Data(file.utf8).write(to: url)
                assertInvalid(at: url, language: "yo", path: path)
            }
        }
    }

    func testVersionSixLocatesInvalidFormFieldsAndReferences() throws {
        let annotations = #"[{"syllableIndex":0,"kind":"specified","toneID":"M"}]"#
        let syllables = #"[{"onset":["b"],"nucleus":["i"],"coda":[],"stress":"unannotated"}]"#
        let form = #"{"id":"f","syllables":\#(syllables),"syllableTones":\#(annotations)}"#
        let file = #"""
            {"schemaVersion":6,"kind":"language","data":{"id":"yo","name":"Yoruba","phonology":{
                "phonemes":\#(try json(inventory)),"phonemeClasses":{},"classRules":{},"phonemeRules":{},"elsewherePhones":{},"toneIDs":["M"]},
                "phonologicalForms":{"f":\#(form)}}}
            """#
        let base = ["data", "phonologicalForms", "f"]
        let tone = base + ["syllableTones", "0"]
        let mutations: [(String, String, [String])] = [
            (#""toneIDs":["M"]"#, #""toneIDs":["M","M"]"#, ["data", "phonology", "toneIDs", "1"]),
            (#","toneIDs":["M"]"#, "", ["data", "phonology", "toneIDs"]),
            (#","phonologicalForms":{"f":\#(form)}"#, "", ["data", "phonologicalForms"]),
            (#""f":\#(form)"#, #""f":\#(form),"f":\#(form)"#, ["data", "phonologicalForms", "f"]),
            (#""id":"f""#, #""id":"other""#, base + ["id"]),
            (syllables, "[]", base + ["syllables"]),
            (#","syllableTones":\#(annotations)"#, "", base + ["syllableTones"]),
            (#""nucleus":["i"]"#, #""nucleus":[]"#, base + ["syllables", "0", "nucleus"]),
            (#""onset":["b"]"#, #""onset":["b","missing"]"#, base + ["syllables", "0", "onset", "1"]),
            (#""syllableIndex":0"#, #""syllableIndex":1"#, tone + ["syllableIndex"]),
            (#""toneID":"M""#, #""toneID":"missing""#, tone + ["toneID"]),
            (#","toneID":"M""#, "", tone + ["toneID"]),
            (#""kind":"specified""#, #""kind":"toneless""#, tone + ["toneID"]),
            (#""kind":"specified""#, #""kind":"any""#, tone + ["kind"]),
            (#""kind":"specified""#, #""kind":"specified","kind":"toneless""#, tone + ["kind"]),
            (#""syllableIndex":0"#, #""syllableIndex":0,"position":1"#, tone + ["position"]),
            (annotations, #"[{"syllableIndex":0,"kind":"toneless"},{"syllableIndex":0,"kind":"specified","toneID":"M"}]"#,
             base + ["syllableTones", "1", "syllableIndex"])
        ]
        try withURL { url in
            try Data(file.utf8).write(to: url)
            XCTAssertNoThrow(try Language.load(from: url))
            let compact = file.components(separatedBy: .whitespacesAndNewlines).joined()
            try mutations.forEach { original, replacement, expectedPath in
                let invalid = compact.replacingOccurrences(of: original, with: replacement)
                XCTAssertNotEqual(invalid, compact, original)
                try Data(invalid.utf8).write(to: url)
                assertInvalid(at: url, language: "yo", path: expectedPath)
            }
        }
    }

    func testYorubaTonesAndSyntheticRepeatedBearersRoundTrip() throws {
        // Maddieson, WALS chapter 13, §1: bí ‘give birth’, bī ‘ask’, bì ‘vomit’.
        let bi = try Syllable(nucleus: ["i"], onset: ["b"], stress: .unannotated)
        let examples = ["give-birth": "H", "ask": "M", "vomit": "L"]
        let phonology = try Phonology(phonemes: inventory, toneIDs: Set(examples.values))
        var forms = try Dictionary(uniqueKeysWithValues: examples.map { id, tone in
            try (id, PhonologicalForm(id: id, syllables: [bi], syllableTones: [0: .specified(tone)]))
        })
        let repeated = Array(repeating: bi, count: 3)
        forms["first"] = try PhonologicalForm(id: "first", syllables: repeated, syllableTones: [2: .toneless, 0: .specified("M")])
        forms["second"] = try PhonologicalForm(id: "second", syllables: repeated, syllableTones: [2: .toneless, 1: .specified("M")])
        let language = try Language(id: "yo", name: "Yoruba", phonologicalForms: forms, phonology: phonology)

        try withURL { url in
            try language.save(to: url)
            let bytes = try Data(contentsOf: url)
            let saved = try Language.load(from: url)
            XCTAssertEqual(saved, language)
            XCTAssertEqual(saved.phonology.toneIDs, Set(examples.values))
            XCTAssertEqual(Set(saved.phonology.phonemes.keys), ["b", "i"])
            try examples.forEach { id, tone in
                let form = try XCTUnwrap(saved.phonologicalForms[id])
                XCTAssertEqual(form.syllables, [bi])
                XCTAssertEqual(form.syllableTones, [0: .specified(tone)])
            }
            let first = try XCTUnwrap(saved.phonologicalForms["first"])
            let second = try XCTUnwrap(saved.phonologicalForms["second"])
            XCTAssertEqual(first.syllables, second.syllables)
            XCTAssertEqual(first.syllableTones, [0: .specified("M"), 2: .toneless])
            XCTAssertEqual(second.syllableTones, [1: .specified("M"), 2: .toneless])
            XCTAssertNil(try first.tone(at: 1))
            XCTAssertEqual(try first.tone(at: 2), .toneless)
            XCTAssertThrowsError(try first.tone(at: 3))
            let data = try XCTUnwrap(readJSON(at: url)["data"] as? [String: Any])
            let phonology = try XCTUnwrap(data["phonology"] as? [String: Any])
            XCTAssertEqual(phonology["toneIDs"] as? [String], ["H", "L", "M"])
            let records = try XCTUnwrap(data["phonologicalForms"] as? [String: [String: Any]])
            let tones = try XCTUnwrap(records["second"]?["syllableTones"] as? [[String: Any]])
            XCTAssertEqual(tones.compactMap { $0["syllableIndex"] as? Int }, [1, 2])
            try saved.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}

private extension LexicalToneTests {
    func assertInvalid(at url: URL, language: String, path: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try LanguageConfiguration.load(from: url), file: file, line: line) { error in
            switch error as? LanguageConfigurationError {
            case let .invalidField(languageID, actualPath, reason):
                XCTAssertEqual(languageID, language, file: file, line: line)
                XCTAssertEqual(actualPath, path, reason, file: file, line: line)
            default: XCTFail("Expected a located field error, got \(error)", file: file, line: line)
            }
        }
    }

    var inventory: [String: Phoneme] {
        let stop = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let vowel = Vowel(initialQuality: .init(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        return [
            "b": Phoneme(id: "b", kind: .consonant(stop), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "i": Phoneme(id: "i", kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .unmarked)
        ]
    }

    func json<T: Encodable>(_ value: T) throws -> String {
        String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }

    func readJSON(at url: URL) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    func withURL(_ body: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try body(url)
    }
}
