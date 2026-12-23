import Foundation
import LingvaKit
import XCTest

final class PhonologyTests: XCTestCase {
    private static let inventory: [Phoneme.ID: Phoneme] = {
        let p = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let s = Consonant(manner: .fricative, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let n = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let laxI = Vowel(initialQuality: .init(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked))
        return [
            "p": Phoneme(id: "p", kind: .consonant(p), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "s": Phoneme(id: "s", kind: .consonant(s), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "n": Phoneme(id: "n", kind: .consonant(n), phonation: .modal, nasality: .nasal, quantity: .unmarked),
            "ɪ": Phoneme(id: "ɪ", kind: .vowel(laxI), phonation: .modal, nasality: .oral, quantity: .unmarked)
        ]
    }()

    func testAmbiguityAndIdenticalOutputsDoNotDependOnRuleOrder() throws {
        let p = PhonemeFixture.consonant(id: "stop")
        let syllable = try Syllable(nucleus: ["stop"], onset: ["stop"], stress: .primary)
        let plain = AllophonicRule(conditions: [.firstInOnset], output: Phone("p"), targetPhonemeID: p.id)
        let aspirated = AllophonicRule(conditions: [.firstInOnset], output: Phone("pʰ"), targetPhonemeID: p.id)
        let alsoPlain = AllophonicRule(conditions: [.inStressedSyllable], output: Phone("p"), targetPhonemeID: p.id)

        for rules in [[plain, aspirated], [aspirated, plain]] {
            let phonology = try Phonology(allophonicRules: rules, phonemes: [p.id: p])
            XCTAssertEqual(try phonology.realize(syllable).onset, [.ambiguous([Phone("p"), Phone("pʰ")])])
        }
        let phonology = try Phonology(allophonicRules: [plain, alsoPlain], phonemes: [p.id: p])
        XCTAssertEqual(try phonology.realize(syllable).onset, [.realized(Phone("p"))])
    }

    func testConditionsDecodeStrictlyAndRejectDuplicates() throws {
        let valid = #"{"conditions":[{"kind":"immediatelyAfterInSameOnset","phonemeID":"s"}],"output":{"id":"p"},"targetPhonemeID":"p"}"#
        let decoder = JSONDecoder()
        let rule = try decoder.decode(AllophonicRule.self, from: Data(valid.utf8))
        XCTAssertEqual(rule.conditions, [.immediatelyAfterInSameOnset(phonemeID: "s")])

        let condition = #"{"kind":"firstInOnset"}"#
        let invalidConditions = [
            condition + "," + condition,
            #"{"kind":"immediatelyAfterInSameOnset"}"#,
            #"{"kind":"inStressedSyllable","phonemeID":"s"}"#,
            #"{"kind":"typo"}"#
        ]
        for invalid in invalidConditions {
            let record = valid.replacingOccurrences(of: #"{"kind":"immediatelyAfterInSameOnset","phonemeID":"s"}"#, with: invalid)
            XCTAssertThrowsError(try decoder.decode(AllophonicRule.self, from: Data(record.utf8)))
        }
    }

    func testInventoryWithoutRulesPreservesUnmappedOccurrences() throws {
        let phonology = try Phonology(phonemes: Self.inventory)
        let syllable = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["s", "p"], stress: .unannotated)
        let result = try phonology.realize(syllable)

        XCTAssertEqual(result.coda, [.unmapped])
        XCTAssertEqual(result.nucleus, [.unmapped])
        XCTAssertEqual(result.onset, [.unmapped, .unmapped])
    }

    func testPinAndSpinRealizeEachOccurrenceInItsOriginalRole() throws {
        let aspirated = AllophonicRule(
            conditions: [.firstInOnset, .inStressedSyllable], output: Phone("pʰ"), targetPhonemeID: "p"
        )
        let plain = AllophonicRule(
            conditions: [.immediatelyAfterInSameOnset(phonemeID: "s")], output: Phone("p"), targetPhonemeID: "p"
        )
        let phonology = try Phonology(allophonicRules: [aspirated, plain], phonemes: Self.inventory)
        let pin = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["p"], stress: .primary)
        let spin = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["s", "p"], stress: .primary)
        let initial = try phonology.realize(pin)
        let medial = try phonology.realize(spin)

        XCTAssertEqual(initial.onset, [.realized(Phone("pʰ"))])
        XCTAssertEqual(medial.onset, [.unmapped, .realized(Phone("p"))])
        XCTAssertEqual(initial.nucleus, [.unmapped])
        XCTAssertEqual(medial.coda, [.unmapped])
        let unannotatedSpin = try Syllable(coda: spin.coda, nucleus: spin.nucleus, onset: spin.onset, stress: .unannotated)
        XCTAssertEqual(try phonology.realize(unannotatedSpin).onset, medial.onset)
        let repeated = try Syllable(coda: ["s", "p"], nucleus: ["p"], onset: ["s", "p", "p"], stress: .primary)
        let occurrences = try phonology.realize(repeated)
        XCTAssertEqual(occurrences.onset, [.unmapped, .realized(Phone("p")), .unmapped])
        XCTAssertEqual(occurrences.nucleus, [.unmapped])
        XCTAssertEqual(occurrences.coda, [.unmapped, .unmapped])
    }

    func testRejectsEmptyInventoryOnConstructionAndDecoding() {
        XCTAssertThrowsError(try Phonology(phonemes: [:])) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .emptyPhonemeInventory)
        }
        let empty = Data(#"{"allophonicRules":[],"phonemes":{}}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: empty)) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .emptyPhonemeInventory)
        }
    }

    func testRejectsMismatchedInventoryKeysAndDanglingRuleReferences() throws {
        let wrongKey = ["other": PhonemeFixture.consonant(id: "p")]
        XCTAssertThrowsError(try Phonology(phonemes: wrongKey))
        let encoded = try JSONEncoder().encode(wrongKey)
        let record = #"{"allophonicRules":[],"phonemes":\#(String(decoding: encoded, as: UTF8.self))}"#
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: Data(record.utf8)))

        let badTarget = AllophonicRule(conditions: [.firstInOnset], output: Phone("p"), targetPhonemeID: "absent")
        let badNeighbor = AllophonicRule(conditions: [.immediatelyAfterInSameOnset(phonemeID: "absent")], output: Phone("p"), targetPhonemeID: "p")
        for rule in [badTarget, badNeighbor] {
            XCTAssertThrowsError(try Phonology(allophonicRules: [rule], phonemes: Self.inventory))
        }
        let phonology = try Phonology(phonemes: Self.inventory)
        let unresolvable = try Syllable(nucleus: ["absent"], stress: .primary)
        XCTAssertThrowsError(try phonology.realize(unresolvable))
    }

    func testUnannotatedStressOnlyAffectsPotentialMatches() throws {
        let aspirated = AllophonicRule(
            conditions: [.firstInOnset, .inStressedSyllable], output: Phone("pʰ"), targetPhonemeID: "p"
        )
        let phonology = try Phonology(allophonicRules: [aspirated], phonemes: Self.inventory)
        for stress in [Syllable.Stress.primary, .secondary] {
            let syllable = try Syllable(nucleus: ["ɪ"], onset: ["p"], stress: stress)
            XCTAssertEqual(try phonology.realize(syllable).onset, [.realized(Phone("pʰ"))])
        }
        let unknown = try Syllable(nucleus: ["ɪ"], onset: ["p", "p"], stress: .unannotated)
        let unstressed = try Syllable(nucleus: ["ɪ"], onset: ["p"], stress: .unstressed)
        XCTAssertEqual(try phonology.realize(unknown).onset, [.undetermined, .unmapped])
        XCTAssertEqual(try phonology.realize(unstressed).onset, [.unmapped])

        let certainPlain = AllophonicRule(conditions: [.firstInOnset], output: Phone("p"), targetPhonemeID: "p")
        let certainAspirated = AllophonicRule(conditions: [.firstInOnset], output: Phone("pʰ"), targetPhonemeID: "p")
        let conflict = try Phonology(allophonicRules: [certainPlain, aspirated], phonemes: Self.inventory)
        let agreement = try Phonology(allophonicRules: [aspirated, certainAspirated], phonemes: Self.inventory)
        XCTAssertEqual(try conflict.realize(unknown).onset, [.undetermined, .unmapped])
        XCTAssertEqual(try agreement.realize(unknown).onset, [.realized(Phone("pʰ")), .unmapped])
    }
}
