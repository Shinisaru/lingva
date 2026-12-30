public extension ClauseStructure {
    /// Resolves only the expression uses explicitly supplied for this detailed clause reading.
    /// Results follow use order. Component and argument links follow their declaration order.
    func resolveExpressionUses(
        _ uses: [MultiwordExpression.Use], declarations: [MultiwordExpression], in reading: ClauseReading
    ) throws -> [MultiwordExpression.ResolvedUse] {
        let evidence = try validatedReadingEvidence(in: reading)
        return try resolveValidatedExpressionUses(uses, declarations: declarations, in: reading, overtWords: evidence.overtWords)
    }

    /// Resolves explicitly supplied uses after validating whole-form positions and detailed spans.
    func resolveExpressionUsesWithCoverage(
        _ uses: [MultiwordExpression.Use], declarations: [MultiwordExpression], in reading: ClauseReading,
        language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> [MultiwordExpression.ResolvedUse] {
        let evidence = try validatedReadingEvidence(in: reading, language: language, wholeForms: wholeForms)
        return try resolveValidatedExpressionUses(uses, declarations: declarations, in: reading, overtWords: evidence.overtWords)
    }

    /// Validates reusable expressions and references to this variety's vocabulary and relations.
    func validateExpressionDeclarations(_ declarations: [MultiwordExpression]) throws {
        _ = try expressionIndex(declarations)
    }
}

extension ClauseStructure {
    func resolveIndexedExpressionUses(
        _ uses: [MultiwordExpression.Use], expressions: [String: MultiwordExpression], in reading: ClauseReading,
        overtWords: Set<String>, at path: [String]
    ) throws -> [MultiwordExpression.ResolvedUse] {
        guard !uses.isEmpty else { return [] }
        return try ExpressionReading(reading, overtWords: overtWords).resolve(uses, expressions: expressions, at: path)
    }
}

private extension ClauseStructure {
    func expressionIndex(_ declarations: [MultiwordExpression]) throws -> [String: MultiwordExpression] {
        let expressions = try ExpressionReading.uniqueIndex(declarations, path: ["expressions"])
        let entryIDs = Set(words.entries.map(\.id))
        try declarations.enumerated().forEach { index, expression in
            let path = ["expressions", String(index)]
            if expression.senses.isEmpty {
                throw Grammar.ValidationError(path: path + ["senses"], reason: "an expression requires a sense")
            }
            if expression.components.count < 2 {
                throw Grammar.ValidationError(path: path + ["components"], reason: "a multiword expression requires at least two components")
            }
            _ = try ExpressionReading.uniqueIndex(expression.senses, path: path + ["senses"])
            _ = try ExpressionReading.uniqueIndex(expression.components, path: path + ["components"])
            _ = try ExpressionReading.uniqueIndex(expression.argumentPositions, path: path + ["argumentPositions"])
            try expression.senses.enumerated().forEach { offset, sense in
                if sense.gloss.allSatisfy(\.isWhitespace) {
                    throw Grammar.ValidationError(path: path + ["senses", String(offset), "gloss"], reason: "blank expression sense gloss")
                }
            }
            try expression.components.enumerated().forEach { offset, component in
                if !entryIDs.contains(component.entryID) {
                    throw Grammar.ValidationError(path: path + ["components", String(offset), "entryID"],
                                                  reason: "unknown lexical entry `\(component.entryID)`")
                }
            }
            try expression.argumentPositions.enumerated().forEach { offset, position in
                if let relation = position.relationID, !relationIDs.contains(relation) {
                    throw Grammar.ValidationError(path: path + ["argumentPositions", String(offset), "relationID"],
                                                  reason: "unknown grammatical relation `\(relation)`")
                }
            }
        }
        return expressions
    }

    func resolveValidatedExpressionUses(
        _ uses: [MultiwordExpression.Use], declarations: [MultiwordExpression], in reading: ClauseReading,
        overtWords: Set<String>
    ) throws -> [MultiwordExpression.ResolvedUse] {
        let expressions = try expressionIndex(declarations)
        return try resolveIndexedExpressionUses(uses, expressions: expressions, in: reading, overtWords: overtWords, at: ["uses"])
    }
}

private struct ExpressionReading {
    struct ClauseScope {
        let arguments: [String: ClauseReading.Argument]
        let words: Set<String>
    }

    struct UseAddress: Hashable {
        let clauseID: String
        let useID: String
    }

    let clauses: [String: ClauseReading.Clause]
    let overtWords: Set<String>
    let phrases: [String: ClauseReading.Phrase]
    let words: [String: PreparedGrammaticalReading.Word]

    init(_ reading: ClauseReading, overtWords: Set<String>) {
        self.clauses = Dictionary(uniqueKeysWithValues: reading.clauses.map { ($0.id, $0) })
        self.overtWords = overtWords
        self.phrases = Dictionary(uniqueKeysWithValues: reading.phrases.map { ($0.id, $0) })
        self.words = Dictionary(uniqueKeysWithValues: reading.grammarReading.words.map { ($0.id, $0) })
    }

    static func uniqueIndex<Item: Identifiable>(_ items: [Item], path: [String]) throws -> [String: Item] where Item.ID == String {
        try items.enumerated().reduce(into: [:]) { index, row in
            let id = row.element.id
            let field = path + [String(row.offset), "id"]
            if id.allSatisfy(\.isWhitespace) {
                throw Grammar.ValidationError(path: field, reason: "blank ID")
            }
            if index.updateValue(row.element, forKey: id) != nil {
                throw Grammar.ValidationError(path: field, reason: "duplicate ID `\(id)`")
            }
        }
    }

    func resolve(
        _ uses: [MultiwordExpression.Use], expressions: [String: MultiwordExpression], at path: [String]
    ) throws -> [MultiwordExpression.ResolvedUse] {
        var addresses: Set<UseAddress> = []
        var phraseWords: [String: Set<String>] = [:]
        var scopes: [String: ClauseScope] = [:]
        return try uses.enumerated().map { index, use in
            let path = path + [String(index)]
            if use.id.allSatisfy(\.isWhitespace) { throw Grammar.ValidationError(path: path + ["id"], reason: "blank ID") }
            guard let clause = clauses[use.clauseID] else {
                throw Grammar.ValidationError(path: path + ["clauseID"], reason: "unknown clause `\(use.clauseID)`")
            }
            if !addresses.insert(.init(clauseID: clause.id, useID: use.id)).inserted {
                throw Grammar.ValidationError(path: path + ["id"], reason: "duplicate expression use ID `\(use.id)` in clause")
            }
            guard let expression = expressions[use.expressionID] else {
                throw Grammar.ValidationError(path: path + ["expressionID"], reason: "unknown expression `\(use.expressionID)`")
            }
            guard let sense = expression.senses.first(where: { $0.id == use.senseID }) else {
                throw Grammar.ValidationError(path: path + ["senseID"], reason: "sense does not belong to selected expression")
            }
            let selectedScope = scopes[clause.id] ?? scope(for: clause, phraseWords: &phraseWords)
            scopes[clause.id] = selectedScope
            let components = try resolveComponents(use.components, expression: expression, scope: selectedScope, path: path + ["components"])
            let arguments = try resolveArguments(use.arguments, expression: expression, scope: selectedScope, path: path + ["arguments"])
            return .init(use: use, clause: clause, sense: sense, components: components, arguments: arguments)
        }
    }
}

private extension ExpressionReading {
    func resolveArguments(
        _ bindings: [MultiwordExpression.ArgumentBinding], expression: MultiwordExpression, scope: ClauseScope, path: [String]
    ) throws -> [MultiwordExpression.ResolvedArgument] {
        var used: Set<String> = []
        return try resolveBindings(bindings, for: expression.argumentPositions, target: \.positionID, field: "positionID", path: path) {
            position, binding, path in
            let field = path + ["argumentID"]
            guard let argument = scope.arguments[binding.argumentID] else {
                throw Grammar.ValidationError(path: field, reason: "argument does not belong to selected clause")
            }
            if let relation = position.relationID, argument.relationID != relation {
                throw Grammar.ValidationError(path: field, reason: "argument does not have the position's grammatical relation")
            }
            if !used.insert(argument.id).inserted {
                throw Grammar.ValidationError(path: field, reason: "argument is already bound in this use")
            }
            return .init(position: position, argument: argument)
        }
    }

    func resolveBindings<Requirement: Identifiable, Binding, Resolved>(
        _ bindings: [Binding], for requirements: [Requirement], target: KeyPath<Binding, String>, field: String, path: [String],
        resolve: (Requirement, Binding, [String]) throws -> Resolved
    ) throws -> [Resolved] where Requirement.ID == String {
        let requirementsByID = Dictionary(uniqueKeysWithValues: requirements.map { ($0.id, $0) })
        let selections = try bindings.enumerated().reduce(into: [String: Resolved]()) { selections, row in
            let (index, binding) = row
            let id = binding[keyPath: target]
            let bindingPath = path + [String(index)]
            guard let requirement = requirementsByID[id] else {
                throw Grammar.ValidationError(path: bindingPath + [field], reason: "unknown declaration ID `\(id)`")
            }
            if selections[id] != nil {
                throw Grammar.ValidationError(path: bindingPath + [field], reason: "duplicate binding for `\(id)`")
            }
            selections[id] = try resolve(requirement, binding, bindingPath)
        }
        return try requirements.map { requirement in
            guard let selection = selections[requirement.id] else {
                throw Grammar.ValidationError(path: path, reason: "missing binding for `\(requirement.id)`")
            }
            return selection
        }
    }

    func resolveComponents(
        _ bindings: [MultiwordExpression.ComponentBinding], expression: MultiwordExpression, scope: ClauseScope, path: [String]
    ) throws -> [MultiwordExpression.ResolvedComponent] {
        var used: Set<String> = []
        return try resolveBindings(bindings, for: expression.components, target: \.componentID, field: "componentID", path: path) {
            component, binding, path in
            let field = path + ["wordID"]
            guard let word = words[binding.wordID] else {
                throw Grammar.ValidationError(path: field, reason: "unknown word occurrence `\(binding.wordID)`")
            }
            if !scope.words.contains(word.id) {
                throw Grammar.ValidationError(path: field, reason: "word is outside selected clause")
            }
            if !overtWords.contains(word.id) {
                throw Grammar.ValidationError(path: field, reason: "component requires an overt word occurrence")
            }
            if word.lexicalReference?.entryID != component.entryID {
                throw Grammar.ValidationError(path: field, reason: "word does not select the component's lexical entry")
            }
            if !used.insert(word.id).inserted {
                throw Grammar.ValidationError(path: field, reason: "word occurrence is already bound in this use")
            }
            return .init(component: component, word: word)
        }
    }

    func scope(for clause: ClauseReading.Clause, phraseWords: inout [String: Set<String>]) -> ClauseScope {
        let arguments = Dictionary(uniqueKeysWithValues: clause.arguments.map { ($0.id, $0) })
        if let phraseID = clause.phraseID, let members = phraseWords[phraseID] {
            return .init(arguments: arguments, words: members)
        }
        let seeds: [ClauseReading.Member]
        if let phraseID = clause.phraseID {
            seeds = [.phrase(phraseID)]
        } else {
            let overtArguments = clause.arguments.compactMap { argument -> ClauseReading.Member? in
                switch argument.realization {
                case let .overt(member): member
                case .unknown, .unexpressed: nil
                }
            }
            seeds = [.word(clause.predicateWordID)] + overtArguments
        }
        var pending = seeds
        var members: Set<ClauseReading.Member> = []
        var words: Set<String> = []
        while let member = pending.popLast() {
            guard members.insert(member).inserted else { continue }
            switch member {
            case let .phrase(id): pending.append(contentsOf: phrases[id]?.members ?? [])
            case let .word(id): words.insert(id)
            }
        }
        if let phraseID = clause.phraseID { phraseWords[phraseID] = words }
        return .init(arguments: arguments, words: words)
    }
}
