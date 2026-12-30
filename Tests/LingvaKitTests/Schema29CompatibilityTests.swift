import Foundation
import LingvaKit
import XCTest

final class Schema29CompatibilityTests: XCTestCase {
    func testBareEntryCodingKeepsTargetsAndLiteralConditions() throws {
        let fixture = try SavedSpellingFixture.read()
        let entry = try fixture.makeEntry(
            conventions: [fixture.convention("use", texts: ["ea"], phonemes: ["ɛ"], conditions: ["verb-form": "participle", "local_role": "reading"])],
            alignments: [
                fixture.directAlignment(linkID: "base", units: [0], segments: 0..<1),
                fixture.readingAlignment(linkID: "mixed", wordID: "second", units: [5], formIndex: 1, segments: 1..<2)
            ]
        )
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        XCTAssertEqual(try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry)), entry)

        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let bytes = try encoder.encode(entry)
        let object = try Schema26TestDocument.object(from: bytes)
        XCTAssertNil(object["schema_version"])
        let description = try XCTUnwrap(object["description"] as? Schema26TestDocument.Object)
        let writing = try XCTUnwrap(description["writing"] as? Schema26TestDocument.Object)
        let stored = try XCTUnwrap(writing["alignments"] as? [Schema26TestDocument.Object])
        let target = try XCTUnwrap(stored[1]["target"] as? [String: String])
        XCTAssertEqual(target, ["kind": "reading", "reading_id": "mixed", "grammatical_word_id": "second"])
        let conventions = try XCTUnwrap(writing["conventions"] as? [Schema26TestDocument.Object])
        XCTAssertEqual(conventions[0]["conditions"] as? [String: String], ["verb-form": "participle", "local_role": "reading"])
        XCTAssertEqual(try decoder.decode(LanguageConfiguration.Entry.self, from: bytes), entry)
    }

    func testCoordinateTokensIdentifyTheExactIndexInSingleAndMixedFiles() throws {
        let earlier = try fixture("phrase-v23", in: "LegacyConfiguration")
        let fixture = try SavedSpellingFixture.read()
        let covered = try coveredEntry(fixture)
        let targets = [
            ["unitPositions", "0"],
            ["target", "spans", "0", "formIndex"],
            ["target", "spans", "0", "segments", "0"],
            ["target", "spans", "0", "segments", "1"]
        ]
        let malformed = [
            ("1.00000000000000000000001", "must be an integer token"),
            ("1.25", "must be an integer token"),
            ("1e0", "must be an integer token"),
            ("1e400", "must be an integer token"),
            ("9223372036854775808", "outside the integer range"),
            ("-9223372036854775809", "outside the integer range")
        ]

        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("control.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            try [false, true].forEach { mixed in
                let entries = mixed ? [earlier.entry, covered] : [covered]
                let bytes = try Schema26TestDocument.save(entries, at: good, version: 29)
                let object = try Schema26TestDocument.object(from: bytes)
                let alignment = (mixed ? ["data", "1"] : ["data"]) + ["description", "writing", "alignments", "1"]
                try targets.forEach { target in
                    let field = alignment + ["groups", "0"] + target
                    let marker = try rawMarker(at: field, in: object)
                    try malformed.forEach { token, reason in
                        try Self.writeToken(token, in: marker, to: damaged)
                        Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: field, reason: reason)
                    }
                }

                let field = alignment + ["groups", "0", "target", "spans", "0", "formIndex"]
                let marker = try rawMarker(at: field, in: object)
                try Self.writeToken(#"1e400,"form\u0049ndex":1"#, in: marker, to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: field, reason: "duplicate configuration field")
                XCTAssertEqual(try Data(contentsOf: good), bytes)
                XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, entries)
            }
        }
    }

    func testMixedDamageReportsTheOwnerAndIndexedAuthoredField() throws {
        let legacy = try fixture("phrase-v23", in: "LegacyConfiguration")
        let reading = try SavedSpellingFixture.read()
        let entry = try coveredEntry(reading)
        let writing = ["data", "1", "description", "writing"]
        let alignment = writing + ["alignments", "1"]
        let group = alignment + ["groups", "0"]
        let span = group + ["target", "spans", "0"]
        let exception = writing + ["conventions", "0", "exceptions", "0"]
        let damage: [([String], Any, String)] = [
            (exception + ["linkID"], "missing", "requires a segmented spelling"),
            (alignment + ["linkID"], "missing", "unknown writing link"),
            (alignment + ["target", "readingID"], "past", "link's registered reading"),
            (alignment + ["target", "grammaticalWordID"], "missing", "unknown word"),
            (span + ["segments"], [2, 1], "increasing order"),
            (span + ["segments"], [1, 4], "within the spoken form"),
            (span + ["formIndex"], 2, "outside the link"),
            (span + ["form_index"], 1, "unknown field"),
            (writing + ["alignments", "0", "target", "readingID"], "base", "direct alignment")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("last-good.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            let bytes = try Schema26TestDocument.save([legacy.entry, entry], at: good, version: 29)
            let object = try Schema26TestDocument.object(from: bytes)
            try damage.forEach { path, value, reason in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: value, in: object), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: reading.language.id, path: path, reason: reason)
            }
            let indexedDamage: [([String], Any, [String], String)] = [
                (alignment + ["target", "grammaticalWordID"], "first", span + ["segments"], "outside the selected grammatical word"),
                (group + ["unitPositions"], [5, 5], group + ["unitPositions", "1"], "already belongs to an alignment group"),
                (group + ["unitPositions"], [7], group + ["unitPositions", "0"], "outside the written unit sequence")
            ]
            try indexedDamage.forEach { path, value, diagnostic, reason in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: value, in: object), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: reading.language.id, path: diagnostic, reason: reason)
            }

            let entries = try XCTUnwrap(object["data"] as? [Schema26TestDocument.Object])
            let description = try XCTUnwrap(entries.last?["description"] as? Schema26TestDocument.Object)
            let record = try XCTUnwrap(description["writing"] as? Schema26TestDocument.Object)
            let alignments = try XCTUnwrap(record["alignments"] as? [Schema26TestDocument.Object])
            let repeated = alignments + [alignments[1]]
            try Schema26TestDocument.write(Schema26TestDocument.replacing(writing + ["alignments"], with: repeated, in: object), to: damaged)
            Schema26TestDocument.assertInvalid(damaged, owner: reading.language.id, path: writing + ["alignments", "2", "target"],
                                               reason: "duplicate alignment")
            XCTAssertThrowsError(try LanguageConfiguration.load(from: damaged).save(to: good))
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, [legacy.entry, entry])
        }
    }

    func testMixedFilesSplitToEachEntryMinimumAndSavedEvidenceAloneNeeds29() throws {
        let earlier = try [
            fixture("phrase-v23", in: "LegacyConfiguration"),
            fixture("grammar-v24", in: "LegacyConfiguration"),
            fixture("feature-rule-v25", in: "Schema25")
        ]
        let morphology = try SavedConstructionFixture(id: "morphology-control", morphology: true)
        let entry26 = try morphology.entry(clauses: morphology.structure(withPatterns: false),
                                           interpretations: [morphology.reading(patternID: nil)])
        let coverage = try SavedSpellingFixture.read()
        let entry27 = try coverage.makeEntry(conventions: [], alignments: [])
        let patterns = try SavedConstructionFixture(id: "pattern-control")
        let entry28 = try patterns.entry(clauses: patterns.structure(), interpretations: [patterns.reading()])
        let plural = try SavedSpellingFixture.plurals()
        let onlyConvention = try plural.makeEntry(
            conventions: [plural.convention("plural", texts: ["s"], phonemes: ["s"])], alignments: []
        )
        let onlyAlignment = try coverage.makeEntry(
            conventions: [], alignments: [coverage.directAlignment(linkID: "base", units: [0], segments: 0..<1)]
        )

        try Schema26TestDocument.withDirectory { directory in
            let authored = try [(entry26, 26), (entry27, 27), (entry28, 28), (onlyConvention, 29)].map { entry, version in
                let path = directory.appendingPathComponent("initial-\(version).json")
                return (entry: entry, bytes: try Schema26TestDocument.save([entry], at: path, version: version), version: version)
            }
            let entries = zip(earlier, [23, 24, 25]).map { (entry: $0.0.entry, bytes: $0.0.bytes, version: $0.1) } + authored
            let mixed = directory.appendingPathComponent("mixed.json")
            let bytes = try Schema26TestDocument.save(entries.map(\.entry), at: mixed, version: 29)
            let reopened = try LanguageConfiguration.load(from: mixed)
            XCTAssertEqual(reopened.entries, entries.map(\.entry))
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: mixed, version: 29), bytes)
            try zip(reopened.entries, entries).enumerated().forEach { index, pair in
                let split = directory.appendingPathComponent("split-\(index).json")
                XCTAssertEqual(try Schema26TestDocument.save([pair.0], at: split, version: pair.1.version), pair.1.bytes)
            }
            let standalone = directory.appendingPathComponent("alignment-only.json")
            _ = try Schema26TestDocument.save([onlyAlignment], at: standalone, version: 29)
            XCTAssertEqual(try LanguageConfiguration.load(from: standalone).entries, [onlyAlignment])
        }
    }

    func testNewFieldsRequireVersion29OnPresenceAndEmptyEvidenceNormalizesAway() throws {
        let fixture = try SavedSpellingFixture.plurals()
        let entry = try fixture.makeEntry(conventions: [], alignments: [])
        let paths = ["alignments", "conventions"].map { ["data", "description", "writing", $0] }
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("control.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            let bytes = try Schema26TestDocument.save([entry], at: good, version: 24)
            let baseline = try Schema26TestDocument.object(from: bytes)
            try (24...29).forEach { version in
                var header = baseline
                header["schemaVersion"] = version
                try paths.forEach { path in
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: NSNull(), in: header), to: damaged)
                    Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: path,
                                                       reason: version == 29 ? "cannot be null" : "requires configuration schema version 29")
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: [] as [Any], in: header), to: damaged)
                    if version == 29 {
                        let reopened = try LanguageConfiguration.load(from: damaged)
                        XCTAssertEqual(reopened.entries, [entry])
                        XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: damaged, version: 24), bytes)
                    } else {
                        Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: path,
                                                           reason: "requires configuration schema version 29")
                    }
                }
            }
        }
    }
}

private extension Schema29CompatibilityTests {
    static func writeToken(_ token: String, in template: String, to url: URL) throws {
        let placeholder = #""__W03_INTEGER__""#
        let range = try XCTUnwrap(template.range(of: placeholder))
        try Data(template.replacingCharacters(in: range, with: token).utf8).write(to: url)
    }

    func coveredEntry(_ fixture: SavedSpellingFixture) throws -> LanguageConfiguration.Entry {
        let alternate = WritingDescription.SpellingConvention.Alternative(unitTexts: ["ea"], target: .segments(["ɛ"]))
        let rule = WritingDescription.SpellingConvention(
            id: "read", languageID: fixture.language.id, systemID: fixture.system.id, entryIDs: ["read"], alternatives: [alternate],
            exceptions: [.init(id: "past", entryID: "read", linkID: "past", alternatives: [alternate])]
        )
        return try fixture.makeEntry(conventions: [rule], alignments: [
            fixture.directAlignment(linkID: "base", units: [0], segments: 0..<1),
            fixture.readingAlignment(linkID: "mixed", wordID: "second", units: [5], formIndex: 1, segments: 1..<2)
        ])
    }

    func fixture(_ name: String, in directory: String) throws -> (entry: LanguageConfiguration.Entry, bytes: Data) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory))
        return (try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first), try Data(contentsOf: url))
    }

    func rawMarker(at path: [String], in object: Schema26TestDocument.Object) throws -> String {
        let template = try Schema26TestDocument.replacing(path, with: "__W03_INTEGER__", in: object)
        return try String(decoding: JSONSerialization.data(withJSONObject: template, options: [.sortedKeys]), as: UTF8.self)
    }
}
