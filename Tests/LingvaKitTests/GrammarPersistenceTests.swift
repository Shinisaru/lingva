import Foundation
import LingvaKit
import XCTest

final class GrammarPersistenceTests: XCTestCase {
    func testBareEntryPreservesLiteralRuleKeysWithPairedSnakeCaseCoding() throws {
        let number = Catalog.CategoryKey.builtIn("number")
        let grammar = try Grammar.withCatalog(
            languageID: "literal", categories: ["a_b": ["007"], "aB": ["other"]], morphemes: [], catalog: .builtIn,
            selections: [.init(localID: "a_b", shared: number, values: [.init(localID: "007", shared: number.builtInValue("singular"))])]
        )
        let rules: [Rule] = [
            .init(id: "z-last", when: ["a_b": ["007"], "aB": ["other"]], require: "aB"),
            .init(id: "a-first", require: "a_b")
        ]
        let words = try WordStructure.withFeatureRules(grammar: grammar, entries: [], featureRules: rules)
        let original = try entry(words)
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let encoded = try encoder.encode(original)
        let reopened = try decoder.decode(LanguageConfiguration.Entry.self, from: encoded)
        XCTAssertEqual(reopened, original)
        XCTAssertEqual(reopened.description?.words?.featureRules["z-last"]?.when, ["a_b": ["007"], "aB": ["other"]])
        XCTAssertEqual(reopened.description?.words?.grammar.catalogUsage?.selections["a_b"]?.values.first?.localID, "007")
        let bare = try JSONDecoder().decode(LanguageConfiguration.Entry.self, from: JSONEncoder().encode(original))
        XCTAssertEqual(bare, original)
        try withDirectory { directory in
            let file = try save([original], as: "literal", in: directory)
            var object = try document(at: file)
            try Self.replace(in: &object, at: ["data", "description", "words", "featureRules"]) { raw in
                let rows = try XCTUnwrap(raw as? [Object])
                XCTAssertEqual(rows.compactMap { $0["id"] as? String }, ["a-first", "z-last"])
                let when = try XCTUnwrap(rows.last?["when"] as? [String: [String]])
                XCTAssertEqual(when, ["a_b": ["007"], "aB": ["other"]])
                return raw
            }
        }
    }

    func testCanonicalCatalogKeepsUnselectedExtensionsAndEvidence() throws {
        let first = try makeCatalogEntry(reversed: false)
        let second = try makeCatalogEntry(reversed: true)
        XCTAssertEqual(first, second)
        try withDirectory { directory in
            let original = try save([first], as: "catalog", in: directory)
            let other = try save([second], as: "reversed", in: directory)
            XCTAssertEqual(try Data(contentsOf: original), try Data(contentsOf: other))
            let restored = try LanguageConfiguration.load(from: original)
            XCTAssertEqual(restored.entries, [first])
            let usage = try XCTUnwrap(restored.entries.first?.description?.words?.grammar.catalogUsage)
            let motion = Catalog.CategoryKey(namespace: "cavinena-example", id: "associated-motion")
            let before = Catalog.ValueKey(category: motion, namespace: motion.namespace, id: "go-before")
            let after = Catalog.ValueKey(category: motion, namespace: motion.namespace, id: "go-after")
            let dual = Catalog.ValueKey(category: .builtIn("number"), namespace: "lavukaleve-source", id: "dual")
            let beforeValue = try XCTUnwrap(usage.catalog.values[before])
            XCTAssertEqual(beforeValue.evidence.map(\.id), ["contrast", "background"])
            XCTAssertEqual(beforeValue.evidence.compactMap { usage.catalog.evidence[$0]?.language }, ["Cavineña", "Cavineña"])
            XCTAssertEqual(usage.catalog.values[after]?.definition, "Going follows the predicate's event.")
            XCTAssertEqual(usage.catalog.evidence[try XCTUnwrap(beforeValue.evidence.first)]?.locator, "p. 4, example 1")
            XCTAssertNotNil(usage.catalog.values[dual])
            XCTAssertNil(usage.selections["dual"])
            let rewrite = try save(restored.entries, as: "canonical", in: directory)
            XCTAssertEqual(try Data(contentsOf: original), try Data(contentsOf: rewrite))

            // Also reverse the order of the stored contributions, rather than only the input bundles.
            var changed = try document(at: original)
            try Self.replace(in: &changed, at: ["data", "description", "words", "grammar", "catalogUsage", "extensions"]) { raw in
                Array(try XCTUnwrap(raw as? [Object]).reversed())
            }
            try write(changed, to: other)
            let reordered = try LanguageConfiguration.load(from: other)
            XCTAssertEqual(reordered.entries, [first])
            let canonical = try save(reordered.entries, as: "canonical-reversed", in: directory)
            XCTAssertEqual(try Data(contentsOf: original), try Data(contentsOf: canonical))
        }
    }

    func testCatalogAndRuleFieldsGatePresenceAndNormalizeEmptyValues() throws {
        let blank = try entry(WordStructure(grammar: Grammar(languageID: "normalization", categories: [:], morphemes: []), entries: []))
        try withDirectory { directory in
            let source = try save([blank], as: "legacy", in: directory)
            let original = try document(at: source)
            let target = directory.appendingPathComponent("updated.json")
            let words = ["data", "description", "words"]
            let fields: [([String], Any)] = [
                (words + ["featureRules"], [Object]()),
                (words + ["grammar", "catalogUsage"], ["builtInRevision": 1, "extensions": [Object](), "selections": [Object]()])
            ]
            try fields.forEach { path, empty in
                try [24, 25].forEach { version in
                    var file = original
                    file["schemaVersion"] = version
                    try Self.replace(in: &file, at: path) { _ in NSNull() }
                    try write(file, to: target)
                    assertInvalid(target, variety: "normalization", path: path,
                                  reason: version == 24 ? "requires configuration schema version 25" : "cannot be null")

                    try Self.replace(in: &file, at: path) { _ in empty }
                    try write(file, to: target)
                    if version == 24 {
                        assertInvalid(target, variety: "normalization", path: path, reason: "requires configuration schema version 25")
                    } else {
                        let decoded = try LanguageConfiguration.load(from: target)
                        XCTAssertEqual(decoded.entries, [blank])
                        try decoded.save(to: target)
                        XCTAssertEqual(try Data(contentsOf: target), try Data(contentsOf: source))
                    }
                }
            }

            var wrongRevision = original
            wrongRevision["schemaVersion"] = 25
            let usage = words + ["grammar", "catalogUsage"]
            try Self.replace(in: &wrongRevision, at: usage) { _ in
                ["builtInRevision": 2, "extensions": [Object](), "selections": [Object]()]
            }
            try write(wrongRevision, to: target)
            assertInvalid(target, variety: "normalization", path: usage + ["builtInRevision"], reason: "unsupported")
        }
    }

    func testCatalogContributorSpellingIsDeterministicAndKeysStayLiteral() throws {
        let composed = "\u{00e9}"
        let decomposed = "e\u{0301}"
        let contributions: [Object] = (0..<8).map { index in
            let first = "\(index)-\(composed)"
            let second = "\(index)-\(decomposed)"
            let evidence: [Object] = [
                ["key": ["namespace": first, "id": "a"], "source": "s", "language": "l", "claim": "c"],
                ["key": ["namespace": second, "id": "b"], "source": "s", "language": "l", "claim": "c"]
            ]
            return ["namespace": first, "categories": [Object](), "values": [Object](), "evidence": evidence]
        }
        let words = ["data", "1", "description", "words"]
        let usage = words + ["grammar", "catalogUsage"]
        try withDirectory { directory in
            let source = directory.appendingPathComponent("unicode.json")
            var file = try document(at: legacyFixtureURL("mixed-v24"))
            file["schemaVersion"] = 25
            try Self.replace(in: &file, at: usage) { _ in
                ["builtInRevision": 1, "extensions": contributions, "selections": [Object]()]
            }
            try write(file, to: source)
            let first = try LanguageConfiguration.load(from: source)
            let saved = try save(first.entries, as: "unicode-saved", in: directory)
            var checked = try document(at: saved)
            try Self.replace(in: &checked, at: usage + ["extensions"]) { raw in
                let rows = try XCTUnwrap(raw as? [Object])
                XCTAssertEqual(rows.count, contributions.count)
                try rows.enumerated().forEach { index, row in
                    let representative = try XCTUnwrap(row["namespace"] as? String)
                    XCTAssertEqual(Array(representative.utf8), Array("\(index)-\(decomposed)".utf8))
                    let keys = try XCTUnwrap(row["evidence"] as? [Object]).compactMap { $0["key"] as? [String: String] }
                    let spellings = keys.compactMap { $0["namespace"].map { Array($0.utf8) } }
                    XCTAssertEqual(spellings, [Array("\(index)-\(composed)".utf8), Array("\(index)-\(decomposed)".utf8)])
                }
                return raw
            }
            let reopened = try LanguageConfiguration.load(from: saved)
            XCTAssertEqual(reopened.entries, first.entries)
            let resaved = try save(reopened.entries, as: "unicode-resaved", in: directory)
            XCTAssertEqual(try Data(contentsOf: resaved), try Data(contentsOf: saved))
        }
    }

    func testCatalogRevisionRequiresAnExactIntegerTokenBeforeEmptyNormalization() throws {
        let path = ["data", "1", "description", "words", "grammar", "catalogUsage"]
        let revision = path + ["builtInRevision"]
        var file = try document(at: legacyFixtureURL("mixed-v24"))
        file["schemaVersion"] = 25
        try Self.replace(in: &file, at: path) { _ in
            ["builtInRevision": "revision-token", "extensions": [Object](), "selections": [Object]()]
        }
        let raw = try String(decoding: JSONSerialization.data(withJSONObject: file, options: [.sortedKeys]), as: UTF8.self)
        try withDirectory { directory in
            let source = directory.appendingPathComponent("revision.json")
            func writeRevision(_ token: String) throws {
                try Data(raw.replacingOccurrences(of: #""revision-token""#, with: token).utf8).write(to: source)
            }
            try writeRevision("1")
            let loaded = try LanguageConfiguration.load(from: source)
            XCTAssertEqual(loaded.entries.last?.language.id, "example-grammar")
            XCTAssertNil(loaded.entries.last?.description?.words?.grammar.catalogUsage)
            try ["1.0000000000000000001", "1.5", "1.0", "1e0", "1e1000"].forEach { token in
                try writeRevision(token)
                assertInvalid(source, variety: "example-grammar", path: revision, reason: "integer")
            }
            try ["2", "999999999999999999999"].forEach { token in
                try writeRevision(token)
                assertInvalid(source, variety: "example-grammar", path: revision, reason: "unsupported")
            }
        }
    }

    func testCorruptedCatalogAndRuleFieldsReportExactMixedPaths() throws {
        let extended = try makeCatalogEntry(reversed: false)
        let previous = try XCTUnwrap(extended.description?.words)
        let wordStructure = try WordStructure.withFeatureRules(grammar: previous.grammar, entries: [], featureRules: [
            .init(id: "test-motion", when: ["motion": ["before"]], require: "motion", allowedValues: ["after", "before"])
        ])
        let annotated = try entry(wordStructure)
        let legacy = try LanguageConfiguration.load(from: legacyFixtureURL("phrase-v23"))
        try withDirectory { directory in
            let source = try save(legacy.entries + [annotated], as: "mixed", in: directory)
            let valid = try document(at: source)
            let damaged = directory.appendingPathComponent("damaged.json")
            let words = ["data", "1", "description", "words"]
            let usage = words + ["grammar", "catalogUsage"]
            let category = usage + ["selections", "0"]
            let shared = category + ["values", "0", "shared"]
            let rule = words + ["featureRules", "0"]
            let evidence = usage + ["extensions", "0", "values", "0", "evidence", "0"]
            let mutations: [(path: [String], value: Any?, expected: [String], reason: String)] = [
                (usage + ["builtInRevision"], 7, usage + ["builtInRevision"], "unsupported"),
                (usage + ["extensions"], nil, usage + ["extensions"], "no value associated"),
                (category + ["localID"], "bad", category + ["localID"], "unknown local"),
                (category + ["scope"], NSNull(), category + ["scope"], "cannot be null"),
                (category + ["shared", "id"], "unknown", category + ["shared", "id"], "unknown shared category"),
                (category + ["shared", "namespace"], "wrong", category + ["shared", "namespace"], "unknown shared category"),
                (shared + ["namespace"], "lavukaleve-source", shared + ["namespace"], "unknown shared value"),
                (shared + ["id"], "unknown", shared + ["id"], "unknown shared value"),
                (shared + ["category", "id"], "wrong-category", shared + ["category", "id"], "another category"),
                (shared + ["extra"], true, shared + ["extra"], "unknown field"),
                (evidence + ["id"], "missing", evidence + ["id"], "unknown catalog evidence key"),
                (evidence + ["namespace"], "missing", evidence + ["namespace"], "unknown catalog evidence key"),
                (rule + ["allowedValues"], ["after", "zzz", "aaa"], rule + ["allowedValues", "1"], "undeclared value"),
                (rule + ["allowedValues"], ["after", "after"], rule + ["allowedValues", "1"], "duplicate"),
                (rule + ["allowedValues"], [], rule + ["allowedValues"], "nonempty"),
                (rule + ["allowedValues"], NSNull(), rule + ["allowedValues"], "cannot be null"),
                (rule + ["when", "motion"], ["before", "missing"], rule + ["when", "motion", "1"], "undeclared value"),
                (rule + ["require"], "missing", rule + ["require"], "unknown grammatical category"),
                (rule + ["comparison"], Object(), rule + ["comparison"], "unknown field")
            ]
            try mutations.forEach { row in
                var file = valid
                try Self.replace(in: &file, at: row.path) { _ in row.value }
                try write(file, to: damaged)
                assertInvalid(damaged, variety: "extension-example", path: row.expected, reason: row.reason)
            }

            let duplicates = [
                (words + ["featureRules"], words + ["featureRules", "1", "id"]),
                (usage + ["selections"], usage + ["selections", "1", "localID"]),
                (usage + ["extensions"], usage + ["extensions", "2", "categories", "0", "key"])
            ]
            try duplicates.forEach { array, expected in
                var file = valid
                try Self.replace(in: &file, at: array) { raw in
                    let rows = try XCTUnwrap(raw as? [Object])
                    return rows + [try XCTUnwrap(rows.first)]
                }
                try write(file, to: damaged)
                assertInvalid(damaged, variety: "extension-example", path: expected, reason: "duplicate")
            }

            let bytes = try String(contentsOf: source, encoding: .utf8)
            let revision = #""builtInRevision" : 1"#
            let duplicate = #""builtInRevision" : 1, "built\u0049nRevision" : 1"#
            XCTAssertTrue(bytes.contains(revision))
            try Data(bytes.replacingOccurrences(of: revision, with: duplicate).utf8).write(to: damaged)
            assertInvalid(damaged, variety: "extension-example", path: usage + ["builtInRevision"], reason: "duplicate configuration field")
        }
    }

    func testFeatureRulesAndCatalogUseIndependentSchemaMinima() throws {
        let both = try makePossession(id: "both", allowed: ["sg"], refinement: "multiple")
        let source = try XCTUnwrap(both.description?.words)
        let rules = source.featureRules.values.sorted { $0.id < $1.id }
        let grammar = try Grammar(languageID: "rules", categories: source.grammar.categories, morphemes: [])
        let rulesOnly = try entry(WordStructure.withFeatureRules(grammar: grammar, entries: [], featureRules: rules))
        let catalogOnly = try makeCatalogEntry(reversed: false)
        let neither = try entry(WordStructure(grammar: Grammar(languageID: "neither", categories: [:], morphemes: []), entries: []))
        let legacy = try LanguageConfiguration.load(from: legacyFixtureURL("phrase-v23"))
        try withDirectory { directory in
            let entries = legacy.entries + [neither, rulesOnly, catalogOnly, both]
            let mixed = try save(entries, as: "mixed", in: directory)
            XCTAssertEqual(try document(at: mixed)["schemaVersion"] as? Int, 25)
            let restored = try LanguageConfiguration.load(from: mixed)
            XCTAssertEqual(restored.entries, entries)
            let resaved = try save(restored.entries, as: "mixed-resaved", in: directory)
            XCTAssertEqual(try Data(contentsOf: resaved), try Data(contentsOf: mixed))
            try zip(restored.entries, [23, 24, 25, 25, 25]).forEach { member, version in
                let split = try save([member], as: member.language.id, in: directory)
                let single = try document(at: split)
                XCTAssertEqual(single["schemaVersion"] as? Int, version, member.language.id)
                XCTAssertEqual(single["kind"] as? String, "language", member.language.id)
                XCTAssertEqual(try LanguageConfiguration.load(from: split).entries, [member])
                if version == 23 {
                    XCTAssertEqual(try Data(contentsOf: split), try Data(contentsOf: legacyFixtureURL("phrase-v23")))
                }
            }

            let reduced = try entry(WordStructure(grammar: grammar, entries: []))
            let removed = try save([reduced], as: "removed", in: directory)
            XCTAssertEqual(try document(at: removed)["schemaVersion"] as? Int, 24)
            let edited = try entry(WordStructure.withFeatureRules(grammar: grammar, entries: [], featureRules: [
                .init(id: "dog-number", require: "possessed-number", allowedValues: ["pl"])
            ]))
            let updated = try save([edited], as: "edited", in: directory)
            let reopened = try LanguageConfiguration.load(from: updated)
            XCTAssertEqual(reopened.entries.first?.description?.words?.featureRules["dog-number"]?.allowedValues, ["pl"])
        }
    }

    func testInvalidConstructionCannotReplaceSavedRules() throws {
        let original = try makePossession(id: "existing", allowed: ["sg"], refinement: "one dog")
        let words = try XCTUnwrap(original.description?.words)
        let makeWords = WordStructure.init
        let legacy = try makeWords(words.grammar, words.entries, words.patterns, words.exceptions)
        XCTAssertTrue(legacy.featureRules.isEmpty)
        let rule = try XCTUnwrap(words.featureRules["dog-number"])
        let invalid: [([Rule], [String])] = [
            ([rule, rule], ["featureRules", "1", "id"]),
            ([.init(id: "unused", require: "missing")], ["featureRules", "0", "require"]),
            ([.init(id: "", require: "possessed-number")], ["featureRules", "0", "id"]),
            ([.init(id: "unused", require: "possessed-number", allowedValues: [])], ["featureRules", "0", "allowedValues"])
        ]
        try withDirectory { directory in
            let saved = try save([original], as: "existing", in: directory)
            let bytes = try Data(contentsOf: saved)
            try invalid.forEach { rules, path in
                XCTAssertThrowsError(try replaceRules(rules, on: words, at: saved)) {
                    XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path)
                }
                XCTAssertEqual(try Data(contentsOf: saved), bytes)
            }
            let mismatch = try ClauseStructure(words: legacy, relationIDs: [], roleIDs: [])
            XCTAssertThrowsError(try LanguageDescription(language: original.language, words: words, clauses: mismatch)) {
                XCTAssertEqual($0 as? LanguageConfigurationError,
                               .invalidField(languageID: "existing", path: ["description", "clauses"], reason: "clause and word structures disagree"))
            }
        }
    }

    func testLavukaleveSavedRuleDistinguishesFormEvidenceAndMissingStates() throws {
        let grammar = try Grammar(languageID: "lavukaleve-example", categories: [
            "person": ["first"], "pronoun-number": ["two", "many"], "listener-inclusion": ["exclusive", "inclusive"]
        ], morphemes: [.init(id: "stem")])
        let firstDual: [String: Feature] = ["person": .init(value: .specified("first")), "pronoun-number": .init(value: .specified("two"))]
        let forms = [("el", "exclusive"), ("mel", "inclusive")].map { id, inclusion in
            WordForm(id: id, features: firstDual.merging(["listener-inclusion": .init(value: .specified(inclusion))]) { _, new in new })
        }
        let rules: [Rule] = [
            .init(id: "first-person-group", when: ["person": ["first"], "pronoun-number": ["two", "many"]],
                  require: "listener-inclusion", allowedValues: ["inclusive"]),
            .init(id: "unconditional", require: "listener-inclusion")
        ]
        let words = try WordStructure.withFeatureRules(
            grammar: grammar, entries: [.init(id: "pronoun", senses: [], forms: forms)], featureRules: rules
        )
        let samples: [(Word, WordStructure.FeatureCheck.Outcome)] = [
            (.withLexicalReference(id: "el", reference: .init(entryID: "pronoun", formID: "el")), .conflicts),
            (.withLexicalReference(id: "mel", reference: .init(entryID: "pronoun", formID: "mel"),
                                   features: ["listener-inclusion": .init(value: .unknown)]), .fits),
            (.withFeatures(id: "omitted", features: firstDual), .insufficientInformation),
            (.withFeatures(id: "unknown", features: firstDual.merging(["listener-inclusion": .init(value: .unknown)]) { _, new in new }),
             .insufficientInformation),
            (.withFeatures(id: "inapplicable", features: firstDual.merging(["listener-inclusion": .init(value: .inapplicable)]) { _, new in new }),
             .conflicts)
        ]
        let reading = try makeReading(languageID: grammar.languageID, words: samples.map(\.0))
        let original = try entry(words, readings: [reading])
        try withDirectory { directory in
            let file = try save([original], as: "lavukaleve", in: directory)
            let loaded = try LanguageConfiguration.load(from: file)
            let description = try XCTUnwrap(loaded.entries.first?.description)
            let restored = try XCTUnwrap(description.words)
            let reopened = try XCTUnwrap(description.readings.first)
            let rule = try XCTUnwrap(restored.featureRules["first-person-group"])
            try samples.forEach { word, expected in
                let checked = try restored.checkFeatures(rule, on: word.id, in: reopened)
                XCTAssertEqual(checked.outcome, expected, word.id)
                XCTAssertEqual(checked, try words.checkFeatures(rules[0], on: word.id, in: reading), word.id)
                XCTAssertEqual(checked.requirement.evidence.occurrence.feature, word.features["listener-inclusion"])
            }
            let unconditional = try XCTUnwrap(restored.featureRules["unconditional"])
            XCTAssertTrue(unconditional.when.isEmpty)
            XCTAssertNil(unconditional.allowedValues)
            XCTAssertEqual(try restored.checkFeatures(unconditional, on: "el", in: reopened).outcome, .fits)
        }
    }

    func testSavedRulesAreVarietyLocalAndComparisonsRemainPerCall() throws {
        let first = try makePossession(id: "first", allowed: ["sg"], refinement: "one dog")
        let second = try makePossession(id: "second", allowed: ["pl"], refinement: "singular referent")
        try withDirectory { directory in
            let file = try save([first, second], as: "possession", in: directory)
            let loaded = try LanguageConfiguration.load(from: file)
            XCTAssertEqual(loaded.entries, [first, second])
            try zip(loaded.entries, [first, second]).enumerated().forEach { index, pair in
                let description = try XCTUnwrap(pair.0.description)
                let original = try XCTUnwrap(pair.1.description)
                let words = try XCTUnwrap(description.words)
                let rule = try XCTUnwrap(words.featureRules["dog-number"])
                XCTAssertEqual(description.clauses?.words, words)
                let reading = try XCTUnwrap(description.readings.first)
                let originalWords = try XCTUnwrap(original.words)
                let originalReading = try XCTUnwrap(original.readings.first)
                let originalRule = try XCTUnwrap(originalWords.featureRules["dog-number"])
                let normal = try words.checkFeatures(rule, on: "dog", in: reading)
                XCTAssertEqual(normal.outcome, index == 0 ? .fits : .conflicts)
                let usage = try XCTUnwrap(words.grammar.catalogUsage)
                XCTAssertEqual(usage.selections["possessed-number"]?.values.first?.refinement,
                               index == 0 ? "one dog" : "singular referent")
                let left = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
                let right = WordStructure.FeatureEndpoint(wordID: "cat", category: "possessor-number")
                let relationships: [(WordStructure.FeatureComparison.Relationship, WordStructure.FeatureCheck.Outcome)] = [
                    (.sameGroup, .fits), (.differentGroups, .notApplicable), (.unknown, .insufficientInformation)
                ]
                try relationships.forEach { relationship, outcome in
                    let comparison = WordStructure.FeatureComparison(left: left, right: right, relationship: relationship)
                    let result = try words.checkFeatures(rule, on: "dog", in: reading, comparison: comparison)
                    XCTAssertEqual(result, try originalWords.checkFeatures(originalRule, on: "dog", in: originalReading, comparison: comparison))
                    XCTAssertEqual(result.comparison?.outcome, outcome)
                    XCTAssertEqual(result.comparison?.left.value, .specified("pl"))
                    XCTAssertEqual(result.comparison?.left.occurrence.feature?.value, .unknown)
                    XCTAssertNil(result.comparison?.right.occurrence.feature)
                    XCTAssertEqual(result.requirement.evidence.form?.path, ["entries", "0", "forms", "0", "features", "possessed-number"])
                }
                let adHoc = Rule(id: rule.id, require: "possessed-number", allowedValues: index == 0 ? ["pl"] : ["sg"])
                XCTAssertNotEqual(try words.checkFeatures(adHoc, on: "dog", in: reading).outcome, normal.outcome)
                XCTAssertEqual(words.featureRules[rule.id], rule)
                XCTAssertEqual(try words.checkFeatures(rule, on: "dog", in: reading), normal)
            }
        }
    }
}

private extension GrammarPersistenceTests {
    typealias Catalog = GrammaticalCatalog
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Object = [String: Any]
    typealias Rule = WordStructure.FeatureRule
    typealias Word = PreparedGrammaticalReading.Word

    static func replace(in value: inout Any, at path: ArraySlice<String>, with change: (Any?) throws -> Any?) throws {
        guard let field = path.first else { throw MutationPathError() }
        let rest = path.dropFirst()
        if var object = value as? Object {
            if rest.isEmpty {
                object[field] = try change(object[field])
            } else {
                var child = try XCTUnwrap(object[field], field)
                try replace(in: &child, at: rest, with: change)
                object[field] = child
            }
            value = object
        } else if var array = value as? [Any], let index = Int(field), array.indices.contains(index) {
            if rest.isEmpty {
                array[index] = try XCTUnwrap(change(array[index]))
            } else {
                try replace(in: &array[index], at: rest, with: change)
            }
            value = array
        } else {
            throw MutationPathError()
        }
    }

    static func replace(in object: inout Object, at path: [String], with change: (Any?) throws -> Any?) throws {
        var root: Any = object
        try replace(in: &root, at: path[...], with: change)
        object = try XCTUnwrap(root as? Object)
    }

    func assertInvalid(_ url: URL, variety: String, path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try LanguageConfiguration.load(from: url), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actual, message):
                XCTAssertEqual(languageID, variety, file: file, line: line)
                XCTAssertEqual(actual, path, file: file, line: line)
                XCTAssertTrue(message.localizedCaseInsensitiveContains(reason), message, file: file, line: line)
            default:
                XCTFail("Expected invalidField at \(path), got \(error)", file: file, line: line)
            }
        }
    }

    func document(at url: URL) throws -> Object {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
    }

    func entry(_ words: WordStructure, readings: [PreparedGrammaticalReading] = []) throws -> LanguageConfiguration.Entry {
        let vowel = PhonemeFixture.vowel(id: "a")
        let phonology = try Phonology(phonemes: ["a": vowel])
        let form = try PhonologicalForm(id: "spoken", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let language = try Language(id: words.grammar.languageID, name: "Persistence fixture",
                                    phonologicalForms: [form.id: form], phonology: phonology)
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let description = try LanguageDescription(language: language, clauses: clauses, readings: readings)
        return try .init(language: language, description: description)
    }

    func legacyFixtureURL(_ name: String) throws -> URL {
        try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "LegacyConfiguration"))
    }

    func makeCatalogEntry(reversed: Bool) throws -> LanguageConfiguration.Entry {
        let cavinena = "cavinena-example"
        let motion = Catalog.CategoryKey(namespace: cavinena, id: "associated-motion")
        let contrast = Catalog.EvidenceKey(namespace: cavinena, id: "contrast")
        let background = Catalog.EvidenceKey(namespace: cavinena, id: "background")
        let before = Catalog.ValueKey(category: motion, namespace: cavinena, id: "go-before")
        let after = Catalog.ValueKey(category: motion, namespace: cavinena, id: "go-after")
        let associated = Catalog.Extension(
            namespace: cavinena, categories: [.init(key: motion, definition: "Motion associated with an event.", evidence: [contrast])],
            values: [
                .init(key: before, definition: "Going precedes the predicate's event.", evidence: [contrast, background], label: "Go before"),
                .init(key: after, definition: "Going follows the predicate's event.", evidence: [contrast], label: "Go after")
            ], evidence: [
                .init(key: contrast, source: "Guillaume and Koch, 2021", language: "Cavineña",
                      claim: "ba-ti- and ba-kena- contrast the order of going and seeing.", locator: "p. 4, example 1"),
                .init(key: background, source: "Guillaume and Koch, 2021", language: "Cavineña",
                      claim: "Both examples combine motion with the seeing predicate.", locator: "p. 4, example 1")
            ]
        )
        let lavukaleve = "lavukaleve-source"
        let dual = Catalog.EvidenceKey(namespace: lavukaleve, id: "dual-pronouns")
        let contribution = Catalog.Extension(
            namespace: lavukaleve, categories: [],
            values: [.init(key: .init(category: .builtIn("number"), namespace: lavukaleve, id: "dual"),
                           definition: "A pronoun for a group of two.", evidence: [dual])],
            evidence: [.init(key: dual, source: "Cysouw, WALS chapter 39", language: "Lavukaleve",
                             claim: "el and mel both refer to two people.", locator: "example 4")]
        )
        let bundles = [associated, contribution]
        let catalog = try Catalog.builtIn.adding(reversed ? Array(bundles.reversed()) : bundles)
        let grammar = try Grammar.withCatalog(
            languageID: "extension-example", categories: ["motion": ["before", "after", "unlinked"]], morphemes: [], catalog: catalog,
            selections: [.init(localID: "motion", shared: motion, values: [
                .init(localID: "before", shared: before), .init(localID: "unlinked", refinement: "Local analysis"), .init(localID: "after", shared: after)
            ])]
        )
        return try entry(WordStructure(grammar: grammar, entries: []))
    }

    func makePossession(id: String, allowed: Set<String>, refinement: String) throws -> LanguageConfiguration.Entry {
        let number = Catalog.CategoryKey.builtIn("number")
        let values: [Grammar.ValueSelection] = [
            .init(localID: "sg", shared: number.builtInValue("singular"), refinement: refinement),
            .init(localID: "pl", shared: number.builtInValue("plural"))
        ]
        let grammar = try Grammar.withCatalog(
            languageID: id, categories: ["possessed-number": ["sg", "pl"], "possessor-number": ["sg", "pl"]], morphemes: [.init(id: "stem")],
            catalog: .builtIn, selections: [
                .init(localID: "possessed-number", shared: number, role: "possessed", scope: "possession", values: values),
                .init(localID: "possessor-number", shared: number, role: "possessor", scope: "possession", values: values)
            ]
        )
        let features: [String: Feature] = ["possessed-number": .init(value: .specified("sg")), "possessor-number": .init(value: .specified("pl"))]
        let forms = ["dog", "cat"].map { WordForm(id: $0, features: features) }
        let words = try WordStructure.withFeatureRules(
            grammar: grammar, entries: [.init(id: "noun", senses: [], forms: forms)],
            featureRules: [.init(id: "dog-number", require: "possessed-number", allowedValues: allowed)]
        )
        let dog = Word.withLexicalReference(id: "dog", reference: .init(entryID: "noun", formID: "dog"),
                                            features: ["possessor-number": .init(value: .unknown)])
        let cat = Word.withLexicalReference(id: "cat", reference: .init(entryID: "noun", formID: "cat"))
        let reading = try makeReading(languageID: id, words: [dog, cat])
        return try entry(words, readings: [reading])
    }

    func makeReading(languageID: String, words: [Word]) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "phrase", forms: words.map { _ in "spoken" }, boundaries: words.dropFirst().map { _ in .word })
        let morphemes = words.enumerated().map { index, word in
            PreparedGrammaticalReading.MorphemeOccurrence(id: word.id, morphemeID: "stem", grammaticalWordID: word.id,
                                                          spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        return .init(id: "reading", languageID: languageID, phrase: phrase, words: words, morphemes: morphemes)
    }

    func replaceRules(_ rules: [Rule], on words: WordStructure, at url: URL) throws {
        let revised = try WordStructure.withFeatureRules(grammar: words.grammar, entries: words.entries, patterns: words.patterns,
                                                        exceptions: words.exceptions, featureRules: rules)
        try LanguageConfiguration(entries: [entry(revised)]).save(to: url)
    }

    func save(_ entries: [LanguageConfiguration.Entry], as name: String, in directory: URL) throws -> URL {
        let file = directory.appendingPathComponent(name + ".json")
        try LanguageConfiguration(entries: entries).save(to: file)
        return file
    }

    func withDirectory(_ check: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try check(directory)
    }

    func write(_ object: Object, to url: URL) throws {
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]).write(to: url)
    }
}

private struct MutationPathError: Error {}
