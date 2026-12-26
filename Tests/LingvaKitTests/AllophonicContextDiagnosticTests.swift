import LingvaKit
import XCTest

final class AllophonicContextDiagnosticTests: XCTestCase {
    func testConflictRequiresCompatibleIDsOnEachSideOfTheTarget() throws {
        let left = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let right = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let rightInWord = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let beforeI = AllophonicRule(conditions: [.neighbour(right, matches: .id("i"))], output: Phone("a"))
        let beforeU = AllophonicRule(conditions: [.neighbour(rightInWord, matches: .id("u"))], output: Phone("e"))
        let afterU = AllophonicRule(conditions: [.neighbour(left, matches: .id("u"))], output: Phone("i"))
        let alsoBeforeI = AllophonicRule(conditions: [.neighbour(rightInWord, matches: .id("i"))], output: Phone("o"))
        func diagnostics(_ second: AllophonicRule) throws -> [Phonology.Diagnostic] {
            try Phonology(phonemeRules: ["a": [beforeI, second]], phonemes: inventory).authoringDiagnostics
        }
        XCTAssertEqual(try diagnostics(beforeU), [])
        XCTAssertEqual(try diagnostics(afterU), [
            .conflictingOutputs(target: "a", first: .phoneme(beforeI), second: .phoneme(afterU))
        ])
        XCTAssertEqual(try diagnostics(alsoBeforeI), [
            .conflictingOutputs(target: "a", first: .phoneme(beforeI), second: .phoneme(alsoBeforeI))
        ])
    }

    func testUnreachableCodaVariationClearsWhenTargetIsLicensedInCoda() throws {
        let rule = try AllophonicVariation(conditions: [.inConstituent(.coda)], outputs: [Phone("a"), Phone("ɑ")])
        func diagnostics(nucleus: String, codas: Set<[Phoneme.Match]>) throws -> [Phonology.Diagnostic] {
            try Phonology(phonemes: inventory, syllablePatterns: [.onset: [[]], .nucleus: [[.id(nucleus)]], .coda: codas],
                          variationRules: ["a": [rule]]).authoringDiagnostics
        }
        XCTAssertEqual(try diagnostics(nucleus: "a", codas: [[]]), [
            .unreachableVariation(target: "a", rule: rule, reason: "no licensed occurrence of the target satisfies all conditions")
        ])
        XCTAssertEqual(try diagnostics(nucleus: "a", codas: [[], [.id("a")]]), [])
        XCTAssertEqual(try diagnostics(nucleus: "i", codas: [[]]), [.unlicensedTarget(target: "a")])
    }

    func testVariationNeedsBothNeighboursAtTheSameLicensedOccurrence() throws {
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let variation = try AllophonicVariation(conditions: [.neighbour(previous, matches: .id("i")), .neighbour(next, matches: .id("u"))],
                                                outputs: [Phone("a"), Phone("ə")])
        func diagnostics(_ nuclei: [[String]]) throws -> [Phonology.Diagnostic] {
            let patterns = Set(nuclei.map { $0.map(Phoneme.Match.id) })
            return try Phonology(phonemes: inventory, syllablePatterns: [.onset: [[]], .nucleus: patterns, .coda: [[]]],
                                 variationRules: ["a": [variation]]).authoringDiagnostics
        }
        let separate = [["i", "a", "i"], ["u", "a", "u"]]
        XCTAssertEqual(try diagnostics(separate), [
            .unreachableVariation(target: "a", rule: variation, reason: "no licensed occurrence of the target satisfies all conditions")
        ])
        XCTAssertEqual(try diagnostics(separate + [["i", "a", "u"]]), [])
    }

    private var inventory: [Phoneme.ID: Phoneme] {
        Dictionary(uniqueKeysWithValues: ["a", "i", "u"].map { ($0, PhonemeFixture.vowel(id: $0)) })
    }
}
