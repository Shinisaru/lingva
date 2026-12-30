import Foundation
import LingvaKit
import XCTest

final class DerivationSaveProtectionTests: XCTestCase {
    func testBareEntryPreservesDerivationsWithoutReadings() throws {
        let language = try language(id: "direct-derivation")
        let linked = try version25Words(in: language).replacingDerivations([link])
        let entry = try configurationEntry(in: language, words: linked)
        let encoded = try JSONEncoder().encode(entry)
        let reopened = try JSONDecoder().decode(LanguageConfiguration.Entry.self, from: encoded)
        XCTAssertEqual(reopened, entry)
        let words = try XCTUnwrap(reopened.description?.words)
        XCTAssertEqual(try words.directBase(of: link.derivedEntryID)?.id, link.baseEntryID)
        XCTAssertEqual(try words.directDerivatives(of: link.baseEntryID).map(\.id), [link.derivedEntryID])
    }

    func testMixedFileReopensDerivationsSuppliedThroughClauses() throws {
        let first = try LanguageConfiguration.Entry(language: language(id: "first-variety"), familyName: "family")
        let language = try language(id: "clause-variety")
        let words = try version25Words(in: language).replacingDerivations([link])
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let linked = try LanguageConfiguration.Entry(
            language: language, description: .init(language: language, clauses: clauses), familyName: "family"
        )

        try Schema26TestDocument.withDirectory { directory in
            let destination = directory.appendingPathComponent("mixed.json")
            _ = try Schema26TestDocument.save([first, linked], at: destination, version: 26)
            let reopened = try LanguageConfiguration.load(from: destination)
            XCTAssertEqual(reopened.entries, [first, linked])
            let description = try XCTUnwrap(reopened.entries.last?.description)
            XCTAssertEqual(description.words?.derivations, [link])
            XCTAssertEqual(description.clauses?.words, description.words)
        }
    }

    func testRemovingDerivationsAfterReopeningRestoresVersion25Bytes() throws {
        let language = try language(id: "single-variety")
        let words = try version25Words(in: language)
        let baseline = try configurationEntry(in: language, words: words)
        let linked = try configurationEntry(in: language, words: words.replacingDerivations([link]))

        try Schema26TestDocument.withDirectory { directory in
            let destination = directory.appendingPathComponent("single.json")
            let original = try Schema26TestDocument.save([baseline], at: destination, version: 25)
            _ = try Schema26TestDocument.save([linked], at: destination, version: 26)
            let reopened = try LanguageConfiguration.load(from: destination)
            XCTAssertEqual(reopened.entries, [linked])

            let loadedWords = try XCTUnwrap(reopened.entries.first?.description?.words)
            let cleared = try loadedWords.replacingDerivations([])
            let restored = try configurationEntry(in: language, words: cleared)
            XCTAssertEqual(try Schema26TestDocument.save([restored], at: destination, version: 25), original)
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [baseline])
            XCTAssertEqual(loadedWords.derivations, [link])
        }
    }

    func testWriteKeepsWroteAsItsPastFormAndWriterAsItsDerivativeAfterReopening() throws {
        // The fixture uses placeholder phoneme features for the recorded segment IDs.
        let vowels = ["aɪ", "oʊ", "ə"].map { id in
            Phoneme(id: id, kind: .vowel(.init(initialQuality: .init(
                height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked
            ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        }
        let consonants = ["r", "t"].map { id in
            Phoneme(id: id, kind: .consonant(.init(
                manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated
            )), phonation: .modal, nasality: .oral, quantity: .unmarked)
        }
        let vowelForms = [("write", "aɪ"), ("wrote", "oʊ")]
        let spoke = try vowelForms.map { id, vowel in
            try PhonologicalForm(id: id, syllables: [.init(coda: ["t"], nucleus: [vowel], onset: ["r"], stress: .primary)])
        } + [try .init(id: "writer", syllables: [
            .init(nucleus: ["aɪ"], onset: ["r"], stress: .primary), .init(nucleus: ["ə"], onset: ["t"], stress: .unstressed)
        ])]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: (vowels + consonants).map { ($0.id, $0) }))
        let language = try Language(id: "write-fixture", name: "WRITE fixture",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: spoke.map { ($0.id, $0) }),
                                    phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "write-stem")])
        let write = WordEntry.withParadigm(id: "write", senses: [.init(id: "main", gloss: "make written marks")], forms: [
            .init(id: "base", phonologicalFormIDs: ["write"]), .init(id: "wrote", phonologicalFormIDs: ["wrote"])
        ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["wrote"])])
        let writer = WordEntry(id: "writer", senses: [.init(id: "main", gloss: "a person who writes")], forms: [
            .init(id: "base", phonologicalFormIDs: ["writer"])
        ])
        let derivation = WordStructure.Derivation(baseEntryID: "write", derivedEntryID: "writer")
        let words = try WordStructure(grammar: grammar, entries: [write, writer]).replacingDerivations([derivation])
        let reading = PreparedGrammaticalReading(
            id: "past-use", languageID: language.id, phrase: try .init(id: "past", forms: ["wrote"], boundaries: []),
            words: [.withLexicalReference(id: "verb", reference: .selectingCell(entryID: "write", cellID: "past", formID: "wrote", senseID: "main"))],
            morphemes: [.init(id: "stem", morphemeID: "write-stem", grammaticalWordID: "verb", spans: [.init(wordIndex: 0, segments: 0..<3)])]
        )
        let entry = try LanguageConfiguration.Entry(language: language, description: .init(language: language, words: words, readings: [reading]))

        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("write.json")
            let bad = directory.appendingPathComponent("bad-derivation.json")
            let bytes = try Schema26TestDocument.save([entry], at: good, version: 26)
            let restored = try XCTUnwrap(LanguageConfiguration.load(from: good).entries.first?.description)
            let loadedWords = try XCTUnwrap(restored.words)
            let loadedReading = try XCTUnwrap(restored.readings.first)
            let inspection = try loadedWords.inspectParadigm(on: "verb", in: loadedReading)
            XCTAssertEqual(inspection.entry, write)
            XCTAssertEqual(inspection.formID, "wrote")
            XCTAssertEqual(inspection.selectedCell?.id, "past")
            XCTAssertEqual(inspection.evidence["tense"]?.value, .specified("past"))
            XCTAssertEqual(try loadedWords.directBase(of: "writer"), write)
            XCTAssertEqual(try loadedWords.directDerivatives(of: "write"), [writer])
            XCTAssertEqual(try loadedWords.project(loadedReading, in: language), try words.project(reading, in: language))

            let field = ["data", "description", "words", "derivations", "0", "baseEntryID"]
            try Schema26TestDocument.write(
                Schema26TestDocument.replacing(field, with: "wrote", in: Schema26TestDocument.object(from: bytes)), to: bad
            )
            Schema26TestDocument.assertInvalid(bad, owner: language.id, path: field, reason: "unknown base entry")
            XCTAssertThrowsError(try Schema26TestDocument.save([
                configurationEntry(in: language, words: loadedWords.replacingDerivations([.init(baseEntryID: "wrote", derivedEntryID: "writer")]))
            ], at: good, version: 26)) {
                XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["derivations", "0", "baseEntryID"])
            }
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, [entry])
        }
    }
}

private extension DerivationSaveProtectionTests {
    var link: WordStructure.Derivation { .init(baseEntryID: "base", derivedEntryID: "derived") }

    func configurationEntry(in language: Language, words: WordStructure) throws -> LanguageConfiguration.Entry {
        try .init(language: language, description: .init(language: language, words: words))
    }

    func language(id: String) throws -> Language {
        let quality = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "i", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        return try Language(id: id, name: id, phonology: Phonology(phonemes: [vowel.id: vowel]))
    }

    func version25Words(in language: Language) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [])
        let entries = [link.baseEntryID, link.derivedEntryID].map { WordEntry(id: $0, senses: [], forms: []) }
        return try WordStructure.withFeatureRules(
            grammar: grammar, entries: entries, featureRules: [.init(id: "plural-use", require: "number", allowedValues: ["pl"])]
        )
    }
}
