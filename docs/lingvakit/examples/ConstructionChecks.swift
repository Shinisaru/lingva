import LingvaKit

@main
struct ConstructionChecks {
    static func main() throws {
        let grammar = try Grammar(languageID: "example", categories: [:], morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: [])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [])
        let nounPhrase = ClauseStructure.PhrasePattern(id: "noun-phrase", slots: [
            .init(id: "head", allowedFillers: [.word])
        ])
        let pattern = ClauseStructure.ClausePattern(id: "question", form: .interrogative, slots: [
            .init(id: "subject", allowedFillers: [.phrase("noun-phrase")], expression: .overtOrUnexpressed, relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.word]),
            .init(id: "object", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 1), relationID: "object")
        ], orderAlternatives: [
            .init(id: "subject-first", constraints: [
                .init(earlierSlotID: "subject", laterSlotID: "predicate"),
                .init(earlierSlotID: "predicate", laterSlotID: "object")
            ]),
            .init(id: "predicate-first", constraints: [
                .init(earlierSlotID: "predicate", laterSlotID: "subject"),
                .init(earlierSlotID: "subject", laterSlotID: "object")
            ])
        ])
        let rows: [([String], ClauseStructure.ConstructionOutcome, String?)] = [
            (["s", "v", "o"], .fits, "subject-first"),
            (["v", "s", "o"], .fits, "predicate-first"),
            (["o", "s", "v"], .conflicts, nil)
        ]
        let subject = ClauseReading.Argument.Realization.overt(.phrase("subject-phrase"))
        try rows.forEach { order, expected, alternative in
            let sample = try reading(order, subject: subject, complete: true)
            let result = try clauses.checkConstruction(pattern, assignment: assignment(subject: subject),
                                                       phrasePatterns: [nounPhrase], in: sample)
            precondition(result.outcome == expected)
            let matching = result.clause.orderAlternatives.filter { $0.outcome == .fits }.map(\.id)
            precondition(matching == alternative.map { [$0] } ?? [])
            print("\(order.joined(separator: " ")) gives \(result.outcome).")
        }

        try [true, false].forEach { complete in
            let sample = try reading(["s", "v", "o"], subject: nil, complete: complete)
            let result = try clauses.checkConstruction(pattern, assignment: assignment(subject: nil), phrasePatterns: [nounPhrase], in: sample)
            precondition(result.outcome == (complete ? .conflicts : .insufficientInformation))
            print("An omitted subject on a \(complete ? "complete" : "partial") argument list gives \(result.outcome).")
        }
        let unexpressed = ClauseReading.Argument.Realization.unexpressed
        let sample = try reading(["s", "v", "o"], subject: unexpressed, complete: true)
        let result = try clauses.checkConstruction(pattern, assignment: assignment(subject: unexpressed),
                                                   phrasePatterns: [nounPhrase], in: sample)
        precondition(result.outcome == .fits)
        print("An explicitly unexpressed subject satisfies the required slot.")
    }

    private static func assignment(subject: ClauseReading.Argument.Realization?) -> ClauseStructure.ConstructionAssignment {
        let nested: [ClauseStructure.PhraseAssignment]
        switch subject {
        case .overt:
            nested = [.init(phraseID: "subject-phrase", patternID: "noun-phrase", slots: [
                .init(slotID: "head", occurrences: [.member(.word("s"))])
            ])]
        case .unexpressed, .unknown, nil:
            nested = []
        }
        return .init(clauseID: "clause", form: .interrogative, slots: [
            .init(slotID: "subject", occurrences: subject == nil ? [] : [.argument("agent")]),
            .init(slotID: "predicate", occurrences: [.member(.word("v"))]),
            .init(slotID: "object", occurrences: [.argument("theme")])
        ], phraseAssignments: nested)
    }

    private static func reading(
        _ order: [String], subject: ClauseReading.Argument.Realization?, complete: Bool
    ) throws -> ClauseReading {
        let phrase = try PhonologicalPhrase(id: "utterance", forms: order, boundaries: order.dropFirst().map { _ in .word })
        let prepared = PreparedGrammaticalReading(
            id: "reading", languageID: "example", phrase: phrase, words: ["s", "v", "o"].map { .init(id: $0) },
            morphemes: order.enumerated().map { index, id in
                .init(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
            }
        )
        let subjects = subject.map { [ClauseReading.Argument(id: "agent", relationID: "subject", realization: $0)] } ?? []
        let clause = ClauseReading.Clause(id: "clause", predicateWordID: "v", phraseID: "sentence",
                                          arguments: subjects + [.init(id: "theme", relationID: "object", realization: .overt(.word("o")))],
                                          argumentsComplete: complete)
        return .init(grammarReading: prepared, clauses: [clause], phrases: [
            .init(id: "sentence", members: [.word("o"), .word("v"), .phrase("subject-phrase")]),
            .init(id: "subject-phrase", members: [.word("s")])
        ], wordOrder: order)
    }
}
