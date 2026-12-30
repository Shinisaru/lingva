import Foundation
import LingvaKit
import XCTest

final class IntegratedPairingPerformanceTests: XCTestCase {
    func testReplacingTheJointBundleRejectsEitherLexicalIDOrder() throws {
        try [true, false].forEach { constrainedFirst in
            let entry = try mixedEntry(repeatedCount: 10, constrainedFirst: constrainedFirst)
            try assertJointBundleIsRequired(entry)
        }
    }

    func testReplacingTheJointBundleRejectsWhenRepeatedOwnersAreAlsoLicensed() throws {
        let entry = try mixedEntry(repeatedCount: 10, constrainedFirst: false, licensesRepeatedType: true)
        try assertJointBundleIsRequired(entry)
    }

    func testSameTypeCandidatesWithDifferentFeatureOwnersStillUseAValidMatching() throws {
        let grammar = try Grammar(languageID: "toy", categories: [
            "known-left": ["on"], "known-right": ["on"], "lexical-left": ["on"], "lexical-right": ["on"]
        ], morphemes: [
            .withLicensedBundles(id: "shared", licensedBundles: [
                ["known-left": "on"], ["known-right": "on"],
                ["lexical-left": "on", "known-right": "on"], ["lexical-right": "on", "known-left": "on"]
            ])
        ])
        let form = WordForm(id: "pair", features: [
            "lexical-left": .init(value: .specified("on"), realization: .morpheme("form-a")),
            "lexical-right": .init(value: .specified("on"), realization: .morpheme("form-b"))
        ], morphemes: [
            .init(id: "form-a", morphemeID: "shared"), .init(id: "form-b", morphemeID: "shared")
        ])
        let words = try WordStructure(grammar: grammar, entries: [.init(id: "entry", senses: [], forms: [form])])
        let language = try language(segmentCount: 2)
        let phrase = try PhonologicalPhrase(id: "phrase", forms: ["surface"], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "reading", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: "entry", formID: form.id), features: [
                "known-left": .init(value: .specified("on"), realization: .morpheme("occurrence-a")),
                "known-right": .init(value: .specified("on"), realization: .morpheme("occurrence-b"))
            ])
        ], morphemes: [
            .init(id: "occurrence-a", morphemeID: "shared", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(id: "occurrence-b", morphemeID: "shared", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 1..<2)])
        ])
        // The lexical left value fits only occurrence-b, despite the candidates having the same reusable identity.
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])
        try withConfigurationURL { url in
            try configuration.save(to: url)
            XCTAssertEqual(try LanguageConfiguration.load(from: url).entries, [entry])
        }
    }
}

private extension IntegratedPairingPerformanceTests {
    func assertJointBundleIsRequired(_ entry: LanguageConfiguration.Entry, file: StaticString = #filePath, line: UInt = #line) throws {
        let configuration = try LanguageConfiguration(entries: [entry])
        try withConfigurationURL { url in
            try configuration.save(to: url)
            XCTAssertEqual(try LanguageConfiguration.load(from: url).entries, [entry], file: file, line: line)

            try removeJointBundle(at: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url), file: file, line: line) { error in
                switch error {
                case let LanguageConfigurationError.invalidField(languageID, path, reason):
                    XCTAssertEqual(languageID, "toy", file: file, line: line)
                    XCTAssertEqual(path, ["data", "description", "readings", "0", "words", "0", "features", "B", "value"], file: file, line: line)
                    XCTAssertTrue(reason.contains("incompatible"), file: file, line: line)
                default:
                    XCTFail("Expected a feature incompatibility, received \(error)", file: file, line: line)
                }
            }
        }
    }

    func language(segmentCount: Int) throws -> Language {
        let syllable = try Syllable(nucleus: ["a"], stress: .unannotated)
        let surface = try PhonologicalForm(id: "surface", syllables: Array(repeating: syllable, count: segmentCount))
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        return try Language(id: "toy", name: "Synthetic pairing fixture", phonologicalForms: [surface.id: surface], phonology: phonology)
    }

    func mixedEntry(repeatedCount: Int, constrainedFirst: Bool, licensesRepeatedType: Bool = false) throws -> LanguageConfiguration.Entry {
        let indices = 0..<repeatedCount
        let categories = indices.reduce(into: ["A": Set(["on"]), "B": Set(["on"])]) { values, index in
            values["c-\(index)"] = ["on"]
        }
        // The empty bundle allows each repeated occurrence to have no reading-side feature links.
        let repeatedType = licensesRepeatedType
            ? Grammar.Morpheme.withLicensedBundles(id: "X", licensedBundles: [[:]] + indices.map { ["c-\($0)": "on"] })
            : Grammar.Morpheme(id: "X")
        let grammar = try Grammar(languageID: "toy", categories: categories, morphemes: [
            repeatedType, .withLicensedBundles(id: "Y", licensedBundles: [["A": "on"], ["B": "on"], ["A": "on", "B": "on"]])
        ])
        let constrainedID = constrainedFirst ? "a-y" : "z-y"
        let constrainedPart = WordForm.Morpheme(id: constrainedID, morphemeID: "Y")
        let unrestrictedParts: [WordForm.Morpheme] = indices.map { .init(id: "m-x-\($0)", morphemeID: "X") }
        let formFeatures = indices.reduce(into: [String: PreparedGrammaticalReading.Feature]()) { values, index in
            values["c-\(index)"] = .init(value: .specified("on"), realization: .morpheme("m-x-\(index)"))
        }.merging(["A": .init(value: .specified("on"), realization: .morpheme(constrainedID))]) { existing, _ in existing }
        let parts = constrainedFirst ? [constrainedPart] + unrestrictedParts : unrestrictedParts + [constrainedPart]
        let form = WordForm(id: "form", features: formFeatures, morphemes: parts)
        let words = try WordStructure(grammar: grammar, entries: [.init(id: "entry", senses: [], forms: [form])])
        let language = try language(segmentCount: repeatedCount + 1)
        let phrase = try PhonologicalPhrase(id: "phrase", forms: ["surface"], boundaries: [])
        let unrestrictedOccurrences: [PreparedGrammaticalReading.MorphemeOccurrence] = indices.map { index in
            .init(id: "x-\(index)", morphemeID: "X", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: index..<(index + 1))])
        }
        let reading = PreparedGrammaticalReading(id: "reading", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: "entry", formID: "form"), features: [
                "B": .init(value: .specified("on"), realization: .morpheme("y"))
            ])
        ], morphemes: unrestrictedOccurrences + [
            .init(id: "y", morphemeID: "Y", grammaticalWordID: "word", spans: [
                .init(wordIndex: 0, segments: repeatedCount..<(repeatedCount + 1))
            ])
        ])
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func removeJointBundle(at url: URL) throws {
        var document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        var entry = try XCTUnwrap(document["data"] as? [String: Any])
        var description = try XCTUnwrap(entry["description"] as? [String: Any])
        var words = try XCTUnwrap(description["words"] as? [String: Any])
        var grammar = try XCTUnwrap(words["grammar"] as? [String: Any])
        var morphemes = try XCTUnwrap(grammar["morphemes"] as? [[String: Any]])
        let y = try XCTUnwrap(morphemes.firstIndex { ($0["id"] as? String) == "Y" })
        let bundles = try XCTUnwrap(morphemes[y]["licensedBundles"] as? [[String: String]])
        let separate = bundles.filter { $0.count == 1 }
        XCTAssertEqual(bundles.count, 3)
        XCTAssertEqual(separate.count, 2)
        morphemes[y]["licensedBundles"] = separate
        grammar["morphemes"] = morphemes
        words["grammar"] = grammar
        description["words"] = words
        entry["description"] = description
        document["data"] = entry
        try JSONSerialization.data(withJSONObject: document).write(to: url)
    }

    func withConfigurationURL(_ verify: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }
        try verify(url)
    }
}
