import LingvaKit
import XCTest

final class AllophonicDiagnosticTests: XCTestCase {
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

    func testWordMedialSyllableMayHaveAPreviousWordNeighbourAtItsOnset() throws {
        let inventory = ["b": PhonemeFixture.consonant(id: "b")]
        let previous = AllophonicRule.Condition.neighbour(
            .init(direction: .previous, domain: .samePhonologicalWord), matches: .id("b")
        )
        let bothPlaces = AllophonicRule(conditions: [
            .neighbour(.init(direction: .next, domain: .sameOnset), matches: .consonantPrimaryPlace(.bilabial)),
            .neighbour(.init(direction: .next, domain: .sameOnset), matches: .consonantPrimaryPlace(.velar))
        ], output: Phone("b"))
        let initialInSyllable = AllophonicRule(conditions: [.firstInOnset, previous], output: Phone("b"))
        let phonology = try Phonology(allophonicRules: ["b": .init(rules: [initialInSyllable, bothPlaces])], phonemes: inventory)
        XCTAssertTrue(phonology.authoringDiagnostics.isEmpty)
    }
}
