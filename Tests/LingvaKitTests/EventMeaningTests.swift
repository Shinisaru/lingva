import LingvaKit
import XCTest

final class EventMeaningTests: XCTestCase {
    func testAbsentActorUnlinkedParticipantAndUnexpressedArgumentStayDistinct() throws {
        let clauses = try structure()
        let absent = try clauses.resolveEventMeanings([openBinding], in: opening(voice: .passive, actor: .unspecified))
        XCTAssertEqual(absent.first?.roles.map(\.role.roleID), ["affected"])
        let rows: [(Actor, ClauseReading.Argument.Realization?)] = [
            (.unlinked, nil), (.unexpressed, .unexpressed), (.unknown, .unknown)
        ]
        try rows.forEach { actor, realization in
            let reading = try opening(voice: .passive, actor: actor)
            let result = try clauses.resolveEventMeanings([openBinding], in: reading)
            let selected = try XCTUnwrap(result.first?.roles.first { $0.role.roleID == "actor" })
            XCTAssertEqual(selected.participant.id, "child")
            XCTAssertEqual(selected.argument?.realization, realization)
            XCTAssertEqual(selected.role.argumentID, realization == nil ? nil : "child-arg")
        }
    }

    func testActiveAndPassiveRetainParticipantsIndependentlyOfGrammaticalRelations() throws {
        let clauses = try structure()
        let rows: [(Voice, String, String)] = [(.active, "subject", "object"), (.passive, "oblique", "subject")]
        try rows.forEach { voice, actorRelation, affectedRelation in
            let sample = try opening(voice: voice)
            let meaning = try XCTUnwrap(clauses.resolveEventMeanings([openBinding], in: sample).first)
            XCTAssertEqual(meaning.event, sample.events.first)
            XCTAssertEqual(meaning.clause, sample.clauses.first)
            let predicateWord = try XCTUnwrap(sample.grammarReading.words.first { $0.id == "opened" })
            XCTAssertEqual(meaning.predicate, .word(word: predicateWord, sense: .init(id: "unfasten", gloss: "make open")))
            XCTAssertEqual(predicateWord.lexicalReference?.formID, voice == .active ? "past" : "past-participle")
            let actor = try XCTUnwrap(meaning.roles.first { $0.role.roleID == "actor" })
            XCTAssertEqual(actor.participant, .init(id: "child", label: "the child"))
            XCTAssertEqual(actor.argument?.relationID, actorRelation)
            XCTAssertEqual(actor.argument?.realization, .overt(.phrase("child-phrase")))
            let affected = try XCTUnwrap(meaning.roles.first { $0.role.roleID == "affected" })
            XCTAssertEqual(affected.participant, .init(id: "door", label: "the door"))
            XCTAssertEqual(affected.argument?.relationID, affectedRelation)
            XCTAssertEqual(affected.argument?.realization, .overt(.phrase("door-phrase")))
        }
    }

    func testExpressionUseIsExplicitAndClauseLocalEvenWithReusedIDs() throws {
        let clauses = try structure()
        let sample = try givingUp()
        let selected = expressionUse(clauseID: "clause", senseID: "abandon")
        let foreign = expressionUse(clauseID: "other", senseID: "relinquish")
        let binding = EventMeaning.Binding(eventID: "gave-up", predicate: .expression(useID: "use"))
        let otherBinding = EventMeaning.Binding(eventID: "other-event", predicate: .expression(useID: "use"))
        try [[selected, foreign], [foreign, selected]].forEach { order in
            let results = try clauses.resolveEventMeanings(
                [binding, otherBinding], expressionUses: order, expressionDeclarations: [giveUp], in: sample
            )
            let result = try XCTUnwrap(results.first)
            switch result.predicate {
            case let .expression(use):
                XCTAssertEqual(use.use, selected)
                XCTAssertEqual(use.sense, .init(id: "abandon", gloss: "abandon an effort"))
                XCTAssertEqual(use.components.map(\.word.id), ["gave", "up"])
                XCTAssertEqual(use.components.first?.word.lexicalReference, .init(entryID: "give", formID: "past"))
                XCTAssertEqual(use.arguments.first?.argument.realization, .overt(.word("it")))
            case .word:
                XCTFail("Expected the selected expression sense")
            }
            switch results.last?.predicate {
            case let .expression(use):
                XCTAssertEqual(use.use, foreign)
                XCTAssertEqual(use.sense.id, "relinquish")
                XCTAssertEqual(use.arguments.first?.argument.realization, .unknown)
            case .word, nil:
                XCTFail("Expected the other clause's expression use")
            }
            XCTAssertEqual(result.roles.first?.participant.id, "project")
            XCTAssertEqual(result.roles.first?.argument?.realization, .overt(.word("it")))
        }

        [[], [foreign]].forEach { supplied in
            assertInvalid(["eventBindings", "0", "predicate", "useID"], "expression use does not belong to the event's clause") {
                try clauses.resolveEventMeanings([binding], expressionUses: supplied, expressionDeclarations: [giveUp], in: sample)
            }
        }
        let anotherExpression = MultiwordExpression(
            id: "another", senses: [.init(id: "foreign-sense", gloss: "a different reading")],
            components: giveUp.components, argumentPositions: giveUp.argumentPositions
        )
        ["absent-sense", "foreign-sense"].forEach { senseID in
            assertInvalid(["uses", "0", "senseID"], "sense does not belong to selected expression") {
                try clauses.resolveEventMeanings(
                    [binding], expressionUses: [expressionUse(clauseID: "clause", senseID: senseID)],
                    expressionDeclarations: [giveUp, anotherExpression], in: sample
                )
            }
        }
        XCTAssertTrue(try clauses.resolveEventMeanings([], expressionUses: [selected], expressionDeclarations: [giveUp], in: sample).isEmpty)
    }

    func testForeignArgumentFailsAtTheExistingRolePathBeforeMeaningResolution() throws {
        let clauses = try structure()
        let source = try opening()
        let event = ClauseReading.Event(id: "opening", clauseID: "clause", roles: [
            .init(roleID: "actor", participantID: "child", argumentID: "foreign")
        ])
        let bad = ClauseReading(grammarReading: source.grammarReading, clauses: source.clauses, phrases: source.phrases,
                                events: [event], participants: source.participants, wordOrder: source.wordOrder)
        assertInvalid(["events", "0", "roles", "0", "argumentID"], "argument does not belong to the event's clause") {
            try clauses.resolveEventMeanings([], in: bad)
        }
    }

    func testMissingAndForeignWordSenseAndEventBindingsNameTheAuthoredField() throws {
        let clauses = try structure()
        let sample = try opening()
        let rows: [(EventMeaning.Binding, [String], String)] = [
            (.init(eventID: "absent", predicate: .word(wordID: "opened", senseID: "unfasten")),
             ["eventID"], "unknown event `absent`"),
            (.init(eventID: "opening", predicate: .word(wordID: "absent", senseID: "unfasten")),
             ["predicate", "wordID"], "unknown word occurrence `absent`"),
            (.init(eventID: "opening", predicate: .word(wordID: "other-opened", senseID: "unfasten")),
             ["predicate", "wordID"], "word is not the event clause's predicate"),
            (.init(eventID: "opening", predicate: .word(wordID: "opened", senseID: "shut")),
             ["predicate", "senseID"], "sense does not belong to the predicate's lexical entry"),
            (.init(eventID: "opening", predicate: .word(wordID: "opened", senseID: "absent")),
             ["predicate", "senseID"], "sense does not belong to the predicate's lexical entry"),
            (.init(eventID: "opening", predicate: .word(wordID: "opened", senseID: "begin")),
             ["predicate", "senseID"], "sense conflicts with the predicate word's selected sense")
        ]
        rows.forEach { binding, field, reason in
            assertInvalid(["eventBindings", "0"] + field, reason) {
                try clauses.resolveEventMeanings([binding], in: sample)
            }
        }
        assertInvalid(["eventBindings", "1", "eventID"], "duplicate binding for event `opening`") {
            try clauses.resolveEventMeanings([openBinding, openBinding], in: sample)
        }
        assertInvalid(["eventBindings", "0", "predicate", "wordID"], "predicate word has no selected lexical entry") {
            try clauses.resolveEventMeanings([openBinding], in: opening(hasEntry: false))
        }
    }

    func testRoleSwapChangesMeaningInEitherInterpretationOrder() throws {
        let clauses = try structure()
        let first = try opening()
        let second = try opening(swapped: true)
        XCTAssertEqual(first.grammarReading, second.grammarReading)
        XCTAssertEqual(first.events.map(\.id), second.events.map(\.id))
        let rows = [(first, "child", "door"), (second, "door", "child")]
        try [rows, Array(rows.reversed())].forEach { pair in
            try pair.forEach { reading, actor, affected in
                let result = try XCTUnwrap(clauses.resolveEventMeanings([openBinding], in: reading).first)
                XCTAssertEqual(result.roles.first { $0.role.roleID == "actor" }?.participant.id, actor)
                XCTAssertEqual(result.roles.first { $0.role.roleID == "affected" }?.participant.id, affected)
            }
        }
    }

    func testWordBindingCanSelectAnOpenSenseWithoutInferringOneForUnboundEvents() throws {
        let clauses = try structure()
        let reading = try opening(senseInReading: nil)
        XCTAssertTrue(try clauses.resolveEventMeanings([], in: opening()).isEmpty)
        let result = try XCTUnwrap(clauses.resolveEventMeanings([openBinding], in: reading).first)
        let word = try XCTUnwrap(reading.grammarReading.words.first { $0.id == "opened" })
        XCTAssertNil(word.lexicalReference?.senseID)
        XCTAssertEqual(result.predicate, .word(word: word, sense: .init(id: "unfasten", gloss: "make open")))
    }
}

private extension EventMeaningTests {
    enum Actor {
        case overt
        case unknown
        case unexpressed
        case unlinked
        case unspecified
    }

    enum Voice {
        case active
        case passive
    }

    func assertInvalid<Value>(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    func expressionUse(clauseID: String, senseID: String) -> MultiwordExpression.Use {
        .init(id: "use", clauseID: clauseID, expressionID: "give-up", senseID: senseID,
              components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
              arguments: [.init(positionID: "object", argumentID: "theme")])
    }

    var giveUp: MultiwordExpression {
        .init(id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort"), .init(id: "relinquish", gloss: "give up possession")],
              components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
              argumentPositions: [.init(id: "object", relationID: "object")])
    }

    func givingUp() throws -> ClauseReading {
        let words = [
            "gave": PreparedGrammaticalReading.Word.LexicalReference(entryID: "give", formID: "past"),
            "up": .init(entryID: "up")
        ]
        let prepared = try prepared(ids: ["she", "gave", "it", "up"], entries: words)
        let clause = ClauseReading.Clause(id: "clause", predicateWordID: "gave", phraseID: "sentence", arguments: [
            .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
        ])
        let other = ClauseReading.Clause(id: "other", predicateWordID: "gave", phraseID: "sentence", arguments: [
            .init(id: "theme", relationID: "object", realization: .unknown)
        ])
        return .init(grammarReading: prepared, clauses: [clause, other], phrases: [
            .init(id: "sentence", members: [.word("she"), .word("gave"), .word("it"), .word("up")])
        ], events: [
            .init(id: "gave-up", clauseID: "clause", roles: [.init(roleID: "affected", participantID: "project", argumentID: "theme")]),
            .init(id: "other-event", clauseID: "other", roles: [])
        ], participants: [.init(id: "project")], wordOrder: ["she", "gave", "it", "up"])
    }

    var openBinding: EventMeaning.Binding {
        .init(eventID: "opening", predicate: .word(wordID: "opened", senseID: "unfasten"))
    }

    func opening(voice: Voice = .active, actor: Actor = .overt, swapped: Bool = false,
                 hasEntry: Bool = true, senseInReading: String? = "unfasten") throws -> ClauseReading {
        let child = ["the-child", "child"]
        let door = ["the-door", "door"]
        let actorSpoken = actor == .overt
        let surface = voice == .active ? child + ["opened"] + door : door + ["was", "opened"] + (actorSpoken ? ["by"] + child : [])
        let ids = surface + ["other-opened"]
        var entries: [String: PreparedGrammaticalReading.Word.LexicalReference] = ["other-opened": .init(entryID: "open", formID: "past")]
        if hasEntry {
            entries["opened"] = .init(
                entryID: "open", formID: voice == .active ? "past" : "past-participle", senseID: senseInReading
            )
        }
        let grammarReading = try prepared(ids: ids, entries: entries)
        let actorRealization: ClauseReading.Argument.Realization?
        switch actor {
        case .overt: actorRealization = .overt(.phrase("child-phrase"))
        case .unknown: actorRealization = .unknown
        case .unexpressed: actorRealization = .unexpressed
        case .unlinked, .unspecified: actorRealization = nil
        }
        let childArgument = actorRealization.map {
            [ClauseReading.Argument(id: "child-arg", relationID: voice == .active ? "subject" : "oblique", realization: $0)]
        } ?? []
        let doorArgument = ClauseReading.Argument(id: "door-arg", relationID: voice == .active ? "object" : "subject",
                                                  realization: .overt(.phrase("door-phrase")))
        let clause = ClauseReading.Clause(id: "clause", predicateWordID: "opened", phraseID: "sentence",
                                          arguments: childArgument + [doorArgument], argumentsComplete: true)
        let other = ClauseReading.Clause(id: "other", predicateWordID: "other-opened", arguments: [
            .init(id: "foreign", relationID: "subject", realization: .unknown)
        ])
        let affected = ClauseReading.Role(roleID: swapped ? "actor" : "affected", participantID: "door", argumentID: "door-arg")
        let actorRoles: [ClauseReading.Role] = actor == .unspecified ? [] : [
            .init(roleID: swapped ? "affected" : "actor", participantID: "child", argumentID: actorRealization == nil ? nil : "child-arg")
        ]
        let people: [ClauseReading.Participant] = [.init(id: "door", label: "the door")]
            + (actor == .unspecified ? [] : [.init(id: "child", label: "the child")])
        let components: [ClauseReading.Member] = surface.filter { ["was", "opened", "by"].contains($0) }.map(ClauseReading.Member.word)
            + [.phrase("door-phrase")] + (actorSpoken ? [.phrase("child-phrase")] : [])
        let phrases: [ClauseReading.Phrase] = [
            .init(id: "sentence", members: components), .init(id: "door-phrase", members: door.map(ClauseReading.Member.word))
        ] + (actorSpoken ? [.init(id: "child-phrase", members: child.map(ClauseReading.Member.word))] : [])
        return .init(grammarReading: grammarReading, clauses: [clause, other], phrases: phrases,
                     events: [.init(id: "opening", clauseID: "clause", roles: actorRoles + [affected])], participants: people, wordOrder: ids)
    }

    func prepared(ids: [String], entries: [String: PreparedGrammaticalReading.Word.LexicalReference]) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "speech", forms: ids, boundaries: ids.dropFirst().map { _ in .word })
        return .init(id: "prepared", languageID: "events-example", phrase: phrase, words: ids.map { id in
            entries[id].map { .withLexicalReference(id: id, reference: $0) } ?? .init(id: id)
        }, morphemes: ids.enumerated().map { index, id in
            .init(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
        })
    }

    func structure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "events-example", categories: ["tense": ["past"]], morphemes: [.init(id: "unit")])
        let past = WordForm(id: "past", features: ["tense": .init(value: .specified("past"))])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "open", senses: [.init(id: "unfasten", gloss: "make open"), .init(id: "begin", gloss: "begin")], forms: [past, .init(id: "past-participle", features: [:])]),
            .init(id: "close", senses: [.init(id: "shut", gloss: "make shut")], forms: []),
            .init(id: "give", senses: [], forms: [past]),
            .init(id: "up", senses: [], forms: [])
        ])
        return try ClauseStructure(words: words, relationIDs: ["oblique", "object", "subject"], roleIDs: ["actor", "affected"])
    }
}
