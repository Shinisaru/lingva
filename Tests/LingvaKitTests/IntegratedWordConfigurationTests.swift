import Foundation
import LingvaKit
import XCTest

final class IntegratedWordConfigurationTests: XCTestCase {
    func testBareEntryCodingKeepsCategoryIDsLiteral() throws {
        let language = Language(id: "literal-ids", name: "Literal ID fixture",
                                phonology: try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")]))
        let grammar = try Grammar(languageID: language.id, categories: ["a_b": ["separate"], "aB": ["other"], "007": ["numeric"]],
                                  morphemes: [])
        let words = try WordStructure(grammar: grammar, entries: [])
        let entry = try LanguageConfiguration.Entry(language: language, description: LanguageDescription(language: language, words: words))
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try decoder.decode(LanguageConfiguration.Entry.self, from: JSONEncoder().encode(entry))
        XCTAssertEqual(decoded.description?.words?.grammar.categories, grammar.categories)

        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let encoded = try JSONSerialization.jsonObject(with: encoder.encode(entry))
        let categories = ["description", "words", "grammar", "categories"].reduce(encoded as Any?) { object, key in
            (object as? [String: Any])?[key]
        }
        XCTAssertEqual(categories as? [String: [String]], ["a_b": ["separate"], "aB": ["other"], "007": ["numeric"]])
    }

    func testConfigurationRejectsDanglingLexicalPhonologyWithoutReadings() throws {
        let language = try language()
        let words = try wordStructure()
        let description = try LanguageDescription(language: language, words: words)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])
        try withConfigurationURL { url in
            try configuration.save(to: url)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries.first?.description?.readings, [])

            try editEntry(at: url) { entry in
                var description = try XCTUnwrap(entry["description"] as? [String: Any])
                var words = try XCTUnwrap(description["words"] as? [String: Any])
                var entries = try XCTUnwrap(words["entries"] as? [[String: Any]])
                let entryIndex = try XCTUnwrap(entries.indices.first)
                var forms = try XCTUnwrap(entries[entryIndex]["forms"] as? [[String: Any]])
                let formIndex = try XCTUnwrap(forms.indices.dropFirst().first)
                forms[formIndex]["phonologicalFormIDs"] = ["da", "missing"]
                entries[entryIndex]["forms"] = forms
                words["entries"] = entries
                description["words"] = words
                entry["description"] = description
            }
            assertLoadFailure(at: url,
                              path: ["data", "description", "words", "entries", "0", "forms", "1", "phonologicalFormIDs", "1"],
                              reasonContains: "missing")
        }
    }

    func testConfigurationRejectsUnknownRuleMorphemeWithoutReadings() throws {
        let rule = GrammaticalPhoneRule(id: "toy-rule", output: Phone("d"), precedingMorphemeID: "left", target: .id("t"))
        let language = try language(rules: [rule])
        let description = try LanguageDescription(language: language, words: wordStructure())
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])
        try withConfigurationURL { url in
            try configuration.save(to: url)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries.first?.description?.readings, [])

            try editEntry(at: url) { entry in
                var phonology = try XCTUnwrap(entry["phonology"] as? [String: Any])
                var rules = try XCTUnwrap(phonology["grammaticalRules"] as? [[String: Any]])
                let ruleIndex = try XCTUnwrap(rules.indices.first)
                rules[ruleIndex]["precedingMorphemeID"] = "missing"
                phonology["grammaticalRules"] = rules
                entry["phonology"] = phonology
            }
            assertLoadFailure(at: url, path: ["data", "phonology", "grammaticalRules", "0", "precedingMorphemeID"],
                              reasonContains: "missing")
        }
    }

    func testInvalidPatternAndBundleValuesPointToTheirScalarFields() throws {
        let language = try language()
        let description = try LanguageDescription(language: language, words: wordStructure())
        let configuration = try LanguageConfiguration(entries: [.init(language: language, description: description)])
        try withConfigurationURL { url in
            try configuration.save(to: url)
            try editEntry(at: url) { entry in
                var description = try XCTUnwrap(entry["description"] as? [String: Any])
                var words = try XCTUnwrap(description["words"] as? [String: Any])
                var patterns = try XCTUnwrap(words["patterns"] as? [[String: Any]])
                patterns[0]["when"] = ["number": "invalid"]
                words["patterns"] = patterns
                description["words"] = words
                entry["description"] = description
            }
            assertLoadFailure(at: url, path: ["data", "description", "words", "patterns", "0", "when", "number"],
                              reasonContains: "unknown value `invalid`")

            try configuration.save(to: url)
            try editEntry(at: url) { entry in
                var description = try XCTUnwrap(entry["description"] as? [String: Any])
                var words = try XCTUnwrap(description["words"] as? [String: Any])
                var grammar = try XCTUnwrap(words["grammar"] as? [String: Any])
                var morphemes = try XCTUnwrap(grammar["morphemes"] as? [[String: Any]])
                morphemes[1]["licensedBundles"] = [["number": "invalid"]]
                grammar["morphemes"] = morphemes
                words["grammar"] = grammar
                description["words"] = words
                entry["description"] = description
            }
            assertLoadFailure(at: url, path: ["data", "description", "words", "grammar", "morphemes", "1", "licensedBundles", "0", "number"],
                              reasonContains: "unknown value `invalid`")
        }
    }

    func testWordPatternsExceptionsAndFeaturesSurviveConfigurationRoundTrip() throws {
        let language = try language()
        let words = try wordStructure()
        let reading = try replacementReading()
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        let entry = try LanguageConfiguration.Entry(language: language, description: description, familyName: "Synthetic family")
        let configuration = try LanguageConfiguration(entries: [entry])

        try withConfigurationURL { url in
            try configuration.save(to: url)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, [entry])

            let loadedEntry = try XCTUnwrap(reopened.entries.first)
            let loaded = try XCTUnwrap(loadedEntry.description)
            let catalog = try XCTUnwrap(loaded.words)
            let forms = try XCTUnwrap(catalog.entries.first).forms
            let byID = Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) })
            let explicitZero = Feature(value: .specified("singular"), realization: .zero)
            XCTAssertEqual(byID["replacement"]?.features["number"], explicitZero)
            XCTAssertEqual(byID["number-inapplicable"]?.features["number"], .init(value: .inapplicable))
            XCTAssertEqual(byID["number-unknown"]?.features["number"], .init(value: .unknown))
            let omitted = try XCTUnwrap(byID["evidence-omitted"])
            XCTAssertNil(omitted.features["number"])
            XCTAssertNil(omitted.morphemes)
            XCTAssertNil(omitted.order)
            XCTAssertNil(omitted.phonologicalFormIDs)
            let explicitlyEmpty = try XCTUnwrap(byID["evidence-empty"])
            XCTAssertEqual(explicitlyEmpty.morphemes, [])
            XCTAssertEqual(explicitlyEmpty.order, [])
            XCTAssertEqual(explicitlyEmpty.phonologicalFormIDs, [])

            let ordinary = try catalog.check(entryID: "noun", formID: "ordinary", patternID: "left-first")
            XCTAssertEqual(ordinary, .init(outcome: .conflicts, patternOutcome: .fits, exceptionIDs: ["replace-ordinary"]))
            let replacement = try catalog.check(entryID: "noun", formID: "replacement", patternID: "left-first")
            XCTAssertEqual(replacement, .init(outcome: .licensedByException, patternOutcome: .conflicts, exceptionIDs: ["replace-ordinary"]))
            let additional = try catalog.check(entryID: "noun", formID: "additional", patternID: "left-first")
            XCTAssertEqual(additional, .init(outcome: .licensedByException, patternOutcome: .conflicts, exceptionIDs: ["allow-additional"]))
            XCTAssertEqual(try catalog.check(entryID: "noun", formID: "replacement", patternID: "either-order").outcome, .fits)

            let reopenedReading = try XCTUnwrap(loaded.readings.first)
            let projection = try catalog.project(reopenedReading, in: loadedEntry.language)
            XCTAssertEqual(projection.reading.words.first?.features["number"], explicitZero)
            XCTAssertEqual(projection.reading.words.first?.lexicalReference?.formID, "replacement")
            XCTAssertEqual(projection.analysis.phrase.forms, ["da"])
            XCTAssertEqual(projection.morphemeOccurrenceIDs, ["right-token", "left-token"])
        }
    }
}

private extension IntegratedWordConfigurationTests {
    typealias Feature = PreparedGrammaticalReading.Feature

    func assertLoadFailure(
        at url: URL, path expectedPath: [String], reasonContains: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try LanguageConfiguration.load(from: url), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, path, reason):
                XCTAssertEqual(languageID, "toy", file: file, line: line)
                XCTAssertEqual(path, expectedPath, file: file, line: line)
                XCTAssertTrue(reason.contains(reasonContains), file: file, line: line)
            default:
                XCTFail("Expected a located configuration error, received \(error)", file: file, line: line)
            }
        }
    }

    func editEntry(at url: URL, _ edit: (inout [String: Any]) throws -> Void) throws {
        var document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        var entry = try XCTUnwrap(document["data"] as? [String: Any])
        try edit(&entry)
        document["data"] = entry
        try JSONSerialization.data(withJSONObject: document).write(to: url)
    }

    func language(rules: [GrammaticalPhoneRule] = []) throws -> Language {
        let forms = try ["t", "d"].map { onset in
            try PhonologicalForm(id: "\(onset)a", syllables: [.init(nucleus: ["a"], onset: [onset], stress: .unannotated)])
        }
        let phonology = try Phonology(phonemes: [
            "a": PhonemeFixture.vowel(id: "a"), "t": PhonemeFixture.consonant(id: "t"), "d": PhonemeFixture.consonant(id: "d")
        ], grammaticalRules: rules)
        return try Language(id: "toy", name: "Synthetic word-structure fixture",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
    }

    func replacementReading() throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "variant-phrase", forms: ["da"], boundaries: [])
        return PreparedGrammaticalReading(id: "replacement-use", languageID: "toy", phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: "noun", formID: "replacement", senseID: "example"),
                                  features: ["number": .init(value: .specified("singular"), realization: .zero)])
        ], morphemes: [
            .init(id: "left-token", morphemeID: "left", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 1..<2)]),
            .init(id: "right-token", morphemeID: "right", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
    }

    func withConfigurationURL(_ verify: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }
        try verify(url)
    }

    func wordStructure() throws -> WordStructure {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["plural", "singular"]], morphemes: [
            .withLicensedBundles(id: "right", licensedBundles: [[:]]), .init(id: "left")
        ])
        let morphemes: [WordForm.Morpheme] = [
            .init(id: "left-part", morphemeID: "left"), .init(id: "right-part", morphemeID: "right")
        ]
        let forward = ["left-part", "right-part"]
        let backward = Array(forward.reversed())
        let zero = Feature(value: .specified("singular"), realization: .zero)
        let forms: [WordForm] = [
            .init(id: "ordinary", features: ["number": zero], morphemes: morphemes, order: forward, phonologicalFormIDs: ["ta"]),
            .init(id: "replacement", features: ["number": zero], morphemes: morphemes, order: backward, phonologicalFormIDs: ["da"]),
            .init(id: "additional", features: ["number": .init(value: .specified("plural"))],
                  morphemes: morphemes, order: backward, phonologicalFormIDs: ["da"]),
            .init(id: "number-inapplicable", features: ["number": .init(value: .inapplicable)], morphemes: morphemes, order: forward),
            .init(id: "number-unknown", features: ["number": .init(value: .unknown)], morphemes: morphemes),
            .init(id: "evidence-omitted"),
            .init(id: "evidence-empty", morphemes: [], order: [], phonologicalFormIDs: [])
        ]
        return try WordStructure(grammar: grammar, entries: [.init(id: "noun", senses: [.init(id: "example", gloss: "Toy noun")], forms: forms)],
                                 patterns: [
                                     .init(id: "left-first", order: .before("left", "right"), entryIDs: ["noun"]),
                                     .init(id: "either-order", order: .eitherOrder("left", "right"))
                                 ], exceptions: [
                                     .init(id: "replace-ordinary", entryID: "noun", formID: "replacement",
                                           patternID: "left-first", effect: .replacement),
                                     .init(id: "allow-additional", entryID: "noun", formID: "additional",
                                           patternID: "left-first", effect: .additional)
                                 ])
    }
}
