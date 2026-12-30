import Foundation
import LingvaKit
import XCTest

final class DictionarySpellingTests: XCTestCase {
    func testArabicAlternativesAndLogicalMarkPositionsSurviveReload() throws {
        try withReopened([arabicEntry()]) { descriptions in
            let description = descriptions[0]
            let plain = try XCTUnwrap(description.lookupDictionarySpelling("كتب", in: "writing").first)
            XCTAssertEqual(plain.direction, .rightToLeft)
            XCTAssertEqual(plain.links.map(\.link.id), ["plain-active", "plain-passive", "plain-books"])
            XCTAssertEqual(plain.links.compactMap(\.spokenFormIDs), [["kataba"], ["kutiba"], ["kutub"]])
            XCTAssertEqual(plain.links.compactMap { $0.reading?.uses.first?.entryID }, ["write", "write", "book"])
            XCTAssertTrue(plain.links.allSatisfy(\.alignments.isEmpty))
            let marked = try XCTUnwrap(description.lookupDictionarySpelling("كَتَبَ", in: "writing").first)
            XCTAssertEqual(marked.spelling.unitIDs, ["ك", "َ", "ت", "َ", "ب", "َ"])
            let link = try XCTUnwrap(marked.links.first)
            let group = try XCTUnwrap(link.alignment(for: .reading(readingID: "active", grammaticalWordID: "word"))?.groups.first)
            XCTAssertEqual(group.unitPositions, [3, 1, 5])
            XCTAssertEqual(group.target, .segments([1, 3, 5].map { .init(linkID: "marked-active", formIndex: 0, segments: $0..<($0 + 1)) }))
            XCTAssertEqual(description.lookupDictionarySpeech(["kataba"]).spellings.map(\.spelling.id), ["plain", "active"])
        }
    }

    func testCatxExceptionKeepsItsEntryRestrictionWithoutCreatingALexicalUse() throws {
        let fixture = try SavedSpellingFixture.plurals()
        let grammar = try Grammar(languageID: fixture.language.id, categories: [:], morphemes: [])
        let cat = WordEntry(id: "CAT", senses: [.init(id: "animal", gloss: "cat")],
                            forms: [.init(id: "plural", phonologicalFormIDs: ["cats"])])
        let words = try WordStructure(grammar: grammar, entries: [cat])
        let regular: [Alternative] = [
            .init(unitTexts: ["s"], target: .segments(["s"])), .init(unitTexts: ["e", "s"], target: .segments(["ɪ", "z"]))
        ]
        let local: [Alternative] = [.init(unitTexts: ["x"], target: .silent), .init(unitTexts: ["x"], target: .segments(["s"]))]
        let rule = Convention(id: "plural", languageID: fixture.language.id, systemID: fixture.system.id,
                              entryIDs: ["CAT", "BUS"], conditions: ["number": "plural"], alternatives: regular, exceptions: [
                                .init(id: "cat-x", entryID: cat.id, linkID: "catx", alternatives: local)
                              ])
        let writing = try WritingDescription.withSpellingEvidence(
            language: fixture.language, words: words, systems: [fixture.system], links: fixture.links, conventions: [rule],
            alignments: [fixture.directAlignment(linkID: "catx", units: [3], segments: 3..<4)]
        )
        let description = try LanguageDescription(language: fixture.language, words: words, writing: writing)
        let entry = try LanguageConfiguration.Entry(language: fixture.language, description: description)
        try withReopened([entry]) { descriptions in
            let description = descriptions[0]
            let spelling = try XCTUnwrap(description.lookupDictionarySpelling("catx", in: fixture.system.id).first)
            let link = try XCTUnwrap(spelling.links.first)
            let visible = try XCTUnwrap(link.conventions.first)
            XCTAssertEqual(visible.alternatives, regular)
            XCTAssertEqual(visible.conditions, ["number": "plural"])
            XCTAssertEqual(visible.entryIDs, ["CAT", "BUS"])
            XCTAssertEqual(visible.exceptions.map(\.alternatives), [local])
            XCTAssertEqual(visible.exceptions.map(\.entryID), ["CAT"])
            XCTAssertEqual(visible.exceptions.map(\.linkID), ["catx"])
            XCTAssertEqual(link.scope, .speechOnly)
            XCTAssertNil(link.reading)
            let spoken = description.lookupDictionarySpeech(["cats"])
            XCTAssertEqual(spoken.forms.map(\.candidateSenses), [cat.senses])
            let links = spoken.spellings.flatMap(\.links)
            XCTAssertEqual(links.map(\.link.id), ["cats", "catx"])
            XCTAssertEqual(links.map { $0.conventions.flatMap(\.exceptions).map(\.id) }, [[], ["cat-x"]])
            XCTAssertEqual(links.last, link)
            let inspection = try XCTUnwrap(description.inspectDictionaryEntry(cat.id))
            XCTAssertTrue(inspection.uses.isEmpty)
            XCTAssertTrue(inspection.spellings.isEmpty)
        }
    }

    func testKneeRetainsExplicitSilenceAndLeavesUnalignedPositionsUnspecified() throws {
        let fixture = try SavedSpellingFixture.singleReading(
            linkID: "knee", text: "knee", units: ["k", "n", "e", "e"], direction: .leftToRight,
            syllable: .init(nucleus: ["iː"], onset: ["n"], stress: .primary)
        )
        let links = ["silent", "partial", "none"].map {
            WritingDescription.Link(id: $0, systemID: fixture.system.id, spellingID: "knee", grammaticalReadingID: "reading-knee")
        }
        let rule = Convention(id: "knee-k", languageID: fixture.language.id, systemID: fixture.system.id,
                              alternatives: [.init(unitTexts: ["k"], target: .silent)])
        let target = StoredAlignment.Target.reading(readingID: "reading-knee", grammaticalWordID: "token")
        let records = links.dropLast().map { link in
            let vowel = Alignment.Group(unitPositions: [3], target: .segments([
                .init(linkID: link.id, formIndex: 0, segments: 1..<2)
            ]))
            let groups: [Alignment.Group] = link.id == "silent" ? [.init(unitPositions: [0], target: .silent), vowel] : [vowel]
            return fixture.storedAlignment(linkID: link.id, target: target, groups: groups)
        }
        let entry = try SavedSpellingFixture(claims: [:], language: fixture.language, links: links, readings: fixture.readings,
                                            system: fixture.system, words: fixture.words).makeEntry(conventions: [rule], alignments: records)
        try withReopened([entry]) { descriptions in
            let links = descriptions[0].lookupDictionarySpelling("knee", in: fixture.system.id).flatMap(\.links)
            XCTAssertEqual(links.map(\.link.id), ["silent", "partial", "none"])
            XCTAssertEqual(links.map { $0.alignment(for: target)?.groups.first { $0.unitPositions == [0] }?.target }, [.silent, nil, nil])
            XCTAssertEqual(links.map { $0.alignment(for: target)?.groups.map(\.unitPositions) }, [[[0], [3]], [[3]], nil])
            XCTAssertTrue(links.allSatisfy { $0.alignment(for: .direct) == nil && $0.reading?.uses.isEmpty == true })
        }
    }

    func testReadKeepsPastExceptionAndWordOccurrencesOnTheirOwnTargets() throws {
        let entries = try [readEntry(id: "read-one", vowel: "iː"), readEntry(id: "read-two", vowel: "ɛ")]
        try withReopened(entries) { descriptions in
            try zip(descriptions, ["iː", "ɛ"]).forEach { description, vowel in
                let read = description.lookupDictionarySpelling("read", in: "writing").flatMap(\.links)
                XCTAssertEqual(read.compactMap { $0.reading?.reading.id }, ["base", "past", "participle"])
                XCTAssertEqual(read.flatMap { $0.reading?.uses.map(\.senses) ?? [] }, [
                    .selected(.init(id: "text", gloss: description.languageID)),
                    .candidates([.init(id: "text", gloss: description.languageID)]),
                    .candidates([.init(id: "text", gloss: description.languageID)])
                ])
                XCTAssertEqual(read.map { $0.conventions.flatMap(\.exceptions).map(\.linkID) }, [[], ["past"], []])
                XCTAssertEqual(read.first?.conventions.first?.alternatives.first?.target, .segments([vowel]))
                XCTAssertEqual(read.first?.conventions.first?.languageID, description.languageID)
                let base = try XCTUnwrap(read.first)
                XCTAssertEqual(base.alignment(for: .direct)?.groups.map(\.unitPositions), [[0]])
                XCTAssertEqual(base.alignment(for: .reading(readingID: "base", grammaticalWordID: "verb"))?.groups.map(\.unitPositions), [[1]])

                let pastSpeech = description.lookupDictionarySpeech(["red"])
                XCTAssertEqual(pastSpeech.readings.map(\.reading.id), ["past", "participle"])
                XCTAssertEqual(pastSpeech.spellings.flatMap(\.links).map(\.link.id), ["past", "participle"])
                let sentence = try XCTUnwrap(description.lookupDictionarySpelling("read read", in: "writing").first?.links.first)
                let first = StoredAlignment.Target.reading(readingID: "mixed", grammaticalWordID: "first")
                let second = StoredAlignment.Target.reading(readingID: "mixed", grammaticalWordID: "second")
                XCTAssertEqual(sentence.scope, .reading)
                XCTAssertEqual(sentence.alignments.map(\.target), [second, .direct, first])
                XCTAssertEqual(sentence.alignment(for: first)?.groups.first?.target,
                               .segments([.init(linkID: "mixed", formIndex: 0, segments: 1..<2)]))
                XCTAssertEqual(sentence.alignment(for: second)?.groups.first?.target,
                               .segments([.init(linkID: "mixed", formIndex: 1, segments: 1..<2)]))
                XCTAssertEqual(sentence.alignment(for: second)?.groups.map(\.unitPositions), [[5]])
                XCTAssertEqual(sentence.reading?.uses.last?.wholeForm?.spokenPositions.map(\.wordIndex), [1])
                let inspection = try XCTUnwrap(description.inspectDictionaryEntry("read"))
                XCTAssertEqual(inspection.spellings.map(\.spelling.text), ["read", "read read"])
                XCTAssertEqual(inspection.spellings.last?.links.first?.alignments.map(\.target), [.direct, first])
                XCTAssertEqual(description.inspectDictionaryEntry("other")?.spellings.first?.links.first?.alignments.map(\.target), [second, .direct])

                let otherSystem = try XCTUnwrap(description.lookupDictionarySpelling("read", in: "other-system").first?.links.first)
                XCTAssertEqual(otherSystem.link.spellingID, base.link.spellingID)
                XCTAssertEqual(otherSystem.conventions.map(\.id), ["other-only"])
                XCTAssertEqual(otherSystem.alignments.map(\.target), [.direct])
                XCTAssertNil(otherSystem.reading)
            }
        }
    }
}

private extension DictionarySpellingTests {
    typealias Alignment = WritingDescription.SpellingAlignment
    typealias Alternative = WritingDescription.SpellingConvention.Alternative
    typealias Convention = WritingDescription.SpellingConvention
    typealias Link = WritingDescription.Link
    typealias Reading = PreparedGrammaticalReading
    typealias StoredAlignment = WritingDescription.StoredAlignment

    func arabicEntry() throws -> LanguageConfiguration.Entry {
        let rows = [
            (use: "active", form: "kataba", entry: "write", segments: ["k", "a", "t", "a", "b", "a"], marks: ["َ", "َ", "َ"]),
            (use: "passive", form: "kutiba", entry: "write", segments: ["k", "u", "t", "i", "b", "a"], marks: ["ُ", "ِ", "َ"]),
            (use: "books", form: "kutub", entry: "book", segments: ["k", "u", "t", "u", "b"], marks: ["ُ", "ُ", ""])
        ]
        let forms = try rows.map { row in
            let last: [Syllable] = try row.segments.count == 6 ? [.init(nucleus: [row.segments[5]], onset: ["b"], stress: .unannotated)] : []
            let syllables: [Syllable] = try [
                .init(nucleus: [row.segments[1]], onset: ["k"], stress: .primary),
                .init(coda: last.isEmpty ? ["b"] : [], nucleus: [row.segments[3]], onset: ["t"], stress: .unannotated)
            ]
            return try PhonologicalForm(id: row.form, syllables: syllables + last)
        }
        let inventory = ["k", "t", "b"].map(PhonemeFixture.consonant(id:)) + ["a", "i", "u"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        let language = try Language(id: "ar-spelling-evidence", name: "Arabic spelling fixture",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        let entries = ["write", "book"].map { id in
            WordEntry(id: id, senses: [.init(id: "sense", gloss: id)],
                      forms: rows.filter { $0.entry == id }.map { .init(id: $0.use, phonologicalFormIDs: [$0.form]) })
        }
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        let readings = try rows.map { row in
            let phrase = try PhonologicalPhrase(id: row.use, forms: [row.form], boundaries: [])
            return Reading(id: row.use, languageID: language.id, phrase: phrase, words: [
                .withLexicalReference(id: "word", reference: .init(entryID: row.entry, formID: row.use, senseID: "sense"))
            ], morphemes: [.init(id: "stem", morphemeID: "stem", grammaticalWordID: "word",
                                 spans: [.init(wordIndex: 0, segments: 0..<row.segments.count)])])
        }
        let letters = ["ك", "ت", "ب"]
        let system = WritingSystem(id: "writing", direction: .rightToLeft,
                                   units: (letters + ["َ", "ُ", "ِ"]).map { .init(id: $0, text: $0) },
                                   spellings: [.init(id: "plain", text: letters.joined(), unitIDs: letters)] + rows.map { row in
            let units = zip(letters, row.marks).flatMap { letter, mark in mark.isEmpty ? [letter] : [letter, mark] }
            return .init(id: row.use, text: units.joined(), unitIDs: units)
        })
        let links = rows.flatMap { row in
            [Link(id: "plain-\(row.use)", systemID: system.id, spellingID: "plain", grammaticalReadingID: row.use),
             Link(id: "marked-\(row.use)", systemID: system.id, spellingID: row.use, grammaticalReadingID: row.use)]
        }
        let group = Alignment.Group(unitPositions: [3, 1, 5], target: .segments([1, 3, 5].map {
            .init(linkID: "marked-active", formIndex: 0, segments: $0..<($0 + 1))
        }))
        let active = StoredAlignment(alignment: .init(languageID: language.id, linkID: "marked-active", groups: [group]),
                                     target: .reading(readingID: "active", grammaticalWordID: "word"))
        let convention = Convention(id: "marks", languageID: language.id, systemID: system.id,
                                    alternatives: [.init(unitTexts: ["َ", "َ", "َ"], target: .segments(["a", "a", "a"]))])
        let writing = try WritingDescription.withSpellingEvidence(language: language, words: words, systems: [system], readings: readings,
                                                                 links: links, conventions: [convention], alignments: [active])
        return try .init(language: language, description: .init(language: language, words: words, readings: readings, writing: writing))
    }

    func assertMatchesScan(_ description: LanguageDescription) throws {
        let writing = try XCTUnwrap(description.writing)
        func compare(_ actual: [LanguageDescription.DictionarySpellingMatch], _ expected: [(WritingSystem, WritingSystem.Spelling, [Link])],
                     entryID: String? = nil) {
            XCTAssertEqual(actual.map(\.languageID), expected.map { _ in description.languageID })
            XCTAssertEqual(actual.map(\.systemID), expected.map { $0.0.id })
            XCTAssertEqual(actual.map(\.spelling), expected.map { $0.1 })
            XCTAssertEqual(actual.map { $0.links.map(\.link) }, expected.map { $0.2 })
            actual.flatMap(\.links).forEach { result in
                let destination = description.readings.first { $0.id == result.link.grammaticalReadingID }
                let allowedWords = destination?.words.filter { $0.lexicalReference?.entryID == entryID }.map(\.id) ?? []
                let aligned = writing.alignments.filter { record in
                    guard record.alignment.linkID == result.link.id else { return false }
                    switch record.target {
                    case .direct: return true
                    case let .reading(_, wordID): return entryID == nil || allowedWords.contains(wordID)
                    }
                }
                XCTAssertEqual(result.alignments, aligned)
                let declarations = writing.conventions.filter { $0.systemID == result.link.systemID }
                XCTAssertEqual(result.conventions.map(\.id), declarations.map(\.id))
                XCTAssertEqual(result.conventions.map(\.entryIDs), declarations.map(\.entryIDs))
                XCTAssertEqual(result.conventions.map(\.conditions), declarations.map(\.conditions))
                XCTAssertEqual(result.conventions.map(\.alternatives), declarations.map(\.alternatives))
                XCTAssertEqual(result.conventions.map(\.exceptions), declarations.map { rule in
                    rule.exceptions.filter { $0.linkID == result.link.id }
                })
            }
        }
        let rows = writing.systems.flatMap { system in
            system.spellings.map { spelling in
                (system, spelling, writing.links.filter { $0.systemID == system.id && $0.spellingID == spelling.id })
            }
        }
        rows.forEach { system, spelling, _ in
            compare(description.lookupDictionarySpelling(spelling.text, in: system.id),
                    rows.filter { $0.0.id == system.id && $0.1.text == spelling.text })
        }
        let sequences = writing.links.compactMap { link in
            link.spokenFormIDs ?? description.readings.first { $0.id == link.grammaticalReadingID }?.phrase.forms
        }
        sequences.forEach { sequence in
            let expected = rows.compactMap { system, spelling, links -> (WritingSystem, WritingSystem.Spelling, [Link])? in
                let matches = links.filter { link in
                    let reading = description.readings.first { $0.id == link.grammaticalReadingID }
                    return (link.spokenFormIDs ?? reading?.phrase.forms) == sequence
                }
                return matches.isEmpty ? nil : (system, spelling, matches)
            }
            compare(description.lookupDictionarySpeech(sequence).spellings, expected)
        }
        description.words?.entries.forEach { entry in
            let expected = rows.compactMap { system, spelling, links -> (WritingSystem, WritingSystem.Spelling, [Link])? in
                let matches = links.filter { link in
                    description.readings.first { $0.id == link.grammaticalReadingID }?.words.contains {
                        $0.lexicalReference?.entryID == entry.id
                    } == true
                }
                return matches.isEmpty ? nil : (system, spelling, matches)
            }
            compare(description.inspectDictionaryEntry(entry.id)?.spellings ?? [], expected, entryID: entry.id)
        }
    }

    func readEntry(id: String, vowel: String) throws -> LanguageConfiguration.Entry {
        let source = try SavedSpellingFixture.read()
        let original = try XCTUnwrap(source.words)
        let read = try XCTUnwrap(original.entries.first)
        let sense = WordEntry.Sense(id: "text", gloss: id)
        let entries: [WordEntry] = [
            .withParadigm(id: read.id, senses: [sense], forms: read.forms, cells: try XCTUnwrap(read.paradigm)),
            .init(id: "other", senses: [.init(id: "text", gloss: "other entry")], forms: [.init(id: "shared", phonologicalFormIDs: ["red"])])
        ]
        let language = try Language(id: id, name: id, phonologicalForms: source.language.phonologicalForms, phonology: source.language.phonology)
        let grammar = try Grammar(languageID: id, categories: original.grammar.categories, morphemes: original.grammar.morphemes.values.sorted { $0.id < $1.id })
        let words = try WordStructure(grammar: grammar, entries: entries)
        let readings = try source.readings.map { reading in
            let selected: [Reading.Word]
            switch reading.id {
            case "base":
                selected = [.withLexicalReference(id: "verb", reference: .selectingCell(entryID: read.id, cellID: "base", formID: "base", senseID: sense.id))]
            case "mixed":
                selected = [try XCTUnwrap(reading.words.first),
                            .withLexicalReference(id: "second", reference: .init(entryID: "other", formID: "shared"))]
            default:
                selected = reading.words
            }
            return Reading(id: reading.id, languageID: id, phrase: reading.phrase, words: selected, morphemes: reading.morphemes)
        }
        let otherSystem = WritingSystem(id: "other-system", units: source.system.units, spellings: Array(source.system.spellings.prefix(1)))
        let past = Alternative(unitTexts: ["ea"], target: .segments(["ɛ"]))
        let rule = Convention(id: "read-vowel", languageID: id, systemID: source.system.id, entryIDs: ["read"],
                              conditions: ["verb-form": "past"], alternatives: [.init(unitTexts: ["ea"], target: .segments([vowel]))],
                              exceptions: [.init(id: "past-exception", entryID: "read", linkID: "past", alternatives: [past])])
        let otherRule = Convention(id: "other-only", languageID: id, systemID: otherSystem.id, alternatives: [past])
        let links = source.links.map {
            $0.id == "mixed"
                ? Link(id: $0.id, systemID: $0.systemID, spellingID: $0.spellingID, spokenFormIDs: ["red", "red"], grammaticalReadingID: "mixed")
                : $0
        } + [.init(id: "other-link", systemID: otherSystem.id, spellingID: "read", spokenFormIDs: ["riːd"])]
        let fixture = SavedSpellingFixture(claims: source.claims, language: language, links: links, readings: readings,
                                          system: source.system, words: words)
        let alignments = [
            fixture.readingAlignment(linkID: "mixed", wordID: "second", units: [5], formIndex: 1, segments: 1..<2),
            fixture.directAlignment(linkID: "mixed", units: [0], segments: 0..<1),
            fixture.readingAlignment(linkID: "mixed", wordID: "first", units: [1], segments: 1..<2),
            fixture.directAlignment(linkID: "base", units: [0], segments: 0..<1),
            fixture.directAlignment(linkID: "other-link", units: [0], segments: 0..<1)
        ] + ["base", "past", "participle"].map { fixture.readingAlignment(linkID: $0, wordID: "verb", units: [1], segments: 1..<2) }
        let writing = try WritingDescription.withSpellingEvidence(
            language: language, words: words, systems: [source.system, otherSystem], readings: readings, links: links,
            wholeFormsByReadingID: source.claims, conventions: [otherRule, rule], alignments: alignments
        )
        let description = try LanguageDescription.withWholeFormCoverage(language: language, words: words, readings: readings,
                                                                        writing: writing, wholeFormsByReadingID: source.claims)
        return try .init(language: language, description: description)
    }

    func withReopened(_ entries: [LanguageConfiguration.Entry], verify: ([LanguageDescription]) throws -> Void) throws {
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("spelling.json")
            let bytes = try Schema26TestDocument.save(entries, at: url, version: 29)
            let loaded = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(loaded.entries, entries)
            try [entries, loaded.entries].forEach { entries in
                let descriptions = try entries.map { try XCTUnwrap($0.description) }
                try descriptions.forEach(assertMatchesScan)
                try verify(descriptions)
            }
            try loaded.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}
