import Foundation
@testable import LingvaKit
import XCTest

final class ProsodicPhrasingTests: XCTestCase {
    func testEnglishPhrasingRoundTripsWithDistinctLevelEdgesAndProjectsAnAccent() throws {
        // A ToBI-style intermediate phrase ends inside an intonational phrase.
        // The deletion is a control for projection, separate from the intonation pattern.
        let events: [PhonologicalPhrase.Event] = [
            .init(label: "H*", anchor: .syllable(word: 0, syllable: 1)),
            .init(label: "L-", anchor: .prosodicEdge(level: "intermediate", index: 1)),
            .init(label: "H*", anchor: .syllable(word: 1, syllable: 0)),
            .init(label: "L-", anchor: .prosodicEdge(level: "intermediate", index: 2)),
            .init(label: "L%", anchor: .prosodicEdge(level: "intonational", index: 2))
        ]
        let reading = try PhonologicalPhrase(id: "reading", forms: ["two", "one"], boundaries: [.word], intonation: events,
                                             phrasing: [.init(id: "intermediate", breaks: [1]), .init(id: "intonational", breaks: [])])
        let language = try variety(reading)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try language.save(to: url)
        let bytes = try Data(contentsOf: url)
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(record["schemaVersion"] as? Int, 19)
        let reopened = try Language.load(from: url)
        XCTAssertEqual(reopened.phonologicalPhrases[reading.id], reading)
        let trace = try reopened.trace(phraseID: reading.id)
        XCTAssertEqual(trace.wordTraces[0].alignment.syllableSources, [1])
        XCTAssertEqual(trace.prosody.intonation.map(\.source), events)
        XCTAssertEqual(trace.prosody.intonation.map(\.surfaceAnchor), [
            .syllable(word: 0, syllable: 0), .prosodicEdge(level: "intermediate", index: 1),
            .syllable(word: 1, syllable: 0), .prosodicEdge(level: "intermediate", index: 2),
            .prosodicEdge(level: "intonational", index: 2)
        ])
        try reopened.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testKoreanAccentualGroupingsDifferWithTheSameWordsAndIntonationalPhrase() throws {
        // Jun (1998), example (15) and Figure 5. The word labels identify
        // the compared /tolmijək pəliranik’a/ portions of the supplied readings.
        let ids = ["tolmijək", "pəliranik’a"]
        let domain = PhonologicalPhrase.ProsodicTier(id: "intonational", breaks: [])
        let joined = try PhonologicalPhrase(id: "joined", forms: ids, boundaries: [.word],
                                            phrasing: [.init(id: "accentual", breaks: []), domain])
        let split = try PhonologicalPhrase(id: "split", forms: ids, boundaries: [.word],
                                           phrasing: [.init(id: "accentual", breaks: [1]), domain])
        XCTAssertEqual(joined.forms, split.forms)
        XCTAssertEqual(joined.boundaries, split.boundaries)
        XCTAssertEqual(joined.allowsJuncture(1, in: "accentual"), true)
        XCTAssertEqual(split.allowsJuncture(1, in: "accentual"), false)
        XCTAssertEqual(split.allowsJuncture(1, in: "intonational"), true)
        XCTAssertNil(split.allowsJuncture(1, in: "unannotated"))
    }

    func testTierAndEdgeDeclarationsLocateMalformedInput() throws {
        let cases: [(String, [String], [Int?])] = [
            (#""phrasing":[{"id":"minor","breaks":[1]},{"id":"minor","breaks":[1]}],"intonation":[]"#,
             ["phrasing", "1", "id"], [nil, 1, nil]),
            (#""phrasing":[{"id":"minor","breaks":[1]},{"id":"major","breaks":[2]}],"intonation":[]"#,
             ["phrasing", "1", "breaks", "0"], [nil, 1, nil, 0]),
            (#""phrasing":[{"id":"minor","breaks":[0]}],"intonation":[]"#,
             ["phrasing", "0", "breaks", "0"], [nil, 0, nil, 0]),
            (#""phrasing":[{"id":"minor","breaks":[1,1]}],"intonation":[]"#,
             ["phrasing", "0", "breaks", "1"], [nil, 0, nil, 1]),
            (#""phrasing":[{"id":"minor","breaks":[1]}],"intonation":[{"label":"L%","anchor":{"kind":"prosodicEdge","level":"missing","index":1}}]"#,
             ["intonation", "0", "anchor", "level"], [nil, 0, nil, nil]),
            (#""phrasing":[{"id":"minor","breaks":[1]}],"intonation":[{"label":"L%","anchor":{"kind":"prosodicEdge","level":"minor","index":2}}]"#,
             ["intonation", "0", "anchor", "index"], [nil, 0, nil, nil])
        ]
        try cases.forEach { tail, path, indices in
            let json = #"{"id":"p","forms":["one","one","one"],"boundaries":["word","word"],"# + tail + "}"
            XCTAssertThrowsError(try JSONDecoder().decode(PhonologicalPhrase.self, from: Data(json.utf8))) { error in
                guard case let DecodingError.dataCorrupted(context) = error else {
                    return XCTFail("Expected a located decoding error: \(error)")
                }
                XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }, path)
                XCTAssertEqual(context.codingPath.map(\.intValue), indices)
            }
        }
    }

    func testTierBreakFileDiagnosticsPreserveAuthoredOrderAndNumericPhraseID() throws {
        let reading = try PhonologicalPhrase(id: "03", forms: ["one", "one", "one", "one"],
                                             boundaries: [.word, .word, .word],
                                             phrasing: [.init(id: "minor", breaks: [1, 3])])
        let language = try variety(reading)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let entry = try XCTUnwrap(file["data"] as? [String: Any])
        let authored = try XCTUnwrap((entry["phonologicalPhrases"] as? [String: [String: Any]])?["03"])
        let cases: [([[String: Any]], String)] = [
            ([["id": "minor", "breaks": [3, 9, 1]]], "0"),
            ([["id": "minor", "breaks": [3, 1]], ["id": "major", "breaks": [3, 2, 1]]], "1")
        ]
        try cases.forEach { tiers, tierIndex in
            let phrase = authored.merging(["phrasing": tiers]) { _, new in new }
            let data = entry.merging(["phonologicalPhrases": ["03": phrase]]) { _, new in new }
            let changed = file.merging(["data": data]) { _, new in new }
            try JSONSerialization.data(withJSONObject: changed).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                guard case let .invalidField(id, path, _) = error as? LanguageConfigurationError else { return XCTFail("\(error)") }
                XCTAssertEqual(id, language.id)
                XCTAssertEqual(path, ["data", "phonologicalPhrases", "03", "phrasing", tierIndex, "breaks", "1"])
            }
        }
    }

    func testTerminalLevelEdgeRequiresAClosedReading() throws {
        let terminal = try PhonologicalPhrase(id: "terminal", forms: ["two", "one"], boundaries: [.word],
                                             intonation: [.init(label: "L%", anchor: .prosodicEdge(level: "intonational", index: 2))],
                                             phrasing: [.init(id: "intonational", breaks: [1])])
        let language = try variety(terminal)
        XCTAssertThrowsError(try language.trace(phrase: terminal, openRight: true)) { error in
            guard case let LanguageConfigurationError.invalidField(_, path, _) = error else {
                return XCTFail("Expected a located open edge error: \(error)")
            }
            XCTAssertEqual(path, ["phonologicalPhrases", "terminal", "intonation", "0", "anchor"])
        }
        let interior = try PhonologicalPhrase(id: "interior", forms: terminal.forms, boundaries: terminal.boundaries,
                                             intonation: [.init(label: "L%", anchor: .prosodicEdge(level: "intonational", index: 1))],
                                             phrasing: terminal.phrasing)
        XCTAssertNoThrow(try language.trace(phrase: interior, openRight: true))
    }

    func testVersionGateAndLegacyPhraseEncoding() throws {
        let older = try PhonologicalPhrase(id: "legacy", forms: ["one"], boundaries: [])
        let legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(older)) as? [String: Any])
        XCTAssertNil(legacy["phrasing"])

        let grouped = try PhonologicalPhrase(id: "grouped", forms: ["one"], boundaries: [],
                                            phrasing: [.init(id: "intonational", breaks: [])])
        let decoder = JSONDecoder()
        decoder.userInfo[.languageConfigurationVersion] = 18
        XCTAssertThrowsError(try decoder.decode(PhonologicalPhrase.self, from: JSONEncoder().encode(grouped))) { error in
            guard case let DecodingError.dataCorrupted(context) = error else {
                return XCTFail("Expected a located version error: \(error)")
            }
            XCTAssertEqual(context.codingPath.map(\.stringValue), ["phrasing"])
        }
    }
}

private extension ProsodicPhrasingTests {
    func variety(_ reading: PhonologicalPhrase) throws -> Language {
        let a = try Syllable(nucleus: ["a"], stress: .unstressed)
        let i = try Syllable(nucleus: ["i"], stress: .primary)
        let two = try PhonologicalForm(id: "two", syllables: [a, i])
        let one = try PhonologicalForm(id: "one", syllables: [i])
        let deletion = try SequenceRule(id: "delete-a", pattern: [.id("a")], output: [])
        let profile = try PhrasePhonology(accentLabels: ["H*"], boundaryLabels: ["L-", "L%"])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")],
                                      sequenceRules: [deletion], phrasePhonology: profile)
        return try Language(id: "tobi-fixture", name: "ToBI fixture", phonologicalForms: [two.id: two, one.id: one],
                            phonologicalPhrases: [reading.id: reading], phonology: phonology)
    }
}
