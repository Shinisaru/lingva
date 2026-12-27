import Foundation
import LingvaKit
import XCTest

final class PhonologyFollowUpConfigurationTests: XCTestCase {
    func testLegacyFunctionReferencesKeepTheirOriginalSignatures() throws {
        let form = try PhonologicalForm(id: "a", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let forms = [form.id: form]
        let phrase = try PhonologicalPhrase(id: "reading", forms: [form.id], boundaries: [])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let validate = phrase.validate
        let buildProsody = PhraseProsody.init
        try validate(forms, nil)
        XCTAssertNil(buildProsody([], []).toneTrace)

        try phrase.validateReading(forms: forms, phonology: phonology)
        let trace = PhraseToneTrace(analysis: .init(), projected: [], realized: [])
        XCTAssertEqual(PhraseProsody.withToneTrace(intonation: [], tones: [], toneTrace: trace).toneTrace, trace)
    }

    func testMixedFilePreservesToneAnalysisAndNonlocalRulesWithIndependentMinimumVersions() throws {
        let inventory = [
            "a": PhonemeFixture.vowel(id: "a"),
            "k": PhonemeFixture.consonant(id: "k"),
            "p": PhonemeFixture.consonant(id: "p")
        ]
        let form = try PhonologicalForm(id: "01", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let analysis = PhraseToneAnalysis(occurrences: [
            .init(id: "low", toneID: "L", source: .lexical, bearers: [.syllable(word: 0, syllable: 0)])
        ])
        let phrase = try PhonologicalPhrase(id: "03", forms: [form.id], boundaries: [], toneAnalysis: analysis)
        let toneVariety = try Language(
            id: "tone", name: "Tone", phonologicalForms: [form.id: form], phonologicalPhrases: [phrase.id: phrase],
            phonology: Phonology(phonemes: inventory, toneIDs: ["L"])
        )
        let pair = try NonlocalPhonotacticRule(
            id: "root-pair", domain: .root, left: .id("p"), right: .id("k"), order: .listed,
            minimumIntervening: 0, maximumIntervening: 0, effect: .penalty(2)
        )
        let rootVariety = Language(
            id: "root", name: "Root", phonology: try Phonology(phonemes: inventory, nonlocalRules: [pair])
        )
        let legacy = Language(id: "legacy", name: "Legacy", phonology: try Phonology(phonemes: inventory))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        func version(of bytes: Data) throws -> Int? {
            let record = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
            return record["schemaVersion"] as? Int
        }

        try LanguageConfiguration(languages: [legacy, toneVariety, rootVariety]).save(to: url)
        let bytes = try Data(contentsOf: url)
        XCTAssertEqual(try version(of: bytes), 22)
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.languages, [legacy, toneVariety, rootVariety])
        try reopened.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)

        let trace = try reopened.languages[1].trace(phraseID: "03")
        XCTAssertEqual(trace.prosody.toneTrace?.analysis, analysis)
        XCTAssertEqual(trace.prosody.toneTrace?.realized.first?.targets.first?.occurrenceIDs, ["low"])
        let evaluation = try reopened.languages[2].phonology.evaluatePhonotactics(of: ["p", "a", "k"], roots: [[0, 2]])
        XCTAssertEqual(evaluation.totalPenalty, 2)
        XCTAssertTrue(evaluation.violations.isEmpty)

        try [(0, 3), (1, 21), (2, 22)].forEach { index, expected in
            try reopened.languages[index].save(to: url)
            XCTAssertEqual(try version(of: Data(contentsOf: url)), expected)
        }
    }
}
