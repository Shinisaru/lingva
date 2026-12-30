import Foundation
import LingvaKit
import XCTest

final class SyllableTests: XCTestCase {
    func testPinAndSpinSharePhonemesWithDifferentOnsets() throws {
        let pin = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["p"], stress: .primary)
        let spin = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["s", "p"], stress: .primary)

        XCTAssertEqual(pin.onset, ["p"])
        XCTAssertEqual(spin.onset, ["s", "p"])
        XCTAssertEqual(pin.nucleus, spin.nucleus)
        XCTAssertEqual(pin.coda, spin.coda)
    }

    func testRejectsEmptyNucleusOnConstructionAndDecoding() {
        XCTAssertThrowsError(try Syllable(nucleus: [], stress: .unstressed)) { error in
            XCTAssertEqual(error as? Syllable.ValidationError, .emptyNucleus)
        }
        let data = Data(#"{"onset":[],"nucleus":[],"coda":[],"stress":"unstressed"}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(Syllable.self, from: data))
    }

    func testRequiresEveryRoleAndStressAndRejectsUnknownFieldsOrStress() throws {
        let fields: [String: Any] = ["onset": [], "nucleus": ["v"], "coda": [], "stress": "primary"]
        var invalidRecords = fields.keys.sorted().map { key in
            fields.filter { $0.key != key }
        }
        var extra = fields
        extra["tone"] = "high"
        invalidRecords.append(extra)
        var badStress = fields
        badStress["stress"] = "strong"
        invalidRecords.append(badStress)
        try invalidRecords.forEach { record in
            let data = try JSONSerialization.data(withJSONObject: record)
            XCTAssertThrowsError(try JSONDecoder().decode(Syllable.self, from: data))
        }
    }

    func testRoundTripPreservesRolesOrderRepetitionsAndStress() throws {
        let syllable = try Syllable(
            coda: ["c1", "c2"], nucleus: ["v", "v"], onset: ["c2", "c1"], stress: .secondary
        )
        let data = try JSONEncoder().encode(syllable)
        let decoded = try JSONDecoder().decode(Syllable.self, from: data)

        XCTAssertEqual(decoded.onset, ["c2", "c1"])
        XCTAssertEqual(decoded.nucleus, ["v", "v"])
        XCTAssertEqual(decoded.coda, ["c1", "c2"])
        XCTAssertEqual(decoded.stress, .secondary)
    }

    func testUnannotatedAndUnstressedAreDistinctOnDisk() throws {
        try [Syllable.Stress.unannotated, .unstressed].forEach { stress in
            let syllable = try Syllable(nucleus: ["v"], stress: stress)
            let encoded = try JSONEncoder().encode(syllable)
            let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
            XCTAssertEqual(fields["stress"] as? String, stress.rawValue)
            XCTAssertEqual(fields["onset"] as? [String], [])
            XCTAssertEqual(fields["coda"] as? [String], [])
            XCTAssertEqual(try JSONDecoder().decode(Syllable.self, from: encoded).stress, stress)
        }
    }

    func testValidationResolvesEveryRoleInTheGivenLanguageAndAllowsAConsonantNucleus() throws {
        let id = "c1"
        let nasal = Phoneme(
            id: id,
            kind: .consonant(Consonant(
                manner: .stop, primaryPlace: .alveolar,
                airstream: .pulmonicEgressive, aspiration: .unaspirated
            )),
            phonation: .modal, nasality: .nasal, quantity: .unmarked
        )
        let language = try Language(id: "one", name: "One", phonology: Phonology(phonemes: [id: nasal]))
        let foreign = try Language(
            id: "two", name: "Two", phonology: Phonology(phonemes: ["c2": PhonemeFixture.consonant(id: "c2")])
        )
        let syllabicConsonant = try Syllable(nucleus: [id], stress: .unannotated)
        try syllabicConsonant.validate(in: language)
        XCTAssertThrowsError(try syllabicConsonant.validate(in: foreign)) { error in
            XCTAssertEqual(error as? Syllable.ValidationError, .unknownPhoneme(id: id, languageID: foreign.id))
        }

        let roles = [
            try Syllable(nucleus: [id], onset: ["c2"], stress: .primary),
            try Syllable(nucleus: [id, "c2"], stress: .primary),
            try Syllable(coda: [id, "c2"], nucleus: [id], stress: .primary)
        ]
        try roles.forEach { syllable in
            XCTAssertThrowsError(try syllable.validate(in: language)) { error in
                XCTAssertEqual(error as? Syllable.ValidationError, .unknownPhoneme(id: "c2", languageID: language.id))
            }
        }
    }
}
