import Foundation
import LingvaKit
import XCTest

final class ConfigurationSchemaVersionTests: XCTestCase {
    func testDuplicateKeysRetainPrecedenceAndTheirOwningField() throws {
        let headerPairs = [
            #""schemaVersion":33.0,"schemaVersion":33"#,
            #""schemaVersion":33,"schemaVersion":33.0"#,
            #""schemaVersion":33e0,"schema\u0056ersion":33"#,
            #""schema\u0056ersion":34,"schemaVersion":33"#,
            #""schemaVersion":33,"schema\u0056ersion":34"#
        ]
        let entryFields = #""kind":"languages","data":[{"id":"first"},{"name":"Original","name":"Repeated","id":"second"}]"#
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("duplicates.json")
            try headerPairs.forEach { headers in
                try assertInvalid("{\(headers),\"kind\":\"language\",\"data\":{}}", at: url,
                                  path: ["schemaVersion"], reasonContains: "duplicate configuration field `schemaVersion`")
            }
            try Data("{\"schemaVersion\":34,\(entryFields)}".utf8).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .unsupportedVersion(34))
            }
            try [#""schemaVersion":33.0"#, #""schemaVersion":33"#].forEach { header in
                try ["{\(header),\(entryFields)}", "{\(entryFields),\(header)}"].forEach { document in
                    try assertInvalid(document, at: url, owner: "second", path: ["data", "1", "name"],
                                      reasonContains: "duplicate configuration field `name`")
                }
            }
        }
    }

    func testEscapedReorderedRootVersionIgnoresMisleadingTextAndNestedFields() throws {
        let phonology = try Phonology(phonemes: ["schemaVersion": PhonemeFixture.vowel(id: "schemaVersion")])
        let first = Language(id: "first", name: #"The text "schemaVersion": 33.0 gives no version"#, phonology: phonology)
        let second = Language(id: "second", name: #"A closing brace } and a backslash \ followed by "schemaVersion""#, phonology: phonology)
        let entries = [LanguageConfiguration.Entry(language: first, familyName: "Example"),
                       LanguageConfiguration.Entry(language: second, familyName: "Example")]
        let group = LanguageFamilyHierarchy.LegacyGroup(familyName: "Example", familyID: "base")
        let family = LanguageFamilyHierarchy.Family(id: "base", name: #"A name mentioning "schemaVersion":33e0"#)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("reordered.json")
            let output = directory.appendingPathComponent("resaved.json")
            try [Array(entries.prefix(1)), entries].forEach { selection in
                let flat = try LanguageConfiguration(entries: selection)
                let attached = try flat.withFamilyHierarchy(families: [family], legacyGroups: [group])
                try [(flat, 3), (attached, 33)].forEach { configuration, version in
                    try configuration.save(to: url)
                    let original = try Data(contentsOf: url)
                    let object = try Schema26TestDocument.object(from: original)
                    XCTAssertEqual(object["schemaVersion"] as? Int, version)
                    let payload = try XCTUnwrap(object["data"])
                    let payloadJSON = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
                    let kind = try XCTUnwrap(object["kind"] as? String)
                    let hierarchyJSON = try object["familyHierarchy"].map {
                        String(decoding: try JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys]), as: UTF8.self)
                    }
                    let metadata = hierarchyJSON.map { ",\"familyHierarchy\":\($0)" } ?? ""
                    let escapedKey = #""schema\u0056ersio\u006e""#
                    let prefix = "{\"data\":\(String(decoding: payloadJSON, as: UTF8.self)),\"kind\":\"\(kind)\"\(metadata),\n\t\(escapedKey) : \r\n"
                    try Data("\(prefix)\(version) }".utf8).write(to: url)
                    let reopened = try LanguageConfiguration.load(from: url)
                    XCTAssertEqual(reopened.entries, selection)
                    XCTAssertEqual(reopened.familyHierarchy?.families, configuration.familyHierarchy?.families)
                    try reopened.save(to: output)
                    XCTAssertEqual(try Data(contentsOf: output), original)
                    try assertInvalid("\(prefix)\(version).000000000000000000001 }", at: url,
                                      path: ["schemaVersion"], reasonContains: "schemaVersion must be an integer token")
                }
            }
        }
    }

    func testMalformedRepeatedHeaderSeparatorsKeepTheDocumentDiagnostic() throws {
        let padding = String(repeating: " ", count: 16_384)
        let separators = String(repeating: ":", count: 16_384)
        let document = #"{\#(padding)"schemaVersion"\#(separators)33}"#
        try Schema26TestDocument.withDirectory { directory in
            try assertInvalid(document, at: directory.appendingPathComponent("repeated-separators.json"), path: [])
        }
    }

    func testMalformedRootVersionKeepsItsPathAndOtherJSONFailuresStaySeparate() throws {
        let malformed = ["+33", "033", "-033", "33.", "33e", "33E+", "--33", "3 3", "number", ""]
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("malformed.json")
            try malformed.forEach { token in
                try assertInvalid(versionDocument(token), at: url, path: ["schemaVersion"],
                                  reasonContains: "schemaVersion must be an integer token")
            }
            try assertInvalid(#"{"schemaVersion":33,"kind":"language","data":{"name":"schemaVersion":++33}}"#,
                              at: url, path: [])
            try assertInvalid(#"{"kind":"language","data":{"schemaVersion":33},"comment":"schemaVersion"}"#,
                              at: url, path: ["schemaVersion"], reasonContains: "missing")
        }
    }

    func testNonIntegerVersionValuesAreRejectedAtTheRootKey() throws {
        let nonIntegers = [
            "32.999999999999999999999", "33.000000000000000000001", "33.0", "33.5",
            "33e0", "3.3E+1", "1e400", #""33""#, "true", "false", "null", "[33]", #"{"nested":33}"#
        ]
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("invalid-version.json")
            try nonIntegers.forEach { token in
                try assertInvalid(versionDocument(token), at: url, path: ["schemaVersion"],
                                  reasonContains: "schemaVersion must be an integer token")
            }
        }
    }

    func testUnsupportedIntegerTakesPrecedenceOverEscapedKeyInPayload() throws {
        let payload = #""kind":"language","data":{"\ud800":1}"#
        let version = #""schemaVersion":34"#
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("unsupported-before-payload.json")
            try ["{\(version),\(payload)}", "{\(payload),\(version)}"].forEach { document in
                try Data(document.utf8).write(to: url)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: url), document) { error in
                    XCTAssertEqual(error as? LanguageConfigurationError, .unsupportedVersion(34), document)
                }
            }
        }
    }

    func testUnsupportedIntegersAreDistinctFromOverflow() throws {
        let maxPlusOne = UInt(Int.max) + 1
        let minMinusOne = maxPlusOne + 1
        let unsupported = [("-1", -1), ("0", 0), ("-0", 0), ("34", 34), (String(Int.min), Int.min), (String(Int.max), Int.max)]
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("unsupported.json")
            try unsupported.forEach { token, value in
                try Data(versionDocument(token).utf8).write(to: url)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: url), token) { error in
                    XCTAssertEqual(error as? LanguageConfigurationError, .unsupportedVersion(value), token)
                }
            }
            try [String(maxPlusOne), "-\(minMinusOne)", String(repeating: "9", count: 100)].forEach { token in
                try assertInvalid(versionDocument(token), at: url, path: ["schemaVersion"],
                                  reasonContains: "schemaVersion is outside the integer range")
            }
        }
    }

    func testVersionOneUnicodeInputStillFindsTheExactRootToken() throws {
        let encoded = try JSONEncoder().encode([PhonemeFixture.vowel(id: "a")])
        let inventory = String(decoding: encoded, as: UTF8.self)
        let body = #""data":{"schemaVersion":33.0,"id":"old","name":"旧","phonemes":\#(inventory)},"kind":"language""#
        let key = #""schema\u0056ersion""#
        let encodings: [String.Encoding] = [.utf16LittleEndian, .utf16BigEndian, .utf32LittleEndian, .utf32BigEndian]
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("utf.json")
            try encodings.forEach { encoding in
                let document = "{\(body),\(key):1}"
                try XCTUnwrap(document.data(using: encoding)).write(to: url)
                XCTAssertEqual(try LanguageConfiguration.load(from: url).entries.first?.language.name, "旧")
                let invalid = "{\(body),\(key):1.0}"
                try XCTUnwrap(invalid.data(using: encoding)).write(to: url)
                assertInvalidFile(at: url, path: ["schemaVersion"], reasonContains: "schemaVersion must be an integer token")
            }
        }
    }
}

private extension ConfigurationSchemaVersionTests {
    func assertInvalid(
        _ document: String, at url: URL, owner: String? = nil, path: [String], reasonContains: String = "",
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        try Data(document.utf8).write(to: url)
        assertInvalidFile(at: url, owner: owner, path: path, reasonContains: reasonContains,
                          fixture: document, file: file, line: line)
    }

    func assertInvalidFile(
        at url: URL, owner: String? = nil, path: [String], reasonContains: String,
        fixture: String = "", file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try LanguageConfiguration.load(from: url), fixture, file: file, line: line) { error in
            guard let configurationError = error as? LanguageConfigurationError else {
                return XCTFail("Expected configuration error for \(fixture), got \(error)", file: file, line: line)
            }
            switch configurationError {
            case let .invalidField(actualOwner, actualPath, reason):
                XCTAssertEqual(actualOwner, owner, fixture, file: file, line: line)
                XCTAssertEqual(actualPath, path, fixture, file: file, line: line)
                if !reasonContains.isEmpty {
                    XCTAssertTrue(reason.contains(reasonContains), "\(reason) in \(fixture)", file: file, line: line)
                }
            default:
                XCTFail("Expected invalidField at \(path) for \(fixture), got \(error)", file: file, line: line)
            }
        }
    }

    func versionDocument(_ token: String) -> String {
        "{\"kind\":\"language\",\"data\":{},\"schemaVersion\":\(token)}"
    }
}
