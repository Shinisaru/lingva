import Foundation
import LingvaKit
import XCTest

final class LanguageConfigurationTests: XCTestCase {
    private static let aspirationPath = ["data", "phonology", "phonemes", "stop", "kind", "consonant", "aspiration"]

    func testAspirationRejectsMissingNullUnknownAndUnsupportedValues() throws {
        let invalid: [(Int, String?)] = [(4, nil), (4, "null"), (4, #""unknown""#), (3, #""unspecified""#)]
        try withConfigurationURL { url in
            try invalid.forEach { version, value in
                try configurationWithAspiration(value, version: version).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url)) { error in
                    switch error as? LanguageConfigurationError {
                    case let .invalidField(languageID, path, _):
                        XCTAssertEqual(languageID, "test")
                        XCTAssertEqual(path, Self.aspirationPath)
                    default: XCTFail("Expected an aspiration field error, got \(error)")
                    }
                }
            }
        }
    }

    func testAspirationRoundTripPreservesUnspecifiedAndExplicitUnaspirated() throws {
        let cases: [(Int, String, Consonant.Aspiration)] = [
            (3, "unaspirated", .unaspirated), (4, "unspecified", .unspecified)
        ]
        try withConfigurationURL { url in
            let languages = try cases.map { version, value, expected in
                try configurationWithAspiration("\"\(value)\"", version: version, languageID: value).write(to: url)
                let language = try Language.load(from: url)
                let phoneme = try XCTUnwrap(language.phonology.phonemes["stop"])
                switch phoneme.kind {
                case let .consonant(stop): XCTAssertEqual(stop.aspiration, expected)
                case .vowel: XCTFail("Expected a consonant")
                }

                try language.save(to: url)
                let file = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
                XCTAssertEqual((file as? [String: Any])?["schemaVersion"] as? Int, version)
                let saved = Self.aspirationPath.reduce(file as Any?) { object, key in
                    (object as? [String: Any])?[key]
                }
                XCTAssertEqual(saved as? String, value)
                XCTAssertEqual(try Language.load(from: url), language)
                return language
            }

            try LanguageConfiguration(languages: languages).save(to: url)
            let collection = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
            XCTAssertEqual(collection?["schemaVersion"] as? Int, 4)
            XCTAssertEqual(try LanguageConfiguration.load(from: url).languages, languages)
        }
    }

    func testCollectionGroupsByFamilyNameAndDiscardsRedundantFamilyIDs() throws {
        let encoded = try JSONEncoder().encode([PhonemeFixture.vowel(id: "7")])
        let inventory = String(decoding: encoded, as: UTF8.self)
        try withConfigurationURL { url in
            try Data("""
                {
                  "schemaVersion": 1,
                  "kind": "languages",
                  "data": [
                    {
                      "id": "variety:02",
                      "name": "North Élan",
                      "phonemes": \(inventory),
                      "familyName": "Élanic",
                      "familyID": "Conflicting Family"
                    },
                    { "id": "variety:03", "name": "River", "familyName": "River Family", "phonemes": \(inventory) },
                    { "id": "variety:01", "name": "South Élan", "familyName": "Élanic", "phonemes": \(inventory) },
                    { "id": "variety:04", "name": "Unassigned", "familyID": "ID Only Family", "phonemes": \(inventory) }
                  ]
                }
                """.utf8).write(to: url)

            let configuration = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(
                configuration.languages.map(\.id),
                ["variety:02", "variety:03", "variety:01", "variety:04"]
            )
            XCTAssertEqual(configuration.families.map { stringID(of: $0) }, ["River Family", "Élanic"])
            XCTAssertEqual(configuration.families.map(\.name), ["River Family", "Élanic"])
            XCTAssertEqual(
                configuration.families.map { $0.members.map(\.id) },
                [["variety:03"], ["variety:02", "variety:01"]]
            )

            try configuration.save(to: url)
            let reloaded = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reloaded.entries, configuration.entries)
            XCTAssertEqual(reloaded.families, configuration.families)
            XCTAssertTrue(reloaded.languages.allSatisfy { $0.phonology.phonemes["7"] != nil })

            let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
            let file = try XCTUnwrap(object as? [String: Any])
            let payloads = try XCTUnwrap(file["data"] as? [[String: Any]])
            XCTAssertEqual(file["schemaVersion"] as? Int, 3)
            XCTAssertTrue(payloads.allSatisfy { $0["phonemes"] == nil && $0["phonology"] != nil })
            XCTAssertTrue(payloads.allSatisfy { $0["familyID"] == nil })

            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(
                    error as? LanguageConfigurationError,
                    .expectedSingleLanguage(actual: 4)
                )
            }
        }
    }

    func testDuplicateLanguageIDsAreRejectedByBothConstructors() throws {
        let phonology = try Phonology(phonemes: ["p": PhonemeFixture.consonant(id: "p")])
        let languages = ["North", "South"].map { Language(id: "x", name: $0, phonology: phonology) }
        let expected = LanguageConfigurationError.invalidField(
            languageID: "x", path: ["data", "1", "id"], reason: "duplicate language with id `x`"
        )
        XCTAssertThrowsError(try LanguageConfiguration(languages: languages)) {
            XCTAssertEqual($0 as? LanguageConfigurationError, expected)
        }
        XCTAssertThrowsError(try LanguageConfiguration(entries: languages.map { .init(language: $0, familyName: $0.name) })) {
            XCTAssertEqual($0 as? LanguageConfigurationError, expected)
        }
    }

    func testDuplicateLanguageIDsAreRejectedInEverySupportedSchema() throws {
        let phoneme = try JSONSerialization.jsonObject(with: JSONEncoder().encode(PhonemeFixture.consonant(id: "p")))
        try withConfigurationURL { url in
            try (1...11).forEach { version in
                let entries = ["North", "South"].map { name in
                    var entry: [String: Any] = ["id": "x", "name": name]
                    var phonology: [String: Any] = ["phonemes": ["p": phoneme]]
                    switch version {
                    case 1:
                        entry["phonemes"] = [phoneme]
                    case 2...4:
                        phonology["allophonicRules"] = version == 2 ? [] as [Any] : [:] as [String: Any]
                        entry["phonology"] = phonology
                    default:
                        ["classRules", "elsewherePhones", "phonemeClasses", "phonemeRules"].forEach {
                            phonology[$0] = [:] as [String: Any]
                        }
                        if version >= 6 {
                            phonology["toneIDs"] = [] as [String]
                            entry["phonologicalForms"] = [:] as [String: Any]
                        }
                        if version >= 7 { phonology["syllablePatterns"] = [:] as [String: Any] }
                        if version >= 8 {
                            ["moraicAnalysis", "primaryStressRule", "weightCriterion"].forEach { phonology[$0] = NSNull() }
                        }
                        if version >= 9 { phonology["syllabificationPreference"] = "unranked" }
                        if version >= 11 { phonology["surfaceProfiles"] = [:] as [String: Any] }
                        entry["phonology"] = phonology
                    }
                    return entry
                }
                let file: [String: Any] = ["schemaVersion": version, "kind": "languages", "data": entries]
                try JSONSerialization.data(withJSONObject: file).write(to: url)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) {
                    XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                        languageID: "x", path: ["data", "1", "id"], reason: "duplicate language with id `x`"
                    ), "schema \(version)")
                }
            }
        }
    }

    func testNeighbourConditionsLoadAndSaveInCanonicalForm() throws {
        let phonemes = try JSONEncoder().encode(["stop": PhonemeFixture.consonant(id: "stop")])
        let inventory = String(decoding: phonemes, as: UTF8.self)
        let selector = #"{"direction":"previous","domain":"sameOnset"}"#
        let record = #"""
            {"schemaVersion":2,"kind":"language","data":{"id":"a","name":"A","phonology":{
                "phonemes":\#(inventory),
                "allophonicRules":[{"targetPhonemeID":"stop","output":{"id":"p"},"conditions":[
                    {"kind":"immediatelyAfterInSameOnset","phonemeID":"stop"},
                    {"kind":"neighbour","neighbour":\#(selector),"matches":{"kind":"nasality","value":"oral"}},
                    {"kind":"neighbour","neighbour":\#(selector),"matches":{"kind":"consonantManner","value":"stop"}}
                ]}]
            }}}
            """#
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .sameOnset)
        let expected = AllophonicRule(
            conditions: [
                .neighbour(previous, matches: .feature(.consonant(.manner(.stop)))),
                .neighbour(previous, matches: .id("stop")),
                .neighbour(previous, matches: .feature(.nasality(.oral)))
            ],
            output: Phone("p")
        )
        let expectedGroups = try ["stop": AllophonicRuleSet(rules: [expected])]

        try withConfigurationURL { url in
            try Data(record.utf8).write(to: url)
            let loaded = try Language.load(from: url)
            XCTAssertEqual(loaded.phonology.allophonicRules, expectedGroups)

            try loaded.save(to: url)
            let canonical = try Data(contentsOf: url)
            XCTAssertFalse(String(decoding: canonical, as: UTF8.self).contains("immediatelyAfterInSameOnset"))
            let reloaded = try Language.load(from: url)
            XCTAssertEqual(reloaded.phonology.allophonicRules, expectedGroups)
            try reloaded.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), canonical)

            let missingID = #"{"kind":"neighbour","neighbour":\#(selector),"matches":{"kind":"id","value":"absent"}}"#
            let invalid = record.replacingOccurrences(
                of: #"{"kind":"immediatelyAfterInSameOnset","phonemeID":"stop"}"#, with: missingID
            )
            try Data(invalid.utf8).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                    languageID: "a", path: ["data", "phonology", "allophonicRules", "0", "conditions", "0", "matches", "value"],
                    reason: "target `stop`: unknown neighbour phoneme with id `absent`"
                ))
            }
        }
    }

    func testRejectsEmptyConfiguration() throws {
        XCTAssertThrowsError(try LanguageConfiguration(languages: [])) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .emptyConfiguration)
        }

        try withConfigurationURL { url in
            try Data("""
                { "schemaVersion": 1, "kind": "languages", "data": [] }
                """.utf8).write(to: url)

            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .emptyConfiguration)
            }
        }
    }

    func testRejectsMissingOrEmptyInventoryDuringLegacyMigration() throws {
        try withConfigurationURL { url in
            try ["", #","phonemes":[]"#].forEach { fields in
                let record = #"{"schemaVersion":1,"kind":"language","data":{"id":"a","name":"A"\#(fields)}}"#
                try Data(record.utf8).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url)) { error in
                    XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                        languageID: "a", path: ["data", "phonemes"],
                        reason: "a phonology must contain at least one phoneme"
                    ))
                }
            }
        }
    }

    func testRejectsStandaloneFamilyFile() throws {
        try withConfigurationURL { url in
            try Data("""
                {
                  "schemaVersion": 1,
                  "kind": "family",
                  "data": { "id": "family:01", "name": "Élanic" }
                }
                """.utf8).write(to: url)

            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                guard case let .unexpectedKind(_, actual)? = error as? LanguageConfigurationError else {
                    return XCTFail("Expected an unexpected-kind error, got \(error)")
                }
                XCTAssertEqual(actual, "family")
            }
        }
    }

    func testRejectsUnsupportedSchemaBeforeDecodingItsPayload() throws {
        try withConfigurationURL { url in
            try Data("""
                {
                  "schemaVersion": 99,
                  "kind": "language",
                  "data": {}
                }
                """.utf8).write(to: url)

            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .unsupportedVersion(99))
            }
        }
    }

    func testSavingAgainPreservesAnExplicitlyEmptyRelationList() throws {
        let phonology = try Phonology(phonemes: ["p": PhonemeFixture.consonant(id: "p")])
        try withConfigurationURL { url in
            let original = Language(id: "variety:01", name: "Original", phonology: phonology)
            try original.save(to: url)

            let revised = Language(id: original.id, name: "Revised", phonology: phonology, relations: [])
            try revised.save(to: url)

            let loaded = try Language.load(from: url)
            XCTAssertEqual(loaded, revised)
            XCTAssertEqual(loaded.relations, [])
        }
    }

    func testSingleLanguageRoundTripPreservesConfigurationMetadataAndRelations() throws {
        let next = AllophonicRule.Neighbour(direction: .next, domain: .samePhonologicalWord)
        let rule = AllophonicRule(
            conditions: [.inConstituent(.coda), .neighbour(next, matches: .feature(.consonant(.primaryPlace(.velar))))], output: Phone("k͡p")
        )
        let singleSegment = AllophonicRule(conditions: [.atWordEdge(.start), .atWordEdge(.end)], output: Phone("pʰ"))
        let language = try Language(
            id: "variety:01",
            name: "Élan",
            phonology: Phonology(allophonicRules: [
                "42": .init(elsewhere: Phone("p"), rules: [rule, singleSegment])
            ], phonemes: [
                "42": PhonemeFixture.consonant(id: "42"),
                "7": PhonemeFixture.vowel(id: "7")
            ]),
            relations: [
                LanguageRelation(kind: .descendsFrom, targetLanguageID: "ancestor:01"),
                LanguageRelation(kind: .dialectOf, targetLanguageID: "variety:02")
            ]
        )
        let entry = LanguageConfiguration.Entry(language: language, familyName: "Élanic")
        let configuration = try LanguageConfiguration(entries: [entry])

        try withConfigurationURL { url in
            try configuration.save(to: url)
            let reloaded = try LanguageConfiguration.load(from: url)
            let loaded = try Language.load(from: url)

            XCTAssertEqual(reloaded.entries, [entry])
            XCTAssertEqual(loaded, language)
            XCTAssertEqual(stringID(of: loaded), "variety:01")
            let stop = try XCTUnwrap(loaded.phonology.phonemes["42"])
            let vowel = try XCTUnwrap(loaded.phonology.phonemes["7"])
            XCTAssertNil(loaded.phonology.phonemes["missing"])
            guard case let .consonant(consonant) = stop.kind,
                  case let .vowel(trajectory) = vowel.kind else {
                return XCTFail("Expected a consonant and a vowel")
            }
            XCTAssertEqual(consonant.primaryPlaces, [.bilabial, .velar])
            XCTAssertEqual(consonant.manner, .stop)
            XCTAssertEqual(stop.phonation, .voiceless)
            XCTAssertEqual(trajectory.initialQuality.rounding, .unrounded)
            XCTAssertEqual(trajectory.subsequentQualities.map(\.rounding), [.rounded])
            XCTAssertEqual(vowel.phonation, .creaky)
            XCTAssertEqual(vowel.nasality, .nasal)
            XCTAssertEqual(vowel.quantity, .long)
            XCTAssertEqual(loaded.phonology.allophonicRules, language.phonology.allophonicRules)

            let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
            let file = try XCTUnwrap(object as? [String: Any])
            XCTAssertEqual(file["schemaVersion"] as? Int, 3)
            let payload = try XCTUnwrap(file["data"] as? [String: Any])
            XCTAssertNil(payload["phonemes"])
            let phonology = try XCTUnwrap(payload["phonology"] as? [String: Any])
            let inventory = try XCTUnwrap(phonology["phonemes"] as? [String: [String: Any]])
            XCTAssertEqual(inventory.mapValues { $0["id"] as? String }, ["42": "42", "7": "7"])
            XCTAssertEqual(file["kind"] as? String, "language")
            XCTAssertEqual(payload["familyName"] as? String, "Élanic")
        }
    }

    func testSingleLanguageUsesDefaultsForOmittedFields() throws {
        let phoneme = PhonemeFixture.vowel(id: "7")
        let inventory = try JSONEncoder().encode([phoneme])
        try withConfigurationURL { url in
            try Data("""
                {
                  "schemaVersion": 1,
                  "kind": "language",
                  "data": { "id": "variety:01", "name": "Unassigned Variety", "phonemes": \(String(decoding: inventory, as: UTF8.self)) }
                }
                """.utf8).write(to: url)

            let configuration = try LanguageConfiguration.load(from: url)
            let language = try Language(
                id: "variety:01", name: "Unassigned Variety", phonology: Phonology(phonemes: ["7": phoneme])
            )

            XCTAssertEqual(configuration.languages, [language])
            XCTAssertEqual(configuration.entries, [LanguageConfiguration.Entry(language: language)])
            XCTAssertEqual(configuration.families, [])
            XCTAssertEqual(try Language.load(from: url), language)
        }
    }

    func testVersionOneLocatesConflictingAspirationBeforeMigration() throws {
        let inventory = try JSONEncoder().encode([PhonemeFixture.consonant(id: "p")])
        let valid = #"""
            {"schemaVersion":1,"kind":"language","data":{"phonemes":\#(String(decoding: inventory, as: UTF8.self)),
            "id":"a","name":"Variety","familyID":"legacy"}}
            """#
        let conflict = valid.replacingOccurrences(
            of: #""aspiration":"unaspirated""#, with: #""aspiration":"unaspirated","aspiration":"postaspirated""#
        )
        let encodings: [String.Encoding] = [.utf8, .utf16, .utf16LittleEndian, .utf16BigEndian, .utf32LittleEndian, .utf32BigEndian]
        try withConfigurationURL { url in
            try encodings.forEach { encoding in
                try XCTUnwrap(valid.data(using: encoding)).write(to: url)
                XCTAssertEqual(try Language.load(from: url).id, "a")
                try XCTUnwrap(conflict.data(using: encoding)).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url)) {
                    XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                        languageID: "a", path: ["data", "phonemes", "0", "kind", "consonant", "aspiration"],
                        reason: "duplicate configuration field `aspiration`"
                    ))
                }
            }
        }
    }

    func testVersionOneLocatesRepeatedPhonemeIDWithinItsVariety() throws {
        let stop = String(decoding: try JSONEncoder().encode(PhonemeFixture.consonant(id: "p")), as: UTF8.self)
        let vowel = String(decoding: try JSONEncoder().encode(PhonemeFixture.vowel(id: "p")), as: UTF8.self)
        let file = #"""
            {"schemaVersion":1,"kind":"languages","data":[{"id":"one","name":"North","phonemes":[\#(stop)]},
            {"id":"two","name":"South","phonemes":[\#(stop),\#(vowel)]}]}
            """#
        try withConfigurationURL { url in
            try Data(file.utf8).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                    languageID: "two", path: ["data", "1", "phonemes", "1", "id"], reason: "duplicate phoneme with id `p`"
                ))
            }
        }
    }

    func testVersionTenIsSelectedByEachAuthoredUseOfANewPredicate() throws {
        let inventory = ["v": PhonemeFixture.vowel(id: "v")]
        let earlyAirflow = Phoneme.Test.consonant(.gestureTiming(.nasalAirflow, .initial))
        let emptyTarget = PhonemeClass(id: "C", predicates: [.isConsonant])
        let selector = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let neighbour = AllophonicRule.Condition.neighbour(selector, matches: .feature(earlyAirflow))
        let legacy = Language(id: "legacy", name: "Legacy", phonology: try Phonology(phonemes: inventory))
        let profiles = try [
            Phonology(phonemeClasses: ["early": .init(id: "early", predicates: [earlyAirflow])], phonemes: inventory),
            Phonology(phonemeRules: ["v": [.init(conditions: [neighbour], output: Phone("a"))]], phonemes: inventory),
            // This rule has no effective target, but still persists its condition.
            Phonology(classRules: ["C": [.init(conditions: [neighbour], output: .fixed(Phone("a")))]],
                      phonemeClasses: ["C": emptyTarget], phonemes: inventory),
            Phonology(phonemes: inventory, syllablePatterns: [.onset: [[.feature(earlyAirflow)]]]),
            Phonology(phonemeClasses: ["N": .init(id: "N", predicates: [.nasality(.unspecified)])], phonemes: inventory),
            Phonology(phonemeClasses: ["P": .init(id: "P", predicates: [.phonation(.unspecified)])], phonemes: inventory)
        ]
        try withConfigurationURL { url in
            try profiles.forEach { profile in
                let language = Language(id: "timing", name: "Timing", phonology: profile)
                let configuration = try LanguageConfiguration(languages: [legacy, language])
                try configuration.save(to: url)
                let data = try Data(contentsOf: url)
                let file = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
                XCTAssertEqual(file["schemaVersion"] as? Int, 10)
                let reopened = try LanguageConfiguration.load(from: url)
                XCTAssertEqual(reopened.entries, configuration.entries)
                try reopened.save(to: url)
                XCTAssertEqual(try Data(contentsOf: url), data)
            }
        }
    }

    func testVersionTenIsSelectedByEachNewInventoryValueAlone() throws {
        let stop = Consonant(
            manner: .stop, primaryPlace: .bilabial, additionalPrimaryPlaces: [.velar],
            airstream: .pulmonicEgressive, aspiration: .unaspirated, gestureTiming: [.oralClosure: .throughout]
        )
        let vowel = PhonemeFixture.vowel(id: "x").kind
        let variants = [
            Phoneme(id: "x", kind: .consonant(stop), phonation: .modal, nasality: .oral, quantity: .unmarked),
            Phoneme(id: "x", kind: vowel, phonation: .unspecified, nasality: .oral, quantity: .long),
            Phoneme(id: "x", kind: vowel, phonation: .modal, nasality: .unspecified, quantity: .long)
        ]
        try withConfigurationURL { url in
            try variants.forEach { variant in
                let language = Language(id: "test", name: "Test", phonology: try Phonology(phonemes: [variant.id: variant]))
                try language.save(to: url)
                let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
                XCTAssertEqual(file["schemaVersion"] as? Int, 10)
                XCTAssertEqual(try Language.load(from: url), language)
            }
        }
    }

    func testVersionThreeIdentifiesVarietyTargetAndFieldForDanglingNeighbour() throws {
        let inventory = try JSONEncoder().encode(["n": PhonemeFixture.consonant(id: "n")])
        let unknown = #"{"kind":"neighbour","neighbour":{"direction":"next","domain":"sameSyllable"},"matches":{"kind":"id","value":"missing"}}"#
        let language = #"""
            {"id":"source","name":"Variety","phonology":{"phonemes":\#(String(decoding: inventory, as: UTF8.self)),
             "allophonicRules":{"n":{"rules":[{"conditions":[],"output":{"id":"n"}},
                {"conditions":[{"kind":"inStressedSyllable"},\#(unknown)],"output":{"id":"ŋ"}}]}}}}
            """#
        let file = #"{"schemaVersion":3,"kind":"languages","data":[\#(language)]}"#
        try withConfigurationURL { url in
            try Data(file.utf8).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                    languageID: "source",
                    path: ["data", "0", "phonology", "allophonicRules", "n", "rules", "1", "conditions", "1", "matches", "value"],
                    reason: "unknown neighbour phoneme with id `missing`"
                ))
            }
        }
    }

    func testVersionThreeLocatesDuplicateConditionFieldsInALanguageCollection() throws {
        let inventory = try JSONEncoder().encode(["stop": PhonemeFixture.consonant(id: "stop")])
        let entry = #"""
            {"phonology":{"phonemes":\#(String(decoding: inventory, as: UTF8.self)),"allophonicRules":{"stop":{"rules":[
                {"conditions":[],"output":{"id":"a"}},
                {"conditions":[{"kind":"firstInOnset"},{"kind":"atWordEdge","edge":"end"}],"output":{"id":"p"}}
            ]}}},"id":"first","name":"Variety"}
            """#
        let invalid = entry.replacingOccurrences(of: #""id":"first""#, with: #""id":"second""#)
            .replacingOccurrences(of: #""edge":"end""#, with: #""edge":"end","edge":"start""#)
        let file = #"{"schemaVersion":3,"kind":"languages","data":[\#(entry),\#(invalid)]}"#
        try withConfigurationURL { url in
            try Data(file.utf8).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                    languageID: "second",
                    path: ["data", "1", "phonology", "allophonicRules", "stop", "rules", "1", "conditions", "1", "edge"],
                    reason: "duplicate configuration field `edge`"
                ))
            }
        }
    }

    func testVersionThreeRejectsDuplicateRulesAtTheRepeatedEntry() throws {
        let phonemes = try JSONEncoder().encode(["p": PhonemeFixture.consonant(id: "p")])
        let first = #"{"kind":"firstInOnset"}"#
        let stressed = #"{"kind":"inStressedSyllable"}"#
        let record = #"""
            {"schemaVersion":3,"kind":"language","data":{"id":"a","name":"A","phonology":{
                "phonemes":\#(String(decoding: phonemes, as: UTF8.self)),
                "allophonicRules":{"p":{"rules":[
                    {"conditions":[\#(first),\#(stressed)],"output":{"id":"p"}},
                    {"conditions":[\#(stressed),\#(first)],"output":{"id":"p"}}
                ]}}
            }}}
            """#
        try withConfigurationURL { url in
            try Data(record.utf8).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                    languageID: "a", path: ["data", "phonology", "allophonicRules", "p", "rules", "1"],
                    reason: "duplicate allophonic rule"
                ))
            }
        }
    }

    func testVersionThreeReportsTheLocationOfAnInvalidPhone() throws {
        let inventory = try JSONEncoder().encode(["stop": PhonemeFixture.consonant(id: "stop")])
        let base = ["data", "phonology", "allophonicRules", "stop"]
        let group = #"{"elsewhere":{"id":"b"},"rules":[{"conditions":[],"output":{"id":"p"}}]}"#
        let inputs = [
            (group.replacingOccurrences(of: #""b""#, with: #""[b]""#), base + ["elsewhere", "id"]),
            (group.replacingOccurrences(of: #""p""#, with: #""[p]""#), base + ["rules", "0", "output", "id"])
        ]
        try withConfigurationURL { url in
            try inputs.forEach { rules, path in
                let file = #"""
                    {"schemaVersion":3,"kind":"language","data":{"id":"test","name":"Variety","phonology":{
                        "phonemes":\#(String(decoding: inventory, as: UTF8.self)), "allophonicRules":{"stop":\#(rules)}
                    }}}
                    """#
                try Data(file.utf8).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url)) {
                    XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                        languageID: "test", path: path, reason: Phone.ValidationError.transcriptionDelimiter.localizedDescription
                    ))
                }
            }
        }
    }

    func testVersionThreeRequiresStrictRuleGroups() throws {
        let phonemes = try JSONEncoder().encode(["p": PhonemeFixture.consonant(id: "p")])
        let inventory = String(decoding: phonemes, as: UTF8.self)
        let phone = #"{"id":"p"}"#
        let rule = #"{"conditions":[],"output":\#(phone)}"#
        let invalid = [
            "[]",
            #"{"p":{"rules":[]}}"#,
            #"{"p":{"rules":[],"elsewhere":\#(phone)}}"#,
            #"{"p":{"elsewhere":\#(phone)}}"#,
            #"{"p":{"rules":[\#(rule)],"elsewhere":null}}"#,
            #"{"p":{"rules":[\#(rule)],"unexpected":0}}"#,
            #"{"p":{"rules":[{"conditions":[],"output":\#(phone),"targetPhonemeID":"p"}]}}"#,
            #"{"p":{"rules":[\#(rule)]},"\u0070":{"rules":[\#(rule)]}}"#,
            #"{"absent":{"rules":[\#(rule)]}}"#
        ]
        try withConfigurationURL { url in
            try invalid.forEach { groups in
                let record = #"""
                    {"schemaVersion":3,"kind":"language","data":{"id":"a","name":"A","phonology":{
                        "phonemes":\#(inventory),"allophonicRules":\#(groups)
                    }}}
                    """#
                try Data(record.utf8).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url), groups)
            }
        }
    }

    func testVersionTwoDetectsEscapedDuplicatePhonemeKeysWithinOneInventory() throws {
        let encoded = try JSONEncoder().encode(PhonemeFixture.consonant(id: "p"))
        let phoneme = String(decoding: encoded, as: UTF8.self)
        let literalKey = #""p":\#(phoneme)"#
        let escapedKey = #""\u0070":\#(phoneme)"#

        func language(_ id: String, inventory: String) -> String {
            #"""
            {"id":"\#(id)","name":"Variety","familyName":"","relations":[],
             "phonology":{"allophonicRules":[],"phonemes":{\#(inventory)}}}
            """#
        }

        try withConfigurationURL { url in
            let first = language("one", inventory: literalKey)
            let second = language("two", inventory: escapedKey)
            let valid = #"{"schemaVersion":2,"kind":"languages","data":[\#(first),\#(second)]}"#
            try Data(valid.utf8).write(to: url)
            let loaded = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(loaded.languages.compactMap { $0.phonology.phonemes["p"]?.id }, ["p", "p"])

            let duplicate = language("two", inventory: literalKey + "," + escapedKey)
            let invalid = #"{"schemaVersion":2,"kind":"languages","data":[\#(first),\#(duplicate)]}"#
            try Data(invalid.utf8).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                    languageID: "two", path: ["data", "1", "phonology", "phonemes", "p"], reason: "duplicate phoneme with id `p`"
                ))
            }
        }
    }

    func testVersionTwoMigrationGroupsRulesAndPreservesUnconditionalRules() throws {
        let phonemes = ["p": PhonemeFixture.consonant(id: "p"), "b": PhonemeFixture.consonant(id: "b")]
        let inventory = String(decoding: try JSONEncoder().encode(phonemes), as: UTF8.self)
        let unconditional = #"{"targetPhonemeID":"p","conditions":[],"output":{"id":"p"}}"#
        let aspirated = #"{"targetPhonemeID":"p","conditions":[{"kind":"firstInOnset"}],"output":{"id":"pʰ"}}"#
        let initial = #"{"targetPhonemeID":"p","conditions":[{"kind":"firstInOnset"}],"output":{"id":"p"}}"#
        let otherTarget = #"{"targetPhonemeID":"b","conditions":[],"output":{"id":"p"}}"#
        func record(_ rules: [String]) -> Data {
            Data(#"""
                {"schemaVersion":2,"kind":"language","data":{"id":"a","name":"A","phonology":{
                    "phonemes":\#(inventory),"allophonicRules":[\#(rules.joined(separator: ","))]
                }}}
                """#.utf8)
        }

        try withConfigurationURL { url in
            let rules = [unconditional, aspirated, unconditional, otherTarget, initial]
            try record(rules).write(to: url)
            let language = try Language.load(from: url)
            let groups = language.phonology.allophonicRules
            XCTAssertEqual(Set(groups.keys), ["b", "p"])
            let p = try XCTUnwrap(groups["p"])
            XCTAssertEqual(p.rules.count, 3)
            XCTAssertNil(p.elsewhere)
            XCTAssertEqual(groups["b"]?.rules, [AllophonicRule(conditions: [], output: Phone("p"))])
            let syllable = try Syllable(nucleus: ["b"], onset: ["p"], stress: .unstressed)
            XCTAssertEqual(try language.phonology.realize(syllable).onset, [.ambiguous([Phone("p"), Phone("pʰ")])])

            try language.save(to: url)
            let saved = try Data(contentsOf: url)
            let text = String(decoding: saved, as: UTF8.self)
            XCTAssertFalse(text.contains("targetPhonemeID"))
            XCTAssertFalse(text.contains("elsewhere"))
            try record(Array(rules.reversed())).write(to: url)
            try Language.load(from: url).save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), saved)

            let missing = unconditional.replacingOccurrences(of: #""targetPhonemeID":"p""#, with: #""targetPhonemeID":"absent""#)
            try record([missing]).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                    languageID: "a", path: ["data", "phonology", "allophonicRules", "0", "targetPhonemeID"],
                    reason: "unknown target phoneme with id `absent`"
                ))
            }
            let extraField = unconditional.replacingOccurrences(of: #""conditions""#, with: #""typo":1,"conditions""#)
            try record([extraField]).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url))
        }
    }

    func testVersionTwoRejectsEmptyInventoryAnywhereInCollection() throws {
        let encoded = try JSONEncoder().encode(["p": PhonemeFixture.consonant(id: "p")])
        let populated = String(decoding: encoded, as: UTF8.self)
        let record = #"""
            {"schemaVersion":2,"kind":"languages","data":[
             {"id":"a","name":"A","phonology":{"allophonicRules":[],"phonemes":\#(populated)}},
             {"id":"b","name":"B","phonology":{"allophonicRules":[],"phonemes":{}}}]}
            """#
        try withConfigurationURL { url in
            try Data(record.utf8).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                    languageID: "b", path: ["data", "1", "phonology", "phonemes"],
                    reason: "a phonology must contain at least one phoneme"
                ))
            }
        }
    }

    func testVersionTwoRequiresNestedPhonologyWithBothCollections() throws {
        let encoded = try JSONEncoder().encode(["p": PhonemeFixture.consonant(id: "p")])
        let inventory = String(decoding: encoded, as: UTF8.self)
        let valid = #""phonology":{"allophonicRules":[],"phonemes":\#(inventory)}"#
        let invalid = [
            "",
            #","phonology":{"phonemes":\#(inventory)}"#,
            #","phonology":{"allophonicRules":[]}"#,
            #","phonology":{"allophonicRules":[],"phonemes":[]}"#,
            #","phonemes":[],"# + valid
        ]
        try withConfigurationURL { url in
            try invalid.forEach { fields in
                let record = #"{"schemaVersion":2,"kind":"language","data":{"id":"a","name":"A"\#(fields)}}"#
                try Data(record.utf8).write(to: url)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: url), record)
            }
        }
    }

    private func configurationWithAspiration(_ jsonValue: String?, version: Int, languageID: String = "test") -> Data {
        let field = jsonValue.map { #","aspiration":\#($0)"# } ?? ""
        return Data(#"""
            {"schemaVersion":\#(version),"kind":"language","data":{"id":"\#(languageID)","name":"Variety","phonology":{
                "allophonicRules":{},"phonemes":{"stop":{"id":"stop","phonation":"voiceless","quantity":"unmarked","nasality":"oral",
                "kind":{"consonant":{"manner":"stop","primaryPlaces":["bilabial"],"secondaryArticulations":[],
                "airstream":"pulmonicEgressive"\#(field)}}}}
            }}}
            """#.utf8)
    }

    private func stringID<Value: Identifiable>(of value: Value) -> String where Value.ID == String {
        value.id
    }

    private func withConfigurationURL(_ verify: (URL) throws -> Void) throws {
        let fileManager = FileManager.default
        let directory = fileManager.temporaryDirectory.appendingPathComponent(
            "LingvaKitTests-\(UUID().uuidString)",
            isDirectory: true
        )
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? fileManager.removeItem(at: directory) }
        try verify(directory.appendingPathComponent("configuration.json"))
    }
}
