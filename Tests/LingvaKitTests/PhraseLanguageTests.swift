import Foundation
import LingvaKit
import XCTest

final class PhraseLanguageTests: XCTestCase {
    func testStoredReadingsPreserveLiteralIDsAndReferenceRepeatedWordOccurrences() throws {
        let language = try example()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let bytes = try Data(contentsOf: url)
        let restored = try Language.load(from: url)
        XCTAssertEqual(restored, language)
        try restored.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        let connected = try restored.trace(phraseID: "reading_one")
        let blocked = try restored.trace(phraseID: "readingOne")
        XCTAssertEqual(connected.wordTraces, blocked.wordTraces)
        XCTAssertEqual(connected.prosody.tones, [[.specified("B")], [.specified("A")]])
        XCTAssertEqual(blocked.prosody.tones, [[.specified("A")], [.specified("A")]])
        XCTAssertEqual(connected.prosody.intonation.first?.surfaceAnchor, .syllable(word: 1, syllable: 0))
        XCTAssertEqual(try restored.realize(phraseID: "reading_one"), connected.syllables)
        XCTAssertThrowsError(try restored.realize(phraseID: "absent")) {
            XCTAssertEqual($0 as? Language.UnknownPhraseError, .init(phraseID: "absent"))
        }
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode(Language.self, from: encoder.encode(language)), language)
    }

    func testMissingReferencesAndMismatchedPhraseIDIdentifyTheStoredReading() throws {
        let language = try example()
        let mutations: [(String, Any, [String])] = [
            ("id", "missing", ["id"]),
            ("forms", ["a", "missing"], ["forms", "1"]),
            ("intonation", [["label": "unknown", "anchor": ["kind": "boundary", "index": 2]]], ["intonation", "0", "label"]),
            ("intonation", [["label": "accent", "anchor": ["kind": "syllable", "word": 1, "syllable": 8]]],
             ["intonation", "0", "anchor", "syllable"])
        ]
        let entry = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(language)) as? Object)
        let phrases = try XCTUnwrap(entry["phonologicalPhrases"] as? [String: Object])
        let reading = try XCTUnwrap(phrases["reading_one"])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try mutations.forEach { key, invalid, tail in
            var mutated = entry
            mutated["phonologicalPhrases"] = ["reading_one": reading.merging([key: invalid]) { $1 }]
            let file: Object = ["kind": "language", "schemaVersion": 15, "data": mutated]
            try JSONSerialization.data(withJSONObject: file).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                guard case let LanguageConfigurationError.invalidField(id, path, _) = error else { return XCTFail("Unexpected error: \(error)") }
                XCTAssertEqual(id, language.id)
                XCTAssertEqual(path, ["data", "phonologicalPhrases", "reading_one"] + tail)
            }
        }
        let orphan = try PhonologicalPhrase(id: "007", forms: ["absent"], boundaries: [])
        XCTAssertThrowsError(try Language(id: "test", name: "Test", phonologicalForms: [:], phonologicalPhrases: ["007": orphan],
                                          phonology: language.phonology)) { error in
            guard case let LanguageConfigurationError.invalidField(_, path, _) = error else { return XCTFail("Unexpected error: \(error)") }
            XCTAssertEqual(path, ["phonologicalPhrases", "007", "forms", "0"])
        }
    }

    func testDirectPhraseErrorsIdentifyLanguageReadingAndFailingField() throws {
        let language = try example()
        let cases: [([String], [PhonologicalPhrase.Event], [String])] = [
            (["a", "missing"], [], ["forms", "1"]),
            (["a", "a"], [.init(label: "missing", anchor: .boundary(2))], ["intonation", "0", "label"]),
            (["a", "a"], [.init(label: "accent", anchor: .syllable(word: 1, syllable: 8))], ["intonation", "0", "anchor", "syllable"])
        ]
        try cases.forEach { forms, events, tail in
            let phrase = try PhonologicalPhrase(id: "009", forms: forms, boundaries: [.word], intonation: events)
            let check: (Error) -> Void = { error in
                guard case let LanguageConfigurationError.invalidField(id, path, _) = error else {
                    return XCTFail("Unexpected error: \(error)")
                }
                XCTAssertEqual(id, language.id)
                XCTAssertEqual(path, ["phonologicalPhrases", "009"] + tail)
            }
            XCTAssertThrowsError(try language.realize(phrase: phrase)) { check($0) }
            XCTAssertThrowsError(try language.trace(phrase: phrase)) { check($0) }
        }
    }

    func testMalformedNumericPhraseIDKeepsItsKeyAndTypedEventIndex() throws {
        let language = try example()
        var entry = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(language)) as? Object)
        let phrases = try XCTUnwrap(entry["phonologicalPhrases"] as? [String: Object])
        var reading = try XCTUnwrap(phrases["reading_one"])
        reading["id"] = "007"
        reading["intonation"] = [["label": "accent", "anchor": ["kind": "syllable", "word": -1, "syllable": 0]]]
        entry["phonologicalPhrases"] = ["007": reading]
        let bytes = try JSONSerialization.data(withJSONObject: entry)
        XCTAssertThrowsError(try JSONDecoder().decode(Language.self, from: bytes)) { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("Unexpected error: \(error)") }
            XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue },
                           ["phonologicalPhrases", "007", "intonation", "0", "anchor", "word"])
            XCTAssertEqual(context.codingPath.map(\.intValue), [nil, nil, nil, 0, nil, nil])
        }
    }

    func testVersionedTonallyAnnotatedFormRequiresExactToneKey() throws {
        let language = try example()
        var record = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(language)) as? Object)
        var forms = try XCTUnwrap(record["phonologicalForms"] as? [String: Object])
        forms["a"]?["syllableTones"] = [["kind": "specified", "syllableIndex": 0, "toneId": "A"]]
        record["phonologicalForms"] = forms
        let file: Object = ["kind": "language", "schemaVersion": 15, "data": record]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        XCTAssertThrowsError(try Language.load(from: url)) { error in
            guard case let LanguageConfigurationError.invalidField(_, path, _) = error else { return XCTFail("Unexpected error: \(error)") }
            XCTAssertEqual(path, ["data", "phonologicalForms", "a", "syllableTones", "0", "toneId"])
        }
    }

    func testRightEdgeEventRequiresAKnownRightBoundary() throws {
        let language = try example()
        let reading = try PhonologicalPhrase(id: "end", forms: ["a"], boundaries: [],
                                             intonation: [.init(label: "edge", anchor: .boundary(1))])
        XCTAssertEqual(try language.trace(phrase: reading).prosody.intonation.first?.surfaceAnchor, .boundary(1))
        XCTAssertThrowsError(try language.trace(phrase: reading, openRight: true))
        XCTAssertThrowsError(try language.realize(phrase: reading, openRight: true))
    }

    func testPhrasesSelectSchemaFifteenEvenWithoutAnyPhraseRules() throws {
        let form = try PhonologicalForm(id: "a", syllables: [Syllable(nucleus: ["a"], stress: .unstressed)])
        let phrase = try PhonologicalPhrase(id: "a", forms: ["a"], boundaries: [])
        let language = try Language(id: "test", name: "Test", phonologicalForms: [form.id: form], phonologicalPhrases: [phrase.id: phrase],
                                    phonology: Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")]))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        XCTAssertEqual(file["schemaVersion"] as? Int, 15)
        XCTAssertEqual(try Language.load(from: url), language)
        var entry = try XCTUnwrap(file["data"] as? Object)
        var phonology = try XCTUnwrap(entry["phonology"] as? Object)
        XCTAssertTrue(phonology["phrasePhonology"] is NSNull)
        entry.removeValue(forKey: "phonologicalPhrases")
        file["data"] = entry
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        XCTAssertThrowsError(try Language.load(from: url))
        entry["phonologicalPhrases"] = Object()
        phonology.removeValue(forKey: "phrasePhonology")
        entry["phonology"] = phonology
        file["schemaVersion"] = 14
        file["data"] = entry
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        XCTAssertThrowsError(try Language.load(from: url))
        file = ["kind": "language", "schemaVersion": 1, "data": ["id": "test", "phonologicalPhrases": Object()]]
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        XCTAssertThrowsError(try Language.load(from: url)) { error in
            guard case let LanguageConfigurationError.invalidField(_, path, _) = error else { return XCTFail("Unexpected error: \(error)") }
            XCTAssertEqual(path, ["data", "phonologicalPhrases"])
        }
    }
}

private extension PhraseLanguageTests {
    typealias Object = [String: Any]

    func example() throws -> Language {
        let form = try PhonologicalForm(id: "a", syllables: [Syllable(nucleus: ["a"], stress: .primary)], syllableTones: [0: .specified("A")])
        let events = [PhonologicalPhrase.Event(label: "accent", anchor: .syllable(word: 1, syllable: 0))]
        let first = try PhonologicalPhrase(id: "reading_one", forms: [form.id, form.id], boundaries: [.word], intonation: events)
        let second = try PhonologicalPhrase(id: "readingOne", forms: first.forms, boundaries: [.prosodicBreak], intonation: events)
        let profile = try PhrasePhonology(accentLabels: ["accent"], boundaryLabels: ["edge"], toneRules: [.init(target: "A", following: "A", output: "B")])
        let phonology = try Phonology(phonemes: [form.id: PhonemeFixture.vowel(id: form.id)], toneIDs: ["A", "B"], phrasePhonology: profile)
        return try Language(id: "test", name: "Test", phonologicalForms: [form.id: form],
                            phonologicalPhrases: [first.id: first, second.id: second], phonology: phonology)
    }
}
