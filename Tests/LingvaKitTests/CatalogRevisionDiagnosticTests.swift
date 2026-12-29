import Foundation
import LingvaKit
import XCTest

final class CatalogRevisionDiagnosticTests: XCTestCase {
    func testDuplicateRevisionInOneEntryTakesPrecedenceAndKeepsVariety() throws {
        let duplicate = try entry("single", revisionFields: #""builtInRevision":1e1000,"builtIn\u0052evision":1e1001"#)
        try withFile(version: 25, entries: [duplicate]) { url in
            assertInvalid(url, variety: "single", path: revisionPath(), reason: "duplicate configuration field")
        }
    }

    func testLaterDuplicateTakesPrecedenceOverEarlierRevisionFailure() throws {
        let first = try entry("earlier", revisionFields: #""builtInRevision":1e1000"#)
        let second = try entry("duplicate", revisionFields: #""builtInRevision":1e1001,"builtIn\u0052evision":1"#)
        try withFile(version: 25, entries: [first, second]) { url in
            assertInvalid(url, variety: "duplicate", path: revisionPath(index: 1), reason: "duplicate configuration field")
        }
    }

    func testMultipleMalformedRevisionsKeepFirstIndexedFieldAndItsVariety() throws {
        let earlier = try entry("valid", revisionFields: #""builtInRevision":1"#)
        let first = try entry("first-bad", revisionFields: #""builtIn\u0052evision":1e1000"#)
        let second = try entry("second-bad", revisionFields: #""builtInRevision":1e1001"#)
        try withFile(version: 25, entries: [earlier, first, second]) { url in
            assertInvalid(url, variety: "first-bad", path: revisionPath(index: 1), reason: "integer token")
        }
        try withFile(version: 25, entries: [second, first, earlier]) { url in
            assertInvalid(url, variety: "second-bad", path: revisionPath(index: 0), reason: "integer token")
        }
    }

    func testUnrelatedOutOfRangeNumberDoesNotHideTheRevisionOwner() throws {
        let malformed = try entry("single", revisionFields: #""builtInRevision":1e1000,"extra":1e1001"#)
        try withFile(version: 25, entries: [malformed]) { url in
            assertInvalid(url, variety: "single", path: revisionPath(), reason: "integer token")
        }
    }

    func testValidRevisionRoundTripsAndEarlierHeadersStillRejectUsage() throws {
        let valid = try entry("valid", revisionFields: #""builtInRevision":1"#)
        try withFile(version: 25, entries: [valid]) { url in
            let first = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(first.entries.first?.language.id, "valid")
            XCTAssertNotNil(first.entries.first?.description?.words?.grammar.catalogUsage)
            try first.save(to: url)
            let bytes = try Data(contentsOf: url)
            let header = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
            XCTAssertEqual(header["schemaVersion"] as? Int, 25)
            let second = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(second.entries, first.entries)
            try second.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
        try withFile(version: 24, entries: [valid]) { url in
            assertInvalid(url, variety: "valid", path: Array(revisionPath().dropLast()), reason: "requires configuration schema version 25")
        }
    }
}

private extension CatalogRevisionDiagnosticTests {
    typealias Object = [String: Any]

    func assertInvalid(_ url: URL, variety: String, path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try LanguageConfiguration.load(from: url), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actualPath, actualReason):
                XCTAssertEqual(languageID, variety, file: file, line: line)
                XCTAssertEqual(actualPath, path, file: file, line: line)
                XCTAssertTrue(actualReason.contains(reason), actualReason, file: file, line: line)
            default:
                XCTFail("Expected invalidField, got \(error)", file: file, line: line)
            }
        }
    }

    func entry(_ id: String, revisionFields: String) throws -> String {
        let fixture = try XCTUnwrap(Bundle.module.url(forResource: "grammar-v24", withExtension: "json", subdirectory: "LegacyConfiguration"))
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: fixture)) as? Object)
        var entry = try XCTUnwrap(file["data"] as? Object)
        var description = try XCTUnwrap(entry["description"] as? Object)
        var words = try XCTUnwrap(description["words"] as? Object)
        var grammar = try XCTUnwrap(words["grammar"] as? Object)
        grammar["catalogUsage"] = "catalog-usage-placeholder"
        words["grammar"] = grammar
        description["words"] = words
        entry["description"] = description
        entry["id"] = id

        // Inject the number tokens after encoding so Foundation cannot round them
        // or collapse the escaped duplicate before the file reader checks them.
        let bytes = try JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys])
        let usage = """
        {\(revisionFields),"extensions":[],"selections":[{"localID":"number","shared":{"namespace":"built-in","id":"number"},"values":[]}]}
        """
        return String(decoding: bytes, as: UTF8.self).replacingOccurrences(of: #""catalog-usage-placeholder""#, with: usage)
    }

    func revisionPath(index: Int? = nil) -> [String] {
        ["data"] + (index.map { [String($0)] } ?? []) + ["description", "words", "grammar", "catalogUsage", "builtInRevision"]
    }

    func withFile(version: Int, entries: [String], _ check: (URL) throws -> Void) throws {
        let kind = entries.count == 1 ? "language" : "languages"
        let data = entries.count == 1 ? entries[0] : "[\(entries.joined(separator: ","))]"
        let json = #"{"schemaVersion":\#(version),"kind":"\#(kind)","data":\#(data)}"#
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("catalog-revision-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(json.utf8).write(to: url)
        try check(url)
    }
}
