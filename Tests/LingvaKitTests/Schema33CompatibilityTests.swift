import Foundation
import LingvaKit
import XCTest

final class Schema33CompatibilityTests: XCTestCase {
    func testBareLanguageAndEntryKeepTheirOwnCodingAndEarlierMinimum() throws {
        let baseline = try makeConfiguration()
        let attached = try attach(to: baseline)
        let entry = try XCTUnwrap(attached.entries.first)
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        try [false, true].forEach { snakeCase in
            encoder.keyEncodingStrategy = snakeCase ? .convertToSnakeCase : .useDefaultKeys
            decoder.keyDecodingStrategy = snakeCase ? .convertFromSnakeCase : .useDefaultKeys
            let bare = try encoder.encode(entry)
            XCTAssertNil(try Schema26TestDocument.object(from: bare)["familyHierarchy"])
            XCTAssertEqual(try decoder.decode(LanguageConfiguration.Entry.self, from: bare), entry)
            XCTAssertEqual(try decoder.decode(Language.self, from: encoder.encode(entry.language)), entry.language)
        }
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("control.json")
            let previous = try Schema26TestDocument.save(baseline.entries, at: url, version: 3)
            XCTAssertNil(try LanguageConfiguration.load(from: url).familyHierarchy)
            try attached.save(to: url)
            XCTAssertEqual(try Language.load(from: url), entry.language)
            let object = try Schema26TestDocument.object(from: Data(contentsOf: url))
            XCTAssertEqual(object["schemaVersion"] as? Int, 33)
            let data = try XCTUnwrap(object["data"] as? Schema26TestDocument.Object)
            XCTAssertNil(data["familyHierarchy"])
            XCTAssertEqual(try Schema26TestDocument.save(attached.entries, at: url, version: 3), previous)
        }
    }

    func testDeepStoragePreservesOrderedParentsAndIdentifiesTheCycleEdge() throws {
        let baseline = try makeConfiguration(labels: ["Deep"])
        let count = 8_192
        let families = (0..<count).map { index in
            LanguageFamilyHierarchy.Family(id: "f\(index)", name: "Family \(index)",
                                           parentIDs: index + 1 == count ? [] : ["f\(index + 1)"])
        }
        let configuration = try baseline.withFamilyHierarchy(families: families, legacyGroups: [.init(familyName: "Deep", familyID: "f0")])
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("deep.json")
            let copy = directory.appendingPathComponent("copy.json")
            try configuration.save(to: url)
            let original = try Data(contentsOf: url)
            let opened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(opened.familyHierarchy?.ancestors(of: "f0")?.count, count - 1)
            XCTAssertEqual(opened.familyHierarchy?.members(of: "f8191")?.map(\.language.id), ["variety-0"])
            try opened.save(to: copy)
            XCTAssertEqual(try Data(contentsOf: copy), original)
            let edge = ["familyHierarchy", "families", String(count - 1), "parentIDs"]
            let damaged = try Schema26TestDocument.replacing(edge, with: ["f0"], in: Schema26TestDocument.object(from: original))
            try Schema26TestDocument.write(damaged, to: copy)
            assertInvalid(copy, owner: nil, path: edge + ["0"], reason: "parent link closes a family cycle")
        }
    }

    func testFamilyFieldsReportIndexedDiagnosticsAndDuplicateKeys() throws {
        let configuration = try attach(to: makeConfiguration())
        let family = ["familyHierarchy", "families", "0"]
        let parent = ["familyHierarchy", "families", "1", "parentIDs"]
        let association = ["familyHierarchy", "legacyGroups", "1"]
        let cases: [([String], Any?, [String], String)] = [
            (["other"], true, ["other"], "unknown field"),
            (family + ["id"], "", family + ["id"], "empty family ID"),
            (family + ["id"], "leaf", ["familyHierarchy", "families", "1", "id"], "duplicate family ID"),
            (family + ["names"], "Root", family + ["names"], "unknown field"),
            (family + ["name"], nil, family + ["name"], "name"),
            (parent, ["missing"], parent + ["0"], "unknown parent family"),
            (parent, ["leaf"], parent + ["0"], "own parent"),
            (parent, ["root", "root"], parent + ["1"], "duplicate parent family"),
            (association + ["familyID"], "absent", association + ["familyID"], "unknown family"),
            (association + ["familyName"], "Active", association + ["familyName"], "duplicate legacy family label"),
            (association + ["familyName"], "", association + ["familyName"], "empty legacy family label"),
            (association + ["family_id"], "root", association + ["family_id"], "unknown field")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("last-good.json")
            let invalid = directory.appendingPathComponent("invalid.json")
            try configuration.save(to: good)
            let bytes = try Data(contentsOf: good)
            let original = try Schema26TestDocument.object(from: bytes)
            try cases.forEach { path, value, expected, reason in
                let damaged = try Schema26TestDocument.replacing(path, with: value, in: original)
                try Schema26TestDocument.write(damaged, to: invalid)
                assertInvalid(invalid, owner: nil, path: expected, reason: reason)
            }

            try [
                (["familyHierarchy"], #"{},"family\u0048ierarchy":{}"#),
                (family + ["id"], #""root","i\u0064":"root""#),
                (association + ["familyID"], #""root","family\u0049D":"root""#)
            ].forEach { path, replacement in
                let marked = try Schema26TestDocument.replacing(path, with: "__SCHEMA33_MARKER__", in: original)
                let json = String(decoding: try JSONSerialization.data(withJSONObject: marked), as: UTF8.self)
                let range = try XCTUnwrap(json.range(of: #""__SCHEMA33_MARKER__""#))
                try Data(json.replacingCharacters(in: range, with: replacement).utf8).write(to: invalid)
                assertInvalid(invalid, owner: nil, path: path, reason: "duplicate configuration field")
            }
            XCTAssertThrowsError(try LanguageConfiguration.load(from: invalid).save(to: good))
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).familyHierarchy?.families, configuration.familyHierarchy?.families)
        }
    }

    func testMissingAssociationReportsActualOwnerInSingleAndCollectionShapes() throws {
        let single = try attach(to: makeConfiguration())
        let mixed = try attach(to: makeConfiguration(labels: ["", "Active"]))
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("shape.json")
            try single.save(to: url)
            let singleObject = try Schema26TestDocument.object(from: Data(contentsOf: url))
            var arrayOfOne = singleObject
            arrayOfOne["kind"] = "languages"
            arrayOfOne["data"] = [try XCTUnwrap(singleObject["data"])]
            try mixed.save(to: url)
            let mixedObject = try Schema26TestDocument.object(from: Data(contentsOf: url))
            try [(singleObject, ["data"], "variety-0"), (arrayOfOne, ["data", "0"], "variety-0"),
                 (mixedObject, ["data", "1"], "variety-1")].forEach { object, path, owner in
                let uncovered = try Schema26TestDocument.replacing(["familyHierarchy", "legacyGroups", "0", "familyName"],
                                                                   with: "Unused renamed label", in: object)
                try Schema26TestDocument.write(uncovered, to: url)
                assertInvalid(url, owner: owner, path: path + ["familyName"], reason: "no family ID associated")
            }
        }
    }

    func testOlderHeadersRejectMetadataByPresence() throws {
        let attached = try attach(to: makeConfiguration())
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("older.json")
            try attached.save(to: url)
            let document = try Schema26TestDocument.object(from: Data(contentsOf: url))
            let path = ["familyHierarchy"]
            let metadataValues: [Any] = [NSNull(), ["families": [], "legacyGroups": []] as [String: [String]]]
            try (1...32).forEach { version in
                var versioned = document
                versioned["schemaVersion"] = version
                try metadataValues.forEach { metadata in
                    versioned["familyHierarchy"] = metadata
                    try Schema26TestDocument.write(versioned, to: url)
                    assertInvalid(url, owner: nil, path: path, reason: "requires configuration schema version 33")
                }
            }
            try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: NSNull(), in: document), to: url)
            assertInvalid(url, owner: nil, path: path, reason: "")
        }
    }
}

private extension Schema33CompatibilityTests {
    func assertInvalid(_ url: URL, owner: String?, path: [String], reason: String, line: UInt = #line) {
        XCTAssertThrowsError(try LanguageConfiguration.load(from: url), line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actualPath, actualReason):
                XCTAssertEqual(languageID, owner, line: line)
                XCTAssertEqual(actualPath, path, line: line)
                if !reason.isEmpty { XCTAssertTrue(actualReason.contains(reason), actualReason, line: line) }
            default:
                XCTFail("Expected invalidField at \(path), got \(error)", line: line)
            }
        }
    }

    func attach(to configuration: LanguageConfiguration) throws -> LanguageConfiguration {
        try configuration.withFamilyHierarchy(families: [.init(id: "root", name: "Root"), .init(id: "leaf", name: "Leaf", parentIDs: ["root"])],
                                              legacyGroups: [.init(familyName: "Active", familyID: "leaf"),
                                                             .init(familyName: "Unused", familyID: "root")])
    }

    func makeConfiguration(labels: [String] = ["Active"]) throws -> LanguageConfiguration {
        let vowel = PhonemeFixture.vowel(id: "a")
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        return try LanguageConfiguration(entries: labels.enumerated().map { index, label in
            .init(language: Language(id: "variety-\(index)", name: "Variety \(index)", phonology: phonology), familyName: label)
        })
    }
}
