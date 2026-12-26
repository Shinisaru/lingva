@testable import LingvaKit
import XCTest

final class SurfaceDonorTests: XCTestCase {
    func testDonorErrorsAgreeWithEveryLicensedCompletion() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let hasNextVowel = AllophonicRule.Condition.neighbour(next, matches: .feature(.isVowel))
        let x = vowel("x", quantity: .unmarked)
        let y = vowel("y", quantity: .unmarked)
        let nasal = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let target = Phoneme(id: "target", kind: .consonant(nasal), phonation: .modal, nasality: .nasal, quantity: .short)
        let syllable = try Syllable(coda: [target.id], nucleus: [x.id], onset: [x.id], stress: .unstressed)

        func failure(for feature: SurfaceFeature, id: Phoneme.ID) -> SurfaceRealizationError.Reason {
            feature == .primaryPlaces ? .inapplicableFeature(feature: feature, id: id) : .unspecifiedDonor(feature: feature, id: id)
        }
        try [SurfaceFeature.quantity, .primaryPlaces].forEach { feature in
            let profile = try SurfaceProfile(rules: [
                .init(conditions: [.atWordEdge(.end)], operation: .copy(feature, from: previous)),
                .init(conditions: [hasNextVowel], operation: .copy(feature, from: next))
            ])
            try [[x.id], [x.id, y.id]].forEach { licensedDonors in
                let phonology = try Phonology(
                    phonemes: [target.id: target, x.id: x, y.id: y],
                    syllablePatterns: [.onset: Set(licensedDonors.map { [.id($0)] }), .nucleus: [[.id(x.id)]], .coda: [[], [.id(target.id)]]],
                    surfaceProfiles: [target.id: profile]
                )
                // At a word boundary the rule reads the internal x. Otherwise it reads the external donor.
                let following = try licensedDonors.map { try Syllable(nucleus: [x.id], onset: [$0], stress: .unstressed) }
                let completions = [[syllable]] + following.map { [syllable, $0] }
                try zip(completions, [x.id] + licensedDonors).forEach { word, id in
                    XCTAssertThrowsError(try phonology.realize(phonologicalWord: word)) { error in
                        XCTAssertEqual(error as? SurfaceRealizationError, .init(target: target.id, index: 2, reason: failure(for: feature, id: id)))
                    }
                }
                if licensedDonors.count == 1 {
                    XCTAssertThrowsError(try phonology.realize(syllable)) { error in
                        XCTAssertEqual(error as? SurfaceRealizationError, .init(target: target.id, index: 2, reason: failure(for: feature, id: x.id)))
                    }
                } else {
                    XCTAssertEqual(try phonology.realize(syllable).coda, [.undetermined])
                }
            }
        }
    }

    func testEquivalentDonorsContributeOneRepresentativePerSide() {
        let tests: Set<Phoneme.Match> = [.feature(.isVowel)]
        let nasalRead = ExternalDonorRead(feature: .nasality, requiredMatches: tests)
        let quantityRead = ExternalDonorRead(feature: .quantity, requiredMatches: tests)
        let placeRead = ExternalDonorRead(feature: .primaryPlaces, requiredMatches: [.feature(.isConsonant)])
        [64, 128, 256, 512].forEach { size in
            let members = (0..<size).map { vowel(String($0)) }
            // Each side admits a single donor class plus the word boundary.
            XCTAssertEqual(members.representatives(for: tests, copying: [nasalRead], classes: [:]).count, 1)
            XCTAssertEqual(members.representatives(for: tests, copying: [quantityRead], classes: [:]).count, 1)
            // Every vowel fails the consonant guard; its unavailable place and donor ID cannot affect this rule.
            XCTAssertEqual(members.representatives(for: placeRead.requiredMatches, copying: [placeRead], classes: [:]).count, 1)
        }
    }

    func testGroupingAccountsForPredicatesCopiedValuesAndDonorErrors() {
        let members = [
            vowel("first"), vowel("second"), vowel("long", quantity: .long), vowel("nasal", nasality: .nasal),
            vowel("unknown1", nasality: .unspecified), vowel("unknown2", nasality: .unspecified)
        ]
        let nasalRead = ExternalDonorRead(feature: .nasality, requiredMatches: [])
        let quantityRead = ExternalDonorRead(feature: .quantity, requiredMatches: [])
        let placeRead = ExternalDonorRead(feature: .primaryPlaces, requiredMatches: [])
        let byNasality = members.representatives(for: [.id("first")], copying: [nasalRead], classes: [:])
        XCTAssertEqual(byNasality.map(\.id), ["first", "second", "nasal", "unknown1", "unknown2"])
        let byQuantity = members.representatives(for: [], copying: [quantityRead], classes: [:])
        XCTAssertEqual(byQuantity.map(\.id), ["first", "long"])
        let byBoth = members.representatives(for: [], copying: [nasalRead, quantityRead], classes: [:])
        XCTAssertEqual(byBoth.map(\.id), ["first", "long", "nasal", "unknown1", "unknown2"])
        // A primary-place read on a vowel reports the particular vowel's ID.
        XCTAssertEqual(members.representatives(for: [], copying: [placeRead], classes: [:]).map(\.id), members.map(\.id))
    }

    private func vowel(_ id: String, nasality: Phoneme.Nasality = .oral, quantity: Phoneme.SegmentalQuantity = .short) -> Phoneme {
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(Vowel(initialQuality: quality)), phonation: .modal, nasality: nasality, quantity: quantity)
    }
}
