public extension ClauseStructure {
    /// Resolves only the event bindings supplied for this detailed clause interpretation.
    /// Expression uses are resolved through the detailed E01 API in the same interpretation.
    func resolveEventMeanings(
        _ bindings: [EventMeaning.Binding], expressionUses: [MultiwordExpression.Use] = [],
        expressionDeclarations: [MultiwordExpression] = [], in reading: ClauseReading
    ) throws -> [EventMeaning] {
        let expressions: [MultiwordExpression.ResolvedUse]
        if expressionUses.isEmpty && expressionDeclarations.isEmpty {
            try validate(reading)
            expressions = []
        } else {
            expressions = try resolveExpressionUses(expressionUses, declarations: expressionDeclarations, in: reading)
        }
        return try resolveValidatedEventBindings(bindings, in: reading, expressions: expressions,
                                                 entriesByID: Dictionary(uniqueKeysWithValues: words.entries.map { ($0.id, $0) }))
    }

    /// Resolves explicit event bindings after validating whole-form positions and detailed spans.
    /// Expression uses and event roles resolve in the same supplied clause interpretation.
    func resolveEventMeaningsWithCoverage(
        _ bindings: [EventMeaning.Binding], expressionUses: [MultiwordExpression.Use] = [],
        expressionDeclarations: [MultiwordExpression] = [], in reading: ClauseReading,
        language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> [EventMeaning] {
        let expressions = try resolveExpressionUsesWithCoverage(
            expressionUses, declarations: expressionDeclarations, in: reading, language: language, wholeForms: wholeForms
        )
        return try resolveValidatedEventBindings(bindings, in: reading, expressions: expressions,
                                                 entriesByID: Dictionary(uniqueKeysWithValues: words.entries.map { ($0.id, $0) }))
    }
}

extension ClauseStructure {
    func resolveValidatedEventBindings(
        _ bindings: [EventMeaning.Binding], in reading: ClauseReading, expressions: [MultiwordExpression.ResolvedUse],
        entriesByID: [String: WordEntry]
    ) throws -> [EventMeaning] {
        guard !bindings.isEmpty else { return [] }
        return try EventMeaningReading(reading: reading, entries: entriesByID, expressions: expressions).resolve(bindings)
    }
}

private struct EventMeaningReading {
    struct ExpressionAddress: Hashable {
        let clauseID: String
        let useID: String
    }

    let clauses: [String: ClauseReading.Clause]
    let entries: [String: WordEntry]
    let events: [String: (offset: Int, element: ClauseReading.Event)]
    let expressions: [ExpressionAddress: MultiwordExpression.ResolvedUse]
    let participants: [String: ClauseReading.Participant]
    let words: [String: PreparedGrammaticalReading.Word]

    init(reading: ClauseReading, entries: [String: WordEntry], expressions: [MultiwordExpression.ResolvedUse]) {
        self.clauses = Dictionary(uniqueKeysWithValues: reading.clauses.map { ($0.id, $0) })
        self.entries = entries
        self.events = Dictionary(uniqueKeysWithValues: reading.events.enumerated().map { ($0.element.id, $0) })
        self.expressions = Dictionary(uniqueKeysWithValues: expressions.map {
            (ExpressionAddress(clauseID: $0.clause.id, useID: $0.use.id), $0)
        })
        self.participants = Dictionary(uniqueKeysWithValues: reading.participants.map { ($0.id, $0) })
        self.words = Dictionary(uniqueKeysWithValues: reading.grammarReading.words.map { ($0.id, $0) })
    }

    func resolve(_ bindings: [EventMeaning.Binding]) throws -> [EventMeaning] {
        var seen: Set<String> = []
        var argumentIndices: [String: [String: ClauseReading.Argument]] = [:]
        return try bindings.enumerated().map { index, binding in
            let path = ["eventBindings", String(index)]
            guard let (eventIndex, event) = events[binding.eventID] else {
                throw Grammar.ValidationError(path: path + ["eventID"], reason: "unknown event `\(binding.eventID)`")
            }
            if !seen.insert(event.id).inserted {
                throw Grammar.ValidationError(path: path + ["eventID"], reason: "duplicate binding for event `\(event.id)`")
            }
            let eventPath = ["events", String(eventIndex)]
            guard let clause = clauses[event.clauseID] else {
                throw Grammar.ValidationError(path: eventPath + ["clauseID"], reason: "unknown clause")
            }
            let predicate = try resolvePredicate(binding.predicate, in: clause, path: path + ["predicate"])
            let arguments = argumentIndices[clause.id] ?? Dictionary(uniqueKeysWithValues: clause.arguments.map { ($0.id, $0) })
            argumentIndices[clause.id] = arguments
            let roles = try resolveRoles(event.roles, arguments: arguments, path: eventPath + ["roles"])
            return .init(binding: binding, clause: clause, event: event, predicate: predicate, roles: roles)
        }
    }
}

private extension EventMeaningReading {
    func resolvePredicate(
        _ selection: EventMeaning.Predicate, in clause: ClauseReading.Clause, path: [String]
    ) throws -> EventMeaning.ResolvedPredicate {
        switch selection {
        case let .expression(useID):
            let address = ExpressionAddress(clauseID: clause.id, useID: useID)
            guard let use = expressions[address] else {
                throw Grammar.ValidationError(path: path + ["useID"], reason: "expression use does not belong to the event's clause")
            }
            return .expression(use)
        case let .word(wordID, senseID):
            guard let word = words[wordID] else {
                throw Grammar.ValidationError(path: path + ["wordID"], reason: "unknown word occurrence `\(wordID)`")
            }
            if wordID != clause.predicateWordID {
                throw Grammar.ValidationError(path: path + ["wordID"], reason: "word is not the event clause's predicate")
            }
            guard let reference = word.lexicalReference, let entry = entries[reference.entryID] else {
                throw Grammar.ValidationError(path: path + ["wordID"], reason: "predicate word has no selected lexical entry")
            }
            guard let sense = entry.senses.first(where: { $0.id == senseID }) else {
                throw Grammar.ValidationError(path: path + ["senseID"], reason: "sense does not belong to the predicate's lexical entry")
            }
            if let selected = reference.senseID, selected != senseID {
                throw Grammar.ValidationError(path: path + ["senseID"], reason: "sense conflicts with the predicate word's selected sense")
            }
            return .word(word: word, sense: sense)
        }
    }

    func resolveRoles(
        _ roles: [ClauseReading.Role], arguments: [String: ClauseReading.Argument], path: [String]
    ) throws -> [EventMeaning.ResolvedRole] {
        try roles.enumerated().map { index, role in
            let field = path + [String(index)]
            guard let participant = participants[role.participantID] else {
                throw Grammar.ValidationError(path: field + ["participantID"], reason: "unknown participant")
            }
            let argument = try role.argumentID.map { id in
                guard let resolved = arguments[id] else {
                    throw Grammar.ValidationError(path: field + ["argumentID"], reason: "argument does not belong to the event's clause")
                }
                return resolved
            }
            return .init(role: role, participant: participant, argument: argument)
        }
    }
}
