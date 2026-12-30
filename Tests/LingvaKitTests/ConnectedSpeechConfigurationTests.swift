import Foundation
import LingvaKit
import XCTest

final class ConnectedSpeechConfigurationTests: XCTestCase {
    func testBareConnectedSpeechRequiresEarlierPhonologyFields() throws {
        let language = try variety()
        let encoded = try JSONEncoder().encode(language)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? JSON)
        var phonology = try XCTUnwrap(object["phonology"] as? JSON)
        var profile = try XCTUnwrap(phonology["phrasePhonology"] as? JSON)
        let rules = try XCTUnwrap(profile["connectedSpeechRules"] as? [JSON])
        let ban = try NonlocalPhonotacticRule(id: "no-adjacent-vowels", domain: .word, left: .id("a"), right: .id("a"),
                                             order: .listed, minimumIntervening: 0, maximumIntervening: 0, effect: .forbidden)
        phonology["nonlocalRules"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode([ban]))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try [[], rules].forEach { rows in
            profile["connectedSpeechRules"] = rows
            phonology["phrasePhonology"] = profile
            object["phonology"] = phonology
            var file: JSON = ["kind": "language", "schemaVersion": 23, "data": object]
            try JSONSerialization.data(withJSONObject: file).write(to: url)
            let bare = try JSONDecoder().decode(Phonology.self, from: JSONSerialization.data(withJSONObject: phonology))
            let saved = try Language.load(from: url)
            XCTAssertEqual(try bare.evaluatePhonotactics(of: ["a", "a"]).violations.map(\.ruleID), [ban.id])
            XCTAssertEqual(saved.phonology, bare)
            try saved.save(to: url)
            XCTAssertEqual(try version(of: Data(contentsOf: url)), rows.isEmpty ? 22 : 23)

            try ["alternatingSecondaryStress", "nonlocalRules"].forEach { field in
                var incomplete = phonology
                incomplete.removeValue(forKey: field)
                object["phonology"] = incomplete
                file["data"] = object
                let bareBytes = try JSONSerialization.data(withJSONObject: incomplete)
                XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: bareBytes)) { error in
                    guard case let DecodingError.keyNotFound(key, context) = error else { return XCTFail("\(error)") }
                    XCTAssertEqual(key.stringValue, field)
                    XCTAssertTrue(context.codingPath.isEmpty)
                }
                let bytes = try JSONSerialization.data(withJSONObject: object)
                XCTAssertThrowsError(try JSONDecoder().decode(Language.self, from: bytes)) { error in
                    guard case let DecodingError.keyNotFound(key, context) = error else { return XCTFail("\(error)") }
                    XCTAssertEqual(key.stringValue, field)
                    XCTAssertEqual(context.codingPath.map(\.stringValue), ["phonology"])
                }
                try JSONSerialization.data(withJSONObject: file).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url)) { error in
                    guard case let .invalidField(id, path, _) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
                    XCTAssertEqual(id, language.id)
                    XCTAssertEqual(path, ["data", "phonology", field])
                }
            }
        }
    }

    func testConstructingAConfigurationRejectsDanglingConnectedSpeechSelectors() throws {
        let source = try variety()
        let language = Language(id: "dangling", name: "Dangling", phonology: source.phonology)
        let path = ["phonology", "phrasePhonology", "connectedSpeechRules", "0", "following", "forms"]
        func check(_ error: Error, path: [String]) {
            guard case let .invalidField(id, actual, reason) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
            XCTAssertEqual(id, language.id)
            XCTAssertEqual(actual, path)
            XCTAssertTrue(reason.contains("03"))
        }
        XCTAssertThrowsError(try Language(id: language.id, name: language.name, phonologicalForms: [:], phonology: language.phonology)) {
            check($0, path: path)
        }
        XCTAssertThrowsError(try LanguageConfiguration(languages: [language])) {
            check($0, path: ["data"] + path)
        }
        XCTAssertThrowsError(try LanguageConfiguration(entries: [.init(language: source), .init(language: language)])) {
            check($0, path: ["data", "1"] + path)
        }
    }

    func testMixedConfigurationRoundTripsAndRetainsEachMinimumVersion() throws {
        let connected = try variety()
        let earlier = Language(id: "earlier", name: "Earlier", phonology: try Phonology(
            phonemes: inventory, nonlocalRules: [pairRule()]
        ))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try LanguageConfiguration(languages: [earlier, connected]).save(to: url)
        let bytes = try Data(contentsOf: url)
        XCTAssertEqual(try version(of: bytes), 23)
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.languages, [earlier, connected])
        try reopened.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        try reopened.languages[0].save(to: url)
        XCTAssertEqual(try version(of: Data(contentsOf: url)), 22)
        try reopened.languages[1].save(to: url)
        XCTAssertEqual(try version(of: Data(contentsOf: url)), 23)
    }

    func testSelectorsMatchTheLiteralEmptyFormIDButRequireNonemptySets() throws {
        let only = try ConnectedSpeechRule(id: "only", edit: .insertOnset(Phone("z")), preceding: .only([""]))
        let excluding = try ConnectedSpeechRule(id: "excluding", edit: .insertOnset(Phone("s")), preceding: .excluding([""]))
        let profile = try PhrasePhonology(connectedSpeechRules: [only, excluding])
        let phonology = try Phonology(phonemes: inventory, phrasePhonology: profile)
        let word = [try Syllable(nucleus: ["a"], stress: .unstressed)]
        let empty = try PhonologicalForm(id: "", syllables: word)
        let other = try PhonologicalForm(id: "other", syllables: word)
        let language = try Language(id: "literal", name: "Literal", phonologicalForms: [empty.id: empty, other.id: other],
                                    phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let reopened = try Language.load(from: url)
        XCTAssertEqual(reopened, language)
        let onlyReading = try PhonologicalPhrase(id: "only", forms: [empty.id, other.id], boundaries: [.word])
        let excludingReading = try PhonologicalPhrase(id: "excluding", forms: [other.id, empty.id], boundaries: [.word])
        XCTAssertEqual(try reopened.realize(phrase: onlyReading)[1][0].onset, [.realized(Phone("z"))])
        XCTAssertEqual(try reopened.realize(phrase: excludingReading)[1][0].onset, [.realized(Phone("s"))])
        XCTAssertThrowsError(try ConnectedSpeechRule(id: "empty", edit: .insertOnset(Phone("z")), preceding: .only([])))
        XCTAssertThrowsError(try ConnectedSpeechRule(id: "empty", edit: .insertOnset(Phone("z")), following: .excluding([])))
    }

    func testUnknownSelectorFormsPreserveEachAuthoredArrayIndex() throws {
        let source = try variety()
        let word = [try Syllable(nucleus: ["a"], stress: .unstressed)]
        let forms = try ["007", "008"].reduce(into: source.phonologicalForms) {
            $0[$1] = try PhonologicalForm(id: $1, syllables: word)
        }
        let language = try Language(id: source.id, name: source.name, phonologicalForms: forms, phonology: source.phonology)
        let encoded = try JSONEncoder().encode(language)
        var entry = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? JSON)
        var phonology = try XCTUnwrap(entry["phonology"] as? JSON)
        var profile = try XCTUnwrap(phonology["phrasePhonology"] as? JSON)
        let rules = try XCTUnwrap(profile["connectedSpeechRules"] as? [JSON])
        let rule = try XCTUnwrap(rules.first)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try ["preceding", "following"].forEach { role in
            let selector: JSON = ["kind": "only", "forms": ["008", "009", "007"]]
            profile["connectedSpeechRules"] = [rule.merging([role: selector]) { _, new in new }]
            phonology["phrasePhonology"] = profile
            entry["phonology"] = phonology
            let path = ["phonology", "phrasePhonology", "connectedSpeechRules", "0", role, "forms", "1"]
            let bytes = try JSONSerialization.data(withJSONObject: entry)
            XCTAssertThrowsError(try JSONDecoder().decode(Language.self, from: bytes)) { error in
                guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }, path)
                XCTAssertEqual(context.codingPath.last?.intValue, 1)
                XCTAssertTrue(context.debugDescription.contains("009"))
            }
            let document: JSON = ["kind": "language", "schemaVersion": 23, "data": entry]
            try JSONSerialization.data(withJSONObject: document).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                guard case let .invalidField(id, actual, reason) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
                XCTAssertEqual(id, language.id)
                XCTAssertEqual(actual, ["data"] + path)
                XCTAssertTrue(reason.contains("009"))
            }
        }

        profile["connectedSpeechRules"] = [rule.merging(["following": ["kind": "only", "forms": ["008", "007"]]]) { _, new in new }]
        phonology["phrasePhonology"] = profile
        entry["phonology"] = phonology
        let decodedUnsorted = try JSONDecoder().decode(Language.self, from: JSONSerialization.data(withJSONObject: entry))
        profile["connectedSpeechRules"] = [rule.merging(["following": ["kind": "only", "forms": ["007", "008"]]]) { _, new in new }]
        phonology["phrasePhonology"] = profile
        entry["phonology"] = phonology
        let decodedSorted = try JSONDecoder().decode(Language.self, from: JSONSerialization.data(withJSONObject: entry))
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        XCTAssertEqual(decodedSorted, decodedUnsorted)
        XCTAssertEqual(try encoder.encode(decodedSorted), try encoder.encode(decodedUnsorted))
    }

    func testVersionGateAndMalformedDeclarationsLocateTheRule() throws {
        let language = try variety()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? JSON)
        let entry = try XCTUnwrap(document["data"] as? JSON)
        let phonology = try XCTUnwrap(entry["phonology"] as? JSON)
        let profile = try XCTUnwrap(phonology["phrasePhonology"] as? JSON)
        let rules = try XCTUnwrap(profile["connectedSpeechRules"] as? [JSON])
        let rule = try XCTUnwrap(rules.first)

        func check(_ input: JSON, path: [String], reasonIncludes description: String) throws {
            try JSONSerialization.data(withJSONObject: input).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                guard case let .invalidField(id, actual, reason) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
                XCTAssertEqual(id, language.id)
                XCTAssertEqual(actual, ["data", "phonology", "phrasePhonology", "connectedSpeechRules"] + path)
                XCTAssertTrue(reason.contains(description), reason)
            }
        }

        func replacingRules(with rules: [JSON]) -> JSON {
            let changedProfile = profile.merging(["connectedSpeechRules": rules]) { _, new in new }
            let changedPhonology = phonology.merging(["phrasePhonology": changedProfile]) { _, new in new }
            let changedEntry = entry.merging(["phonology": changedPhonology]) { _, new in new }
            return document.merging(["data": changedEntry]) { _, new in new }
        }

        try check(document.merging(["schemaVersion": 22]) { _, new in new }, path: [], reasonIncludes: "version 23")
        try check(replacingRules(with: [rule, rule]), path: ["1", "id"], reasonIncludes: "duplicate")
        let missing: JSON = rule.merging(["following": ["kind": "only", "forms": ["004"]]]) { _, new in new }
        try check(replacingRules(with: [missing]), path: ["0", "following", "forms", "0"], reasonIncludes: "004")
        let repeated: JSON = rule.merging(["following": ["kind": "only", "forms": ["03", "03"]]]) { _, new in new }
        try check(replacingRules(with: [repeated]), path: ["0", "following", "forms", "1"], reasonIncludes: "duplicate")
        let empty: JSON = rule.merging(["following": ["kind": "excluding", "forms": []]]) { _, new in new }
        try check(replacingRules(with: [empty]), path: ["0", "following", "forms"], reasonIncludes: "requires form IDs")
    }
}

private extension ConnectedSpeechConfigurationTests {
    typealias JSON = [String: Any]

    var inventory: [Phoneme.ID: Phoneme] {
        ["a": PhonemeFixture.vowel(id: "a"), "t": PhonemeFixture.consonant(id: "t")]
    }

    func pairRule() throws -> NonlocalPhonotacticRule {
        try .init(id: "finite", domain: .word, left: .id("a"), right: .id("t"), order: .listed,
                  minimumIntervening: 0, maximumIntervening: 0, effect: .penalty(1))
    }

    func variety() throws -> Language {
        let rule = try ConnectedSpeechRule(id: "move", edit: .moveCoda(Phone("t")), following: .only(["03"]))
        let phraseProfile = try PhrasePhonology(connectedSpeechRules: [rule])
        let phonology = try Phonology(phonemes: inventory, phrasePhonology: phraseProfile, nonlocalRules: [pairRule()])
        let left = try PhonologicalForm(id: "left", syllables: [.init(coda: ["t"], nucleus: ["a"], stress: .unstressed)])
        let right = try PhonologicalForm(id: "03", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let reading = try PhonologicalPhrase(id: "001", forms: [left.id, right.id], boundaries: [.word])
        return try Language(id: "connected", name: "Connected", phonologicalForms: [left.id: left, right.id: right],
                            phonologicalPhrases: [reading.id: reading], phonology: phonology)
    }

    func version(of bytes: Data) throws -> Int? {
        try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? JSON)["schemaVersion"] as? Int
    }
}
