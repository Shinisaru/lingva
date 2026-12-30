import Foundation
import LingvaKit
import XCTest

final class ForbiddenJunctureConfigurationTests: XCTestCase {
    func testVersionSixteenRoundTripsAlongsideAnOlderProfileAndStoredPhrase() throws {
        let phonology = try example()
        let form = try PhonologicalForm(id: "009", syllables: [Syllable(nucleus: ["a"], stress: .unstressed)])
        let phrase = try PhonologicalPhrase(id: "001", forms: [form.id], boundaries: [])
        let language = try Language(id: "new", name: "New", phonologicalForms: [form.id: form],
                                    phonologicalPhrases: [phrase.id: phrase], phonology: phonology)
        let old = try Language(id: "old", name: "Old", phonology: Phonology(phonemes: inventory))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try LanguageConfiguration(languages: [old, language]).save(to: file)
        let bytes = try Data(contentsOf: file)
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        XCTAssertEqual(record["schemaVersion"] as? Int, 16)
        let entries = try XCTUnwrap(record["data"] as? [Object])
        let first = try XCTUnwrap(entries[0]["phonology"] as? Object)
        XCTAssertEqual((first["forbiddenJunctures"] as? [Object])?.count, 0)
        let saved = try LanguageConfiguration.load(from: file)
        XCTAssertEqual(saved.languages, [old, language])
        try saved.save(to: file)
        XCTAssertEqual(try Data(contentsOf: file), bytes)
        try saved.languages[0].save(to: file)
        let downlevel = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Object)
        XCTAssertEqual(downlevel["schemaVersion"] as? Int, 3)

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let bare = try encoder.encode(language)
        XCTAssertEqual(try decoder.decode(Language.self, from: bare), language)
    }

    func testRequiredFieldsAndVersionGuards() throws {
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(declarations)) as? [Object])
        try checkFile(rows: nil, at: [])
        try checkFile(rows: NSNull(), at: [])
        try checkFile(rows: [], version: 15, at: [])
        try ["kind", "left", "right", "scope"].forEach { key in
            var invalid = rows[0]
            invalid.removeValue(forKey: key)
            try checkFile(rows: [rows[1], invalid], at: ["1", key])
        }
        try checkFile(rows: [rows[0].merging(["scope": "middle"]) { $1 }], at: ["0", "scope"])
        try checkFile(rows: [rows[0].merging(["extra": true]) { $1 }], at: ["0", "extra"])
        var bare = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(example())) as? Object)
        bare.removeValue(forKey: "phrasePhonology")
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: JSONSerialization.data(withJSONObject: bare))) { error in
            guard case let DecodingError.keyNotFound(key, _) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(key.stringValue, "phrasePhonology")
        }
    }

    func testDuplicateDeclarationsAndDanglingReferencesRetainTheirRowAndSide() throws {
        let badReferences: [(ForbiddenJuncture, [String])] = [
            (declarations[0], ["1"]),
            (.init(kind: .onsetNucleus, left: .id("missing"), right: .id("a")), ["1", "left", "value"]),
            (.init(kind: .codaOnset, left: .id("a"), right: .memberOf("missing")), ["1", "right", "value"])
        ]
        try badReferences.forEach { declaration, tail in
            let rows = [declarations[0], declaration]
            XCTAssertThrowsError(try example(rows)) { error in
                guard case let LanguageConfigurationError.invalidField(_, path, _) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(path, ["forbiddenJunctures"] + tail)
            }
            let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(rows))
            try checkFile(rows: json, at: tail)
            var bare = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(example())) as? Object)
            bare["forbiddenJunctures"] = json
            XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: JSONSerialization.data(withJSONObject: bare))) { error in
                guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(context.codingPath.map(\.intValue), [nil, 1] + Array(repeating: nil, count: tail.count - 1))
            }
        }
    }
}

private extension ForbiddenJunctureConfigurationTests {
    typealias Object = [String: Any]

    func checkFile(rows: Any?, version: Int = 16, at tail: [String], line: UInt = #line) throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let language = try Language(id: "new", name: "New", phonology: example())
        var entry = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(language)) as? Object)
        var profile = try XCTUnwrap(entry["phonology"] as? Object)
        profile["forbiddenJunctures"] = rows
        entry["phonology"] = profile
        let document: Object = ["kind": "language", "schemaVersion": version, "data": entry]
        try JSONSerialization.data(withJSONObject: document).write(to: file)
        XCTAssertThrowsError(try Language.load(from: file), line: line) { error in
            guard case let LanguageConfigurationError.invalidField(id, path, reason) = error else { return XCTFail("\(error)", line: line) }
            XCTAssertEqual(id, "new", line: line)
            XCTAssertEqual(path, ["data", "phonology", "forbiddenJunctures"] + tail, reason, line: line)
        }
    }

    var declarations: [ForbiddenJuncture] {
        [.init(kind: .nucleusCoda, left: .memberOf("vowels"), right: .id("a"), scope: .wordFinal),
         .init(kind: .onsetNucleus, left: .id("a"), right: .feature(.isVowel), scope: .wordInitial)]
    }

    func example(_ rules: [ForbiddenJuncture]? = nil) throws -> Phonology {
        try Phonology(phonemeClasses: ["vowels": .init(id: "vowels", predicates: [.isVowel])], phonemes: inventory,
                      forbiddenJunctures: rules ?? declarations)
    }

    var inventory: [Phoneme.ID: Phoneme] { ["a": PhonemeFixture.vowel(id: "a")] }
}
