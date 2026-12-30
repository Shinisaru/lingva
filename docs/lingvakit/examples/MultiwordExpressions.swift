import LingvaKit

@main
struct MultiwordExpressions {
    static func main() throws {
        let grammar = try Grammar(languageID: "example", categories: ["tense": ["past"]], morphemes: [.init(id: "word-unit")])
        let give = WordEntry(id: "give", senses: [], forms: [
            .init(id: "past", features: ["tense": .init(value: .specified("past"))])
        ])
        let words = try WordStructure(grammar: grammar, entries: [give, .init(id: "up", senses: [], forms: [])])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [])
        let reading = try giveUpReading()
        let expression = MultiwordExpression(
            id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        let selection = MultiwordExpression.Use(
            id: "use", clauseID: "main", expressionID: "give-up", senseID: "abandon",
            components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
            arguments: [.init(positionID: "object", argumentID: "theme")]
        )
        try clauses.validateExpressionDeclarations([expression])
        let withoutUse = try clauses.resolveExpressionUses([], declarations: [expression], in: reading)
        precondition(withoutUse.isEmpty)
        let uses = try clauses.resolveExpressionUses([selection], declarations: [expression], in: reading)
        guard let use = uses.first else { preconditionFailure("Expected the selected expression use") }
        precondition(use.sense.id == "abandon")
        precondition(use.components.map(\.word.id) == ["gave", "up"])
        precondition(use.components.first?.word.lexicalReference == .init(entryID: "give", formID: "past"))
        precondition(use.arguments.first?.argument.realization == .overt(.word("it")))
        print("GIVE UP selects the expression sense ‘\(use.sense.gloss)’.")
        print("Gave keeps its past form of GIVE. The word it fills the separate object position.")
        print("The same reading without a supplied use yields no expression selection.")
    }

    private static func giveUpReading() throws -> ClauseReading {
        let ids = ["she", "gave", "it", "up"]
        let spoken = try PhonologicalPhrase(id: "spoken", forms: ids, boundaries: [.word, .word, .word])
        let prepared = PreparedGrammaticalReading(
            id: "prepared", languageID: "example", phrase: spoken, words: [
                .init(id: "she"), .withLexicalReference(id: "gave", reference: .init(entryID: "give", formID: "past")),
                .init(id: "it"), .withLexicalReference(id: "up", reference: .init(entryID: "up"))
            ], morphemes: ids.enumerated().map { index, id in
                .init(id: "m-\(id)", morphemeID: "word-unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
            }
        )
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [
            .init(id: "actor", relationID: "subject", realization: .overt(.word("she"))),
            .init(id: "theme", relationID: "object", realization: .overt(.word("it")))
        ], argumentsComplete: true)
        return .init(grammarReading: prepared, clauses: [clause], phrases: [
            .init(id: "sentence", members: [.word("she"), .phrase("predicate-group")]),
            .init(id: "predicate-group", members: [.word("gave"), .word("it"), .word("up")])
        ], wordOrder: ids)
    }
}
