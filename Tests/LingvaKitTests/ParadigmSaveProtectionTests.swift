import Foundation
import LingvaKit
import XCTest

final class ParadigmSaveProtectionTests: XCTestCase {
    func testBareEntryPreservesAuthoredFormStatesAndLocalIDs() throws {
        let language = try language(id: "bare-paradigm")
        let linkedForms = ["base", "variant"].map { WordForm(id: $0, phonologicalFormIDs: ["sheep"]) }
        let cells: [WordEntry.ParadigmCell] = [
            .init(id: "plural", values: ["number": "pl"], formIDs: ["base", "variant"]),
            .init(id: "dual", values: ["number": "du"]),
            .init(id: "paucal", values: ["number": "pc"], availability: .unavailable)
        ]
        let words = try words(in: language, entries: [
            .withParadigm(id: "sheep", senses: [], forms: linkedForms, cells: cells),
            .withParadigm(id: "other", senses: [], forms: linkedForms, cells: [
                .init(id: "plural", values: ["number": "pl"], formIDs: ["variant"])
            ])
        ])
        let entry = try LanguageConfiguration.Entry(language: language, description: .init(language: language, words: words))
        let encoded = try JSONEncoder().encode(entry)
        let reopened = try JSONDecoder().decode(LanguageConfiguration.Entry.self, from: encoded)
        XCTAssertEqual(reopened, entry)
        let restored = try XCTUnwrap(reopened.description?.words)
        let sheep = try XCTUnwrap(restored.entries.first)
        XCTAssertEqual(sheep.formState(for: ["number": "pl"]), .knownForms(["base", "variant"]))
        XCTAssertEqual(sheep.formState(for: ["number": "du"]), .unknownForm)
        XCTAssertEqual(sheep.formState(for: ["number": "pc"]), .unavailable)
        XCTAssertEqual(sheep.formState(for: ["number": "sg"]), .unrecorded)
        XCTAssertEqual(restored.entries.last?.formState(for: ["number": "pl"]), .knownForms(["variant"]))
    }

    func testEmptyAuthoredParadigmRemainsDistinctFromAnOmittedParadigm() throws {
        let language = try language(id: "empty-paradigm")
        let words = try words(in: language, entries: [
            .withParadigm(id: "explicit-empty", senses: [], forms: [], cells: []),
            .init(id: "omitted", senses: [], forms: [])
        ])
        let entry = try LanguageConfiguration.Entry(language: language, description: .init(language: language, words: words))
        try Schema26TestDocument.withDirectory { directory in
            let destination = directory.appendingPathComponent("empty-paradigm.json")
            let bytes = try Schema26TestDocument.save([entry], at: destination, version: 26)
            let reopened = try LanguageConfiguration.load(from: destination)
            XCTAssertEqual(reopened.entries, [entry])
            let entries = try XCTUnwrap(reopened.entries.first?.description?.words?.entries)
            XCTAssertEqual(entries[0].paradigm, [])
            XCTAssertNil(entries[1].paradigm)
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: destination, version: 26), bytes)
        }
    }

    func testSelectionRoundTripsAndAReferenceToAForeignCellReportsItsReadingPath() throws {
        let language = try language(id: "selected-cell")
        let words = try words(in: language, entries: [
            .withParadigm(id: "sheep", senses: [], forms: [.init(id: "base", phonologicalFormIDs: ["sheep"])],
                          cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["base"])]),
            .withParadigm(id: "other", senses: [], forms: [], cells: [
                .init(id: "other-plural", values: ["number": "pl"])
            ])
        ])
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
        let field = ["data", "description", "readings", "0", "words", "0", "lexicalReference", "cellID"]

        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("selected-cell.json")
            let damaged = directory.appendingPathComponent("foreign-cell.json")
            let original = try Schema26TestDocument.save([entry], at: good, version: 26)
            let restored = try XCTUnwrap(LanguageConfiguration.load(from: good).entries.first?.description)
            let loaded = try XCTUnwrap(restored.readings.first)
            let restoredWords = try XCTUnwrap(restored.words)
            XCTAssertEqual(loaded.words.first?.lexicalReference, reference)
            XCTAssertEqual(try restoredWords.project(loaded, in: language), try words.project(reading, in: language))
            try Schema26TestDocument.write(
                Schema26TestDocument.replacing(field, with: "other-plural", in: Schema26TestDocument.object(from: original)), to: damaged
            )
            Schema26TestDocument.assertInvalid(damaged, owner: language.id, path: field, reason: "cell does not belong")
            XCTAssertEqual(try Data(contentsOf: good), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, [entry])
        }
    }
}

private extension ParadigmSaveProtectionTests {
    func language(id: String) throws -> Language {
        let quality = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "i", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        let syllable = try Syllable(nucleus: [vowel.id], stress: .primary)
        let form = try PhonologicalForm(id: "sheep", syllables: [syllable])
        return try Language(id: id, name: id, phonologicalForms: [form.id: form], phonology: phonology)
    }

    func words(in language: Language, entries: [WordEntry]) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["du", "pc", "pl", "sg"]], morphemes: [
            .init(id: "stem")
        ])
        return try WordStructure(grammar: grammar, entries: entries)
    }
}
