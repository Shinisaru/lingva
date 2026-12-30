import LingvaKit
import XCTest

final class NonlocalContextReviewTests: XCTestCase {
    func testConflictRequiresBothNeighboursInOneLicensedWord() throws {
        let a = try syllable(nucleus: "a")
        let b = try syllable(nucleus: "b")
        let t = try syllable(nucleus: "t")
        let afterA = allophone(direction: .previous, adjacentTo: "a", output: "b")
        let beforeT = allophone(direction: .next, adjacentTo: "t", output: "w")
        let both = AllophonicRule(conditions: afterA.conditions.union(beforeT.conditions), output: Phone("w"))
        let patterns: Patterns = [.onset: [[]], .nucleus: [[.id("a")], [.id("b")], [.id("t")]], .coda: [[]]]

        let hard = try profile(rules: [afterA, beforeT], patterns: patterns, ban: pair())
        XCTAssertNoThrow(try hard.validate(phonologicalWord: [a, b]))
        XCTAssertNoThrow(try hard.validate(phonologicalWord: [b, t]))
        XCTAssertThrowsError(try hard.validate(phonologicalWord: [a, b, t]))
        XCTAssertEqual(hard.authoringDiagnostics, [])

        let soft = try profile(rules: [afterA, beforeT], patterns: patterns, ban: pair(effect: .penalty(1)))
        XCTAssertTrue(soft.authoringDiagnostics.contains { diagnostic in
            switch diagnostic {
            case .conflictingOutputs: true
            default: false
            }
        })

        let conjunction = try profile(rules: [both], patterns: patterns, ban: pair())
        XCTAssertEqual(try conjunction.realize(b).nucleus, [.realized(Phone("b"))])
        XCTAssertEqual(conjunction.authoringDiagnostics, [
            .unreachableRule(target: "b", rule: both, reason: "no licensed occurrence of the target satisfies all conditions")
        ])
    }

    func testCyclicContextWithAnUnboundedMaximumDistinguishesTheMinimumGap() throws {
        let beforeT = allophone(direction: .next, adjacentTo: "t", output: "w")
        let phonology = try profile(rules: [beforeT], ban: pair(minimum: 2, maximum: .max))
        let short = try syllable(nucleus: "a", coda: ["b"])
        let long = try syllable(nucleus: "a", coda: ["b", "b"])
        XCTAssertEqual(try phonology.realize(short).coda.last, .undetermined)
        XCTAssertEqual(try phonology.realize(long).coda.last, .realized(Phone("b")))
    }

    func testEdgeRestrictedFragmentRequiresACompleteLicensedPlacement() throws {
        let fragment = try syllable(nucleus: "a", coda: ["b"])
        let neighbor = try syllable(nucleus: "x", coda: ["b"])
        let patterns: Patterns = [.onset: [[]], .nucleus: [[.id("a")], [.id("x")]], .coda: [[.id("b")]]]
        let edges = [ForbiddenJuncture.Scope.wordInitial, .wordFinal].map { scope in
            ForbiddenJuncture(kind: .nucleusCoda, left: .id("a"), right: .id("b"), scope: scope)
        }
        let legal = try profile(patterns: patterns, junctures: edges, ban: pair(left: "x", right: "a", minimum: 2, maximum: 2))
        let blocked = try profile(patterns: patterns, junctures: edges, ban: pair(left: "x", right: "a"))
        XCTAssertNoThrow(try legal.validate(phonologicalWord: [neighbor, fragment, neighbor]))
        XCTAssertThrowsError(try legal.validate(phonologicalWord: [fragment]))
        XCTAssertNoThrow(try fragment.validate(in: language(legal)))
        XCTAssertEqual(try legal.weight(of: fragment), .heavy)
        XCTAssertThrowsError(try fragment.validate(in: language(blocked))) { error in
            XCTAssertEqual(error as? Syllable.ValidationError, .noLicensedWordPosition)
        }
        XCTAssertThrowsError(try blocked.weight(of: fragment)) { error in
            XCTAssertEqual(error as? Syllable.ValidationError, .noLicensedWordPosition)
        }
    }

    func testFragmentRejectsAnInternalWordBanWithBothConstituentLocations() throws {
        let fragment = try syllable(nucleus: "a", coda: ["b", "t"])
        let ban = try pair()
        let hard = try profile(ban: ban)
        let expected = NonlocalPhonotacticError(
            violation: .init(ruleID: ban.id, domain: .word, leftSegmentIndex: 0, rightSegmentIndex: 2, interveningCount: 1),
            left: .init(syllableIndex: 0, constituent: .nucleus, position: 0),
            right: .init(syllableIndex: 0, constituent: .coda, position: 1)
        )
        XCTAssertThrowsError(try fragment.validate(in: language(hard))) { XCTAssertEqual($0 as? NonlocalPhonotacticError, expected) }
        XCTAssertThrowsError(try hard.weight(of: fragment)) { XCTAssertEqual($0 as? NonlocalPhonotacticError, expected) }
        XCTAssertThrowsError(try hard.realize(fragment)) { XCTAssertEqual($0 as? NonlocalPhonotacticError, expected) }

        try [pair(effect: .penalty(1)), pair(domain: .root)].forEach { control in
            let phonology = try profile(ban: control)
            XCTAssertNoThrow(try fragment.validate(in: language(phonology)))
            XCTAssertEqual(try phonology.weight(of: fragment), .heavy)
        }
    }

    func testImpossiblePairBoundsAndEmptyEndpointSetsLeaveCyclicContextsAvailable() throws {
        let beforeT = allophone(direction: .next, adjacentTo: "t", output: "w")
        let fragment = try syllable(nucleus: "a", coda: ["b"])
        let empty = try NonlocalPhonotacticRule(
            id: "empty-endpoint", domain: .word, left: .id("a"), right: .feature(.quantity(.overlong)), order: .either,
            minimumIntervening: .max - 10, maximumIntervening: .max, effect: .forbidden
        )
        let controls = try [pair(minimum: .max, maximum: .max), pair(minimum: .max - 1, maximum: .max), empty]
        try controls.forEach { rule in
            let phonology = try profile(rules: [beforeT], ban: rule)
            XCTAssertEqual(try phonology.realize(fragment).coda, [.undetermined])
            XCTAssertEqual(phonology.authoringDiagnostics, [])
        }
    }

    func testIsolatedRealizationRemovesOnlyTheForbiddenContinuation() throws {
        let beforeT = allophone(direction: .next, adjacentTo: "t", output: "w")
        let fragment = try syllable(nucleus: "a", coda: ["b"])
        let hard = try profile(rules: [beforeT], ban: pair())
        let soft = try profile(rules: [beforeT], ban: pair(effect: .penalty(1)))
        let root = try profile(rules: [beforeT], ban: pair(domain: .root))
        XCTAssertEqual(try hard.realize(fragment).coda, [.realized(Phone("b"))])
        XCTAssertEqual(try soft.realize(fragment).coda, [.undetermined])
        XCTAssertEqual(try root.realize(fragment).coda, [.undetermined])
    }

    func testMarginIsExcludedWhenTheForbiddenEndpointIsFartherAway() throws {
        let beforeX = allophone(direction: .next, adjacentTo: "x", output: "w")
        let fragment = try syllable(nucleus: "a", coda: ["b"])
        let following = try syllable(nucleus: "a", onset: ["x", "t"])
        let patterns: Patterns = [.onset: [[], [.id("x"), .id("t")]], .nucleus: [[.id("a")]], .coda: [[], [.id("b")]]]
        let hard = try profile(rules: [beforeX], patterns: patterns, ban: pair(minimum: 2, maximum: 2))
        let soft = try profile(rules: [beforeX], patterns: patterns, ban: pair(minimum: 2, maximum: 2, effect: .penalty(1)))
        XCTAssertThrowsError(try hard.validate(phonologicalWord: [fragment, following]))
        XCTAssertNoThrow(try soft.validate(phonologicalWord: [fragment, following]))
        XCTAssertEqual(try hard.realize(fragment).coda, [.realized(Phone("b"))])
        XCTAssertEqual(try soft.realize(fragment).coda, [.undetermined])
    }
}

private extension NonlocalContextReviewTests {
    typealias Patterns = [Syllable.Constituent: Set<[Phoneme.Match]>]

    var inventory: [Phoneme.ID: Phoneme] {
        ["a": PhonemeFixture.vowel(id: "a"), "b": PhonemeFixture.consonant(id: "b"),
         "t": PhonemeFixture.consonant(id: "t"), "x": PhonemeFixture.consonant(id: "x")]
    }

    func allophone(direction: AllophonicRule.Neighbour.Direction, adjacentTo id: Phoneme.ID, output: String) -> AllophonicRule {
        .init(conditions: [.neighbour(.init(direction: direction, domain: .samePhonologicalWord), matches: .id(id))], output: Phone(output))
    }

    func language(_ phonology: Phonology) -> Language {
        .init(id: "test", name: "Test", phonology: phonology)
    }

    func pair(
        domain: NonlocalPhonotacticRule.Domain = .word, left: Phoneme.ID = "a", right: Phoneme.ID = "t",
        minimum: Int = 1, maximum: Int = 1, effect: NonlocalPhonotacticRule.Effect = .forbidden
    ) throws -> NonlocalPhonotacticRule {
        try .init(id: "pair", domain: domain, left: .id(left), right: .id(right), order: .listed,
                  minimumIntervening: minimum, maximumIntervening: maximum, effect: effect)
    }

    func profile(
        rules: Set<AllophonicRule> = [], patterns: Patterns = [:], junctures: [ForbiddenJuncture] = [], ban: NonlocalPhonotacticRule
    ) throws -> Phonology {
        try .init(elsewherePhones: rules.isEmpty ? [:] : ["b": Phone("b")], phonemeRules: rules.isEmpty ? [:] : ["b": rules],
                  phonemes: inventory, syllablePatterns: patterns, weightCriterion: .longVowelOrCoda,
                  forbiddenJunctures: junctures, nonlocalRules: [ban])
    }

    func syllable(nucleus: Phoneme.ID, onset: [Phoneme.ID] = [], coda: [Phoneme.ID] = []) throws -> Syllable {
        try .init(coda: coda, nucleus: [nucleus], onset: onset, stress: .unstressed)
    }
}
