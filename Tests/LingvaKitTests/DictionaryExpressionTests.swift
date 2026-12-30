import Foundation
import LingvaKit
import XCTest

final class DictionaryExpressionTests: XCTestCase {
    func testEntryShowsDeclarationsWithoutExamplesAndKeepsComponentSensesSeparate() throws {
        let entry = try makeEntry(languageID: "expression-entry")
        try withReopened([entry]) { entries in
            let description = try XCTUnwrap(entries[0].description)
            let give = try XCTUnwrap(description.inspectDictionaryEntry("give"))
            let up = try XCTUnwrap(description.inspectDictionaryEntry("up"))
            let open = try XCTUnwrap(description.inspectDictionaryEntry("open"))
            XCTAssertEqual(give.expressions.map(\.declaration.id), ["give-repeated", "give-up"])
            XCTAssertEqual(up.expressions.map(\.declaration.id), ["give-up"])
            XCTAssertTrue(open.expressions.isEmpty)
            XCTAssertTrue(give.expressions[0].uses.isEmpty)
            XCTAssertEqual(give.expressions[0].declaration.components.map(\.entryID), ["give", "give"])
            XCTAssertNil(description.inspectDictionaryEntry("missing"))

            let giveUp = give.expressions[1]
            XCTAssertEqual(giveUp.uses, up.expressions[0].uses)
            XCTAssertEqual(giveUp.uses.map(\.resolvedUse.sense.id), ["relinquish", "abandon", "abandon"])
            XCTAssertEqual(giveUp.uses.map(\.interpretationIndex), [0, 2, 4])
            let mixed = try XCTUnwrap(giveUp.uses.first)
            XCTAssertEqual(mixed.componentUses.map(\.word.id), ["gave", "up"])
            XCTAssertEqual(mixed.componentUses.map(\.senses), [
                .selected(.init(id: "transfer", gloss: "transfer possession")), .candidates([])
            ])
            XCTAssertEqual(mixed.componentUses.first?.cell?.id, "past")
            XCTAssertEqual(mixed.componentUses.first?.wholeForm?.spokenPositions.map(\.wordIndex), [1])
            XCTAssertEqual(mixed.resolvedUse.arguments.map(\.argument.realization), [.overt(.word("it"))])
            XCTAssertEqual(mixed.eventMeanings.map(\.binding.eventID), ["giving-up"])
            XCTAssertTrue(giveUp.uses[1].eventMeanings.isEmpty)
            XCTAssertNil(giveUp.uses[2].componentUses.first?.wholeForm)
            XCTAssertEqual(giveUp.uses[2].componentUses.first?.morphemes.first?.spans.first?.wordIndex, 1)
        }
    }

    func testReorderedInterpretationsAndReusedIDsMatchPublicScanAcrossVarieties() throws {
        let first = try makeEntry(languageID: "expression-first")
        let second = try makeEntry(languageID: "expression-second", reversed: true)
        try [[first, second], [second, first]].forEach { order in
            try withReopened(order) { entries in
                let byVariety = try entries.map { entry in
                    let description = try XCTUnwrap(entry.description)
                    let give = try XCTUnwrap(description.inspectDictionaryEntry("give"))
                    return (description.languageID, give.expressions.flatMap(\.uses).map(\.resolvedUse.sense.gloss))
                }
                byVariety.forEach { id, glosses in
                    let expected = id == first.language.id
                        ? ["give up possession", "abandon an effort", "abandon an effort"]
                        : ["abandon an effort in the second variety", "abandon an effort in the second variety", "give up possession"]
                    XCTAssertEqual(glosses, expected)
                }
            }
        }
    }

    func testSameUseIDInTwoClausesKeepsSeparateArgumentsAndBindingOrder() throws {
        let fixture = try SavedMeaningFixture()
        let recorded = try fixture.givingUp()
        let original = recorded.reading
        let firstUse = try XCTUnwrap(original.expressionUses.first)
        let otherClause = try XCTUnwrap(original.clauses.last)
        let otherUse = MultiwordExpression.Use(
            id: firstUse.id, clauseID: otherClause.id, expressionID: firstUse.expressionID, senseID: "relinquish",
            components: Array(firstUse.components.reversed()),
            arguments: [.init(positionID: "object", argumentID: "other-only")]
        )
        let firstClause = try XCTUnwrap(original.clauses.first)
        let secondEvent = ClauseReading.Event(id: "second-main", clauseID: firstClause.id, roles: [])
        let wordEvent = ClauseReading.Event(id: "word-event", clauseID: firstClause.id, roles: [])
        let interpretation = ClauseReading(
            grammarReading: original.grammarReading, clauses: original.clauses, phrases: original.phrases,
            events: original.events + [secondEvent, wordEvent], participants: original.participants, wordOrder: original.wordOrder
        ).withMeaningSelections(expressionUses: [otherUse, firstUse], eventBindings: [
            .init(eventID: secondEvent.id, predicate: .expression(useID: firstUse.id)),
            .init(eventID: wordEvent.id, predicate: .word(wordID: "gave", senseID: "transfer")),
            .init(eventID: "other-event", predicate: .expression(useID: otherUse.id))
        ] + original.eventBindings)
        let entry = try fixture.makeEntry([interpretation, interpretation])
        try withReopened([entry]) { entries in
            let description = try XCTUnwrap(entries[0].description)
            let uses = try XCTUnwrap(description.inspectDictionaryReading(original.grammarReading.id)).expressionUses
            XCTAssertEqual(uses.map(\.interpretationIndex), [0, 0, 1, 1])
            XCTAssertEqual(uses.map(\.resolvedUse.clause.id), ["other", "main", "other", "main"])
            XCTAssertEqual(uses.map { $0.resolvedUse.arguments.map(\.argument.realization) },
                           [[.unknown], [.overt(.word("it"))], [.unknown], [.overt(.word("it"))]])
            XCTAssertEqual(uses.map { $0.eventMeanings.map(\.event.id) },
                           [["other-event"], ["second-main", "giving-up"], ["other-event"], ["second-main", "giving-up"]])
            XCTAssertTrue(uses.allSatisfy { $0.componentUses.map(\.word.id) == ["gave", "up"] })
        }
    }

    func testSpellingAndSpeechAttachExpressionsOnlyThroughSelectedReadings() throws {
        let entry = try makeEntry(languageID: "expression-writing")
        try withReopened([entry]) { entries in
            let description = try XCTUnwrap(entries[0].description)
            let spelling = try XCTUnwrap(description.lookupDictionarySpelling("she gave it up", in: "latin").first)
            XCTAssertEqual(spelling.links.map(\.link.id), ["detailed-link", "mixed-link", "bare-link", "speech-link"])
            XCTAssertEqual(spelling.links.map(\.scope), [.reading, .reading, .reading, .speechOnly])
            XCTAssertEqual(spelling.links.map { $0.reading?.expressionUses.map(\.interpretationIndex) }, [[4], [0, 2], [], nil])
            XCTAssertEqual(spelling.links[1].alignments.map(\.target), [
                .reading(readingID: "giving-mixed", grammaticalWordID: "up"),
                .reading(readingID: "giving-mixed", grammaticalWordID: "gave"), .direct
            ])
            let entryLinks = try XCTUnwrap(description.inspectDictionaryEntry("give")).spellings.flatMap(\.links)
            XCTAssertEqual(entryLinks.map(\.scope), [.reading, .reading, .reading])
            XCTAssertEqual(entryLinks[1].alignments.map(\.target), [.reading(readingID: "giving-mixed", grammaticalWordID: "gave"), .direct])
            XCTAssertEqual(entryLinks[1].reading?.expressionUses.first?.componentUses.map(\.entryID), ["give", "up"])
            XCTAssertEqual(entryLinks[1].reading?.uses.map(\.entryID), ["give"])

            let speech = description.lookupDictionarySpeech(["she", "gave", "it", "up"])
            XCTAssertEqual(speech.spellings, [spelling])
            XCTAssertEqual(speech.readings.map(\.reading.id), ["giving-detailed", "giving-mixed", "bare", "no-interpretation"])
            XCTAssertEqual(speech.readings.map { $0.expressionUses.map(\.interpretationIndex) }, [[4], [0, 2], [], []])
            XCTAssertTrue(description.lookupDictionarySpeech(["gave", "up"]).readings.isEmpty)
            XCTAssertTrue(description.lookupDictionarySpelling("gave up", in: "latin").isEmpty)
        }
    }
}

private extension DictionaryExpressionTests {
    func assertMatchesScan(_ entry: LanguageConfiguration.Entry) throws {
        let description = try XCTUnwrap(entry.description)
        let interpretations = try description.clauseReadings.enumerated().map { index, interpretation in
            (index, interpretation.grammarReading.id, try description.resolveSavedMeanings(in: interpretation, language: entry.language))
        }
        let all: [LanguageDescription.DictionaryExpressionUse] = try interpretations.flatMap { index, readingID, meanings in
            let registered = try XCTUnwrap(description.inspectDictionaryReading(readingID))
            return try meanings.expressionUses.map { use in
                let components = try use.components.map { component in
                    try XCTUnwrap(registered.uses.first { $0.word.id == component.word.id })
                }
                let events = meanings.eventMeanings.filter { $0.predicate == .expression(use) }
                return LanguageDescription.DictionaryExpressionUse(
                    readingID: readingID, interpretationIndex: index, resolvedUse: use,
                    componentUses: components, eventMeanings: events
                )
            }
        }
        description.readings.forEach { reading in
            XCTAssertEqual(description.inspectDictionaryReading(reading.id)?.expressionUses, all.filter { $0.readingID == reading.id })
        }
        description.words?.entries.forEach { entry in
            let declarations = description.clauses?.expressions.filter { expression in
                expression.components.contains { $0.entryID == entry.id }
            } ?? []
            let expected = declarations.map { declaration in
                LanguageDescription.DictionaryExpressionInspection(declaration: declaration, uses: all.filter {
                    $0.resolvedUse.use.expressionID == declaration.id
                })
            }
            XCTAssertEqual(description.inspectDictionaryEntry(entry.id)?.expressions, expected)
        }
        description.writing?.systems.forEach { system in
            system.spellings.forEach { spelling in
                description.lookupDictionarySpelling(spelling.text, in: system.id).flatMap(\.links).forEach { link in
                    let expected = link.link.grammaticalReadingID.map { id in all.filter { $0.readingID == id } }
                    XCTAssertEqual(link.reading?.expressionUses, expected)
                }
            }
        }
        description.readings.forEach { reading in
            let speech = description.lookupDictionarySpeech(reading.phrase.forms)
            let expected = description.readings.filter { $0.phrase.forms == reading.phrase.forms }.map { reading in
                all.filter { $0.readingID == reading.id }
            }
            XCTAssertEqual(speech.readings.map(\.expressionUses), expected)
        }
    }

    func makeEntry(languageID: String, reversed: Bool = false) throws -> LanguageConfiguration.Entry {
        let fixture = try SavedMeaningFixture(languageID: languageID)
        let detailed = try fixture.givingUp()
        let mixed = try fixture.givingUp(mixed: true, senseID: "relinquish")
        let unbound = try fixture.givingUp(mixed: true)
        let usesWithoutEvent = unbound.reading.withMeaningSelections(expressionUses: unbound.reading.expressionUses)
        let samePreparedWithoutUse = mixed.reading.withMeaningSelections()
        let bare = PreparedGrammaticalReading(id: "bare", languageID: languageID, phrase: detailed.reading.grammarReading.phrase,
                                              words: detailed.reading.grammarReading.words, morphemes: detailed.reading.grammarReading.morphemes)
        let wordOnly = ClauseReading(grammarReading: bare, clauses: detailed.reading.clauses, phrases: detailed.reading.phrases,
                                     events: detailed.reading.events, participants: detailed.reading.participants,
                                     wordOrder: detailed.reading.wordOrder).withMeaningSelections(
            eventBindings: [.init(eventID: "giving-up", predicate: .word(wordID: "gave", senseID: "transfer"))]
        )
        let noInterpretation = PreparedGrammaticalReading(id: "no-interpretation", languageID: languageID, phrase: bare.phrase,
                                                          words: bare.words, morphemes: bare.morphemes)
        let seeded = [mixed.reading, samePreparedWithoutUse, usesWithoutEvent, wordOnly, detailed.reading]
        let interpretations = reversed ? Array(seeded.reversed()) : seeded
        let readings = [detailed.reading.grammarReading, mixed.reading.grammarReading, bare, noInterpretation]
        let exampleless = MultiwordExpression(
            id: "give-repeated", senses: [.init(id: "exampleless", gloss: "a synthetic declaration without a saved use")],
            components: [.init(id: "first", entryID: "give"), .init(id: "second", entryID: "give")]
        )
        let giveUp = MultiwordExpression(
            id: fixture.declaration.id,
            senses: [.init(id: "abandon", gloss: reversed ? "abandon an effort in the second variety" : "abandon an effort"),
                     .init(id: "relinquish", gloss: "give up possession")],
            components: fixture.declaration.components, argumentPositions: fixture.declaration.argumentPositions
        )
        let clauses = try fixture.clauses.withExpressionDeclarations([exampleless, giveUp])
        let coverage = [mixed.reading.grammarReading.id: mixed.claims]
        let writing = try makeWriting(fixture: fixture, readings: Array(readings.prefix(3)), coverage: coverage)
        let description = try LanguageDescription.withWholeFormCoverage(
            language: fixture.language, clauses: clauses, readings: readings, clauseReadings: interpretations,
            writing: writing, wholeFormsByReadingID: coverage
        )
        return try .init(language: fixture.language, description: description)
    }

    func makeWriting(
        fixture: SavedMeaningFixture, readings: [PreparedGrammaticalReading], coverage: [String: [WordStructure.WholeFormCoverage]]
    ) throws -> WritingDescription {
        let unitTexts = ["she", " ", "gave", "it", "up"]
        let system = WritingSystem(id: "latin", units: unitTexts.map { .init(id: $0, text: $0) }, spellings: [
            .init(id: "sentence", text: "she gave it up", unitIDs: ["she", " ", "gave", " ", "it", " ", "up"])
        ])
        let names = ["detailed-link", "mixed-link", "bare-link"]
        let forms = ["she", "gave", "it", "up"]
        let links = zip(names, readings).map { id, reading in
            WritingDescription.Link(id: id, systemID: system.id, spellingID: "sentence", spokenFormIDs: id == "mixed-link" ? forms : nil,
                                    grammaticalReadingID: reading.id)
        } + [.init(id: "speech-link", systemID: system.id, spellingID: "sentence", spokenFormIDs: forms)]
        let targets: [(Int, Int, WritingDescription.StoredAlignment.Target)] = [
            (6, 3, .reading(readingID: "giving-mixed", grammaticalWordID: "up")),
            (2, 1, .reading(readingID: "giving-mixed", grammaticalWordID: "gave")), (2, 1, .direct)
        ]
        let alignments = targets.map { position, formIndex, target in
            WritingDescription.StoredAlignment(alignment: .init(languageID: fixture.language.id, linkID: "mixed-link", groups: [
                .init(unitPositions: [position], target: .segments([.init(linkID: "mixed-link", formIndex: formIndex, segments: 0..<1)]))
            ]), target: target)
        }
        return try .withSpellingEvidence(language: fixture.language, words: fixture.clauses.words, systems: [system], readings: readings,
                                        links: links, wholeFormsByReadingID: coverage, alignments: alignments)
    }

    func withReopened(
        _ entries: [LanguageConfiguration.Entry], verify: ([LanguageConfiguration.Entry]) throws -> Void
    ) throws {
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("dictionary-expressions.json")
            let bytes = try Schema26TestDocument.save(entries, at: url, version: 30)
            let loaded = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(loaded.entries, entries)
            try [entries, loaded.entries].forEach { entries in
                try entries.forEach(assertMatchesScan)
                try verify(entries)
            }
            try loaded.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}
