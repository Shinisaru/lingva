import Foundation
import LingvaKit
import XCTest

final class PayloadIntegerValidationTests: XCTestCase {
    func testDuplicateAndVersionDiagnosticsPrecedePayloadPrecisionErrors() throws {
        try Schema26TestDocument.withDirectory { directory in
            let control = directory.appendingPathComponent("control.json")
            let input = directory.appendingPathComponent("input.json")
            let document = try XCTUnwrap(documents(writingTo: control).last)
            let field = try XCTUnwrap(Self.fields.first { $0.owner == "example-grammar" && $0.path.last == "wordIndex" })
            let path = try XCTUnwrap(fieldPath(field, in: document))
            let lossy = try replacing(path, with: "1.000000000000000000000001", in: document.object)
            let entryID = #""id":"example-grammar""#
            XCTAssertEqual(lossy.components(separatedBy: entryID).count, 2)
            let duplicate = lossy.replacingOccurrences(of: entryID, with: #""id":"example-grammar","i\u0064":"example-grammar""#)
            try Data(duplicate.utf8).write(to: input)
            Schema26TestDocument.assertInvalid(input, owner: field.owner, path: Array(path.prefix(2)) + ["id"],
                                               reason: "duplicate configuration field `id`")

            let malformedDuplicate = try replacing(path, with: #"1,"wordIndex":+1"#, in: document.object)
            try Data(malformedDuplicate.utf8).write(to: input)
            Schema26TestDocument.assertInvalid(input, owner: field.owner, path: path,
                                               reason: "duplicate configuration field `wordIndex`")

            let header = #""schemaVersion":33"#
            XCTAssertEqual(duplicate.components(separatedBy: header).count, 2)
            try Data(duplicate.replacingOccurrences(of: header, with: #""schemaVersion":34"#).utf8).write(to: input)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: input)) { error in
                XCTAssertEqual(error as? LanguageConfigurationError, .unsupportedVersion(34))
            }

            try Data(lossy.replacingOccurrences(of: header, with: #""schemaVersion":33.0"#).utf8).write(to: input)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: input)) { error in
                switch error {
                case let LanguageConfigurationError.invalidField(owner, actualPath, reason):
                    XCTAssertNil(owner)
                    XCTAssertEqual(actualPath, ["schemaVersion"])
                    XCTAssertTrue(reason.contains("schemaVersion must be an integer token"))
                default:
                    XCTFail("Expected strict schema version diagnostic, got \(error)")
                }
            }
        }
    }

    func testEscapedPayloadFieldsAndNumericMapKeysKeepTheirOriginalPaths() throws {
        try Schema26TestDocument.withDirectory { directory in
            let control = directory.appendingPathComponent("control.json")
            let input = directory.appendingPathComponent("input.json")
            let document = try XCTUnwrap(documents(writingTo: control).last)
            let field = try XCTUnwrap(Self.fields.first { $0.path.last == "wordIndex" })
            let path = try XCTUnwrap(fieldPath(field, in: document))
            let damaged = try replacing(path, with: "1.000000000000000000000001", in: document.object)
                .replacingOccurrences(of: #""wordIndex""#, with: #""word\u0049ndex""#)
            try assertInvalid(damaged, at: input, owner: field.owner, path: path, reason: .fraction)

            let vowel = PhonemeFixture.vowel(id: "007")
            let phonology = try Phonology(phonemes: [vowel.id: vowel],
                                         moraicAnalysis: .init(nucleusMoras: [vowel.id: .one], moraicCodas: []))
            let language = Language(id: "numeric-key-owner", name: "Literal numeric phoneme key", phonology: phonology)
            let configuration = try LanguageConfiguration(languages: [language])
            try configuration.save(to: control)
            let canonical = try Data(contentsOf: control)
            let object = try Schema26TestDocument.object(from: canonical)
            let mapPath = ["data", "phonology", "moraicAnalysis", "nucleusMoras", vowel.id]
            let variants: [(String, InvalidPayloadReason)] = [
                ("1.000000000000000000000001", .fraction),
                ("9223372036854775808", .overflow),
                ("1e+", .malformed)
            ]
            try variants.forEach { token, reason in
                let raw = try replacing(mapPath, with: token, in: object)
                    .replacingOccurrences(of: #""007""#, with: #""0\u00307""#)
                try assertInvalid(raw, at: input, owner: language.id, path: mapPath, reason: reason)
            }

            let exact = try replacing(mapPath, with: "100e-2", in: object)
                .replacingOccurrences(of: #""007""#, with: #""0\u00307""#)
            try Data(exact.utf8).write(to: input)
            let restored = try LanguageConfiguration.load(from: input)
            XCTAssertEqual(restored.languages, [language])
            try restored.save(to: input)
            XCTAssertEqual(try Data(contentsOf: input), canonical)
        }
    }

    func testExactIntegralDecimalsAndExponentsResaveCanonicalBytes() throws {
        try Schema26TestDocument.withDirectory { directory in
            let control = directory.appendingPathComponent("control.json")
            let input = directory.appendingPathComponent("input.json")
            let output = directory.appendingPathComponent("output.json")
            try documents(writingTo: control).forEach { document in
                try Self.fields.forEach { field in
                    guard let path = fieldPath(field, in: document) else { return }
                    let equivalent = [
                        "\(field.value).000000000000000000000000", "\(field.value)e+0", "\(field.value * 100)E-2"
                    ] + (field.value == 0 ? ["-0.0"] : [])
                    try equivalent.forEach { token in
                        try Data(replacing(path, with: token, in: document.object).utf8).write(to: input)
                        let loaded = try LanguageConfiguration.load(from: input)
                        XCTAssertEqual(loaded.entries, document.entries)
                        try loaded.save(to: output)
                        XCTAssertEqual(try Data(contentsOf: output), document.canonical,
                                       "\(path.joined(separator: "/")) = \(token)")
                    }
                }
            }
        }
    }

    func testInactiveTaggedFieldsKeepTheirStructuralDiagnostic() throws {
        let fixture = try XCTUnwrap(Bundle.module.url(forResource: "phrase-v23", withExtension: "json", subdirectory: "LegacyConfiguration"))
        let object = try Schema26TestDocument.object(from: Data(contentsOf: fixture))
        let path = ["data", "phonology", "primaryStressRule"]
        let damaged = try Schema26TestDocument.replacing(path, with: ["kind": "initial", "offset": 0.5], in: object)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("inactive-offset.json")
            try JSONSerialization.data(withJSONObject: damaged, options: [.sortedKeys]).write(to: url)
            Schema26TestDocument.assertInvalid(url, owner: "phrase-demo", path: path + ["offset"],
                                               reason: "unexpected offset for initial")
        }
    }

    func testInvalidCoordinatesAndCountsIdentifyTheExactEntryAndField() throws {
        try Schema26TestDocument.withDirectory { directory in
            let control = directory.appendingPathComponent("control.json")
            let input = directory.appendingPathComponent("input.json")
            try documents(writingTo: control).forEach { document in
                try Self.fields.forEach { field in
                    guard let path = fieldPath(field, in: document) else { return }
                    let below = field.value == 0 ? "-0.000000000000000000000001" : "\(field.value - 1).999999999999999999999999"
                    let invalid: [([String], InvalidPayloadReason)] = [
                        (["\(field.value).000000000000000000000001", below, "\(field.value).5", "1e-10000"], .fraction),
                        (["9223372036854775808", "-9223372036854775809", "1e10000"], .overflow),
                        (["+\(field.value)", "\(field.value)e+", "\(field.value)."], .malformed)
                    ]
                    try invalid.forEach { tokens, reason in
                        try tokens.forEach { token in
                            let changed = try replacing(path, with: token, in: document.object)
                            try assertInvalid(changed, at: input, owner: field.owner, path: path, reason: reason)
                        }
                    }
                }
            }
        }
    }
}

private extension PayloadIntegerValidationTests {
    struct Document {
        let canonical: Data
        let entries: [LanguageConfiguration.Entry]
        let object: Schema26TestDocument.Object
    }

    enum InvalidPayloadReason: String {
        case fraction = "expected an exact integer payload value"
        case malformed = "malformed integer payload value"
        case overflow = "integer payload value is outside the Int range"
    }

    struct PayloadField {
        let owner: String
        let path: [String]
        let value: Int
    }

    static let fields: [PayloadField] = [
        .init(owner: "phrase-demo", path: ["phonologicalForms", "at", "moraTones", "1", "moraIndex"], value: 1),
        .init(owner: "phrase-demo", path: ["phonologicalForms", "at", "moraTones", "1", "syllableIndex"], value: 0),
        .init(owner: "phrase-demo", path: ["phonologicalForms", "ta", "syllableTones", "0", "syllableIndex"], value: 0),
        .init(owner: "phrase-demo", path: ["phonologicalPhrases", "grouped", "intonation", "0", "anchor", "syllable"], value: 0),
        .init(owner: "phrase-demo", path: ["phonologicalPhrases", "grouped", "intonation", "0", "anchor", "word"], value: 1),
        .init(owner: "phrase-demo", path: ["phonologicalPhrases", "grouped", "intonation", "1", "anchor", "index"], value: 2),
        .init(owner: "phrase-demo", path: ["phonology", "moraicAnalysis", "nucleusMoras", "a"], value: 1),
        .init(owner: "example-grammar", path: ["description", "readings", "0", "morphemes", "0", "spans", "0", "segments", "0"], value: 0),
        .init(owner: "example-grammar", path: ["description", "readings", "0", "morphemes", "0", "spans", "0", "segments", "1"], value: 1),
        .init(owner: "example-grammar", path: ["description", "readings", "0", "morphemes", "2", "spans", "0", "wordIndex"], value: 1)
    ]

    func assertInvalid(_ text: String, at url: URL, owner: String, path: [String], reason: InvalidPayloadReason) throws {
        try Data(text.utf8).write(to: url)
        Schema26TestDocument.assertInvalid(url, owner: owner, path: path, reason: reason.rawValue)
    }

    func documents(writingTo control: URL) throws -> [Document] {
        let entries = try ["phrase-v23", "grammar-v24"].flatMap { name in
            let source = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "LegacyConfiguration"))
            return try LanguageConfiguration.load(from: source).entries
        }
        let selections = entries.map { [$0] } + [entries, Array(entries.reversed())]
        return try selections.flatMap { selection in
            let flat = try LanguageConfiguration(entries: selection)
            let familyName = "Payload test family"
            let named = try selection.map { entry -> LanguageConfiguration.Entry in
                if let description = entry.description {
                    return try .init(language: entry.language, description: description, familyName: familyName)
                }
                return .init(language: entry.language, familyName: familyName)
            }
            let attached = try LanguageConfiguration(entries: named).withFamilyHierarchy(
                families: [.init(id: "root-family", name: "Parent family"),
                           .init(id: "child-family", name: familyName, parentIDs: ["root-family"])],
                legacyGroups: [.init(familyName: familyName, familyID: "child-family")]
            )
            return try [flat, attached].map { configuration in
                try configuration.save(to: control)
                let canonical = try Data(contentsOf: control)
                return Document(canonical: canonical, entries: configuration.entries, object: try Schema26TestDocument.object(from: canonical))
            }
        }
    }

    func fieldPath(_ field: PayloadField, in document: Document) -> [String]? {
        document.entries.firstIndex { $0.language.id == field.owner }.map { index in
            (document.entries.count == 1 ? ["data"] : ["data", String(index)]) + field.path
        }
    }

    func replacing(_ path: [String], with token: String, in object: Schema26TestDocument.Object) throws -> String {
        let marker = "__payload_integer_token__"
        let modified = try Schema26TestDocument.replacing(path, with: marker, in: object)
        let bytes = try JSONSerialization.data(withJSONObject: modified, options: [.sortedKeys])
        return String(decoding: bytes, as: UTF8.self).replacingOccurrences(of: "\"\(marker)\"", with: token)
    }
}
