import Foundation
import LingvaKit
import XCTest

enum PhonemeFixture {
    static func consonant(id: String) -> Phoneme {
        let stop = Consonant(
            manner: .stop,
            primaryPlace: .bilabial,
            additionalPrimaryPlaces: [.velar],
            secondaryArticulations: [],
            airstream: .pulmonicEgressive,
            aspiration: .unaspirated
        )
        return Phoneme(id: id, kind: .consonant(stop), phonation: .voiceless, nasality: .oral, quantity: .unmarked)
    }

    static func vowel(id: String) -> Phoneme {
        let start = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let end = Vowel.Quality(height: .close, backness: .back, rounding: .rounded, tongueRoot: .unmarked)
        let vowel = Vowel(initialQuality: start, subsequentQualities: [end])
        return Phoneme(id: id, kind: .vowel(vowel), phonation: .creaky, nasality: .nasal, quantity: .long)
    }
}

final class PhonemeTests: XCTestCase {
    func testVowelRoundTripPreservesAllTargetsInOrder() throws {
        let start = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let middle = Vowel.Quality(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .retracted)
        let end = Vowel.Quality(height: .closeMid, backness: .back, rounding: .rounded, tongueRoot: .advanced)
        let vowel = Vowel(initialQuality: start, subsequentQualities: [middle, end])

        let data = try JSONEncoder().encode(vowel)
        let decoded = try JSONDecoder().decode(Vowel.self, from: data)
        XCTAssertEqual(decoded.initialQuality, start)
        XCTAssertEqual(decoded.subsequentQualities, [middle, end])
    }

    func testVowelQualityRequiresEveryField() throws {
        let fields = ["height": "close", "backness": "front", "rounding": "unrounded", "tongueRoot": "unmarked"]
        try fields.keys.sorted().forEach { missing in
            var incomplete = fields
            incomplete.removeValue(forKey: missing)
            let data = try JSONSerialization.data(withJSONObject: incomplete)

            XCTAssertThrowsError(try JSONDecoder().decode(Vowel.Quality.self, from: data)) { error in
                guard case DecodingError.keyNotFound(let key, _) = error else {
                    return XCTFail("Expected a missing-key error for \(missing), got \(error)")
                }
                XCTAssertEqual(key.stringValue, missing)
            }
        }
    }

    func testStrictVowelRecord() throws {
        let quality = #"{"height":"close","backness":"front","rounding":"unrounded","tongueRoot":"unmarked"}"#
        let vowel = #"{"initialQuality":\#(quality),"subsequentQualities":[]}"#
        let valid = #"""
            {"id":"a","kind":{"vowel":\#(vowel)},"phonation":"modal","nasality":"oral","quantity":"unmarked"}
            """#
        let decoder = JSONDecoder()
        _ = try decoder.decode(Phoneme.self, from: Data(valid.utf8))

        let malformed = [
            #"{"id":"a"}"#,
            valid.replacingOccurrences(of: #""id":"a""#, with: #""id":"a","stress":"high""#),
            valid.replacingOccurrences(of: #""vowel":"#, with: #""typo":{},"vowel":"#),
            valid.replacingOccurrences(of: #""initialQuality":"#, with: #""manner":"stop","initialQuality":"#),
            valid.replacingOccurrences(of: #""tongueRoot":"#, with: #""place":"velar","tongueRoot":"#),
            valid.replacingOccurrences(of: #","phonation":"modal""#, with: ""),
            valid.replacingOccurrences(of: #""unrounded""#, with: #""typo""#)
        ]
        try malformed.forEach { record in
            XCTAssertThrowsError(try decoder.decode(Phoneme.self, from: Data(record.utf8)), record)
        }
    }

    func testKindRequiresExactlyOneCase() throws {
        let decoder = JSONDecoder()
        let encoder = JSONEncoder()
        let consonant = try encoder.encode(PhonemeFixture.consonant(id: "c").kind)
        let vowel = try encoder.encode(PhonemeFixture.vowel(id: "v").kind)
        let consonantTag = try XCTUnwrap(JSONSerialization.jsonObject(with: consonant) as? [String: Any])
        let vowelTag = try XCTUnwrap(JSONSerialization.jsonObject(with: vowel) as? [String: Any])
        let bothTags = consonantTag.merging(vowelTag) { first, _ in first }
        let record = try JSONSerialization.data(withJSONObject: bothTags)

        XCTAssertThrowsError(try decoder.decode(Phoneme.Kind.self, from: record))
        XCTAssertThrowsError(try decoder.decode(Phoneme.Kind.self, from: Data("{}".utf8)))
    }

    func testConsonantRequiresDistinctPlacesAndAllowsOnlyConsonantFields() throws {
        let valid = #"""
            {"manner":"stop","primaryPlaces":["bilabial","velar"],"secondaryArticulations":[],
             "airstream":"pulmonicEgressive","aspiration":"unaspirated"}
            """#
        let decoder = JSONDecoder()
        let stop = try decoder.decode(Consonant.self, from: Data(valid.utf8))
        XCTAssertEqual(stop.primaryPlaces, [.bilabial, .velar])

        try ["[]", #"["velar","velar"]"#].forEach { places in
            let record = valid.replacingOccurrences(of: #"["bilabial","velar"]"#, with: places)
            XCTAssertThrowsError(try decoder.decode(Consonant.self, from: Data(record.utf8)), record)
        }
        let mixed = valid.replacingOccurrences(of: #""manner":"#, with: #""height":"close","manner":"#)
        XCTAssertThrowsError(try decoder.decode(Consonant.self, from: Data(mixed.utf8)))
    }
}
