import Foundation
import LingvaKit
import XCTest

final class PerformancePreparationTests: XCTestCase {
    func testBoundedLookupsAndUsageMatchDirectScansAcrossSchema32RoundTrips() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        try [1, 8, 24].forEach { size in
            let configuration = try LanguageConfiguration(entries: [
                makeVariety(id: "bounded-a", acceptedRegister: "formal", size: size),
                makeVariety(id: "bounded-b", acceptedRegister: "informal", size: size)
            ])
            let initial = directory.appendingPathComponent("initial-\(size).json")
            let resave = directory.appendingPathComponent("resave-\(size).json")
            try check(configuration, size: size)
            try configuration.save(to: initial)
            let original = try Data(contentsOf: initial)
            XCTAssertEqual(try JSONDecoder().decode(Header.self, from: original).schemaVersion, 32)
            let reopened = try LanguageConfiguration.load(from: initial)
            XCTAssertEqual(reopened.entries, configuration.entries)
            try check(reopened, size: size)
            try reopened.save(to: resave)
            XCTAssertEqual(try Data(contentsOf: resave), original)
        }
    }
}

private extension PerformancePreparationTests {
    struct Header: Decodable {
        let schemaVersion: Int
    }

    func check(_ configuration: LanguageConfiguration, size: Int) throws {
        let outcomes: [UsageCheck.Outcome] = [.fits, .conflicts]
        try zip(configuration.entries, outcomes).forEach { entry, expectedOutcome in
            let description = try XCTUnwrap(entry.description)
            let clauses = try XCTUnwrap(description.clauses)
            let writing = try XCTUnwrap(description.writing)
            let system = try XCTUnwrap(writing.systems.first)
            let view = try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
            try (0...size).forEach { index in
                let entryID = "entry-\(index)"
                let speech = ["speech-\(index)"]
                let text = "text-\(index)"
                let expectedEntry = clauses.words.entries.first { $0.id == entryID }
                let inspection = view.inspectDictionaryEntry(entryID)
                XCTAssertEqual(inspection?.entry, expectedEntry)
                XCTAssertEqual(description.inspectDictionaryEntry(entryID)?.entry, expectedEntry)
                if let expectedEntry {
                    let usage = try scanUsage(clauses, entryID: entryID, formID: "form")
                    XCTAssertEqual(inspection?.languageID, entry.language.id)
                    XCTAssertEqual(expectedEntry.senses.first?.gloss, "\(entry.language.id) sense \(index)")
                    XCTAssertEqual(inspection?.usageLinks(forFormID: "form"), usage)
                    XCTAssertNil(inspection?.usageLinks(forFormID: "foreign-form"))
                    let expectedUses = description.readings.flatMap { reading in
                        reading.words.filter { $0.lexicalReference?.entryID == entryID }
                    }
                    XCTAssertEqual(inspection?.uses.map(\.word), expectedUses)
                    XCTAssertEqual(inspection?.uses.flatMap(\.usageLinks), expectedUses.isEmpty ? [] : usage)
                }

                let expectedSpellings = system.spellings.filter { $0.text == text }
                let spellings = view.lookupDictionarySpelling(text, in: system.id)
                XCTAssertEqual(spellings.map(\.spelling), expectedSpellings)
                XCTAssertEqual(description.lookupDictionarySpelling(text, in: system.id).map(\.spelling), expectedSpellings)
                try spellings.forEach { spelling in
                    XCTAssertEqual(spelling.languageID, entry.language.id)
                    let links = writing.links.filter { $0.systemID == system.id && $0.spellingID == spelling.spelling.id }
                    XCTAssertEqual(spelling.links.map(\.link), links)
                    XCTAssertEqual(spelling.links.map(\.scope), links.map { $0.grammaticalReadingID == nil ? .speechOnly : .reading })
                    try spelling.links.compactMap(\.reading).flatMap(\.uses).forEach { use in
                        let usage = try scanUsage(clauses, entryID: use.entryID, formID: use.form?.id)
                        XCTAssertEqual(use.usageLinks, usage)
                    }
                }

                let expectedOwners = clauses.words.entries.filter { candidate in
                    candidate.forms.contains { $0.phonologicalFormIDs == speech }
                }
                let spoken = view.lookupDictionarySpeech(speech)
                XCTAssertEqual(spoken.languageID, entry.language.id)
                XCTAssertEqual(spoken.forms.map(\.entryID), expectedOwners.map(\.id))
                XCTAssertEqual(description.lookupDictionarySpeech(speech).forms.map(\.entryID), expectedOwners.map(\.id))
                XCTAssertEqual(spoken.forms.map(\.form), expectedOwners.flatMap(\.forms).filter { $0.phonologicalFormIDs == speech })
                XCTAssertEqual(spoken.readings.map(\.reading), description.readings.filter { $0.phrase.forms == speech })
                let spokenLinks = writing.links.filter { $0.spokenFormIDs == speech }
                XCTAssertEqual(spoken.spellings.flatMap(\.links).map(\.link), spokenLinks)
                try spoken.forms.forEach { form in
                    let usage = try scanUsage(clauses, entryID: form.entryID, formID: form.form.id)
                    XCTAssertEqual(form.usageLinks, usage)
                }
            }

            let reading = try XCTUnwrap(description.clauseReadings.first)
            let selection = try XCTUnwrap(reading.usageSelections.first)
            let reference = try XCTUnwrap(reading.grammarReading.words.first?.lexicalReference)
            let expectedUsage = try scanUsage(clauses, entryID: reference.entryID, formID: reference.formID)
            let checked = try description.checkSavedUsage(in: reading, language: entry.language)
            XCTAssertEqual(checked.map(\.links), [expectedUsage.map(\.link)])
            XCTAssertEqual(checked.map(\.restriction.id), [selection.restrictionID])
            XCTAssertEqual(checked.map(\.check.outcome), [expectedOutcome])
            XCTAssertEqual(checked.map(\.check.context), [selection.context])
        }
    }

    func makeVariety(id: String, acceptedRegister: String, size: Int) throws -> LanguageConfiguration.Entry {
        let indices = 0..<size
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let spoken = try indices.map { index in
            try PhonologicalForm(id: "speech-\(index)", syllables: [.init(nucleus: ["a"], stress: .unannotated)])
        }
        let language = try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: spoken.map { ($0.id, $0) }),
                                    phonology: phonology)
        let grammar = try Grammar(languageID: id, categories: [:], morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: indices.map { index in
            .init(id: "entry-\(index)", senses: [.init(id: "sense", gloss: "\(id) sense \(index)")],
                  forms: [.init(id: "form", phonologicalFormIDs: ["speech-\(index)"])])
        })
        let restriction = UsageRestriction(id: "register", languageID: id, requirements: [
            .init(.register, allowedValues: [acceptedRegister])
        ])
        let tail = size - 1
        let selected = "entry-\(tail)"
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: []).withUsageRestrictions([restriction], links: [
            .init(languageID: id, restrictionID: restriction.id, entryID: selected, formID: "form"),
            .init(languageID: id, restrictionID: restriction.id, entryID: selected)
        ])
        let phrase = try PhonologicalPhrase(id: "sample-speech", forms: ["speech-\(tail)"], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "sample", languageID: id, phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: selected, formID: "form", senseID: "sense"))
        ], morphemes: [
            .init(id: "unit-use", morphemeID: "unit", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        let interpretation = ClauseReading(grammarReading: reading, clauses: [.init(id: "clause", predicateWordID: "word")])
            .withUsageSelections([.init(restrictionID: restriction.id, wordID: "word", context: .init(register: "formal"))])
        let system = WritingSystem(id: "writing", spellings: indices.map {
            .init(id: "spelling-\($0)", text: "text-\($0 == tail ? 0 : $0)")
        })
        let links = indices.map { index in
            WritingDescription.Link(id: "link-\(index)", systemID: system.id, spellingID: "spelling-\(index)",
                                    spokenFormIDs: ["speech-\(index)"], grammaticalReadingID: index == tail ? reading.id : nil)
        }
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: [reading], links: links)
        let description = try LanguageDescription(language: language, clauses: clauses, readings: [reading],
                                                  clauseReadings: [interpretation], writing: writing)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func scanUsage(_ clauses: ClauseStructure, entryID: String, formID: String?) throws -> [LanguageDescription.DictionaryUsageLink] {
        try clauses.usageRestrictionLinks.filter {
            $0.entryID == entryID && ($0.formID == nil || $0.formID == formID)
        }.map { link in
            let restriction = try XCTUnwrap(clauses.usageRestrictions.first { $0.id == link.restrictionID })
            return .init(link: link, restriction: restriction)
        }
    }
}
