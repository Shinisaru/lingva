import Foundation
import LingvaKit
import XCTest

final class LanguageConfigurationTests: XCTestCase {
    func testSingleLanguageRoundTripPreservesConfigurationMetadataAndRelations() throws {
        let language = Language(
            id: "variety:01",
            name: "Élan",
            relations: [
                LanguageRelation(kind: .descendsFrom, targetLanguageID: "ancestor:01"),
                LanguageRelation(kind: .dialectOf, targetLanguageID: "variety:02")
            ],
            phonemes: [PhonemeFixture.consonant(id: "42"), PhonemeFixture.vowel(id: "7")]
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
            let stop = try XCTUnwrap(loaded.phonemes["42"])
            let vowel = try XCTUnwrap(loaded.phonemes["7"])
            XCTAssertNil(loaded.phonemes["missing"])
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

            let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
            let file = try XCTUnwrap(object as? [String: Any])
            let payload = try XCTUnwrap(file["data"] as? [String: Any])
            let savedInventory = try XCTUnwrap(payload["phonemes"] as? [[String: Any]])
            XCTAssertEqual(savedInventory.compactMap { $0["id"] as? String }, ["42", "7"])
            XCTAssertEqual(file["kind"] as? String, "language")
            XCTAssertEqual(payload["familyName"] as? String, "Élanic")
        }
    }

    func testCollectionGroupsByFamilyNameAndDiscardsRedundantFamilyIDs() throws {
        try withConfigurationURL { url in
            try Data("""
                {
                  "schemaVersion": 1,
                  "kind": "languages",
                  "data": [
                    {
                      "id": "variety:02",
                      "name": "North Élan",
                      "familyName": "Élanic",
                      "familyID": "Conflicting Family"
                    },
                    { "id": "variety:03", "name": "River", "familyName": "River Family" },
                    { "id": "variety:01", "name": "South Élan", "familyName": "Élanic" },
                    { "id": "variety:04", "name": "Unassigned", "familyID": "ID Only Family" }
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

            let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
            let file = try XCTUnwrap(object as? [String: Any])
            let payloads = try XCTUnwrap(file["data"] as? [[String: Any]])
            XCTAssertTrue(payloads.allSatisfy { $0["familyID"] == nil })

            XCTAssertThrowsError(try Language.load(from: url)) { error in
                XCTAssertEqual(
                    error as? LanguageConfigurationError,
                    .expectedSingleLanguage(actual: 4)
                )
            }
        }
    }

    func testSingleLanguageUsesDefaultsForOmittedFields() throws {
        try withConfigurationURL { url in
            try Data("""
                {
                  "schemaVersion": 1,
                  "kind": "language",
                  "data": { "id": "variety:01", "name": "Unassigned Variety" }
                }
                """.utf8).write(to: url)

            let configuration = try LanguageConfiguration.load(from: url)
            let language = Language(id: "variety:01", name: "Unassigned Variety")

            XCTAssertEqual(configuration.languages, [language])
            XCTAssertEqual(configuration.entries, [LanguageConfiguration.Entry(language: language)])
            XCTAssertEqual(configuration.families, [])
            XCTAssertEqual(try Language.load(from: url), language)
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

    func testSavingAgainPreservesAnExplicitlyEmptyRelationList() throws {
        try withConfigurationURL { url in
            let original = Language(id: "variety:01", name: "Original")
            try original.save(to: url)

            let revised = Language(id: original.id, name: "Revised", relations: [])
            try revised.save(to: url)

            let loaded = try Language.load(from: url)
            XCTAssertEqual(loaded, revised)
            XCTAssertEqual(loaded.relations, [])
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
