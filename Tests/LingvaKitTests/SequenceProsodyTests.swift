import LingvaKit
import XCTest

final class SequenceProsodyTests: XCTestCase {
    func testCodaDeletionLosesOnlyItsMoraAndPreservesSyllableToneAndStress() throws {
        let rule = try SequenceRule(id: "delete-coda", pattern: [.id("m")], atEnd: true, output: [])
        let word = try [Syllable(coda: ["m"], nucleus: ["a"], stress: .primary)]
        let syllableTone = try project(rule, word: word, syllableTones: [0: .specified("H")])
        XCTAssertEqual(syllableTone.stresses, [.primary])
        XCTAssertEqual(syllableTone.syllableTones, [0: .specified("H")])
        let first = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let second = MoraAddress(syllableIndex: 0, moraIndex: 1)
        XCTAssertEqual(syllableTone.moras, [.init(address: first, outputIndex: 0, source: first)])
        let moraTone = try project(rule, word: word, moraTones: [first: .toneless, second: .specified("H")])
        XCTAssertEqual(moraTone.moraTones, [first: .toneless])
        XCTAssertEqual(moraTone.unresolvedMoraTones, [second: .specified("H")])
    }

    func testExplicitMoraReferencesRequireAnAnalysisAndAnExistingLocalMora() throws {
        let rule = try SequenceRule(id: "retain-second", pattern: [.id("a")], output: [
            .init(material: .input(0), placement: .input(0), moras: .specified([.input(segment: 0, mora: 1)]))
        ])
        let word = try [Syllable(nucleus: ["i", "a"], stress: .primary)]
        XCTAssertThrowsError(try project(rule, word: word)) {
            XCTAssertEqual($0 as? SequenceMoraReferenceError, .init(inputIndex: 1, moraIndex: 1, outputIndex: 1))
        }
        XCTAssertThrowsError(try project(rule, word: word, analyze: false)) {
            XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                languageID: nil, path: ["sequenceRules", "0", "output", "0", "moras", "origins", "0"],
                reason: "a source mora requires a declared moraic analysis"
            ))
        }
    }

    func testExplicitMorasFuseOntoOneOutputAndRetainSeparateTones() throws {
        let rule = try SequenceRule(id: "coalesce", pattern: [.id("a"), .id("i")], output: [
            .init(material: .phone(Phone("eː"), sources: [0, 1]), placement: .input(0),
                  moras: .specified([.input(segment: 0, mora: 0), .input(segment: 1, mora: 0)]))
        ])
        let word = try [Syllable(nucleus: ["a"], stress: .primary), Syllable(nucleus: ["i"], stress: .secondary)]
        let first = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let second = MoraAddress(syllableIndex: 1, moraIndex: 0)
        let projected = try project(rule, word: word, moraTones: [first: .specified("H"), second: .toneless])
        let secondOutput = MoraAddress(syllableIndex: 0, moraIndex: 1)
        XCTAssertEqual(projected.moras, [.init(address: first, outputIndex: 0, source: first),
                                         .init(address: secondOutput, outputIndex: 0, source: second)])
        XCTAssertEqual(projected.moraTones, [first: .specified("H"), secondOutput: .toneless])
        XCTAssertEqual(projected.stresses, [.primary])
        XCTAssertEqual(projected.displacedStress, [1: .secondary])
        XCTAssertTrue(projected.unresolvedMoraTones.isEmpty)
    }

    func testMovedMoraAndSurvivingSyllableToneRemainIndependentlyInspectable() throws {
        let rule = try SequenceRule(id: "move", pattern: [.id("a"), .id("i")], output: [
            .init(material: .input(0), placement: .inSyllable(of: 1, constituent: .onset), moras: .inherit(0)),
            .init(material: .input(1), placement: .input(1), moras: .inherit(1))
        ])
        let word = try [Syllable(nucleus: ["a"], stress: .secondary), Syllable(nucleus: ["i"], stress: .primary)]
        let source = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let result = try project(rule, word: word, syllableTones: [1: .toneless], moraTones: [source: .specified("H")])
        XCTAssertEqual(result.stresses, [.primary])
        XCTAssertEqual(result.syllableTones, [0: .toneless])
        XCTAssertEqual(result.moras.first, .init(address: source, outputIndex: 0, source: source))
        XCTAssertTrue(result.moraTones.isEmpty)
        XCTAssertEqual(result.unresolvedMoraTones, [source: .specified("H")])
        let withoutOverlap = try project(rule, word: word, moraTones: [source: .specified("H")])
        XCTAssertEqual(withoutOverlap.moraTones, [source: .specified("H")])
    }

    func testNewSyllableAndMoraStartUnannotatedAndDeletedSyllableKeepsItsEvidence() throws {
        let rule = try SequenceRule(id: "replace-host", pattern: [.id("a")], output: [
            .init(material: .phone(Phone("ə"), sources: []), placement: .newSyllable(group: 0, constituent: .nucleus),
                  moras: .specified([.new]))
        ])
        let word = try [Syllable(nucleus: ["a"], stress: .primary), Syllable(nucleus: ["i"], stress: .secondary)]
        let result = try project(rule, word: word, syllableTones: [0: .toneless, 1: .specified("H")])
        XCTAssertEqual(result.stresses, [.unannotated, .secondary])
        XCTAssertEqual(result.displacedStress, [0: .primary])
        XCTAssertEqual(result.syllableTones, [1: .specified("H")])
        XCTAssertEqual(result.unresolvedSyllableTones, [0: .toneless])
        XCTAssertEqual(result.moras.first, .init(address: .init(syllableIndex: 0, moraIndex: 0), outputIndex: 0, source: nil))
        XCTAssertTrue(result.moraTones.isEmpty)
    }

    func testPartialAnalysisRequiresCountsOnlyThroughInheritedBearers() throws {
        let rule = try SequenceRule(id: "delete", pattern: [.id("i")], atEnd: true, output: [])
        let phonology = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")],
            moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: []), sequenceRules: [rule]
        )
        let beforeDeletedVowel = try [Syllable(nucleus: ["a", "i"], stress: .primary)]
        let result = try phonology.trace(phonologicalWord: beforeDeletedVowel)
        XCTAssertEqual(result.prosody?.moras.count, 1)
        let missingEarlierCount = try [Syllable(nucleus: ["i", "a"], stress: .primary)]
        XCTAssertThrowsError(try phonology.trace(phonologicalWord: missingEarlierCount)) {
            XCTAssertEqual($0 as? ProsodyError, .missingMoraCount(phonemeID: "i", syllableIndex: 0, position: 0))
        }
    }

    func testPhoneRealizationChecksOnlyExplicitSourceMorasOnTheirOwnSegment() throws {
        let word = try [Syllable(nucleus: ["i", "a"], stress: .primary)]
        func realize(_ target: String, mora: Int) throws -> [SyllableRealization] {
            let rule = try SequenceRule(id: "mark", pattern: [.id(target)], output: [
                .init(material: .phone(Phone("e"), sources: [0]), placement: .input(0),
                      moras: .specified([.input(segment: 0, mora: mora)]))
            ])
            let phonology = try Phonology(
                phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")],
                moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: []), sequenceRules: [rule]
            )
            return try phonology.realize(phonologicalWord: word)
        }
        XCTAssertEqual(try realize("a", mora: 0).first?.nucleus, [.unmapped, .realized(Phone("e"))])
        XCTAssertThrowsError(try realize("a", mora: 1)) {
            XCTAssertEqual($0 as? SequenceMoraReferenceError, .init(inputIndex: 1, moraIndex: 1, outputIndex: 1))
        }
        XCTAssertThrowsError(try realize("i", mora: 0)) {
            XCTAssertEqual($0 as? ProsodyError, .missingMoraCount(phonemeID: "i", syllableIndex: 0, position: 0))
        }
    }

    func testPhoneRealizationWithPartialMoraCountsPreservesUnchangedPhones() throws {
        let inventory = ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")]
        let analysis = MoraicAnalysis(nucleusMoras: ["a": .one], moraicCodas: [])
        let fixed: [Phoneme.ID: Set<AllophonicRule>] = ["i": [.init(conditions: [], output: Phone("i"))]]
        let baseline = try Phonology(phonemeRules: fixed, phonemes: inventory, moraicAnalysis: analysis)
        let deletion = try SequenceRule(id: "delete-final-a", pattern: [.id("a")], atEnd: true, output: [])
        let withDeletion = try Phonology(phonemeRules: fixed, phonemes: inventory, moraicAnalysis: analysis, sequenceRules: [deletion])
        let isolated = try [Syllable(nucleus: ["i"], stress: .primary)]
        let matched = try [Syllable(nucleus: ["i", "a"], stress: .primary)]
        let expected = [SyllableRealization(coda: [], nucleus: [.realized(Phone("i"))], onset: [])]
        XCTAssertEqual(try baseline.realize(phonologicalWord: isolated), expected)
        XCTAssertEqual(try withDeletion.realize(phonologicalWord: isolated), expected)
        XCTAssertEqual(try withDeletion.realize(phonologicalWord: matched), expected)
    }

    func testSplitWithTwoDestinationsPreservesOneOriginalToneAndBothCandidateBearers() throws {
        let rule = try SequenceRule(id: "split", pattern: [.id("a")], output: [
            .init(material: .phone(Phone("a"), sources: [0]), placement: .input(0), moras: .inherit(0)),
            .init(material: .phone(Phone("i"), sources: [0]), placement: .input(0), moras: .inherit(0))
        ])
        let word = try [Syllable(nucleus: ["a"], stress: .primary)]
        let first = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let result = try project(rule, word: word, moraTones: [first: .specified("H")])
        XCTAssertEqual(result.moras, [.init(address: first, outputIndex: 0, source: first),
                                      .init(address: .init(syllableIndex: 0, moraIndex: 1), outputIndex: 1, source: first)])
        XCTAssertTrue(result.moraTones.isEmpty)
        XCTAssertEqual(result.unresolvedMoraTones, [first: .specified("H")])
    }
}

private extension SequenceProsodyTests {
    func project(
        _ rule: SequenceRule, word: PhonologicalWord, syllableTones: [Int: PhonologicalForm.Tone] = [:],
        moraTones: [MoraAddress: PhonologicalForm.Tone] = [:], analyze: Bool = true
    ) throws -> AlignedProsody {
        let analysis = MoraicAnalysis(nucleusMoras: ["a": .one, "i": .one], moraicCodas: ["m"])
        let phonology = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i"), "m": PhonemeFixture.consonant(id: "m")],
            toneIDs: ["H"], moraicAnalysis: analyze ? analysis : nil, sequenceRules: [rule]
        )
        let form = try PhonologicalForm(id: "example", syllables: word, syllableTones: syllableTones, moraTones: moraTones)
        let trace = try phonology.trace(form: form)
        return try XCTUnwrap(trace.prosody)
    }
}
