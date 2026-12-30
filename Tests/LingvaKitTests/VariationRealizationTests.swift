import Foundation
import LingvaKit
import XCTest

final class VariationRealizationTests: XCTestCase {
    // Hayes, Allophones of American English, §§29 and 35. This fixture models only the release contrast.
    func testAmericanEnglishPipLicensesBothFinalReleasesAfterRoundTrip() throws {
        let p = Phoneme(id: "p", kind: .consonant(.init(manner: .stop, primaryPlace: .bilabial,
                                                       airstream: .pulmonicEgressive, aspiration: .unspecified)),
                        phonation: .voiceless, nasality: .oral, quantity: .unmarked)
        let vowel = Vowel(initialQuality: .init(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked))
        let kit = Phoneme(id: "KIT", kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .short)
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let release = try AllophonicVariation(conditions: [.atWordEdge(.end), .neighbour(previous, matches: .id(kit.id))],
                                              outputs: [Phone("p̚"), Phone("p")])
        let profile = try Phonology(allophonicRules: [
            p.id: .init(rules: [.init(conditions: [.atWordEdge(.start)], output: Phone("pʰ"))], variations: [release]),
            kit.id: .init(rules: [.init(conditions: [], output: Phone("ɪ"))])
        ], phonemes: [p.id: p, kit.id: kit])
        let pip = try Syllable(coda: [p.id], nucleus: [kit.id], onset: [p.id], stress: .primary)
        let form = try PhonologicalForm(id: "pip", syllables: [pip])
        let language = try Language(id: "english-release", name: "American English release example",
                                    phonologicalForms: [form.id: form], phonology: profile)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let reopened = try Language.load(from: url)
        let restored = try XCTUnwrap(reopened.phonologicalForms[form.id])
        let expected = SyllableRealization(coda: [.variants([Phone("p"), Phone("p̚")])], nucleus: [.realized(Phone("ɪ"))],
                                           onset: [.realized(Phone("pʰ"))])
        XCTAssertEqual(try reopened.phonology.realize(phonologicalWord: restored.syllables), [expected])
        XCTAssertEqual(try reopened.phonology.trace(form: restored).syllables, [expected])
        XCTAssertEqual(try reopened.phonology.realize(pip).coda, [.undetermined])
    }

    func testConflictingDeclarationsWithOverlappingOutputsRemainAmbiguous() throws {
        let first = try AllophonicVariation(conditions: [], outputs: [Phone("a"), Phone("e")])
        let second = try AllophonicVariation(conditions: [.inConstituent(.nucleus)], outputs: [Phone("e"), Phone("i")])
        let word = try [Syllable(nucleus: ["a"], stress: .primary)]
        let overlapping = try profile(variations: [first, second])
        XCTAssertEqual(try overlapping.realize(phonologicalWord: word)[0].nucleus, [.ambiguous([Phone("a"), Phone("e"), Phone("i")])])
        let fixedOverlap = try profile(rules: [.init(conditions: [], output: Phone("e"))], variations: [first])
        XCTAssertEqual(try fixedOverlap.realize(phonologicalWord: word)[0].nucleus, [.ambiguous([Phone("a"), Phone("e")])])
    }

    func testIdenticalAlternativeSetsAgreeAndElsewhereRequiresAllRulesToFail() throws {
        let outputs: Set<Phone> = [Phone("a"), Phone("e")]
        let primary = try AllophonicVariation(conditions: [.stress(.primary)], outputs: outputs)
        let stressed = try AllophonicVariation(conditions: [.inStressedSyllable], outputs: outputs)
        let profile = try profile(elsewhere: Phone("ə"), variations: [primary, stressed])
        let outcomes: [(Syllable.Stress, PhoneRealization)] = [
            (.primary, .variants([Phone("a"), Phone("e")])), (.secondary, .variants([Phone("a"), Phone("e")])),
            (.unstressed, .realized(Phone("ə"))), (.unannotated, .undetermined)
        ]
        try outcomes.forEach { stress, expected in
            let syllable = try Syllable(nucleus: ["a"], stress: stress)
            XCTAssertEqual(try profile.realize(phonologicalWord: [syllable])[0].nucleus, [expected])
        }
    }

    func testMissingContextCannotGuaranteeAConflictWithOnlyOneSharedPhone() throws {
        let fixed = AllophonicRule(conditions: [], output: Phone("a"))
        let variations = try Set(AllophonicRule.StressLevel.allCases.map { level in
            try AllophonicVariation(conditions: [.stress(level)], outputs: [Phone("a"), Phone(level == .primary ? "e" : "i")])
        })
        let mixed = try profile(rules: [fixed], variations: variations)
        let word = try [Syllable(nucleus: ["a"], stress: .unannotated)]
        XCTAssertEqual(try mixed.realize(phonologicalWord: word)[0].nucleus, [.undetermined])
    }

    func testMissingContextDistinguishesAConflictFromVariantsWithIdenticalPhones() throws {
        let variation = try AllophonicVariation(conditions: [], outputs: [Phone("a"), Phone("e")])
        let primary = AllophonicRule(conditions: [.stress(.primary)], output: Phone("a"))
        let profile = try profile(rules: [primary], variations: [variation])
        let outcomes: [(Syllable.Stress, PhoneRealization)] = [
            (.primary, .ambiguous([Phone("a"), Phone("e")])), (.unstressed, .variants([Phone("a"), Phone("e")])), (.unannotated, .undetermined)
        ]
        try outcomes.forEach { stress, expected in
            XCTAssertEqual(try profile.realize(Syllable(nucleus: ["a"], stress: stress)).nucleus, [expected])
        }
    }

    func testMissingStressCarriesTheGuaranteedConflictAcrossFixedAndMixedRules() throws {
        let pair: Set<Phone> = [Phone("a"), Phone("e")]
        let fixed = Set(pair.map { AllophonicRule(conditions: [], output: $0) })
            .union([.init(conditions: [.stress(.primary)], output: Phone("i"))])
        let variation = try AllophonicVariation(conditions: [], outputs: pair)
        try [Set<AllophonicVariation>(), [variation]].forEach { variations in
            let phonology = try profile(rules: fixed, variations: variations)
            let checks: [(Syllable.Stress, [Phone])] = [
                (.primary, [Phone("a"), Phone("e"), Phone("i")]), (.secondary, [Phone("a"), Phone("e")]),
                (.unstressed, [Phone("a"), Phone("e")]), (.unannotated, [Phone("a"), Phone("e")])
            ]
            try checks.forEach { stress, shared in
                let syllable = try Syllable(nucleus: ["a"], stress: stress)
                XCTAssertEqual(try phonology.realize(phonologicalWord: [syllable])[0].nucleus, [.ambiguous(shared)])
                XCTAssertEqual(try phonology.realize(syllable).nucleus, [.ambiguous(shared)])
            }
        }
    }

    func testMissingStressDoesNotTurnTwoSharedVariantsIntoAConflict() throws {
        let pair: Set<Phone> = [Phone("a"), Phone("e")]
        let variations = try Set(AllophonicRule.StressLevel.allCases.map { stress in
            let outputs = stress == .primary ? pair.union([Phone("i")]) : pair
            return try AllophonicVariation(conditions: [.stress(stress)], outputs: outputs)
        })
        let profile = try profile(variations: variations)
        let word = try [Syllable(nucleus: ["a"], stress: .unannotated)]
        XCTAssertEqual(try profile.realize(phonologicalWord: word)[0].nucleus, [.undetermined])
    }

    func testVersionFiveOverlapStillRealizesAsAmbiguousAfterLoading() throws {
        let vowels = PhonemeClass(id: "vowels", predicates: [.isVowel])
        let phonology = try Phonology(classRules: [vowels.id: [.init(conditions: [], output: .fixed(Phone("e")))]],
                                      phonemeClasses: [vowels.id: vowels],
                                      phonemeRules: ["a": [.init(conditions: [], output: Phone("a"))]],
                                      phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Language(id: "overlap", name: "Legacy overlap", phonology: phonology).save(to: url)
        let header = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(header["schemaVersion"] as? Int, 5)
        let restored = try Language.load(from: url)
        let word = try [Syllable(nucleus: ["a"], stress: .primary)]
        XCTAssertEqual(try restored.phonology.realize(phonologicalWord: word)[0].nucleus, [.ambiguous([Phone("a"), Phone("e")])])
    }
}

private extension VariationRealizationTests {
    func profile(elsewhere: Phone? = nil, rules: Set<AllophonicRule> = [], variations: Set<AllophonicVariation>) throws -> Phonology {
        try Phonology(allophonicRules: ["a": .init(elsewhere: elsewhere, rules: rules, variations: variations)],
                      phonemes: ["a": PhonemeFixture.vowel(id: "a")])
    }
}
