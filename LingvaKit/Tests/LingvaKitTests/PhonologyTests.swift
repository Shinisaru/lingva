import Foundation
import LingvaKit
import XCTest

final class PhonologyTests: XCTestCase {
    private static let inventory: [Phoneme.ID: Phoneme] = {
        let bilabialStop = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let s = Consonant(manner: .fricative, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let alveolarStop = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let laxI = Vowel(initialQuality: .init(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked))
        let openMidE = Vowel(initialQuality: .init(height: .openMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        return [
            "b": Phoneme(id: "b", kind: .consonant(bilabialStop), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "t": Phoneme(id: "t", kind: .consonant(alveolarStop), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "ɛ": Phoneme(id: "ɛ", kind: .vowel(openMidE), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "nasalVowel": PhonemeFixture.vowel(id: "nasalVowel"),
            "p": Phoneme(id: "p", kind: .consonant(bilabialStop), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "s": Phoneme(id: "s", kind: .consonant(s), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "n": Phoneme(id: "n", kind: .consonant(alveolarStop), phonation: .modal, nasality: .nasal, quantity: .unmarked),
            "ɪ": Phoneme(id: "ɪ", kind: .vowel(laxI), phonation: .modal, nasality: .oral, quantity: .unmarked)
        ]
    }()

    func testAmbiguityAndIdenticalOutputsDoNotDependOnRuleOrder() throws {
        let p = PhonemeFixture.consonant(id: "stop")
        let syllable = try Syllable(nucleus: ["stop"], onset: ["stop"], stress: .primary)
        let plain = AllophonicRule(conditions: [.firstInOnset], output: Phone("p"))
        let aspirated = AllophonicRule(conditions: [.firstInOnset], output: Phone("pʰ"))
        let alsoPlain = AllophonicRule(conditions: [.inStressedSyllable], output: Phone("p"))

        let conflicting = try AllophonicRuleSet(elsewhere: Phone("b"), rules: [plain, aspirated, plain])
        XCTAssertEqual(conflicting.rules.count, 2)
        let conflict = try Phonology(allophonicRules: [p.id: conflicting], phonemes: [p.id: p])
        XCTAssertEqual(try conflict.realize(syllable).onset, [.ambiguous([Phone("p"), Phone("pʰ")])])

        let agreeing = try AllophonicRuleSet(rules: [plain, alsoPlain])
        let phonology = try Phonology(allophonicRules: [p.id: agreeing], phonemes: [p.id: p])
        XCTAssertEqual(try phonology.realize(syllable).onset, [.realized(Phone("p"))])
    }

    func testBentAndBetMatchFeaturesOfTheImmediateNextSegment() throws {
        let following = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let rule = AllophonicRule(
            conditions: [
                .neighbour(following, matches: .consonantManner(.stop)),
                .neighbour(following, matches: .nasality(.nasal))
            ],
            output: Phone("ɛ̃")
        )
        let vowelRules = try AllophonicRuleSet(elsewhere: Phone("ɛ"), rules: [rule])
        let phonology = try Phonology(allophonicRules: ["ɛ": vowelRules], phonemes: Self.inventory)
        let bent = try Syllable(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["b"], stress: .primary)
        let bet = try Syllable(coda: ["t"], nucleus: ["ɛ"], onset: ["b"], stress: .primary)
        XCTAssertEqual(try phonology.realize(bent).nucleus, [.realized(Phone("ɛ̃"))])
        XCTAssertEqual(try phonology.realize(bet).nucleus, [.realized(Phone("ɛ"))])

        let interveningStop = try Syllable(coda: ["t", "n"], nucleus: ["ɛ"], stress: .primary)
        let nasalVowel = try Syllable(nucleus: ["ɛ", "nasalVowel"], stress: .primary)
        let finalVowel = try Syllable(nucleus: ["ɛ"], stress: .primary)
        XCTAssertEqual(try phonology.realize(interveningStop).nucleus, [.realized(Phone("ɛ"))])
        XCTAssertEqual(try phonology.realize(nasalVowel).nucleus, [.realized(Phone("ɛ")), .unmapped])
        XCTAssertEqual(try phonology.realize(finalVowel).nucleus, [.realized(Phone("ɛ"))])
    }

    func testConditionsDecodeStrictlyAndRejectDuplicates() throws {
        let first = #"{"kind":"firstInOnset"}"#
        let legacy = #"{"kind":"immediatelyAfterInSameOnset","phonemeID":"s"}"#
        let selector = #"{"direction":"previous","domain":"sameOnset"}"#
        let id = #"{"kind":"id","value":"s"}"#
        func neighbour(_ location: String, _ match: String) -> String {
            #"{"kind":"neighbour","neighbour":\#(location),"matches":\#(match)}"#
        }

        let canonical = neighbour(selector, id)
        let invalidConditions = [
            first + "," + first,
            canonical + "," + canonical,
            legacy + "," + canonical,
            #"{"kind":"immediatelyAfterInSameOnset"}"#,
            #"{"kind":"inStressedSyllable","phonemeID":"s"}"#,
            #"{"kind":"firstInOnset","matches":\#(id)}"#,
            #"{"kind":"neighbour","neighbour":\#(selector)}"#,
            #"{"kind":"neighbour","matches":\#(id)}"#,
            #"{"kind":"neighbour","neighbour":\#(selector),"matches":\#(id),"phonemeID":"s"}"#,
            neighbour(#"{"direction":"next"}"#, id),
            neighbour(#"{"direction":"previous","domain":"word"}"#, id),
            neighbour(#"{"direction":"somewhere","domain":"sameOnset"}"#, id),
            neighbour(#"{"direction":"previous","domain":"sameOnset","distance":2}"#, id),
            neighbour(selector, #"{"kind":"id","value":"s","typo":1}"#),
            neighbour(selector, #"{"kind":"nasality","value":"stop"}"#),
            neighbour(selector, #"{"kind":"consonantManner","value":"nasal"}"#),
            neighbour(selector, #"{"kind":"unknown","value":"s"}"#),
            neighbour(selector, #"{"kind":"id"}"#),
            #"{"kind":"typo"}"#
        ]
        try invalidConditions.forEach { conditions in
            let record = #"{"conditions":[\#(conditions)],"output":{"id":"p"}}"#
            XCTAssertThrowsError(try JSONDecoder().decode(AllophonicRule.self, from: Data(record.utf8)), conditions)
        }
    }

    func testDirectionAndDomainOnRepeatedPhonemeOccurrences() throws {
        let following = AllophonicRule.Neighbour(direction: .next, domain: .sameOnset)
        let preceding = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let aspirated = AllophonicRule(
            conditions: [.neighbour(following, matches: .id("p"))], output: Phone("pʰ")
        )
        let plain = AllophonicRule(
            conditions: [.neighbour(preceding, matches: .id("p"))], output: Phone("p")
        )
        let phonology = try Phonology(allophonicRules: ["p": .init(rules: [aspirated, plain])], phonemes: Self.inventory)
        let repeated = try Syllable(coda: ["p"], nucleus: ["p"], onset: ["p", "p"], stress: .unannotated)
        let result = try phonology.realize(repeated)

        XCTAssertEqual(result.onset, [.realized(Phone("pʰ")), .realized(Phone("p"))])
        XCTAssertEqual(result.nucleus, [.realized(Phone("p"))])
        XCTAssertEqual(result.coda, [.realized(Phone("p"))])
    }

    func testElsewhereIsUnreachableWithAnUnconditionalRule() throws {
        let rule = AllophonicRule(conditions: [], output: Phone("i"))
        let phonology = try Phonology(allophonicRules: [
            "ɪ": .init(elsewhere: Phone("ə"), rules: [rule])
        ], phonemes: Self.inventory)
        let syllable = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["p"], stress: .unannotated)
        let result = try phonology.realize(syllable)
        XCTAssertEqual(result.coda, [.unmapped])
        XCTAssertEqual(result.nucleus, [.realized(Phone("i"))])
        XCTAssertEqual(result.onset, [.unmapped])
    }

    func testElsewhereWithUnknownStress() throws {
        let stressed = AllophonicRule(conditions: [.inStressedSyllable], output: Phone("pʰ"))
        let unknown = try Syllable(nucleus: ["p"], stress: .unannotated)
        let unstressed = try Syllable(nucleus: ["p"], stress: .unstressed)
        let differing = try Phonology(allophonicRules: ["p": .init(elsewhere: Phone("p"), rules: [stressed])], phonemes: Self.inventory)
        let agreeing = try Phonology(allophonicRules: ["p": .init(elsewhere: Phone("pʰ"), rules: [stressed])], phonemes: Self.inventory)
        XCTAssertEqual(try differing.realize(unknown).nucleus, [.undetermined])
        XCTAssertEqual(try differing.realize(unstressed).nucleus, [.realized(Phone("p"))])
        XCTAssertEqual(try agreeing.realize(unknown).nucleus, [.realized(Phone("pʰ"))])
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
            conditions: [.firstInOnset, .inStressedSyllable], output: Phone("pʰ")
        )
        let plain = AllophonicRule(
            conditions: [.neighbour(.init(direction: .previous, domain: .sameOnset), matches: .id("s"))],
            output: Phone("p")
        )
        let phonology = try Phonology(allophonicRules: ["p": .init(rules: [aspirated, plain])], phonemes: Self.inventory)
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

    func testRejectsEmptyAllophonicRuleSet() throws {
        try [nil, Phone("p")].forEach { elsewhere in
            XCTAssertThrowsError(try AllophonicRuleSet(elsewhere: elsewhere, rules: [])) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .emptyAllophonicRuleSet)
            }
        }
    }

    func testRejectsEmptyInventoryOnConstructionAndDecoding() {
        XCTAssertThrowsError(try Phonology(phonemes: [:])) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .emptyPhonemeInventory)
        }
        let empty = Data(#"{"allophonicRules":{},"phonemes":{}}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: empty)) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .emptyPhonemeInventory)
        }
    }

    func testRejectsMismatchedInventoryKeysAndDanglingRuleReferences() throws {
        let wrongKey = ["other": PhonemeFixture.consonant(id: "p")]
        XCTAssertThrowsError(try Phonology(phonemes: wrongKey))
        let encoded = try JSONEncoder().encode(wrongKey)
        let record = #"{"allophonicRules":{},"phonemes":\#(String(decoding: encoded, as: UTF8.self))}"#
        XCTAssertThrowsError(try JSONDecoder().decode(Phonology.self, from: Data(record.utf8)))

        let badNeighbour = AllophonicRule(
            conditions: [.neighbour(.init(direction: .next, domain: .sameSyllable), matches: .id("absent"))],
            output: Phone("p")
        )
        let unknownTarget = try AllophonicRuleSet(rules: [.init(conditions: [], output: Phone("p"))])
        let invalidReference = try AllophonicRuleSet(rules: [badNeighbour])
        try [["absent": unknownTarget], ["p": invalidReference]].forEach { groups in
            XCTAssertThrowsError(try Phonology(allophonicRules: groups, phonemes: Self.inventory)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .unknownRulePhoneme(id: "absent"))
            }
        }
        let phonology = try Phonology(phonemes: Self.inventory)
        let unresolvable = try Syllable(nucleus: ["absent"], stress: .primary)
        XCTAssertThrowsError(try phonology.realize(unresolvable))
    }

    func testUnannotatedStressOnlyAffectsPotentialMatches() throws {
        let aspirated = AllophonicRule(
            conditions: [.firstInOnset, .inStressedSyllable], output: Phone("pʰ")
        )
        let phonology = try Phonology(allophonicRules: ["p": .init(rules: [aspirated])], phonemes: Self.inventory)
        try [Syllable.Stress.primary, .secondary].forEach { stress in
            let syllable = try Syllable(nucleus: ["ɪ"], onset: ["p"], stress: stress)
            XCTAssertEqual(try phonology.realize(syllable).onset, [.realized(Phone("pʰ"))])
        }
        let unknown = try Syllable(nucleus: ["ɪ"], onset: ["p", "p"], stress: .unannotated)
        let unstressed = try Syllable(nucleus: ["ɪ"], onset: ["p"], stress: .unstressed)
        XCTAssertEqual(try phonology.realize(unknown).onset, [.undetermined, .unmapped])
        XCTAssertEqual(try phonology.realize(unstressed).onset, [.unmapped])

        let certainPlain = AllophonicRule(conditions: [.firstInOnset], output: Phone("p"))
        let certainAspirated = AllophonicRule(conditions: [.firstInOnset], output: Phone("pʰ"))
        let conflict = try Phonology(allophonicRules: ["p": .init(rules: [certainPlain, aspirated])], phonemes: Self.inventory)
        let agreement = try Phonology(allophonicRules: ["p": .init(rules: [aspirated, certainAspirated])], phonemes: Self.inventory)
        XCTAssertEqual(try conflict.realize(unknown).onset, [.undetermined, .unmapped])
        XCTAssertEqual(try agreement.realize(unknown).onset, [.realized(Phone("pʰ")), .unmapped])
    }
}
