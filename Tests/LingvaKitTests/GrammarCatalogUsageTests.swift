import Foundation
import LingvaKit
import XCTest

final class GrammarCatalogUsageTests: XCTestCase {
    func testBuiltInSelectionsKeepHungarianNumberRolesIndependent() throws {
        let selections: [Grammar.CategorySelection] = [
            .init(localID: "possessed-number", shared: number, role: "possessed", scope: "possession", values: numberValues),
            .init(localID: "possessor-number", shared: number, role: "possessor", scope: "possession", values: numberValues)
        ]
        let grammar = try makeGrammar(selections, categories: ["possessed-number": ["sg", "pl"], "possessor-number": ["sg", "pl"]])
        let usage = try XCTUnwrap(grammar.catalogUsage)
        XCTAssertEqual(usage.catalog, .builtIn)
        XCTAssertEqual(usage.selections["possessed-number"], selections[0])
        XCTAssertEqual(usage.selections["possessor-number"], selections[1])
        let form = WordForm(id: "their-dog", features: [
            "possessed-number": .init(value: .specified("sg")),
            "possessor-number": .init(value: .specified("pl"))
        ])
        let words = try WordStructure(grammar: grammar, entries: [.init(id: "dog", senses: [], forms: [form])])
        XCTAssertEqual(words.entries[0].forms[0].features, form.features)
        XCTAssertEqual(words.grammar.categories.count, 2)
    }

    func testCatalogDoesNotLicenseAnUndeclaredLocalValue() throws {
        let grammar = try makeGrammar([.init(localID: "number", shared: number, values: numberValues)])
        let form = WordForm(id: "invalid", features: ["number": .init(value: .specified("dual"))])
        XCTAssertNotNil(GrammaticalCatalog.builtIn.values[number.builtInValue("dual")])
        XCTAssertThrowsError(try WordStructure(grammar: grammar, entries: [.init(id: "noun", senses: [], forms: [form])])) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["entries", "0", "forms", "0", "features", "number", "value"])
        }
    }

    func testExtensionOnlyUsageRejectsEntryEncodingAndSingleAndMixedSaves() throws {
        let (catalog, value) = try makeExtensionCatalog()
        let grammar = try Grammar.withCatalog(
            languageID: "extension-only", categories: [:], morphemes: [], catalog: catalog, selections: []
        )
        let usage = try XCTUnwrap(grammar.catalogUsage)
        XCTAssertTrue(usage.selections.isEmpty)
        XCTAssertNotNil(usage.catalog.values[value])
        XCTAssertNotEqual(grammar, try Grammar(languageID: grammar.languageID, categories: [:], morphemes: []))

        let language = try makeLanguage(id: grammar.languageID)
        let words = try WordStructure(grammar: grammar, entries: [])
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let description = try LanguageDescription(language: language, clauses: clauses)
        let extended = try LanguageConfiguration.Entry(language: language, description: description)
        let legacy = try makeEntry(Grammar(languageID: "legacy", categories: [:], morphemes: []))
        assertSaveRejected(try JSONEncoder().encode(extended), languageID: grammar.languageID, prefix: [])

        try withConfigurationURLs { existing, absent in
            try LanguageConfiguration(entries: [legacy]).save(to: existing)
            let original = try Data(contentsOf: existing)
            let single = try LanguageConfiguration(entries: [extended])
            let mixed = try LanguageConfiguration(entries: [legacy, extended])
            assertSaveRejected(try single.save(to: absent), languageID: grammar.languageID, prefix: ["data"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: absent.path))
            assertSaveRejected(try mixed.save(to: existing), languageID: grammar.languageID, prefix: ["data", "1"])
            XCTAssertEqual(try Data(contentsOf: existing), original)
        }
    }

    func testExtensionSelectionResolvesFullCategoryAndValueKeys() throws {
        let (catalog, value) = try makeExtensionCatalog()
        let selected = Grammar.CategorySelection(localID: "motion", shared: value.category, values: [
            .init(localID: "before", shared: value)
        ])
        let grammar = try Grammar.withCatalog(
            languageID: "cav-example", categories: ["motion": ["before"]], morphemes: [], catalog: catalog, selections: [selected]
        )
        XCTAssertEqual(grammar.catalogUsage?.selections["motion"], selected)

        let wrongContributor = GrammaticalCatalog.ValueKey(category: value.category, namespace: "other", id: value.id)
        let invalid = Grammar.CategorySelection(localID: "motion", shared: value.category, values: [
            .init(localID: "before", shared: wrongContributor)
        ])
        XCTAssertThrowsError(try Grammar.withCatalog(
            languageID: "cav-example", categories: ["motion": ["before"]], morphemes: [], catalog: catalog, selections: [invalid]
        )) { error in
            let diagnostic = error as? Grammar.ValidationError
            XCTAssertEqual(diagnostic?.languageID, "cav-example")
            XCTAssertEqual(diagnostic?.path, ["selections", "0", "values", "0", "shared"])
        }
    }

    func testLegacyFactoryFunctionAndNormalizedGrammarRoundTrip() throws {
        let legacyFactory = Grammar.init(languageID:categories:morphemes:)
        let legacy = try legacyFactory("fixture", ["a_b": ["007"], "aB": ["other"]], [])
        let optedIn = try Grammar.withCatalog(
            languageID: legacy.languageID, categories: legacy.categories, morphemes: [], catalog: .builtIn, selections: []
        )
        XCTAssertNil(optedIn.catalogUsage)
        XCTAssertEqual(optedIn, legacy)
        let entry = try makeEntry(optedIn)
        let bare = try JSONEncoder().encode(entry)
        XCTAssertEqual(try JSONDecoder().decode(LanguageConfiguration.Entry.self, from: bare), entry)

        try withConfigurationURLs { first, second in
            try LanguageConfiguration(entries: [try makeEntry(legacy)]).save(to: first)
            try LanguageConfiguration(entries: [entry]).save(to: second)
            let data = try Data(contentsOf: first)
            XCTAssertEqual(data, try Data(contentsOf: second))
            let header = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            XCTAssertEqual(header?["schemaVersion"] as? Int, 24)
            XCTAssertEqual(try LanguageConfiguration.load(from: second).entries, [entry])
        }
    }

    func testPartialAndManyToOneMappingsKeepLocalValuesAndIsolateRefinements() throws {
        let plural = number.builtInValue("plural")
        func grammar(_ range: String, languageID: String) throws -> Grammar {
            try makeGrammar([.init(localID: "pronoun-number", shared: number, values: [
                .init(localID: "many", shared: plural, refinement: range),
                .init(localID: "collective", shared: plural),
                .init(localID: "local-only", refinement: "Authored local description")
            ])], categories: ["pronoun-number": ["many", "collective", "local-only", "unlisted"]], languageID: languageID)
        }

        let english = try grammar("two or more", languageID: "en-example")
        let lavukaleve = try grammar("more than two", languageID: "lv-example")
        let usage = try XCTUnwrap(english.catalogUsage)
        let values = try XCTUnwrap(usage.selections["pronoun-number"]?.values)
        XCTAssertEqual(values.map(\.localID), ["many", "collective", "local-only"])
        XCTAssertEqual(values.map(\.shared), [plural, plural, nil])
        XCTAssertEqual(values.map(\.refinement), ["two or more", nil, "Authored local description"])
        XCTAssertEqual(lavukaleve.catalogUsage?.selections["pronoun-number"]?.values.first?.refinement, "more than two")
        XCTAssertEqual(usage.catalog.values[plural], GrammaticalCatalog.builtIn.values[plural])
        XCTAssertEqual(english.categories, ["pronoun-number": ["many", "collective", "local-only", "unlisted"]])
    }

    func testRepeatedCategoryAllowsIndependentAspectDimensions() throws {
        let aspect = GrammaticalCatalog.CategoryKey.builtIn("aspect")
        let grammar = try makeGrammar([
            .init(localID: "perfect", shared: aspect, role: "perfect", values: [.init(localID: "yes", shared: aspect.builtInValue("perfect"))]),
            .init(localID: "progressive", shared: aspect, role: "progressive",
                  values: [.init(localID: "yes", shared: aspect.builtInValue("progressive"))])
        ], categories: ["perfect": ["yes"], "progressive": ["yes"]])
        let form = WordForm(id: "has-been-reading", features: [
            "perfect": .init(value: .specified("yes")),
            "progressive": .init(value: .specified("yes"))
        ])
        let words = try WordStructure(grammar: grammar, entries: [.init(id: "read", senses: [], forms: [form])])
        XCTAssertEqual(words.entries[0].forms[0].features.count, 2)
        XCTAssertEqual(words.grammar.catalogUsage?.selections.count, 2)
    }

    func testSelectionOnlyUsageRejectsEntryEncodingAndSingleAndMixedSaves() throws {
        let grammar = try makeGrammar([.init(localID: "number", shared: number)])
        let selected = try makeEntry(grammar)
        let legacy = try makeEntry(Grammar(languageID: "legacy", categories: ["number": ["pl"]], morphemes: []))
        assertSaveRejected(try JSONEncoder().encode(selected), languageID: grammar.languageID, prefix: [])
        assertSaveRejected(try JSONEncoder().encode([legacy, selected]), languageID: grammar.languageID, prefix: ["1"])

        try withConfigurationURLs { existing, absent in
            try LanguageConfiguration(entries: [legacy]).save(to: existing)
            let original = try Data(contentsOf: existing)
            let single = try LanguageConfiguration(entries: [selected])
            let mixed = try LanguageConfiguration(entries: [legacy, selected])
            assertSaveRejected(try single.save(to: existing), languageID: grammar.languageID, prefix: ["data"])
            XCTAssertEqual(try Data(contentsOf: existing), original)
            assertSaveRejected(try mixed.save(to: existing), languageID: grammar.languageID, prefix: ["data", "1"])
            XCTAssertEqual(try Data(contentsOf: existing), original)
            assertSaveRejected(try mixed.save(to: absent), languageID: grammar.languageID, prefix: ["data", "1"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: absent.path))
        }
    }

    func testSelectionValidationLocatesAuthoredReferencesAndDuplicates() {
        let selected = Grammar.CategorySelection(localID: "number", shared: number, values: numberValues)
        let perfect = GrammaticalCatalog.CategoryKey.builtIn("aspect").builtInValue("perfect")
        let cases: [([Grammar.CategorySelection], [String], String)] = [
            ([selected, selected], ["1", "localID"], "duplicate"),
            ([.init(localID: "missing", shared: number)], ["0", "localID"], "unknown local"),
            ([.init(localID: "number", shared: .builtIn("missing"))], ["0", "shared"], "unknown shared"),
            ([.init(localID: "number", shared: number, values: [numberValues[0], numberValues[0]])],
             ["0", "values", "1", "localID"], "duplicate"),
            ([.init(localID: "number", shared: number, values: [.init(localID: "missing")])],
             ["0", "values", "0", "localID"], "unknown local"),
            ([.init(localID: "number", shared: number, values: [.init(localID: "sg", shared: number.builtInValue("missing"))])],
             ["0", "values", "0", "shared"], "unknown shared"),
            ([.init(localID: "number", shared: number, values: [.init(localID: "sg", shared: perfect)])],
             ["0", "values", "0", "shared"], "another category")
        ]
        cases.forEach { selections, path, reason in
            assertSelectionRejected(selections, path: path, reason: reason)
        }
    }

    func testSharedCategoryRoleAndScopeValidation() throws {
        let owner = Grammar.CategorySelection(localID: "owner", shared: number, role: "possessor", scope: "possession")
        let categories: [String: Set<String>] = ["owner": ["sg"], "other": ["sg"]]
        assertSelectionRejected([owner, .init(localID: "other", shared: number)], categories: categories,
                                path: ["1", "role"], reason: "nonempty")
        assertSelectionRejected([owner, .init(localID: "other", shared: number, role: "possessor", scope: "possession")],
                                categories: categories, path: ["1", "role"], reason: "duplicate")
        assertSelectionRejected([owner, .init(localID: "other", shared: number, role: "possessor")],
                                categories: categories, path: ["1", "role"], reason: "overlapping")
        assertSelectionRejected([.init(localID: "owner", shared: number, role: "")], categories: categories,
                                path: ["0", "role"], reason: "nonempty")
        assertSelectionRejected([.init(localID: "owner", shared: number, scope: "")], categories: categories,
                                path: ["0", "scope"], reason: "nonempty")
        let disjoint = try makeGrammar([owner, .init(localID: "other", shared: number, role: "possessor", scope: "relative-clause")],
                                       categories: categories)
        XCTAssertEqual(disjoint.catalogUsage?.selections.count, 2)
    }

    func testUsageAffectsEqualityAndMustAgreeWithClauseWords() throws {
        let legacy = try Grammar(languageID: "fixture", categories: ["number": ["sg", "pl"]], morphemes: [])
        let first = try makeGrammar([
            .init(localID: "number", shared: number, values: [.init(localID: "pl", shared: number.builtInValue("plural"), refinement: "A")])
        ])
        let second = try makeGrammar([
            .init(localID: "number", shared: number, values: [.init(localID: "pl", shared: number.builtInValue("plural"), refinement: "B")])
        ])
        XCTAssertEqual(legacy.categories, first.categories)
        XCTAssertNotEqual(first, legacy)
        XCTAssertNotEqual(first, second)
        let words = try WordStructure(grammar: first, entries: [])
        let clauseWords = try WordStructure(grammar: second, entries: [])
        let clauses = try ClauseStructure(words: clauseWords, relationIDs: [], roleIDs: [])
        let language = try makeLanguage(id: "fixture")
        XCTAssertThrowsError(try LanguageDescription(language: language, words: words, clauses: clauses)) { error in
            XCTAssertEqual(error as? LanguageConfigurationError,
                           .invalidField(languageID: language.id, path: ["description", "clauses"], reason: "clause and word structures disagree"))
        }
        let matching = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let description = try LanguageDescription(language: language, clauses: matching)
        XCTAssertEqual(description.words?.grammar.catalogUsage, first.catalogUsage)
    }

    func testValidationErrorInitializerReferenceRetainsLegacySignature() {
        let makeError = Grammar.ValidationError.init
        let error = makeError(["entries", "0"], "synthetic")
        XCTAssertNil(error.languageID)
        XCTAssertEqual(error.path, ["entries", "0"])
        XCTAssertEqual(error.reason, "synthetic")
        XCTAssertEqual(error.errorDescription, "entries/0: synthetic")
    }
}

private extension GrammarCatalogUsageTests {
    var number: GrammaticalCatalog.CategoryKey { .builtIn("number") }

    var numberValues: [Grammar.ValueSelection] {
        [.init(localID: "sg", shared: number.builtInValue("singular")), .init(localID: "pl", shared: number.builtInValue("plural"))]
    }

    func assertSaveRejected<T>(
        _ operation: @autoclosure () throws -> T, languageID: String, prefix: [String], file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                languageID: languageID, path: prefix + ["description", "words", "grammar", "catalogUsage"],
                reason: "the current configuration format cannot save catalog information"
            ), file: file, line: line)
        }
    }

    func assertSelectionRejected(
        _ selections: [Grammar.CategorySelection], categories: [String: Set<String>] = ["number": ["sg", "pl"]],
        path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try makeGrammar(selections, categories: categories), file: file, line: line) { error in
            let diagnostic = error as? Grammar.ValidationError
            XCTAssertEqual(diagnostic?.languageID, "fixture", file: file, line: line)
            XCTAssertEqual(diagnostic?.path, ["selections"] + path, file: file, line: line)
            XCTAssertTrue(diagnostic?.reason.contains(reason) == true, file: file, line: line)
        }
    }

    func makeEntry(_ grammar: Grammar) throws -> LanguageConfiguration.Entry {
        let language = try makeLanguage(id: grammar.languageID)
        let words = try WordStructure(grammar: grammar, entries: [])
        let description = try LanguageDescription(language: language, words: words)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func makeExtensionCatalog() throws -> (GrammaticalCatalog, GrammaticalCatalog.ValueKey) {
        let namespace = "cav-example"
        let category = GrammaticalCatalog.CategoryKey(namespace: namespace, id: "associated-motion")
        let value = GrammaticalCatalog.ValueKey(category: category, namespace: namespace, id: "go-before")
        let source = GrammaticalCatalog.EvidenceKey(namespace: namespace, id: "guillaume-koch-example-1")
        let extensionRecord = GrammaticalCatalog.Extension(
            namespace: namespace,
            categories: [.init(key: category, definition: "Motion associated with an event.", evidence: [source])],
            values: [.init(key: value, definition: "Go before the event.", evidence: [source])],
            evidence: [.init(key: source, source: "Guillaume and Koch, Associated Motion (2021)",
                             language: "Cavineña", claim: "ba-ti- places going before seeing.", locator: "p. 4, example 1")]
        )
        return (try GrammaticalCatalog.builtIn.adding([extensionRecord]), value)
    }

    func makeGrammar(
        _ selections: [Grammar.CategorySelection], categories: [String: Set<String>] = ["number": ["sg", "pl"]],
        languageID: String = "fixture"
    ) throws -> Grammar {
        try Grammar.withCatalog(languageID: languageID, categories: categories, morphemes: [], catalog: .builtIn, selections: selections)
    }

    func makeLanguage(id: String) throws -> Language {
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        return Language(id: id, name: "Synthetic catalog fixture", phonology: phonology)
    }

    func withConfigurationURLs(_ check: (URL, URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        try check(directory.appendingPathComponent("first.json"), directory.appendingPathComponent("second.json"))
    }
}
