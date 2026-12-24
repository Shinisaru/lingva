import Foundation
import LingvaKit
import XCTest

final class PhonologyAuthoringTests: XCTestCase {
    func testAggregateEqualityIncludesEveryInventoryFeature() throws {
        let original = PhonemeFixture.consonant(id: "stop")
        let reference = try Phonology(phonemes: [original.id: original])
        let descriptions: [Phoneme] = [
            .init(id: original.id, kind: PhonemeFixture.vowel(id: "v").kind, phonation: original.phonation,
                  nasality: original.nasality, quantity: original.quantity),
            .init(id: original.id, kind: original.kind, phonation: .modal, nasality: original.nasality, quantity: original.quantity),
            .init(id: original.id, kind: original.kind, phonation: original.phonation, nasality: .nasal, quantity: original.quantity),
            .init(id: original.id, kind: original.kind, phonation: original.phonation, nasality: original.nasality, quantity: .long)
        ]

        XCTAssertEqual(Set([original] + descriptions).count, 1)
        try descriptions.forEach { edited in
            XCTAssertEqual(original, edited)
            XCTAssertNotEqual(reference, try Phonology(phonemes: [edited.id: edited]))
        }
    }

    func testCompleteWordsSurviveConfigurationRoundTripAndRespondToFeatureEdit() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lingva-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        try configuration(stopPlace: .velar).write(to: url)
        let original = try Language.load(from: url)
        try assertWords(in: original, nasalBeforeStop: "ŋ")

        try original.save(to: url)
        let reloaded = try Language.load(from: url)
        XCTAssertEqual(original, reloaded)
        try assertWords(in: reloaded, nasalBeforeStop: "ŋ")

        // Mutate only the conditioning feature. The authored phone outputs and inventory IDs stay fixed.
        try configuration(stopPlace: .alveolar).write(to: url)
        let edited = try Language.load(from: url)
        XCTAssertEqual(original.phonology.phonemes["stop"], edited.phonology.phonemes["stop"])
        XCTAssertNotEqual(original.phonology, edited.phonology)
        XCTAssertNotEqual(original, edited)
        try assertWords(in: edited, nasalBeforeStop: "n")

        try edited.save(to: url)
        let reloadedEdit = try Language.load(from: url)
        XCTAssertEqual(edited, reloadedEdit)
        try assertWords(in: reloadedEdit, nasalBeforeStop: "n")
    }

    private func assertWords(in language: Language, nasalBeforeStop: String) throws {
        let an = try Syllable(coda: ["nasal"], nucleus: ["vowel"], stress: .primary)
        let ka = try Syllable(nucleus: ["vowel"], onset: ["stop"], stress: .unstressed)
        let na = try Syllable(nucleus: ["vowel"], onset: ["nasal"], stress: .unstressed)
        let words: [(PhonologicalWord, [[String]])] = [
            ([an], [["a", "n"]]),
            ([an, ka], [["a", nasalBeforeStop], ["k", "a"]]),
            ([an, na], [["a", "n"], ["n", "a"]])
        ]
        try words.forEach { word, expected in
            let syllables = try language.phonology.realize(phonologicalWord: word)
            let phones = syllables.map { $0.onset + $0.nucleus + $0.coda }
            let expectedPhones = expected.map { symbols in
                symbols.map { PhoneRealization.realized(Phone($0)) }
            }
            XCTAssertEqual(phones, expectedPhones)
        }
    }

    private func configuration(stopPlace: Consonant.PlaceOfArticulation) -> Data {
        Data("""
        {
          "schemaVersion": 3, "kind": "language",
          "data": {
            "id": "nasal-place-fixture", "name": "Nasal place fixture",
            "phonology": {
              "phonemes": {
                "nasal": {
                  "id": "nasal", "phonation": "modal", "nasality": "nasal", "quantity": "unmarked",
                  "kind": {"consonant": {"manner": "stop", "primaryPlaces": ["alveolar"],
                    "secondaryArticulations": [], "airstream": "pulmonicEgressive", "aspiration": "unaspirated"}}
                },
                "stop": {
                  "id": "stop", "phonation": "voiceless", "nasality": "oral", "quantity": "unmarked",
                  "kind": {"consonant": {"manner": "stop", "primaryPlaces": ["\(stopPlace.rawValue)"],
                    "secondaryArticulations": [], "airstream": "pulmonicEgressive", "aspiration": "unaspirated"}}
                },
                "vowel": {
                  "id": "vowel", "phonation": "modal", "nasality": "oral", "quantity": "unmarked",
                  "kind": {"vowel": {"initialQuality": {"height": "open", "backness": "central",
                    "rounding": "unrounded", "tongueRoot": "unmarked"}, "subsequentQualities": []}}
                }
              },
              "allophonicRules": {
                "nasal": {"elsewhere": {"id": "n"}, "rules": [{
                  "conditions": [{"kind": "inConstituent", "constituent": "coda"},
                    {"kind": "neighbour", "neighbour": {"direction": "next", "domain": "samePhonologicalWord"},
                      "matches": {"kind": "consonantPrimaryPlace", "value": "velar"}}],
                  "output": {"id": "ŋ"}
                }]},
                "stop": {"rules": [{"conditions": [], "output": {"id": "k"}}]},
                "vowel": {"rules": [{"conditions": [], "output": {"id": "a"}}]}
              }
            }
          }
        }
        """.utf8)
    }
}
