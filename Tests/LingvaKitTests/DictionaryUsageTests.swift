import Foundation
import LingvaKit
import XCTest

final class DictionaryUsageTests: XCTestCase {
    func testEntryAndExplicitFormScopesStayOrderedAcrossV31Reload() throws {
        let first = try fixture(id: "first", addressLabel: "first-local-label")
        let second = try fixture(id: "second", addressLabel: "second-local-label")
        try [[first, second], [second, first]].forEach { fixtures in
            try withReopened(fixtures.map(\.entry)) { entries in
                try zip(fixtures, entries).forEach { fixture, entry in
                    let description = try XCTUnwrap(entry.description)
                    let dictionary = try description.dictionaryWithUsageRestrictions(fixture.restrictions, links: fixture.links)
                    assertMatchesScan(dictionary, description: description, restrictions: fixture.restrictions, links: fixture.links)
                    let entry = try XCTUnwrap(dictionary.inspectDictionaryEntry("entry"))
                    XCTAssertEqual(entry.usageLinks.map(\.link.formID), ["same", nil, "same", "alternate"])
                    XCTAssertEqual(entry.usageLinks.map(\.restriction.id), ["specific", "shared", "shared", "shared"])
                    XCTAssertEqual(entry.usageLinks(forFormID: "same")?.map(\.restriction.id), ["specific", "shared", "shared"])
                    XCTAssertEqual(entry.usageLinks(forFormID: "alternate")?.map(\.link.formID), [nil, "alternate"])
                    XCTAssertNil(entry.usageLinks(forFormID: "absent"))
                    let neighbor = try XCTUnwrap(dictionary.inspectDictionaryEntry("neighbor"))
                    XCTAssertEqual(neighbor.usageLinks.map(\.link.entryID), ["neighbor", "neighbor"])
                    XCTAssertEqual(neighbor.usageLinks.map(\.restriction.id), ["shared", "neighbor-only"])
                    XCTAssertEqual(entry.usageLinks[1].restriction, fixture.restrictions.last)
                    XCTAssertEqual(neighbor.usageLinks.first?.restriction, fixture.restrictions.last)
                    let unused = try XCTUnwrap(dictionary.inspectDictionaryEntry("unused"))
                    XCTAssertTrue(unused.uses.isEmpty)
                    XCTAssertEqual(unused.usageLinks.map(\.restriction.id), ["specific"])
                    let empty = try XCTUnwrap(dictionary.inspectDictionaryEntry("empty"))
                    XCTAssertTrue(empty.usageLinks.isEmpty)
                    XCTAssertEqual(empty.usageLinks(forFormID: "bare"), [])
                    XCTAssertNil(dictionary.inspectDictionaryEntry("unknown"))
                }
            }
        }
    }

    func testExplicitReadingSelectionsAndSpeechCandidatesRemainSeparate() throws {
        let supplied = try fixture(id: "selection", addressLabel: "familiar")
        try withReopened([supplied.entry]) { entries in
            let description = try XCTUnwrap(entries.first?.description)
            let dictionary = try description.dictionaryWithUsageRestrictions(supplied.restrictions, links: supplied.links)
            let spelling = try XCTUnwrap(dictionary.lookupDictionarySpelling("control", in: "system").first)
            XCTAssertEqual(spelling.links.map(\.link.id), ["chosen", "missing-form", "alternate", "neighbor", "unlexicalized", "direct"])
            XCTAssertEqual(spelling.links.map { $0.reading?.uses.flatMap(\.usageLinks).map(\.restriction.id) },
                           [["specific", "shared", "shared"], ["shared"], ["shared", "shared"], ["shared", "neighbor-only"], [], nil])
            let unselected = try XCTUnwrap(spelling.links[1].reading?.uses.first)
            XCTAssertEqual(unselected.cell?.formIDs, ["same"])
            XCTAssertNil(unselected.form)

            let speech = dictionary.lookupDictionarySpeech(["spoken"])
            XCTAssertEqual(speech.spellings, [spelling])
            XCTAssertEqual(speech.forms.map(\.form.id), ["same", "alternate", "same"])
            XCTAssertEqual(speech.forms.map(\.entryID), ["entry", "entry", "neighbor"])
            XCTAssertEqual(speech.forms.map { $0.usageLinks.map(\.restriction.id) },
                           [["specific", "shared", "shared"], ["shared", "shared"], ["shared", "neighbor-only"]])
            XCTAssertEqual(speech.readings.map { $0.uses.flatMap(\.usageLinks).map(\.restriction.id) },
                           [["specific", "shared", "shared"], ["shared"], ["shared", "shared"], ["shared", "neighbor-only"], []])
            XCTAssertNil(dictionary.inspectDictionaryReading("absent"))
            XCTAssertTrue(dictionary.lookupDictionarySpelling("orphan", in: "system").first?.links.isEmpty == true)
        }
    }

    func testRevisingOneDefinitionUpdatesEveryLinkInANewView() throws {
        let supplied = try fixture(id: "revision", addressLabel: "first-label")
        try withReopened([supplied.entry]) { entries in
            let description = try XCTUnwrap(entries.first?.description)
            let before = try description.dictionaryWithUsageRestrictions(supplied.restrictions, links: supplied.links)
            let edited = UsageRestriction(id: "shared", languageID: description.languageID,
                                          requirements: [.init(.politeness(.addressee), allowedValues: ["revised-label"])])
            let definitions = supplied.restrictions.map { $0.id == edited.id ? edited : $0 }
            let after = try description.dictionaryWithUsageRestrictions(definitions, links: supplied.links)
            ["entry", "neighbor", "unused"].forEach { id in
                let original = before.inspectDictionaryEntry(id)?.usageLinks ?? []
                let revised = after.inspectDictionaryEntry(id)?.usageLinks ?? []
                XCTAssertEqual(original.map(\.link), revised.map(\.link))
                XCTAssertEqual(revised.map(\.restriction), original.map { $0.restriction.id == edited.id ? edited : $0.restriction })
            }
            XCTAssertEqual(after.inspectDictionaryReading("missing-form")?.uses.first?.usageLinks.map(\.restriction), [edited])
            XCTAssertEqual(before.inspectDictionaryReading("missing-form")?.uses.first?.usageLinks.map(\.restriction),
                           supplied.restrictions.filter { $0.id == edited.id })
            XCTAssertTrue(description.inspectDictionaryEntry("entry")?.usageLinks.isEmpty == true)
        }
    }

    func testUsageEvidencePreservesExpressionComponentsAndSpellingAlignment() throws {
        let fixture = try SavedMeaningFixture()
        let sample = try fixture.givingUp(mixed: true)
        var language = fixture.language
        language.alias = "English"
        let reading = sample.reading.grammarReading
        let coverage = [reading.id: sample.claims]
        let system = WritingSystem(id: "latin", units: [.init(id: "sentence", text: "she gave it up")], spellings: [
            .init(id: "sentence", text: "she gave it up", unitIDs: ["sentence"])
        ])
        let alignment = WritingDescription.StoredAlignment(
            alignment: .init(languageID: language.id, linkID: "sentence", groups: [
                .init(unitPositions: [0], target: .segments([.init(linkID: "sentence", formIndex: 1, segments: 0..<1)]))
            ]), target: .reading(readingID: reading.id, grammaticalWordID: "gave")
        )
        let writing = try WritingDescription.withSpellingEvidence(
            language: language, words: fixture.clauses.words, systems: [system], readings: [reading],
            links: [.init(id: "sentence", systemID: system.id, spellingID: "sentence", grammaticalReadingID: reading.id)],
            wholeFormsByReadingID: coverage, alignments: [alignment]
        )
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: fixture.clauses, readings: [reading], clauseReadings: [sample.reading],
            writing: writing, wholeFormsByReadingID: coverage
        )
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        let rule = UsageRestriction(id: "local", languageID: language.id, requirements: [])
        let links: [UsageRestriction.Link] = [
            .init(languageID: language.id, restrictionID: rule.id, entryID: "give", formID: "gave"),
            .init(languageID: language.id, restrictionID: rule.id, entryID: "up")
        ]
        try withReopened([entry]) { entries in
            let description = try XCTUnwrap(entries.first?.description)
            let dictionary = try description.dictionaryWithUsageRestrictions([rule], links: links)
            let result = try XCTUnwrap(dictionary.lookupDictionarySpelling("she gave it up", in: "latin").first?.links.first)
            let original = try XCTUnwrap(description.lookupDictionarySpelling("she gave it up", in: "latin").first?.links.first)
            XCTAssertEqual(result.alignments, original.alignments)
            XCTAssertEqual(result.scope, .reading)
            let selected = try XCTUnwrap(result.reading?.expressionUses.first)
            XCTAssertEqual(selected.resolvedUse, original.reading?.expressionUses.first?.resolvedUse)
            XCTAssertEqual(selected.eventMeanings, original.reading?.expressionUses.first?.eventMeanings)
            XCTAssertEqual(selected.componentUses.flatMap(\.usageLinks).map(\.link), links)
            XCTAssertEqual(selected.componentUses.first?.cell?.id, "past")
            XCTAssertEqual(selected.componentUses.first?.wholeForm?.spokenPositions.map(\.wordIndex), [1])
            XCTAssertEqual(dictionary.inspectDictionaryEntry("give")?.spellings.first?.links.first?.alignments, [alignment])
            XCTAssertEqual(dictionary.inspectDictionaryEntry("up")?.spellings.first?.links.first?.alignments, [])
            XCTAssertEqual(dictionary.inspectDictionaryEntry("give")?.expressions.first?.uses.first, selected)
        }
    }

    func testValidationKeepsIndexedFieldsEvenWithoutAnExistingClauseStructure() throws {
        let supplied = try fixture(id: "validation", addressLabel: "familiar")
        let description = try XCTUnwrap(supplied.entry.description)
        XCTAssertNil(description.clauses)
        let good = supplied.links[0]
        let wrongOwner = UsageRestriction.Link(languageID: description.languageID, restrictionID: good.restrictionID,
                                               entryID: "neighbor", formID: "alternate")
        let wrongVariety = UsageRestriction.Link(languageID: "foreign", restrictionID: good.restrictionID,
                                                 entryID: good.entryID, formID: good.formID)
        let unknownRestriction = UsageRestriction.Link(languageID: description.languageID, restrictionID: "unknown", entryID: "entry")
        let cases: [([UsageRestriction], [UsageRestriction.Link], [String])] = [
            (supplied.restrictions, [good, wrongOwner], ["links", "1", "formID"]),
            (supplied.restrictions, [good, wrongVariety], ["links", "1", "languageID"]),
            (supplied.restrictions, [good, unknownRestriction], ["links", "1", "restrictionID"]),
            (supplied.restrictions, [good, good], ["links", "1"]),
            (supplied.restrictions + [supplied.restrictions[0]], [], ["restrictions", "3", "id"]),
            (supplied.restrictions + [.init(id: "new", languageID: "foreign", requirements: [])], [], ["restrictions", "3", "languageID"])
        ]
        let words = try XCTUnwrap(description.words)
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        try cases.forEach { restrictions, links, path in
            do {
                try clauses.validateUsageRestrictions(restrictions, links: links)
                XCTFail("Expected invalid usage input")
            } catch let validation as Grammar.ValidationError {
                XCTAssertEqual(validation.path, path)
                XCTAssertThrowsError(try description.dictionaryWithUsageRestrictions(restrictions, links: links)) {
                    XCTAssertEqual($0 as? Grammar.ValidationError, validation)
                }
            }
        }
        let empty = try LanguageDescription(language: supplied.entry.language)
        let noWords = try empty.dictionaryWithUsageRestrictions(supplied.restrictions, links: [])
        XCTAssertNil(noWords.inspectDictionaryEntry("entry"))
        XCTAssertThrowsError(try empty.dictionaryWithUsageRestrictions(supplied.restrictions, links: [good])) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["links", "0", "entryID"])
        }
    }
}

private extension DictionaryUsageTests {
    struct Fixture {
        let entry: LanguageConfiguration.Entry
        let links: [UsageRestriction.Link]
        let restrictions: [UsageRestriction]
    }

    func assertMatchesScan(
        _ dictionary: LanguageDescription.DictionaryUsage, description: LanguageDescription,
        restrictions: [UsageRestriction], links: [UsageRestriction.Link]
    ) {
        func matching(entryID: String, formID: String?) -> [LanguageDescription.DictionaryUsageLink] {
            links.filter { $0.entryID == entryID && ($0.formID == nil || $0.formID == formID) }.compactMap { link in
                restrictions.first { $0.id == link.restrictionID }.map { .init(link: link, restriction: $0) }
            }
        }
        description.words?.entries.forEach { word in
            let result = dictionary.inspectDictionaryEntry(word.id)
            XCTAssertEqual(result?.usageLinks.map(\.link), links.filter { $0.entryID == word.id })
            word.forms.forEach { form in
                XCTAssertEqual(result?.usageLinks(forFormID: form.id), matching(entryID: word.id, formID: form.id))
            }
        }
        description.readings.forEach { reading in
            let spoken = dictionary.lookupDictionarySpeech(reading.phrase.forms)
            spoken.forms.forEach { form in
                XCTAssertEqual(form.usageLinks, matching(entryID: form.entryID, formID: form.form.id))
            }
            let result = dictionary.inspectDictionaryReading(reading.id)
            XCTAssertEqual(result?.uses.map(\.usageLinks), reading.words.compactMap { word in
                word.lexicalReference.map { matching(entryID: $0.entryID, formID: $0.formID) }
            })
        }
    }

    func fixture(id: String, addressLabel: String) throws -> Fixture {
        let segment = PhonemeFixture.vowel(id: "token")
        let spoken = try PhonologicalForm(id: "spoken", syllables: [.init(nucleus: [segment.id], stress: .unannotated)])
        let phonology = try Phonology(phonemes: [segment.id: segment])
        var language = try Language(id: id, name: id, phonologicalForms: [spoken.id: spoken], phonology: phonology)
        language.alias = "Descriptive fixture alias"
        let same = WordForm(id: "same", phonologicalFormIDs: [spoken.id])
        let first = WordEntry.withParadigm(id: "entry", senses: [], forms: [
            same, .init(id: "alternate", phonologicalFormIDs: [spoken.id])
        ], cells: [.init(id: "recorded", values: ["use": "one"], formIDs: [same.id])])
        let entries: [WordEntry] = [
            first, .init(id: "neighbor", senses: [], forms: [same]),
            .init(id: "unused", senses: [], forms: [.init(id: "unspoken")]),
            .init(id: "empty", senses: [], forms: [.init(id: "bare")])
        ]
        let grammar = try Grammar(languageID: id, categories: ["use": ["one"]], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        let rows: [(String, PreparedGrammaticalReading.Word.LexicalReference?)] = [
            ("chosen", .selectingCell(entryID: first.id, cellID: "recorded", formID: same.id)),
            ("missing-form", .selectingCell(entryID: first.id, cellID: "recorded")),
            ("alternate", .init(entryID: first.id, formID: "alternate")),
            ("neighbor", .init(entryID: "neighbor", formID: same.id)),
            ("unlexicalized", nil)
        ]
        let phrase = try PhonologicalPhrase(id: "phrase", forms: [spoken.id], boundaries: [])
        let readings = rows.map { readingID, reference in
            PreparedGrammaticalReading(id: readingID, languageID: id, phrase: phrase, words: [
                reference.map { .withLexicalReference(id: "word", reference: $0) } ?? .init(id: "word")
            ], morphemes: [.init(id: "use", morphemeID: "token", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])])
        }
        let system = WritingSystem(id: "system", spellings: [.init(id: "control", text: "control"), .init(id: "orphan", text: "orphan")])
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: readings.map {
            .init(id: $0.id, systemID: system.id, spellingID: "control", grammaticalReadingID: $0.id)
        } + [.init(id: "direct", systemID: system.id, spellingID: "control", spokenFormIDs: [spoken.id])])
        let description = try LanguageDescription(language: language, words: words, readings: readings, writing: writing)
        let restrictions: [UsageRestriction] = [
            .init(id: "neighbor-only", languageID: id, requirements: [.init(.register, allowedValues: ["formal"])]),
            .init(id: "specific", languageID: id, requirements: [.init(.politeness(.referent), allowedValues: ["honorific"])]),
            .init(id: "shared", languageID: id, requirements: [.init(.politeness(.addressee), allowedValues: [addressLabel])])
        ]
        let targets: [(String, String, String?)] = [
            ("specific", "entry", "same"), ("shared", "entry", nil), ("shared", "neighbor", nil),
            ("shared", "entry", "same"), ("neighbor-only", "neighbor", "same"), ("specific", "unused", nil),
            ("shared", "entry", "alternate")
        ]
        let links = targets.map {
            UsageRestriction.Link(languageID: id, restrictionID: $0.0, entryID: $0.1, formID: $0.2)
        }
        return try .init(entry: .init(language: language, description: description), links: links, restrictions: restrictions)
    }

    func withReopened(
        _ entries: [LanguageConfiguration.Entry], verify: ([LanguageConfiguration.Entry]) throws -> Void
    ) throws {
        try verify(entries)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("dictionary-usage.json")
            let bytes = try Schema26TestDocument.save(entries, at: url, version: 31)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, entries)
            try verify(reopened.entries)
            try reopened.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}
