import Foundation
import LingvaKit
import XCTest

final class Schema30CompatibilityTests: XCTestCase {
    func testBareEntryCodingKeepsBothPredicateKindsAndLocalSelections() throws {
        let fixture = try SavedMeaningFixture()
        let expression = try fixture.givingUp(mixed: true)
        let wordReading = try fixture.opening(passive: true, actor: .unlinked)
        let entry = try fixture.makeEntry([expression.reading, wordReading],
                                          wholeForms: [expression.reading.grammarReading.id: expression.claims])
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        XCTAssertEqual(try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry)), entry)

        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let snakeBytes = try encoder.encode(entry)
        let object = try Schema26TestDocument.object(from: snakeBytes)
        XCTAssertNil(object["schema_version"])
        let description = try XCTUnwrap(object["description"] as? Schema26TestDocument.Object)
        let interpretations = try XCTUnwrap(description["clause_readings"] as? [Schema26TestDocument.Object])
        let predicates = try interpretations.map { reading in
            let rows = try XCTUnwrap(reading["event_bindings"] as? [Schema26TestDocument.Object])
            return try XCTUnwrap(rows.first?["predicate"] as? [String: String])
        }
        XCTAssertEqual(predicates, [
            ["kind": "expression", "use_id": "use"], ["kind": "word", "sense_id": "unfasten", "word_id": "opened"]
        ])
        XCTAssertEqual(try decoder.decode(LanguageConfiguration.Entry.self, from: snakeBytes), entry)
    }

    func testLegacyResolverAndFactoryReferencesKeepTheirExplicitSelections() throws {
        let fixture = try SavedMeaningFixture()
        let sample = try fixture.givingUp()
        let reading = sample.reading
        let declarations = fixture.clauses.expressions
        let makeStructure = ClauseStructure.withPatterns(words:relationIDs:roleIDs:constructions:phrasePatterns:clausePatterns:)
        let makeInterpretation = ClauseReading.withConstructionSelections(grammarReading:clauses:phrases:events:participants:wordOrder:constructionSelections:)
        let bare = try makeStructure(fixture.clauses.words, fixture.clauses.relationIDs, fixture.clauses.roleIDs,
                                     fixture.clauses.constructions, fixture.clauses.phrasePatterns, fixture.clauses.clausePatterns)
        let interpretation = makeInterpretation(reading.grammarReading, reading.clauses, reading.phrases, reading.events,
                                               reading.participants, reading.wordOrder, reading.constructionSelections)
        XCTAssertTrue(bare.expressions.isEmpty)
        XCTAssertTrue(interpretation.expressionUses.isEmpty)
        XCTAssertTrue(interpretation.eventBindings.isEmpty)
        let expressionResolver = fixture.clauses.resolveExpressionUses(_:declarations:in:)
        let eventResolver = fixture.clauses.resolveEventMeanings(_:expressionUses:expressionDeclarations:in:)
        let mixedResolver = fixture.clauses.resolveEventMeaningsWithCoverage(_:expressionUses:expressionDeclarations:in:language:wholeForms:)
        XCTAssertTrue(try expressionResolver([], [], reading).isEmpty)
        XCTAssertTrue(try eventResolver([], [], [], reading).isEmpty)
        XCTAssertTrue(try mixedResolver([], [], [], reading, fixture.language, []).isEmpty)
        XCTAssertEqual(try expressionResolver(reading.expressionUses, declarations, interpretation).map(\.sense.id), ["abandon"])
        XCTAssertEqual(try eventResolver(reading.eventBindings, reading.expressionUses, declarations, interpretation).map(\.event.id), ["giving-up"])
    }

    func testMixedDamageDoesNotResolveReferencesFromANeighboringInterpretation() throws {
        let earlier = try fixture("phrase-v23", in: "LegacyConfiguration")
        let fixture = try SavedMeaningFixture()
        let first = try fixture.givingUp(useID: "neighbor-use", eventID: "neighbor-event").reading
        let second = try fixture.givingUp(senseID: "relinquish").reading
        let entry = try fixture.makeEntry([first, second])
        let root = ["data", "1", "description"]
        let declaration = root + ["clauses", "expressions", "0"]
        let interpretation = root + ["clauseReadings", "1"]
        let use = interpretation + ["expressionUses", "0"]
        let event = interpretation + ["eventBindings", "0"]
        let predicate = event + ["predicate"]
        let damage: [([String], Any, String)] = [
            (declaration + ["senses", "1", "id"], "abandon", "duplicate ID"),
            (declaration + ["components", "1", "entryID"], "missing", "unknown lexical entry"),
            (declaration + ["argumentPositions", "0", "relationID"], "foreign", "unknown grammatical relation"),
            (use + ["senseID"], "transfer", "sense does not belong to selected expression"),
            (use + ["components", "1", "wordID"], "it", "does not select the component"),
            (use + ["arguments", "0", "argumentID"], "other-only", "argument does not belong to selected clause"),
            (use + ["expressionID"], "missing", "unknown expression"),
            (use + ["clauseID"], "outside", "unknown clause"),
            (use + ["sense_id"], "relinquish", "unknown field"),
            (event + ["eventID"], "neighbor-event", "unknown event"),
            (predicate + ["useID"], "neighbor-use", "expression use does not belong"),
            (predicate + ["wordID"], NSNull(), "an expression predicate selects a use by ID"),
            (predicate + ["kind"], "suggested", "invalid")
        ]

        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("last-good.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            let bytes = try Schema26TestDocument.save([earlier.entry, entry], at: good, version: 30)
            let object = try Schema26TestDocument.object(from: bytes)
            try damage.forEach { path, data, reason in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: data, in: object), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: path, reason: reason)
            }

            let wordCases: [(field: String, value: String, reason: String)] = [
                ("wordID", "up", "word is not the event clause's predicate"),
                ("senseID", "abandon", "sense does not belong to the predicate's lexical entry")
            ]
            try wordCases.forEach { row in
                var replacement = ["kind": "word", "wordID": "gave", "senseID": "transfer"]
                replacement[row.field] = row.value
                try Schema26TestDocument.write(Schema26TestDocument.replacing(predicate, with: replacement, in: object), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: predicate + [row.field], reason: row.reason)
            }

            let marker = try Schema26TestDocument.replacing(use + ["senseID"], with: "__E04_SENSE__", in: object)
            let compact = try String(decoding: JSONSerialization.data(withJSONObject: marker, options: [.sortedKeys]), as: UTF8.self)
            let range = try XCTUnwrap(compact.range(of: #""__E04_SENSE__""#))
            let duplicate = compact.replacingCharacters(in: range, with: #""relinquish","sense\u0049D":"abandon""#)
            try Data(duplicate.utf8).write(to: damaged)
            Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: use + ["senseID"], reason: "duplicate configuration field")
            XCTAssertThrowsError(try LanguageConfiguration.load(from: damaged).save(to: good))
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, [earlier.entry, entry])
        }
    }

    func testMixedFilesSplitToEachMinimumAndEitherKindOfMeaningNeeds30() throws {
        let earlier = try [
            fixture("phrase-v23", in: "LegacyConfiguration"),
            fixture("grammar-v24", in: "LegacyConfiguration"),
            fixture("feature-rule-v25", in: "Schema25")
        ]
        let morphology = try SavedConstructionFixture(id: "morphology-control", morphology: true)
        let entry26 = try morphology.entry(clauses: morphology.structure(withPatterns: false),
                                           interpretations: [morphology.reading(patternID: nil)])
        let writingCoverage = try SavedSpellingFixture.read()
        let entry27 = try writingCoverage.makeEntry(conventions: [], alignments: [])
        let patterns = try SavedConstructionFixture(id: "pattern-control")
        let entry28 = try patterns.entry(clauses: patterns.structure(), interpretations: [patterns.reading()])
        let spelling = try SavedSpellingFixture.plurals()
        let entry29 = try spelling.makeEntry(conventions: [spelling.convention("plural", texts: ["s"], phonemes: ["s"])], alignments: [])
        let meanings = try SavedMeaningFixture()
        let declarationsOnly = try meanings.makeEntry([])
        let wordOnly = try meanings.makeEntry([meanings.opening(passive: false, actor: .overt)],
                                               clauses: meanings.clauses.withExpressionDeclarations([]))

        try Schema26TestDocument.withDirectory { directory in
            let authored = try [(entry26, 26), (entry27, 27), (entry28, 28), (entry29, 29), (declarationsOnly, 30)].map { entry, version in
                let url = directory.appendingPathComponent("original-\(version).json")
                return (entry: entry, bytes: try Schema26TestDocument.save([entry], at: url, version: version), version: version)
            }
            let entries = zip(earlier, [23, 24, 25]).map { (entry: $0.0.entry, bytes: $0.0.bytes, version: $0.1) } + authored
            let mixed = directory.appendingPathComponent("mixed.json")
            let bytes = try Schema26TestDocument.save(entries.map(\.entry), at: mixed, version: 30)
            let reopened = try LanguageConfiguration.load(from: mixed)
            XCTAssertEqual(reopened.entries, entries.map(\.entry))
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: mixed, version: 30), bytes)
            try zip(reopened.entries, entries).enumerated().forEach { index, row in
                let split = directory.appendingPathComponent("split-\(index).json")
                XCTAssertEqual(try Schema26TestDocument.save([row.0], at: split, version: row.1.version), row.1.bytes)
            }
            let word = directory.appendingPathComponent("word-only.json")
            _ = try Schema26TestDocument.save([wordOnly], at: word, version: 30)
            XCTAssertEqual(try LanguageConfiguration.load(from: word).entries, [wordOnly])
        }
    }

    func testNewFieldsRequireSchema30OnPresenceAndEmptyMeaningNormalizesAway() throws {
        let earlier = try fixture("grammar-v24", in: "LegacyConfiguration")
        let owner = earlier.entry.language.id
        let paths = [
            ["data", "description", "clauses", "expressions"],
            ["data", "description", "clauseReadings", "0", "expressionUses"],
            ["data", "description", "clauseReadings", "0", "eventBindings"]
        ]
        let baseline = try Schema26TestDocument.object(from: earlier.bytes)
        try Schema26TestDocument.withDirectory { directory in
            let damaged = directory.appendingPathComponent("damage.json")
            try (24...30).forEach { version in
                var header = baseline
                header["schemaVersion"] = version
                try paths.forEach { path in
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: NSNull(), in: header), to: damaged)
                    Schema26TestDocument.assertInvalid(damaged, owner: owner, path: path,
                                                       reason: version == 30 ? "cannot be null" : "requires configuration schema version 30")
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: [] as [Any], in: header), to: damaged)
                    if version == 30 {
                        let reopened = try LanguageConfiguration.load(from: damaged)
                        XCTAssertEqual(reopened.entries, [earlier.entry])
                        XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: damaged, version: 24), earlier.bytes)
                    } else {
                        Schema26TestDocument.assertInvalid(damaged, owner: owner, path: path, reason: "requires configuration schema version 30")
                    }
                }
            }
        }
    }
}

private extension Schema30CompatibilityTests {
    func fixture(_ name: String, in directory: String) throws -> (entry: LanguageConfiguration.Entry, bytes: Data) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory))
        return (try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first), try Data(contentsOf: url))
    }
}
