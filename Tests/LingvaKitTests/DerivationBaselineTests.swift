import Foundation
import LingvaKit
import XCTest

final class DerivationBaselineTests: XCTestCase {
    func testMissingAndForeignLexicalIDsReportTheRequestedField() throws {
        let words = try structure(withParadigms: true)
        let rows: [(String, Reference, String, String)] = [
            ("missing entry", .init(entryID: "absent", formID: "base", senseID: "main"),
             "entryID", "unknown entry `absent`"),
            ("missing sense", .init(entryID: "writer", formID: "base", senseID: "absent"),
             "senseID", "sense does not belong to the selected entry"),
            ("foreign sense", .init(entryID: "writer", formID: "base", senseID: "compose"),
             "senseID", "sense does not belong to the selected entry"),
            ("missing form", .init(entryID: "writer", formID: "absent", senseID: "main"),
             "formID", "form does not belong to the selected entry"),
            ("foreign form", .init(entryID: "writer", formID: "past", senseID: "main"),
             "formID", "form does not belong to the selected entry"),
            ("missing cell", .selectingCell(entryID: "writer", cellID: "absent", formID: "base", senseID: "main"),
             "cellID", "cell does not belong to the selected entry"),
            ("foreign cell", .selectingCell(entryID: "writer", cellID: "past", formID: "base", senseID: "main"),
             "cellID", "cell does not belong to the selected entry")
        ]

        try rows.forEach { label, reference, field, reason in
            let sample = try reading(label, reference: reference, spoken: "writer", segmentCount: 4)
            XCTAssertThrowsError(try words.validate(sample), label) {
                XCTAssertEqual($0 as? Grammar.ValidationError,
                               .init(path: ["words", "0", "lexicalReference", field], reason: reason), label)
            }
        }

        let reused = Reference.selectingCell(entryID: "writer", cellID: "base", formID: "base", senseID: "main")
        let wrongSpoken = try reading("wrong-spoken", reference: reused, spoken: "write", segmentCount: 3)
        XCTAssertThrowsError(try words.validate(wrongSpoken)) {
            XCTAssertEqual($0 as? Grammar.ValidationError,
                           .init(path: ["words", "0", "lexicalReference", "formID"],
                                 reason: "phonological forms conflict with the selected form"))
        }
    }

    func testReopeningPreservesEntryLocalReferencesAndAuthoredWritingLinks() throws {
        let language = try language()
        let words = try structure(withParadigms: false)
        let samples = try readings(selectingCells: false)
        let writing = try writing(language: language, words: words, readings: samples)
        let description = try LanguageDescription(language: language, words: words, readings: samples, writing: writing)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let configuration = try LanguageConfiguration(entries: [entry])

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("write-writer.json")
        try configuration.save(to: url)
        let header = try JSONDecoder().decode(Header.self, from: Data(contentsOf: url))
        XCTAssertEqual(header.schemaVersion, 24)
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.entries, [entry])

        let restored = try XCTUnwrap(reopened.entries.first?.description)
        let lexicon = try XCTUnwrap(restored.words)
        let written = try XCTUnwrap(restored.writing)
        XCTAssertEqual(lexicon.entries.map(\.id), ["write", "writer"])
        XCTAssertTrue(lexicon.entries.allSatisfy { $0.paradigm == nil })
        XCTAssertEqual(lexicon.entries.first?.forms.map(\.id), ["base", "past"])
        let wrote = try XCTUnwrap(lexicon.entries.first?.forms.first { $0.id == "past" })
        XCTAssertEqual(wrote.features["tense"], .init(value: .specified("past"), realization: .unasserted))
        XCTAssertNil(wrote.morphemes)
        let referenceBySpelling: [String: Reference] = [
            "write": .init(entryID: "write", formID: "base", senseID: "main"),
            "wrote": .init(entryID: "write", formID: "past", senseID: "compose"),
            "writer": .init(entryID: "writer", formID: "base", senseID: "main")
        ]
        let restoredLanguage = try XCTUnwrap(reopened.languages.first)

        try referenceBySpelling.keys.sorted().forEach { spelling in
            let link = try XCTUnwrap(written.links(for: spelling, in: "latin").first)
            XCTAssertEqual(link.spokenFormIDs, [spelling])
            let sample = try XCTUnwrap(restored.readings.first { $0.id == link.grammaticalReadingID })
            XCTAssertEqual(sample.words.first?.lexicalReference, referenceBySpelling[spelling])
            let projection = try lexicon.project(sample, in: restoredLanguage)
            XCTAssertEqual(projection.analysis.phrase.forms, [spelling])
            XCTAssertEqual(projection.morphemeOccurrenceIDs, ["whole-word"])
        }
    }

    func testSimilarSpellingsAndSpokenSequencesLeaveLexicalSelectionOpen() throws {
        let language = try language()
        let words = try structure(withParadigms: false)
        let withoutReference = try reading("unlinked-writer", reference: nil, spoken: "writer", segmentCount: 4)
        let samples = try readings(selectingCells: false).filter { $0.id != "use-writer" } + [withoutReference]
        let writing = try writing(language: language, words: words, readings: samples, writerReadingID: withoutReference.id)
        let write = try XCTUnwrap(writing.spellings(matching: "write", in: "latin").first)
        let writer = try XCTUnwrap(writing.spellings(matching: "writer", in: "latin").first)
        XCTAssertTrue(writer.text.hasPrefix(write.text))
        XCTAssertEqual(writing.spellings(matching: write.text, in: "latin").map(\.id), ["write"])
        XCTAssertEqual(writing.spellings(matching: writer.text, in: "latin").map(\.id), ["writer"])
        XCTAssertTrue(writing.spellings(matching: "writ", in: "latin").isEmpty)
        let writeSegments = try segments(of: "write", in: language)
        let writerSegments = try segments(of: "writer", in: language)
        XCTAssertEqual(Array(writerSegments.prefix(writeSegments.count)), writeSegments)
        XCTAssertGreaterThan(writerSegments.count, writeSegments.count)
        XCTAssertEqual(writing.links(toSpokenForms: ["write"]).map(\.grammaticalReadingID), ["use-write"])
        XCTAssertEqual(writing.links(toSpokenForms: ["writer"]).map(\.grammaticalReadingID), [withoutReference.id])
        let link = try XCTUnwrap(writing.links(for: writer.id, in: "latin").first)
        let linked = try XCTUnwrap(writing.readings.first { $0.id == link.grammaticalReadingID })
        let inspection = try words.inspectParadigm(on: "word", in: linked)
        XCTAssertNil(inspection.entry)
        XCTAssertNil(inspection.formID)
        XCTAssertNil(inspection.selectedCell)
    }

    func testWroteAndWriterResolveWithinTheirOwnEntriesAndCells() throws {
        let words = try structure(withParadigms: true)
        let samples = try readings(selectingCells: true)
        XCTAssertEqual(samples.map(\.id), ["use-write", "use-wrote", "use-writer"])
        let rows = [
            ("write", "base", "main", "make written marks", "verb", "0", "0"),
            ("write", "past", "compose", "compose a text", "verb", "0", "1"),
            ("writer", "base", "main", "person who writes", "noun", "1", "0")
        ]

        try zip(samples, rows).forEach { sample, row in
            let (entryID, localID, senseID, gloss, wordClass, entryIndex, localIndex) = row
            let result = try words.inspectParadigm(on: "word", in: sample)
            let entry = try XCTUnwrap(result.entry)
            let reference = try XCTUnwrap(sample.words.first?.lexicalReference)
            XCTAssertEqual(entry.id, entryID, sample.id)
            XCTAssertEqual(result.formID, localID, sample.id)
            XCTAssertEqual(result.selectedCell?.id, localID, sample.id)
            XCTAssertEqual(reference.senseID, senseID, sample.id)
            XCTAssertEqual(entry.senses.first { $0.id == senseID }?.gloss, gloss, sample.id)
            let evidence = try XCTUnwrap(result.evidence["word-class"])
            XCTAssertEqual(evidence.value, .specified(wordClass), sample.id)
            XCTAssertEqual(evidence.form?.path, ["entries", entryIndex, "forms", localIndex, "features", "word-class"], sample.id)
            XCTAssertEqual(evidence.cell?.path, ["entries", entryIndex, "paradigm", localIndex, "values", "word-class"], sample.id)
        }

        let wrote = try XCTUnwrap(samples.first { $0.id == "use-wrote" })
        let past = try words.checkFeatures(.init(id: "past-value", require: "tense", allowedValues: ["past"]),
                                           on: "word", in: wrote)
        XCTAssertEqual(past.outcome, .fits)
        XCTAssertEqual(past.requirement.evidence.form?.feature, .init(value: .specified("past"), realization: .unasserted))
        XCTAssertEqual(past.requirement.evidence.cell?.value, "past")
        XCTAssertNil(past.requirement.evidence.occurrence.feature)
    }
}

private extension DerivationBaselineTests {
    struct Header: Decodable {
        let schemaVersion: Int
    }

    typealias Reading = PreparedGrammaticalReading
    typealias Reference = Reading.Word.LexicalReference

    func language() throws -> Language {
        // Segment identities are illustrative. PhonemeFixture supplies placeholder features.
        let phonemes = ["ɹ", "t"].map(PhonemeFixture.consonant(id:)) + ["aɪ", "oʊ", "ɚ"].map(PhonemeFixture.vowel(id:))
        let forms = try [
            PhonologicalForm(id: "write", syllables: [.init(coda: ["t"], nucleus: ["aɪ"], onset: ["ɹ"], stress: .primary)]),
            PhonologicalForm(id: "wrote", syllables: [.init(coda: ["t"], nucleus: ["oʊ"], onset: ["ɹ"], stress: .primary)]),
            PhonologicalForm(id: "writer", syllables: [
                .init(nucleus: ["aɪ"], onset: ["ɹ"], stress: .primary),
                .init(nucleus: ["ɚ"], onset: ["t"], stress: .unstressed)
            ])
        ]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        return try Language(id: "derivation-baseline", name: "English examples",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
    }

    func reading(_ id: String, reference: Reference?, spoken: String, segmentCount: Int) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "phrase-\(id)", forms: [spoken], boundaries: [])
        let word = reference.map { Reading.Word.withLexicalReference(id: "word", reference: $0) } ?? .init(id: "word")
        let whole = Reading.MorphemeOccurrence(id: "whole-word", morphemeID: "whole", grammaticalWordID: word.id,
                                              spans: [.init(wordIndex: 0, segments: 0..<segmentCount)])
        return Reading(id: id, languageID: "derivation-baseline", phrase: phrase, words: [word], morphemes: [whole])
    }

    func readings(selectingCells: Bool) throws -> [Reading] {
        let rows = [("write", "base", "main", "write", 3), ("write", "past", "compose", "wrote", 3),
                    ("writer", "base", "main", "writer", 4)]
        return try rows.map { entryID, formID, senseID, spoken, count in
            let reference: Reference = selectingCells
                ? .selectingCell(entryID: entryID, cellID: formID, formID: formID, senseID: senseID)
                : .init(entryID: entryID, formID: formID, senseID: senseID)
            return try reading("use-\(spoken)", reference: reference, spoken: spoken, segmentCount: count)
        }
    }

    func segments(of id: String, in language: Language) throws -> [String] {
        try XCTUnwrap(language.phonologicalForms[id]).syllables.flatMap { $0.onset + $0.nucleus + $0.coda }
    }

    func structure(withParadigms: Bool) throws -> WordStructure {
        let grammar = try Grammar(languageID: "derivation-baseline", categories: [
            "word-class": ["verb", "noun"], "tense": ["past"]
        ], morphemes: [.init(id: "whole")])
        let forms: [WordForm] = [
            .init(id: "base", features: ["word-class": .init(value: .specified("verb"))], phonologicalFormIDs: ["write"]),
            .init(id: "past", features: ["word-class": .init(value: .specified("verb")), "tense": .init(value: .specified("past"))],
                  phonologicalFormIDs: ["wrote"])
        ]
        let writer = WordForm(id: "base", features: ["word-class": .init(value: .specified("noun"))], phonologicalFormIDs: ["writer"])
        let writeSenses: [WordEntry.Sense] = [.init(id: "main", gloss: "make written marks"), .init(id: "compose", gloss: "compose a text")]
        let writerSenses: [WordEntry.Sense] = [.init(id: "main", gloss: "person who writes")]
        let entries: [WordEntry] = withParadigms ? [
            .withParadigm(id: "write", senses: writeSenses, forms: forms, cells: [
                .init(id: "base", values: ["word-class": "verb"], formIDs: ["base"]),
                .init(id: "past", values: ["word-class": "verb", "tense": "past"], formIDs: ["past"])
            ]),
            .withParadigm(id: "writer", senses: writerSenses, forms: [writer], cells: [
                .init(id: "base", values: ["word-class": "noun"], formIDs: ["base"])
            ])
        ] : [
            .init(id: "write", senses: writeSenses, forms: forms),
            .init(id: "writer", senses: writerSenses, forms: [writer])
        ]
        return try WordStructure(grammar: grammar, entries: entries)
    }

    func writing(
        language: Language, words: WordStructure, readings: [Reading], writerReadingID: String = "use-writer"
    ) throws -> WritingDescription {
        let texts = ["write", "wrote", "writer"]
        let letters = Set(texts.flatMap { $0.map(String.init) }).sorted()
        let system = WritingSystem(id: "latin", direction: .leftToRight,
                                   units: letters.map { .init(id: $0, text: $0) },
                                   spellings: texts.map { .init(id: $0, text: $0, unitIDs: $0.map(String.init)) })
        let links = texts.map {
            WritingDescription.Link(id: "link-\($0)", systemID: system.id, spellingID: $0, spokenFormIDs: [$0],
                                    grammaticalReadingID: $0 == "writer" ? writerReadingID : "use-\($0)")
        }
        return try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
    }
}
