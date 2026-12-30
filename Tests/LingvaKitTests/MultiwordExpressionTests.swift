import LingvaKit
import XCTest

final class MultiwordExpressionTests: XCTestCase {
    func testArgumentIDsAreClauseLocalAndExpressionDoesNotRequireOvertArgumentEvidence() throws {
        let clauses = try structure()
        try [ClauseReading.Argument.Realization.overt(.word("it")), .unknown, .unexpressed].forEach { realization in
            let sample = try reading(theme: realization)
            let resolved = try XCTUnwrap(clauses.resolveExpressionUses([use()], declarations: [giveUp], in: sample).first)
            XCTAssertEqual(resolved.arguments.first?.argument.id, "theme")
            XCTAssertEqual(resolved.arguments.first?.argument.realization, realization)
        }
        let sample = try reading()
        let otherClauseOnly = use(arguments: [.init(positionID: "object", argumentID: "foreign-only")])
        assertInvalid(["uses", "0", "arguments", "0", "argumentID"], "argument does not belong to selected clause") {
            try clauses.resolveExpressionUses([otherClauseOnly], declarations: [giveUp], in: sample)
        }
        let wrongRelation = use(arguments: [.init(positionID: "object", argumentID: "subject")])
        assertInvalid(["uses", "0", "arguments", "0", "argumentID"], "argument does not have the position's grammatical relation") {
            try clauses.resolveExpressionUses([wrongRelation], declarations: [giveUp], in: sample)
        }
    }

    func testComponentsUseOvertLocalWordsWithTheRequiredLexicalEntries() throws {
        let clauses = try structure()
        let rows: [(String, String, Bool, String)] = [
            ("outside-up", "up", true, "word is outside selected clause"),
            ("it", "up", true, "word does not select the component's lexical entry"),
            ("up", "up", false, "component requires an overt word occurrence"),
            ("up", "", true, "word does not select the component's lexical entry"),
            ("unrecorded", "up", true, "unknown word occurrence `unrecorded`")
        ]
        try rows.forEach { id, entry, overt, reason in
            let sample = try reading(particleEntry: entry.isEmpty ? nil : entry, particleOvert: overt)
            let selection = use(components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: id)])
            assertInvalid(["uses", "0", "components", "1", "wordID"], reason) {
                try clauses.resolveExpressionUses([selection], declarations: [giveUp], in: sample)
            }
        }
    }

    func testDeclarationsRejectForeignVocabularyRelationsAndDuplicateLocalIDs() throws {
        let clauses = try structure()
        let emptySenses = Expression(id: "empty", senses: [], components: giveUp.components)
        assertInvalid(["expressions", "0", "senses"], "an expression requires a sense") {
            try clauses.validateExpressionDeclarations([emptySenses])
        }
        let one = Expression(id: "one", senses: giveUp.senses, components: [.init(id: "verb", entryID: "give")])
        assertInvalid(["expressions", "0", "components"], "a multiword expression requires at least two components") {
            try clauses.validateExpressionDeclarations([one])
        }
        let foreign = Expression(id: "foreign", senses: giveUp.senses, components: [
            .init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "foreign")
        ])
        assertInvalid(["expressions", "0", "components", "1", "entryID"], "unknown lexical entry `foreign`") {
            try clauses.validateExpressionDeclarations([foreign])
        }
        let relation = Expression(id: "relation", senses: giveUp.senses, components: giveUp.components,
                                  argumentPositions: [.init(id: "position", relationID: "foreign")])
        assertInvalid(["expressions", "0", "argumentPositions", "0", "relationID"], "unknown grammatical relation `foreign`") {
            try clauses.validateExpressionDeclarations([relation])
        }
        let duplicate = Expression(id: "duplicate", senses: giveUp.senses, components: [
            .init(id: "component", entryID: "give"), .init(id: "component", entryID: "up")
        ])
        assertInvalid(["expressions", "0", "components", "1", "id"], "duplicate ID `component`") {
            try clauses.validateExpressionDeclarations([duplicate])
        }
        assertInvalid(["expressions", "1", "id"], "duplicate ID `give-up`") {
            try clauses.validateExpressionDeclarations([giveUp, giveUp])
        }
    }

    func testDiscontinuousUsePreservesPastFormAndSeparateInterveningArgument() throws {
        let clauses = try structure()
        let sample = try reading()
        let selection = use(components: [.init(componentID: "particle", wordID: "up"), .init(componentID: "verb", wordID: "gave")])
        let results = try clauses.resolveExpressionUses([selection], declarations: [giveUp], in: sample)
        let result = try XCTUnwrap(results.first)
        XCTAssertEqual(result.use, selection)
        XCTAssertEqual(result.clause.id, "main")
        XCTAssertEqual(result.sense, .init(id: "abandon", gloss: "abandon an effort"))
        XCTAssertEqual(result.components.map(\.component.id), ["verb", "particle"])
        XCTAssertEqual(result.components.map(\.word.id), ["gave", "up"])
        let gave = try XCTUnwrap(result.components.first?.word.lexicalReference)
        XCTAssertEqual(gave, .init(entryID: "give", formID: "past"))
        let entry = try XCTUnwrap(clauses.words.entries.first { $0.id == gave.entryID })
        XCTAssertEqual(entry.forms.first { $0.id == gave.formID }?.features["tense"]?.value, .specified("past"))
        XCTAssertEqual(result.arguments.first?.position.id, "object")
        XCTAssertEqual(result.arguments.first?.argument.realization, .overt(.word("it")))
        XCTAssertEqual(sample.wordOrder, ["she", "gave", "it", "up", "outside-up"])
        XCTAssertTrue(try clauses.resolveExpressionUses([], declarations: [giveUp], in: sample).isEmpty)
        let malformed = ClauseReading(grammarReading: sample.grammarReading, clauses: sample.clauses, phrases: sample.phrases,
                                      wordOrder: ["gave", "she", "it", "up", "outside-up"])
        assertInvalid(["wordOrder", "1"], "word order contradicts the supplied segment order") {
            try clauses.resolveExpressionUses([], declarations: [giveUp], in: malformed)
        }
    }

    func testMissingAndForeignBindingsAndSensesReportTheAuthoredField() throws {
        let clauses = try structure()
        let sample = try reading()
        let other = Expression(id: "other", senses: [.init(id: "foreign-sense", gloss: "another sense")], components: giveUp.components)
        let rows: [(Use, [String], String)] = [
            (use(senseID: "foreign-sense"), ["senseID"], "sense does not belong to selected expression"),
            (use(senseID: "absent"), ["senseID"], "sense does not belong to selected expression"),
            (use(components: [.init(componentID: "verb", wordID: "gave")]), ["components"], "missing binding for `particle`"),
            (use(components: [.init(componentID: "foreign", wordID: "gave")]),
             ["components", "0", "componentID"], "unknown declaration ID `foreign`"),
            (use(components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "verb", wordID: "gave")]),
             ["components", "1", "componentID"], "duplicate binding for `verb`"),
            (use(arguments: []), ["arguments"], "missing binding for `object`"),
            (use(arguments: [.init(positionID: "foreign", argumentID: "theme")]),
             ["arguments", "0", "positionID"], "unknown declaration ID `foreign`")
        ]
        rows.forEach { selection, path, reason in
            assertInvalid(["uses", "0"] + path, reason) {
                try clauses.resolveExpressionUses([selection], declarations: [giveUp, other], in: sample)
            }
        }
        assertInvalid(["uses", "1", "id"], "duplicate expression use ID `use` in clause") {
            try clauses.resolveExpressionUses([use(), use()], declarations: [giveUp], in: sample)
        }
    }

    func testRepeatedLexicalComponentsNeedDistinctOccurrences() throws {
        let clauses = try structure()
        let sample = try reading(includeNeighbor: true)
        let echo = Expression(id: "echo", senses: [.init(id: "repeat", gloss: "a synthetic repetition")], components: [
            .init(id: "first", entryID: "up"), .init(id: "second", entryID: "up")
        ])
        let control = Use(id: "echo", clauseID: "main", expressionID: echo.id, senseID: "repeat", components: [
            .init(componentID: "first", wordID: "up"), .init(componentID: "second", wordID: "outside-up")
        ])
        XCTAssertEqual(try clauses.resolveExpressionUses([control], declarations: [echo], in: sample).first?.components.map(\.word.id),
                       ["up", "outside-up"])
        let duplicate = Use(id: "echo", clauseID: "main", expressionID: echo.id, senseID: "repeat", components: [
            .init(componentID: "first", wordID: "up"), .init(componentID: "second", wordID: "up")
        ])
        assertInvalid(["uses", "0", "components", "1", "wordID"], "word occurrence is already bound in this use") {
            try clauses.resolveExpressionUses([duplicate], declarations: [echo], in: sample)
        }
    }

    func testScopeWithoutClausePhraseUsesPredicateAndOvertArgumentMembers() throws {
        let clauses = try structure()
        let sample = try reading(hasClausePhrase: false, theme: .overt(.phrase("argument-scope")))
        let result = try XCTUnwrap(clauses.resolveExpressionUses([use()], declarations: [giveUp], in: sample).first)
        XCTAssertEqual(result.components.map(\.word.id), ["gave", "up"])
        XCTAssertEqual(result.arguments.first?.argument.realization, .overt(.phrase("argument-scope")))
        let neighbor = use(components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "outside-up")])
        assertInvalid(["uses", "0", "components", "1", "wordID"], "word is outside selected clause") {
            try clauses.resolveExpressionUses([neighbor], declarations: [giveUp], in: sample)
        }
    }

    func testTwoInterpretationsReuseIDsWithoutSharingSelections() throws {
        let clauses = try structure()
        let first = try reading()
        let second = try reading(theme: .overt(.phrase("object-phrase")))
        XCTAssertEqual(first.grammarReading, second.grammarReading)
        let rows = [(first, "abandon", ClauseReading.Argument.Realization.overt(.word("it"))),
                    (second, "relinquish", .overt(.phrase("object-phrase")))]
        try [rows, Array(rows.reversed())].forEach { order in
            try order.forEach { reading, sense, realization in
                let selected = use(senseID: sense)
                let result = try XCTUnwrap(clauses.resolveExpressionUses([selected], declarations: [giveUp], in: reading).first)
                XCTAssertEqual(result.use.id, "use")
                XCTAssertEqual(result.use.clauseID, "main")
                XCTAssertEqual(result.sense.id, sense)
                XCTAssertEqual(result.arguments.first?.argument.id, "theme")
                XCTAssertEqual(result.arguments.first?.argument.realization, realization)
            }
        }
    }

    func testUsesWithinAReadingKeepArgumentsLocalEvenWhenClausesShareTheirPhrase() throws {
        let clauses = try structure()
        let original = try reading()
        let main = try XCTUnwrap(original.clauses.first)
        let reinterpretation = ClauseReading.Clause(
            id: "another", predicateWordID: main.predicateWordID, phraseID: main.phraseID,
            arguments: [.init(id: "theme", relationID: "object", realization: .unknown)], argumentsComplete: true
        )
        let sample = ClauseReading(grammarReading: original.grammarReading, clauses: [main, reinterpretation],
                                  phrases: original.phrases, wordOrder: original.wordOrder)
        let first = use()
        let second = Use(id: first.id, clauseID: reinterpretation.id, expressionID: first.expressionID, senseID: "relinquish",
                         components: first.components, arguments: first.arguments)
        try [[first, second], [second, first]].forEach { order in
            let resolved = try clauses.resolveExpressionUses(order, declarations: [giveUp], in: sample)
            XCTAssertEqual(resolved.map(\.use), order)
            let byClause = Dictionary(uniqueKeysWithValues: resolved.map { ($0.clause.id, $0) })
            XCTAssertEqual(byClause["main"]?.arguments.first?.argument.realization, .overt(.word("it")))
            XCTAssertEqual(byClause["another"]?.arguments.first?.argument.realization, .unknown)
        }
    }

}

private extension MultiwordExpressionTests {
    typealias Expression = MultiwordExpression
    typealias Reading = PreparedGrammaticalReading
    typealias Use = MultiwordExpression.Use

    func assertInvalid<Value>(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    var giveUp: Expression {
        .init(id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort"), .init(id: "relinquish", gloss: "give up possession")],
              components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
              argumentPositions: [.init(id: "object", relationID: "object")])
    }

    func reading(
        hasClausePhrase: Bool = true, theme: ClauseReading.Argument.Realization = .overt(.word("it")),
        particleEntry: String? = "up", particleOvert: Bool = true, includeNeighbor: Bool = false
    ) throws -> ClauseReading {
        let ids = ["she", "gave", "it", "up", "outside-up"]
        let spoken = try PhonologicalPhrase(id: "spoken", forms: ids, boundaries: ids.dropFirst().map { _ in .word })
        let particle = particleEntry.map { Reading.Word.withLexicalReference(id: "up", reference: .init(entryID: $0)) } ?? .init(id: "up")
        let tokens: [Reading.Word] = [
            .init(id: "she"), .withLexicalReference(id: "gave", reference: .init(entryID: "give", formID: "past")),
            .init(id: "it"), particle, .withLexicalReference(id: "outside-up", reference: .init(entryID: "up"))
        ]
        let morphemes = ids.enumerated().compactMap { index, word -> Reading.MorphemeOccurrence? in
            if !particleOvert && word == "up" { return nil }
            return .init(id: "m-\(word)", morphemeID: "unit", grammaticalWordID: word, spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        let prepared = Reading(id: "prepared", languageID: "expression-example", phrase: spoken, words: tokens, morphemes: morphemes)
        let sentence: [ClauseReading.Member] = [.word("she"), .phrase("predicate-group")] + (includeNeighbor ? [.word("outside-up")] : [])
        return .init(grammarReading: prepared, clauses: [
            .init(id: "main", predicateWordID: "gave", phraseID: hasClausePhrase ? "sentence" : nil, arguments: [
                .init(id: "subject", relationID: "subject", realization: .overt(.word("she"))),
                .init(id: "theme", relationID: "object", realization: theme)
            ], argumentsComplete: true),
            .init(id: "other", predicateWordID: "outside-up", arguments: [
                .init(id: "theme", relationID: "subject", realization: .unknown),
                .init(id: "foreign-only", relationID: "object", realization: .unknown)
            ])
        ], phrases: [
            .init(id: "sentence", members: sentence),
            .init(id: "predicate-group", members: [.word("gave"), .phrase("object-phrase"), .word("up")]),
            .init(id: "object-phrase", members: [.word("it")]),
            .init(id: "argument-scope", members: [.phrase("object-phrase"), .word("up")])
        ], wordOrder: morphemes.map(\.grammaticalWordID))
    }

    func structure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "expression-example", categories: ["tense": ["past"]], morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
                .init(id: "past", features: ["tense": .init(value: .specified("past"))])
            ]),
            .init(id: "up", senses: [], forms: [])
        ])
        return try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [])
    }

    func use(
        senseID: String = "abandon", components: [Expression.ComponentBinding] = [
            .init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")
        ], arguments: [Expression.ArgumentBinding] = [.init(positionID: "object", argumentID: "theme")]
    ) -> Use {
        .init(id: "use", clauseID: "main", expressionID: "give-up", senseID: senseID, components: components, arguments: arguments)
    }
}
