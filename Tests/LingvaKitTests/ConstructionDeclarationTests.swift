import LingvaKit
import XCTest

final class ConstructionDeclarationTests: XCTestCase {
    func testDeepPrecedenceAndNestedPhraseDeclarationsValidateWithoutRecursion() throws {
        let count = 4_096
        let slots = (0..<count).map { Slot(id: "s\($0)", allowedFillers: [.word]) }
        let edges = slots.indices.dropLast().map { edge("s\($0)", "s\($0 + 1)") }
        let phrases = (0..<count).map { index in
            let filler: Filler = index + 1 < count ? .phrase("p\(index + 1)") : .word
            return Phrase(id: "p\(index)", slots: [.init(id: "nested", allowedFillers: [filler])])
        }
        let pattern = Pattern(id: "deep-order", slots: slots, orderAlternatives: [.init(id: "forward", constraints: edges)])
        XCTAssertNoThrow(try structure().validateConstructionDeclarations(phrasePatterns: phrases, clausePatterns: [pattern]))
    }

    func testInvalidCardinalityAndExpressionIdentifyTheConflictingField() throws {
        let rows: [(Slot, [String], String)] = [
            (.init(id: "x", allowedFillers: [.word], cardinality: .init(minimum: -1)), ["cardinality", "minimum"],
             "minimum must be nonnegative"),
            (.init(id: "x", allowedFillers: [.word], cardinality: .init(minimum: 2, maximum: 1)), ["cardinality", "maximum"],
             "maximum is less than minimum"),
            (.init(id: "x", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: -1)), ["cardinality", "maximum"],
             "maximum is less than minimum"),
            (.init(id: "x", allowedFillers: [], expression: .unexpressed), ["expression"],
             "unexpressed expression requires a clause argument relation"),
            (.init(id: "x", allowedFillers: [.word], expression: .unexpressed, relationID: "subject"), ["allowedFillers"],
             "an unexpressed slot cannot have overt fillers"),
            (.init(id: "x", allowedFillers: [], expression: .overtOrUnexpressed, relationID: "object"), ["allowedFillers"],
             "an overt slot requires an allowed filler")
        ]
        let clauses = try structure()
        rows.forEach { slot, field, reason in
            assertInvalid(["clausePatterns", "0", "slots", "0"] + field, reason) {
                try clauses.validateConstructionDeclarations(clausePatterns: [.init(id: "clause", slots: [slot])])
            }
        }
        assertInvalid(["phrasePatterns", "0", "slots", "0", "relationID"], "a phrase slot cannot declare a clause argument relation") {
            try clauses.validateConstructionDeclarations(phrasePatterns: [
                .init(id: "phrase", slots: [.init(id: "x", allowedFillers: [.word], relationID: "subject")])
            ])
        }
    }

    func testNestedInterrogativeAllowsTwoIndependentOrders() throws {
        let clauses = try structure()
        let nested = Phrase(id: "expanded-noun", slots: [
            .init(id: "modifier", allowedFillers: [.word], cardinality: .init(minimum: 0)),
            .init(id: "head", allowedFillers: [.phrase("noun")])
        ], orderAlternatives: [.init(id: "pre-head", constraints: [edge("modifier", "head")])])
        let noun = Phrase(id: "noun", slots: [.init(id: "head", allowedFillers: [.lexicalEntry("book")])])
        let pattern = Pattern(id: "question", form: .interrogative, agreementConstructionID: "plain-agreement", slots: [
            .init(id: "subject", allowedFillers: [.phrase("expanded-noun"), .word],
                  expression: .overtOrUnexpressed, relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.lexicalEntry("move")]),
            .init(id: "object", allowedFillers: [.phrase("noun")], cardinality: .init(minimum: 0, maximum: 1), relationID: "object")
        ], orderAlternatives: [
            .init(id: "subject-first", constraints: [edge("subject", "predicate"), edge("predicate", "object")]),
            .init(id: "predicate-first", constraints: [edge("predicate", "subject"), edge("subject", "object")])
        ])

        try clauses.validateConstructionDeclarations(phrasePatterns: [nested, noun], clausePatterns: [pattern])
        XCTAssertEqual(pattern.form, .interrogative)
        XCTAssertEqual(pattern.orderAlternatives.map(\.id), ["subject-first", "predicate-first"])
        XCTAssertTrue(noun.orderAlternatives.isEmpty)
        XCTAssertEqual(pattern.slots[0].cardinality.minimum, 1)
        XCTAssertEqual(pattern.slots[0].expression, .overtOrUnexpressed)
        XCTAssertEqual(pattern.slots[2].cardinality.minimum, 0)
        XCTAssertEqual(pattern.slots[2].expression, .overt)
    }

    func testOptionalAndUnexpressedSlotsRemainDistinctWithFreeOrder() throws {
        let clauses = try structure()
        let pattern = Pattern(id: "implicit-subject", slots: [
            .init(id: "subject", allowedFillers: [], expression: .unexpressed, relationID: "subject"),
            .init(id: "object", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 1), relationID: "object"),
            .init(id: "adjunct", allowedFillers: [.word], cardinality: .init(minimum: 0)),
            .init(id: "excluded", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 0))
        ])
        try clauses.validateConstructionDeclarations(clausePatterns: [pattern])
        XCTAssertEqual(pattern.slots.map(\.expression), [.unexpressed, .overt, .overt, .overt])
        XCTAssertEqual(pattern.slots.map(\.cardinality.minimum), [1, 0, 0, 0])
        XCTAssertEqual(pattern.slots.map(\.cardinality.maximum), [1, 1, nil, 0])
        XCTAssertNil(pattern.form)
        XCTAssertTrue(pattern.orderAlternatives.isEmpty)
    }

    func testOrderConstraintsRejectUnknownUnavailableAndDuplicateEndpoints() throws {
        let clauses = try structure()
        let slots: [Slot] = [
            .init(id: "a", allowedFillers: [.word]),
            .init(id: "b", allowedFillers: [.word]),
            .init(id: "excluded", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 0)),
            .init(id: "silent", allowedFillers: [], expression: .unexpressed, relationID: "subject")
        ]
        let rows: [([Edge], [String], String)] = [
            ([], [], "an order alternative requires at least one constraint"),
            ([edge("other", "a")], ["0", "earlierSlotID"], "unknown slot `other`"),
            ([edge("a", "other")], ["0", "laterSlotID"], "unknown slot `other`"),
            ([edge("a", "silent")], ["0", "laterSlotID"], "precedence requires a slot that can be overt"),
            ([edge("excluded", "a")], ["0", "earlierSlotID"], "precedence requires a slot that can be overt"),
            ([edge("a", "a")], ["0", "laterSlotID"], "a slot cannot precede itself"),
            ([edge("a", "b"), edge("a", "b")], ["1"], "duplicate precedence constraint")
        ]
        rows.forEach { constraints, position, reason in
            let pattern = Pattern(id: "with-order", slots: slots, orderAlternatives: [.init(id: "order", constraints: constraints)])
            assertInvalid(["clausePatterns", "0", "orderAlternatives", "0", "constraints"] + position, reason) {
                try clauses.validateConstructionDeclarations(clausePatterns: [pattern])
            }
        }
    }

    func testOvertOrderEndpointNeedsAPossibleWordEvenWhenSlotCanBeOmittedOrUnexpressed() throws {
        let clauses = try structure()
        let empty = Phrase(id: "empty", slots: [])
        let candidates: [Slot] = [
            .init(id: "subject", allowedFillers: [.phrase("empty")], cardinality: .init(minimum: 0, maximum: 1), relationID: "subject"),
            .init(id: "subject", allowedFillers: [.phrase("empty")], expression: .overtOrUnexpressed, relationID: "subject")
        ]
        let predicate = Slot(id: "predicate", allowedFillers: [.word])
        try candidates.forEach { subject in
            let slots = [subject, predicate]
            try clauses.validateConstructionDeclarations(
                phrasePatterns: [empty], clausePatterns: [.init(id: "clause", slots: slots)]
            )
            let pattern = Pattern(id: "clause", slots: slots, orderAlternatives: [
                .init(id: "subject-first", constraints: [edge("subject", "predicate")])
            ])
            let path = ["clausePatterns", "0", "orderAlternatives", "0", "constraints", "0", "earlierSlotID"]
            assertInvalid(path, "precedence requires a slot that can be overt") {
                try clauses.validateConstructionDeclarations(phrasePatterns: [empty], clausePatterns: [pattern])
            }
        }
    }

    func testOvertPhraseFillersCanReachAnOptionalWordOrATerminatingAlternative() throws {
        let clauses = try structure()
        let optionalWord = Phrase(id: "optional-word", slots: [
            .init(id: "word", allowedFillers: [.lexicalEntry("book")], cardinality: .init(minimum: 0, maximum: 1))
        ])
        let optionalNesting = Phrase(id: "optional-nesting", slots: [
            .init(id: "nested", allowedFillers: [.phrase("optional-word")], cardinality: .init(minimum: 0, maximum: 1))
        ])
        let recursive = Phrase(id: "recursive", slots: [
            .init(id: "choice", allowedFillers: [.phrase("recursive"), .word])
        ])
        let empty = Phrase(id: "empty", slots: [])
        let phrases = [optionalNesting, recursive, empty, optionalWord]
        try ["optional-nesting", "recursive"].forEach { id in
            let pattern = Pattern(id: "clause", slots: [
                .init(id: "subject", allowedFillers: [.phrase("empty"), .phrase(id)], relationID: "subject"),
                .init(id: "predicate", allowedFillers: [.word])
            ], orderAlternatives: [.init(id: "subject-first", constraints: [edge("subject", "predicate")])])
            try clauses.validateConstructionDeclarations(phrasePatterns: phrases, clausePatterns: [pattern])
        }
    }

    func testRecursivePhraseReferencesRequireOnlyMandatorySlotsToHaveFiniteFillers() throws {
        let clauses = try structure()
        let optional = Phrase(id: "recursive", slots: [
            .init(id: "head", allowedFillers: [.word]),
            .init(id: "nested", allowedFillers: [.phrase("recursive")], cardinality: .init(minimum: 0, maximum: 1))
        ])
        let terminalAlternative = Phrase(id: "recursive-choice", slots: [
            .init(id: "choice", allowedFillers: [.phrase("recursive-choice"), .phrase("recursive")])
        ])
        try clauses.validateConstructionDeclarations(phrasePatterns: [terminalAlternative, optional])

        let first = Phrase(id: "first", slots: [.init(id: "nested", allowedFillers: [.phrase("second")])])
        let second = Phrase(id: "second", slots: [.init(id: "nested", allowedFillers: [.phrase("first")])])
        assertInvalid(["phrasePatterns", "0", "slots", "0", "allowedFillers"], "required overt slot has no filler that can contribute a word") {
            try clauses.validateConstructionDeclarations(phrasePatterns: [first, second])
        }
    }

    func testRejectsCyclesInSecondAlternativeWithoutCombiningAlternatives() throws {
        let clauses = try structure()
        let slots = ["a", "b", "c"].map { Slot(id: $0, allowedFillers: [.word]) }
        let rows = [
            [edge("a", "b"), edge("b", "a")],
            [edge("a", "b"), edge("b", "c"), edge("c", "a")]
        ]
        rows.forEach { conflicting in
            let pattern = Phrase(id: "phrase", slots: slots, orderAlternatives: [
                .init(id: "valid", constraints: [edge("c", "b"), edge("c", "a")]),
                .init(id: "cyclic", constraints: conflicting)
            ])
            let path = ["phrasePatterns", "0", "orderAlternatives", "1", "constraints", String(conflicting.count - 1)]
            assertInvalid(path, "cyclic precedence within order alternative") {
                try clauses.validateConstructionDeclarations(phrasePatterns: [pattern])
            }
        }
    }

    func testRequiredClauseSlotRejectsEmptyExcludedAndSelfNestedOptionalFillers() throws {
        let clauses = try structure()
        let cases = [
            Phrase(id: "phrase", slots: []),
            Phrase(id: "phrase", slots: [
                .init(id: "excluded", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 0))
            ]),
            Phrase(id: "phrase", slots: [
                .init(id: "nested", allowedFillers: [.phrase("phrase")], cardinality: .init(minimum: 0, maximum: 1))
            ])
        ]
        let pattern = Pattern(id: "clause", slots: [
            .init(id: "predicate", allowedFillers: [.word]),
            .init(id: "subject", allowedFillers: [.phrase("phrase")], relationID: "subject")
        ], orderAlternatives: [.init(id: "subject-first", constraints: [edge("subject", "predicate")])])
        try cases.forEach { phrase in
            try clauses.validateConstructionDeclarations(phrasePatterns: [phrase])
            assertInvalid(["clausePatterns", "0", "slots", "1", "allowedFillers"],
                          "required overt slot has no filler that can contribute a word") {
                try clauses.validateConstructionDeclarations(phrasePatterns: [phrase], clausePatterns: [pattern])
            }
        }
    }

    func testRequiredNestedSlotCannotUseAnEmptyPhraseEvenAlongsideAWordSlot() throws {
        let clauses = try structure()
        let empty = Phrase(id: "empty", slots: [])
        let parent = Phrase(id: "parent", slots: [
            .init(id: "word", allowedFillers: [.word]),
            .init(id: "nested", allowedFillers: [.phrase("empty")])
        ])
        assertInvalid(["phrasePatterns", "1", "slots", "1", "allowedFillers"],
                      "required overt slot has no filler that can contribute a word") {
            try clauses.validateConstructionDeclarations(phrasePatterns: [empty, parent])
        }
    }

    func testUnknownReferencesAndDuplicateIDsHaveLocalPaths() throws {
        let clauses = try structure()
        let rows: [(Slot, [String], String)] = [
            (.init(id: "x", allowedFillers: [.word], relationID: "foreign"), ["relationID"], "unknown grammatical relation"),
            (.init(id: "x", allowedFillers: [.lexicalEntry("foreign")]), ["allowedFillers", "0"], "unknown lexical entry `foreign`"),
            (.init(id: "x", allowedFillers: [.phrase("foreign")]), ["allowedFillers", "0"], "unknown phrase pattern `foreign`"),
            (.init(id: "x", allowedFillers: [.word, .word]), ["allowedFillers", "1"], "duplicate allowed filler"),
            (.init(id: "", allowedFillers: [.word]), ["id"], "empty ID")
        ]
        rows.forEach { slot, field, reason in
            assertInvalid(["clausePatterns", "0", "slots", "0"] + field, reason) {
                try clauses.validateConstructionDeclarations(clausePatterns: [.init(id: "clause", slots: [slot])])
            }
        }
        let slot = Slot(id: "x", allowedFillers: [.word])
        let phrase = Phrase(id: "phrase", slots: [slot])
        assertInvalid(["phrasePatterns", "1", "id"], "duplicate ID `phrase`") {
            try clauses.validateConstructionDeclarations(phrasePatterns: [phrase, phrase])
        }
        let pattern = Pattern(id: "clause", slots: [slot])
        assertInvalid(["clausePatterns", "1", "id"], "duplicate ID `clause`") {
            try clauses.validateConstructionDeclarations(clausePatterns: [pattern, pattern])
        }
        assertInvalid(["clausePatterns", "0", "slots", "1", "id"], "duplicate ID `x`") {
            try clauses.validateConstructionDeclarations(clausePatterns: [.init(id: "clause", slots: [slot, slot])])
        }
        let otherSlot = Slot(id: "y", allowedFillers: [.word])
        let order = ClauseStructure.OrderAlternative(id: "order", constraints: [edge("x", "y")])
        assertInvalid(["clausePatterns", "0", "orderAlternatives", "1", "id"], "duplicate ID `order`") {
            try clauses.validateConstructionDeclarations(clausePatterns: [
                .init(id: "clause", slots: [slot, otherSlot], orderAlternatives: [order, order])
            ])
        }
        assertInvalid(["clausePatterns", "0", "agreementConstructionID"], "unknown agreement construction") {
            try clauses.validateConstructionDeclarations(clausePatterns: [
                .init(id: "clause", agreementConstructionID: "foreign", slots: [slot])
            ])
        }
    }
}

private extension ConstructionDeclarationTests {
    typealias Edge = ClauseStructure.Precedence
    typealias Filler = ClauseStructure.Filler
    typealias Pattern = ClauseStructure.ClausePattern
    typealias Phrase = ClauseStructure.PhrasePattern
    typealias Slot = ClauseStructure.Slot

    func assertInvalid(_ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Void) {
        XCTAssertThrowsError(try body(), file: file, line: line) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    func edge(_ earlier: String, _ later: String) -> Edge {
        .init(earlierSlotID: earlier, laterSlotID: later)
    }

    func structure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "synthetic-clauses", categories: ["number": ["singular"]], morphemes: [])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "book", senses: [], forms: []), .init(id: "move", senses: [], forms: [])
        ])
        return try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [], constructions: [
            .init(id: "plain-agreement", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
        ])
    }
}
