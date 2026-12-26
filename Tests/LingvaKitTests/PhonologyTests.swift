import Foundation
import LingvaKit
import XCTest

final class PhonologyTests: XCTestCase {
    private static let inventory: [Phoneme.ID: Phoneme] = {
        let bilabialStop = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let englishP = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unspecified)
        let s = Consonant(manner: .fricative, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let alveolarStop = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let velarStop = Consonant(manner: .stop, primaryPlace: .velar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let laxI = Vowel(initialQuality: .init(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked))
        let closeMidE = Vowel(initialQuality: .init(height: .closeMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        let openMidE = Vowel(initialQuality: .init(height: .openMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        let openA = Vowel(initialQuality: .init(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked))
        let closeMidO = Vowel(initialQuality: .init(height: .closeMid, backness: .back, rounding: .rounded, tongueRoot: .unmarked))
        return [
            "a": Phoneme(id: "a", kind: .vowel(openA), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "b": Phoneme(id: "b", kind: .consonant(bilabialStop), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "e": Phoneme(id: "e", kind: .vowel(closeMidE), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "g": Phoneme(id: "g", kind: .consonant(velarStop), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "k": Phoneme(id: "k", kind: .consonant(velarStop), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "m": Phoneme(id: "m", kind: .consonant(bilabialStop), phonation: .modal, nasality: .nasal, quantity: .unmarked),
            "o": Phoneme(id: "o", kind: .vowel(closeMidO), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "t": Phoneme(id: "t", kind: .consonant(alveolarStop), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "ɛ": Phoneme(id: "ɛ", kind: .vowel(openMidE), phonation: .modal, nasality: .oral, quantity: .unmarked),
            "nasalVowel": PhonemeFixture.vowel(id: "nasalVowel"),
            "p": Phoneme(id: "p", kind: .consonant(englishP), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "s": Phoneme(id: "s", kind: .consonant(s), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            "n": Phoneme(id: "n", kind: .consonant(alveolarStop), phonation: .modal, nasality: .nasal, quantity: .unmarked),
            "ɪ": Phoneme(id: "ɪ", kind: .vowel(laxI), phonation: .modal, nasality: .oral, quantity: .unmarked)
        ]
    }()

    private static let nasalPlaceRule = AllophonicRule(
        conditions: [
            .inConstituent(.coda),
            .neighbour(.init(direction: .next, domain: .samePhonologicalWord), matches: .feature(.consonant(.primaryPlace(.velar))))
        ],
        output: Phone("ŋ")
    )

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

    func testBancoMangaAndManoMatchNeighboursByPrimaryPlace() throws {
        let nasalRules = try AllophonicRuleSet(elsewhere: Phone("n"), rules: [Self.nasalPlaceRule])
        let phonology = try Phonology(allophonicRules: ["n": nasalRules], phonemes: Self.inventory)
        let ban = try Syllable(coda: ["n"], nucleus: ["a"], onset: ["b"], stress: .primary)
        let banco: PhonologicalWord = [ban, try Syllable(nucleus: ["o"], onset: ["k"], stress: .unstressed)]
        let manga: PhonologicalWord = try [
            Syllable(coda: ["n"], nucleus: ["a"], onset: ["m"], stress: .primary),
            Syllable(nucleus: ["a"], onset: ["g"], stress: .unstressed)
        ]
        let no = try Syllable(nucleus: ["o"], onset: ["n"], stress: .unstressed)
        let mano: PhonologicalWord = [try Syllable(nucleus: ["a"], onset: ["m"], stress: .primary), no]

        XCTAssertEqual(try phonology.realize(phonologicalWord: banco), [
            .init(coda: [.realized(Phone("ŋ"))], nucleus: [.unmapped], onset: [.unmapped]),
            .init(coda: [], nucleus: [.unmapped], onset: [.unmapped])
        ])
        XCTAssertEqual(try phonology.realize(phonologicalWord: manga).map(\.coda), [[.realized(Phone("ŋ"))], []])
        XCTAssertEqual(try phonology.realize(phonologicalWord: mano).map(\.onset), [[.unmapped], [.realized(Phone("n"))]])
        XCTAssertEqual(try phonology.realize(no).onset, [.realized(Phone("n"))])
        XCTAssertEqual(try phonology.realize(ban).coda, [.undetermined])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [ban]).map(\.coda), [[.realized(Phone("n"))]])
    }

    func testBentAndBetMatchFeaturesOfTheImmediateNextSegment() throws {
        let following = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let rule = AllophonicRule(
            conditions: [
                .neighbour(following, matches: .feature(.consonant(.manner(.stop)))),
                .neighbour(following, matches: .feature(.nasality(.nasal)))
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

    func testCodaRuleDistinguishesTwoSyllabificationsOfTheSameSequence() throws {
        let nasalRules = try AllophonicRuleSet(elsewhere: Phone("n"), rules: [Self.nasalPlaceRule])
        let phonology = try Phonology(allophonicRules: ["n": nasalRules], phonemes: Self.inventory)
        let anKa: PhonologicalWord = try [
            Syllable(coda: ["n"], nucleus: ["a"], stress: .primary),
            Syllable(nucleus: ["a"], onset: ["k"], stress: .unstressed)
        ]
        let aNka: PhonologicalWord = try [
            Syllable(nucleus: ["a"], stress: .primary),
            Syllable(nucleus: ["a"], onset: ["n", "k"], stress: .unstressed)
        ]

        XCTAssertEqual(try phonology.realize(phonologicalWord: anKa).map(\.coda), [[.realized(Phone("ŋ"))], []])
        XCTAssertEqual(try phonology.realize(phonologicalWord: aNka).map(\.onset), [[], [.realized(Phone("n")), .unmapped]])
    }

    func testConditionsDecodeStrictlyAndRejectDuplicates() throws {
        let first = #"{"kind":"firstInOnset"}"#
        let coda = #"{"kind":"inConstituent","constituent":"coda"}"#
        let end = #"{"kind":"atWordEdge","edge":"end"}"#
        XCTAssertEqual(try JSONDecoder().decode(AllophonicRule.Condition.self, from: Data(end.utf8)), .atWordEdge(.end))
        let decoded = try JSONDecoder().decode(AllophonicRule.Condition.self, from: Data(coda.utf8))
        XCTAssertEqual(decoded, .inConstituent(.coda))
        let legacy = #"{"kind":"immediatelyAfterInSameOnset","phonemeID":"s"}"#
        let selector = #"{"direction":"previous","domain":"sameOnset"}"#
        let id = #"{"kind":"id","value":"s"}"#
        func neighbour(_ location: String, _ match: String) -> String {
            #"{"kind":"neighbour","neighbour":\#(location),"matches":\#(match)}"#
        }

        let canonical = neighbour(selector, id)
        let invalidConditions = [
            first + "," + first,
            end + "," + end,
            #"{"kind":"atWordEdge"}"#,
            #"{"kind":"atWordEdge","edge":"final"}"#,
            #"{"kind":"atWordEdge","edge":"start","constituent":"onset"}"#,
            #"{"kind":"firstInOnset","edge":"start"}"#,
            coda + "," + coda,
            canonical + "," + canonical,
            legacy + "," + canonical,
            #"{"kind":"immediatelyAfterInSameOnset"}"#,
            #"{"kind":"inStressedSyllable","phonemeID":"s"}"#,
            #"{"kind":"inConstituent"}"#,
            #"{"kind":"inConstituent","constituent":"rime"}"#,
            #"{"kind":"inConstituent","constituent":"onset","phonemeID":"s"}"#,
            #"{"kind":"firstInOnset","constituent":"onset"}"#,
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
            neighbour(selector, #"{"kind":"consonantPrimaryPlace","value":"velarization"}"#),
            neighbour(selector, #"{"kind":"unknown","value":"s"}"#),
            neighbour(selector, #"{"kind":"id"}"#),
            #"{"kind":"typo"}"#
        ]
        try invalidConditions.forEach { conditions in
            let record = #"{"conditions":[\#(conditions)],"output":{"id":"p"}}"#
            XCTAssertThrowsError(try JSONDecoder().decode(AllophonicRule.self, from: Data(record.utf8)), conditions)
        }
    }

    func testConstituentConditionsApplyToEachOccurrenceOfTheTarget() throws {
        let rules: Set<AllophonicRule> = [
            .init(conditions: [.inConstituent(.onset)], output: Phone("n")),
            .init(conditions: [.inConstituent(.nucleus)], output: Phone("n̩")),
            .init(conditions: [.inConstituent(.coda)], output: Phone("n̥"))
        ]
        let phonology = try Phonology(allophonicRules: ["n": .init(rules: rules)], phonemes: Self.inventory)
        let syllable = try Syllable(coda: ["n"], nucleus: ["n"], onset: ["n", "n"], stress: .unannotated)
        let result = try phonology.realize(syllable)

        XCTAssertEqual(result.onset, [.realized(Phone("n")), .realized(Phone("n"))])
        XCTAssertEqual(result.nucleus, [.realized(Phone("n̩"))])
        XCTAssertEqual(result.coda, [.realized(Phone("n̥"))])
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

    func testIsolatedSyllableHasCertainOutputWhenEveryWordEndingAgrees() throws {
        let wordEnd = AllophonicRule(conditions: [.atWordEdge(.end)], output: Phone("a"))
        let beforeA = AllophonicRule(conditions: [
            .neighbour(.init(direction: .next, domain: .samePhonologicalWord), matches: .id("a"))
        ], output: Phone("a"))
        let rules = try AllophonicRuleSet(elsewhere: Phone("ə"), rules: [wordEnd, beforeA])
        let phonology = try Phonology(allophonicRules: ["a": rules], phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let isolated = try Syllable(nucleus: ["a"], stress: .unannotated)

        XCTAssertEqual(try phonology.realize(isolated).nucleus, [.realized(Phone("a"))])
    }

    func testMissingWordNeighbourMustSatisfyAllTestsOnThatNeighbour() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let rule = AllophonicRule(conditions: [
            .neighbour(next, matches: .id("k")),
            .neighbour(next, matches: .feature(.nasality(.nasal)))
        ], output: Phone("ŋ"))
        let phonology = try Phonology(allophonicRules: ["n": .init(elsewhere: Phone("n"), rules: [rule])], phonemes: Self.inventory)
        let ban = try Syllable(coda: ["n"], nucleus: ["a"], onset: ["b"], stress: .primary)

        XCTAssertEqual(try phonology.realize(ban).coda, [.realized(Phone("n"))])
    }

    func testPanAndPanesDistinguishWordEndFromSyllableEnd() throws {
        let rule = AllophonicRule(conditions: [.atWordEdge(.end)], output: Phone("ŋ"))
        let rules = try AllophonicRuleSet(elsewhere: Phone("n"), rules: [rule])
        let phonology = try Phonology(allophonicRules: ["n": rules], phonemes: Self.inventory)
        let pan = try Syllable(coda: ["n"], nucleus: ["a"], onset: ["p"], stress: .primary)
        let pa = try Syllable(nucleus: ["a"], onset: ["p"], stress: .primary)
        let nes = try Syllable(coda: ["s"], nucleus: ["e"], onset: ["n"], stress: .unstressed)
        let sa = try Syllable(nucleus: ["a"], onset: ["s"], stress: .unstressed)

        XCTAssertEqual(try phonology.realize(phonologicalWord: [pan]).map(\.coda), [[.realized(Phone("ŋ"))]])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [pa, nes]).map(\.onset), [[.unmapped], [.realized(Phone("n"))]])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [pan, sa]).map(\.coda), [[.realized(Phone("n"))], []])
        XCTAssertEqual(try phonology.realize(pan).coda, [.undetermined])
        XCTAssertEqual(try phonology.realize(nes).onset, [.realized(Phone("n"))])
    }

    /// Hindi examples from the IPA Illustrations: https://www.phonetik.uni-muenchen.de/studium/skripten/languagedemos/Demos/hindi.html
    func testHindiAspirationContrastSurvivesInTheSameSyllableContext() throws {
        func stop(_ id: String, aspiration: Consonant.Aspiration) -> Phoneme {
            let consonant = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: aspiration)
            return Phoneme(id: id, kind: .consonant(consonant), phonation: .voiceless, nasality: .oral, quantity: .unmarked)
        }
        let openBack = Vowel(initialQuality: .init(height: .open, backness: .back, rounding: .unrounded, tongueRoot: .unmarked))
        let lateral = Consonant(manner: .lateralApproximant, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let phonemes: [Phoneme] = [
            stop("plain", aspiration: .unaspirated), stop("aspirated", aspiration: .postaspirated),
            .init(id: "vowel", kind: .vowel(openBack), phonation: .modal, nasality: .oral, quantity: .unmarked),
            .init(id: "lateral", kind: .consonant(lateral), phonation: .modal, nasality: .oral, quantity: .unmarked)
        ]
        let outputs = ["plain": "p", "aspirated": "pʰ", "vowel": "ɑ", "lateral": "l"]
        func stops(with aspiration: Consonant.Aspiration) -> Set<Phoneme.ID> {
            let stopClass = PhonemeClass(id: "stops", predicates: [.consonant(.manner(.stop)), .consonant(.aspiration(aspiration))])
            return Set(phonemes.filter(stopClass.contains).map(\.id))
        }
        XCTAssertEqual(stops(with: .unaspirated), ["plain"])
        XCTAssertEqual(stops(with: .postaspirated), ["aspirated"])
        XCTAssertTrue(stops(with: .unspecified).isEmpty)
        let phonology = try Phonology(
            allophonicRules: outputs.mapValues { try AllophonicRuleSet(rules: [.init(conditions: [], output: Phone($0))]) },
            phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) })
        )
        try [("plain", "p"), ("aspirated", "pʰ")].forEach { id, expected in
            let syllable = try Syllable(coda: ["lateral"], nucleus: ["vowel"], onset: [id], stress: .unannotated)
            XCTAssertEqual(try phonology.realize(phonologicalWord: [syllable]), [
                .init(coda: [.realized(Phone("l"))], nucleus: [.realized(Phone("ɑ"))], onset: [.realized(Phone(expected))])
            ])
        }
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

        let stop = try XCTUnwrap(phonology.phonemes["p"])
        switch stop.kind {
        case let .consonant(description): XCTAssertEqual(description.aspiration, .unspecified)
        case .vowel: XCTFail("Expected the shared /p/ to be a consonant")
        }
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

    func testPreviousWordNeighbourRespectsLocalDomainsAndTargetStress() throws {
        func afterS(in domain: AllophonicRule.Neighbour.Domain) -> AllophonicRule.Condition {
            .neighbour(.init(direction: .previous, domain: domain), matches: .id("s"))
        }

        let stressed = AllophonicRule(
            conditions: [.firstInOnset, .inStressedSyllable, afterS(in: .samePhonologicalWord)],
            output: Phone("pʰ")
        )
        let local = AllophonicRule(conditions: [afterS(in: .sameSyllable)], output: Phone("p"))
        let withinOnset = AllophonicRule(conditions: [afterS(in: .sameOnset)], output: Phone("b"))
        let phonology = try Phonology(allophonicRules: ["p": .init(rules: [stressed, local, withinOnset])], phonemes: Self.inventory)

        let initial = try Syllable(coda: ["s"], nucleus: ["a"], stress: .unstressed)
        let primary = try Syllable(coda: ["s"], nucleus: ["a"], onset: ["p"], stress: .primary)
        let final = try Syllable(nucleus: ["a"], onset: ["p"], stress: .unstressed)
        let result = try phonology.realize(phonologicalWord: [initial, primary, final])
        XCTAssertEqual(result.map(\.onset), [[], [.realized(Phone("pʰ"))], [.unmapped]])
        XCTAssertEqual(try phonology.realize(primary).onset, [.undetermined])
        XCTAssertEqual(try phonology.realize(final).onset, [.unmapped])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [primary]).map(\.onset), [[.unmapped]])
    }

    func testPrimaryPlaceMatchesMultiplePrimaryConstrictionsAndExcludesSecondaryArticulation() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let rule = AllophonicRule(conditions: [
            .neighbour(next, matches: .feature(.consonant(.primaryPlace(.bilabial)))),
            .neighbour(next, matches: .feature(.consonant(.primaryPlace(.velar))))
        ], output: Phone("ŋ"))
        let velarized = Consonant(
            manner: .stop, primaryPlace: .bilabial, secondaryArticulations: [.velarization],
            airstream: .pulmonicEgressive, aspiration: .unaspirated
        )
        var phonemes = Self.inventory
        phonemes["k͡p"] = PhonemeFixture.consonant(id: "k͡p")
        phonemes["pˠ"] = Phoneme(id: "pˠ", kind: .consonant(velarized), phonation: .voiceless, nasality: .oral, quantity: .unmarked)
        let phonology = try Phonology(allophonicRules: ["n": .init(elsewhere: Phone("n"), rules: [rule])], phonemes: phonemes)
        let doublePrimary = try Syllable(coda: ["n", "k͡p"], nucleus: ["a"], stress: .unannotated)
        let secondaryVelar = try Syllable(coda: ["n", "pˠ"], nucleus: ["a"], stress: .unannotated)

        XCTAssertEqual(try phonology.realize(doublePrimary).coda, [.realized(Phone("ŋ")), .unmapped])
        XCTAssertEqual(try phonology.realize(secondaryVelar).coda, [.realized(Phone("n")), .unmapped])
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
            switch error {
            case let DecodingError.dataCorrupted(detail):
                XCTAssertEqual(detail.codingPath.map(\.stringValue), ["phonemes"])
            default: XCTFail("Expected the invalid inventory field, got \(error)")
            }
        }
    }

    func testRejectsEmptyWordAndUnknownPhonemeInLaterSyllable() throws {
        let phonology = try Phonology(phonemes: Self.inventory)
        XCTAssertThrowsError(try phonology.realize(phonologicalWord: []))

        let initial = try Syllable(nucleus: ["a"], stress: .primary)
        let invalid = try Syllable(coda: ["absent"], nucleus: ["o"], stress: .unstressed)
        XCTAssertThrowsError(try phonology.realize(phonologicalWord: [initial, invalid])) { error in
            XCTAssertEqual(error as? SyllableRealization.ValidationError, .init(unknownPhonemeID: "absent"))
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

    func testWordEdgeAndOutwardNeighbourCannotMatchTogether() throws {
        let afterEnd = AllophonicRule(conditions: [
            .atWordEdge(.end),
            .neighbour(.init(direction: .next, domain: .samePhonologicalWord), matches: .id("a"))
        ], output: Phone("ə"))
        let beforeStart = AllophonicRule(conditions: [
            .atWordEdge(.start),
            .neighbour(.init(direction: .previous, domain: .samePhonologicalWord), matches: .id("a"))
        ], output: Phone("ə"))
        let rules = try AllophonicRuleSet(elsewhere: Phone("a"), rules: [afterEnd, beforeStart])
        let phonology = try Phonology(allophonicRules: ["a": rules], phonemes: Self.inventory)
        let syllable = try Syllable(nucleus: ["a"], stress: .unannotated)

        XCTAssertEqual(try phonology.realize(syllable).nucleus, [.realized(Phone("a"))])
    }

    func testWordEdgesMatchFirstAndLastOccurrencesIncludingSingleSegmentWords() throws {
        let start = AllophonicRule(conditions: [.atWordEdge(.start)], output: Phone("aː"))
        let end = AllophonicRule(conditions: [.atWordEdge(.end)], output: Phone("ə"))
        let rules = try AllophonicRuleSet(elsewhere: Phone("a"), rules: [start, end])
        let phonology = try Phonology(allophonicRules: ["a": rules], phonemes: Self.inventory)
        let syllable = try Syllable(nucleus: ["a"], stress: .unannotated)

        XCTAssertEqual(try phonology.realize(phonologicalWord: [syllable, syllable, syllable]).map(\.nucleus), [
            [.realized(Phone("aː"))], [.realized(Phone("a"))], [.realized(Phone("ə"))]
        ])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [syllable]).map(\.nucleus), [
            [.ambiguous([Phone("aː"), Phone("ə")])]
        ])
        XCTAssertEqual(try phonology.realize(syllable).nucleus, [.undetermined])
    }
}
