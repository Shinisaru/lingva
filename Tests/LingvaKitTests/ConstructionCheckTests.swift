import LingvaKit
import XCTest

final class ConstructionCheckTests: XCTestCase {
    func testArgumentExpressionAndCardinalityUseDifferentEvidence() throws {
        let clauses = try structure()
        let rows: [(String, Argument.Realization?, Bool, ClauseStructure.Expression, ClauseStructure.ConstructionOutcome)] = [
            ("omitted from complete list", nil, true, .overtOrUnexpressed, .conflicts),
            ("omitted from partial list", nil, false, .overtOrUnexpressed, .insufficientInformation),
            ("explicitly unexpressed", .unexpressed, true, .overtOrUnexpressed, .fits),
            ("explicitly unexpressed and required", .unexpressed, true, .unexpressed, .fits),
            ("unexpressed violates overt", .unexpressed, true, .overt, .conflicts),
            ("expression unknown", .unknown, true, .overtOrUnexpressed, .insufficientInformation),
            ("partial list leaves maximum open", .unexpressed, false, .overtOrUnexpressed, .insufficientInformation)
        ]
        try rows.forEach { label, subject, complete, expression, expected in
            let sample = try reading(subject: subject, argumentsComplete: complete)
            let result = try clauses.checkConstruction(
                pattern(expression: expression, ordered: false), assignment: assignment(subject: subject != nil, nested: false),
                phrasePatterns: phrasePatterns, in: sample
            )
            XCTAssertEqual(result.outcome, expected, label)
            if let issue = result.clause.findings.first {
                let field = subject == nil ? "minimum" : complete ? "0" : "maximum"
                XCTAssertEqual(issue.path.last, field, label)
                XCTAssertEqual(issue.slotIDs, ["subject"], label)
            } else {
                XCTAssertEqual(expected, .fits, label)
            }
        }

        let optional = try clauses.checkConstruction(
            pattern(subjectMinimum: 0, ordered: false), assignment: assignment(subject: false, nested: false),
            phrasePatterns: phrasePatterns, in: reading(subject: nil)
        )
        XCTAssertEqual(optional.outcome, .fits)
        let unbounded = try clauses.checkConstruction(
            pattern(subjectMaximum: nil, objectMaximum: nil, ordered: false), assignment: assignment(nested: false),
            phrasePatterns: phrasePatterns, in: reading(subject: .unexpressed, argumentsComplete: false)
        )
        XCTAssertEqual(unbounded.outcome, .insufficientInformation)
        XCTAssertEqual(unbounded.clause.findings.first?.reason, "the partial argument list may include unchecked fillers")

        let twice = try reading(subject: .unexpressed, argumentsComplete: false, additionalSubject: true)
        let original = assignment(nested: false)
        let assignedTwice = Assignment(clauseID: original.clauseID, form: original.form,
                                       slots: [.init(slotID: "subject", occurrences: [.argument("s"), .argument("s2")])] + original.slots.dropFirst())
        let over = try clauses.checkConstruction(pattern(ordered: false), assignment: assignedTwice, phrasePatterns: phrasePatterns, in: twice)
        XCTAssertEqual(over.outcome, .conflicts)
        XCTAssertEqual(over.clause.findings.first?.path.last, "maximum")
        XCTAssertEqual(over.clause.findings.first?.occurrences, [.argument("s"), .argument("s2")])
    }

    func testBrokenReferencesThrowBeforePatternOutcomes() throws {
        let clauses = try structure()
        let sample = try reading()
        let rows: [(Assignment, [String], String)] = [
            (.init(clauseID: "foreign", slots: []), ["assignment", "clauseID"], "unknown clause `foreign`"),
            (.init(clauseID: "clause", slots: [.init(slotID: "wrong", occurrences: [])]),
             ["assignment", "slots", "0", "slotID"], "unknown slot `wrong`"),
            (.init(clauseID: "clause", slots: [.init(slotID: "subject", occurrences: [.argument("foreign")])]),
             ["assignment", "slots", "0", "occurrences", "0"], "argument `foreign` does not belong to the selected clause"),
            (.init(clauseID: "clause", slots: [.init(slotID: "predicate", occurrences: [.member(.word("foreign"))])]),
             ["assignment", "slots", "0", "occurrences", "0"], "unknown word or phrase occurrence"),
            (.init(clauseID: "clause", slots: [.init(slotID: "predicate", occurrences: [.member(.word("v")), .member(.word("v"))])]),
             ["assignment", "slots", "0", "occurrences", "1"], "an occurrence can be assigned only once in this pattern"),
            (.init(clauseID: "clause", slots: [], phraseAssignments: [.init(phraseID: "outer", patternID: "foreign", slots: [])]),
             ["assignment", "phraseAssignments", "0", "patternID"], "unknown phrase pattern `foreign`"),
            (.init(clauseID: "clause", slots: [], phraseAssignments: [.init(phraseID: "leaf", patternID: "leaf-pattern", slots: [])]),
             ["assignment", "phraseAssignments", "0", "phraseID"], "phrase assignment is outside the selected construction")
        ]
        rows.forEach { query, path, reason in
            assertInvalid(path, reason) {
                try clauses.checkConstruction(pattern(), assignment: query, phrasePatterns: phrasePatterns, in: sample)
            }
        }
        let malformed = ClauseReading(grammarReading: sample.grammarReading, clauses: sample.clauses,
                                      phrases: sample.phrases, wordOrder: ["v", "s-word", "o-word"])
        assertInvalid(["wordOrder", "1"], "word order contradicts the supplied segment order") {
            try clauses.checkConstruction(pattern(), assignment: rows[0].0, phrasePatterns: phrasePatterns, in: malformed)
        }
    }

    func testDeepExplicitNestedAssignmentsAndPhraseExtents() throws {
        let clauses = try structure()
        let count = 4_096
        let sample = try reading(subject: .overt(.phrase("p0")))
        let phrases = (0..<count).map { index in
            ClauseReading.Phrase(id: "p\(index)", members: [index + 1 < count ? .phrase("p\(index + 1)") : .word("s-word")])
        }
        let clause = ClauseReading.Clause(id: "clause", predicateWordID: "v", arguments: sample.clauses[0].arguments,
                                          argumentsComplete: true)
        let deep = ClauseReading(grammarReading: sample.grammarReading, clauses: [clause], phrases: phrases, wordOrder: sample.wordOrder)
        let pattern = Pattern(id: "deeper", slots: [
            .init(id: "subject", allowedFillers: [.phrase("chain")], relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.word]),
            .init(id: "object", allowedFillers: [.word], relationID: "object")
        ], orderAlternatives: [.init(id: "subject-first", constraints: [edge("subject", "predicate")])])
        let chain = Phrase(id: "chain", slots: [.init(id: "part", allowedFillers: [.phrase("chain"), .word])])
        let assignments = phrases.map { phrase in
            ClauseStructure.PhraseAssignment(phraseID: phrase.id, patternID: "chain",
                                             slots: [.init(slotID: "part", occurrences: phrase.members.map(Occurrence.member))])
        }
        let result = try clauses.checkConstruction(
            pattern, assignment: .init(clauseID: "clause", slots: assignment(nested: false).slots, phraseAssignments: assignments),
            phrasePatterns: [chain], in: deep
        )
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.phrases.count, count)
        XCTAssertTrue(result.phrases.allSatisfy { $0.outcome == .fits })
    }

    func testExplicitAlternativesUseWordOrderAndReturnBothOutcomes() throws {
        let clauses = try structure()
        let rows: [([String], [ClauseStructure.ConstructionOutcome], ClauseStructure.ConstructionOutcome)] = [
            (["s-word", "v", "o-word"], [.fits, .conflicts], .fits),
            (["v", "s-word", "o-word"], [.conflicts, .fits], .fits),
            (["o-word", "s-word", "v"], [.conflicts, .conflicts], .conflicts)
        ]
        try rows.forEach { surface, alternatives, expected in
            let sample = try reading(surface: surface)
            let result = try clauses.checkConstruction(pattern(), assignment: assignment(), phrasePatterns: phrasePatterns, in: sample)
            XCTAssertEqual(result.assignment, assignment())
            XCTAssertEqual(result.clause.patternID, "question")
            XCTAssertEqual(result.phrases.map(\.phraseID), ["leaf", "outer"])
            XCTAssertEqual(result.clause.orderAlternatives.map(\.outcome), alternatives)
            XCTAssertEqual(result.outcome, expected)
        }

        let missing = try clauses.checkConstruction(
            pattern(), assignment: assignment(), phrasePatterns: phrasePatterns, in: reading(hasOrder: false)
        )
        XCTAssertEqual(missing.clause.orderAlternatives.map(\.outcome), [.insufficientInformation, .insufficientInformation])
        XCTAssertEqual(missing.outcome, .insufficientInformation)
        XCTAssertEqual(missing.clause.orderAlternatives.first?.findings.first?.occurrences, [.argument("s"), .member(.word("v"))])
    }

    func testNestedFillersAndFormPreserveMissingEvidenceAndContradictions() throws {
        let clauses = try structure()
        let rows: [(String?, ClauseStructure.ConstructionOutcome)] = [(nil, .insufficientInformation), ("other", .conflicts), ("reader", .fits)]
        try rows.forEach { entry, expected in
            let sample = try reading(subjectEntry: entry)
            let result = try clauses.checkConstruction(pattern(), assignment: assignment(), phrasePatterns: phrasePatterns, in: sample)
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.phrases.first?.outcome, expected)
            XCTAssertEqual(result.clause.outcome, .fits)
        }
        let noNested = try clauses.checkConstruction(
            pattern(), assignment: assignment(nested: false), phrasePatterns: phrasePatterns, in: reading()
        )
        XCTAssertEqual(noNested.outcome, .insufficientInformation)
        XCTAssertEqual(noNested.clause.findings.first?.reason, "phrase has no selected pattern")
        try [(ClauseStructure.ClauseForm?.none, ClauseStructure.ConstructionOutcome.insufficientInformation), (.declarative, .conflicts)]
            .forEach { form, expected in
                let authored = assignment(form: form)
                let result = try clauses.checkConstruction(pattern(), assignment: authored, phrasePatterns: phrasePatterns, in: reading())
                XCTAssertEqual(result.outcome, expected)
                XCTAssertEqual(result.clause.findings.first?.path, ["assignment", "form"])
            }
    }

    func testPhraseArgumentOrdersUseAllOvertDescendants() throws {
        let clauses = try structure()
        let wide = try reading(wideSubject: true)
        let normal = assignment()
        let phraseUses = [
            normal.phraseAssignments[0],
            ClauseStructure.PhraseAssignment(phraseID: "outer", patternID: "outer-pattern", slots: [
                .init(slotID: "head", occurrences: [.member(.phrase("leaf"))]),
                .init(slotID: "modifier", occurrences: [.member(.word("o-word"))])
            ])
        ]
        let query = Assignment(clauseID: "clause", form: normal.form, slots: normal.slots, phraseAssignments: phraseUses)
        let result = try clauses.checkConstruction(pattern(), assignment: query, phrasePatterns: phrasePatterns, in: wide)
        XCTAssertEqual(result.phrases.map(\.outcome), [.fits, .fits])
        XCTAssertEqual(result.clause.orderAlternatives.map(\.outcome), [.conflicts, .conflicts])
        XCTAssertEqual(result.clause.orderAlternatives.first?.findings.first?.slotIDs, ["subject", "predicate"])
    }

    func testSelectedPhrasePatternMustBeCapableOfOvertExpression() throws {
        let clauses = try structure()
        let base = try reading()
        let sample = ClauseReading(grammarReading: base.grammarReading, clauses: base.clauses, phrases: base.phrases.map {
            $0.id == "sentence" ? .init(id: $0.id, members: $0.members + [.phrase("empty")]) : $0
        } + [.init(id: "empty", members: [])], wordOrder: base.wordOrder)
        let empty = Phrase(id: "no-slots", slots: [])
        let excluded = Phrase(id: "excluded", slots: [
            .init(id: "word", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 0))
        ])
        let first = Phrase(id: "recursive", slots: [
            .init(id: "other", allowedFillers: [.phrase("other")], cardinality: .init(minimum: 0, maximum: 1))
        ])
        let second = Phrase(id: "other", slots: [
            .init(id: "first", allowedFillers: [.phrase("recursive")], cardinality: .init(minimum: 0, maximum: 1))
        ])
        let viable = Phrase(id: "noun", slots: [.init(id: "word", allowedFillers: [.word])])
        let patterns = [empty, excluded, first, second, viable]
        let wanted = ["assignment", "slots", "0", "occurrences", "0"]
        let occurrence = Occurrence.member(.phrase("empty"))
        try [empty.id, excluded.id, first.id].forEach { id in
            let pattern = Pattern(id: "clause", slots: [.init(id: "overt", allowedFillers: [.phrase(id), .phrase(viable.id)])])
            let slots = [ClauseStructure.SlotAssignment(slotID: "overt", occurrences: [occurrence])]
            let result = try clauses.checkConstruction(pattern, assignment: .init(
                clauseID: "clause", slots: slots, phraseAssignments: [.init(phraseID: "empty", patternID: id, slots: [])]
            ), phrasePatterns: patterns, in: sample)
            XCTAssertEqual(result.outcome, .conflicts, id)
            XCTAssertEqual(result.clause.findings, [
                .init(outcome: .conflicts, path: wanted, reason: "selected phrase pattern cannot contribute an overt word",
                      slotIDs: ["overt"], occurrences: [occurrence])
            ], id)
            XCTAssertEqual(result.phrases.map(\.outcome), [.fits], id)

            let missing = try clauses.checkConstruction(pattern, assignment: .init(clauseID: "clause", slots: slots),
                                                        phrasePatterns: patterns, in: sample)
            XCTAssertEqual(missing.outcome, .insufficientInformation, id)
            XCTAssertEqual(missing.clause.findings.first?.reason, "phrase has no selected pattern", id)
        }
    }

    func testViableSelectedRecursivePhraseFitsAndUnknownPatternStillThrows() throws {
        let clauses = try structure()
        let recursive = Phrase(id: "recursive", slots: [
            .init(id: "part", allowedFillers: [.phrase("recursive"), .word], cardinality: .init(minimum: 0, maximum: 1))
        ])
        let indirect = Phrase(id: "indirect", slots: [
            .init(id: "part", allowedFillers: [.phrase("recursive")])
        ])
        let impossible = Phrase(id: "impossible", slots: [])
        let patterns = [indirect, impossible, recursive]
        let pattern = Pattern(id: "clause", slots: [
            .init(id: "overt", allowedFillers: [.phrase("impossible"), .phrase("indirect")])
        ])
        let sample = try reading()
        let slots = [ClauseStructure.SlotAssignment(slotID: "overt", occurrences: [.member(.phrase("outer"))])]
        let nested: [ClauseStructure.PhraseAssignment] = [
            .init(phraseID: "outer", patternID: "indirect", slots: [.init(slotID: "part", occurrences: [.member(.phrase("leaf"))])]),
            .init(phraseID: "leaf", patternID: "recursive", slots: [.init(slotID: "part", occurrences: [.member(.word("s-word"))])])
        ]
        let known = try clauses.checkConstruction(pattern, assignment: .init(clauseID: "clause", slots: slots, phraseAssignments: nested),
                                                  phrasePatterns: patterns, in: sample)
        XCTAssertEqual(known.outcome, .fits)
        XCTAssertEqual(known.phrases.map(\.outcome), [.fits, .fits])
        assertInvalid(["assignment", "phraseAssignments", "0", "patternID"], "unknown phrase pattern `foreign`") {
            try clauses.checkConstruction(pattern, assignment: .init(clauseID: "clause", slots: slots, phraseAssignments: [
                .init(phraseID: "outer", patternID: "foreign", slots: [])
            ]), phrasePatterns: patterns, in: sample)
        }
    }

    func testWellFormedWrongMemberRelationAndCoverageAreConflicts() throws {
        let clauses = try structure()
        let normal = assignment()
        let wrongRelation = Assignment(clauseID: "clause", form: normal.form, slots: [
            .init(slotID: "subject", occurrences: [.argument("o")]),
            .init(slotID: "object", occurrences: [.argument("s")]),
            .init(slotID: "predicate", occurrences: [.member(.word("v"))])
        ], phraseAssignments: normal.phraseAssignments)
        let first = try clauses.checkConstruction(pattern(), assignment: wrongRelation, phrasePatterns: phrasePatterns, in: reading())
        XCTAssertEqual(first.outcome, .conflicts)
        XCTAssertEqual(first.clause.findings.first?.reason, "argument does not have the slot's relation in this scope")
        let wrongLeaf = ClauseStructure.PhraseAssignment(phraseID: "leaf", patternID: "leaf-pattern", slots: [
            .init(slotID: "head", occurrences: [.member(.word("v"))])
        ])
        let outside = Assignment(clauseID: "clause", form: normal.form, slots: normal.slots,
                                 phraseAssignments: [wrongLeaf, normal.phraseAssignments[1]])
        let second = try clauses.checkConstruction(pattern(), assignment: outside, phrasePatterns: phrasePatterns, in: reading())
        XCTAssertEqual(second.phrases.first?.outcome, .conflicts)
        XCTAssertEqual(second.phrases.first?.findings.map(\.reason),
                       ["assigned member is outside this scope", "word is not an allowed filler", "phrase member has no slot assignment"])
    }
}

private extension ConstructionCheckTests {
    typealias Argument = ClauseReading.Argument
    typealias Assignment = ClauseStructure.ConstructionAssignment
    typealias Occurrence = ClauseStructure.SlotOccurrence
    typealias Pattern = ClauseStructure.ClausePattern
    typealias Phrase = ClauseStructure.PhrasePattern
    typealias Reading = PreparedGrammaticalReading

    var phrasePatterns: [Phrase] {
        [
            .init(id: "outer-pattern", slots: [
                .init(id: "head", allowedFillers: [.phrase("leaf-pattern")]),
                .init(id: "modifier", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 1))
            ]),
            .init(id: "leaf-pattern", slots: [.init(id: "head", allowedFillers: [.lexicalEntry("reader")])])
        ]
    }

    func assertInvalid(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> ClauseStructure.ConstructionCheck
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    func assignment(subject: Bool = true, nested: Bool = true, form: ClauseStructure.ClauseForm? = .interrogative) -> Assignment {
        let slots: [ClauseStructure.SlotAssignment] = [
            .init(slotID: "subject", occurrences: subject ? [.argument("s")] : []),
            .init(slotID: "predicate", occurrences: [.member(.word("v"))]),
            .init(slotID: "object", occurrences: [.argument("o")])
        ]
        let phrases: [ClauseStructure.PhraseAssignment] = [
            .init(phraseID: "leaf", patternID: "leaf-pattern", slots: [.init(slotID: "head", occurrences: [.member(.word("s-word"))])]),
            .init(phraseID: "outer", patternID: "outer-pattern", slots: [.init(slotID: "head", occurrences: [.member(.phrase("leaf"))])])
        ]
        return .init(clauseID: "clause", form: form, slots: slots, phraseAssignments: nested ? phrases : [])
    }

    func edge(_ earlier: String, _ later: String) -> ClauseStructure.Precedence {
        .init(earlierSlotID: earlier, laterSlotID: later)
    }

    func pattern(
        subjectMinimum: Int = 1, subjectMaximum: Int? = 1, objectMaximum: Int? = 1,
        expression: ClauseStructure.Expression = .overtOrUnexpressed, ordered: Bool = true
    ) -> Pattern {
        .init(id: "question", form: .interrogative, slots: [
            .init(id: "subject", allowedFillers: expression == .unexpressed ? [] : [.phrase("outer-pattern"), .word],
                  cardinality: .init(minimum: subjectMinimum, maximum: subjectMaximum), expression: expression, relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.lexicalEntry("read")]),
            .init(id: "object", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: objectMaximum), relationID: "object")
        ], orderAlternatives: ordered ? [
            .init(id: "subject-first", constraints: [edge("subject", "predicate"), edge("predicate", "object")]),
            .init(id: "predicate-first", constraints: [edge("predicate", "subject"), edge("subject", "object")])
        ] : [])
    }

    func reading(
        surface: [String] = ["s-word", "v", "o-word"], subject: Argument.Realization? = .overt(.phrase("outer")),
        argumentsComplete: Bool = true, additionalSubject: Bool = false, hasOrder: Bool = true,
        subjectEntry: String? = "reader", wideSubject: Bool = false
    ) throws -> ClauseReading {
        let spoken = try PhonologicalPhrase(id: "spoken", forms: surface, boundaries: surface.dropFirst().map { _ in .word })
        let words = [
            subjectEntry.map { Reading.Word.withLexicalReference(id: "s-word", reference: .init(entryID: $0)) } ?? .init(id: "s-word"),
            .withLexicalReference(id: "v", reference: .init(entryID: "read")),
            .withLexicalReference(id: "o-word", reference: .init(entryID: "book"))
        ]
        let morphemes = surface.enumerated().map { index, id in
            Reading.MorphemeOccurrence(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id,
                                       spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        let prepared = Reading(id: "reading", languageID: "pattern-example", phrase: spoken, words: words, morphemes: morphemes)
        let subjects = subject.map { [Argument(id: "s", relationID: "subject", realization: $0)] } ?? []
        let extra: [Argument] = additionalSubject ? [.init(id: "s2", relationID: "subject", realization: .unexpressed)] : []
        let clause = ClauseReading.Clause(id: "clause", predicateWordID: "v", phraseID: "sentence",
                                          arguments: subjects + extra + [.init(id: "o", relationID: "object", realization: .overt(.word("o-word")))],
                                          argumentsComplete: argumentsComplete)
        let outer: [ClauseReading.Member] = wideSubject ? [.word("o-word"), .phrase("leaf")] : [.phrase("leaf")]
        let phrases: [ClauseReading.Phrase] = [
            .init(id: "sentence", members: [.word("o-word"), .word("v"), .phrase("outer")]),
            .init(id: "outer", members: outer),
            .init(id: "leaf", members: [.word("s-word")])
        ]
        return .init(grammarReading: prepared, clauses: [clause, .init(
            id: "another", predicateWordID: "v", arguments: [.init(id: "foreign", relationID: "subject", realization: .unexpressed)]
        )], phrases: phrases, wordOrder: hasOrder ? surface : nil)
    }

    func structure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "pattern-example", categories: [:], morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: ["reader", "read", "book", "other"].map {
            .init(id: $0, senses: [], forms: [])
        })
        return try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [])
    }
}
