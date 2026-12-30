import Foundation
import LingvaKit
import XCTest

final class SavedMeaningTests: XCTestCase {
    func testDetailedAndWholePredicatesRetainLocalExpressionsAndRolesWhenReordered() throws {
        let fixture = try SavedMeaningFixture()
        let detailed = try fixture.givingUp()
        let detailedAlternative = try fixture.givingUp(senseID: "relinquish", actorID: "effort")
        let mixed = try fixture.givingUp(mixed: true)
        let mixedAlternative = try fixture.givingUp(mixed: true, senseID: "relinquish", actorID: "effort")
        let authored = [detailed.reading, detailedAlternative.reading, mixed.reading, mixedAlternative.reading]
        let claims = [mixed.reading.grammarReading.id: mixed.claims]
        let primary = try fixture.makeEntry(authored, wholeForms: claims)
        let original = try XCTUnwrap(primary.description)

        XCTAssertEqual(authored[0].grammarReading, authored[1].grammarReading)
        XCTAssertEqual(authored[2].grammarReading, authored[3].grammarReading)
        XCTAssertEqual(authored.map { $0.events.map(\.id) }, Array(repeating: ["giving-up", "other-event"], count: 4))
        XCTAssertEqual(authored.map { $0.expressionUses.map(\.id) }, Array(repeating: ["use"], count: 4))
        XCTAssertEqual(original.readings.count, 2)
        XCTAssertEqual(original.wholeFormsByReadingID, claims)

        let meanings = try authored.map { try original.resolveSavedMeanings(in: $0, language: fixture.language) }
        XCTAssertEqual(meanings.map { $0.expressionUses.map(\.sense.id) }, [["abandon"], ["relinquish"], ["abandon"], ["relinquish"]])
        XCTAssertEqual(meanings.map { $0.eventMeanings.first?.roles.first?.participant.id }, ["woman", "effort", "woman", "effort"])
        try zip(authored, meanings).forEach { reading, result in
            let use = try XCTUnwrap(result.expressionUses.first)
            let event = try XCTUnwrap(result.eventMeanings.first)
            XCTAssertEqual(event.event, reading.events.first)
            XCTAssertEqual(event.predicate, .expression(use))
            XCTAssertEqual(use.components.map(\.word.id), ["gave", "up"])
            XCTAssertEqual(use.components.first?.word.lexicalReference?.entryID, "give")
            XCTAssertEqual(use.components.first?.word.lexicalReference?.formID, "gave")
            XCTAssertEqual(use.components.first?.word.lexicalReference?.cellID, "past")
            XCTAssertEqual(use.arguments.first?.argument.id, "theme")
            XCTAssertEqual(use.arguments.first?.argument.realization, .overt(.word("it")))
            XCTAssertEqual(try original.checkSavedConstructions(in: reading, language: fixture.language).first?.syntax.outcome, .fits)
        }

        try [authored, Array(authored.reversed())].enumerated().forEach { index, readings in
            let entry = try fixture.makeEntry(readings, wholeForms: claims)
            try withReopened(entry) { description, language in
                XCTAssertEqual(description.clauses?.expressions, [fixture.declaration])
                XCTAssertEqual(description.clauseReadings, readings)
                XCTAssertEqual(description.wholeFormsByReadingID, claims)
                let resolved = try description.clauseReadings.map { try description.resolveSavedMeanings(in: $0, language: language) }
                XCTAssertEqual(resolved, index == 0 ? meanings : Array(meanings.reversed()))
            }
        }
    }

    func testMissingSelectionsAndUnboundUsesRemainDistinct() throws {
        let fixture = try SavedMeaningFixture()
        let sample = try fixture.givingUp().reading
        let absent = sample.withMeaningSelections()
        let unbound = sample.withMeaningSelections(expressionUses: sample.expressionUses)
        let entry = try fixture.makeEntry([absent, unbound])

        try withReopened(entry) { description, language in
            let empty = try description.resolveSavedMeanings(in: absent, language: language)
            let useOnly = try description.resolveSavedMeanings(in: unbound, language: language)
            XCTAssertTrue(empty.expressionUses.isEmpty)
            XCTAssertTrue(empty.eventMeanings.isEmpty)
            XCTAssertEqual(unbound.events, sample.events)
            XCTAssertEqual(useOnly.expressionUses.map(\.use), sample.expressionUses)
            XCTAssertTrue(useOnly.eventMeanings.isEmpty)

            let clauses = try XCTUnwrap(description.clauses)
            XCTAssertTrue(try clauses.resolveEventMeanings([], in: unbound).isEmpty)
            XCTAssertTrue(try clauses.resolveExpressionUses([], declarations: clauses.expressions, in: unbound).isEmpty)
            XCTAssertEqual(try clauses.resolveEventMeanings(sample.eventBindings, expressionUses: sample.expressionUses,
                                                            expressionDeclarations: clauses.expressions, in: absent).count, 1)
            XCTAssertTrue(try description.resolveSavedMeanings(in: absent, language: language).eventMeanings.isEmpty)
        }
    }

    func testNeighboringInterpretationsCannotSupplyAnEventOrExpressionUse() throws {
        let fixture = try SavedMeaningFixture()
        let primary = try fixture.givingUp().reading
        let neighbor = try fixture.givingUp(senseID: "relinquish", useID: "neighbor-use", eventID: "neighbor-event").reading
        let valid = try fixture.makeEntry([primary, neighbor])
        let description = try XCTUnwrap(valid.description)
        XCTAssertEqual(primary.grammarReading, neighbor.grammarReading)
        XCTAssertEqual(try description.resolveSavedMeanings(in: neighbor, language: fixture.language).eventMeanings.count, 1)

        let foreignEvent = EventMeaning.Binding(eventID: "neighbor-event", predicate: .expression(useID: "use"))
        let foreignUse = EventMeaning.Binding(eventID: "giving-up", predicate: .expression(useID: "neighbor-use"))
        let cases = [
            (foreignEvent, ["eventID"], "unknown event"),
            (foreignUse, ["predicate", "useID"], "expression use does not belong to the event's clause")
        ]
        cases.forEach { binding, field, reason in
            let damaged = primary.withMeaningSelections(expressionUses: primary.expressionUses, eventBindings: [binding])
            assertInvalid(owner: fixture.language.id, path: ["description", "clauseReadings", "1", "eventBindings", "0"] + field,
                          reason: reason) {
                try fixture.makeEntry([neighbor, damaged])
            }
        }
    }

    func testReusedUseIDResolvesWithinEachEventsClause() throws {
        let fixture = try SavedMeaningFixture()
        let sample = try fixture.givingUp(mixed: true)
        let selected = try XCTUnwrap(sample.reading.expressionUses.first)
        let other = MultiwordExpression.Use(
            id: selected.id, clauseID: "other", expressionID: selected.expressionID, senseID: "relinquish",
            components: selected.components, arguments: [.init(positionID: "object", argumentID: "other-only")]
        )
        let otherBinding = EventMeaning.Binding(eventID: "other-event", predicate: .expression(useID: selected.id))
        let reading = sample.reading.withMeaningSelections(
            expressionUses: [selected, other], eventBindings: [otherBinding] + sample.reading.eventBindings
        )
        let claims = [reading.grammarReading.id: sample.claims]
        try withReopened(fixture.makeEntry([reading], wholeForms: claims)) { description, language in
            let result = try description.resolveSavedMeanings(in: reading, language: language)
            XCTAssertEqual(result.expressionUses.map(\.use.clauseID), ["main", "other"])
            XCTAssertEqual(result.expressionUses.map(\.sense.id), ["abandon", "relinquish"])
            XCTAssertEqual(result.eventMeanings.map(\.event.id), ["other-event", "giving-up"])
            let firstUse = try XCTUnwrap(result.expressionUses.first)
            let otherUse = try XCTUnwrap(result.expressionUses.dropFirst().first)
            XCTAssertEqual(result.eventMeanings.map(\.predicate), [.expression(otherUse), .expression(firstUse)])
            XCTAssertEqual(otherUse.arguments.first?.argument.realization, .unknown)
        }

        let invalid = reading.withMeaningSelections(expressionUses: [selected], eventBindings: [otherBinding])
        assertInvalid(owner: fixture.language.id,
                      path: ["description", "clauseReadings", "0", "eventBindings", "0", "predicate", "useID"],
                      reason: "expression use does not belong to the event's clause") {
            try fixture.makeEntry([invalid], wholeForms: claims)
        }
    }

    func testUnusedDeclarationsAndUnboundUsesValidateOnConstruction() throws {
        let fixture = try SavedMeaningFixture()
        let decl = fixture.declaration
        let invalid = MultiwordExpression(id: "unused", senses: decl.senses,
                                          components: [.init(id: "verb", entryID: "missing"), decl.components[1]],
                                          argumentPositions: decl.argumentPositions)
        XCTAssertThrowsError(try fixture.clauses.withExpressionDeclarations([decl, invalid])) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["expressions", "1", "components", "0", "entryID"])
        }

        let sample = try fixture.givingUp(senseID: "transfer").reading
        let useOnly = sample.withMeaningSelections(expressionUses: sample.expressionUses)
        assertInvalid(owner: fixture.language.id, path: ["description", "clauseReadings", "0", "expressionUses", "0", "senseID"],
                      reason: "sense does not belong to selected expression") {
            try fixture.makeEntry([useOnly])
        }

        try withReopened(fixture.makeEntry([])) { description, _ in
            XCTAssertEqual(description.clauses?.expressions, [decl])
            XCTAssertTrue(description.clauseReadings.isEmpty)
        }
    }

    func testWordPredicatesKeepRolesAcrossVoiceAndDistinguishUnknownActors() throws {
        let fixture = try SavedMeaningFixture()
        let active = try fixture.opening(passive: false, actor: .overt)
        let passive = try fixture.opening(passive: true, actor: .overt)
        let noActor = try fixture.opening(passive: true, actor: .unspecified)
        let knownActor = try fixture.opening(passive: true, actor: .unlinked)
        XCTAssertEqual(noActor.grammarReading, knownActor.grammarReading)
        let entry = try fixture.makeEntry([active, passive, noActor, knownActor])

        try withReopened(entry) { description, language in
            let results = try description.clauseReadings.map { reading in
                let result = try description.resolveSavedMeanings(in: reading, language: language)
                XCTAssertTrue(result.expressionUses.isEmpty)
                let meaning = try XCTUnwrap(result.eventMeanings.first)
                let predicate = try XCTUnwrap(reading.grammarReading.words.first { $0.id == "opened" })
                XCTAssertEqual(meaning.predicate, .word(word: predicate, sense: .init(id: "unfasten", gloss: "make open")))
                return meaning
            }
            XCTAssertEqual(results[0].roles.map(\.participant.id), ["child", "door"])
            XCTAssertEqual(results[1].roles.map(\.participant.id), ["child", "door"])
            XCTAssertEqual(results[0].roles.compactMap(\.argument?.relationID), ["subject", "object"])
            XCTAssertEqual(results[1].roles.compactMap(\.argument?.relationID), ["oblique", "subject"])
            XCTAssertEqual(results[2].roles.map(\.role.roleID), ["affected"])
            XCTAssertEqual(results[2].roles.map(\.participant.id), ["door"])
            let unlinked = try XCTUnwrap(results[3].roles.first)
            XCTAssertEqual(unlinked.role.roleID, "actor")
            XCTAssertEqual(unlinked.participant.id, "child")
            XCTAssertNil(unlinked.argument)
            XCTAssertNil(unlinked.role.argumentID)
        }
    }
}

private extension SavedMeaningTests {
    func assertInvalid<Value>(
        owner: String, path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actualPath, actualReason):
                XCTAssertEqual(languageID, owner, file: file, line: line)
                XCTAssertEqual(actualPath, path, file: file, line: line)
                XCTAssertTrue(actualReason.contains(reason), actualReason, file: file, line: line)
            default:
                XCTFail("Expected a meaning selection error, got \(error)", file: file, line: line)
            }
        }
    }

    func withReopened(
        _ entry: LanguageConfiguration.Entry, check: (LanguageDescription, Language) throws -> Void
    ) throws {
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("meaning.json")
            let bytes = try Schema26TestDocument.save([entry], at: url, version: 30)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, [entry])
            let member = try XCTUnwrap(reopened.entries.first)
            try check(XCTUnwrap(member.description), member.language)
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: url, version: 30), bytes)
        }
    }
}

struct SavedMeaningFixture {
    enum Actor: Equatable {
        case overt
        case unlinked
        case unspecified
    }

    let clauses: ClauseStructure
    let declaration: MultiwordExpression
    let language: Language

    init(languageID: String = "saved-meaning-test") throws {
        // Opaque one-segment forms isolate the storage and ownership checks from phonetic modeling.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let segment = Phoneme(id: "token", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                              quantity: .unmarked)
        let phonology = try Phonology(phonemes: [segment.id: segment])
        let forms = try ["she", "gave", "it", "up", "the", "child", "opened", "door", "was", "by"].map {
            try PhonologicalForm(id: $0, syllables: [.init(nucleus: [segment.id], stress: .unannotated)])
        }
        let language = try Language(id: languageID, name: "Saved English meaning controls",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: [
            .withParadigm(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
                .init(id: "gave", phonologicalFormIDs: ["gave"])
            ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])]),
            .init(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])]),
            .init(id: "open", senses: [.init(id: "unfasten", gloss: "make open")], forms: [
                .init(id: "past", phonologicalFormIDs: ["opened"]), .init(id: "past-participle", phonologicalFormIDs: ["opened"])
            ])
        ])
        let declaration = MultiwordExpression(
            id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort"), .init(id: "relinquish", gloss: "give up possession")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        let base = try ClauseStructure.withPatterns(
            words: words, relationIDs: ["subject", "object", "oblique"], roleIDs: ["actor", "affected"],
            clausePatterns: [.init(id: "giving", slots: [.init(id: "verb", allowedFillers: [.lexicalEntry("give")])])]
        )
        clauses = try base.withExpressionDeclarations([declaration])
        self.declaration = declaration
        self.language = language
    }

    func givingUp(
        mixed: Bool = false, senseID: String = "abandon", actorID: String = "woman", useID: String = "use",
        eventID: String = "giving-up"
    ) throws -> (reading: ClauseReading, claims: [WordStructure.WholeFormCoverage]) {
        let ids = ["she", "gave", "it", "up"]
        let prepared = try prepare(
            id: mixed ? "giving-mixed" : "giving-detailed", surface: ids,
            references: [
                "gave": .selectingCell(entryID: "give", cellID: "past", formID: "gave", senseID: "transfer"),
                "up": .init(entryID: "up", formID: "up")
            ], wholeWord: mixed ? "gave" : nil
        )
        let roles: [ClauseReading.Role] = [
            .init(roleID: "actor", participantID: actorID, argumentID: actorID == "woman" ? "subject" : "theme"),
            .init(roleID: "affected", participantID: actorID == "woman" ? "effort" : "woman",
                  argumentID: actorID == "woman" ? "theme" : "subject")
        ]
        let reading = ClauseReading.withConstructionSelections(
            grammarReading: prepared.reading,
            clauses: [
                .init(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [
                    .init(id: "subject", relationID: "subject", realization: .overt(.word("she"))),
                    .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
                ], argumentsComplete: true),
                .init(id: "other", predicateWordID: "gave", phraseID: "sentence", arguments: [
                    .init(id: "other-only", relationID: "object", realization: .unknown)
                ])
            ],
            phrases: [
                .init(id: "sentence", members: [.word("she"), .phrase("predicate-group")]),
                .init(id: "predicate-group", members: [.word("gave"), .word("it"), .word("up")])
            ],
            events: [.init(id: eventID, clauseID: "main", roles: roles), .init(id: "other-event", clauseID: "other", roles: [])],
            participants: [.init(id: "woman"), .init(id: "effort")],
            wordOrder: ids,
            constructionSelections: [
                .init(patternID: "giving", assignment: .init(clauseID: "main", slots: [
                    .init(slotID: "verb", occurrences: [.member(.word("gave"))])
                ]))
            ]
        ).withMeaningSelections(
            expressionUses: [.init(id: useID, clauseID: "main", expressionID: declaration.id, senseID: senseID,
                                   components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
                                   arguments: [.init(positionID: "object", argumentID: "theme")])],
            eventBindings: [.init(eventID: eventID, predicate: .expression(useID: useID))]
        )
        return (reading, prepared.claims)
    }

    func makeEntry(
        _ clauseReadings: [ClauseReading], wholeForms: [String: [WordStructure.WholeFormCoverage]] = [:], clauses: ClauseStructure? = nil
    ) throws -> LanguageConfiguration.Entry {
        var registered: Set<String> = []
        let readings = clauseReadings.map(\.grammarReading).filter { registered.insert($0.id).inserted }
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses ?? self.clauses, readings: readings, clauseReadings: clauseReadings,
            wholeFormsByReadingID: wholeForms
        )
        return try .init(language: language, description: description)
    }

    func opening(passive: Bool, actor: Actor) throws -> ClauseReading {
        let child = ["the-child", "child"]
        let door = ["the-door", "door"]
        let spokenActor = actor == .overt
        let subject = passive ? door : child
        let predicate = passive ? ["was", "opened"] : ["opened"]
        let remainder = passive ? (spokenActor ? ["by"] + child : []) : door
        let surface = subject + predicate + remainder
        let readingID = passive ? (spokenActor ? "opening-passive" : "opening-without-by-phrase") : "opening-active"
        let prepared = try prepare(
            id: readingID, surface: surface, references: [
                "opened": .init(entryID: "open", formID: passive ? "past-participle" : "past")
            ]
        )
        let childArgument: [ClauseReading.Argument] = spokenActor ? [
            .init(id: "child-arg", relationID: passive ? "oblique" : "subject", realization: .overt(.phrase("child-phrase")))
        ] : []
        let doorArgument = ClauseReading.Argument(id: "door-arg", relationID: passive ? "subject" : "object",
                                                  realization: .overt(.phrase("door-phrase")))
        let actorRole: [ClauseReading.Role] = actor == .unspecified ? [] : [
            .init(roleID: "actor", participantID: "child", argumentID: spokenActor ? "child-arg" : nil)
        ]
        let members = surface.filter { ["was", "opened", "by"].contains($0) }.map(ClauseReading.Member.word)
            + [.phrase("door-phrase")] + (spokenActor ? [.phrase("child-phrase")] : [])
        let phrases: [ClauseReading.Phrase] = [
            .init(id: "sentence", members: members),
            .init(id: "door-phrase", members: door.map(ClauseReading.Member.word))
        ] + (spokenActor ? [.init(id: "child-phrase", members: child.map(ClauseReading.Member.word))] : [])
        return ClauseReading(
            grammarReading: prepared.reading, clauses: [
                .init(id: "opening-clause", predicateWordID: "opened", phraseID: "sentence",
                      arguments: childArgument + [doorArgument], argumentsComplete: true)
            ],
            phrases: phrases,
            events: [.init(id: "opening", clauseID: "opening-clause", roles: actorRole + [
                .init(roleID: "affected", participantID: "door", argumentID: "door-arg")
            ])],
            participants: [.init(id: "door")] + (actor == .unspecified ? [] : [.init(id: "child")]),
            wordOrder: surface
        ).withMeaningSelections(eventBindings: [.init(eventID: "opening", predicate: .word(wordID: "opened", senseID: "unfasten"))])
    }
}

private extension SavedMeaningFixture {
    func prepare(
        id: String, surface: [String], references: [String: PreparedGrammaticalReading.Word.LexicalReference],
        wholeWord: String? = nil
    ) throws -> (reading: PreparedGrammaticalReading, claims: [WordStructure.WholeFormCoverage]) {
        let repeatedForms = ["the-child": "the", "the-door": "the"]
        let phrase = try PhonologicalPhrase(id: id + "-speech", forms: surface.map { repeatedForms[$0] ?? $0 },
                                             boundaries: surface.dropFirst().map { _ in .word })
        let reading = PreparedGrammaticalReading(id: id, languageID: language.id, phrase: phrase, words: surface.map { wordID in
            references[wordID].map { .withLexicalReference(id: wordID, reference: $0) } ?? .init(id: wordID)
        }, morphemes: surface.enumerated().compactMap { index, wordID in
            if wordID == wholeWord { return nil }
            return .init(id: "m-" + wordID, morphemeID: "token", grammaticalWordID: wordID,
                         spans: [.init(wordIndex: index, segments: 0..<1)])
        })
        let claims = surface.enumerated().compactMap { index, wordID -> WordStructure.WholeFormCoverage? in
            guard wordID == wholeWord else { return nil }
            return .init(grammaticalWordID: wordID, spokenPositions: [.init(readingID: id, wordIndex: index)])
        }
        return (reading, claims)
    }
}
