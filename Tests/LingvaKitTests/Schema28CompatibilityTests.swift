import Foundation
import LingvaKit
import XCTest

final class Schema28CompatibilityTests: XCTestCase {
    func testBareEntryCodingPreservesStoredConstructions() throws {
        let fixture = try SavedConstructionFixture()
        let entry = try fixture.entry(clauses: fixture.structure(), interpretations: [fixture.reading(mixed: true)])

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        XCTAssertEqual(try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry)), entry)

        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let bytes = try encoder.encode(entry)
        let document = try Schema26TestDocument.object(from: bytes)
        XCTAssertNil(document["schema_version"])
        let description = try XCTUnwrap(document["description"] as? Schema26TestDocument.Object)
        let clauseReadings = try XCTUnwrap(description["clause_readings"] as? [Schema26TestDocument.Object])
        let selected = try XCTUnwrap(clauseReadings.first?["construction_selections"] as? [Schema26TestDocument.Object])
        XCTAssertEqual(selected.first?["pattern_id"] as? String, "forward")
        let reopened = try decoder.decode(LanguageConfiguration.Entry.self, from: bytes)
        XCTAssertEqual(reopened, entry)
        let reopenedReading = try XCTUnwrap(reopened.description?.clauseReadings.first)
        XCTAssertEqual(try fixture.check(reopenedReading, in: reopened).syntax.outcome, .fits)
    }

    func testCardinalitiesRequireExactIntegerTokens() throws {
        let legacy = try frozen("phrase-v23", in: "LegacyConfiguration")
        let fixture = try SavedConstructionFixture()
        let entry = try fixture.entry(clauses: fixture.structure(), interpretations: [fixture.reading()])
        let inputs = [
            ("1.00000000000000000000001", "integer token"),
            ("1e0", "integer token"),
            ("1e400", "integer token"),
            ("9223372036854775808", "integer range")
        ]
        let scopes = [
            ("clausePatterns", "expanded"), ("phrasePatterns", "nominal")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("control.json")
            let target = directory.appendingPathComponent("damaged.json")
            try [false, true].forEach { mixed in
                let entries = mixed ? [legacy.entry, entry] : [entry]
                let bytes = try Schema26TestDocument.save(entries, at: good, version: 28)
                let compact = try compactJSON(Schema26TestDocument.object(from: bytes))
                let clauses = (mixed ? ["data", "1"] : ["data"]) + ["description", "clauses"]
                try scopes.forEach { field, filler in
                    let prefix = #""allowedFillers":[{"id":"\#(filler)","kind":"phrase"}],"cardinality":{"maximum":1,"minimum":1"#
                    let range = try XCTUnwrap(compact.range(of: prefix))
                    let path = clauses + [field, "0", "slots", "0", "cardinality"]
                    try inputs.forEach { token, reason in
                        let min = compact.replacingCharacters(in: range, with: String(prefix.dropLast()) + token)
                        try Data(min.utf8).write(to: target)
                        Schema26TestDocument.assertInvalid(target, owner: fixture.language.id, path: path + ["minimum"], reason: reason)

                        let changed = prefix.replacingOccurrences(of: #""maximum":1"#, with: #""maximum":\#(token)"#)
                        let max = compact.replacingCharacters(in: range, with: changed)
                        try Data(max.utf8).write(to: target)
                        Schema26TestDocument.assertInvalid(target, owner: fixture.language.id, path: path + ["maximum"], reason: reason)
                    }
                }
                XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, entries)
                XCTAssertEqual(try Data(contentsOf: good), bytes)
            }
        }
    }

    func testMixedCollectionsSplitAtEveryVersionMinimum() throws {
        let frozenInputs = try [
            frozen("phrase-v23", in: "LegacyConfiguration"),
            frozen("grammar-v24", in: "LegacyConfiguration"),
            frozen("feature-rule-v25", in: "Schema25")
        ]
        let morphology = try SavedConstructionFixture(id: "morphology-control", morphology: true)
        let entry26 = try morphology.entry(clauses: morphology.structure(withPatterns: false),
                                           interpretations: [morphology.reading(patternID: nil)])
        let coverage = try SavedConstructionFixture(id: "coverage-control")
        let entry27 = try coverage.entry(clauses: coverage.structure(withPatterns: false),
                                         interpretations: [coverage.reading(mixed: true, patternID: nil)])
        let patterns = try SavedConstructionFixture(id: "patterns-only")
        let entry28 = try patterns.entry(clauses: patterns.structure(), interpretations: [patterns.reading(patternID: nil)])
        let active = try SavedConstructionFixture(id: "patterns-and-selection")
        let selected28 = try active.entry(clauses: active.structure(), interpretations: [active.reading()])

        try Schema26TestDocument.withDirectory { directory in
            let stored = [(entry26, 26), (entry27, 27), (entry28, 28), (selected28, 28)]
            let authored = try stored.enumerated().map { index, row in
                let url = directory.appendingPathComponent("original-\(index).json")
                return (entry: row.0, bytes: try Schema26TestDocument.save([row.0], at: url, version: row.1), version: row.1)
            }
            let original = zip(frozenInputs, [23, 24, 25]).map {
                (entry: $0.0.entry, bytes: $0.0.bytes, version: $0.1)
            } + authored
            let mixed = directory.appendingPathComponent("mixed.json")
            let bytes = try Schema26TestDocument.save(original.map(\.entry), at: mixed, version: 28)
            let reopened = try LanguageConfiguration.load(from: mixed)
            XCTAssertEqual(reopened.entries, original.map(\.entry))
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: mixed, version: 28), bytes)
            try zip(reopened.entries, original).enumerated().forEach { index, row in
                let split = directory.appendingPathComponent("split-\(index).json")
                XCTAssertEqual(try Schema26TestDocument.save([row.0], at: split, version: row.1.version), row.1.bytes)
                XCTAssertEqual(try LanguageConfiguration.load(from: split).entries, [row.0])
            }
        }
    }

    func testMixedDamageReportsTheOwnerAndTheExactIndexedField() throws {
        let legacy = try frozen("phrase-v23", in: "LegacyConfiguration")
        let fixture = try SavedConstructionFixture()
        let readings = try [fixture.reading(), fixture.reading(patternID: "reverse")]
        let entry = try fixture.entry(clauses: fixture.structure(), interpretations: readings)
        let root = ["data", "1", "description"]
        let pattern = root + ["clauses", "clausePatterns", "1"]
        let interpretations = root + ["clauseReadings", "1", "constructionSelections"]
        let selection = interpretations + ["0"]
        let assignment = selection + ["assignment"]
        let inner = assignment + ["phraseAssignments", "1"]
        let mutations: [([String], Any?, String)] = [
            (pattern + ["id"], "forward", "duplicate ID"),
            (pattern + ["agreementConstructionID"], "foreign-agreement", "unknown agreement construction"),
            (pattern + ["orderAlternatives", "0", "constraints", "0", "laterSlotID"], "foreign-slot", "unknown slot"),
            (selection + ["patternID"], "foreign-pattern", "unknown clause pattern"),
            (assignment + ["clauseID"], "foreign-clause", "unknown clause"),
            (inner + ["patternID"], "foreign-nominal", "unknown phrase pattern"),
            (inner + ["slots", "0", "slotID"], "foreign-head", "unknown slot"),
            (inner + ["slots", "0", "occurrences", "0", "cover"], true, "unknown field"),
            (inner + ["pattern_id"], "nominal", "unknown field")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("last-good.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            let bytes = try Schema26TestDocument.save([legacy.entry, entry], at: good, version: 28)
            let object = try Schema26TestDocument.object(from: bytes)
            try mutations.forEach { path, value, reason in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: value, in: object), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: path, reason: reason)
            }

            let stored = try selections(in: object, interpretation: 1)
            let duplicate = try XCTUnwrap(stored.first)
            try Schema26TestDocument.write(
                Schema26TestDocument.replacing(interpretations, with: [duplicate, duplicate], in: object), to: damaged
            )
            Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id,
                                               path: interpretations + ["1", "assignment", "clauseID"], reason: "duplicate pattern selection")

            let compact = try compactJSON(object)
            let original = #""patternID":"nominal","phraseID":"nominal""#
            let range = try XCTUnwrap(compact.range(of: original, options: .backwards))
            let repeated = #""patternID":"nominal","pattern\u0049D":"nominal","phraseID":"nominal""#
            try Data(compact.replacingCharacters(in: range, with: repeated).utf8).write(to: damaged)
            Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: inner + ["patternID"],
                                               reason: "duplicate configuration field")
            XCTAssertThrowsError(try LanguageConfiguration.load(from: damaged).save(to: good))
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, [legacy.entry, entry])
        }
    }

    func testNewFieldsRequireVersion28EvenWhenNullOrEmpty() throws {
        let fixture = try SavedConstructionFixture()
        let control = try fixture.entry(clauses: fixture.structure(withPatterns: false),
                                        interpretations: [fixture.reading(patternID: nil)])
        let root = ["data", "description"]
        let paths = [
            root + ["clauses", "clausePatterns"],
            root + ["clauses", "phrasePatterns"],
            root + ["clauseReadings", "0", "constructionSelections"]
        ]
        try Schema26TestDocument.withDirectory { directory in
            let source = directory.appendingPathComponent("old.json")
            let target = directory.appendingPathComponent("new.json")
            let bytes = try Schema26TestDocument.save([control], at: source, version: 24)
            let baseline = try Schema26TestDocument.object(from: bytes)
            try [24, 25, 26, 27, 28].forEach { version in
                var header = baseline
                header["schemaVersion"] = version
                try paths.forEach { path in
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: NSNull(), in: header), to: target)
                    let reason = version < 28 ? "requires configuration schema version 28" : "cannot be null"
                    Schema26TestDocument.assertInvalid(target, owner: fixture.language.id, path: path, reason: reason)
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: [] as [Any], in: header), to: target)
                    if version < 28 {
                        Schema26TestDocument.assertInvalid(target, owner: fixture.language.id, path: path, reason: reason)
                    } else {
                        let reopened = try LanguageConfiguration.load(from: target)
                        XCTAssertEqual(reopened.entries, [control])
                        XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: target, version: 24), bytes)
                    }
                }
            }
        }
    }
}

private extension Schema28CompatibilityTests {
    func compactJSON(_ object: Schema26TestDocument.Object) throws -> String {
        try String(decoding: JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
    }

    func frozen(_ name: String, in directory: String) throws -> (entry: LanguageConfiguration.Entry, bytes: Data) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory), name)
        return (try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first), try Data(contentsOf: url))
    }

    func selections(in object: Schema26TestDocument.Object, interpretation: Int) throws -> [Schema26TestDocument.Object] {
        let entries = try XCTUnwrap(object["data"] as? [Schema26TestDocument.Object])
        let description = try XCTUnwrap(entries.last?["description"] as? Schema26TestDocument.Object)
        let readings = try XCTUnwrap(description["clauseReadings"] as? [Schema26TestDocument.Object])
        return try XCTUnwrap(readings[interpretation]["constructionSelections"] as? [Schema26TestDocument.Object])
    }
}
