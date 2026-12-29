import Foundation
import LingvaKit
import XCTest

final class DictionaryLookupTests: XCTestCase {
    func testArabicAlternativesRemainSeparateBySpellingReadingAndSpeech() throws {
        let description = try XCTUnwrap(arabicEntry().description)
        let unmarked = try XCTUnwrap(description.lookupDictionarySpelling("كتب", in: "arabic").first)
        XCTAssertEqual(unmarked.direction, .rightToLeft)
        XCTAssertEqual(unmarked.links.map(\.link.id), ["plain-active", "plain-passive", "plain-books"])
        XCTAssertEqual(unmarked.links.compactMap { $0.reading?.uses.first?.entryID }, ["write", "write", "book"])
        XCTAssertEqual(unmarked.links.compactMap(\.spokenFormIDs), [["kataba"], ["kutiba"], ["kutub"]])

        let marked = try XCTUnwrap(description.lookupDictionarySpelling("كَتَبَ", in: "arabic").first)
        XCTAssertEqual(marked.spelling.text.unicodeScalars.map(\.value), [0x0643, 0x064E, 0x062A, 0x064E, 0x0628, 0x064E])
        XCTAssertEqual(marked.links.map(\.link.id), ["marked-active"])
        let active = description.lookupDictionarySpeech(["kataba"])
        XCTAssertEqual(active.spellings.map(\.spelling.id), ["plain", "active"])
        XCTAssertEqual(active.readings.map(\.reading.id), ["active"])
        let books = try XCTUnwrap(description.inspectDictionaryEntry("book"))
        XCTAssertEqual(books.spellings.flatMap(\.links).map(\.link.id), ["plain-books", "marked-books"])
    }

    func testDirectSpeechAndUnlinkedSpellingsDoNotAcquireHomophoneSenses() throws {
        let description = try XCTUnwrap(readEntry().description)
        let unlinked = try XCTUnwrap(description.lookupDictionarySpelling("red", in: "latin").first)
        XCTAssertTrue(unlinked.links.isEmpty)

        let read = try XCTUnwrap(description.lookupDictionarySpelling("read", in: "latin").first)
        let direct = try XCTUnwrap(read.links.last)
        XCTAssertEqual(direct.link.id, "speech-only")
        XCTAssertEqual(direct.scope, .speechOnly)
        XCTAssertNil(direct.reading)
        XCTAssertEqual(direct.spokenFormIDs, ["red"])
        let color = try XCTUnwrap(description.inspectDictionaryEntry("red"))
        XCTAssertTrue(color.uses.isEmpty)
        XCTAssertTrue(color.spellings.isEmpty)
        XCTAssertEqual(color.entry.senses, [.init(id: "text", gloss: "the color red")])
        XCTAssertNil(description.inspectDictionaryEntry("missing"))
    }

    func testEntryInspectionDistinguishesFormSpellingAndContextualUses() throws {
        let description = try XCTUnwrap(writeEntry().description)
        let write = try XCTUnwrap(description.inspectDictionaryEntry("write"))
        XCTAssertEqual(write.entry.senses.map(\.id), ["compose"])
        XCTAssertEqual(write.entry.forms.map(\.id), ["base", "past", "past-variant"])
        XCTAssertEqual(write.entry.formState(for: ["tense": "past"]), .knownForms(["past", "past-variant"]))
        XCTAssertEqual(write.directDerivatives.map(\.id), ["writer"])
        XCTAssertNil(write.directBase)
        XCTAssertEqual(write.uses.map(\.readingID), ["isolated", "sentence", "clausal"])
        XCTAssertEqual(write.uses.map { $0.form?.id }, ["past", "past", "past"])
        XCTAssertEqual(write.uses.first { $0.readingID == "sentence" }?.wholeForm?.spokenPositions.map(\.wordIndex), [1])
        XCTAssertEqual(write.spellings.map(\.spelling.text), ["wrote", "I wrote", "Wrote!"])
        XCTAssertEqual(write.spellings.flatMap(\.links).map(\.scope), [.form, .reading, .reading])
        let sentence = try XCTUnwrap(write.spellings.first { $0.spelling.id == "sentence" }?.links.first?.reading)
        XCTAssertEqual(sentence.reading.words.count, 2)
        XCTAssertEqual(sentence.uses.map(\.word.id), ["verb"])

        let writer = try XCTUnwrap(description.inspectDictionaryEntry("writer"))
        XCTAssertEqual(writer.directBase?.id, "write")
        XCTAssertTrue(writer.uses.isEmpty)
        XCTAssertTrue(writer.spellings.isEmpty)
    }

    func testReadKeepsDistinctUsesBySpellingAndPastPronunciation() throws {
        let description = try XCTUnwrap(readEntry().description)
        let spelling = try XCTUnwrap(description.lookupDictionarySpelling("read", in: "latin").first)
        let readingLinks = spelling.links.compactMap(\.reading)
        XCTAssertEqual(readingLinks.map(\.reading.id), ["base", "past", "participle"])
        XCTAssertEqual(readingLinks.flatMap(\.uses).map { $0.cell?.id }, ["base", "past", "participle"])
        XCTAssertEqual(readingLinks.flatMap(\.uses).map { $0.form?.id }, ["base", "shared", "shared"])
        XCTAssertEqual(readingLinks.flatMap(\.uses).map(\.senses), [
            .selected(.init(id: "text", gloss: "understand written text")),
            .candidates([.init(id: "text", gloss: "understand written text"), .init(id: "interpret", gloss: "interpret a sign")]),
            .selected(.init(id: "interpret", gloss: "interpret a sign"))
        ])

        let past = description.lookupDictionarySpeech(["red"])
        XCTAssertEqual(past.readings.map(\.reading.id), ["past", "participle"])
        XCTAssertEqual(past.spellings.flatMap(\.links).map(\.link.id), ["past-link", "participle-link", "speech-only"])
        XCTAssertNil(past.spellings.first?.links.first?.link.spokenFormIDs)
        XCTAssertEqual(past.spellings.first?.links.first?.spokenFormIDs, ["red"])
        XCTAssertEqual(past.forms.map(\.entryID), ["read", "red"])
        XCTAssertEqual(past.forms.map(\.candidateSenses), [
            [.init(id: "text", gloss: "understand written text"), .init(id: "interpret", gloss: "interpret a sign")],
            [.init(id: "text", gloss: "the color red")]
        ])
        XCTAssertEqual(past.forms.first?.candidateCells?.map(\.id), ["past", "participle"])
        XCTAssertNil(past.forms.last?.candidateCells)
        XCTAssertTrue(description.lookupDictionarySpeech([]).readings.isEmpty)
        XCTAssertTrue(description.lookupDictionarySpeech(["red", "red"]).readings.isEmpty)
        XCTAssertEqual(description.inspectDictionaryReading("past"), past.readings[0])
        XCTAssertNil(description.inspectDictionaryReading("missing"))
    }

    func testRepeatedUsesRemainDistinctAndSpeechSearchUsesExactOrderedSequences() throws {
        let original = try readEntry()
        let words = try XCTUnwrap(original.description?.words)
        let phrase = try PhonologicalPhrase(id: "repeated", forms: ["red", "red", "riːd"], boundaries: [.word, .word])
        let refersTo = Reading.Word.LexicalReference.selectingCell(entryID: "read", cellID: "past", formID: "shared")
        let reading = Reading(id: "repeated", languageID: original.language.id, phrase: phrase, words: [
            .withLexicalReference(id: "second", reference: refersTo),
            .init(id: "unlinked"),
            .withLexicalReference(id: "first", reference: refersTo)
        ], morphemes: [
            occurrence("first", at: 0, count: 3), occurrence("second", at: 1, count: 3), occurrence("unlinked", at: 2, count: 3)
        ])
        let description = try LanguageDescription(language: original.language, words: words, readings: [reading])
        let result = description.lookupDictionarySpeech(["red", "red", "riːd"])
        XCTAssertEqual(result.readings.map(\.reading.id), ["repeated"])
        XCTAssertEqual(result.readings.first?.uses.map(\.word.id), ["second", "first"])
        XCTAssertEqual(result.readings.first?.uses.compactMap { $0.morphemes.first?.spans.first?.wordIndex }, [1, 0])
        XCTAssertTrue(result.spellings.isEmpty)
        XCTAssertTrue(description.lookupDictionarySpeech(["red", "riːd", "red"]).readings.isEmpty)
        XCTAssertTrue(description.lookupDictionarySpeech(["red", "riːd"]).readings.isEmpty)
        XCTAssertEqual(description.lookupDictionarySpeech(["red"]).forms.map(\.entryID), ["read", "red"])
    }

    func testScanAndReloadPreserveOrderingBytesAndVarietyOwnership() throws {
        let first = try readEntry()
        let second = try readEntry(id: "related-variety", gloss: "decipher text in the second variety")
        let write = try writeEntry()
        let configuration = try LanguageConfiguration(entries: [first, second, write, arabicEntry()])
        let original = try configuration.entries.map { try XCTUnwrap($0.description) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }
        try configuration.save(to: url)
        let bytes = try Data(contentsOf: url)
        let reopened = try LanguageConfiguration.load(from: url)
        let current = try reopened.entries.map { try XCTUnwrap($0.description) }
        XCTAssertEqual(original, current)
        try reopened.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        zip(original, current).forEach { before, after in
            assertMatchesScan(before)
            assertMatchesScan(after)
            before.words?.entries.forEach { entry in
                XCTAssertEqual(before.inspectDictionaryEntry(entry.id), after.inspectDictionaryEntry(entry.id))
            }
        }
        let firstRead = current[0].lookupDictionarySpelling("read", in: "latin")
        let secondRead = current[1].lookupDictionarySpelling("read", in: "latin")
        XCTAssertEqual(firstRead.first?.languageID, first.language.id)
        XCTAssertEqual(secondRead.first?.languageID, second.language.id)
        XCTAssertEqual(firstRead.first?.links.first?.reading?.uses.first?.senses,
                       .selected(.init(id: "text", gloss: "understand written text")))
        XCTAssertEqual(secondRead.first?.links.first?.reading?.uses.first?.senses,
                       .selected(.init(id: "text", gloss: "decipher text in the second variety")))
    }

    func testSpellingQueriesPreserveCanonicalTextAndSystemLocalIDs() throws {
        let language = try language(id: "unicode", forms: [("e", [], ["e"], [])])
        let first = WritingSystem(id: "first", units: [.init(id: "e", text: "é")], spellings: [
            .init(id: "unlinked", text: "é", unitIDs: ["e"]),
            .init(id: "same", text: "e\u{0301}", unitIDs: ["e"])
        ])
        let second = WritingSystem(id: "second", spellings: [.init(id: "same", text: "é")])
        let writing = try WritingDescription(language: language, systems: [first, second], links: [
            .init(id: "second-link", systemID: second.id, spellingID: "same", spokenFormIDs: ["e"]),
            .init(id: "first-link", systemID: first.id, spellingID: "same", spokenFormIDs: ["e"])
        ])
        let description = try LanguageDescription(language: language, writing: writing)
        let firstMatches = description.lookupDictionarySpelling("é", in: first.id)
        XCTAssertEqual(firstMatches.map(\.spelling.id), ["unlinked", "same"])
        XCTAssertEqual(firstMatches.last?.spelling.text.unicodeScalars.map(\.value), [0x65, 0x301])
        XCTAssertEqual(firstMatches.flatMap(\.links).map(\.link.id), ["first-link"])
        XCTAssertEqual(description.lookupDictionarySpelling("e\u{0301}", in: second.id).flatMap(\.links).map(\.link.id), ["second-link"])
        XCTAssertEqual(description.lookupDictionarySpeech(["e"]).spellings.map(\.systemID), ["first", "second"])
        XCTAssertTrue(description.lookupDictionarySpelling("é", in: "missing").isEmpty)
    }
}

private extension DictionaryLookupTests {
    typealias Link = WritingDescription.Link
    typealias Reading = PreparedGrammaticalReading
    typealias Reference = Reading.Word.LexicalReference
    typealias Speech = (id: String, onset: [String], nucleus: [String], coda: [String])

    func arabicEntry() throws -> LanguageConfiguration.Entry {
        let b = try Syllable(nucleus: ["a"], onset: ["b"], stress: .unannotated)
        let ta = try Syllable(nucleus: ["a"], onset: ["t"], stress: .unannotated)
        let ti = try Syllable(nucleus: ["i"], onset: ["t"], stress: .unannotated)
        let forms = try [
            PhonologicalForm(id: "kataba", syllables: [.init(nucleus: ["a"], onset: ["k"], stress: .primary), ta, b]),
            PhonologicalForm(id: "kutiba", syllables: [.init(nucleus: ["u"], onset: ["k"], stress: .primary), ti, b]),
            PhonologicalForm(id: "kutub", syllables: [
                .init(nucleus: ["u"], onset: ["k"], stress: .primary), .init(coda: ["b"], nucleus: ["u"], onset: ["t"], stress: .unannotated)
            ])
        ]
        let language = try makeLanguage(id: "arabic", forms: forms)
        let rows = [("active", "kataba", "write", "كَتَبَ", 6), ("passive", "kutiba", "write", "كُتِبَ", 6),
                    ("books", "kutub", "book", "كُتُب", 5)]
        let entries = ["write", "book"].map { id in
            WordEntry(id: id, senses: [.init(id: "sense", gloss: id)],
                      forms: rows.filter { $0.2 == id }.map { .init(id: $0.0, phonologicalFormIDs: [$0.1]) })
        }
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        let readings = try rows.map { use, form, entry, _, count in
            try singleReading(use, form: form, reference: .init(entryID: entry, formID: use, senseID: "sense"),
                              languageID: language.id, count: count)
        }
        let system = WritingSystem(id: "arabic", direction: .rightToLeft, spellings: [
            .init(id: "plain", text: "كتب")
        ] + rows.map { .init(id: $0.0, text: $0.3) })
        let links = rows.flatMap { use, _, _, _, _ in
            [
                Link(id: "plain-\(use)", systemID: system.id, spellingID: "plain", grammaticalReadingID: use),
                Link(id: "marked-\(use)", systemID: system.id, spellingID: use, grammaticalReadingID: use)
            ]
        }
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
        let description = try LanguageDescription(language: language, words: words, readings: readings, writing: writing)
        return try .init(language: language, description: description)
    }

    func assertMatchesScan(_ description: LanguageDescription, file: StaticString = #filePath, line: UInt = #line) {
        let writing = description.writing
        let readings = description.readings
        writing?.systems.forEach { system in
            system.spellings.forEach { spelling in
                let result = description.lookupDictionarySpelling(spelling.text, in: system.id)
                let expected = system.spellings.filter { $0.text == spelling.text }
                XCTAssertEqual(result.map(\.spelling), expected, file: file, line: line)
                zip(result, expected).forEach { match, expectedSpelling in
                    let links = writing?.links.filter { $0.systemID == system.id && $0.spellingID == expectedSpelling.id } ?? []
                    XCTAssertEqual(match.links.map(\.link), links, file: file, line: line)
                    zip(match.links, links).forEach { value, link in
                        let reading = readings.first { $0.id == link.grammaticalReadingID }
                        XCTAssertEqual(value.reading?.reading, reading, file: file, line: line)
                        XCTAssertEqual(value.reading?.uses.map(\.word.id), reading?.words.filter { $0.lexicalReference != nil }.map(\.id),
                                       file: file, line: line)
                    }
                }
            }
        }

        let entries = description.words?.entries ?? []
        let sequences = Set(readings.map(\.phrase.forms) + entries.flatMap(\.forms).compactMap(\.phonologicalFormIDs))
        sequences.filter { !$0.isEmpty }.forEach { ids in
            let result = description.lookupDictionarySpeech(ids)
            XCTAssertEqual(result.readings.map(\.reading), readings.filter { $0.phrase.forms == ids }, file: file, line: line)
            XCTAssertEqual(result.forms.map(\.form), entries.flatMap(\.forms).filter { $0.phonologicalFormIDs == ids }, file: file, line: line)
            let links = (writing?.systems ?? []).flatMap { system in
                system.spellings.flatMap { spelling in
                    writing?.links.filter { link in
                        link.systemID == system.id && link.spellingID == spelling.id &&
                            (link.spokenFormIDs ?? readings.first { $0.id == link.grammaticalReadingID }?.phrase.forms) == ids
                    } ?? []
                }
            }
            XCTAssertEqual(result.spellings.flatMap(\.links).map(\.link), links, file: file, line: line)
        }
    }

    func language(id: String, forms: [Speech]) throws -> Language {
        let forms = try forms.map { row in
            try PhonologicalForm(id: row.id, syllables: [.init(coda: row.coda, nucleus: row.nucleus, onset: row.onset, stress: .primary)])
        }
        return try makeLanguage(id: id, forms: forms)
    }

    func makeLanguage(id: String, forms: [PhonologicalForm]) throws -> Language {
        // IDs denote the supplied segments. The shared fixtures supply placeholder features.
        let syllables = forms.flatMap(\.syllables)
        let vowels = Set(syllables.flatMap(\.nucleus)).map(PhonemeFixture.vowel(id:))
        let consonants = Set(syllables.flatMap { $0.onset + $0.coda }).map(PhonemeFixture.consonant(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: (vowels + consonants).map { ($0.id, $0) }))
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func occurrence(_ word: String, at index: Int, count: Int) -> Reading.MorphemeOccurrence {
        .init(id: "\(word)-stem", morphemeID: "stem", grammaticalWordID: word, spans: [.init(wordIndex: index, segments: 0..<count)])
    }

    func readEntry(id: String = "english-read", gloss: String = "understand written text") throws -> LanguageConfiguration.Entry {
        let language = try language(id: id, forms: [("riːd", ["r"], ["iː"], ["d"]), ("red", ["r"], ["ɛ"], ["d"])])
        let uses = ["base", "past", "participle"]
        let entry = WordEntry.withParadigm(id: "read", senses: [.init(id: "text", gloss: gloss), .init(id: "interpret", gloss: "interpret a sign")],
                                          forms: [.init(id: "base", phonologicalFormIDs: ["riːd"]), .init(id: "shared", phonologicalFormIDs: ["red"])],
                                          cells: uses.map { .init(id: $0, values: ["use": $0], formIDs: [$0 == "base" ? "base" : "shared"]) })
        let red = WordEntry(id: "red", senses: [.init(id: "text", gloss: "the color red")], forms: [.init(id: "base", phonologicalFormIDs: ["red"])])
        let grammar = try Grammar(languageID: language.id, categories: ["use": Set(uses)], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [entry, red])
        let readings = try uses.map { use in
            let sense = use == "base" ? "text" : (use == "participle" ? "interpret" : nil)
            return try singleReading(use, form: use == "base" ? "riːd" : "red",
                                     reference: .selectingCell(entryID: "read", cellID: use, formID: use == "base" ? "base" : "shared",
                                                               senseID: sense), languageID: language.id, count: 3)
        }
        let system = WritingSystem(id: "latin", spellings: [.init(id: "read", text: "read"), .init(id: "unlinked", text: "red")])
        let links = readings.map { reading in
            Link(id: "\(reading.id)-link", systemID: system.id, spellingID: "read",
                 spokenFormIDs: reading.id == "base" ? reading.phrase.forms : nil, grammaticalReadingID: reading.id)
        } + [.init(id: "speech-only", systemID: system.id, spellingID: "read", spokenFormIDs: ["red"])]
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
        return try .init(language: language, description: LanguageDescription(language: language, words: words, readings: readings, writing: writing))
    }

    func singleReading(_ id: String, form: String, reference: Reference, languageID: String, count: Int) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "speech-\(id)", forms: [form], boundaries: [])
        return .init(id: id, languageID: languageID, phrase: phrase,
                     words: [.withLexicalReference(id: "word", reference: reference)], morphemes: [occurrence("word", at: 0, count: count)])
    }

    func writeEntry() throws -> LanguageConfiguration.Entry {
        let language = try language(id: "english-write", forms: [
            ("write", ["r"], ["aɪ"], ["t"]), ("wrote", ["r"], ["oʊ"], ["t"]), ("I", [], ["aɪ"], [])
        ])
        let entry = WordEntry.withParadigm(id: "write", senses: [.init(id: "compose", gloss: "compose text")], forms: [
            .init(id: "base", phonologicalFormIDs: ["write"]), .init(id: "past", phonologicalFormIDs: ["wrote"]), .init(id: "past-variant")
        ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["past", "past-variant"])])
        let writer = WordEntry(id: "writer", senses: [.init(id: "person", gloss: "someone who writes")], forms: [.init(id: "base")])
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [entry, writer]).replacingDerivations([
            .init(baseEntryID: "write", derivedEntryID: "writer")
        ])
        let reference = Reference.selectingCell(entryID: "write", cellID: "past", formID: "past", senseID: "compose")
        let isolated = try singleReading("isolated", form: "wrote", reference: reference, languageID: language.id, count: 3)
        let clausal = try singleReading("clausal", form: "wrote", reference: reference, languageID: language.id, count: 3)
        let phrase = try PhonologicalPhrase(id: "sentence-speech", forms: ["I", "wrote"], boundaries: [.word])
        let sentence = Reading(id: "sentence", languageID: language.id, phrase: phrase, words: [
            .init(id: "speaker"), .withLexicalReference(id: "verb", reference: reference)
        ], morphemes: [occurrence("speaker", at: 0, count: 1)])
        let coverage: [String: [WordStructure.WholeFormCoverage]] = [
            sentence.id: [.init(grammaticalWordID: "verb", spokenPositions: [.init(readingID: sentence.id, wordIndex: 1)])]
        ]
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let clause = ClauseReading(grammarReading: clausal, clauses: [.init(id: "one-word-clause", predicateWordID: "word")])
        let readings = [isolated, sentence, clausal]
        let system = WritingSystem(id: "latin", spellings: [
            .init(id: "isolated", text: "wrote"), .init(id: "sentence", text: "I wrote"), .init(id: "clausal", text: "Wrote!")
        ])
        let links = readings.map {
            Link(id: "\($0.id)-link", systemID: system.id, spellingID: $0.id, grammaticalReadingID: $0.id)
        }
        let writing = try WritingDescription.withWholeFormCoverage(language: language, words: words, systems: [system],
                                                                  readings: readings, links: links, wholeFormsByReadingID: coverage)
        let description = try LanguageDescription.withWholeFormCoverage(language: language, clauses: clauses, readings: readings,
                                                                        clauseReadings: [clause], writing: writing,
                                                                        wholeFormsByReadingID: coverage)
        return try .init(language: language, description: description)
    }
}
