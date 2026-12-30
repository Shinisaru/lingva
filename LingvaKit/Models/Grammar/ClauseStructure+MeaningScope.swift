public extension ClauseStructure {
    /// Resolves scope for the explicitly bound events of one detailed reading.
    /// Results follow event binding order. An event without scope evidence has unspecified scope.
    func resolveMeaningScopes(
        _ scopeBindings: [MeaningScope.Binding], eventBindings: [EventMeaning.Binding],
        expressionUses: [MultiwordExpression.Use] = [], expressionDeclarations: [MultiwordExpression] = [],
        in reading: ClauseReading
    ) throws -> [MeaningScope] {
        let events = try resolveEventMeanings(
            eventBindings, expressionUses: expressionUses, expressionDeclarations: expressionDeclarations, in: reading
        )
        return try Self.resolveValidatedScopes(scopeBindings, events: events)
    }

    /// Resolves supplied scope after validating whole-form positions and detailed spans for the reading.
    /// Results follow event binding order. An event without scope evidence has unspecified scope.
    func resolveMeaningScopesWithCoverage(
        _ scopeBindings: [MeaningScope.Binding], eventBindings: [EventMeaning.Binding],
        expressionUses: [MultiwordExpression.Use] = [], expressionDeclarations: [MultiwordExpression] = [],
        in reading: ClauseReading, language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> [MeaningScope] {
        let events = try resolveEventMeaningsWithCoverage(
            eventBindings, expressionUses: expressionUses, expressionDeclarations: expressionDeclarations,
            in: reading, language: language, wholeForms: wholeForms
        )
        return try Self.resolveValidatedScopes(scopeBindings, events: events)
    }
}

extension ClauseStructure {
    static func resolveValidatedScopes(_ scopeBindings: [MeaningScope.Binding], events: [EventMeaning]) throws -> [MeaningScope] {
        let eventIDs = Set(events.map(\.event.id))
        var selections: [String: MeaningScope.Selection] = [:]
        try scopeBindings.enumerated().forEach { index, binding in
            let path = ["scopeBindings", String(index)]
            if !eventIDs.contains(binding.eventID) {
                throw Grammar.ValidationError(
                    path: path + ["eventID"], reason: "event has no resolved predicate in this reading"
                )
            }
            if selections[binding.eventID] != nil {
                throw Grammar.ValidationError(path: path + ["eventID"], reason: "duplicate scope binding for event `\(binding.eventID)`")
            }
            switch binding.scope {
            case let .analyses(analyses):
                let analysesPath = path + ["scope", "analyses"]
                if analyses.isEmpty {
                    throw Grammar.ValidationError(path: analysesPath, reason: "supply at least one analysis or leave scope unspecified")
                }
                try analyses.enumerated().forEach { offset, analysis in
                    try MeaningScopeGraph(eventID: binding.eventID, path: analysesPath + [String(offset)]).validate(analysis)
                }
            case .unspecified:
                break
            }
            selections[binding.eventID] = binding.scope
        }
        return events.map { .init(event: $0, scope: selections[$0.event.id] ?? .unspecified) }
    }
}

private struct MeaningScopeGraph {
    enum Visit {
        case active
        case complete
    }

    let eventID: String
    let path: [String]

    func validate(_ analysis: MeaningScope.Analysis) throws {
        var indices: [String: Int] = [:]
        try analysis.operators.enumerated().forEach { index, operation in
            if operation.id.isEmpty {
                throw Grammar.ValidationError(path: operatorPath(index) + ["id"], reason: "operator ID cannot be empty")
            }
            if indices.updateValue(index, forKey: operation.id) != nil {
                throw Grammar.ValidationError(path: operatorPath(index) + ["id"], reason: "duplicate operator ID `\(operation.id)`")
            }
        }

        let root = try resolve(analysis.root, indices: indices, path: path + ["root"])
        let successors = try analysis.operators.enumerated().map { index, operation in
            try resolve(operation.operand, indices: indices, path: operatorPath(index) + ["operand"])
        }
        var visits = Array<Visit?>(repeating: nil, count: successors.count)
        try visit(from: root, successors: successors, visits: &visits)
        if let detached = visits.firstIndex(where: { $0 == nil }) {
            try successors.indices.forEach { index in
                try visit(from: index, successors: successors, visits: &visits)
            }
            throw Grammar.ValidationError(path: operatorPath(detached), reason: "operator is unreachable from the analysis root")
        }
    }
}

private extension MeaningScopeGraph {
    func operatorPath(_ index: Int) -> [String] {
        path + ["operators", String(index)]
    }

    func resolve(_ operand: MeaningScope.Operand?, indices: [String: Int], path: [String]) throws -> Int? {
        switch operand {
        case let .event(id):
            if id != eventID {
                throw Grammar.ValidationError(path: path, reason: "operand must refer to the scoped event `\(eventID)`")
            }
            return nil
        case let .operation(id):
            guard let index = indices[id] else {
                throw Grammar.ValidationError(path: path, reason: "unknown operator `\(id)` in this analysis")
            }
            return index
        case nil:
            throw Grammar.ValidationError(path: path, reason: "operator has no operand")
        }
    }

    func visit(from start: Int?, successors: [Int?], visits: inout [Visit?]) throws {
        var chain: [Int] = []
        var next = start
        while let index = next, visits[index] == nil {
            visits[index] = .active
            chain.append(index)
            next = successors[index]
            if let target = next, visits[target] == .active {
                throw Grammar.ValidationError(path: operatorPath(index) + ["operand"], reason: "scope operand closes a cycle")
            }
        }
        chain.forEach { visits[$0] = .complete }
    }
}
