import Dispatch
import Foundation
import LingvaKit
import XCTest

final class IntegratedLargeConfigurationTests: XCTestCase {
    func testJointCompletionBacktracksAndPreservesTheViableFirstChoice() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["a": ["on"], "b": ["on"], "c": ["on"], "d": ["on"]], morphemes: [
            .withLicensedBundles(id: "first", licensedBundles: [["a": "on"], ["d": "on"]]),
            .withLicensedBundles(id: "later", licensedBundles: [["a": "on"], ["b": "on"], ["c": "on"]])
        ])
        let phrase = try PhonologicalPhrase(id: "toy-phrase", forms: ["toy-form"], boundaries: [])
        let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence] = (0..<4).map { index in
            .init(id: "part-\(index)", morphemeID: index == 0 ? "first" : "later", grammaticalWordID: "word",
                  spans: [.init(wordIndex: 0, segments: index..<(index + 1))])
        }
        let partial = PreparedGrammaticalReading(id: "toy-reading", languageID: "toy", phrase: phrase,
                                                 words: [.init(id: "word")], morphemes: morphemes)

        // Choosing a for the first part leaves only b and c for three later parts.
        XCTAssertThrowsError(try grammar.validate(partial)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "features", "d", "value"])
        }

        let features = ["d", "a", "b", "c"].enumerated().reduce(into: [String: PreparedGrammaticalReading.Feature]()) { result, row in
            result[row.element] = .init(value: .specified("on"), realization: .morpheme("part-\(row.offset)"))
        }
        let completed = PreparedGrammaticalReading(id: partial.id, languageID: partial.languageID, phrase: phrase,
                                                   words: [.withFeatures(id: "word", features: features)], morphemes: morphemes)
        try grammar.validate(completed)
    }

    func testLargeKnownFormReopensOnABackgroundQueue() throws {
        let morphemeCount = 1_024
        let categories = (0..<morphemeCount).reduce(into: [String: Set<String>]()) { values, index in
            values["a-\(index)"] = ["on"]
            values["b-\(index)"] = ["on"]
        }
        let grammar = try Grammar(languageID: "toy", categories: categories, morphemes: (0..<morphemeCount).map { index in
            .withLicensedBundles(id: "morpheme-\(index)", licensedBundles: [["a-\(index)": "on"], ["b-\(index)": "on"]])
        })
        let form = WordForm(id: "long-form", morphemes: (0..<morphemeCount).map { index in
            .init(id: "part-\(index)", morphemeID: "morpheme-\(index)")
        })
        let words = try WordStructure(grammar: grammar, entries: [.init(id: "long-word", senses: [], forms: [form])])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let language = Language(id: "toy", name: "Synthetic large word fixture", phonology: phonology)
        let description = try LanguageDescription(language: language, words: words)
        try assertReopensOnBackgroundQueue(language, description: description, morphemeCount: morphemeCount)
    }

    func testLargeUnorderedLexicalPairingReopensOnABackgroundQueue() throws {
        let morphemeCount = 1_024
        let indices = 0..<morphemeCount
        let categories = indices.reduce(into: [String: Set<String>]()) { values, index in
            values["category-\(index)"] = ["on"]
        }
        let grammar = try Grammar(languageID: "toy", categories: categories, morphemes: [.init(id: "shared")])
        let features = indices.reduce(into: [String: PreparedGrammaticalReading.Feature]()) { values, index in
            values["category-\(index)"] = .init(value: .specified("on"), realization: .morpheme("form-\(index)"))
        }
        let form = WordForm(id: "long-form", features: features, morphemes: indices.map { index in
            .init(id: "form-\(index)", morphemeID: "shared")
        }, phonologicalFormIDs: ["surface"])
        let words = try WordStructure(grammar: grammar, entries: [.init(id: "long-word", senses: [], forms: [form])])
        let syllable = try Syllable(nucleus: ["a"], stress: .unannotated)
        let surface = try PhonologicalForm(id: "surface", syllables: Array(repeating: syllable, count: morphemeCount))
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let language = try Language(id: "toy", name: "Synthetic unordered word fixture", phonologicalForms: [surface.id: surface],
                                    phonology: phonology)
        let phrase = try PhonologicalPhrase(id: "toy-phrase", forms: [surface.id], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "toy-reading", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: "long-word", formID: form.id))
        ], morphemes: indices.reversed().map { index in
            .init(id: "occurrence-\(index)", morphemeID: "shared", grammaticalWordID: "word",
                  spans: [.init(wordIndex: 0, segments: index..<(index + 1))])
        })
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        try assertReopensOnBackgroundQueue(language, description: description, morphemeCount: morphemeCount)
    }
}

private extension IntegratedLargeConfigurationTests {
    func assertReopensOnBackgroundQueue(
        _ language: Language, description: LanguageDescription, morphemeCount: Int, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }
        try configuration.save(to: url)

        let reopened = expectation(description: "The configuration reopens on a background queue")
        DispatchQueue.global(qos: .utility).async {
            defer { reopened.fulfill() }
            do {
                let loaded = try LanguageConfiguration.load(from: url)
                let loadedDescription = loaded.entries.first?.description
                XCTAssertEqual(loadedDescription, description, file: file, line: line)
                XCTAssertEqual(loadedDescription?.words?.entries.first?.forms.first?.morphemes?.count, morphemeCount,
                               file: file, line: line)
            } catch {
                XCTFail("Could not reopen the configuration: \(error)", file: file, line: line)
            }
        }
        wait(for: [reopened], timeout: 30)
    }
}
