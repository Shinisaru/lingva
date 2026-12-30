import LingvaKit

@main
struct EventMeaningExample {
    static func main() throws {
        let grammar = try Grammar(languageID: "example", categories: ["tense": ["past"]], morphemes: [.init(id: "unit")])
        let past = WordForm(id: "past", features: ["tense": .init(value: .specified("past"))])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "open", senses: [.init(id: "unfasten", gloss: "make open")],
                  forms: [past, .init(id: "past-participle", features: [:])]),
            .init(id: "give", senses: [], forms: [past]),
            .init(id: "up", senses: [], forms: [])
        ])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object", "oblique"], roleIDs: ["actor", "affected"])
        try showOpening(using: clauses)
        try showGivingUp(using: clauses)
    }

    private static func opening(passive: Bool, actor: ClauseReading.Argument.Realization?) throws -> ClauseReading {
        let door = ["the-door", "door"]
        let child = ["the-child", "child"]
        let ids = passive
            ? door + ["was", "opened"] + (actor == .overt(.phrase("child")) ? ["by"] + child : [])
            : child + ["opened"] + door
        let reading = try prepared(ids, references: [
            "opened": .init(entryID: "open", formID: passive ? "past-participle" : "past")
        ])
        let affected = ClauseReading.Argument(id: "door-arg", relationID: passive ? "subject" : "object",
                                              realization: .overt(.phrase("door")))
        let actorArgument = actor.map {
            ClauseReading.Argument(id: "child-arg", relationID: passive ? "oblique" : "subject", realization: $0)
        }
        let clause = ClauseReading.Clause(id: "main", predicateWordID: "opened", arguments: [affected] + [actorArgument].compactMap { $0 })
        let affectedRole = ClauseReading.Role(roleID: "affected", participantID: "door", argumentID: "door-arg")
        let actorRoles: [ClauseReading.Role] = actorArgument.map {
            [.init(roleID: "actor", participantID: "child", argumentID: $0.id)]
        } ?? []
        let participants: [ClauseReading.Participant] = [.init(id: "door", label: "the door")]
            + (actorArgument == nil ? [] : [.init(id: "child", label: "the child")])
        let phrases: [ClauseReading.Phrase] = [.init(id: "door", members: door.map(ClauseReading.Member.word))]
            + (actor == .overt(.phrase("child")) ? [.init(id: "child", members: child.map(ClauseReading.Member.word))] : [])
        return .init(grammarReading: reading, clauses: [clause], phrases: phrases,
                     events: [.init(id: "opening", clauseID: "main", roles: actorRoles + [affectedRole])],
                     participants: participants, wordOrder: ids)
    }

    private static func prepared(
        _ ids: [String], references: [String: PreparedGrammaticalReading.Word.LexicalReference]
    ) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "speech", forms: ids, boundaries: ids.dropFirst().map { _ in .word })
        return .init(id: "prepared", languageID: "example", phrase: phrase, words: ids.map { id in
            references[id].map { .withLexicalReference(id: id, reference: $0) } ?? .init(id: id)
        }, morphemes: ids.enumerated().map { index, id in
            .init(id: "m-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
        })
    }

    private static func showGivingUp(using clauses: ClauseStructure) throws {
        let order = ["she", "gave", "it", "up"]
        let reading = try prepared(order, references: ["gave": .init(entryID: "give", formID: "past"), "up": .init(entryID: "up")])
        let actor = ClauseReading.Argument(id: "she-arg", relationID: "subject", realization: .overt(.word("she")))
        let theme = ClauseReading.Argument(id: "it-arg", relationID: "object", realization: .overt(.word("it")))
        let sample = ClauseReading(
            grammarReading: reading,
            clauses: [.init(id: "main", predicateWordID: "gave", phraseID: "sentence", arguments: [actor, theme])],
            phrases: [.init(id: "sentence", members: order.map(ClauseReading.Member.word))],
            events: [.init(id: "abandoning", clauseID: "main", roles: [
                .init(roleID: "actor", participantID: "person", argumentID: actor.id),
                .init(roleID: "affected", participantID: "effort", argumentID: theme.id)
            ])], participants: [.init(id: "person"), .init(id: "effort")], wordOrder: order
        )
        let expression = MultiwordExpression(
            id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort")],
            components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
            argumentPositions: [.init(id: "object", relationID: "object")]
        )
        let use = MultiwordExpression.Use(
            id: "use", clauseID: "main", expressionID: "give-up", senseID: "abandon",
            components: [.init(componentID: "verb", wordID: "gave"), .init(componentID: "particle", wordID: "up")],
            arguments: [.init(positionID: "object", argumentID: theme.id)]
        )
        let unbound = try clauses.resolveEventMeanings([], expressionUses: [use], expressionDeclarations: [expression], in: sample)
        precondition(unbound.isEmpty)
        let bindings: [EventMeaning.Binding] = [.init(eventID: "abandoning", predicate: .expression(useID: use.id))]
        let meanings = try clauses.resolveEventMeanings(bindings, expressionUses: [use], expressionDeclarations: [expression], in: sample)
        switch meanings.first?.predicate {
        case let .expression(selected):
            precondition(selected.components.first?.word.lexicalReference == .init(entryID: "give", formID: "past"))
            precondition(selected.arguments.first?.argument == theme)
            print("GIVE UP selects ‘\(selected.sense.gloss)’. Gave keeps its past form and it fills the object position.")
        case nil, .word:
            preconditionFailure("Expected the selected expression use")
        }
    }

    private static func showOpening(using clauses: ClauseStructure) throws {
        let bindings: [EventMeaning.Binding] = [.init(eventID: "opening", predicate: .word(wordID: "opened", senseID: "unfasten"))]
        let active = try opening(passive: false, actor: .overt(.phrase("child")))
        let passive = try opening(passive: true, actor: .overt(.phrase("child")))
        try [active, passive].forEach { reading in
            let meanings = try clauses.resolveEventMeanings(bindings, in: reading)
            guard let meaning = meanings.first,
                  let actor = meaning.roles.first(where: { $0.role.roleID == "actor" }),
                  let affected = meaning.roles.first(where: { $0.role.roleID == "affected" }) else {
                preconditionFailure("Expected the selected opening event and roles")
            }
            precondition(actor.participant.id == "child" && affected.participant.id == "door")
            let actorRelation = actor.argument?.relationID ?? "no link"
            let affectedRelation = affected.argument?.relationID ?? "no link"
            print("Actor \(actor.participant.id) [\(actorRelation)], affected \(affected.participant.id) [\(affectedRelation)].")
        }
        let unspecified = try clauses.resolveEventMeanings(bindings, in: opening(passive: true, actor: nil))
        precondition(unspecified.first?.roles.map(\.role.roleID) == ["affected"])
        let unexpressed = try clauses.resolveEventMeanings(bindings, in: opening(passive: true, actor: .unexpressed))
        let actor = unexpressed.first?.roles.first { $0.role.roleID == "actor" }
        precondition(actor?.participant.id == "child" && actor?.argument?.realization == .unexpressed)
        print("In the shorter passive, an unspecified actor and a known child with an unexpressed argument stay distinct.")
    }
}
