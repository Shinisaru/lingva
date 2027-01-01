/// An in-memory Step 3 trial for explicitly selected terminals in a seeded branch projection.
struct SeededSubdivisionPreview: Equatable, Sendable {
    struct Draw: Equatable, Sendable {
        let request: SubdivisionProfileTrial.RankRequest
        let value: UInt64
    }

    struct Scope: Sendable {
        let authoredSlots: [SubdivisionDrawStream.AuthoredSlot]
        let capacity: Int
        let coordinate: UInt64
        let geography: DialectTrial.Geography?
        let layout: DialectSubdivision.Layout
        let population: DialectTrial.Population?
        let rootID: LineageID
        let terminal: AutomaticBranchForest.Terminal
        let variant: UInt64

        init(
            rootID: LineageID, terminal: AutomaticBranchForest.Terminal, coordinate: UInt64, variant: UInt64,
            population: DialectTrial.Population?, geography: DialectTrial.Geography?, layout: DialectSubdivision.Layout,
            capacity: Int, authoredSlots: [SubdivisionDrawStream.AuthoredSlot] = []
        ) {
            self.authoredSlots = authoredSlots
            self.capacity = capacity
            self.coordinate = coordinate
            self.geography = geography
            self.layout = layout
            self.population = population
            self.rootID = rootID
            self.terminal = terminal
            self.variant = variant
        }
    }

    struct ScopePlan: Equatable, Sendable {
        let authoredSlotCoordinates: [String: UInt64]
        let coordinate: UInt64
        let draws: [Draw]
        let profile: SubdivisionProfileTrial.ScopePlan
        let rootID: LineageID
        let terminal: AutomaticBranchForest.Terminal
        let variant: UInt64
    }

    let scopes: [ScopePlan]
    let seed: UInt64

    /// The caller supplies the selection and coordinates. An empty selection makes an empty preview.
    static func make(in branches: SeededBranchPreview, scopes: [Scope]) throws -> Self {
        try makePreview(
            seed: branches.seed, forest: branches.automatic.forest, scopes: scopes,
            terminalsByRoot: Dictionary(uniqueKeysWithValues: branches.automatic.roots.map { ($0.id, $0.terminals) })
        )
    }

    /// Uses the current terminals of a retry projection. Each selected terminal needs its own supplied scope.
    static func makeAfterRetry(in branches: BranchRetryBindings, scopes: [Scope]) throws -> Self {
        try makePreview(
            seed: branches.seed, forest: branches.forest, scopes: scopes,
            terminalsByRoot: Dictionary(uniqueKeysWithValues: branches.roots.map { ($0.state.id, $0.terminals) })
        )
    }
}

private extension SeededSubdivisionPreview {
    static func checkedIDs(
        _ scopes: [Scope], in forest: OrderedBranchForest,
        terminalsByRoot: [LineageID: [AutomaticBranchForest.Terminal]]
    ) throws -> [String] {
        var seen = Set<String>()
        return try scopes.enumerated().map { index, scope in
            let rootID = scope.rootID.rawValue
            let terminalID = id(for: scope.terminal)
            guard let terminals = terminalsByRoot[scope.rootID] else {
                throw error("missingSubdivisionRoot", owner: rootID, index: index, field: "rootID",
                            reason: "The root is absent from the seeded branch preview.")
            }
            guard let owner = forest.root(of: terminalID) else {
                throw error("missingSubdivisionTerminal", owner: terminalID, index: index, field: "terminal",
                            reason: "The taxon is absent from the seeded branch preview.")
            }
            if owner != rootID {
                throw error("foreignSubdivisionTerminal", owner: terminalID, index: index, field: "terminal",
                            reason: "The taxon belongs to root \(owner).")
            }
            guard let terminal = terminals.first(where: { id(for: $0) == terminalID }) else {
                throw error("nonterminalSubdivisionTaxon", owner: terminalID, index: index, field: "terminal",
                            reason: "The selected taxon is a structural branch or family anchor.")
            }
            if terminal != scope.terminal {
                throw error("subdivisionTerminalKindMismatch", owner: terminalID, index: index, field: "terminal",
                            reason: "The selected identity has the wrong branch or lineage kind for this terminal.")
            }
            if !seen.insert(terminalID).inserted {
                throw error("duplicateSubdivisionTerminal", owner: terminalID, index: index, field: "terminal",
                            reason: "This terminal already has a requested subdivision scope.")
            }
            return terminalID
        }
    }

    static func error(_ code: String, owner: String, index: Int, field: String, reason: String) -> GenerationError {
        GenerationError(code, operation: "seededSubdivisionPreview", ownerID: owner,
                        path: ["scopes", String(index), field], reason: reason,
                        action: "Select a current automatic terminal under its owning root, once per preview.")
    }

    static func id(for terminal: AutomaticBranchForest.Terminal) -> String {
        switch terminal {
        case .branch(let id): id
        case .lineage(let id): id.rawValue
        }
    }

    static func indexed(
        _ error: GenerationError, request: SubdivisionProfileTrial.RankRequest, index: Int, layout: DialectSubdivision.Layout
    ) -> GenerationError {
        let path: [String]
        switch (request.choice, layout) {
        case (.subdivision(.splitUnit(.authored(let id))), .explicit(let units)) where error.path == ["draw", "slotID"]:
            // A missing binding belongs to the unit requesting it. Exact units never reach this draw.
            path = units.firstIndex { $0.id == id }.map { ["units", String($0), "coordinate"] } ?? error.path
        default:
            path = error.path
        }
        return GenerationError(error.code, category: error.category, operation: error.operation, ownerID: error.ownerID,
                               path: ["scopes", String(index)] + path, reason: error.reason, action: error.action)
    }

    static func makePreview(
        seed: UInt64, forest: OrderedBranchForest, scopes: [Scope],
        terminalsByRoot: [LineageID: [AutomaticBranchForest.Terminal]]
    ) throws -> Self {
        let ids = try checkedIDs(scopes, in: forest, terminalsByRoot: terminalsByRoot)
        let stream = try SubdivisionDrawStream(seed: seed, scopes: zip(ids, scopes).map { id, scope in
            .init(authoredSlots: scope.authoredSlots, coordinate: scope.coordinate, id: id, variant: scope.variant)
        })
        let indices = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($0.element, $0.offset) })
        let inputs = zip(ids, scopes).map { id, scope in
            SubdivisionProfileTrial.Scope(id: id, population: scope.population, geography: scope.geography,
                                          layout: scope.layout, capacity: scope.capacity)
        }
        var traces: [String: [Draw]] = [:]
        let plans = try SubdivisionProfileTrial.plan(inputs) { request in
            do {
                let rank = try stream.draw(request)
                traces[request.scopeID, default: []].append(.init(request: request, value: rank))
                return rank
            } catch let error as GenerationError {
                guard let index = indices[request.scopeID] else { throw error }
                throw indexed(error, request: request, index: index, layout: scopes[index].layout)
            }
        }
        let results = zip(scopes, plans).map { scope, plan in
            ScopePlan(
                authoredSlotCoordinates: Dictionary(uniqueKeysWithValues: scope.authoredSlots.map { ($0.id, $0.coordinate) }),
                coordinate: scope.coordinate, draws: traces[plan.scopeID, default: []], profile: plan,
                rootID: scope.rootID, terminal: scope.terminal, variant: scope.variant
            )
        }
        return Self(scopes: results, seed: seed)
    }
}
