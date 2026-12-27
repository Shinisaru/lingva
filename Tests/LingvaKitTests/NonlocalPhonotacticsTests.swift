import Foundation
import LingvaKit
import XCTest

final class NonlocalPhonotacticsTests: XCTestCase {
    func testArabicRootPreferencesUseOnlySuppliedRadicals() throws {
        // Frisch et al. Table I compares adjacent and nonadjacent labial pairs.
        // The weights illustrate that ordering without estimating Arabic root probabilities.
        let labials = PhonemeClass(id: "labials", predicates: [.consonant(.primaryPlace(.bilabial))])
        let adjacent = try NonlocalPhonotacticRule(
            id: "adjacent-labials", domain: .root, left: .memberOf(labials.id), right: .memberOf(labials.id),
            order: .either, minimumIntervening: 0, maximumIntervening: 0, effect: .penalty(4)
        )
        let nonadjacent = try NonlocalPhonotacticRule(
            id: "separated-labials", domain: .root, left: .memberOf(labials.id), right: .memberOf(labials.id),
            order: .either, minimumIntervening: 1, maximumIntervening: 1, effect: .penalty(1)
        )
        let phonology = try Phonology(phonemeClasses: [labials.id: labials], phonemes: inventory, nonlocalRules: [adjacent, nonadjacent])
        let controlled = try phonology.evaluatePhonotactics(of: ["b", "m", "s"], roots: [[0, 1, 2]])
        // Lane lists b-s-m, ‘smile’. Its finite preference cost leaves it eligible.
        let attested = try phonology.evaluatePhonotactics(of: ["b", "s", "m"], roots: [[0, 1, 2]])
        let neutral = try phonology.evaluatePhonotactics(of: ["b", "s", "q"], roots: [[0, 1, 2]])
        let affixed = try phonology.evaluatePhonotactics(of: ["m", "b", "a", "a", "s", "a", "m", "b"], roots: [[1, 4, 6]])
        XCTAssertTrue([controlled, attested, neutral, affixed].allSatisfy { $0.violations.isEmpty })
        XCTAssertEqual(controlled.totalPenalty, 4)
        XCTAssertEqual(attested.totalPenalty, 1)
        XCTAssertEqual(neutral.totalPenalty, 0)
        XCTAssertEqual(affixed.totalPenalty, attested.totalPenalty)
        XCTAssertEqual(affixed.penalties, [.init(match: .init(
            ruleID: "separated-labials", domain: .root(index: 0), leftSegmentIndex: 1, rightSegmentIndex: 6, interveningCount: 1
        ), weight: 1)])
    }

    func testInvalidRootProjectionsReportTheirSourcePositions() throws {
        let phonology = try Phonology(phonemes: inventory)
        let cases: [([[Int]], NonlocalPhonotacticEvaluationError)] = [
            ([[]], .emptyRoot(index: 0)),
            ([[-1]], .invalidRootSegment(rootIndex: 0, position: 0, segmentIndex: -1)),
            ([[0, 3]], .invalidRootSegment(rootIndex: 0, position: 1, segmentIndex: 3)),
            ([[1, 0]], .nonIncreasingRootSegment(rootIndex: 0, position: 1, segmentIndex: 0)),
            ([[0, 0]], .reusedRootSegment(rootIndex: 0, position: 1, segmentIndex: 0)),
            ([[0, 1], [1]], .reusedRootSegment(rootIndex: 1, position: 0, segmentIndex: 1))
        ]
        try cases.forEach { roots, expected in
            XCTAssertThrowsError(try phonology.evaluatePhonotactics(of: ["b", "a", "m"], roots: roots)) { error in
                XCTAssertEqual(error as? NonlocalPhonotacticEvaluationError, expected)
            }
        }
        XCTAssertThrowsError(try phonology.evaluatePhonotactics(of: ["b", "missing"], roots: [[0]])) { error in
            XCTAssertEqual(error as? UnknownPhonemeInSequenceError, .init(id: "missing", index: 1))
        }
    }

    func testOverlappingEitherOrderSelectorsCountEachPairOnceAndOverflowIsLocated() throws {
        let rule = try NonlocalPhonotacticRule(
            id: "same-labials", domain: .root, left: .id("m"), right: .id("m"), order: .either,
            minimumIntervening: 0, maximumIntervening: 0, effect: .penalty(.max)
        )
        let phonology = try Phonology(phonemes: inventory, nonlocalRules: [rule])
        XCTAssertEqual(try phonology.evaluatePhonotactics(of: ["m", "m"], roots: [[0, 1]]).totalPenalty, Int.max)
        let match = NonlocalPhonotacticEvaluation.Match(
            ruleID: rule.id, domain: .root(index: 0), leftSegmentIndex: 1, rightSegmentIndex: 2, interveningCount: 0
        )
        XCTAssertThrowsError(try phonology.evaluatePhonotactics(of: ["m", "m", "m"], roots: [[0, 1, 2]])) { error in
            XCTAssertEqual(error as? NonlocalPhonotacticEvaluationError, .penaltyOverflow(match))
        }
    }

    func testRangeSearchPreservesOrderAcrossOverlappingSelectorsAndSparseRootPositions() throws {
        let labials = PhonemeClass(id: "labials", predicates: [.consonant(.primaryPlace(.bilabial))])
        let rule = try NonlocalPhonotacticRule(
            id: "labial-and-m", domain: .root, left: .memberOf(labials.id), right: .id("m"),
            order: .either, minimumIntervening: 0, maximumIntervening: .max, effect: .forbidden
        )
        let phonology = try Phonology(phonemeClasses: [labials.id: labials], phonemes: inventory, nonlocalRules: [rule])
        let result = try phonology.evaluatePhonotactics(of: ["m", "a", "b", "s", "m", "a", "b"], roots: [[0, 2, 4, 6]])
        let expected = [(0, 2, 0), (0, 4, 1), (0, 6, 2), (2, 4, 0), (4, 6, 0)].map { left, right, gap in
            NonlocalPhonotacticEvaluation.Match(
                ruleID: rule.id, domain: .root(index: 0), leftSegmentIndex: left, rightSegmentIndex: right, interveningCount: gap
            )
        }
        XCTAssertEqual(result.violations, expected)
    }

    func testRootBoundaryAndDirectionalAlternatives() throws {
        let rule = try restriction(domain: .root)
        let phonology = try Phonology(phonemes: inventory, nonlocalRules: [rule])
        let segments = ["b", "a", "s", "a", "m"]
        let matched = try phonology.evaluatePhonotactics(of: segments, roots: [[0, 2, 4]])
        let acrossRoots = try phonology.evaluatePhonotactics(of: segments, roots: [[0, 2], [4]])
        let absentAnalysis = try phonology.evaluatePhonotactics(of: segments)
        let knownNoRoots = try phonology.evaluatePhonotactics(of: segments, roots: [])
        XCTAssertEqual(matched.violations, [.init(
            ruleID: rule.id, domain: .root(index: 0), leftSegmentIndex: 0, rightSegmentIndex: 4, interveningCount: 1
        )])
        XCTAssertEqual(matched.totalPenalty, 0)
        XCTAssertTrue(acrossRoots.violations.isEmpty)
        XCTAssertTrue(acrossRoots.evaluatedRootScope)
        XCTAssertFalse(absentAnalysis.evaluatedRootScope)
        XCTAssertTrue(knownNoRoots.evaluatedRootScope)
        XCTAssertTrue(absentAnalysis.violations.isEmpty)
        XCTAssertTrue(knownNoRoots.violations.isEmpty)

        let reverse = ["m", "a", "s", "a", "b"]
        let either = try Phonology(phonemes: inventory, nonlocalRules: [restriction(domain: .root, order: .either)])
        XCTAssertTrue(try phonology.evaluatePhonotactics(of: reverse, roots: [[0, 2, 4]]).violations.isEmpty)
        XCTAssertEqual(try either.evaluatePhonotactics(of: reverse, roots: [[0, 2, 4]]).violations.count, 1)
        XCTAssertEqual(try either.evaluatePhonotactics(of: segments, roots: [[2], [0, 1, 4]]).violations.first?.domain, .root(index: 1))
    }

    func testWordAndRootRulesUseDifferentGapCounts() throws {
        let shortlist = ["b", "a", "s", "a", "m"]
        let wordRule = try restriction(domain: .word, gap: 3)
        let rootRule = try restriction(domain: .root, gap: 1)
        let phonology = try Phonology(phonemes: inventory, nonlocalRules: [wordRule, rootRule])
        let evaluated = try phonology.evaluatePhonotactics(of: shortlist, roots: [[0, 2, 4]])
        XCTAssertEqual(evaluated.violations.map(\.interveningCount), [3, 1])
        XCTAssertEqual(evaluated.violations.map(\.rightSegmentIndex), [4, 4])
    }

    func testWordBanRejectsParsesAndLocatedProgrammaticForms() throws {
        let rule = try restriction(domain: .word)
        let phonology = try Phonology(phonemes: inventory, nonlocalRules: [rule])
        let syllable = try Syllable(coda: ["m"], nucleus: ["a"], onset: ["b"], stress: .unstressed)
        XCTAssertThrowsError(try phonology.validate(phonologicalWord: [syllable])) { error in
            let expected = NonlocalPhonotacticError(
                violation: .init(ruleID: rule.id, domain: .word, leftSegmentIndex: 0, rightSegmentIndex: 2, interveningCount: 1),
                left: .init(syllableIndex: 0, constituent: .onset, position: 0), right: .init(syllableIndex: 0, constituent: .coda, position: 0)
            )
            XCTAssertEqual(error as? NonlocalPhonotacticError, expected)
        }
        XCTAssertTrue(try Array(phonology.syllabifications(of: ["b", "a", "m"])).isEmpty)
        XCTAssertFalse(try Array(phonology.syllabifications(of: ["b", "a", "q"])).isEmpty)

        let form = try PhonologicalForm(id: "007", syllables: [syllable])
        XCTAssertThrowsError(try Language(id: "test", name: "Test", phonologicalForms: [form.id: form], phonology: phonology)) { error in
            guard case let LanguageConfigurationError.invalidField(id, path, reason) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(id, "test")
            XCTAssertEqual(path, ["phonologicalForms", "007", "syllables", "0", "coda", "0"])
            XCTAssertTrue(reason.contains(rule.id))
        }

        let rootProfile = try Phonology(phonemes: inventory, nonlocalRules: [restriction(domain: .root)])
        XCTAssertNoThrow(try rootProfile.validate(phonologicalWord: [syllable]))
        XCTAssertFalse(try Array(rootProfile.syllabifications(of: ["b", "a", "m"])).isEmpty)
    }
}

private extension NonlocalPhonotacticsTests {
    var inventory: [Phoneme.ID: Phoneme] {
        let descriptions: [(String, Consonant.PlaceOfArticulation, Consonant.MannerOfArticulation, Phoneme.Phonation, Phoneme.Nasality)] = [
            ("b", .bilabial, .stop, .modal, .oral), ("m", .bilabial, .stop, .modal, .nasal),
            ("s", .alveolar, .fricative, .voiceless, .oral), ("q", .uvular, .stop, .voiceless, .oral)
        ]
        let consonants = descriptions.map { id, place, manner, phonation, nasality in
            let consonant = Consonant(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated)
            return (id, Phoneme(id: id, kind: .consonant(consonant), phonation: phonation, nasality: nasality, quantity: .unmarked))
        }
        return Dictionary(uniqueKeysWithValues: consonants + [("a", PhonemeFixture.vowel(id: "a"))])
    }

    func restriction(
        domain: NonlocalPhonotacticRule.Domain, order: NonlocalPhonotacticRule.Order = .listed, gap: Int = 1
    ) throws -> NonlocalPhonotacticRule {
        try .init(id: "\(domain.rawValue)-ban", domain: domain, left: .id("b"), right: .id("m"),
                  order: order, minimumIntervening: gap, maximumIntervening: gap, effect: .forbidden)
    }
}
