import Foundation
import LingvaKit
import XCTest

final class MemoryBenchmarkCorrectnessTests: XCTestCase {
    func testBoundedSchema33QueriesAndSavedChecksMatchDirectScansAcrossReloads() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        let dimensions = [(5, 3, 1), (12, 3, 1), (5, 11, 1), (5, 11, 4)]
        try dimensions.enumerated().forEach { offset, dimension in
            let (entries, readings, selections) = dimension
            let varieties = try [
                makeEntry(id: "control-a", allowedRegister: "formal", entries: entries, readings: readings, selections: selections),
                makeEntry(id: "control-b", allowedRegister: "casual", entries: entries, readings: readings, selections: selections)
            ]
            let configuration = try LanguageConfiguration(entries: offset == dimensions.count - 1 ? Array(varieties.reversed()) : varieties)
                .withFamilyHierarchy(families: [
                    .init(id: "root", name: "Synthetic root"),
                    .init(id: "siblings", name: "Synthetic siblings", parentIDs: ["root"])
                ], legacyGroups: [.init(familyName: "Synthetic group", familyID: "siblings")])
            let initial = directory.appendingPathComponent("initial-\(offset).json")
            let resave = directory.appendingPathComponent("resave-\(offset).json")
            try check(configuration, entries: entries, readings: readings, selections: selections)
            try configuration.save(to: initial)
            let bytes = try Data(contentsOf: initial)
            XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, 33)
            let reopened = try LanguageConfiguration.load(from: initial)
            XCTAssertEqual(reopened.entries, configuration.entries)
            XCTAssertEqual(reopened.familyHierarchy?.families, configuration.familyHierarchy?.families)
            XCTAssertEqual(reopened.familyHierarchy?.legacyGroups, configuration.familyHierarchy?.legacyGroups)
            try check(reopened, entries: entries, readings: readings, selections: selections)
            try reopened.save(to: resave)
            XCTAssertEqual(try Data(contentsOf: resave), bytes)
        }
    }
}

private extension MemoryBenchmarkCorrectnessTests {
    struct Header: Decodable {
        let schemaVersion: Int
    }

    func check(_ configuration: LanguageConfiguration, entries: Int, readings: Int, selections: Int) throws {
        let hierarchy = try XCTUnwrap(configuration.familyHierarchy)
        XCTAssertEqual(hierarchy.members(of: "root"), configuration.entries)
        XCTAssertEqual(Set(configuration.entries.map(\.language.id)), ["control-a", "control-b"])
        try configuration.entries.forEach { entry in
            let description = try XCTUnwrap(entry.description)
            let clauses = try XCTUnwrap(description.clauses)
            let writing = try XCTUnwrap(description.writing)
            XCTAssertEqual(clauses.words.entries.count, entries)
            XCTAssertEqual(description.readings.count, readings)
            XCTAssertEqual(description.clauseReadings.count, readings)
            XCTAssertEqual(clauses.usageRestrictions.count, 4)
            XCTAssertEqual(clauses.usageRestrictionLinks.count, entries * 8)
            XCTAssertTrue(description.clauseReadings.allSatisfy { $0.usageSelections.count == selections })

            let view = try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
            try checkDictionary(description, clauses: clauses, writing: writing, view: view)
            try checkEmptyView(description)
            try checkSavedUsage(description, clauses: clauses, language: entry.language)
        }
    }

    func checkDictionary(
        _ description: LanguageDescription, clauses: ClauseStructure, writing: WritingDescription,
        view: LanguageDescription.DictionaryUsage
    ) throws {
        try clauses.words.entries.forEach { entry in
            let inspection = try XCTUnwrap(description.inspectDictionaryEntry(entry.id))
            XCTAssertEqual(inspection, view.inspectDictionaryEntry(entry.id))
            XCTAssertEqual(inspection.entry, entry)
            XCTAssertEqual(inspection.languageID, description.languageID)
            XCTAssertTrue(entry.senses.allSatisfy { $0.gloss.hasPrefix(description.languageID + " ") })
            let links = clauses.usageRestrictionLinks.filter { $0.entryID == entry.id }
            let uses = description.readings.filter { reading in reading.words.contains { $0.lexicalReference?.entryID == entry.id } }
            XCTAssertEqual(inspection.usageLinks, scanEvidence(clauses, links: links))
            XCTAssertEqual(inspection.usageLinks.map(\.link.formID), ["form", nil, "form", nil, "form", nil, "form", nil])
            XCTAssertEqual(inspection.uses.map(\.readingID), uses.map(\.id))
            XCTAssertEqual(inspection.spellings.flatMap(\.links).map(\.link), writing.links.filter { link in
                uses.contains { $0.id == link.grammaticalReadingID }
            })
            try inspection.uses.forEach { use in
                let reading = try XCTUnwrap(uses.first { $0.id == use.readingID })
                try checkWordUse(use, in: reading, clauses: clauses)
            }

            try entry.forms.forEach { form in
                let applicable = scanEvidence(clauses, links: links.filter { $0.formID == nil || $0.formID == form.id })
                XCTAssertEqual(inspection.usageLinks(forFormID: form.id), applicable)
                try checkSpeech(try XCTUnwrap(form.phonologicalFormIDs), description: description,
                                clauses: clauses, writing: writing, view: view)
            }
        }
        try description.readings.forEach { reading in
            let found = try XCTUnwrap(description.inspectDictionaryReading(reading.id))
            XCTAssertEqual(found, view.inspectDictionaryReading(reading.id))
            try checkReading(found, expected: reading, clauses: clauses)
        }
        try writing.systems.forEach { system in
            try system.spellings.forEach { spelling in
                let found = description.lookupDictionarySpelling(spelling.text, in: system.id)
                XCTAssertEqual(found, view.lookupDictionarySpelling(spelling.text, in: system.id))
                XCTAssertEqual(found.map(\.spelling), system.spellings.filter { $0.text == spelling.text })
                try found.forEach { match in
                    XCTAssertEqual(match.languageID, description.languageID)
                    XCTAssertEqual(match.systemID, system.id)
                    let links = writing.links.filter { $0.systemID == system.id && $0.spellingID == match.spelling.id }
                    XCTAssertEqual(match.links.map(\.link), links)
                    try match.links.forEach { link in
                        if let id = link.link.grammaticalReadingID {
                            let expected = try XCTUnwrap(description.readings.first { $0.id == id })
                            XCTAssertEqual(link.scope, .reading)
                            try checkReading(try XCTUnwrap(link.reading), expected: expected, clauses: clauses)
                        } else {
                            XCTAssertNil(link.reading)
                            XCTAssertEqual(link.scope, .speechOnly)
                        }
                    }
                }
            }
        }

        XCTAssertNil(description.inspectDictionaryEntry("unknown-entry"))
        XCTAssertNil(view.inspectDictionaryEntry("unknown-entry"))
        XCTAssertNil(description.inspectDictionaryReading("unknown-reading"))
        XCTAssertNil(view.inspectDictionaryReading("unknown-reading"))
        XCTAssertTrue(description.lookupDictionarySpelling("unknown-text", in: "writing").isEmpty)
        XCTAssertTrue(view.lookupDictionarySpelling("unknown-text", in: "writing").isEmpty)
        try checkSpeech(["unknown-speech"], description: description, clauses: clauses, writing: writing, view: view)
    }

    func checkEmptyView(_ description: LanguageDescription) throws {
        let view = try description.dictionaryWithUsageRestrictions([], links: [])
        let saved = try XCTUnwrap(description.inspectDictionaryEntry("entry-0"))
        XCTAssertFalse(saved.usageLinks.isEmpty)
        XCTAssertEqual(view.inspectDictionaryEntry("entry-0")?.usageLinks, [])
        XCTAssertEqual(view.inspectDictionaryReading("reading-0")?.uses.map(\.usageLinks), [[]])
        let spelling = view.lookupDictionarySpelling("text-0", in: "writing")
        XCTAssertEqual(spelling.flatMap(\.links).compactMap(\.reading).flatMap(\.uses).map(\.usageLinks), [[]])
        let speech = view.lookupDictionarySpeech(["speech-0"])
        XCTAssertEqual(speech.forms.map(\.usageLinks), [[]])
        XCTAssertEqual(speech.readings.flatMap(\.uses).map(\.usageLinks), Array(repeating: [], count: speech.readings.count))
        XCTAssertEqual(description.inspectDictionaryEntry("entry-0"), saved)
    }

    func checkReading(_ match: LanguageDescription.DictionaryReadingMatch, expected: PreparedGrammaticalReading,
                      clauses: ClauseStructure) throws {
        XCTAssertEqual(match.reading, expected)
        XCTAssertEqual(match.uses.map(\.word), expected.words)
        try match.uses.forEach { try checkWordUse($0, in: expected, clauses: clauses) }
    }

    func checkSavedUsage(_ description: LanguageDescription, clauses: ClauseStructure, language: Language) throws {
        try description.clauseReadings.forEach { reading in
            let results = try description.checkSavedUsage(in: reading, language: language)
            XCTAssertEqual(results.map(\.restriction.id), reading.usageSelections.map(\.restrictionID))
            try zip(results, reading.usageSelections).forEach { result, selection in
                let reference = try XCTUnwrap(reading.grammarReading.words.first { $0.id == selection.wordID }?.lexicalReference)
                let definition = try XCTUnwrap(clauses.usageRestrictions.first { $0.id == selection.restrictionID })
                let links = clauses.usageRestrictionLinks.filter {
                    $0.restrictionID == definition.id && $0.entryID == reference.entryID && ($0.formID == nil || $0.formID == reference.formID)
                }
                let requirement = try XCTUnwrap(definition.requirements.first)
                let outcome: UsageCheck.Outcome
                if let observed = selection.context.register {
                    outcome = requirement.allowedValues.contains(observed) ? .fits : .conflicts
                } else {
                    outcome = .insufficientInformation
                }
                XCTAssertEqual(result.restriction, definition)
                XCTAssertEqual(result.links, links)
                XCTAssertEqual(result.check.context, selection.context)
                XCTAssertEqual(result.check.outcome, outcome)
            }
        }
    }

    func checkSpeech(
        _ forms: [String], description: LanguageDescription, clauses: ClauseStructure, writing: WritingDescription,
        view: LanguageDescription.DictionaryUsage
    ) throws {
        let found = description.lookupDictionarySpeech(forms)
        XCTAssertEqual(found, view.lookupDictionarySpeech(forms))
        XCTAssertEqual(found.languageID, description.languageID)
        let expected = clauses.words.entries.flatMap { entry in
            entry.forms.filter { $0.phonologicalFormIDs == forms }.map { (entry.id, $0) }
        }
        XCTAssertEqual(found.forms.map(\.entryID), expected.map { $0.0 })
        XCTAssertEqual(found.forms.map(\.form), expected.map { $0.1 })
        found.forms.forEach { match in
            let links = clauses.usageRestrictionLinks.filter { $0.entryID == match.entryID && ($0.formID == nil || $0.formID == match.form.id) }
            XCTAssertEqual(match.usageLinks, scanEvidence(clauses, links: links))
        }
        let readings = description.readings.filter { $0.phrase.forms == forms }
        XCTAssertEqual(found.readings.map(\.reading), readings)
        try zip(found.readings, readings).forEach { match, reading in
            try checkReading(match, expected: reading, clauses: clauses)
        }
        XCTAssertEqual(found.spellings.flatMap(\.links).map(\.link), writing.links.filter { $0.spokenFormIDs == forms })
    }

    func checkWordUse(
        _ use: LanguageDescription.DictionaryWordUse, in reading: PreparedGrammaticalReading, clauses: ClauseStructure
    ) throws {
        let word = try XCTUnwrap(reading.words.first { $0.id == use.word.id })
        let reference = try XCTUnwrap(word.lexicalReference)
        let entry = try XCTUnwrap(clauses.words.entries.first { $0.id == reference.entryID })
        let links = clauses.usageRestrictionLinks.filter {
            $0.entryID == entry.id && ($0.formID == nil || $0.formID == reference.formID)
        }
        let sense = try XCTUnwrap(entry.senses.first { $0.id == reference.senseID })
        XCTAssertEqual(use.word, word)
        XCTAssertEqual(use.readingID, reading.id)
        XCTAssertEqual(use.entryID, entry.id)
        XCTAssertEqual(use.form, entry.forms.first { $0.id == reference.formID })
        XCTAssertEqual(use.senses, .selected(sense))
        XCTAssertEqual(use.usageLinks, scanEvidence(clauses, links: links))
    }

    func makeEntry(id: String, allowedRegister: String, entries: Int, readings: Int, selections: Int) throws
        -> LanguageConfiguration.Entry {
        let indices = 0..<entries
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
        let rules = (0..<4).map { index in
            UsageRestriction(id: "rule-\(index)", languageID: id, requirements: [
                .init(.register, allowedValues: [allowedRegister])
            ])
        }
        let links = words.entries.flatMap { entry in
            rules.flatMap { rule in
                [
                    UsageRestriction.Link(languageID: id, restrictionID: rule.id, entryID: entry.id, formID: "form"),
                    UsageRestriction.Link(languageID: id, restrictionID: rule.id, entryID: entry.id)
                ]
            }
        }
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: []).withUsageRestrictions(rules, links: links)
        let interpretations = try (0..<readings).map { index in
            let lexicalIndex = index % entries
            let phrase = try PhonologicalPhrase(id: "phrase-\(index)", forms: ["speech-\(lexicalIndex)"], boundaries: [])
            let prepared = PreparedGrammaticalReading(id: "reading-\(index)", languageID: id, phrase: phrase, words: [
                .withLexicalReference(id: "word", reference: .init(entryID: "entry-\(lexicalIndex)", formID: "form", senseID: "sense"))
            ], morphemes: [
                .init(id: "unit-use", morphemeID: "unit", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])
            ])
            let register: String? = index.isMultiple(of: 3) ? "formal" : (index.isMultiple(of: 2) ? "casual" : nil)
            return ClauseReading(grammarReading: prepared, clauses: [.init(id: "clause", predicateWordID: "word")])
                .withUsageSelections(rules.prefix(selections).map {
                    .init(restrictionID: $0.id, wordID: "word", context: .init(register: register))
                })
        }
        let prepared = interpretations.map(\.grammarReading)
        let system = WritingSystem(id: "writing", spellings: indices.map {
            .init(id: "spelling-\($0)", text: "text-\($0)")
        })
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: prepared, links: indices.map {
            .init(id: "link-\($0)", systemID: system.id, spellingID: "spelling-\($0)", spokenFormIDs: ["speech-\($0)"],
                  grammaticalReadingID: $0 == 0 ? "reading-0" : nil)
        })
        let description = try LanguageDescription(language: language, clauses: clauses, readings: prepared,
                                                  clauseReadings: interpretations, writing: writing)
        return try .init(language: language, description: description, familyName: "Synthetic group")
    }

    func scanEvidence(_ clauses: ClauseStructure, links: [UsageRestriction.Link]) -> [LanguageDescription.DictionaryUsageLink] {
        links.compactMap { link in
            clauses.usageRestrictions.first { $0.id == link.restrictionID }.map { .init(link: link, restriction: $0) }
        }
    }
}
