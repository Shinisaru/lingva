/// Joins seeded subdivision plans to caller-supplied descent, population and geography.
struct SeededMapPreview {
    enum Ordering {
        case exact
        case ranked
    }

    struct PlacementDraw: Equatable {
        let id: String
        let rank: UInt64
    }

    struct PopulationDraw: Equatable {
        let rank: UInt64
        let request: PopulationTrial.RankRequest
    }

    struct Scope: Equatable {
        let subdivision: SeededSubdivisionPreview.ScopePlan
        let terminals: [SubdivisionMap.Terminal]
    }

    struct TerminalBinding: Equatable {
        let scopeID: String
        let terminals: [SubdivisionMap.Terminal]
    }

    let map: LocalityMap
    let placementDraws: [PlacementDraw]
    let populationDraws: [PopulationDraw]
    /// Scope and terminal order follow the submitted terminal bindings.
    let scopes: [Scope]
    let seed: UInt64

    static func make(
        subdivision: SeededSubdivisionPreview, bindings: [TerminalBinding], descent: OrderedBranchForest,
        population: [PopulationTrial.Node], blocks: [[String]], ordering: Ordering,
        inclusions: [LocalityPlacement.Pair], exclusions: [LocalityPlacement.Pair],
        populationCoordinates: [LocalityDrawStream.Binding], placementCoordinates: [LocalityDrawStream.Binding]
    ) throws -> Self {
        let scopes = try checkedScopes(subdivision.scopes, bindings: bindings, descent: descent)
        let stream = try LocalityDrawStream(seed: subdivision.seed, population: populationCoordinates,
                                            placement: placementCoordinates)
        try checkCoordinates(populationCoordinates, field: "population", ids: Set(population.map(\.id)))
        try checkCoordinates(placementCoordinates, field: "placement", ids: Set(scopes.flatMap { $0.terminals.map(\.id) }))

        var placementDraws: [PlacementDraw] = []
        var populationDraws: [PopulationDraw] = []
        let placement: RankedPlacement.Ordering
        switch ordering {
        case .exact:
            placement = .exact
        case .ranked:
            placement = .ranked { id in
                do {
                    let rank = try stream.placementRank(id)
                    placementDraws.append(.init(id: id, rank: rank))
                    return rank
                } catch let error as GenerationError {
                    if error.path == ["placement", "id"], let path = placementPath(id, in: blocks) {
                        throw missingCoordinate(error, path: path)
                    }
                    throw error
                }
            }
        }
        let joined = try SubdivisionMap(
            scopes: scopes.map {
                .init(id: $0.subdivision.profile.scopeID, plan: $0.subdivision.profile.plan, terminals: $0.terminals)
            },
            descent: descent, population: population, blocks: blocks, ordering: placement,
            inclusions: inclusions, exclusions: exclusions
        ) { request in
            do {
                let rank = try stream.weightRank(request)
                populationDraws.append(.init(rank: rank, request: request))
                return rank
            } catch let error as GenerationError {
                if error.path == ["population", "id"], let index = population.firstIndex(where: { $0.id == request.id }) {
                    throw missingCoordinate(error, path: ["population", String(index), "coordinate"])
                }
                throw error
            }
        }
        return Self(map: joined.map, placementDraws: placementDraws, populationDraws: populationDraws,
                    scopes: scopes, seed: subdivision.seed)
    }
}

extension SeededMapPreview.PopulationDraw {
    /// PopulationTrial requests ranks in 0..<4 and realizes each rank as weight rank + 1.
    var weight: Int { Int(rank) + 1 }
}

private extension SeededMapPreview {
    static func checkCoordinates(_ bindings: [LocalityDrawStream.Binding], field: String, ids: Set<String>) throws {
        try bindings.enumerated().forEach { index, binding in
            if !ids.contains(binding.id) {
                throw error("foreignMapCoordinate", owner: binding.id, path: [field, String(index), "id"],
                            reason: "The coordinate names an ID outside the supplied set for this purpose.")
            }
        }
    }

    static func checkedScopes(
        _ plans: [SeededSubdivisionPreview.ScopePlan], bindings: [TerminalBinding], descent: OrderedBranchForest
    ) throws -> [Scope] {
        let indexed = try plans.enumerated().reduce(into: [String: SeededSubdivisionPreview.ScopePlan]()) { index, row in
            let (offset, plan) = row
            let id = plan.profile.scopeID
            let terminalID: String
            switch plan.terminal {
            case .branch(let branch): terminalID = branch
            case .lineage(let lineage): terminalID = lineage.rawValue
            }
            if terminalID != id {
                throw error("mapScopeIdentityMismatch", owner: id, path: ["scopes", String(offset), "terminal"],
                            reason: "The subdivision scope ID differs from its selected terminal.")
            }
            if index.updateValue(plan, forKey: id) != nil {
                throw error("duplicateMapSubdivisionScope", owner: id, path: ["scopes", String(offset), "id"],
                            reason: "The subdivision preview contains the same scope twice.")
            }
        }
        var seen = Set<String>()
        let scopes = try bindings.enumerated().map { index, binding in
            let id = binding.scopeID
            let path = ["bindings", String(index)]
            guard let plan = indexed[id] else {
                throw error("foreignMapScopeBinding", owner: id, path: path + ["scopeID"],
                            reason: "There is no matching subdivision scope.")
            }
            if !seen.insert(id).inserted {
                throw error("duplicateMapScopeBinding", owner: id, path: path + ["scopeID"],
                            reason: "This scope already has a terminal binding list.")
            }
            guard let root = descent.root(of: id) else {
                throw error("missingMapScopeDescent", owner: id, path: path + ["scopeID"],
                            reason: "The selected terminal is absent from the expanded descent forest.")
            }
            if root != plan.rootID.rawValue {
                throw error("foreignMapScopeDescent", owner: id, path: path + ["scopeID"],
                            reason: "The selected terminal belongs to a different root in the expanded descent forest.")
            }
            if descent.ancestors(of: id)?.contains(where: { indexed[$0] != nil }) == true {
                throw error("nestedMapScopeDescent", owner: id, path: path + ["scopeID"],
                            reason: "Two selected subdivision scopes overlap in the expanded descent forest.")
            }
            try binding.terminals.enumerated().forEach { offset, terminal in
                // SubdivisionMap checks missing nodes, slot coverage and when scope ID reuse is valid.
                guard let children = descent.children(of: terminal.id) else { return }
                let terminalPath = path + ["terminals", String(offset), "id"]
                if terminal.id != id, !descent.isAncestor(id, of: terminal.id) {
                    throw error("foreignMapTerminalDescent", owner: terminal.id, path: terminalPath,
                                reason: "The bound terminal does not descend from this subdivision scope.")
                }
                if !children.isEmpty {
                    throw error("nonterminalMapBinding", owner: terminal.id, path: terminalPath,
                                reason: "The bound terminal has descendants in the expanded descent forest.")
                }
            }
            return Scope(subdivision: plan, terminals: binding.terminals)
        }
        if let missing = plans.enumerated().first(where: { !seen.contains($0.element.profile.scopeID) }) {
            throw error("missingMapScopeBinding", owner: missing.element.profile.scopeID,
                        path: ["scopes", String(missing.offset), "id"],
                        reason: "The subdivision scope has no supplied terminal binding list.")
        }
        return scopes
    }

    static func error(_ code: String, owner: String, path: [String], reason: String) -> GenerationError {
        GenerationError(code, operation: "previewSeededMap", ownerID: owner, path: path, reason: reason,
                        action: "Correct the indicated binding for this preview.")
    }

    static func missingCoordinate(_ error: GenerationError, path: [String]) -> GenerationError {
        GenerationError("missingMapCoordinate", category: error.category, operation: error.operation,
                        ownerID: error.ownerID, path: path, reason: error.reason, action: error.action)
    }

    static func placementPath(_ id: String, in blocks: [[String]]) -> [String]? {
        blocks.enumerated().lazy.compactMap { block, ids in
            ids.firstIndex(of: id).map { ["placement", "blocks", String(block), "localityIDs", String($0), "coordinate"] }
        }.first
    }
}
