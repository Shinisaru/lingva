import Foundation
import LingvaKit
import XCTest

final class SyllablePatternTests: XCTestCase {
    func testCompletePatternsRequireAllSlotsAndAllowOverlappingPrefixes() throws {
        let phonology = try profile([
            .onset: [[.id("b"), .id("p")], [.memberOf("C"), .id("w"), .id("k")]],
            .nucleus: [[.feature(.isVowel)], [.id("n")]],
            .coda: [[]]
        ])
        let first = try syllable(onset: ["b", "p"])
        let second = try syllable(onset: ["b", "w", "k"], nucleus: ["n"])
        try phonology.validate(phonologicalWord: [first, second])
        let cases: [(Syllable, Syllable.Constituent, Int, PhonotacticError.Reason)] = try [
            (syllable(onset: []), .onset, 0, .missingPhoneme),
            (syllable(onset: ["b"]), .onset, 1, .missingPhoneme),
            (syllable(onset: ["b", "w", "p"]), .onset, 2, .unexpectedPhoneme("p")),
            (syllable(onset: ["b", "p", "w"]), .onset, 2, .unexpectedPhoneme("w")),
            (syllable(onset: ["b", "p"], nucleus: ["k"]), .nucleus, 0, .unexpectedPhoneme("k")),
            (syllable(onset: ["b", "p"], coda: ["k"]), .coda, 0, .unexpectedPhoneme("k"))
        ]
        try cases.forEach { invalid, part, index, reason in
            XCTAssertThrowsError(try phonology.validate(phonologicalWord: [first, invalid])) {
                XCTAssertEqual($0 as? PhonotacticError, .init(syllableIndex: 1, constituent: part, position: index, reason: reason))
            }
        }
        XCTAssertThrowsError(try phonology.validate(phonologicalWord: [])) {
            XCTAssertTrue($0 is EmptyPhonologicalWordError)
        }
    }

    func testDaraiBwakAndKnownStopInSecondOnsetPosition() throws {
        // Maddieson, WALS chapter 12 §2: /bwak/ has /w/ in the second onset slot.
        // The small profile uses the WALS account; /bpak/ is a synthetic mutation.
        let darai = try profile(daraiPatterns)
        let language = Language(id: "darai", name: "Darai fixture", phonology: darai)
        let bwak = try syllable(onset: ["b", "w"], coda: ["k"])
        let bpak = try syllable(onset: ["b", "p"], coda: ["k"])
        let expected = PhonotacticError(syllableIndex: 0, constituent: .onset, position: 1, reason: .unexpectedPhoneme("p"))

        try bwak.validate(in: language)
        try darai.validate(phonologicalWord: [bwak])
        XCTAssertThrowsError(try darai.validate(phonologicalWord: [bpak])) { XCTAssertEqual($0 as? PhonotacticError, expected) }
        XCTAssertThrowsError(try bpak.validate(in: language)) { XCTAssertEqual($0 as? PhonotacticError, expected) }
        let form = try PhonologicalForm(id: "example", syllables: [bpak])
        let validForm = try PhonologicalForm(id: "bwak", syllables: [bwak])
        XCTAssertThrowsError(try Language(
            id: "darai", name: "Darai fixture", phonologicalForms: [validForm.id: validForm, form.id: form], phonology: darai
        )) {
            XCTAssertEqual($0 as? LanguageConfigurationError, .invalidFormPlacement(formID: form.id, violation: expected))
        }

        let alternate = try profile([.onset: [[.memberOf("C"), .id("p")]]])
        try alternate.validate(phonologicalWord: [bpak])
        // An omitted nucleus or coda imposes no placement restriction; onsets here explicitly allow zero slots.
        let unrestrictedNucleus = try syllable(onset: [], nucleus: ["n"], coda: ["b", "w"])
        try darai.validate(phonologicalWord: [unrestrictedNucleus])
    }

    func testInvalidInventoryReferenceTakesPrecedenceOverPlacementAcrossTheWord() throws {
        let phonology = try profile(daraiPatterns)
        let illegal = try syllable(onset: ["b", "p"])
        let unknown = try syllable(onset: ["b", "missing"])
        XCTAssertThrowsError(try phonology.validate(phonologicalWord: [illegal, unknown])) {
            XCTAssertEqual($0 as? PhonotacticError,
                           .init(syllableIndex: 1, constituent: .onset, position: 1, reason: .unknownPhoneme("missing")))
        }
    }

    func testInvalidPatternDeclarationsFailAtTheirSourceFields() throws {
        let id = #"{"kind":"id","value":"b"}"#
        let base = ["data", "phonology", "syllablePatterns"]
        let mutations: [(String, [String])] = [
            (#"{"unknown":[[]]}"#, ["unknown"]),
            (#"{"onset":[]}"#, ["onset"]),
            (#"{"nucleus":[[]]}"#, ["nucleus", "0"]),
            (#"{"onset":[[\#(id)],[\#(id)]]}"#, ["onset", "1"]),
            (#"{"onset":[[{"kind":"id","value":"missing"}]]}"#, ["onset", "0", "0", "value"]),
            (#"{"onset":[[{"kind":"memberOf","value":"missing"}]]}"#, ["onset", "0", "0", "value"]),
            (#"{"onset":[[{"kind":"id","value":"b","unknown":0}]]}"#, ["onset", "0", "0", "unknown"]),
            (#"{"onset":[[]],"onset":[[]]}"#, ["onset"])
        ]
        try withURL { url in
            try mutations.forEach { patterns, suffix in
                try writeConfiguration(patterns: patterns, to: url)
                assertInvalid(at: url, path: base + suffix)
            }
            try writeConfiguration(patterns: nil, to: url)
            assertInvalid(at: url, path: base)
            try writeConfiguration(patterns: "{}", version: 6, to: url)
            assertInvalid(at: url, path: base)
        }
        let invalid: [[Syllable.Constituent: Set<[Phoneme.Match]>]] = [
            [.onset: []], [.nucleus: [[]]], [.coda: [[.id("missing")]]], [.onset: [[.memberOf("missing")]]]
        ]
        try invalid.forEach { patterns in
            XCTAssertThrowsError(try profile(patterns))
        }
    }

    func testInvalidSuppliedFormPlacementLocatesAnExistingOrMissingSlot() throws {
        let id = #"{"kind":"id","value":"w"}"#
        let patterns = #"{"onset":[[{"kind":"memberOf","value":"C"},\#(id)]]}"#
        let good = try syllable(onset: ["b", "w"])
        let cases: [(Syllable, [String])] = try [
            (syllable(onset: ["b", "p"]), ["onset", "1"]),
            (syllable(onset: ["b"]), ["onset"]),
            (syllable(onset: ["b", "missing"]), ["onset", "1"])
        ]
        try withURL { url in
            try cases.forEach { syllable, suffix in
                let form = try PhonologicalForm(id: "example", syllables: [good, syllable])
                try writeConfiguration(patterns: patterns, form: form, to: url)
                assertInvalid(at: url, path: ["data", "phonologicalForms", "example", "syllables", "1"] + suffix)
            }
        }
    }

    func testVersionSevenSavesPatternsDeterministicallyInSingleAndMixedConfigurations() throws {
        let darai = try profile(daraiPatterns)
        let bwak = try PhonologicalForm(id: "bwak", syllables: [syllable(onset: ["b", "w"], coda: ["k"])])
        let withForm = try Language(id: "darai", name: "Darai fixture", phonologicalForms: [bwak.id: bwak], phonology: darai)
        let onlyPatterns = Language(id: "patterns", name: "Patterns only", phonology: darai)
        let previous = try Language(id: "previous", name: "No patterns", phonology: Phonology(phonemes: inventory, toneIDs: ["M"]))
        let direct = try JSONEncoder().encode(withForm)
        XCTAssertEqual(try JSONDecoder().decode(Language.self, from: direct), withForm)
        try withURL { url in
            try previous.save(to: url)
            XCTAssertEqual(try readJSON(at: url)["schemaVersion"] as? Int, 6)
            XCTAssertTrue(try Language.load(from: url).phonology.syllablePatterns.isEmpty)
            try onlyPatterns.save(to: url)
            XCTAssertEqual(try readJSON(at: url)["schemaVersion"] as? Int, 7)
            let languages = [previous, withForm]
            try LanguageConfiguration(languages: languages).save(to: url)
            let bytes = try Data(contentsOf: url)
            let file = try readJSON(at: url)
            XCTAssertEqual(file["schemaVersion"] as? Int, 7)
            let entries = try XCTUnwrap(file["data"] as? [[String: Any]])
            let plain = try XCTUnwrap(entries.first?["phonology"] as? [String: Any])
            XCTAssertEqual((plain["syllablePatterns"] as? [String: Any])?.count, 0)
            let loaded = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(loaded.languages, languages)
            let variety = try XCTUnwrap(loaded.languages.last)
            XCTAssertEqual(variety.phonology.syllablePatterns, daraiPatterns)
            XCTAssertEqual(variety.phonologicalForms[bwak.id], bwak)
            try loaded.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}

private extension SyllablePatternTests {
    func assertInvalid(at url: URL, path: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try Language.load(from: url), file: file, line: line) { error in
            switch error as? LanguageConfigurationError {
            case let .invalidField(languageID, actualPath, reason):
                XCTAssertEqual(languageID, "darai", file: file, line: line)
                XCTAssertEqual(actualPath, path, reason, file: file, line: line)
            default: XCTFail("Expected a located field error, got \(error)", file: file, line: line)
            }
        }
    }

    var consonants: PhonemeClass {
        PhonemeClass(id: "C", predicates: [.isConsonant])
    }

    var daraiPatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] {
        [.onset: [[], [.memberOf("C")], [.memberOf("C"), .id("w")]]]
    }

    var inventory: [String: Phoneme] {
        func consonant(
            _ id: String, _ manner: Consonant.MannerOfArticulation, _ place: Consonant.PlaceOfArticulation,
            additionalPlaces: Set<Consonant.PlaceOfArticulation> = [], phonation: Phoneme.Phonation = .modal,
            nasality: Phoneme.Nasality = .oral
        ) -> Phoneme {
            let sound = Consonant(manner: manner, primaryPlace: place, additionalPrimaryPlaces: additionalPlaces,
                                  airstream: .pulmonicEgressive, aspiration: .unspecified)
            return Phoneme(id: id, kind: .consonant(sound), phonation: phonation, nasality: nasality, quantity: .unmarked)
        }
        let a = Vowel(initialQuality: .init(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked))
        let phonemes = [
            Phoneme(id: "a", kind: .vowel(a), phonation: .modal, nasality: .oral, quantity: .unmarked),
            consonant("b", .stop, .bilabial), consonant("k", .stop, .velar, phonation: .voiceless),
            consonant("n", .stop, .alveolar, nasality: .nasal), consonant("p", .stop, .bilabial, phonation: .voiceless),
            consonant("w", .approximant, .bilabial, additionalPlaces: [.velar])
        ]
        return Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) })
    }

    func profile(_ patterns: [Syllable.Constituent: Set<[Phoneme.Match]>]) throws -> Phonology {
        try Phonology(phonemeClasses: [consonants.id: consonants], phonemes: inventory, syllablePatterns: patterns)
    }

    func readJSON(at url: URL) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    func syllable(onset: [String], nucleus: [String] = ["a"], coda: [String] = []) throws -> Syllable {
        try Syllable(coda: coda, nucleus: nucleus, onset: onset, stress: .unannotated)
    }

    func withURL(_ body: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try body(url)
    }

    func writeConfiguration(patterns: String?, version: Int = 7, form: PhonologicalForm? = nil, to url: URL) throws {
        func json<Value: Encodable>(_ value: Value) throws -> String {
            String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
        }
        let patternsField = patterns.map { #","syllablePatterns":\#($0)"# } ?? ""
        let forms = try form.map { try json([$0.id: $0]) } ?? "{}"
        let file = #"""
            {"schemaVersion":\#(version),"kind":"language","data":{"id":"darai","name":"Darai fixture",
              "phonology":{"phonemes":\#(try json(inventory)),"phonemeClasses":\#(try json([consonants.id: consonants])),
                "phonemeRules":{},"classRules":{},"elsewherePhones":{},"toneIDs":[]\#(patternsField)},
              "phonologicalForms":\#(forms)}}
            """#
        try Data(file.utf8).write(to: url)
    }
}
