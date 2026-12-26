import LingvaKit
import XCTest

final class SequenceRealizationTests: XCTestCase {
    func testAllMatchesReadTheOriginalWordAndEachHasItsOwnNewSyllable() throws {
        let insertion = try SequenceRule(id: "insert", pattern: [.id("a")], output: [
            retained(0), .init(material: .phone(Phone("a"), sources: []), placement: .newSyllable(group: 0, constituent: .nucleus),
                               moras: .specified([.new]))
        ])
        let word = try [syllable(["a"]), syllable(["a"])]
        let result = try phonology([insertion]).trace(phonologicalWord: word)
        XCTAssertEqual(result.alignment.syllableSources, [0, nil, 1, nil])
        XCTAssertEqual(result.alignment.outputSources, [[0], [], [1], []])
        XCTAssertEqual(result.alignment.applications, [
            SequenceApplication(ruleID: "insert", inputRange: 0..<1, outputRange: 0..<2),
            SequenceApplication(ruleID: "insert", inputRange: 1..<2, outputRange: 2..<4)
        ])
    }

    func testCoalescenceAndSplittingRetainBothDirectionsOfCorrespondence() throws {
        let fusion = try SequenceRule(id: "fusion", pattern: [.id("a"), .id("i")], output: [
            .init(material: .phone(Phone("e"), sources: [0, 1]), placement: .input(0), moras: .inherit(0))
        ])
        let split = try SequenceRule(id: "split", pattern: [.id("u")], output: [
            .init(material: .phone(Phone("u"), sources: [0]), placement: .input(0), moras: .inherit(0)),
            .init(material: .phone(Phone("w"), sources: [0]), placement: .inSyllable(of: 0, constituent: .coda), moras: .specified([]))
        ])
        let word = try [syllable(["a", "i"]), syllable(["u"])]
        let result = try phonology([split, fusion]).trace(phonologicalWord: word)
        XCTAssertEqual(result.syllables.map(\.nucleus), [[.realized(Phone("e"))], [.realized(Phone("u"))]])
        XCTAssertEqual(result.syllables[1].coda, [.realized(Phone("w"))])
        XCTAssertEqual(result.alignment.outputSources, [[0, 1], [2], [2]])
        XCTAssertEqual(result.alignment.inputOutputs, [[0], [0], [1, 2]])
        XCTAssertEqual(result.alignment.applications, [
            SequenceApplication(ruleID: "fusion", inputRange: 0..<2, outputRange: 0..<1),
            SequenceApplication(ruleID: "split", inputRange: 2..<3, outputRange: 1..<3)
        ])
    }

    func testDeletionAndUnmappedMaterialHaveDifferentAlignment() throws {
        let delete = try SequenceRule(id: "delete", pattern: [.id("x")], atEnd: true, output: [])
        let system = try phonology([delete])
        let word = try [syllable(["x", "a", "x"])]
        let result = try system.trace(phonologicalWord: word)
        XCTAssertEqual(result.syllables[0].nucleus, [.unmapped, .realized(Phone("a"))])
        XCTAssertEqual(result.alignment.outputSources, [[0], [1]])
        XCTAssertEqual(result.alignment.inputOutputs, [[0], [1], []])
        XCTAssertEqual(result.alignment.applications, [.init(ruleID: "delete", inputRange: 2..<3, outputRange: 2..<2)])

        let erased = try system.trace(phonologicalWord: [syllable(["x"])])
        XCTAssertEqual(erased.syllables, [])
        XCTAssertEqual(erased.alignment.inputOutputs, [[]])
        XCTAssertTrue(erased.alignment.outputSources.isEmpty)
        XCTAssertTrue(erased.alignment.syllableSources.isEmpty)
        XCTAssertThrowsError(try system.trace(phonologicalWord: [])) { XCTAssertTrue($0 is EmptyPhonologicalWordError) }
    }

    func testInsertionCreatesANewNucleusWithResyllabifiedOnset() throws {
        let repair = try SequenceRule(id: "epenthesis", pattern: [.id("k"), .id("t")], output: [
            .init(material: .input(0), placement: .newSyllable(group: 0, constituent: .onset), moras: .specified([])),
            .init(material: .phone(Phone("ə"), sources: []), placement: .newSyllable(group: 0, constituent: .nucleus),
                  moras: .specified([.new])),
            retained(1)
        ])
        let word = try [Syllable(coda: ["k"], nucleus: ["a"], stress: .primary),
                        Syllable(nucleus: ["a"], onset: ["t"], stress: .unstressed)]
        let system = try phonology([repair])
        let output = try system.trace(phonologicalWord: word)
        XCTAssertEqual(try system.realize(phonologicalWord: word), output.syllables)
        XCTAssertEqual(output.syllables.map(\.onset), [[], [.realized(Phone("k"))], [.realized(Phone("t"))]])
        XCTAssertEqual(output.syllables.map(\.nucleus), [[.realized(Phone("a"))], [.realized(Phone("ə"))], [.realized(Phone("a"))]])
        XCTAssertTrue(output.syllables.allSatisfy(\.coda.isEmpty))
        XCTAssertEqual(output.alignment.outputSources, [[0], [1], [], [2], [3]])
        XCTAssertEqual(output.alignment.inputOutputs, [[0], [1], [3], [4]])
        XCTAssertEqual(output.alignment.syllableSources, [0, nil, 1])
        XCTAssertThrowsError(try system.realize(word[0])) { XCTAssertTrue($0 is CompletePhonologicalWordRequiredError) }
    }

    func testInvalidSurfaceSyllableTopologyIdentifiesItsLocation() throws {
        let newNucleus = SequenceRule.Output(material: .phone(Phone("ə"), sources: []),
                                             placement: .newSyllable(group: 0, constituent: .nucleus), moras: .specified([.new]))
        let interrupted = try SequenceRule(id: "interrupted", pattern: [.id("a"), .id("i")],
                                           output: [retained(0), newNucleus, retained(1)])
        let lateOnset = try SequenceRule(id: "order", pattern: [.id("a"), .id("i")], output: [
            retained(0), .init(material: .input(1), placement: .inSyllable(of: 0, constituent: .onset), moras: .specified([]))
        ])
        let missing = try SequenceRule(id: "no-nucleus", pattern: [.id("a"), .id("i")], output: [
            .init(material: .input(0), placement: .inSyllable(of: 0, constituent: .onset), moras: .specified([]))
        ])
        let malformed: [(SequenceRule, SequenceRealizationError)] = [
            (interrupted, .discontinuousSyllable(outputIndex: 2)),
            (lateOnset, .outOfOrderConstituent(outputIndex: 1, constituent: .onset)),
            (missing, .missingNucleus(outputSyllable: 0))
        ]
        let word = try [syllable(["a", "i"])]
        try malformed.forEach { rule, expected in
            let system = try phonology([rule])
            XCTAssertThrowsError(try system.realize(phonologicalWord: word)) { XCTAssertEqual($0 as? SequenceRealizationError, expected) }
        }
    }

    func testOverlappingMatchesAreDiagnosedIncludingTwoMatchesOfTheSameRule() throws {
        let first = try SequenceRule(id: "a-rule", pattern: [.id("a"), .id("a")], output: [])
        let other = try SequenceRule(id: "z-rule", pattern: [.id("a")], output: [])
        let word = try [syllable(["a", "a", "a"])]
        let overlap: [(rules: [SequenceRule], error: SequenceRealizationError)] = [
            ([first], .overlappingMatches(firstRule: "a-rule", firstRange: 0..<2, secondRule: "a-rule", secondRange: 1..<3)),
            ([other, first], .overlappingMatches(firstRule: "a-rule", firstRange: 0..<2, secondRule: "z-rule", secondRange: 0..<1))
        ]
        try overlap.forEach { fixture in
            let system = try phonology(fixture.rules)
            XCTAssertThrowsError(try system.trace(phonologicalWord: word)) { XCTAssertEqual($0 as? SequenceRealizationError, fixture.error) }
        }
    }

    func testReorderingRepeatedIDsUsesOccurrenceIdentityAndPreservesPhones() throws {
        let rule = try SequenceRule(id: "reorder", pattern: [.id("a"), .id("i"), .id("a")], atStart: true, output: [
            retained(2), retained(0), retained(1)
        ])
        let system = try phonology([rule])
        let word = try [syllable(["a", "i", "a", "k"])]
        let trace = try system.trace(phonologicalWord: word)
        XCTAssertEqual(trace.syllables[0].nucleus, ["a", "a", "i", "k"].map { .realized(Phone($0)) })
        XCTAssertEqual(trace.alignment.outputSources, [[2], [0], [1], [3]])
        XCTAssertEqual(trace.alignment.inputOutputs, [[1], [2], [0], [3]])
        XCTAssertTrue(try system.trace(phonologicalWord: [syllable(["k", "a", "i", "a"])]).alignment.applications.isEmpty)
    }
}

private extension SequenceRealizationTests {
    func phonology(_ sequenceRules: [SequenceRule]) throws -> Phonology {
        let vowels = ["a", "i", "u"].map(PhonemeFixture.vowel(id:))
        let consonants = ["k", "t", "x"].map(PhonemeFixture.consonant(id:))
        let inventory = Dictionary(uniqueKeysWithValues: (vowels + consonants).map { ($0.id, $0) })
        let fixed: [String: Set<AllophonicRule>] = Dictionary(uniqueKeysWithValues: ["a", "i", "k", "t", "u"].map {
            ($0, [AllophonicRule(conditions: [], output: Phone($0))])
        })
        return try Phonology(phonemeRules: fixed, phonemes: inventory, sequenceRules: sequenceRules)
    }

    func retained(_ offset: Int) -> SequenceRule.Output {
        .init(material: .input(offset), placement: .input(offset), moras: .inherit(offset))
    }

    func syllable(_ nucleus: [String]) throws -> Syllable {
        try Syllable(nucleus: nucleus, stress: .unstressed)
    }
}
