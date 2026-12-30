import Foundation
import LingvaKit
import XCTest

final class SavedDictionaryUsageTests: XCTestCase {
    func testOrdinaryQueriesMatchSavedLinksAndExplicitViewsBeforeAndAfterReload() throws {
        let entries = try [makeEntry(id: "first", label: "formal"), makeEntry(id: "second", label: "casual")]
        try withReopened(entries, version: 32) { entries in
            try entries.forEach { entry in
                let description = try XCTUnwrap(entry.description)
                try assertMatchesScan(description)
                let give = try XCTUnwrap(description.inspectDictionaryEntry("give"))
                XCTAssertEqual(give.usageLinks.map(\.link.formID), ["gave", nil])
                XCTAssertEqual(give.usageLinks(forFormID: "gave"), give.usageLinks)
                XCTAssertNil(give.usageLinks(forFormID: "unknown"))
                XCTAssertNil(description.inspectDictionaryEntry("unknown"))

                let open = try XCTUnwrap(description.inspectDictionaryEntry("open"))
                XCTAssertTrue(open.uses.isEmpty)
                XCTAssertEqual(open.usageLinks.map(\.link.formID), ["past", nil])
                let candidates = description.lookupDictionarySpeech(["opened"]).forms
                XCTAssertEqual(candidates.map(\.form.id), ["past", "past-participle"])
                XCTAssertEqual(candidates.map { $0.usageLinks.map(\.link.formID) }, [["past", nil], [nil]])

                let missing = try XCTUnwrap(description.inspectDictionaryReading("missing")?.uses.first)
                XCTAssertNil(missing.form)
                XCTAssertEqual(missing.cell?.formIDs, ["gave"])
                XCTAssertEqual(missing.usageLinks.map(\.link.formID), [nil])
                let links = description.lookupDictionarySpelling("gave", in: "latin").flatMap(\.links)
                XCTAssertEqual(links.map(\.link.id), ["direct", "missing"])
                XCTAssertNil(links.first?.reading)
                XCTAssertEqual(links.last?.reading?.uses.first, missing)
                let sentence = try XCTUnwrap(description.lookupDictionarySpelling("she gave it up", in: "latin").first?.links.first)
                XCTAssertEqual(sentence.scope, .reading)
                XCTAssertEqual(sentence.alignments.first?.alignment.groups.first?.unitPositions, [2])
                let expression = try XCTUnwrap(sentence.reading?.expressionUses.first)
                XCTAssertEqual(expression.resolvedUse.sense.id, "abandon")
                XCTAssertEqual(expression.componentUses.first?.cell?.id, "past")
                XCTAssertEqual(expression.componentUses.first?.usageLinks, give.usageLinks)
                XCTAssertEqual(expression.componentUses.last?.usageLinks.map(\.restriction.id), ["referent"])
            }
            let labels = entries.compactMap { $0.description?.inspectDictionaryEntry("give")?.usageLinks.first?.restriction }
            XCTAssertEqual(labels.map(\.languageID), ["first", "second"])
            XCTAssertEqual(labels.map { $0.requirements.first?.allowedValues }, [["formal"], ["casual"]])
        }
    }

    func testRetainedEvidenceFollowsRebuiltDescriptionsAndAuthoredLinkOrder() throws {
        let saved = try makeEntry(id: "retained", label: "original")
        let original = try XCTUnwrap(saved.description)
        let copy = original
        let clauses = try XCTUnwrap(original.clauses)
        let rules = clauses.usageRestrictions.map { rule in
            rule.id == "register"
                ? UsageRestriction(id: rule.id, languageID: rule.languageID,
                                   requirements: [.init(.register, allowedValues: ["revised"])])
                : rule
        }
        let links = Array(clauses.usageRestrictionLinks.reversed()).filter { $0.entryID != "open" }
        let revisedClauses = try clauses.withUsageRestrictions(Array(rules.reversed()), links: links)
        let revised = try LanguageDescription.withWholeFormCoverage(
            language: saved.language, clauses: revisedClauses, readings: original.readings,
            clauseReadings: original.clauseReadings, writing: original.writing,
            wholeFormsByReadingID: original.wholeFormsByReadingID
        )
        let edited = try LanguageConfiguration.Entry(language: saved.language, description: revised)
        try withReopened([edited], version: 32) { entries in
            let reopened = try XCTUnwrap(entries.first?.description)
            XCTAssertEqual(reopened, revised)
            XCTAssertNotEqual(reopened, original)
            try assertMatchesScan(reopened)
            let editedGive = try XCTUnwrap(reopened.inspectDictionaryEntry("give"))
            XCTAssertEqual(editedGive.usageLinks.map(\.link.formID), [nil, "gave"])
            XCTAssertEqual(editedGive.usageLinks.map { $0.restriction.requirements.first?.allowedValues }, [["revised"], ["revised"]])
            let open = try XCTUnwrap(reopened.inspectDictionaryEntry("open"))
            XCTAssertEqual(open.usageLinks, [])
            XCTAssertEqual(open.usageLinks(forFormID: "past"), [])
            XCTAssertNil(open.usageLinks(forFormID: "unknown"))

            let explicit = try reopened.dictionaryWithUsageRestrictions(revisedClauses.usageRestrictions, links: links)
            XCTAssertEqual(reopened.inspectDictionaryEntry("unknown"), explicit.inspectDictionaryEntry("unknown"))
            XCTAssertNil(reopened.inspectDictionaryEntry("unknown"))
            XCTAssertEqual(reopened.inspectDictionaryReading("unknown"), explicit.inspectDictionaryReading("unknown"))
            XCTAssertNil(reopened.inspectDictionaryReading("unknown"))
            XCTAssertEqual(reopened.lookupDictionarySpelling("unknown", in: "latin"),
                           explicit.lookupDictionarySpelling("unknown", in: "latin"))
            XCTAssertEqual(reopened.lookupDictionarySpelling("unknown", in: "latin"), [])
            XCTAssertEqual(reopened.lookupDictionarySpeech(["unknown"]), explicit.lookupDictionarySpeech(["unknown"]))
            XCTAssertEqual(reopened.lookupDictionarySpeech(["unknown"]).forms, [])
            XCTAssertEqual(reopened.lookupDictionarySpeech(["unknown"]).readings, [])
            XCTAssertEqual(reopened.lookupDictionarySpeech(["unknown"]).spellings, [])

            let empty = try reopened.dictionaryWithUsageRestrictions([], links: [])
            XCTAssertEqual(empty.inspectDictionaryEntry("give")?.usageLinks, [])
            XCTAssertEqual(reopened.inspectDictionaryEntry("give")?.usageLinks, editedGive.usageLinks)
            XCTAssertEqual(copy, original)
            XCTAssertEqual(copy.inspectDictionaryEntry("give")?.usageLinks.map(\.link.formID), ["gave", nil])
            XCTAssertEqual(copy.inspectDictionaryEntry("give")?.usageLinks.first?.restriction.requirements.first?.allowedValues, ["original"])
        }
    }

    func testSavedRevisionsAndExplicitInputsStayIndependent() throws {
        let versions = try ["original", "revised"].map { try makeEntry(id: "revision", label: $0) }
        try versions.forEach { entry in
            try withReopened([entry], version: 32) { entries in
                let description = try XCTUnwrap(entries.first?.description)
                let saved = try XCTUnwrap(description.inspectDictionaryEntry("give")?.usageLinks.first?.restriction)
                let explicit = UsageRestriction(id: saved.id, languageID: saved.languageID,
                                                requirements: [.init(.register, allowedValues: ["caller"])])
                let link = UsageRestriction.Link(languageID: saved.languageID, restrictionID: saved.id, entryID: "give")
                let view = try description.dictionaryWithUsageRestrictions([explicit], links: [link])
                let empty = try description.dictionaryWithUsageRestrictions([], links: [])
                XCTAssertEqual(view.inspectDictionaryEntry("give")?.usageLinks, [.init(link: link, restriction: explicit)])
                XCTAssertEqual(view.inspectDictionaryEntry("up")?.usageLinks, [])
                XCTAssertTrue(empty.inspectDictionaryEntry("give")?.usageLinks.isEmpty == true)
                XCTAssertTrue(empty.inspectDictionaryReading("giving-mixed")?.uses.allSatisfy(\.usageLinks.isEmpty) == true)
                XCTAssertTrue(empty.lookupDictionarySpeech(["opened"]).forms.allSatisfy(\.usageLinks.isEmpty))
                XCTAssertTrue(empty.lookupDictionarySpelling("gave", in: "latin").flatMap(\.links).compactMap(\.reading)
                    .flatMap(\.uses).allSatisfy(\.usageLinks.isEmpty))
                XCTAssertEqual(description.inspectDictionaryEntry("give")?.usageLinks.map(\.restriction), [saved, saved])
                XCTAssertEqual(description.inspectDictionaryEntry("up")?.usageLinks.map(\.restriction.id), ["referent"])
            }
        }
        let labels = versions.compactMap { $0.description?.inspectDictionaryEntry("give")?.usageLinks.first?.restriction }
        XCTAssertEqual(labels.map { $0.requirements.first?.allowedValues }, [["original"], ["revised"]])
    }

    func testVersion31WithoutSavedRestrictionsMatchesAnEmptyView() throws {
        try withReopened([makeEntry(id: "no-usage", label: nil)], version: 31) { entries in
            let description = try XCTUnwrap(entries.first?.description)
            try assertMatchesScan(description)
            XCTAssertTrue(description.inspectDictionaryEntry("give")?.usageLinks.isEmpty == true)
            XCTAssertEqual(description.inspectDictionaryEntry("open")?.usageLinks(forFormID: "past"), [])
            XCTAssertNil(description.inspectDictionaryEntry("open")?.usageLinks(forFormID: "unknown"))
        }
    }
}

private extension SavedDictionaryUsageTests {
    func assertMatchesScan(_ description: LanguageDescription) throws {
        let clauses = try XCTUnwrap(description.clauses)
        let definitions = clauses.usageRestrictions
        let links = clauses.usageRestrictionLinks
        let explicit = try description.dictionaryWithUsageRestrictions(definitions, links: links)
        func evidence(_ rows: [UsageRestriction.Link]) -> [LanguageDescription.DictionaryUsageLink] {
            rows.compactMap { link in definitions.first { $0.id == link.restrictionID }.map { .init(link: link, restriction: $0) } }
        }
        func matched(_ entryID: String, _ formID: String?) -> [LanguageDescription.DictionaryUsageLink] {
            evidence(links.filter { $0.entryID == entryID && ($0.formID == nil || $0.formID == formID) })
        }
        func check(_ reading: PreparedGrammaticalReading, _ found: LanguageDescription.DictionaryReadingMatch?) {
            XCTAssertEqual(found?.uses.map(\.usageLinks), reading.words.compactMap { word in
                word.lexicalReference.map { matched($0.entryID, $0.formID) }
            })
        }
        description.words?.entries.forEach { entry in
            let found = description.inspectDictionaryEntry(entry.id)
            XCTAssertEqual(found, explicit.inspectDictionaryEntry(entry.id))
            XCTAssertEqual(found?.usageLinks, evidence(links.filter { $0.entryID == entry.id }))
            entry.forms.forEach { form in
                XCTAssertEqual(found?.usageLinks(forFormID: form.id), matched(entry.id, form.id))
                let ids = form.phonologicalFormIDs ?? []
                let speech = description.lookupDictionarySpeech(ids)
                XCTAssertEqual(speech, explicit.lookupDictionarySpeech(ids))
                speech.forms.forEach { XCTAssertEqual($0.usageLinks, matched($0.entryID, $0.form.id)) }
            }
        }
        description.readings.forEach { reading in
            let found = description.inspectDictionaryReading(reading.id)
            XCTAssertEqual(found, explicit.inspectDictionaryReading(reading.id))
            check(reading, found)
            let speech = description.lookupDictionarySpeech(reading.phrase.forms)
            XCTAssertEqual(speech, explicit.lookupDictionarySpeech(reading.phrase.forms))
            speech.readings.forEach { check($0.reading, $0) }
        }
        description.writing?.systems.forEach { system in
            system.spellings.forEach { spelling in
                let found = description.lookupDictionarySpelling(spelling.text, in: system.id)
                XCTAssertEqual(found, explicit.lookupDictionarySpelling(spelling.text, in: system.id))
                found.flatMap(\.links).forEach { link in
                    if let id = link.link.grammaticalReadingID, let reading = description.readings.first(where: { $0.id == id }) {
                        check(reading, link.reading)
                    } else {
                        XCTAssertNil(link.reading)
                    }
                }
            }
        }
    }

    func makeEntry(id: String, label: String?) throws -> LanguageConfiguration.Entry {
        let fixture = try SavedMeaningFixture(languageID: id)
        var language = fixture.language
        language.alias = "English"
        let sample = try fixture.givingUp(mixed: true)
        let sentence = sample.reading.grammarReading
        let phrase = try PhonologicalPhrase(id: "gave-speech", forms: ["gave"], boundaries: [])
        let missing = PreparedGrammaticalReading(id: "missing", languageID: id, phrase: phrase, words: [
            .withLexicalReference(id: "verb", reference: .selectingCell(entryID: "give", cellID: "past"))
        ], morphemes: [.init(id: "stem", morphemeID: "token", grammaticalWordID: "verb", spans: [.init(wordIndex: 0, segments: 0..<1)])])
        let texts = ["she", " ", "gave", "it", "up"]
        let system = WritingSystem(id: "latin", units: texts.map { .init(id: $0, text: $0) }, spellings: [
            .init(id: "sentence", text: "she gave it up", unitIDs: ["she", " ", "gave", " ", "it", " ", "up"]),
            .init(id: "gave", text: "gave", unitIDs: ["gave"])
        ])
        let readings = [sentence, missing]
        let coverage = [sentence.id: sample.claims]
        let writing = try WritingDescription.withSpellingEvidence(
            language: language, words: fixture.clauses.words, systems: [system], readings: readings, links: [
                .init(id: "sentence", systemID: system.id, spellingID: "sentence", grammaticalReadingID: sentence.id),
                .init(id: "direct", systemID: system.id, spellingID: "gave", spokenFormIDs: ["gave"]),
                .init(id: "missing", systemID: system.id, spellingID: "gave", grammaticalReadingID: missing.id)
            ], wholeFormsByReadingID: coverage, alignments: [
                .init(alignment: .init(languageID: id, linkID: "sentence", groups: [
                    .init(unitPositions: [2], target: .segments([.init(linkID: "sentence", formIndex: 1, segments: 0..<1)]))
                ]), target: .reading(readingID: sentence.id, grammaticalWordID: "gave"))
            ]
        )
        let clauses: ClauseStructure
        if let label {
            let rules: [UsageRestriction] = [
                .init(id: "referent", languageID: id, requirements: [.init(.politeness(.referent), allowedValues: ["honorific"])]),
                .init(id: "register", languageID: id, requirements: [.init(.register, allowedValues: [label])])
            ]
            clauses = try fixture.clauses.withUsageRestrictions(rules, links: [
                .init(languageID: id, restrictionID: "register", entryID: "give", formID: "gave"),
                .init(languageID: id, restrictionID: "register", entryID: "open", formID: "past"),
                .init(languageID: id, restrictionID: "referent", entryID: "up"),
                .init(languageID: id, restrictionID: "register", entryID: "give"),
                .init(languageID: id, restrictionID: "register", entryID: "open")
            ])
        } else {
            clauses = fixture.clauses
        }
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: readings, clauseReadings: [sample.reading], writing: writing,
            wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description)
    }

    func withReopened(
        _ entries: [LanguageConfiguration.Entry], version: Int, verify: ([LanguageConfiguration.Entry]) throws -> Void
    ) throws {
        try verify(entries)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("dictionary-usage.json")
            let bytes = try Schema26TestDocument.save(entries, at: url, version: version)
            let loaded = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(loaded.entries, entries)
            try verify(loaded.entries)
            try loaded.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}
