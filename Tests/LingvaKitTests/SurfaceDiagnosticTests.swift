import LingvaKit
import XCTest

final class SurfaceDiagnosticTests: XCTestCase {
    func testDiagnosticsIdentifyContradictionsOnBothRuleKinds() throws {
        let impossible: Set<AllophonicRule.Condition> = [.stress(.primary), .stress(.unstressed)]
        let fixed = AllophonicRule(conditions: impossible, output: Phone("p"))
        let change = AllophonicRule.FeatureChange(conditions: impossible, operation: .set(.quantity(.long)))
        let reachable = AllophonicRule.FeatureChange(conditions: [.stress(.primary)], operation: .set(.quantity(.long)))
        let inventory = ["a": PhonemeFixture.vowel(id: "a"), "p": PhonemeFixture.consonant(id: "p")]
        let phonology = try Phonology(
            phonemeRules: ["p": [fixed]], phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [reachable, change])]
        )

        let reason = "no syllable stress satisfies all stress conditions"
        XCTAssertEqual(phonology.authoringDiagnostics, [
            .unreachableFeatureChange(target: "a", rule: change, reason: reason),
            .unreachableRule(target: "p", rule: fixed, reason: reason)
        ])
    }

    func testSurfaceTargetRequiresAtLeastOneLicensedOccurrence() throws {
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .set(.quantity(.long)))])
        let inventory = ["a": PhonemeFixture.vowel(id: "a"), "p": PhonemeFixture.consonant(id: "p")]
        let phonology = try Phonology(
            phonemes: inventory, syllablePatterns: [.onset: [[]], .nucleus: [[.id("a")]], .coda: [[]]],
            surfaceProfiles: ["a": profile, "p": profile]
        )

        XCTAssertEqual(phonology.authoringDiagnostics, [.unlicensedTarget(target: "p")])
    }
}
