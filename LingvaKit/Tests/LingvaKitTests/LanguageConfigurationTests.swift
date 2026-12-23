import Foundation
import LingvaKit
import XCTest

final class LanguageConfigurationTests: XCTestCase {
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
            XCTAssertEqual(file["schemaVersion"] as? Int, 2)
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

    func testLoadingRejectsDuplicatePhonemeIDs() throws {
        let phonemes = [PhonemeFixture.consonant(id: "42"), PhonemeFixture.vowel(id: "42")]
        let encoded = try JSONEncoder().encode(phonemes)
        try withConfigurationURL { url in
            try Data("""
                {
                  "schemaVersion": 1,
                  "kind": "language",
                  "data": { "id": "a", "name": "A", "phonemes": \(String(decoding: encoded, as: UTF8.self)) }
                }
                """.utf8).write(to: url)

            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .duplicatePhoneme(id: "42"))
                XCTAssertEqual(error.localizedDescription, "duplicate phoneme with id `42`")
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
                .neighbour(previous, matches: .consonantManner(.stop)),
                .neighbour(previous, matches: .id("stop")),
                .neighbour(previous, matches: .nasality(.oral))
            ],
            output: Phone("p"),
            targetPhonemeID: "stop"
        )

        try withConfigurationURL { url in
            try Data(record.utf8).write(to: url)
            let loaded = try Language.load(from: url)
            XCTAssertEqual(loaded.phonology.allophonicRules, [expected])

            try loaded.save(to: url)
            let canonical = try Data(contentsOf: url)
            XCTAssertFalse(String(decoding: canonical, as: UTF8.self).contains("immediatelyAfterInSameOnset"))
            let reloaded = try Language.load(from: url)
            XCTAssertEqual(reloaded.phonology.allophonicRules, [expected])
            try reloaded.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), canonical)

            let missingID = #"{"kind":"neighbour","neighbour":\#(selector),"matches":{"kind":"id","value":"absent"}}"#
            let invalid = record.replacingOccurrences(
                of: #"{"kind":"immediatelyAfterInSameOnset","phonemeID":"stop"}"#, with: missingID
            )
            try Data(invalid.utf8).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .unknownRulePhoneme(id: "absent"))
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
            for fields in ["", #","phonemes":[]"#] {
                let record = #"{"schemaVersion":1,"kind":"language","data":{"id":"a","name":"A"\#(fields)}}"#
                try Data(record.utf8).write(to: url)
                XCTAssertThrowsError(try Language.load(from: url)) { error in
                    XCTAssertEqual(error as? LanguageConfigurationError, .emptyPhonemeInventory)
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
        let language = try Language(
            id: "variety:01",
            name: "Élan",
            phonology: Phonology(allophonicRules: [
                AllophonicRule(conditions: [.firstInOnset], output: Phone("k͡p"), targetPhonemeID: "42")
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
            XCTAssertEqual(file["schemaVersion"] as? Int, 2)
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

            let duplicate = language("one", inventory: literalKey + "," + escapedKey)
            let invalid = #"{"schemaVersion":2,"kind":"language","data":\#(duplicate)}"#
            try Data(invalid.utf8).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .duplicatePhoneme(id: "p"))
            }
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
                XCTAssertEqual(error as? LanguageConfigurationError, .emptyPhonemeInventory)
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
            for fields in invalid {
                let record = #"{"schemaVersion":2,"kind":"language","data":{"id":"a","name":"A"\#(fields)}}"#
                try Data(record.utf8).write(to: url)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: url), record)
            }
        }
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
