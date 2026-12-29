import CryptoKit
import Foundation
import LingvaKit
import XCTest

final class Schema25CompatibilityTests: XCTestCase {
    func testMixedCollectionUsesVersion25AndSplitsAtEachFrozenMinimum() throws {
        let fixtures = [
            (name: "phrase-v23", directory: "LegacyConfiguration", variety: "phrase-demo", version: 23),
            (name: "grammar-v24", directory: "LegacyConfiguration", variety: "example-grammar", version: 24),
            (name: "feature-rule-v25", directory: "Schema25", variety: "m05-schema25-fixture", version: 25)
        ]
        let originals = try fixtures.map { fixture in
            let url = try fixtureURL(fixture.name, in: fixture.directory)
            let entry = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first)
            return (entry: entry, bytes: try Data(contentsOf: url))
        }
        try withDirectory { directory in
            let mixedURL = directory.appendingPathComponent("mixed.json")
            try LanguageConfiguration(entries: originals.map(\.entry)).save(to: mixedURL)
            try assertHeader(Data(contentsOf: mixedURL), kind: "languages", version: 25)
            let mixed = try LanguageConfiguration.load(from: mixedURL)
            XCTAssertEqual(mixed.entries.map(\.language.id), fixtures.map(\.variety))
            XCTAssertEqual(mixed.entries, originals.map(\.entry))
            try zip(zip(mixed.entries, fixtures), originals).forEach { member, original in
                let (entry, fixture) = member
                let splitURL = directory.appendingPathComponent(fixture.name + ".json")
                try LanguageConfiguration(entries: [entry]).save(to: splitURL)
                let bytes = try Data(contentsOf: splitURL)
                try assertHeader(bytes, kind: "language", version: fixture.version)
                XCTAssertEqual(bytes, original.bytes, fixture.name)
                let reopened = try LanguageConfiguration.load(from: splitURL)
                XCTAssertEqual(reopened.entries, [original.entry], fixture.name)
                if fixture.version == 25 {
                    try assertSavedRule(in: XCTUnwrap(reopened.entries.first))
                }
            }
        }
    }

    func testVersion25FrozenBytesAndRuleSurviveReopening() throws {
        let source = try fixtureURL("feature-rule-v25", in: "Schema25")
        let frozen = try Data(contentsOf: source)
        XCTAssertEqual(
            SHA256.hash(data: frozen).map { String(format: "%02x", $0) }.joined(),
            "c499f098b5aa59bcdf38d11647eafe215e8e22cf69d0544e57d616934d23330d",
            "The bundled v25 bytes must match the captured fixture"
        )
        try assertHeader(frozen, kind: "language", version: 25)
        let original = try LanguageConfiguration.load(from: source)
        XCTAssertEqual(original.entries.map(\.language.id), ["m05-schema25-fixture"])
        try withDirectory { directory in
            let destination = directory.appendingPathComponent("resaved.json")
            try original.save(to: destination)
            XCTAssertEqual(try Data(contentsOf: destination), frozen)
            let reopened = try LanguageConfiguration.load(from: destination)
            XCTAssertEqual(reopened.entries, original.entries)
            try assertSavedRule(in: XCTUnwrap(reopened.entries.first))
            try reopened.save(to: destination)
            XCTAssertEqual(try Data(contentsOf: destination), frozen)
        }
    }
}

private extension Schema25CompatibilityTests {
    struct Header: Decodable {
        let kind: String
        let schemaVersion: Int
    }

    func assertHeader(_ bytes: Data, kind: String, version: Int, file: StaticString = #filePath, line: UInt = #line) throws {
        let header = try JSONDecoder().decode(Header.self, from: bytes)
        XCTAssertEqual(header.kind, kind, file: file, line: line)
        XCTAssertEqual(header.schemaVersion, version, file: file, line: line)
    }

    func assertSavedRule(in entry: LanguageConfiguration.Entry) throws {
        let description = try XCTUnwrap(entry.description)
        let words = try XCTUnwrap(description.words)
        let reading = try XCTUnwrap(description.readings.first)
        let rule = try XCTUnwrap(words.featureRules["require-plural"])
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let selection = try XCTUnwrap(words.grammar.catalogUsage?.selections["number"])
        XCTAssertEqual(selection.shared, number)
        XCTAssertEqual(selection.values.map(\.shared), [number.builtInValue("singular"), number.builtInValue("plural")])
        XCTAssertEqual(rule.require, "number")
        XCTAssertEqual(rule.allowedValues, ["pl"])
        XCTAssertTrue(rule.when.isEmpty)

        let cases: [(word: String, outcome: WordStructure.FeatureCheck.Outcome)] = [("sg", .conflicts), ("pl", .fits)]
        try cases.forEach { row in
            let result = try words.checkFeatures(rule, on: row.word, in: reading)
            XCTAssertEqual(result.outcome, row.outcome, row.word)
            XCTAssertEqual(result.requirement.evidence.form?.feature?.value, .specified(row.word))
            XCTAssertNil(result.requirement.evidence.occurrence.feature)
        }
    }

    func fixtureURL(_ name: String, in directory: String) throws -> URL {
        try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory), name)
    }

    func withDirectory(_ check: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try check(directory)
    }
}
