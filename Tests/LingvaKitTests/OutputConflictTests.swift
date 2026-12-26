import Foundation
import LingvaKit
import XCTest

final class OutputConflictTests: XCTestCase {
    func testReopenedVersionFiveOverlapIdentifiesClassAndIndividualDeclarations() throws {
        let vowel = PhonemeClass(id: "V", predicates: [.isVowel])
        let target = AllophonicRule(conditions: [.inConstituent(.nucleus)], output: Phone("a"))
        let classRule = ClassAllophonicRule(conditions: [.atWordEdge(.end)], output: .byMember(["a": Phone("ə"), "i": Phone("i")]))
        let profile = try Phonology(
            classRules: [vowel.id: [classRule]], phonemeClasses: [vowel.id: vowel], phonemeRules: ["a": [target]],
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")]
        )
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Language(id: "legacy", name: "Legacy", phonology: profile).save(to: url)
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(file["schemaVersion"] as? Int, 5)
        let reopened = try Language.load(from: url).phonology
        XCTAssertEqual(reopened.authoringDiagnostics, [
            .conflictingOutputs(target: "a", first: .phoneme(target), second: .phonemeClass(id: "V", rule: classRule))
        ])
        let word = try [Syllable(nucleus: ["a"], stress: .unstressed)]
        XCTAssertEqual(try reopened.realize(phonologicalWord: word)[0].nucleus, [.ambiguous([Phone("a"), Phone("ə")])])
    }

    func testVariationConflictNeedsOneLicensedOccurrenceForBothGuards() throws {
        let left = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let right = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let fixed = AllophonicRule(conditions: [.neighbour(left, matches: .id("i"))], output: Phone("a"))
        let variants = try AllophonicVariation(conditions: [.neighbour(right, matches: .id("u"))], outputs: [Phone("a"), Phone("ɑ")])
        func profile(_ patterns: [[String]]) throws -> Phonology {
            try Phonology(
                phonemeRules: ["a": [fixed]],
                phonemes: Dictionary(uniqueKeysWithValues: ["a", "i", "u"].map { ($0, PhonemeFixture.vowel(id: $0)) }),
                syllablePatterns: [.onset: [[]], .nucleus: Set(patterns.map { $0.map(Phoneme.Match.id) }), .coda: [[]]],
                variationRules: ["a": [variants]]
            )
        }
        let separate = [["i", "a", "i"], ["u", "a", "u"]]
        XCTAssertTrue(try profile(separate).authoringDiagnostics.isEmpty)
        let coapplicable = try profile(separate + [["i", "a", "u"]])
        XCTAssertEqual(coapplicable.authoringDiagnostics, [
            .conflictingOutputs(target: "a", first: .phoneme(fixed), second: .variation(variants))
        ])
    }

    func testMatchingDeclarationsWithIdenticalAlternativesAgreeAndExhaustElsewhere() throws {
        let broad = try AllophonicVariation(conditions: [], outputs: [Phone("a"), Phone("ɑ")])
        let narrower = try AllophonicVariation(conditions: [.atWordEdge(.end)], outputs: broad.outputs)
        let profile = try Phonology(elsewherePhones: ["a": Phone("ə")], phonemes: ["a": PhonemeFixture.vowel(id: "a")],
                                    variationRules: ["a": [broad, narrower]])
        XCTAssertEqual(profile.authoringDiagnostics, [.unreachableElsewhere(target: "a")])
    }

    func testContradictoryVariationReportsItsOwnDeclaration() throws {
        let rule = try AllophonicVariation(conditions: [.stress(.primary), .stress(.unstressed)], outputs: [Phone("a"), Phone("ɑ")])
        let profile = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], variationRules: ["a": [rule]])
        XCTAssertEqual(profile.authoringDiagnostics, [
            .unreachableVariation(target: "a", rule: rule, reason: "no syllable stress satisfies all stress conditions")
        ])
    }
}
