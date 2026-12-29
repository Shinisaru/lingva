import Foundation
import LingvaKit
import XCTest

final class LegacyConfigurationCompatibilityTests: XCTestCase {
    func testMalformedLegacyFilesReportExactVarietiesAndPaths() throws {
        let cases: [(fixture: String, path: [String], reason: String)] = [
            ("bad-alias", ["data", "description", "writing", "links", "0", "spellingId"], "unknown field"),
            ("bad-clause", ["data", "description", "clauseReadings", "0", "readingID"], "unknown prepared reading"),
            ("bad-duplicate", ["data", "description", "readings", "0", "morphemes", "0", "spans", "0", "wordIndex"],
             "duplicate configuration field"),
            ("bad-null", ["data", "description"], "requires configuration schema version 24"),
            ("bad-older", ["data", "description"], "requires configuration schema version 24"),
            ("bad-owner", ["data", "description", "readings", "0", "words", "0", "lexicalReference", "formID"],
             "form does not belong to the selected entry"),
            ("bad-speech", ["data", "1", "description", "words", "entries", "0", "forms", "0", "phonologicalFormIDs", "0"],
             "unknown phonological form"),
            ("bad-writing", ["data", "1", "description", "writing", "readingIDs", "0"], "unknown prepared reading")
        ]
        try cases.forEach { row in
            let source = try fixtureURL(row.fixture)
            // Load the bundled bytes directly so the escaped duplicate key reaches the versioned decoder.
            XCTAssertThrowsError(try LanguageConfiguration.load(from: source), row.fixture) { error in
                switch error {
                case let LanguageConfigurationError.invalidField(languageID, path, reason):
                    XCTAssertEqual(languageID, "example-grammar", row.fixture)
                    XCTAssertEqual(path, row.path, row.fixture)
                    XCTAssertTrue(reason.contains(row.reason), "\(row.fixture): \(reason)")
                default:
                    XCTFail("\(row.fixture): expected invalidField, got \(error)")
                }
            }
        }
    }

    func testMixedFileUsesVersion24AndSplitsAtEachEntryMinimum() throws {
        let singles = [
            (fixture: "phrase-v23", languageID: "phrase-demo", version: 23),
            (fixture: "grammar-v24", languageID: "example-grammar", version: 24)
        ]
        try withTemporaryDirectory { directory in
            let mixed = try stableRoundTrip("mixed-v24", version: 24, kind: "languages", in: directory)
            XCTAssertEqual(mixed.entries.map(\.language.id), singles.map(\.languageID))
            try zip(mixed.entries, singles).forEach { entry, single in
                let split = try LanguageConfiguration(entries: [entry])
                let expected = try fixtureURL(single.fixture)
                let destination = directory.appendingPathComponent(single.fixture + "-split.json")
                try assertSave(split, to: destination, matches: Data(contentsOf: expected), version: single.version, kind: "language")
                XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [entry], single.fixture)
                XCTAssertEqual(try LanguageConfiguration.load(from: expected).entries, [entry], single.fixture)
            }
        }
    }

    func testVersion23PhraseFileRoundTripsByteForByte() throws {
        try withTemporaryDirectory { directory in
            let configuration = try stableRoundTrip("phrase-v23", version: 23, kind: "language", in: directory)
            XCTAssertEqual(configuration.entries.count, 1)
            let entry = try XCTUnwrap(configuration.entries.first)
            XCTAssertEqual(entry.language.id, "phrase-demo")
            XCTAssertNil(entry.description)
            let phrase = try PhonologicalPhrase(id: "legacy-move", forms: ["at", "vowel"], boundaries: [.word])
            let trace = try entry.language.trace(phrase: phrase)
            XCTAssertEqual(trace.syllables.first?.first?.coda, [])
            XCTAssertEqual(trace.syllables.dropFirst().first?.first?.onset, [.realized(Phone("t"))])
            XCTAssertEqual(trace.connectedSpeechAlignment?.origins.dropFirst().first?.first,
                           .wordOutput(.init(word: 0, segment: 1)))
        }
    }

    func testVersion24DescriptionRoundTripsByteForByte() throws {
        try withTemporaryDirectory { directory in
            let configuration = try stableRoundTrip("grammar-v24", version: 24, kind: "language", in: directory)
            XCTAssertEqual(configuration.entries.count, 1)
            let entry = try XCTUnwrap(configuration.entries.first)
            XCTAssertEqual(entry.language.id, "example-grammar")
            let description = try XCTUnwrap(entry.description)
            let words = try XCTUnwrap(description.words)
            let reading = try XCTUnwrap(description.readings.first)
            let clause = try XCTUnwrap(description.clauseReadings.first)
            let clauses = try XCTUnwrap(description.clauses)
            let writing = try XCTUnwrap(description.writing)
            XCTAssertEqual(reading.id, "cats-arrive")
            XCTAssertEqual(reading.words.first?.lexicalReference?.formID, "exceptional-plural")
            XCTAssertEqual(reading.words.first?.features["number"], .init(value: .specified("plural"), realization: .morpheme("cats-plural")))
            XCTAssertEqual(reading.words.dropFirst().first?.features["number"]?.realization, .zero)
            XCTAssertEqual(clause.grammarReading, reading)
            let agreement = try clauses.checkAgreement(in: clause, clauseID: "arrival-clause")
            XCTAssertEqual(agreement.outcome, .fits)
            XCTAssertEqual(agreement.source, .argument("subject-argument"))
            XCTAssertEqual(agreement.expected, ["number": "plural"])
            let projection = try words.project(reading, in: entry.language)
            XCTAssertEqual(projection.analysis.phrase.forms, ["sta", "ma"])
            let links = writing.links(toReadingID: reading.id)
            XCTAssertEqual(links.map(\.spellingID), ["sta-ma"])
            XCTAssertEqual(links.first?.spokenFormIDs, ["sta", "ma"])
        }
    }
}

private extension LegacyConfigurationCompatibilityTests {
    struct Header: Decodable {
        let kind: String
        let schemaVersion: Int
    }

    func assertSave(
        _ configuration: LanguageConfiguration, to destination: URL, matches frozenBytes: Data, version: Int, kind: String
    ) throws {
        try configuration.save(to: destination)
        let saved = try Data(contentsOf: destination)
        let header = try JSONDecoder().decode(Header.self, from: saved)
        XCTAssertEqual(header.schemaVersion, version, destination.lastPathComponent)
        XCTAssertEqual(header.kind, kind, destination.lastPathComponent)
        XCTAssertEqual(saved, frozenBytes, destination.lastPathComponent)
    }

    func fixtureURL(_ name: String) throws -> URL {
        // Original B02 files captured at 548b106 and copied without JSON re-encoding.
        try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "LegacyConfiguration"), name)
    }

    func stableRoundTrip(_ fixture: String, version: Int, kind: String, in directory: URL) throws -> LanguageConfiguration {
        let source = try fixtureURL(fixture)
        let frozen = try Data(contentsOf: source)
        let loaded = try LanguageConfiguration.load(from: source)
        let destination = directory.appendingPathComponent(fixture + "-resaved.json")
        try assertSave(loaded, to: destination, matches: frozen, version: version, kind: kind)
        let reopened = try LanguageConfiguration.load(from: destination)
        XCTAssertEqual(reopened.entries, loaded.entries, fixture)
        try assertSave(reopened, to: destination, matches: frozen, version: version, kind: kind)
        return reopened
    }

    func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try body(directory)
    }
}
