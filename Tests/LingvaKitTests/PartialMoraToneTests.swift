import Foundation
import LingvaKit
import XCTest

final class PartialMoraToneTests: XCTestCase {
    func testKnownToneBearerSurvivesDeletionAfterFileRoundTrip() throws {
        let address = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let form = try PhonologicalForm(
            id: "ai", syllables: [Syllable(nucleus: ["a", "i"], stress: .primary)], moraTones: [address: .specified("H")]
        )
        let language = try Language(id: "example", name: "Example", phonologicalForms: [form.id: form], phonology: profile())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let restored = try Language.load(from: url)
        let restoredForm = try XCTUnwrap(restored.phonologicalForms[form.id])
        XCTAssertEqual(restoredForm, form)
        let trace = try restored.phonology.trace(form: restoredForm)
        XCTAssertEqual(trace.alignment.outputSources, [[0]])
        let prosody = try XCTUnwrap(trace.prosody)
        XCTAssertEqual(prosody.moras, [.init(address: address, outputIndex: 0, source: address)])
        XCTAssertEqual(prosody.moraTones, [address: .specified("H")])
        XCTAssertTrue(prosody.unresolvedMoraTones.isEmpty)
    }

    func testUnresolvedAddressAndInvalidToneRemainDistinct() throws {
        let first = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let second = MoraAddress(syllableIndex: 0, moraIndex: 1)
        let profile = try profile()
        let cases: [([String], MoraAddress, PhonologicalForm.Tone, LanguageConfigurationError.MoraToneIssue)] = [
            (["a", "i"], second, .toneless, .analysis(.missingMoraCount(phonemeID: "i", syllableIndex: 0, position: 1))),
            (["a"], second, .toneless, .moraIndexOutOfRange),
            (["a", "i"], first, .specified("L"), .unknownTone(id: "L"))
        ]
        try cases.forEach { nucleus, address, tone, expected in
            let form = try PhonologicalForm(id: "f", syllables: [Syllable(nucleus: nucleus, stress: .primary)], moraTones: [address: tone])
            XCTAssertThrowsError(try profile.trace(form: form)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidMoraTone(formID: "f", address: address, reason: expected))
            }
        }
        XCTAssertThrowsError(try PhonologicalForm(
            id: "f", syllables: [Syllable(nucleus: ["a", "i"], stress: .primary)], syllableTones: [0: .toneless], moraTones: [first: .specified("H")]
        )) {
            XCTAssertEqual($0 as? LanguageConfigurationError, .invalidMoraTone(formID: "f", address: first, reason: .overlapsSyllableTone))
        }
    }
}

private extension PartialMoraToneTests {
    func profile() throws -> Phonology {
        try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")],
            toneIDs: ["H"], moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: []),
            sequenceRules: [SequenceRule(id: "delete-final-i", pattern: [.id("i")], atEnd: true, output: [])]
        )
    }
}
