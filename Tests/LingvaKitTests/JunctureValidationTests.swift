import Foundation
import LingvaKit
import XCTest

final class JunctureValidationTests: XCTestCase {
    func testStoredFormErrorPreservesNumericIDAndTypedOccurrenceOffsets() throws {
        let phonology = try synthetic([.init(kind: .nucleusCoda, left: .id("a"), right: .id("s"))])
        let forms = try ["007", "7"].map { id in
            try PhonologicalForm(id: id, syllables: [syllable("a", coda: ["n"])])
        }
        let language = try Language(id: "test", name: "Test", phonologicalForms: ["007": forms[0], "7": forms[1]], phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        typealias Object = [String: Any]
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        var entry = try XCTUnwrap(file["data"] as? Object)
        var records = try XCTUnwrap(entry["phonologicalForms"] as? [String: Object])
        var syllables = try XCTUnwrap(records["007"]?["syllables"] as? [Object])
        syllables[0]["coda"] = ["s"]
        records["007"]?["syllables"] = syllables
        entry["phonologicalForms"] = records
        file["data"] = entry
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        let path = ["phonologicalForms", "007", "syllables", "0", "coda", "0"]
        XCTAssertThrowsError(try Language.load(from: url)) { error in
            guard case let LanguageConfigurationError.invalidField(id, actual, _) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(id, language.id)
            XCTAssertEqual(actual, ["data"] + path)
        }
        entry.removeValue(forKey: "familyName")
        let bytes = try JSONSerialization.data(withJSONObject: entry)
        XCTAssertThrowsError(try JSONDecoder().decode(Language.self, from: bytes)) { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }, path)
            XCTAssertEqual(context.codingPath.map(\.intValue), [nil, nil, nil, 0, nil, 0])
        }
    }

    func testCantoneseFinalsSurviveSaveAndReportBothOccurrencesForSyntheticYum() throws {
        // Linguistic Society of Hong Kong, Jyutping finals chart. The fixture samples two listed finals.
        let yu = vowel("yu", rounding: .rounded)
        let i = vowel("i", rounding: .unrounded)
        let m = nasal("m", at: .bilabial)
        let n = nasal("n", at: .alveolar)
        let labial = PhonemeClass(id: "labial", predicates: [.consonant(.primaryPlace(.bilabial))])
        let phonology = try Phonology(
            phonemeClasses: [labial.id: labial], phonemes: [yu.id: yu, i.id: i, m.id: m, n.id: n],
            syllablePatterns: [.onset: [[]], .nucleus: [[.feature(.isVowel)]], .coda: [[.feature(.nasality(.nasal))]]],
            forbiddenJunctures: [.init(kind: .nucleusCoda, left: .id("yu"), right: .memberOf(labial.id))]
        )
        let yun = try PhonologicalForm(id: "yun", syllables: [syllable("yu", coda: ["n"])])
        let im = try PhonologicalForm(id: "im", syllables: [syllable("i", coda: ["m"])])
        let language = try Language(id: "yue", name: "Cantonese finals", phonologicalForms: [yun.id: yun, im.id: im], phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let reopened = try Language.load(from: url)
        XCTAssertEqual(reopened, language)
        try reopened.phonology.validate(phonologicalWord: yun.syllables)
        try reopened.phonology.validate(phonologicalWord: im.syllables)
        let yum = try PhonologicalForm(id: "yum", syllables: [syllable("yu", coda: ["m"])])
        let violation = PhonotacticError(syllableIndex: 0, constituent: .coda, position: 0,
            reason: .forbiddenJuncture(declarationIndex: 0, left: .init(syllableIndex: 0, constituent: .nucleus, position: 0)))
        XCTAssertThrowsError(try reopened.phonology.validate(phonologicalWord: yum.syllables)) {
            XCTAssertEqual($0 as? PhonotacticError, violation)
        }
        XCTAssertThrowsError(try Language(id: language.id, name: language.name, phonologicalForms: [yum.id: yum], phonology: phonology)) {
            XCTAssertEqual($0 as? LanguageConfigurationError, .invalidFormPlacement(formID: yum.id, violation: violation))
        }
        // Mutate the stored coda so that decoding exercises the same restriction and reports the right occurrence.
        let data = try String(contentsOf: url, encoding: .utf8)
        let row = try XCTUnwrap(data.range(of: #""coda"\s*:\s*\[\s*"n"\s*\]"#, options: .regularExpression))
        try data.replacingCharacters(in: row, with: #""coda": ["m"]"#).write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try Language.load(from: url)) { error in
            guard case let LanguageConfigurationError.invalidField(id, path, reason) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(id, "yue")
            XCTAssertEqual(path, ["data", "phonologicalForms", "yun", "syllables", "0", "coda", "0"])
            XCTAssertTrue(reason.contains("forbiddenJunctures[0]"))
        }
    }

    func testContactScopesUseTheFirstAndLastParticipatingSyllables() throws {
        let asWord = try syllable("a", coda: ["s"])
        let ta = try syllable("a", onset: ["t"])
        let ka = try syllable("a", onset: ["k"])
        let an = try syllable("a", coda: ["n"])
        try [ForbiddenJuncture.Scope.anywhere, .wordInitial, .wordFinal].forEach { scope in
            let phonology = try synthetic([.init(kind: .codaOnset, left: .id("s"), right: .id("t"), scope: scope)])
            let rejection = PhonotacticError(syllableIndex: 1, constituent: .onset, position: 0,
                reason: .forbiddenJuncture(declarationIndex: 0, left: .init(syllableIndex: 0, constituent: .coda, position: 0)))
            XCTAssertThrowsError(try phonology.validate(phonologicalWord: [asWord, ta])) {
                XCTAssertEqual($0 as? PhonotacticError, rejection)
            }
            try phonology.validate(phonologicalWord: [asWord, ka])
            try phonology.validate(phonologicalWord: [an, ta])
            let cases: [(PhonologicalWord, Bool)] = [
                ([ka, asWord, ta], scope == .wordInitial),
                ([asWord, ta, ka], scope == .wordFinal),
                ([ka, asWord, ta, ka], scope != .anywhere)
            ]
            try cases.forEach { word, legal in
                if legal { XCTAssertNoThrow(try phonology.validate(phonologicalWord: word)) }
                else { XCTAssertThrowsError(try phonology.validate(phonologicalWord: word)) }
            }
            let left = try PhonologicalForm(id: "as", syllables: [asWord])
            let right = try PhonologicalForm(id: "ta", syllables: [ta])
            let language = try Language(id: "test", name: "Test", phonologicalForms: ["as": left, "ta": right], phonology: phonology)
            let phrase = try PhonologicalPhrase(id: "as ta", forms: ["as", "ta"], boundaries: [.word])
            XCTAssertEqual(try language.realize(phrase: phrase).count, 2)
        }
    }

    func testIntraSyllableRestrictionChecksConstituentMarginsAndOpenWordPosition() throws {
        let phonology = try synthetic([.init(kind: .onsetNucleus, left: .id("t"), right: .id("a"), scope: .wordFinal)])
        let language = Language(id: "example", name: "Example", phonology: phonology)
        let sta = try syllable("a", onset: ["s", "t"])
        let a = try syllable("a")
        XCTAssertThrowsError(try phonology.validate(phonologicalWord: [sta])) { error in
            XCTAssertEqual(error as? PhonotacticError, .init(syllableIndex: 0, constituent: .nucleus, position: 0,
                reason: .forbiddenJuncture(declarationIndex: 0, left: .init(syllableIndex: 0, constituent: .onset, position: 1))))
        }
        try sta.validate(in: language)
        try phonology.validate(phonologicalWord: [sta, a])
        try phonology.validate(phonologicalWord: [syllable("a", onset: ["t", "s"])])
        let unknown = try syllable("missing")
        XCTAssertThrowsError(try phonology.validate(phonologicalWord: [unknown, sta])) {
            XCTAssertEqual(($0 as? PhonotacticError)?.reason, .unknownPhoneme("missing"))
        }
    }
}

private extension JunctureValidationTests {
    func nasal(_ id: String, at place: Consonant.PlaceOfArticulation) -> Phoneme {
        let segment = Consonant(manner: .stop, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        return Phoneme(id: id, kind: .consonant(segment), phonation: .modal, nasality: .nasal, quantity: .unmarked)
    }

    func syllable(_ nucleus: String, onset: [String] = [], coda: [String] = []) throws -> Syllable {
        try Syllable(coda: coda, nucleus: [nucleus], onset: onset, stress: .unannotated)
    }

    func synthetic(_ declarations: [ForbiddenJuncture]) throws -> Phonology {
        let inventory = ["a", "s", "t", "n", "k"].map { PhonemeFixture.vowel(id: $0) }
        return try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }), forbiddenJunctures: declarations)
    }

    func vowel(_ id: String, rounding: Vowel.LipRounding) -> Phoneme {
        let quality = Vowel.Quality(height: .close, backness: .front, rounding: rounding, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .unmarked)
    }
}
