import Foundation
import LingvaKit
import XCTest

final class Schema31CompatibilityTests: XCTestCase {
    func testAliasIsOptionalDescriptiveDataInBareSingleAndMixedFiles() throws {
        let fixture = try SavedMeaningFixture()
        var american = Language(id: "en-US", name: "US English", phonology: fixture.language.phonology)
        var british = Language(id: "en-GB", name: "UK English", phonology: fixture.language.phonology)
        let omitted = Language(id: "en-CA", name: "Canadian English", phonology: fixture.language.phonology)
        XCTAssertNil(american.alias)
        XCTAssertNil(omitted.alias)
        american.alias = "English"
        british.alias = "English"
        let words = try WordStructure(grammar: .init(languageID: british.id, categories: [:], morphemes: []), entries: [])
        let description = try LanguageDescription(language: british, words: words)
        let entries = [
            LanguageConfiguration.Entry(language: american, familyName: "English varieties"),
            try LanguageConfiguration.Entry(language: british, description: description, familyName: "English varieties"),
            LanguageConfiguration.Entry(language: omitted)
        ]

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        try [false, true].forEach { snakeCase in
            encoder.keyEncodingStrategy = snakeCase ? .convertToSnakeCase : .useDefaultKeys
            decoder.keyDecodingStrategy = snakeCase ? .convertFromSnakeCase : .useDefaultKeys
            let bare = try decoder.decode(Language.self, from: encoder.encode(american))
            XCTAssertEqual(bare.alias, "English")
            XCTAssertEqual(bare.id, "en-US")
            XCTAssertEqual(bare.name, "US English")
            let entry = try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entries[1]))
            XCTAssertEqual(entry.language.alias, "English")
            XCTAssertEqual(entry.description?.words, words)
        }

        try Schema26TestDocument.withDirectory { directory in
            let direct = directory.appendingPathComponent("language.json")
            try american.save(to: direct)
            XCTAssertEqual(try Language.load(from: direct).alias, "English")
            _ = try Schema26TestDocument.save([entries[0]], at: direct, version: 31)
            _ = try Schema26TestDocument.save([entries[1]], at: direct, version: 31)
            let single = try LanguageConfiguration.load(from: direct)
            XCTAssertEqual(single.entries.first?.description?.words, words)
            XCTAssertEqual(single.entries.first?.language.alias, "English")

            let mixed = directory.appendingPathComponent("languages.json")
            let bytes = try Schema26TestDocument.save(entries, at: mixed, version: 31)
            let reopened = try LanguageConfiguration.load(from: mixed)
            XCTAssertEqual(reopened.entries, entries)
            XCTAssertEqual(reopened.entries.map(\.language.id), ["en-US", "en-GB", "en-CA"])
            XCTAssertEqual(reopened.entries.map(\.language.alias), ["English", "English", nil])
            XCTAssertEqual(reopened.families.map(\.id), ["English varieties"])
            XCTAssertEqual(reopened.families.first?.members.map(\.id), ["en-US", "en-GB"])
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: mixed, version: 31), bytes)

            let bareBytes = try Schema26TestDocument.save([entries[2]], at: direct, version: 3)
            let bareObject = try Schema26TestDocument.object(from: bareBytes)
            let data = try XCTUnwrap(bareObject["data"] as? Schema26TestDocument.Object)
            XCTAssertNil(data["alias"])
        }
    }

    func testBareEntryCodingKeepsScopeGraphsAndCustomActs() throws {
        let fixture = try SavedMeaningFixture()
        let supplied = try fixture.givingUp(mixed: true)
        let scoped = supplied.reading.withScopeAndActs(
            scopeBindings: [.init(eventID: "giving-up", scope: .analyses([analysis(eventID: "giving-up"), .init(root: .event("giving-up"))]))],
            speechActs: [.init(clauseID: "main", primary: .init(rawValue: "prompt-能力"))]
        )
        let entry = try fixture.makeEntry([scoped], wholeForms: [scoped.grammarReading.id: supplied.claims])
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        try [false, true].forEach { snakeCase in
            encoder.keyEncodingStrategy = snakeCase ? .convertToSnakeCase : .useDefaultKeys
            decoder.keyDecodingStrategy = snakeCase ? .convertFromSnakeCase : .useDefaultKeys
            let bare = try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry))
            XCTAssertEqual(bare, entry)
            let description = try XCTUnwrap(bare.description)
            let loaded = try XCTUnwrap(description.clauseReadings.first)
            XCTAssertEqual(loaded.scopeBindings, scoped.scopeBindings)
            XCTAssertEqual(loaded.speechActs, scoped.speechActs)
            XCTAssertEqual(try description.resolveSavedScopes(in: loaded, language: bare.language).map(\.scope),
                           scoped.scopeBindings.map(\.scope))
            XCTAssertEqual(try description.resolveSavedSpeechActs(in: loaded, language: bare.language).map(\.primary),
                           [.init(rawValue: "prompt-能力"), nil])
        }
    }

    func testMixedDamageReportsTheOwnerAndIndexedField() throws {
        let earlier = try fixture("phrase-v23", in: "LegacyConfiguration")
        let fixture = try SavedMeaningFixture()
        let entry = try twoInterpretations(fixture)
        let root = ["data", "1"]
        let reading = root + ["description", "clauseReadings", "1"]
        let binding = reading + ["scopeBindings", "0"]
        let selection = binding + ["scope"]
        let analysis = selection + ["analyses", "0"]
        let outer = analysis + ["operators", "0"]
        let inner = analysis + ["operators", "1"]
        let act = reading + ["speechActs", "0"]
        let damage: [([String], Any?, [String], String)] = [
            (root + ["alias"], 3, root + ["alias"], "String"),
            (binding + ["eventID"], "neighbor-event", binding + ["eventID"], "no resolved predicate"),
            (analysis + ["root", "id"], "absent", analysis + ["root"], "unknown operator"),
            (inner + ["operand", "id"], "neighbor-event", inner + ["operand"], "must refer to the scoped event"),
            (outer + ["operand", "id"], "outer", outer + ["operand"], "closes a cycle"),
            (inner + ["operand"], nil, inner + ["operand"], "has no operand"),
            (inner + ["kind"], "unknown", inner + ["kind"], "invalid"),
            (selection + ["analyses"], [] as [Any], selection + ["analyses"], "supply at least one analysis"),
            (selection + ["kind"], "unspecified", selection + ["analyses"], "unspecified scope has no analyses"),
            (act + ["clauseID"], "foreign", act + ["clauseID"], "unknown clause"),
            (act + ["primary"], "", act + ["primary"], "empty primary speech act ID"),
            (act + ["clause_id"], "main", act + ["clause_id"], "unknown field")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("last-good.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            let bytes = try Schema26TestDocument.save([earlier.entry, entry], at: good, version: 31)
            let object = try Schema26TestDocument.object(from: bytes)
            try damage.forEach { path, value, expected, reason in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: value, in: object), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: expected, reason: reason)
            }

            try [
                (binding + ["eventID"], #""giving-up","event\u0049D":"giving-up""#),
                (act + ["primary"], #""request","prim\u0061ry":"request""#),
                (root + ["alias"], #""English","al\u0069as":"English""#)
            ].forEach { path, replacement in
                let marker = try Schema26TestDocument.replacing(path, with: "__SCHEMA31_MARKER__", in: object)
                let compact = try String(decoding: JSONSerialization.data(withJSONObject: marker, options: [.sortedKeys]), as: UTF8.self)
                let range = try XCTUnwrap(compact.range(of: #""__SCHEMA31_MARKER__""#))
                try Data(compact.replacingCharacters(in: range, with: replacement).utf8).write(to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: fixture.language.id, path: path, reason: "duplicate configuration field")
            }

            XCTAssertThrowsError(try LanguageConfiguration.load(from: damaged).save(to: good))
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, [earlier.entry, entry])
        }
    }

    func testMixedFilesSplitToEachMinimumAndEitherSelectionNeedsSchema31() throws {
        let earlier = try [
            fixture("phrase-v23", in: "LegacyConfiguration"),
            fixture("grammar-v24", in: "LegacyConfiguration"),
            fixture("feature-rule-v25", in: "Schema25")
        ]
        let morphology = try SavedConstructionFixture(id: "scope-control-morphology", morphology: true)
        let entry26 = try morphology.entry(clauses: morphology.structure(withPatterns: false),
                                           interpretations: [morphology.reading(patternID: nil)])
        let writingCoverage = try SavedSpellingFixture.read()
        let entry27 = try writingCoverage.makeEntry(conventions: [], alignments: [])
        let patterns = try SavedConstructionFixture(id: "scope-control-construction")
        let entry28 = try patterns.entry(clauses: patterns.structure(), interpretations: [patterns.reading()])
        let spelling = try SavedSpellingFixture.plurals()
        let entry29 = try spelling.makeEntry(conventions: [spelling.convention("plural", texts: ["s"], phonemes: ["s"])], alignments: [])
        let meaning = try SavedMeaningFixture()
        let entry30 = try meaning.makeEntry([meaning.givingUp().reading])
        let scoped = try SavedMeaningFixture(languageID: "scope-only")
        let scopeOnly = try scoped.makeEntry([scoped.givingUp().reading.withScopeAndActs(scopeBindings: [
            .init(eventID: "giving-up", scope: .unspecified)
        ])])
        let acts = try SavedMeaningFixture(languageID: "acts-only")
        let actOnly = try acts.makeEntry([acts.givingUp().reading.withMeaningSelections().withScopeAndActs(
            speechActs: [.init(clauseID: "main", primary: .question)]
        )], clauses: acts.clauses.withExpressionDeclarations([]))

        try Schema26TestDocument.withDirectory { directory in
            let authored = try [(entry26, 26), (entry27, 27), (entry28, 28), (entry29, 29), (entry30, 30), (scopeOnly, 31), (actOnly, 31)]
                .enumerated().map { index, pair in
                    let (entry, version) = pair
                    let url = directory.appendingPathComponent("original-\(index).json")
                    return (entry: entry, bytes: try Schema26TestDocument.save([entry], at: url, version: version), version: version)
                }
            let entries = zip(earlier, [23, 24, 25]).map { (entry: $0.0.entry, bytes: $0.0.bytes, version: $0.1) } + authored
            let mixed = directory.appendingPathComponent("mixed.json")
            let bytes = try Schema26TestDocument.save(entries.map(\.entry), at: mixed, version: 31)
            let reopened = try LanguageConfiguration.load(from: mixed)
            XCTAssertEqual(reopened.entries, entries.map(\.entry))
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: mixed, version: 31), bytes)
            try zip(reopened.entries, entries).enumerated().forEach { index, pair in
                let split = directory.appendingPathComponent("split-\(index).json")
                XCTAssertEqual(try Schema26TestDocument.save([pair.0], at: split, version: pair.1.version), pair.1.bytes)
            }
        }
    }

    func testNewFieldsRequireSchema31ByPresence() throws {
        let earlier = try fixture("grammar-v24", in: "LegacyConfiguration")
        let owner = earlier.entry.language.id
        let paths = [
            ["data", "alias"],
            ["data", "description", "clauseReadings", "0", "scopeBindings"],
            ["data", "description", "clauseReadings", "0", "speechActs"]
        ]
        let baseline = try Schema26TestDocument.object(from: earlier.bytes)
        try Schema26TestDocument.withDirectory { directory in
            let damaged = directory.appendingPathComponent("damage.json")
            try [1, 2, 3].forEach { version in
                let legacy: Schema26TestDocument.Object = [
                    "schemaVersion": version, "kind": "language", "data": ["id": "early-alias", "alias": NSNull()]
                ]
                try Schema26TestDocument.write(legacy, to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: "early-alias", path: paths[0],
                                                   reason: "alias requires configuration schema version 31")
            }
            try (24...30).forEach { version in
                var header = baseline
                header["schemaVersion"] = version
                try paths.forEach { path in
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: NSNull(), in: header), to: damaged)
                    Schema26TestDocument.assertInvalid(damaged, owner: owner, path: path, reason: "requires configuration schema version 31")
                }
                try paths.dropFirst().forEach { path in
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: [] as [Any], in: header), to: damaged)
                    Schema26TestDocument.assertInvalid(damaged, owner: owner, path: path, reason: "requires configuration schema version 31")
                }
            }

            var latest = baseline
            latest["schemaVersion"] = 31
            try paths.dropFirst().forEach { path in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: NSNull(), in: latest), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: owner, path: path, reason: "cannot be null")
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: [] as [Any], in: latest), to: damaged)
                let reopened = try LanguageConfiguration.load(from: damaged)
                XCTAssertEqual(reopened.entries, [earlier.entry])
                XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: damaged, version: 24), earlier.bytes)
            }
            try Schema26TestDocument.write(Schema26TestDocument.replacing(paths[0], with: NSNull(), in: latest), to: damaged)
            let reopened = try LanguageConfiguration.load(from: damaged)
            XCTAssertNil(reopened.entries.first?.language.alias)
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: damaged, version: 24), earlier.bytes)
        }
    }
}

private extension Schema31CompatibilityTests {
    func analysis(eventID: String) -> MeaningScope.Analysis {
        .init(root: .operation("outer"), operators: [
            .init(id: "outer", kind: .obligation, operand: .operation("inner")),
            .init(id: "inner", kind: .negation, operand: .event(eventID))
        ])
    }

    func fixture(_ name: String, in directory: String) throws -> (entry: LanguageConfiguration.Entry, bytes: Data) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory))
        return (try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first), try Data(contentsOf: url))
    }

    func twoInterpretations(_ fixture: SavedMeaningFixture) throws -> LanguageConfiguration.Entry {
        let first = try fixture.givingUp(eventID: "neighbor-event").reading.withScopeAndActs(
            scopeBindings: [.init(eventID: "neighbor-event", scope: .unspecified)],
            speechActs: [.init(clauseID: "main", primary: .question)]
        )
        let second = try fixture.givingUp().reading.withScopeAndActs(
            scopeBindings: [.init(eventID: "giving-up", scope: .analyses([analysis(eventID: "giving-up")]))],
            speechActs: [.init(clauseID: "main", primary: .request)]
        )
        let entry = try fixture.makeEntry([first, second])
        var named = entry.language
        named.alias = "English"
        let description = try XCTUnwrap(entry.description)
        return try .init(language: named, description: description)
    }
}
