import Foundation
import LingvaKit
import XCTest

final class PhraseVoicingAssimilationTests: XCTestCase {
    func testCatalanWordFinalStopsAndFricativesCopyOnlyVoicing() throws {
        let language = try variety()
        // Alsina, Catalan, (13a): cap de colla and barret girat.
        // The small profile renders the categorical word juncture, including gos gran vs gos petit.
        let examples = [
            (["cap", "de", "colla"], "p", "b", "d"),
            (["barret", "girat"], "t", "d", "ʒ"),
            (["gos", "gran"], "s", "z", "ɡ"),
            (["gos", "petit"], "s", "s", "p"),
            (["cap voiced", "petit"], "b", "p", "p")
        ]
        try examples.forEach { forms, source, expected, donor in
            let reading = try phrase(forms)
            let trace = try language.trace(phrase: reading)
            XCTAssertEqual(trace.wordTraces[0].syllables.last?.coda.last, .realized(Phone(source)))
            XCTAssertEqual(trace.syllables[0].last?.coda.last, .realized(Phone(expected)))
            XCTAssertEqual(trace.syllables[1].first?.onset.first, .realized(Phone(donor)))
            XCTAssertEqual(try language.realize(phrase: reading), trace.syllables)
        }
    }

    func testVoicingReadsSurfaceExceptionAndStopsAtHardBreakOrMissingMargin() throws {
        let language = try variety()
        let cases: [([String], PhonologicalPhrase.Boundary, String)] = [
            (["cap", "de"], .prosodicBreak, "p"),
            (["cap", "de devoiced"], .word, "p"),
            (["cap", "ara"], .word, "p"),
            (["cap before vowel", "de"], .word, "p")
        ]
        try cases.forEach { forms, boundary, expected in
            let phones = try language.realize(phrase: phrase(forms, boundaries: [boundary]))
            let target = phones[0].last
            XCTAssertEqual(target?.coda.last ?? target?.nucleus.last, .realized(Phone(expected)))
        }
        let lexical = try language.trace(phrase: phrase(["cap", "de devoiced"]))
        XCTAssertEqual(lexical.wordTraces[1].syllables.first?.onset, [.realized(Phone("t"))])
    }

    func testOpenOrUnspecifiedDonorsDifferFromKnownNonDonor() throws {
        let language = try variety()
        let closed = try language.realize(phrase: phrase(["cap"]))
        XCTAssertEqual(closed[0].last?.coda.last, .realized(Phone("p")))
        let open = try language.realize(phrase: phrase(["cap"]), openRight: true)
        XCTAssertEqual(open[0].last?.coda.last, .undetermined)
        XCTAssertEqual(try language.realize(formID: "cap").last?.coda.last, .undetermined)
        XCTAssertEqual(try language.realize(phrase: phrase(["cap", "unspecified"]))[0].last?.coda.last, .undetermined)
        XCTAssertEqual(try language.realize(phrase: phrase(["cap", "non donor"]))[0].last?.coda.last, .realized(Phone("p")))
        XCTAssertEqual(try language.realize(phrase: phrase(["cap", "unmapped"]))[0].last?.coda.last, .undetermined)
    }

    func testExactPhoneRulesTakePrecedenceIncludingIdentity() throws {
        let language = try variety(exact: [
            .init(target: Phone("p"), following: Phone("d"), output: Phone("p")),
            .init(target: Phone("t"), following: Phone("ʒ"), output: Phone("n"))
        ])
        XCTAssertEqual(try language.realize(phrase: phrase(["cap", "de"]))[0].last?.coda.last, .realized(Phone("p")))
        XCTAssertEqual(try language.realize(phrase: phrase(["barret", "girat"]))[0].last?.coda.last, .realized(Phone("n")))
        XCTAssertEqual(try language.realize(phrase: phrase(["cap", "gran"]))[0].last?.coda.last, .realized(Phone("b")))
    }

    func testAnUnspecifiedDonorAlternativeDoesNotEraseAnEstablishedConflict() throws {
        let language = try variety(exact: [
            .init(target: Phone("p"), following: Phone("d"), output: Phone("b")),
            .init(target: Phone("p"), following: Phone("p"), output: Phone("d"))
        ], donorConflict: true)
        let reading = try phrase(["cap", "unspecified"])
        let trace = try language.trace(phrase: reading)
        XCTAssertEqual(trace.syllables[0].last?.coda.last, .ambiguous([Phone("b"), Phone("d")]))
        XCTAssertEqual(try language.realize(phrase: reading), trace.syllables)
    }

    func testInvalidVoicingConfigurationLocatesTheProfileField() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try variety().save(to: url)
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        let data = try XCTUnwrap(original["data"] as? Object)
        let phonology = try XCTUnwrap(data["phonology"] as? Object)
        let phraseProfile = try XCTUnwrap(phonology["phrasePhonology"] as? Object)
        let profile = try XCTUnwrap(phraseProfile["voicingAssimilation"] as? Object)

        func check(_ value: Any, suffix: [String], version: Int = 20, line: UInt = #line) throws {
            var document = original
            let changedProfile = phraseProfile.merging(["voicingAssimilation": value]) { $1 }
            let changedPhonology = phonology.merging(["phrasePhonology": changedProfile]) { $1 }
            document["data"] = data.merging(["phonology": changedPhonology]) { $1 }
            document["schemaVersion"] = version
            try JSONSerialization.data(withJSONObject: document).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url), line: line) { error in
                guard case let LanguageConfigurationError.invalidField(id, actual, reason) = error else {
                    return XCTFail("(error)", line: line)
                }
                XCTAssertEqual(id, "ca", line: line)
                XCTAssertEqual(actual, ["data", "phonology", "phrasePhonology", "voicingAssimilation"] + suffix, reason, line: line)
            }
        }

        try check(profile, suffix: [], version: 19)
        try check(NSNull(), suffix: [])
        try check(profile.merging(["pairs": []]) { $1 }, suffix: ["pairs"])
        let repeated: [Object] = [
            ["voiced": ["id": "b"], "voiceless": ["id": "p"]],
            ["voiced": ["id": "b"], "voiceless": ["id": "t"]]
        ]
        try check(profile.merging(["pairs": repeated]) { $1 }, suffix: ["pairs", "1", "voiced"])
        let reusedVoiceless: [Object] = [
            ["voiced": ["id": "b"], "voiceless": ["id": "p"]],
            ["voiced": ["id": "d"], "voiceless": ["id": "p"]]
        ]
        try check(profile.merging(["pairs": reusedVoiceless]) { $1 }, suffix: ["pairs", "1", "voiceless"])
        let donor = ["id": "r"]
        try check(profile.merging(["voicedDonors": [donor, donor]]) { $1 }, suffix: ["voicedDonors", "1"])
        try check(profile.merging(["voicelessDonors": [donor]]) { $1 }, suffix: ["voicelessDonors", "0"])
        try check(profile.merging(["voicedDonors": [["id": "p"]]]) { $1 }, suffix: ["voicedDonors", "0"])
        var missing = profile
        missing.removeValue(forKey: "unspecifiedDonors")
        try check(missing, suffix: ["unspecifiedDonors"])
    }

    func testScopedRulesSelectSchemaNineteenAndRejectStructurallyIdenticalContext() throws {
        let scoped = PhrasePhonology.ScopedSegmentRule(level: "AP", target: Phone("p"), preceding: Phone("k"), output: Phone("p͈"))
        let conflicting = PhrasePhonology.ScopedSegmentRule(level: "AP", target: Phone("p"), preceding: Phone("k"), output: Phone("p"))
        XCTAssertThrowsError(try PhrasePhonology(scopedSegmentRules: [scoped, conflicting])) { error in
            guard case let LanguageConfigurationError.invalidField(_, path, reason) = error else { return XCTFail("(error)") }
            XCTAssertEqual(path, ["scopedSegmentRules", "1"], reason)
        }

        let profile = try PhrasePhonology(scopedSegmentRules: [scoped])
        let language = Language(id: "scope", name: "Scoped rule", phonology: try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a")], phrasePhonology: profile
        ))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let bytes = try Data(contentsOf: url)
        var document = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        XCTAssertEqual(document["schemaVersion"] as? Int, 19)
        XCTAssertEqual(try Language.load(from: url), language)
        document["schemaVersion"] = 18
        try JSONSerialization.data(withJSONObject: document).write(to: url)
        XCTAssertThrowsError(try Language.load(from: url)) { error in
            guard case let LanguageConfigurationError.invalidField(id, path, reason) = error else { return XCTFail("(error)") }
            XCTAssertEqual(id, "scope")
            XCTAssertEqual(path, ["data", "phonology", "phrasePhonology", "scopedSegmentRules"], reason)
        }
    }

    func testVersionTwentyRoundTripsAndRetainsOlderProfileDefaults() throws {
        let active = try variety()
        let legacy = Language(id: "legacy", name: "Earlier phrase profile", phonology: try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a")], phrasePhonology: PhrasePhonology()
        ))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try LanguageConfiguration(languages: [legacy, active]).save(to: url)
        let bytes = try Data(contentsOf: url)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        XCTAssertEqual(document["schemaVersion"] as? Int, 20)
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.languages, [legacy, active])
        try reopened.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        XCTAssertEqual(try reopened.languages[1].realize(phrase: phrase(["cap", "de", "colla"]))[0].last?.coda, [.realized(Phone("b"))])
        try reopened.languages[0].save(to: url)
        let legacyDocument = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(legacyDocument["schemaVersion"] as? Int, 15)

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode(Language.self, from: encoder.encode(active)), active)
    }
}

private extension PhraseVoicingAssimilationTests {
    typealias Object = [String: Any]

    func phrase(_ forms: [String], boundaries: [PhonologicalPhrase.Boundary]? = nil) throws -> PhonologicalPhrase {
        try PhonologicalPhrase(id: "reading", forms: forms, boundaries: boundaries ?? Array(repeating: .word, count: forms.count - 1))
    }

    func syllable(_ nucleus: String, onset: [String] = [], coda: [String] = []) throws -> Syllable {
        try Syllable(coda: coda, nucleus: [nucleus], onset: onset, stress: .unstressed)
    }

    func variety(exact: [PhrasePhonology.SegmentRule] = [], donorConflict: Bool = false) throws -> Language {
        let cap = try syllable("a", onset: ["k"], coda: ["p"])
        let de = try syllable("ə", onset: ["d"])
        let rows: [(String, [Syllable], [Int: PhonologicalForm.PhoneException])] = try [
            ("cap", [cap], [:]),
            ("barret", [syllable("ə", onset: ["b"]), syllable("ɛ", onset: ["r"], coda: ["t"])], [:]),
            ("gos", [syllable("o", onset: ["ɡ"], coda: ["s"])], [:]),
            ("de", [de], [:]),
            ("colla", [syllable("ɔ", onset: ["k"]), syllable("ə", onset: ["ʎ"])], [:]),
            ("girat", [syllable("i", onset: ["ʒ"]), syllable("a", onset: ["ɾ"], coda: ["t"])], [:]),
            ("gran", [syllable("a", onset: ["ɡ", "r"], coda: ["n"])], [:]),
            ("petit", [syllable("ə", onset: ["p"]), syllable("i", onset: ["t"], coda: ["t"])], [:]),
            ("ara", [syllable("a"), syllable("ə", onset: ["ɾ"])], [:]),
            ("cap voiced", [cap], [2: .init(phonemeID: "p", phone: Phone("b"))]),
            ("cap before vowel", [syllable("p", onset: ["k"])], [:]),
            ("de devoiced", [de], [0: .init(phonemeID: "d", phone: Phone("t"))]),
            ("unspecified", [syllable("a", onset: ["ʀ"])], [:]),
            ("non donor", [syllable("a", onset: ["h"])], [:]),
            ("unmapped", [syllable("a", onset: ["unmapped"])], [:])
        ]
        let vowels: Set<String> = ["a", "ə", "ɛ", "o", "ɔ", "i"]
        let ids = Set(rows.flatMap { $0.1.flatMap { $0.onset + $0.nucleus + $0.coda } })
        let members = Dictionary(uniqueKeysWithValues: ids.map { id in
            let phoneme = vowels.contains(id) ? PhonemeFixture.vowel(id: id) : PhonemeFixture.consonant(id: id)
            return (id, phoneme)
        })
        var rules = Dictionary(uniqueKeysWithValues: ids.subtracting(["unmapped"]).map {
            ($0, Set([AllophonicRule(conditions: [], output: Phone($0))]))
        })
        if donorConflict {
            rules["ʀ"] = Set(["d", "p", "ʀ"].map { AllophonicRule(conditions: [], output: Phone($0)) })
        }
        let assimilation = try PhrasePhonology.VoicingAssimilation(
            pairs: [.init(voiced: Phone("b"), voiceless: Phone("p")), .init(voiced: Phone("d"), voiceless: Phone("t")),
                    .init(voiced: Phone("z"), voiceless: Phone("s"))],
            voicedDonors: Set(["b", "d", "ɡ", "ʒ", "r"].map { Phone($0) }),
            voicelessDonors: Set(["p", "t", "k"].map { Phone($0) }), unspecifiedDonors: [Phone("ʀ")]
        )
        let profile = try PhrasePhonology(segmentRules: exact, voicingAssimilation: assimilation)
        let phonology = try Phonology(phonemeRules: rules, phonemes: members, phrasePhonology: profile)
        let forms = try Dictionary(uniqueKeysWithValues: rows.map { id, syllables, exceptions in
            (id, try PhonologicalForm(id: id, syllables: syllables, phoneExceptions: exceptions))
        })
        return try Language(id: "ca", name: "Catalan", phonologicalForms: forms, phonology: phonology)
    }
}
