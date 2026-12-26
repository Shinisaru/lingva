import Foundation
import LingvaKit
import XCTest

final class SurfaceProfileCodingRegressionTests: XCTestCase {
    func testInvalidSurfaceReferencesHaveCanonicalInMemoryAndAuthoredFileLocations() throws {
        let segments = inventory
        let valid = AllophonicRule.FeatureChange(conditions: [], operation: .set(.nasality(.oral)))
        let otherProfile = try SurfaceProfile(rules: [valid])
        let target = "v_a"
        let selector = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let changes: [(Phoneme.Match, String)] = [
            (.id("absent"), "unknown neighbour phoneme with id `absent`"),
            (.memberOf("absent"), "unknown neighbour phoneme class with id `absent`")
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        let base = try Phonology(phonemes: segments, surfaceProfiles: ["vA": otherProfile, target: otherProfile])
        try Language(id: "test", name: "Test", phonology: base).save(to: url)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let language = try XCTUnwrap(document["data"] as? [String: Any])
        let phonology = try XCTUnwrap(language["phonology"] as? [String: Any])
        let profiles = try XCTUnwrap(phonology["surfaceProfiles"] as? [String: Any])
        let validObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(valid))
        try changes.forEach { match, reason in
            let reference = AllophonicRule.Condition.neighbour(selector, matches: match)
            let edge = AllophonicRule.Condition.atWordEdge(.start)
            let rule = AllophonicRule.FeatureChange(conditions: [edge, reference], operation: .set(.quantity(.long)))
            let invalid = try SurfaceProfile(rules: [valid, rule])
            let prefix = ["surfaceProfiles", target, "rules"]
            XCTAssertThrowsError(try Phonology(phonemes: segments, surfaceProfiles: ["vA": otherProfile, target: invalid])) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                    languageID: nil, path: prefix + ["1", "conditions", "1", "matches", "value"], reason: reason
                ))
            }

            // Reverse both array orders relative to the encoder's canonical order.
            var ruleObject = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(rule)) as? [String: Any])
            ruleObject["conditions"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode([reference, edge]))
            var newProfiles = profiles
            newProfiles[target] = ["rules": [ruleObject, validObject], "overrides": []] as [String: Any]
            let newPhonology = phonology.merging(["surfaceProfiles": newProfiles]) { _, new in new }
            let newLanguage = language.merging(["phonology": newPhonology]) { _, new in new }
            let newDocument = document.merging(["data": newLanguage]) { _, new in new }
            try JSONSerialization.data(withJSONObject: newDocument).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                    languageID: "test", path: ["data", "phonology"] + prefix + ["0", "conditions", "0", "matches", "value"], reason: reason
                ))
            }
        }
    }

    func testSnakeCaseRoundTripKeepsTheLengtheningRuleOnItsLiteralTarget() throws {
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .set(.quantity(.long)))])
        let original = try Phonology(phonemes: inventory, surfaceProfiles: ["v_a": profile])
        let word = try [Syllable(nucleus: ["v_a", "vA"], stress: .unstressed)]
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let restored = try decoder.decode(Phonology.self, from: encoder.encode(original))
        XCTAssertEqual(Set(restored.phonemes.keys), ["v_a", "vA"])
        XCTAssertEqual(restored.surfaceProfiles, ["v_a": profile])
        XCTAssertEqual(try restored.realize(phonologicalWord: word)[0].nucleus, [.realized(Phone("aː")), .unmapped])
    }
}

private extension SurfaceProfileCodingRegressionTests {
    var inventory: [Phoneme.ID: Phoneme] {
        let vowel = Vowel(initialQuality: .init(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        return ["v_a", "vA"].reduce(into: [:]) { inventory, id in
            inventory[id] = Phoneme(id: id, kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .short)
        }
    }
}
