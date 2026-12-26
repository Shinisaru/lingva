import Foundation
import LingvaKit
import XCTest

final class SurfaceRealizationTests: XCTestCase {
    func testCastilianCodaNasalCopiesTheFollowingStopsPlaceAfterReopening() throws {
        // Martínez-Celdrán, Fernández-Planas & Carrera-Sabaté (2003), pp. 258–259.
        // The contrast under test is the coda nasal of banco and envuelto.
        let segments = [
            vowel("a"), vowel("e", height: .closeMid), vowel("o", height: .closeMid, backness: .back, rounding: .rounded),
            consonant("n", place: .alveolar, nasality: .nasal), consonant("b", place: .bilabial),
            consonant("k", place: .velar, phonation: .voiceless), consonant("w", place: .velar, additionalPlaces: [.bilabial], manner: .approximant),
            consonant("l", place: .alveolar, manner: .lateralApproximant), consonant("t", place: .dental, phonation: .voiceless)
        ]
        let nasal = try nasalProfile()
        let phonology = try Phonology(phonemes: inventory(segments), surfaceProfiles: ["n": nasal])
        let banco = try [
            Syllable(coda: ["n"], nucleus: ["a"], onset: ["b"], stress: .primary),
            Syllable(nucleus: ["o"], onset: ["k"], stress: .unstressed)
        ]
        let envuelto = try [
            Syllable(coda: ["n"], nucleus: ["e"], stress: .unstressed),
            Syllable(coda: ["l"], nucleus: ["w", "e"], onset: ["b"], stress: .primary),
            Syllable(nucleus: ["o"], onset: ["t"], stress: .unstressed)
        ]
        try withURL { url in
            try Language(id: "es", name: "Central Castilian", phonology: phonology).save(to: url)
            let restored = try Language.load(from: url).phonology
            XCTAssertEqual(try restored.realize(phonologicalWord: banco)[0].coda, [.realized(Phone("ŋ"))])
            XCTAssertEqual(try restored.realize(phonologicalWord: envuelto)[0].coda, [.realized(Phone("m"))])
            XCTAssertEqual(try restored.realize(banco[0]).coda, [.undetermined])
            XCTAssertEqual(try restored.realize(phonologicalWord: [banco[0]])[0].coda, [.realized(Phone("n"))])
        }
    }

    func testCompoundPlaceSurvivesCopyAndExplicitTranscriptionOverridesTheRenderer() throws {
        let overrides: Set<SurfaceProfile.Transcription> = [
            .init(values: [.primaryPlaces([.bilabial, .velar])], phone: Phone("ŋ͡m")),
            .init(values: [.primaryPlaces([.bilabial])], phone: Phone("m̠"))
        ]
        let phonology = try Phonology(
            phonemes: inventory([
                vowel("v"), consonant("n", place: .alveolar, nasality: .nasal),
                consonant("one", place: .bilabial), consonant("two", place: .bilabial, additionalPlaces: [.velar])
            ]),
            surfaceProfiles: ["n": nasalProfile(overrides: overrides)]
        )
        let preceding = try Syllable(coda: ["n"], nucleus: ["v"], stress: .unstressed)
        try [("one", "m̠"), ("two", "ŋ͡m")].forEach { donor, expected in
            let following = try Syllable(nucleus: ["v"], onset: [donor], stress: .unstressed)
            let result = try phonology.realize(phonologicalWord: [preceding, following])
            XCTAssertEqual(result[0].coda, [.realized(Phone(expected))])
        }
    }

    func testCopiesReadTheOriginalNeighbourEvenWhenItHasItsOwnSurfaceChange() throws {
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .samePhonologicalWord)
        let donor = try SurfaceProfile(rules: [.init(conditions: [], operation: .set(.quantity(.long)))])
        let recipient = try SurfaceProfile(rules: [.init(conditions: [], operation: .copy(.quantity, from: previous))])
        let phonology = try Phonology(
            phonemes: inventory([vowel("donor"), vowel("recipient")]), surfaceProfiles: ["donor": donor, "recipient": recipient]
        )
        let word = try ["donor", "recipient"].map { try Syllable(nucleus: [$0], stress: .unstressed) }
        XCTAssertEqual(try phonology.realize(phonologicalWord: word).map(\.nucleus),
                       [[.realized(Phone("aː"))], [.realized(Phone("a"))]])
    }

    func testCopyWithinASyllableReportsMissingDonorAtItsEdge() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .copy(.primaryPlaces, from: next))])
        let phonology = try Phonology(
            phonemes: inventory([vowel("v"), consonant("n", place: .alveolar, nasality: .nasal), consonant("b", place: .bilabial)]),
            surfaceProfiles: ["n": profile]
        )
        let first = try Syllable(coda: ["n"], nucleus: ["v"], stress: .unstressed)
        let second = try Syllable(nucleus: ["v"], onset: ["b"], stress: .unstressed)
        XCTAssertThrowsError(try phonology.realize(phonologicalWord: [first, second])) { error in
            let failure = error as? SurfaceRealizationError
            XCTAssertEqual(failure?.target, "n")
            XCTAssertEqual(failure?.index, 1)
            XCTAssertEqual(failure?.reason, .missingDonor(feature: .primaryPlaces, selector: next))
        }
    }

    func testCopyingNasalityReadsTheDonorsCategoryAndReportsAnUnspecifiedDonor() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .copy(.nasality, from: next))])
        let phonology = try Phonology(
            phonemes: inventory([vowel("v"), consonant("n", place: .alveolar, nasality: .nasal),
                                 consonant("x", place: .alveolar, nasality: .unspecified)]),
            surfaceProfiles: ["v": profile]
        )
        let known = try Syllable(coda: ["n"], nucleus: ["v"], stress: .unstressed)
        XCTAssertEqual(try phonology.realize(known).nucleus, [.realized(Phone("ã"))])
        let unknown = try Syllable(coda: ["x"], nucleus: ["v"], stress: .unstressed)
        XCTAssertThrowsError(try phonology.realize(unknown)) { error in
            XCTAssertEqual(error as? SurfaceRealizationError, .init(target: "v", index: 0, reason: .unspecifiedDonor(feature: .nasality, id: "x")))
        }
    }

    func testEachOccurrenceCombinesOnlyItsOwnStressAndNasalTriggers() throws {
        let phonology = try vowelProfilePhonology()
        let examples: [(Syllable.Stress, String, String)] = [
            (.unstressed, "stop", "a"), (.primary, "stop", "aː"), (.unstressed, "nasal", "ã"), (.primary, "nasal", "ãː")
        ]
        let syllables = try examples.map { stress, coda, _ in
            try Syllable(coda: [coda], nucleus: ["vowel-id"], stress: stress)
        }
        let results = try phonology.realize(phonologicalWord: syllables + [syllables[0]])
        XCTAssertEqual(results.map(\.nucleus), (examples.map(\.2) + ["a"]).map { [.realized(Phone($0))] })
        let uncertain = try Syllable(coda: ["nasal"], nucleus: ["vowel-id"], stress: .unannotated)
        XCTAssertEqual(try phonology.realize(uncertain).nucleus, [.undetermined])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [uncertain])[0].nucleus, [.undetermined])
    }

    func testEqualWritesCoalesceAndIncompatibleWritesReportTheOccurrence() throws {
        let unconditional = AllophonicRule.FeatureChange(conditions: [], operation: .set(.quantity(.long)))
        func phonology(also value: Phoneme.SegmentalQuantity) throws -> Phonology {
            let atNucleus = AllophonicRule.FeatureChange(conditions: [.inConstituent(.nucleus)], operation: .set(.quantity(value)))
            return try Phonology(
                phonemes: inventory([vowel("target"), consonant("onset", place: .alveolar)]),
                surfaceProfiles: ["target": SurfaceProfile(rules: [unconditional, atNucleus])]
            )
        }
        let syllable = try Syllable(nucleus: ["target"], onset: ["onset"], stress: .unstressed)
        XCTAssertEqual(try phonology(also: .long).realize(syllable).nucleus, [.realized(Phone("aː"))])
        XCTAssertThrowsError(try phonology(also: .short).realize(phonologicalWord: [syllable])) { error in
            let failure = error as? SurfaceRealizationError
            XCTAssertEqual(failure?.index, 1)
            XCTAssertEqual(failure?.target, "target")
            XCTAssertEqual(failure?.reason, .conflictingWrites(feature: .quantity, values: [.quantity(.long), .quantity(.short)]))
        }
    }

    func testFixedTargetsRemainAvailableAndRejectOverlapThroughAClass() throws {
        let fixed = AllophonicRule(conditions: [], output: Phone("pʰ"))
        let segments = inventory([vowel("v"), consonant("p", place: .bilabial)])
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .set(.quantity(.long)))])
        let phonology = try Phonology(phonemeRules: ["p": [fixed]], phonemes: segments, surfaceProfiles: ["v": profile])
        let result = try phonology.realize(Syllable(nucleus: ["v"], onset: ["p"], stress: .unannotated))
        XCTAssertEqual(result.onset, [.realized(Phone("pʰ"))])
        XCTAssertEqual(result.nucleus, [.realized(Phone("aː"))])

        XCTAssertThrowsError(try Phonology(phonemeRules: ["v": [fixed]], phonemes: segments, surfaceProfiles: ["v": profile]))
        let vowels = PhonemeClass(id: "V", predicates: [.isVowel])
        let classRule = ClassAllophonicRule(conditions: [], output: .fixed(Phone("i")))
        XCTAssertThrowsError(try Phonology(classRules: ["V": [classRule]], phonemeClasses: ["V": vowels],
                                          phonemes: segments, surfaceProfiles: ["v": profile]))
    }

    func testIsolatedCopyConsidersOnlyLicensedExternalDonors() throws {
        let segments = inventory([vowel("v"), consonant("m", place: .bilabial, nasality: .nasal),
                                  consonant("b", place: .bilabial), consonant("k", place: .velar)])
        let syllable = try Syllable(coda: ["m"], nucleus: ["v"], onset: ["b"], stress: .unstressed)
        func result(allowedOnsets: Set<[Phoneme.Match]>) throws -> [PhoneRealization] {
            let phonology = try Phonology(
                phonemes: segments, syllablePatterns: [.onset: allowedOnsets, .nucleus: [[.id("v")]]],
                surfaceProfiles: ["m": nasalProfile()]
            )
            return try phonology.realize(syllable).coda
        }
        // Word-final and before /b/ both give [m]. Adding a licensed /k/ permits [ŋ].
        XCTAssertEqual(try result(allowedOnsets: [[.id("b")]]), [.realized(Phone("m"))])
        XCTAssertEqual(try result(allowedOnsets: [[.id("b")], [.id("k")]]), [.undetermined])
    }

    func testLoaderLocatesInvalidSurfaceProfilesRulesAndTranscriptions() throws {
        let language = Language(id: "test", name: "Synthetic", phonology: try vowelProfilePhonology())
        try withURL { url in
            try language.save(to: url)
            let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            let data = try XCTUnwrap(file["data"] as? [String: Any])
            let phonology = try XCTUnwrap(data["phonology"] as? [String: Any])
            let profiles = try XCTUnwrap(phonology["surfaceProfiles"] as? [String: Any])
            let profile = try XCTUnwrap(profiles["vowel-id"] as? [String: Any])
            let rules = try XCTUnwrap(profile["rules"] as? [[String: Any]])
            let rule = try XCTUnwrap(rules.first)
            let profilePath = ["data", "phonology", "surfaceProfiles"]

            func check(_ changes: [String: Any], at path: [String], version: Int = 11, line: UInt = #line) throws {
                let revised = phonology.merging(changes) { _, rhs in rhs }
                var candidate = file
                candidate["schemaVersion"] = version
                candidate["data"] = data.merging(["phonology": revised]) { _, rhs in rhs }
                try JSONSerialization.data(withJSONObject: candidate).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url), line: line) { error in
                    switch error as? LanguageConfigurationError {
                    case let .invalidField(languageID, actualPath, reason):
                        XCTAssertEqual(languageID, "test", line: line)
                        XCTAssertEqual(actualPath, profilePath + path, reason, line: line)
                    default: XCTFail("Expected a located field error, got \(error)", line: line)
                    }
                }
            }

            func checkProfile(_ changes: [String: Any], at path: [String], line: UInt = #line) throws {
                let revised = profile.merging(changes) { _, rhs in rhs }
                try check(["surfaceProfiles": ["vowel-id": revised]], at: ["vowel-id"] + path, line: line)
            }

            try check([:], at: [], version: 10)
            try check(["surfaceProfiles": ["missing": profile]], at: ["missing"])
            try checkProfile(["rules": []], at: ["rules"])
            try checkProfile(["rules": [rule, rule]], at: ["rules", "1"])
            let badSet = ["kind": "set", "value": ["kind": "nasality", "value": "unspecified"]] as [String: Any]
            try checkProfile(["rules": [rule.merging(["operation": badSet]) { _, rhs in rhs }]], at: ["rules", "0", "operation", "value", "value"])
            let condition: [String: Any] = ["kind": "neighbour", "neighbour": ["direction": "next", "domain": "sameSyllable"],
                                             "matches": ["kind": "id", "value": "missing"]]
            try checkProfile(["rules": [rule.merging(["conditions": [condition]]) { _, rhs in rhs }]],
                             at: ["rules", "0", "conditions", "0", "matches", "value"])
            let missingDimension: [String: Any] = ["values": [["kind": "quantity", "value": "long"]], "phone": ["id": "aː"]]
            try checkProfile(["overrides": [missingDimension]], at: ["overrides", "0", "values"])
            let row = SurfaceProfile.Transcription(values: [.quantity(.long), .nasality(.nasal)], phone: Phone("ãː"))
            let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(row)) as? [String: Any])
            try checkProfile(["overrides": [payload, payload]], at: ["overrides", "1", "values"])
        }
    }

    func testUnconditionalWordScopedCopyRequiresItsDonorEvenWithoutANeighbourCondition() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let profile = try SurfaceProfile(rules: [.init(conditions: [], operation: .copy(.quantity, from: next))])
        let segments = inventory([vowel("target"), vowel("donor")])
        let phonology = try Phonology(phonemes: segments, surfaceProfiles: ["target": profile])
        let target = try Syllable(nucleus: ["target"], stress: .unstressed)
        let donor = try Syllable(nucleus: ["donor"], stress: .unstressed)
        XCTAssertEqual(try phonology.realize(target).nucleus, [.undetermined])
        XCTAssertEqual(try phonology.realize(phonologicalWord: [target, donor])[0].nucleus, [.realized(Phone("a"))])
        XCTAssertThrowsError(try phonology.realize(phonologicalWord: [target])) { error in
            XCTAssertEqual((error as? SurfaceRealizationError)?.reason, .missingDonor(feature: .quantity, selector: next))
        }
    }

    func testVersionElevenRoundTripsAlongsideAnOlderProfileDeterministically() throws {
        let structured = Language(id: "new", name: "Structured", phonology: try vowelProfilePhonology())
        let legacy = Language(id: "old", name: "Fixed", phonology: try Phonology(phonemes: ["v": vowel("v")]))
        let configuration = try LanguageConfiguration(languages: [legacy, structured])
        try withURL { url in
            try configuration.save(to: url)
            let first = try Data(contentsOf: url)
            let file = try XCTUnwrap(JSONSerialization.jsonObject(with: first) as? [String: Any])
            XCTAssertEqual(file["schemaVersion"] as? Int, 11)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, configuration.entries)
            let syllable = try Syllable(coda: ["nasal"], nucleus: ["vowel-id"], stress: .primary)
            XCTAssertEqual(try reopened.entries[1].language.phonology.realize(syllable).nucleus, [.realized(Phone("ãː"))])
            try reopened.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), first)
        }
    }
}

private extension SurfaceRealizationTests {
    func consonant(
        _ id: String, place: Consonant.PlaceOfArticulation, additionalPlaces: Set<Consonant.PlaceOfArticulation> = [],
        manner: Consonant.MannerOfArticulation = .stop, nasality: Phoneme.Nasality = .oral, phonation: Phoneme.Phonation = .modal
    ) -> Phoneme {
        let consonant = Consonant(manner: manner, primaryPlace: place, additionalPrimaryPlaces: additionalPlaces,
                                  airstream: .pulmonicEgressive, aspiration: .unaspirated)
        return Phoneme(id: id, kind: .consonant(consonant), phonation: phonation, nasality: nasality, quantity: .short)
    }

    func inventory(_ phonemes: [Phoneme]) -> [Phoneme.ID: Phoneme] {
        Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) })
    }

    func nasalProfile(overrides: Set<SurfaceProfile.Transcription> = []) throws -> SurfaceProfile {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let beforeStop = AllophonicRule.Condition.neighbour(next, matches: .feature(.consonant(.manner(.stop))))
        return try SurfaceProfile(
            rules: [.init(conditions: [.inConstituent(.coda), beforeStop], operation: .copy(.primaryPlaces, from: next))],
            overrides: overrides
        )
    }

    func vowel(
        _ id: String, height: Vowel.Height = .open, backness: Vowel.Backness = .front, rounding: Vowel.LipRounding = .unrounded
    ) -> Phoneme {
        let quality = Vowel.Quality(height: height, backness: backness, rounding: rounding, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(Vowel(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .short)
    }

    func vowelProfilePhonology() throws -> Phonology {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let beforeNasal = AllophonicRule.Condition.neighbour(next, matches: .feature(.nasality(.nasal)))
        let profile = try SurfaceProfile(rules: [
            .init(conditions: [.inStressedSyllable], operation: .set(.quantity(.long))),
            .init(conditions: [beforeNasal], operation: .set(.nasality(.nasal)))
        ])
        return try Phonology(
            phonemes: inventory([vowel("vowel-id"), consonant("nasal", place: .alveolar, nasality: .nasal), consonant("stop", place: .velar)]),
            surfaceProfiles: ["vowel-id": profile]
        )
    }

    func withURL(_ body: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try body(url)
    }
}
