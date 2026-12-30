import LingvaKit

@main
struct MeaningScopeExample {
    private static let leaving = EventMeaning.Binding(eventID: "leaving", predicate: .word(wordID: "leave", senseID: "depart"))

    static func main() throws {
        let clauses = try structure()
        let prohibition = MeaningScope.Analysis(root: .operation("outer"), operators: [
            .init(id: "outer", kind: .obligation, operand: .operation("inner")),
            .init(id: "inner", kind: .negation, operand: .event("leaving"))
        ])
        let waiver = MeaningScope.Analysis(root: .operation("outer"), operators: [
            .init(id: "inner", kind: .obligation, operand: .event("leaving")),
            .init(id: "outer", kind: .negation, operand: .operation("inner"))
        ])

        let prohibited = try resolve(.analyses([prohibition]), words: ["you", "must", "not", "leave"], using: clauses)
        precondition(nesting(in: prohibited.scope) == [.obligation, .negation])
        print("You must not leave. Obligation over negation prohibits leaving.")

        let waived = try resolve(.analyses([waiver]), words: ["you", "don't", "have", "to", "leave"], using: clauses)
        precondition(nesting(in: waived.scope) == [.negation, .obligation])
        print("You don't have to leave. Negation over obligation removes the requirement to leave.")

        let words = ["you", "leave"]
        let alternatives = MeaningScope.Selection.analyses([prohibition, waiver])
        let unspecified = try clauses.resolveMeaningScopes([], eventBindings: [leaving], in: reading(words))
        let bare = try resolve(.analyses([.init(root: .event("leaving"))]), words: words, using: clauses)
        let alternativeMeanings = try resolve(alternatives, words: words, using: clauses)
        precondition(unspecified.first?.scope == .unspecified)
        precondition(bare.scope == .analyses([.init(root: .event("leaving"))]))
        precondition(alternativeMeanings.scope == alternatives)
        print("Unspecified scope, a bare event and two supplied alternatives are distinct.")
        print("Neither sentence establishes whether you left.")
    }

    private static func nesting(in scope: MeaningScope.Selection) -> [MeaningScope.Kind] {
        switch scope {
        case let .analyses(analyses):
            guard let analysis = analyses.first,
                  let outer = analysis.operators.first(where: { .operation($0.id) == analysis.root }),
                  let inner = analysis.operators.first(where: { .operation($0.id) == outer.operand }),
                  inner.operand == .event("leaving") else {
                preconditionFailure("Expected two operators over the leaving event")
            }
            return [outer.kind, inner.kind]
        case .unspecified:
            preconditionFailure("Expected an explicit analysis")
        }
    }

    private static func reading(_ wordIDs: [String]) throws -> ClauseReading {
        let speech = try PhonologicalPhrase(id: "speech", forms: wordIDs, boundaries: wordIDs.dropFirst().map { _ in .word })
        let prepared = PreparedGrammaticalReading(
            id: "prepared", languageID: "example", phrase: speech, words: wordIDs.map { id in
                id == "leave" ? .withLexicalReference(id: id, reference: .init(entryID: "leave")) : .init(id: id)
            }, morphemes: wordIDs.enumerated().map { index, id in
                .init(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
            }
        )
        let actor = ClauseReading.Argument(id: "you-arg", relationID: "subject", realization: .overt(.word("you")))
        return .init(
            grammarReading: prepared, clauses: [.init(id: "main", predicateWordID: "leave", arguments: [actor])],
            events: [.init(id: "leaving", clauseID: "main", roles: [
                .init(roleID: "actor", participantID: "you", argumentID: actor.id)
            ])], participants: [.init(id: "you")], wordOrder: wordIDs
        )
    }

    private static func resolve(
        _ scope: MeaningScope.Selection, words: [String], using clauses: ClauseStructure
    ) throws -> MeaningScope {
        let result = try clauses.resolveMeaningScopes(
            [.init(eventID: "leaving", scope: scope)], eventBindings: [leaving], in: reading(words)
        )
        guard let meaning = result.first else { preconditionFailure("Expected the leaving event") }
        return meaning
    }

    private static func structure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "example", categories: [:], morphemes: [.init(id: "unit")])
        let leave = WordEntry(id: "leave", senses: [.init(id: "depart", gloss: "depart")], forms: [])
        let words = try WordStructure(grammar: grammar, entries: [leave])
        return try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: ["actor"])
    }
}
