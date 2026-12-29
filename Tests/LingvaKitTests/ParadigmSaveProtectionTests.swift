import Foundation
import LingvaKit
import XCTest

final class ParadigmSaveProtectionTests: XCTestCase {
    func testBareEntryRejectsAParadigmWithoutReadings() throws {
        let language = try language(id: "bare-paradigm")
        let words = try words(in: language, cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["base"])])
        let description = try LanguageDescription(language: language, words: words)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        assertInvalidField(in: language.id, at: ["description", "words", "entries", "0", "paradigm"]) {
            _ = try JSONEncoder().encode(entry)
        }
    }

    func testEmptyAuthoredParadigmCannotBeSilentlyDropped() throws {
        let language = try language(id: "empty-paradigm")
        let words = try words(in: language, cells: [])
        let description = try LanguageDescription(language: language, words: words)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        assertInvalidField(in: language.id, at: ["description", "words", "entries", "0", "paradigm"]) {
            _ = try JSONEncoder().encode(entry)
        }
    }

    func testMixedFileRejectsParadigmFromClauseWordsBeforeReplacingTheDestination() throws {
        let baseline = try version25Entry(id: "saved-grammar")
        let language = try language(id: "clause-paradigm")
        let words = try words(in: language, cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["base"])])
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let description = try LanguageDescription(language: language, clauses: clauses)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let mixed = try LanguageConfiguration(entries: [baseline, entry])

        try withDirectory { directory in
            let destination = directory.appendingPathComponent("mixed.json")
            let original = try saveVersion25(baseline, to: destination)
            assertInvalidField(in: language.id, at: ["data", "1", "description", "words", "entries", "0", "paradigm"]) {
                try mixed.save(to: destination)
            }
            XCTAssertEqual(try Data(contentsOf: destination), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [baseline])
        }
    }

    func testSelectionIsRejectedAtItsReadingPathBeforeReplacingTheDestination() throws {
        let language = try language(id: "selected-cell")
        let words = try words(in: language, cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["base"])])
        let reference = PreparedGrammaticalReading.Word.LexicalReference.selectingCell(
            entryID: "sheep", cellID: "plural", formID: "base"
        )
        let reading = PreparedGrammaticalReading(
            id: "reading", languageID: language.id,
            phrase: try PhonologicalPhrase(id: "phrase", forms: ["sheep"], boundaries: []),
            words: [.withLexicalReference(id: "word", reference: reference)],
            morphemes: [.init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "word",
                              spans: [.init(wordIndex: 0, segments: 0..<1)])]
        )
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let field = ["description", "readings", "0", "words", "0", "lexicalReference", "cellID"]
        assertInvalidField(in: language.id, at: field) {
            _ = try JSONEncoder().encode(entry)
        }

        let baseline = try version25Entry(id: language.id)
        let configuration = try LanguageConfiguration(entries: [entry])
        try withDirectory { directory in
            let destination = directory.appendingPathComponent("single.json")
            let original = try saveVersion25(baseline, to: destination)
            assertInvalidField(in: language.id, at: ["data"] + field) {
                try configuration.save(to: destination)
            }
            XCTAssertEqual(try Data(contentsOf: destination), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [baseline])
        }
    }
}

private extension ParadigmSaveProtectionTests {
    struct Header: Decodable {
        let schemaVersion: Int
    }

    func assertInvalidField(
        in variety: String, at path: [String], file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Void
    ) {
        XCTAssertThrowsError(try body(), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actualPath, _):
                XCTAssertEqual(languageID, variety, file: file, line: line)
                XCTAssertEqual(actualPath, path, file: file, line: line)
            default:
                XCTFail("Expected invalidField, got \(error)", file: file, line: line)
            }
        }
    }

    func language(id: String) throws -> Language {
        let vowel = PhonemeFixture.vowel(id: "i")
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        let syllable = try Syllable(nucleus: [vowel.id], stress: .primary)
        let form = try PhonologicalForm(id: "sheep", syllables: [syllable])
        return try Language(id: id, name: id, phonologicalForms: [form.id: form], phonology: phonology)
    }

    func saveVersion25(_ entry: LanguageConfiguration.Entry, to destination: URL) throws -> Data {
        try LanguageConfiguration(entries: [entry]).save(to: destination)
        let bytes = try Data(contentsOf: destination)
        XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, 25)
        return bytes
    }

    func version25Entry(id: String) throws -> LanguageConfiguration.Entry {
        let language = try language(id: id)
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let grammar = try Grammar.withCatalog(
            languageID: id, categories: ["number": ["pl"]], morphemes: [], catalog: .builtIn,
            selections: [.init(localID: "number", shared: number, values: [.init(localID: "pl", shared: number.builtInValue("plural"))])]
        )
        let words = try WordStructure.withFeatureRules(
            grammar: grammar, entries: [], featureRules: [.init(id: "plural-use", require: "number", allowedValues: ["pl"])]
        )
        let description = try LanguageDescription(language: language, words: words)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func withDirectory(_ body: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try body(directory)
    }

    func words(in language: Language, cells: [WordEntry.ParadigmCell]) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [.init(id: "stem")])
        let entry = WordEntry.withParadigm(id: "sheep", senses: [], forms: [.init(id: "base", phonologicalFormIDs: ["sheep"])],
                                           cells: cells)
        return try WordStructure(grammar: grammar, entries: [entry])
    }
}
