import Foundation
import LingvaKit
import XCTest

final class GrammaticalCatalogRevisionTests: XCTestCase {
    func testRevision1Categories() throws {
        let reference = try loadReference()
        let categories = GrammaticalCatalog.builtIn.categories.map { (CatalogRevisionReference.Key($0.key), $0.value) }

        XCTAssertEqual(GrammaticalCatalog.builtInNamespace, "built-in")
        assertRecords(categories, match: reference.categories, keyedBy: \.key, in: "categories") { actual, expected, path in
            XCTAssertEqual(CatalogRevisionReference.Key(actual.key), expected.key, "\(path)/key")
            assertText(actual.definition, expected.definition, at: "\(path)/definition")
            assertText(actual.label, expected.label, at: "\(path)/label")
            XCTAssertEqual(actual.evidence.map(CatalogRevisionReference.Key.init), expected.evidence, "\(path)/evidence")
        }
    }

    func testRevision1Evidence() throws {
        let reference = try loadReference()
        let evidence = GrammaticalCatalog.builtIn.evidence.map { (CatalogRevisionReference.Key($0.key), $0.value) }

        assertRecords(evidence, match: reference.evidence, keyedBy: \.key, in: "evidence") { actual, expected, path in
            XCTAssertEqual(CatalogRevisionReference.Key(actual.key), expected.key, "\(path)/key")
            assertText(actual.claim, expected.claim, at: "\(path)/claim")
            assertText(actual.language, expected.language, at: "\(path)/language")
            assertText(actual.locator, expected.locator, at: "\(path)/locator")
            assertText(actual.source, expected.source, at: "\(path)/source")
        }
    }

    func testRevision1Values() throws {
        let reference = try loadReference()
        let values = GrammaticalCatalog.builtIn.values.map { (CatalogRevisionReference.ValueKey($0.key), $0.value) }

        assertRecords(values, match: reference.values, keyedBy: \.key, in: "values") { actual, expected, path in
            XCTAssertEqual(CatalogRevisionReference.ValueKey(actual.key), expected.key, "\(path)/key")
            assertText(actual.definition, expected.definition, at: "\(path)/definition")
            assertText(actual.label, expected.label, at: "\(path)/label")
            XCTAssertEqual(actual.evidence.map(CatalogRevisionReference.Key.init), expected.evidence, "\(path)/evidence")
        }
    }
}

private extension GrammaticalCatalogRevisionTests {
    func assertRecords<Key: CustomStringConvertible & Hashable, Actual, Expected>(
        _ actual: [(key: Key, record: Actual)],
        match expected: [Expected],
        keyedBy keyPath: KeyPath<Expected, Key>,
        in section: String,
        file: StaticString = #filePath,
        line: UInt = #line,
        check: (Actual, Expected, String) -> Void
    ) {
        let actualByKey = Dictionary(grouping: actual, by: \.key)
        let actualKeys = Set(actualByKey.keys)
        let expectedKeys = Set(expected.map { $0[keyPath: keyPath] })

        XCTAssertEqual(expectedKeys.count, expected.count, "\(section) reference contains duplicate keys",
                       file: file, line: line)
        XCTAssertEqual(expectedKeys.subtracting(actualKeys).map(\.description).sorted(), [],
                       "\(section) keys missing from the catalog", file: file, line: line)
        XCTAssertEqual(actualKeys.subtracting(expectedKeys).map(\.description).sorted(), [],
                       "\(section) keys absent from the reference", file: file, line: line)

        expected.forEach { record in
            let key = record[keyPath: keyPath]
            let path = "\(section)/\(key)"
            guard let matches = actualByKey[key], let first = matches.first else { return }
            XCTAssertEqual(matches.count, 1, "\(path) must occur once", file: file, line: line)
            check(first.record, record, path)
        }
    }

    func assertText(
        _ actual: String?, _ expected: String?, at path: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        if actual.map({ Array($0.utf8) }) != expected.map({ Array($0.utf8) }) {
            XCTFail("\(path) expected \(String(reflecting: expected)), found \(String(reflecting: actual))",
                    file: file, line: line)
        }
    }

    func loadReference() throws -> CatalogRevisionReference {
        try JSONDecoder().decode(CatalogRevisionReference.self, from: Data(grammaticalCatalogRevision1JSON.utf8))
    }
}

private struct CatalogRevisionReference: Decodable {
    struct Definition<Key: Decodable>: Decodable {
        let definition: String
        let evidence: [CatalogRevisionReference.Key]
        let key: Key
        let label: String?
    }

    struct Evidence: Decodable {
        let claim: String
        let key: Key
        let language: String
        let locator: String?
        let source: String
    }

    struct Key: Decodable, Hashable {
        let id: String
        let namespace: String

        init(_ key: GrammaticalCatalog.CategoryKey) {
            self.id = key.id
            self.namespace = key.namespace
        }

        init(_ key: GrammaticalCatalog.EvidenceKey) {
            self.id = key.id
            self.namespace = key.namespace
        }
    }

    struct ValueKey: Decodable, Hashable {
        let category: Key
        let id: String
        let namespace: String

        init(_ key: GrammaticalCatalog.ValueKey) {
            self.category = .init(key.category)
            self.id = key.id
            self.namespace = key.namespace
        }
    }

    let categories: [Definition<Key>]
    let evidence: [Evidence]
    let values: [Definition<ValueKey>]
}

extension CatalogRevisionReference.Key: CustomStringConvertible {
    var description: String {
        "\(namespace):\(id)"
    }
}

extension CatalogRevisionReference.ValueKey: CustomStringConvertible {
    var description: String {
        "\(category)/\(namespace):\(id)"
    }
}
