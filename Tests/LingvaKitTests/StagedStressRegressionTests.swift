import LingvaKit
import XCTest

final class StagedStressRegressionTests: XCTestCase {
    func testAlwaysShortDonorRulesOutLongNasalClassDespiteNasalityConflict() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let longNasal = PhonemeClass(id: "long-nasal", predicates: [.quantity(.long), .nasality(.nasal)])
        try checkConflictingDonor(conditions: [.neighbour(next, matches: .memberOf(longNasal.id))],
                                  classes: [longNasal.id: longNasal], expectedTarget: .realized(Phone("a")))
    }

    func testDecisiveFailedNasalityReadKeepsTheTargetUndetermined() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let shortNasal = PhonemeClass(id: "short-nasal", predicates: [.quantity(.short), .nasality(.nasal)])
        try checkConflictingDonor(conditions: [.neighbour(next, matches: .memberOf(shortNasal.id))],
                                  classes: [shortNasal.id: shortNasal], expectedTarget: .undetermined)
    }

    func testEquivalentSearchResultsKeepTheFinalDonorAndEveryOptionalLengthening() throws {
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .id("ĩ"),
                                   transparent: [.feature(.quantity(.short)), .feature(.quantity(.long))], blockers: [])
        let spread = AllophonicRule.FeatureChange(conditions: [], stageID: "spread", trigger: search, operation: .copyFromTrigger(.nasality))
        let phonology = try lengtheningPhonology(with: spread)
        try [3, 8, 12, 18].forEach { count in
            let syllables = try word(groups: Array(repeating: ["i"], count: count), stresses: Array(repeating: .unannotated, count: count))
            let trace = try phonology.trace(phonologicalWord: syllables)
            XCTAssertEqual(try phonology.realize(phonologicalWord: syllables), trace.syllables)
            XCTAssertEqual(trace.syllables[0].nucleus, [.realized(Phone("ã"))])
            XCTAssertTrue(trace.syllables.dropFirst().dropLast().allSatisfy { $0.nucleus == [.undetermined] })
            XCTAssertEqual(trace.guaranteedChanges, [.init(rule: spread, targetIndex: 0, triggerIndex: count + 1, donorIndex: count + 1)])
            XCTAssertEqual(trace.possibleChanges, Set((1...count).map {
                .init(rule: lengthen, targetIndex: $0, triggerIndex: nil, donorIndex: nil)
            }))
            if count == 3 { try checkCompletions(of: Array(repeating: ["i"], count: count), in: phonology, against: trace) }
        }
    }

    func testMissingPrecedingNeighbourSuppressesRuleDespiteFollowingNasalityConflict() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .samePhonologicalWord)
        try checkConflictingDonor(conditions: [.neighbour(next, matches: .feature(.nasality(.nasal))),
                                               .neighbour(previous, matches: .id("i"))], expectedTarget: .realized(Phone("a")))
    }

    func testSearchAndNeighbourReadShareStressAcrossRepeatedOccurrencesOfOneSyllable() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .feature(.quantity(.long)),
                                   transparent: [.feature(.quantity(.short))], blockers: [])
        let copy = AllophonicRule.FeatureChange(conditions: [.neighbour(next, matches: .feature(.quantity(.short)))],
                                                stageID: "spread", trigger: search, operation: .copyFromTrigger(.quantity))
        let groups = [["i", "i"], ["i", "i"]]
        let phonology = try lengtheningPhonology(with: copy)
        let trace = try phonology.trace(phonologicalWord: word(groups: groups, stresses: [.unannotated, .unannotated]))
        // If the first /i/ is short, the second /i/ in that same syllable must also be short.
        XCTAssertEqual(trace.possibleChanges.filter { $0.rule == copy }, [.init(rule: copy, targetIndex: 0, triggerIndex: 3, donorIndex: 3)])
        XCTAssertEqual(trace.syllables[0].nucleus, [.undetermined])
        try checkCompletions(of: groups, in: phonology, against: trace)
    }
}

private extension StagedStressRegressionTests {
    func checkCompletions(of groups: [[Phoneme.ID]], in phonology: Phonology, against trace: WordRealizationTrace) throws {
        let grades: [Syllable.Stress] = [.primary, .secondary, .unstressed]
        let assignments = groups.reduce([[]] as [[Syllable.Stress]]) { partial, _ in
            partial.flatMap { prefix in grades.map { prefix + [$0] } }
        }
        let completions = try assignments.map { try phonology.trace(phonologicalWord: word(groups: groups, stresses: $0)) }
        let first = try XCTUnwrap(completions.first)
        let common = completions.reduce(first.guaranteedChanges) { $0.intersection($1.guaranteedChanges) }
        let all = completions.reduce(into: Set<WordRealizationTrace.Change>()) { $0.formUnion($1.guaranteedChanges) }
        XCTAssertTrue(completions.allSatisfy { $0.possibleChanges.isEmpty })
        XCTAssertEqual(trace.guaranteedChanges, common)
        XCTAssertEqual(trace.possibleChanges, all.subtracting(common))
        first.syllables.enumerated().forEach { syllable, realized in
            realized.nucleus.enumerated().forEach { index, phone in
                let certain = completions.allSatisfy { $0.syllables[syllable].nucleus[index] == phone }
                XCTAssertEqual(trace.syllables[syllable].nucleus[index], certain ? phone : .undetermined)
            }
        }
    }

    func checkConflictingDonor(conditions: Set<AllophonicRule.Condition>, classes: [PhonemeClass.ID: PhonemeClass] = [:],
                               expectedTarget: PhoneRealization) throws {
        let lengthenTarget = AllophonicRule.FeatureChange(conditions: conditions, stageID: "test", operation: .set(.quantity(.long)))
        let oral = AllophonicRule.FeatureChange(conditions: [], stageID: "nasality", operation: .set(.nasality(.oral)))
        let nasal = AllophonicRule.FeatureChange(conditions: [.stress(.primary)], stageID: "nasality", operation: .set(.nasality(.nasal)))
        let phonology = try Phonology(phonemeClasses: classes, phonemes: inventory,
                                      surfaceProfiles: ["a": SurfaceProfile(rules: [lengthenTarget]), "i": SurfaceProfile(rules: [oral, nasal])],
                                      processStages: [.init(id: "nasality", input: .underlying), .init(id: "test", input: .previousStage)])
        let syllables = try [Syllable(nucleus: ["a"], stress: .unstressed), Syllable(nucleus: ["i"], stress: .unannotated)]
        let result = try phonology.trace(phonologicalWord: syllables)
        XCTAssertEqual(result.syllables.map(\.nucleus), [[expectedTarget], [.undetermined]])
        XCTAssertEqual(try phonology.realize(phonologicalWord: syllables), result.syllables)
        XCTAssertFalse(result.guaranteedChanges.contains { $0.rule == lengthenTarget })
        XCTAssertFalse(result.possibleChanges.contains { $0.rule == lengthenTarget })
    }

    var inventory: [Phoneme.ID: Phoneme] {
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let high = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        return ["a", "i", "ĩ"].reduce(into: [:]) { inventory, id in
            inventory[id] = Phoneme(id: id, kind: .vowel(.init(initialQuality: id == "a" ? quality : high)),
                                    phonation: .modal, nasality: id == "ĩ" ? .nasal : .oral, quantity: .short)
        }
    }

    var lengthen: AllophonicRule.FeatureChange {
        .init(conditions: [.inStressedSyllable], stageID: "lengthen", operation: .set(.quantity(.long)))
    }

    func lengtheningPhonology(with rule: AllophonicRule.FeatureChange) throws -> Phonology {
        try Phonology(phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [rule]), "i": SurfaceProfile(rules: [lengthen])],
                      processStages: [.init(id: "lengthen", input: .underlying), .init(id: "spread", input: .previousStage)])
    }

    func word(groups: [[Phoneme.ID]], stresses: [Syllable.Stress]) throws -> PhonologicalWord {
        let target = try Syllable(nucleus: ["a"], stress: .unstressed)
        let interveners = try zip(groups, stresses).map { try Syllable(nucleus: $0, stress: $1) }
        return try [target] + interveners + [Syllable(nucleus: ["ĩ"], stress: .primary)]
    }
}
