import LingvaKit
import XCTest

final class MeaningScopeTests: XCTestCase {
    func testAlternativesKeepOrderAndOperatorIDsAreLocalToEachAnalysis() throws {
        let clauses = try structure()
        let sample = try leaving()
        let prohibited = prohibition()
        let optional = waivedObligation()
        let bare = MeaningScope.Analysis(root: .event("leaving"))
        try [[prohibited, optional, bare], [bare, optional, prohibited]].forEach { alternatives in
            let scopes = try clauses.resolveMeaningScopes(
                [.init(eventID: "leaving", scope: .analyses(alternatives))], eventBindings: [leaveBinding], in: sample
            )
            XCTAssertEqual(scopes.map(\.scope), [.analyses(alternatives)])
        }
    }

    func testBareEventIsDistinctFromOmittedOrUnspecifiedScope() throws {
        let clauses = try structure()
        let sample = try leaving()
        let expected = try XCTUnwrap(clauses.resolveEventMeanings([leaveBinding], in: sample).first)
        let bare = MeaningScope.Selection.analyses([.init(root: .event("leaving"))])
        let rows: [([MeaningScope.Binding], MeaningScope.Selection)] = [
            ([], .unspecified),
            ([.init(eventID: "leaving", scope: .unspecified)], .unspecified),
            ([.init(eventID: "leaving", scope: bare)], bare)
        ]
        try rows.forEach { bindings, selection in
            XCTAssertEqual(
                try clauses.resolveMeaningScopes(bindings, eventBindings: [leaveBinding], in: sample),
                [.init(event: expected, scope: selection)]
            )
        }
        XCTAssertEqual(try clauses.resolveMeaningScopes([], eventBindings: [], in: sample), [])
    }

    func testDeepValidAndCyclicGraphsAreValidatedAtTheirAuthoredOrdinals() throws {
        let clauses = try structure()
        let sample = try leaving()
        let count = 24_000
        let chain = (0..<count).map { index in
            MeaningScope.Operator(
                id: String(index), kind: index.isMultiple(of: 2) ? .obligation : .negation,
                operand: index + 1 == count ? .event("leaving") : .operation(String(index + 1))
            )
        }
        let reverse = Array(chain.reversed())
        let valid = MeaningScope.Analysis(root: .operation("0"), operators: reverse)
        XCTAssertEqual(try resolve(valid, using: clauses, in: sample).first?.scope, .analyses([valid]))

        var invalid = reverse
        invalid[0] = .init(id: String(count - 1), kind: .negation, operand: .operation("12000"))
        assertInvalid(analysisPath + ["operators", "0", "operand"], "scope operand closes a cycle") {
            try resolve(.init(root: .operation("0"), operators: invalid), using: clauses, in: sample)
        }
    }

    func testEachOperatorAloneAndBothOrdersKeepTheirExplicitEdges() throws {
        let clauses = try structure()
        let rows: [([String], MeaningScope.Analysis, [MeaningScope.Kind])] = [
            (["you", "do", "not", "leave"],
             .init(root: .operation("not"), operators: [.init(id: "not", kind: .negation, operand: .event("leaving"))]), [.negation]),
            (["you", "must", "leave"],
             .init(root: .operation("must"), operators: [.init(id: "must", kind: .obligation, operand: .event("leaving"))]), [.obligation]),
            (["you", "must", "not", "leave"], prohibition(), [.obligation, .negation]),
            (["you", "don't", "have", "to", "leave"], waivedObligation(), [.negation, .obligation])
        ]
        try rows.forEach { words, input, order in
            let sample = try leaving(wordIDs: words)
            let answer = try XCTUnwrap(resolve(input, using: clauses, in: sample).first)
            switch answer.scope {
            case let .analyses(analyses):
                let analysis = try XCTUnwrap(analyses.first)
                let outer = try XCTUnwrap(analysis.operators.first { .operation($0.id) == analysis.root })
                XCTAssertEqual(outer.kind, order.first)
                if order.count == 2 {
                    let inner = try XCTUnwrap(analysis.operators.first { .operation($0.id) == outer.operand })
                    XCTAssertEqual(inner.kind, order.last)
                    XCTAssertEqual(inner.operand, .event("leaving"))
                } else {
                    XCTAssertEqual(outer.operand, .event("leaving"))
                }
            case .unspecified:
                XCTFail("Expected the supplied analysis")
            }
        }
    }

    func testIndexedGraphDiagnosticsCoverReferencesCyclesAndDetachedOperators() throws {
        let clauses = try structure()
        let sample = try leaving()
        let event = MeaningScope.Operand.event("leaving")
        let root = MeaningScope.Operand.operation("outer")
        let rows: [(MeaningScope.Analysis, [String], String)] = [
            (.init(root: .operation("foreign")), ["root"], "unknown operator `foreign` in this analysis"),
            (.init(root: .event("another")), ["root"], "operand must refer to the scoped event `leaving`"),
            (.init(root: root, operators: [.init(id: "outer", kind: .negation, operand: nil)]),
             ["operators", "0", "operand"], "operator has no operand"),
            (.init(root: root, operators: [.init(id: "outer", kind: .negation, operand: .operation("foreign"))]),
             ["operators", "0", "operand"], "unknown operator `foreign` in this analysis"),
            (.init(root: root, operators: [.init(id: "outer", kind: .negation, operand: root)]),
             ["operators", "0", "operand"], "scope operand closes a cycle"),
            (.init(root: root, operators: [
                .init(id: "inner", kind: .negation, operand: root),
                .init(id: "outer", kind: .obligation, operand: .operation("inner"))
             ]), ["operators", "0", "operand"], "scope operand closes a cycle"),
            (.init(root: event, operators: [
                .init(id: "outer", kind: .obligation, operand: .operation("inner")),
                .init(id: "inner", kind: .negation, operand: root)
             ]), ["operators", "1", "operand"], "scope operand closes a cycle"),
            (.init(root: event, operators: [.init(id: "unused", kind: .negation, operand: event)]),
             ["operators", "0"], "operator is unreachable from the analysis root"),
            (.init(root: event, operators: [
                .init(id: "outer", kind: .negation, operand: event), .init(id: "outer", kind: .obligation, operand: event)
             ]), ["operators", "1", "id"], "duplicate operator ID `outer`"),
            (.init(root: event, operators: [.init(id: "", kind: .negation, operand: event)]),
             ["operators", "0", "id"], "operator ID cannot be empty")
        ]
        rows.forEach { analysis, field, reason in
            assertInvalid(analysisPath + field, reason) {
                try resolve(analysis, using: clauses, in: sample)
            }
        }
        let crossAlternative = MeaningScope.Analysis(
            root: root, operators: [.init(id: "outer", kind: .obligation, operand: .operation("inner"))]
        )
        assertInvalid(["scopeBindings", "0", "scope", "analyses", "1", "operators", "0", "operand"],
                      "unknown operator `inner` in this analysis") {
            try clauses.resolveMeaningScopes(
                [.init(eventID: "leaving", scope: .analyses([prohibition(), crossAlternative]))],
                eventBindings: [leaveBinding], in: sample
            )
        }
    }

    func testKnownEventBindingsOrderResultsAndRejectCrossEventOperands() throws {
        let clauses = try structure()
        let sample = try leaving(includeAnotherEvent: true)
        let another = EventMeaning.Binding(eventID: "another", predicate: leaveBinding.predicate)
        let optional = MeaningScope.Selection.analyses([waivedObligation(eventID: "another")])
        let prohibited = MeaningScope.Selection.analyses([prohibition()])
        let input: [MeaningScope.Binding] = [
            .init(eventID: "leaving", scope: prohibited), .init(eventID: "another", scope: optional)
        ]
        let answers = try clauses.resolveMeaningScopes(input, eventBindings: [another, leaveBinding], in: sample)
        XCTAssertEqual(answers.map(\.event.event.id), ["another", "leaving"])
        XCTAssertEqual(answers.map(\.scope), [optional, prohibited])

        let bad = MeaningScope.Analysis(
            root: .operation("outer"), operators: [.init(id: "outer", kind: .obligation, operand: .event("another"))]
        )
        assertInvalid(analysisPath + ["operators", "0", "operand"], "operand must refer to the scoped event `leaving`") {
            try clauses.resolveMeaningScopes(
                [.init(eventID: "leaving", scope: .analyses([bad]))], eventBindings: [another, leaveBinding], in: sample
            )
        }
    }

    func testReusedPreparedEventAndOperatorIDsRetainEachInterpretation() throws {
        let clauses = try structure()
        let first = try leaving(actorID: "person-one")
        let second = try leaving(actorID: "person-two")
        XCTAssertEqual(first.grammarReading, second.grammarReading)
        XCTAssertEqual(first.events.map(\.id), second.events.map(\.id))
        let rows = [(first, prohibition(), "person-one"), (second, waivedObligation(), "person-two")]
        try [rows, Array(rows.reversed())].forEach { interpretations in
            try interpretations.forEach { reading, analysis, person in
                let result = try XCTUnwrap(resolve(analysis, using: clauses, in: reading).first)
                XCTAssertEqual(result.event.roles.first?.participant.id, person)
                XCTAssertEqual(result.scope, .analyses([analysis]))
            }
        }
    }

    func testScopeBindingsRequireAnExplicitEventSenseAndKeepE02Diagnostics() throws {
        let clauses = try structure()
        let sample = try leaving(includeAnotherEvent: true)
        let known = MeaningScope.Binding(eventID: "leaving", scope: .unspecified)
        let rows: [(String, [EventMeaning.Binding])] = [
            ("leaving", []), ("another", [leaveBinding]), ("foreign", [leaveBinding])
        ]
        rows.forEach { id, events in
            assertInvalid(["scopeBindings", "0", "eventID"], "event has no resolved predicate in this reading") {
                try clauses.resolveMeaningScopes([.init(eventID: id, scope: .unspecified)], eventBindings: events, in: sample)
            }
        }
        assertInvalid(["scopeBindings", "1", "eventID"], "duplicate scope binding for event `leaving`") {
            try clauses.resolveMeaningScopes([known, known], eventBindings: [leaveBinding], in: sample)
        }
        assertInvalid(["scopeBindings", "0", "scope", "analyses"], "supply at least one analysis or leave scope unspecified") {
            try clauses.resolveMeaningScopes(
                [.init(eventID: "leaving", scope: .analyses([]))], eventBindings: [leaveBinding], in: sample
            )
        }
        let invalid = EventMeaning.Binding(eventID: "leaving", predicate: .word(wordID: "leave", senseID: "foreign"))
        assertInvalid(["eventBindings", "0", "predicate", "senseID"], "sense does not belong to the predicate's lexical entry") {
            try clauses.resolveMeaningScopes([], eventBindings: [invalid], in: sample)
        }
    }

    func testScopePreservesSelectedExpressionMeaning() throws {
        let clauses = try structure()
        let words = [
            "gave": PreparedGrammaticalReading.Word.LexicalReference(entryID: "give", formID: "past"),
            "up": .init(entryID: "up")
        ]
        let ids = ["she", "gave", "it", "up"]
        let reading = try prepared(ids, references: words)
        let theme = ClauseReading.Argument(id: "it-arg", relationID: "object", realization: .overt(.word("it")))
        let sample = ClauseReading(
            grammarReading: reading,
            clauses: [.init(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [theme])],
            phrases: [.init(id: "sentence", members: ids.map(ClauseReading.Member.word))],
            events: [.init(id: "abandoning", clauseID: "main", roles: [])], wordOrder: ids
        )
        let declaration = MultiwordExpression(
            id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        let use = MultiwordExpression.Use(
            id: "use", clauseID: "main", expressionID: "give-up", senseID: "abandon",
            components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
            arguments: [.init(positionID: "object", argumentID: theme.id)]
        )
        let bindings: [EventMeaning.Binding] = [.init(eventID: "abandoning", predicate: .expression(useID: "use"))]
        let known = MeaningScope.Selection.analyses([prohibition(eventID: "abandoning")])
        let result = try clauses.resolveMeaningScopes(
            [.init(eventID: "abandoning", scope: known)], eventBindings: bindings,
            expressionUses: [use], expressionDeclarations: [declaration], in: sample
        )
        let expected = try XCTUnwrap(
            clauses.resolveEventMeanings(bindings, expressionUses: [use], expressionDeclarations: [declaration], in: sample).first
        )
        XCTAssertEqual(result, [.init(event: expected, scope: known)])
    }
}

private extension MeaningScopeTests {
    var analysisPath: [String] {
        ["scopeBindings", "0", "scope", "analyses", "0"]
    }

    func assertInvalid<Value>(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    var leaveBinding: EventMeaning.Binding {
        .init(eventID: "leaving", predicate: .word(wordID: "leave", senseID: "depart"))
    }

    func leaving(
        actorID: String = "person", includeAnotherEvent: Bool = false, wordIDs: [String] = ["you", "leave"]
    ) throws -> ClauseReading {
        let reading = try prepared(wordIDs, references: ["leave": .init(entryID: "leave")])
        let actor = ClauseReading.Argument(id: "you-arg", relationID: "subject", realization: .overt(.word("you")))
        let event = ClauseReading.Event(id: "leaving", clauseID: "main", roles: [
            .init(roleID: "actor", participantID: actorID, argumentID: actor.id)
        ])
        return .init(
            grammarReading: reading, clauses: [.init(id: "main", predicateWordID: "leave", arguments: [actor])],
            events: [event] + (includeAnotherEvent ? [.init(id: "another", clauseID: "main", roles: [])] : []),
            participants: [.init(id: actorID)], wordOrder: wordIDs
        )
    }

    func prepared(
        _ ids: [String], references: [String: PreparedGrammaticalReading.Word.LexicalReference]
    ) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "speech", forms: ids, boundaries: ids.dropFirst().map { _ in .word })
        return .init(id: "prepared", languageID: "scope-example", phrase: phrase, words: ids.map { id in
            references[id].map { .withLexicalReference(id: id, reference: $0) } ?? .init(id: id)
        }, morphemes: ids.enumerated().map { index, id in
            .init(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
        })
    }

    func prohibition(eventID: String = "leaving") -> MeaningScope.Analysis {
        .init(root: .operation("outer"), operators: [
            .init(id: "outer", kind: .obligation, operand: .operation("inner")),
            .init(id: "inner", kind: .negation, operand: .event(eventID))
        ])
    }

    func resolve(
        _ analysis: MeaningScope.Analysis, using clauses: ClauseStructure, in reading: ClauseReading
    ) throws -> [MeaningScope] {
        try clauses.resolveMeaningScopes(
            [.init(eventID: "leaving", scope: .analyses([analysis]))], eventBindings: [leaveBinding], in: reading
        )
    }

    func structure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "scope-example", categories: ["tense": ["past"]], morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "leave", senses: [.init(id: "depart", gloss: "depart")], forms: []),
            .init(id: "give", senses: [], forms: [.init(id: "past", features: ["tense": .init(value: .specified("past"))])]),
            .init(id: "up", senses: [], forms: [])
        ])
        return try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: ["actor"])
    }

    func waivedObligation(eventID: String = "leaving") -> MeaningScope.Analysis {
        .init(root: .operation("outer"), operators: [
            .init(id: "inner", kind: .obligation, operand: .event(eventID)),
            .init(id: "outer", kind: .negation, operand: .operation("inner"))
        ])
    }
}
