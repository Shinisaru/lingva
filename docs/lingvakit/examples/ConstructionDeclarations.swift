import LingvaKit

@main
struct ConstructionDeclarations {
    static func main() throws {
        let grammar = try Grammar(languageID: "example", categories: ["number": ["singular", "plural"]], morphemes: [])
        let words = try WordStructure(grammar: grammar, entries: [
            WordEntry(id: "book", senses: [], forms: []),
            WordEntry(id: "turn", senses: [], forms: [])
        ])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [], constructions: [
            .init(id: "subject-agreement", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
        ])

        let noun = ClauseStructure.PhrasePattern(id: "noun", slots: [
            .init(id: "head", allowedFillers: [.lexicalEntry("book")])
        ])
        let expanded = ClauseStructure.PhrasePattern(id: "expanded-noun", slots: [
            .init(id: "head", allowedFillers: [.phrase("noun")]),
            .init(id: "modifier", allowedFillers: [.word], cardinality: .init(minimum: 0, maximum: 1))
        ])
        let slots: [ClauseStructure.Slot] = [
            .init(id: "subject", allowedFillers: [.phrase("expanded-noun")],
                  expression: .overtOrUnexpressed, relationID: "subject"),
            .init(id: "predicate", allowedFillers: [.lexicalEntry("turn")]),
            .init(id: "object", allowedFillers: [.phrase("noun")], cardinality: .init(minimum: 0, maximum: 1), relationID: "object")
        ]
        let subjectFirst = ClauseStructure.Precedence(earlierSlotID: "subject", laterSlotID: "predicate")
        let predicateFirst = ClauseStructure.Precedence(earlierSlotID: "predicate", laterSlotID: "subject")
        let question = ClauseStructure.ClausePattern(
            id: "question", form: .interrogative, agreementConstructionID: "subject-agreement", slots: slots, orderAlternatives: [
                .init(id: "subject-first", constraints: [subjectFirst]),
                .init(id: "predicate-first", constraints: [predicateFirst])
            ]
        )

        try clauses.validateConstructionDeclarations(phrasePatterns: [expanded, noun], clausePatterns: [question])
        print("The interrogative pattern accepts two order declarations. The noun patterns leave order open.")
        print("The subject argument is required and may be unexpressed. The object argument is optional.")

        let contradictory = ClauseStructure.ClausePattern(id: "contradictory", slots: slots, orderAlternatives: [
            .init(id: "combined", constraints: [subjectFirst, predicateFirst])
        ])
        do {
            try clauses.validateConstructionDeclarations(phrasePatterns: [expanded, noun], clausePatterns: [contradictory])
            preconditionFailure("Expected a precedence error")
        } catch let error as Grammar.ValidationError {
            precondition(error.path == ["clausePatterns", "0", "orderAlternatives", "0", "constraints", "1"])
            print("Combining the two constraints fails at \(error.path.joined(separator: "/")).")
        }
    }
}
