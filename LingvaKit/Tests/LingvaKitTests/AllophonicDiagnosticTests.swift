import LingvaKit
import XCTest

final class AllophonicDiagnosticTests: XCTestCase {
    func testConstituentRulesCoverElsewhereOnlyWhenAllStressContextsMatch() throws {
        let margins: [Set<AllophonicRule.Condition>] = [[.inConstituent(.onset)], [.inConstituent(.coda)]]
        XCTAssertTrue(try fallbackIsUnreachable(margins + [[.inConstituent(.nucleus)]]))
        XCTAssertFalse(try fallbackIsUnreachable(margins))
        XCTAssertFalse(try fallbackIsUnreachable(margins + [[.inConstituent(.nucleus), .inStressedSyllable]]))
    }

    func testDiagnosticsIdentifyContradictionsAndRetainTheOriginalRules() throws {
        let start = AllophonicRule.Condition.atWordEdge(.start)
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .samePhonologicalWord)
        let sameSyllable = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let overlappingRoles = AllophonicRule(conditions: [.inConstituent(.onset), .inConstituent(.coda)], output: Phone("a"))
        let beyondStart = AllophonicRule(conditions: [start, .neighbour(previous, matches: .id("a"))], output: Phone("b"))
        let contradictoryTests = AllophonicRule(conditions: [
            .neighbour(previous, matches: .id("a")), .neighbour(sameSyllable, matches: .id("b"))
        ], output: Phone("c"))
        let unconditional = AllophonicRule(conditions: [], output: Phone("d"))
        let independent = AllophonicRule(conditions: [
            .atWordEdge(.start), .atWordEdge(.end), .inConstituent(.nucleus)
        ], output: Phone("e"))
        let phonology = try Phonology(allophonicRules: [
            "a": .init(elsewhere: Phone("ə"), rules: [unconditional, independent, overlappingRoles, beyondStart, contradictoryTests]),
            "b": .init(rules: [independent])
        ], phonemes: ["a": PhonemeFixture.vowel(id: "a"), "b": PhonemeFixture.consonant(id: "b")])

        XCTAssertEqual(phonology.authoringDiagnostics, [
            .unreachableRule(target: "a", rule: overlappingRoles, reason: "the target would have to belong to multiple constituents (coda, onset)"),
            .unreachableRule(target: "a", rule: beyondStart, reason: "a word-initial segment cannot have a preceding neighbour in the word"),
            .unreachableRule(target: "a", rule: contradictoryTests, reason: "no inventory phoneme satisfies all tests on the previous neighbour"),
            .unreachableElsewhere(target: "a")
        ])
        XCTAssertEqual(phonology.allophonicRules["a"]?.rules.count, 5)
    }

    func testEveryWordNeighbourOrBoundaryCoversOneDirection() throws {
        func conditions(in domain: AllophonicRule.Neighbour.Domain) -> [Set<AllophonicRule.Condition>] {
            let previous = AllophonicRule.Neighbour(direction: .previous, domain: domain)
            return [[.atWordEdge(.start)], [.neighbour(previous, matches: .id("a"))], [.neighbour(previous, matches: .id("b"))]]
        }
        let word = conditions(in: .samePhonologicalWord)
        XCTAssertTrue(try fallbackIsUnreachable(word))
        XCTAssertFalse(try fallbackIsUnreachable(Array(word.dropLast())))
        XCTAssertFalse(try fallbackIsUnreachable(conditions(in: .sameSyllable)))
        XCTAssertFalse(try fallbackIsUnreachable([[.atWordEdge(.start)], [.atWordEdge(.end)]]))
    }

    func testOnsetCoverageDistinguishesTheFirstSegmentFromFollowingOnsetMembers() throws {
        let earlier = AllophonicRule.Neighbour(direction: .previous, domain: .sameOnset)
        let rules: [Set<AllophonicRule.Condition>] = [
            [.inConstituent(.coda)], [.inConstituent(.nucleus)], [.firstInOnset],
            [.neighbour(earlier, matches: .id("a"))], [.neighbour(earlier, matches: .id("b"))]
        ]
        XCTAssertTrue(try fallbackIsUnreachable(rules))
        XCTAssertFalse(try fallbackIsUnreachable(Array(rules.dropLast())))
    }

    func testTwoSidedCoverageIncludesTheSingleSegmentWord() throws {
        func alternatives(_ direction: AllophonicRule.Neighbour.Direction) -> [AllophonicRule.Condition] {
            let neighbour = AllophonicRule.Neighbour(direction: direction, domain: .samePhonologicalWord)
            return [
                .atWordEdge(direction == .previous ? .start : .end),
                .neighbour(neighbour, matches: .feature(.nasality(.nasal))), .neighbour(neighbour, matches: .feature(.nasality(.oral)))
            ]
        }
        let rules = alternatives(.previous).flatMap { previous in alternatives(.next).map { Set([previous, $0]) } }
        let singleSegment: Set<AllophonicRule.Condition> = [.atWordEdge(.start), .atWordEdge(.end)]
        XCTAssertTrue(try fallbackIsUnreachable(rules))
        XCTAssertFalse(try fallbackIsUnreachable(rules.filter { $0 != singleSegment }))
    }

    func testWordMedialSyllableMayHaveAPreviousWordNeighbourAtItsOnset() throws {
        let inventory = ["b": PhonemeFixture.consonant(id: "b")]
        let previous = AllophonicRule.Condition.neighbour(
            .init(direction: .previous, domain: .samePhonologicalWord), matches: .id("b")
        )
        let bothPlaces = AllophonicRule(conditions: [
            .neighbour(.init(direction: .next, domain: .sameOnset), matches: .feature(.consonantPrimaryPlace(.bilabial))),
            .neighbour(.init(direction: .next, domain: .sameOnset), matches: .feature(.consonantPrimaryPlace(.velar)))
        ], output: Phone("b"))
        let initialInSyllable = AllophonicRule(conditions: [.firstInOnset, previous], output: Phone("b"))
        let phonology = try Phonology(allophonicRules: ["b": .init(rules: [initialInSyllable, bothPlaces])], phonemes: inventory)
        XCTAssertTrue(phonology.authoringDiagnostics.isEmpty)
    }

    private func fallbackIsUnreachable(_ conditions: [Set<AllophonicRule.Condition>]) throws -> Bool {
        // Even when every output is identical, the diagnostic depends on which rule supplied it.
        let phone = Phone("b")
        let rules = Set(conditions.map { AllophonicRule(conditions: $0, output: phone) })
        let phonology = try Phonology(allophonicRules: ["b": .init(elsewhere: phone, rules: rules)], phonemes: [
            "a": PhonemeFixture.vowel(id: "a"), "b": PhonemeFixture.consonant(id: "b")
        ])
        return phonology.authoringDiagnostics.contains(.unreachableElsewhere(target: "b"))
    }
}
