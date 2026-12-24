import Foundation
import LingvaKit
import XCTest

final class PhonemeClassTests: XCTestCase {
    func testClassesUseEveryPredicateAndPreserveAuthoredConsonantFeatures() {
        let stop = Consonant(
            manner: .stop, primaryPlace: .bilabial, additionalPrimaryPlaces: [.velar],
            secondaryArticulations: [.palatalization], airstream: .pulmonicEgressive, aspiration: .unspecified
        )
        let consonant = Phoneme(id: "stop", kind: .consonant(stop), phonation: .voiceless, nasality: .oral, quantity: .unmarked)
        let all: Set<Phoneme.Test> = [
            .isConsonant, .consonantAirstream(.pulmonicEgressive), .consonantAspiration(.unspecified), .consonantManner(.stop),
            .consonantPrimaryPlace(.bilabial), .consonantPrimaryPlace(.velar), .consonantSecondaryArticulation(.palatalization),
            .nasality(.oral), .phonation(.voiceless), .quantity(.unmarked)
        ]
        XCTAssertTrue(PhonemeClass(id: "stops", predicates: all).contains(consonant))
        let incompatible: [Phoneme.Test] = [
            .isVowel, .consonantAspiration(.unaspirated), .consonantPrimaryPlace(.palatal),
            .consonantSecondaryArticulation(.velarization), .vowelHeight(.close, at: .initial)
        ]
        incompatible.forEach { test in
            XCTAssertFalse(PhonemeClass(id: "stops", predicates: all.union([test])).contains(consonant))
        }
        XCTAssertTrue(PhonemeClass(id: "all", predicates: []).contains(consonant))
    }

    func testPredicatesRoundTripInCanonicalOrder() throws {
        let predicates: [Phoneme.Test] = [
            .vowelHeight(.close, at: .initial), .vowelHeight(.close, at: .final), .vowelBackness(.front, at: .initial),
            .vowelRounding(.unrounded, at: .initial), .vowelTongueRoot(.advanced, at: .final), .quantity(.short),
            .phonation(.breathy), .nasality(.nasal), .consonantAspiration(.unspecified), .consonantManner(.stop),
            .consonantPrimaryPlace(.velar), .consonantSecondaryArticulation(.velarization), .consonantAirstream(.lingualIngressive),
            .isConsonant, .isVowel
        ]
        let definition = PhonemeClass(id: "canonical", predicates: Set(predicates))
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let bytes = try encoder.encode(definition)
        let reversed = PhonemeClass(id: definition.id, predicates: Set(predicates.reversed()))
        XCTAssertEqual(bytes, try encoder.encode(reversed))
        XCTAssertEqual(try JSONDecoder().decode(PhonemeClass.self, from: bytes), definition)
        let initialHeight = try encoder.encode(Phoneme.Test.vowelHeight(.close, at: .initial))
        XCTAssertEqual(String(decoding: initialHeight, as: UTF8.self), #"{"at":"initial","kind":"vowelHeight","value":"close"}"#)
    }

    func testStrictClassAndPredicatePayloads() throws {
        let decoder = JSONDecoder()
        let invalid = [
            #"{"kind":"isVowel","value":null}"#, #"{"kind":"isConsonant","at":"initial"}"#,
            #"{"kind":"phonation","value":"modal","at":"final"}"#, #"{"kind":"consonantManner"}"#,
            #"{"kind":"vowelHeight","value":"close"}"#, #"{"kind":"vowelBackness","value":"front","at":"unknown"}"#,
            #"{"kind":"vowelRounding","value":"front","at":"initial"}"#, #"{"kind":"quantity","value":"long","extra":0}"#,
            #"{"kind":"id","value":"p"}"#, #"{"kind":"memberOf","value":"class"}"#
        ]
        try invalid.forEach { json in
            XCTAssertThrowsError(try decoder.decode(Phoneme.Test.self, from: Data(json.utf8)), json)
        }
        let repeated = #"{"id":"v","predicates":[{"kind":"isVowel"},{"kind":"isVowel"}]}"#
        XCTAssertThrowsError(try decoder.decode(PhonemeClass.self, from: Data(repeated.utf8))) { error in
            switch error {
            case let DecodingError.dataCorrupted(context):
                XCTAssertEqual(context.codingPath.last?.intValue, 1)
            default: XCTFail("Expected a duplicate predicate error, got \(error)")
            }
        }
        try [#"{"id":"v"}"#, #"{"predicates":[]}"#, #"{"id":"v","predicates":[],"members":[]}"#].forEach { json in
            XCTAssertThrowsError(try decoder.decode(PhonemeClass.self, from: Data(json.utf8)), json)
        }
    }

    func testVowelTestsSelectASingleQualityAtEachPosition() {
        let i = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .advanced)
        let u = Vowel.Quality(height: .close, backness: .back, rounding: .rounded, tongueRoot: .unmarked)
        let epsilon = Vowel.Quality(height: .openMid, backness: .front, rounding: .unrounded, tongueRoot: .retracted)
        func vowel(_ initial: Vowel.Quality, followedBy rest: [Vowel.Quality] = []) -> Phoneme {
            Phoneme(id: "v", kind: .vowel(Vowel(initialQuality: initial, subsequentQualities: rest)),
                    phonation: .modal, nasality: .nasal, quantity: .short)
        }
        let closeFront = PhonemeClass(id: "initiallyCloseFront", predicates: [
            .isVowel, .vowelHeight(.close, at: .initial), .vowelBackness(.front, at: .initial)
        ])
        let trajectory = vowel(u, followedBy: [i, epsilon])
        XCTAssertTrue(closeFront.contains(vowel(i)))
        XCTAssertFalse(closeFront.contains(trajectory))
        XCTAssertFalse(closeFront.contains(PhonemeFixture.consonant(id: "c")))
        XCTAssertTrue(Phoneme.Test.vowelTongueRoot(.advanced, at: .final).matches(vowel(i)))
        XCTAssertTrue(Phoneme.Test.vowelTongueRoot(.retracted, at: .final).matches(trajectory))
        XCTAssertTrue(Phoneme.Test.vowelRounding(.rounded, at: .initial).matches(trajectory))
        XCTAssertFalse(Phoneme.Test.consonantManner(.approximant).matches(trajectory))
    }
}
