import Foundation
import LingvaKit
import XCTest

final class PhrasePipelineConfigurationTests: XCTestCase {
    func testBareNewPhraseProfilesRequireAlternatingSecondaryStress() throws {
        let scoped = PhrasePhonology.ScopedSegmentRule(level: "ap", target: Phone("p"), preceding: Phone("k"), output: Phone("p͈"))
        let voicing = try PhrasePhonology.VoicingAssimilation(
            pairs: [.init(voiced: Phone("d"), voiceless: Phone("t"))], voicedDonors: [Phone("b")], voicelessDonors: [Phone("p")]
        )
        let profiles = try [PhrasePhonology(scopedSegmentRules: [scoped]), PhrasePhonology(voicingAssimilation: voicing)]
        let phonemes = ["a": PhonemeFixture.vowel(id: "a")]
        let word = try [.unannotated, .unannotated, .primary].map { stress in
            try Syllable(nucleus: ["a"], stress: stress)
        }
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        try profiles.forEach { profile in
            let phonology = try Phonology(
                phonemes: phonemes, primaryStressRule: .initial, phrasePhonology: profile, alternatingSecondaryStress: true
            )
            let data = try encoder.encode(phonology)
            let restored = try decoder.decode(Phonology.self, from: data)
            let analysis = try restored.analyzingStress(in: word, lexicalStress: .preserve)
            XCTAssertEqual(analysis.word.map(\.stress), [.secondary, .unstressed, .primary])
            XCTAssertEqual(analysis.feet.map(\.syllables), [0..<2])

            var incomplete = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertNotNil(incomplete.removeValue(forKey: "alternatingSecondaryStress"))
            XCTAssertThrowsError(try decoder.decode(Phonology.self, from: JSONSerialization.data(withJSONObject: incomplete))) { error in
                guard case let DecodingError.keyNotFound(key, context) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(key.stringValue, "alternatingSecondaryStress")
                XCTAssertTrue(context.codingPath.isEmpty)
            }
        }

        let legacy = try Phonology(phonemes: phonemes, primaryStressRule: .initial, phrasePhonology: PhrasePhonology())
        let legacyBytes = try encoder.encode(legacy)
        let legacyFields = try XCTUnwrap(JSONSerialization.jsonObject(with: legacyBytes) as? [String: Any])
        XCTAssertNil(legacyFields["alternatingSecondaryStress"])
        let restoredLegacy = try decoder.decode(Phonology.self, from: legacyBytes)
        XCTAssertTrue(try restoredLegacy.analyzingStress(in: word, lexicalStress: .preserve).feet.isEmpty)
    }

    func testMixedVersionTwentyFilePreservesSeparateProcessesAndOlderProfile() throws {
        let scoped = PhrasePhonology.ScopedSegmentRule(level: "ap", target: Phone("p"), preceding: Phone("k"), output: Phone("p͈"))
        let voice = try PhrasePhonology.VoicingAssimilation(
            pairs: [.init(voiced: Phone("d"), voiceless: Phone("t"))], voicedDonors: [Phone("b")], voicelessDonors: [Phone("p")]
        )
        let profile = try PhrasePhonology(scopedSegmentRules: [scoped], voicingAssimilation: voice)
        let phonemes = [PhonemeFixture.vowel(id: "a")] + ["k", "p", "t", "b"].map(PhonemeFixture.consonant)
        let inventory = Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) })
        let rules = inventory.mapValues { Set([AllophonicRule(conditions: [], output: Phone($0.id))]) }
        let phonology = try Phonology(phonemeRules: rules, phonemes: inventory, phrasePhonology: profile)
        let forms = try [
            PhonologicalForm(id: "ak", syllables: [.init(coda: ["k"], nucleus: ["a"], stress: .unstressed)]),
            PhonologicalForm(id: "pat", syllables: [.init(coda: ["t"], nucleus: ["a"], onset: ["p"], stress: .unstressed)]),
            PhonologicalForm(id: "ba", syllables: [.init(nucleus: ["a"], onset: ["b"], stress: .unstressed)])
        ]
        let ids = forms.map(\.id)
        let joined = try PhonologicalPhrase(id: "001", forms: ids, boundaries: [.word, .word], phrasing: [.init(id: "ap", breaks: [])])
        let split = try PhonologicalPhrase(id: "002", forms: ids, boundaries: joined.boundaries, phrasing: [.init(id: "ap", breaks: [1])])
        let combined = try Language(id: "combined", name: "Synthetic pipeline fixture",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                                    phonologicalPhrases: [joined.id: joined, split.id: split], phonology: phonology)
        let earlier = Language(id: "earlier", name: "Earlier", phonology: try Phonology(phonemes: inventory))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }

        try LanguageConfiguration(languages: [earlier, combined]).save(to: file)
        let bytes = try Data(contentsOf: file)
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(record["schemaVersion"] as? Int, 20)
        let reopened = try LanguageConfiguration.load(from: file)
        XCTAssertEqual(reopened.languages, [earlier, combined])
        try reopened.save(to: file)
        XCTAssertEqual(try Data(contentsOf: file), bytes)

        let restored = reopened.languages[1]
        let joinedTrace = try restored.trace(phraseID: "001")
        XCTAssertEqual(joinedTrace.syllables[1][0].onset, [.realized(Phone("p͈"))])
        XCTAssertEqual(joinedTrace.syllables[1][0].coda, [.realized(Phone("d"))])
        XCTAssertEqual(joinedTrace.wordTraces[1].syllables[0].onset, [.realized(Phone("p"))])
        XCTAssertEqual(joinedTrace.wordTraces[1].syllables[0].coda, [.realized(Phone("t"))])
        XCTAssertEqual(try restored.realize(phraseID: "001"), joinedTrace.syllables)
        let splitPhones = try restored.realize(phraseID: "002")
        XCTAssertEqual(splitPhones[1][0].onset, [.realized(Phone("p"))])
        XCTAssertEqual(splitPhones[1][0].coda, [.realized(Phone("d"))])

        try reopened.languages[0].save(to: file)
        let earlierRecord = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        XCTAssertEqual(earlierRecord["schemaVersion"] as? Int, 3)
    }

    func testStandaloneScopedRuleRejectsAnEmptyLevelDuringEncoding() throws {
        typealias Rule = PhrasePhonology.ScopedSegmentRule
        let invalid = Rule(level: "", target: Phone("a"), preceding: Phone("k"), output: Phone("aa"))
        XCTAssertThrowsError(try JSONEncoder().encode(invalid)) { error in
            guard case let EncodingError.invalidValue(_, context) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(context.codingPath.map(\.stringValue), ["level"])
        }
        let valid = Rule(level: "ap", target: invalid.target, preceding: invalid.preceding, output: invalid.output)
        XCTAssertEqual(try JSONDecoder().decode(Rule.self, from: JSONEncoder().encode(valid)), valid)
    }
}
