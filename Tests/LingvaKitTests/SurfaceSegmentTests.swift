@testable import LingvaKit
import XCTest

final class SurfaceSegmentTests: XCTestCase {
    func testCopyPreservesAllTargetFeaturesAndBothPrimaryPlacesInUnrenderableResult() throws {
        let bothPlaces: Set<Consonant.PlaceOfArticulation> = [.bilabial, .velar]
        let source = Consonant(manner: .stop, primaryPlace: .bilabial, additionalPrimaryPlaces: [.velar],
                               airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let donor = Phoneme(id: "source", kind: .consonant(source), phonation: .voiceless, nasality: .oral, quantity: .short)
        func targetDescription(_ primary: Consonant.PlaceOfArticulation, additional: Set<Consonant.PlaceOfArticulation> = []) -> Consonant {
            Consonant(manner: .lateralApproximant, primaryPlace: primary, additionalPrimaryPlaces: additional,
                      secondaryArticulations: [.palatalization], airstream: .pulmonicEgressive, aspiration: .unaspirated,
                      gestureTiming: [.glottalConstriction: .initial])
        }
        let target = Phoneme(id: "target", kind: .consonant(targetDescription(.alveolar)), phonation: .creaky, nasality: .nasal, quantity: .long)
        let selector = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let copy = AllophonicRule.FeatureChange.Operation.copy(.primaryPlaces, from: selector)
        let rule = AllophonicRule.FeatureChange(conditions: [], operation: copy)
        let profile = try SurfaceProfile(rules: [rule])
        XCTAssertThrowsError(try SurfaceSegment.realize(target: target, index: 4, operations: [copy], profile: profile, donor: { _ in donor })) {
            XCTAssertEqual($0 as? SurfaceRealizationError, .init(target: "target", index: 4, reason: .transcriptionUnavailable(
                kind: .consonant(targetDescription(.velar, additional: bothPlaces)), nasality: .nasal,
                phonation: .creaky, quantity: .long, issue: .unsupportedDescription
            )))
        }
        let exception = SurfaceProfile.Transcription(values: [.primaryPlaces(bothPlaces)], phone: Phone("lʲ"))
        let withOverride = try SurfaceProfile(rules: [rule], overrides: [exception])
        XCTAssertEqual(try SurfaceSegment.realize(target: target, index: 4, operations: [copy], profile: withOverride, donor: { _ in donor }), exception.phone)
    }

    func testRendererDistinguishesUnspecifiedFeaturesFromKnownUnsupportedShapes() throws {
        let lengthen = AllophonicRule.FeatureChange(conditions: [.inStressedSyllable], operation: .set(.quantity(.long)))
        let profile = try SurfaceProfile(rules: [lengthen])
        let a = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let i = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let simple = Vowel(initialQuality: a)
        let tests: [(Vowel, Phoneme.Nasality, Phoneme.Phonation, Phoneme.SegmentalQuantity, SurfaceRealizationError.TranscriptionIssue)] = [
            (simple, .oral, .modal, .unmarked, .unmarkedQuantity),
            (simple, .unspecified, .modal, .short, .unspecifiedNasality),
            (simple, .oral, .unspecified, .short, .unspecifiedPhonation),
            (simple, .oral, .modal, .overlong, .unsupportedDescription),
            (Vowel(initialQuality: a, subsequentQualities: [i]), .oral, .modal, .short, .unsupportedDescription)
        ]
        try tests.forEach { vowel, nasality, phonation, quantity, issue in
            let target = Phoneme(id: "a", kind: .vowel(vowel), phonation: phonation, nasality: nasality, quantity: quantity)
            XCTAssertThrowsError(try SurfaceSegment.realize(target: target, index: 0, operations: [], profile: profile, donor: { _ in nil })) {
                XCTAssertEqual($0 as? SurfaceRealizationError, .init(target: target.id, index: 0, reason: .transcriptionUnavailable(
                    kind: target.kind, nasality: nasality, phonation: phonation, quantity: quantity, issue: issue
                )))
            }
        }
        let nasal = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unspecified)
        let target = Phoneme(id: "m", kind: .consonant(nasal), phonation: .modal, nasality: .nasal, quantity: .short)
        XCTAssertThrowsError(try SurfaceSegment.realize(target: target, index: 2, operations: [], profile: profile, donor: { _ in nil })) {
            XCTAssertEqual($0 as? SurfaceRealizationError, .init(target: "m", index: 2, reason: .transcriptionUnavailable(
                kind: target.kind, nasality: .nasal, phonation: .modal, quantity: .short, issue: .unspecifiedAspiration
            )))
        }
    }

    func testThreeSupportedVowelBasesReceiveTwoIndependentModifications() throws {
        let nasalize = AllophonicRule.FeatureChange.Operation.set(.nasality(.nasal))
        let lengthen = AllophonicRule.FeatureChange.Operation.set(.quantity(.long))
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: nasalize), .init(conditions: [], operation: lengthen)])
        let bases: [(Vowel.Height, Vowel.Backness, Vowel.LipRounding, [String])] = [
            (.open, .front, .unrounded, ["a", "ã", "aː", "ãː"]),
            (.close, .front, .unrounded, ["i", "ĩ", "iː", "ĩː"]),
            (.close, .back, .rounded, ["u", "ũ", "uː", "ũː"])
        ]
        try bases.forEach { height, backness, rounding, phones in
            let vowel = Vowel(initialQuality: .init(height: height, backness: backness, rounding: rounding, tongueRoot: .unmarked))
            let target = Phoneme(id: "opaque", kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .short)
            try zip([[], [nasalize], [lengthen], [lengthen, nasalize, lengthen]], phones).forEach { operations, expected in
                let phone = try SurfaceSegment.realize(target: target, index: 0, operations: operations, profile: profile, donor: { _ in nil })
                XCTAssertEqual(Array(phone.id.utf8), Array(expected.utf8))
            }
        }
    }
}
