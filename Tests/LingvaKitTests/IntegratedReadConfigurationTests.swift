import Foundation
import LingvaKit
import XCTest

final class IntegratedReadConfigurationTests: XCTestCase {
    func testReadKeepsPastAndParticipleDistinctAcrossCollectionRoundTrip() throws {
        let entry = try readEntry()
        // The extra variety and its relation are synthetic collection metadata.
        let related = Language(id: "fixture-dialect", name: "Fixture dialect", phonology: entry.language.phonology,
                               relations: [.init(kind: .dialectOf, targetLanguageID: entry.language.id)])
        let configuration = try LanguageConfiguration(entries: [entry, .init(language: related)])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try configuration.save(to: url)
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.entries, configuration.entries)
        let dialect = try XCTUnwrap(reopened.entries.first { $0.language.id == "fixture-dialect" })
        XCTAssertEqual(dialect.language.relations, [.init(kind: .dialectOf, targetLanguageID: "read-fixture")])
        XCTAssertNil(dialect.description)

        let base = try XCTUnwrap(reopened.entries.first { $0.language.id == "read-fixture" })
        let description = try XCTUnwrap(base.description)
        let words = try XCTUnwrap(description.words)
        let writing = try XCTUnwrap(description.writing)
        XCTAssertEqual(writing.readings, description.readings)
        XCTAssertEqual(writing.spellings(matching: "read", in: "latin").map(\.id), ["read"])
        XCTAssertEqual(writing.links(for: "read", in: "latin").map(\.grammaticalReadingID),
                       ["use-base", "use-past", "use-past-participle"])
        XCTAssertEqual(writing.links(toSpokenForms: ["riːd"]).map(\.grammaticalReadingID), ["use-base"])
        XCTAssertEqual(writing.links(toSpokenForms: ["red"]).map(\.grammaticalReadingID), ["use-past", "use-past-participle"])
        XCTAssertEqual(base.language.phonologicalForms.mapValues { form in
            form.syllables.flatMap { $0.onset + $0.nucleus + $0.coda }
        }, ["riːd": ["r", "iː", "d"], "red": ["r", "e", "d"]])

        let verb = try XCTUnwrap(words.entries.first { $0.id == "read-verb" })
        try description.readings.forEach { reading in
            let token = try XCTUnwrap(reading.words.first)
            let reference = try XCTUnwrap(token.lexicalReference)
            let form = try XCTUnwrap(verb.forms.first { $0.id == reference.formID })
            XCTAssertEqual(reference.entryID, verb.id)
            XCTAssertEqual(reference.senseID, "understand-text")
            XCTAssertEqual(reading.id, "use-\(form.id)")
            XCTAssertEqual(form.features["verb-form"]?.value, .specified(form.id))
            XCTAssertEqual(token.features, form.features)
            let projection = try words.project(reading, in: base.language)
            XCTAssertEqual(projection.analysis.phrase.forms, form.id == "base" ? ["riːd"] : ["red"])
        }
    }
}

private extension IntegratedReadConfigurationTests {
    func readEntry() throws -> LanguageConfiguration.Entry {
        // Cambridge Dictionary, READ (verb, understand), base, past tense and past participle.
        // https://dictionary.cambridge.org/dictionary/english/read?topic=analysing-and-evaluating
        let rows = [(form: "base", spoken: "riːd"), (form: "past", spoken: "red"), (form: "past-participle", spoken: "red")]
        // Segment IDs preserve the pronunciation contrast. The helper supplies placeholder phoneme features.
        let inventory = ["r", "d"].map(PhonemeFixture.consonant(id:)) + ["iː", "e"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        let spokenForms = try ["iː", "e"].map { vowel in
            try PhonologicalForm(id: "r\(vowel)d", syllables: [.init(coda: ["d"], nucleus: [vowel], onset: ["r"], stress: .primary)])
        }
        let language = try Language(id: "read-fixture", name: "English read fixture",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: spokenForms.map { ($0.id, $0) }),
                                    phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": Set(rows.map { $0.form })],
                                  morphemes: [.init(id: "read")])
        let forms = rows.map { row in
            WordForm(id: row.form, features: ["verb-form": .init(value: .specified(row.form))],
                     morphemes: [.init(id: "stem", morphemeID: "read")], phonologicalFormIDs: [row.spoken])
        }
        let verb = WordEntry(id: "read-verb", senses: [.init(id: "understand-text", gloss: "understand written text")], forms: forms)
        let words = try WordStructure(grammar: grammar, entries: [verb])
        let readings = try forms.map { form in
            let phrase = try PhonologicalPhrase(id: "citation-\(form.id)", forms: XCTUnwrap(form.phonologicalFormIDs), boundaries: [])
            return PreparedGrammaticalReading(id: "use-\(form.id)", languageID: language.id, phrase: phrase, words: [
                .withLexicalReference(id: "verb", reference: .init(entryID: verb.id, formID: form.id, senseID: "understand-text"),
                                      features: form.features)
            ], morphemes: [
                .init(id: "stem-token", morphemeID: "read", grammaticalWordID: "verb", spans: [.init(wordIndex: 0, segments: 0..<3)])
            ])
        }
        let system = WritingSystem(id: "latin", direction: .leftToRight,
                                   units: ["r", "ea", "d"].map { .init(id: $0, text: $0) },
                                   spellings: [.init(id: "read", text: "read", unitIDs: ["r", "ea", "d"])])
        let links = readings.map { reading in
            WritingDescription.Link(id: "link-\(reading.id)", systemID: system.id, spellingID: "read",
                                    spokenFormIDs: reading.phrase.forms, grammaticalReadingID: reading.id)
        }
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
        let description = try LanguageDescription(language: language, words: words, readings: readings, writing: writing)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }
}
