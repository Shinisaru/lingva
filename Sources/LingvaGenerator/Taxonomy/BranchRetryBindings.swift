/// A checked automatic projection that can propose another retry without changing its source.
struct BranchRetryBindings: Sendable {
    struct Result: Sendable {
        let differences: [BranchComparison.Difference]
        let projection: BranchRetryBindings
        /// Allocated in the proposed projection's preorder.
        let provisionalIDs: [String]
        let replay: BranchVariantReplay
        /// Prior live IDs kept by the proposal, in proposed preorder, including the roots.
        let retainedIDs: [String]
        /// Removed or replaced IDs in prior preorder.
        let retiredIDs: [String]
        let scope: BranchRouteBindings.Route
    }

    struct Root: Equatable, Sendable {
        let state: SeededBranchPreview.Root
        let terminals: [AutomaticBranchForest.Terminal]
    }

    let bindings: BranchRouteBindings
    let forest: OrderedBranchForest
    /// Node records in root request order, in preorder within each root.
    let nodes: [OrderedBranchForest.Node]
    let roots: [Root]
    let seed: UInt64

    init(_ source: SeededBranchPreview) {
        self.init(
            bindings: source.automatic.bindings, forest: source.automatic.forest, nodes: source.automatic.nodes,
            roots: zip(source.roots, source.automatic.roots).map { Root(state: $0.0, terminals: $0.1.terminals) },
            seed: source.seed
        )
    }

    private init(
        bindings: BranchRouteBindings, forest: OrderedBranchForest, nodes: [OrderedBranchForest.Node], roots: [Root], seed: UInt64
    ) {
        self.bindings = bindings
        self.forest = forest
        self.nodes = nodes
        self.roots = roots
        self.seed = seed
    }

    /// Reserve unavailable IDs outside this projection, including unprojected lineages and
    /// IDs retired by previews the caller kept. Current projected IDs are excluded automatically.
    func retry(
        selectedID: String, variation: Variation = .current, reservedIDs: Set<String>,
        branchID: (BranchRouteBindings.Route) throws -> String
    ) throws -> Result {
        let scope = try selection(for: selectedID)
        guard let rootIndex = roots.firstIndex(where: { $0.state.id.rawValue == scope.rootID }),
              let first = nodes.firstIndex(where: { $0.rootID == scope.rootID }),
              let last = nodes.lastIndex(where: { $0.rootID == scope.rootID }) else {
            throw Self.error("retryBindingSourceMismatch", owner: scope.rootID, path: ["selectedID"],
                             reason: "The selected root has no corresponding automatic projection.")
        }
        let root = roots[rootIndex]

        // Replay and compare against this projection. No caller-supplied retry can be paired with another source.
        let replay = try BranchVariantReplay.run(
            in: root.state.snapshot, at: scope.path, seed: seed, birth: root.state.birth, variation: variation
        )
        let differences = try BranchComparison.compare(
            previous: root.state.snapshot.shape, proposed: replay.proposed.shape, rootID: scope.rootID,
            scope: scope.path, bindings: bindings
        )

        let oldIDs = Set(nodes.map(\.id))
        var assembly = Assembly(usedIDs: oldIDs.union(reservedIDs))
        let rebuilt = try assembly.append(
            replay.proposed.shape, at: .init(path: [], rootID: scope.rootID), parentID: nil, parentRetained: true,
            changes: Dictionary(uniqueKeysWithValues: differences.map { ($0.path, $0.change) }),
            prior: bindings, branchID: branchID
        )
        var proposedNodes = nodes
        proposedNodes.replaceSubrange(first...last, with: assembly.nodes)
        var proposedRoots = roots
        proposedRoots[rootIndex] = root.replacing(with: replay, scope: scope, terminalIDs: rebuilt.terminalIDs)
        let proposed = try project(nodes: proposedNodes, roots: proposedRoots, addedBindings: assembly.bindings)
        let liveIDs = Set(proposedNodes.map(\.id))
        return Result(
            differences: differences, projection: proposed, provisionalIDs: assembly.bindings.map(\.branchID), replay: replay,
            retainedIDs: proposedNodes.map(\.id).filter { oldIDs.contains($0) },
            retiredIDs: nodes.map(\.id).filter { !liveIDs.contains($0) }, scope: scope
        )
    }
}

private extension BranchRetryBindings {
    struct Assembly {
        var bindings: [BranchRouteBindings.Binding] = []
        var nodes: [OrderedBranchForest.Node] = []
        var usedIDs: Set<String>
    }

    struct ProvisionalBranchIDDomain {}

    static func error(_ code: String, owner: String, path: [String], reason: String) -> GenerationError {
        GenerationError(
            code, operation: "previewBranchRetryBindings", ownerID: owner, path: path, reason: reason,
            action: "Select a current automatic taxon and supply fresh provisional IDs for new bindings."
        )
    }

    func project(
        nodes: [OrderedBranchForest.Node], roots: [Root], addedBindings: [BranchRouteBindings.Binding]
    ) throws -> Self {
        let forest = try OrderedBranchForest(nodes: nodes)
        let membership = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        let retained = nodes.compactMap { node -> BranchRouteBindings.Binding? in
            switch bindings.status(of: node.id) {
            case .bound(let route): .init(branchID: node.id, route: route)
            case .unknown, .unbound: nil
            }
        }
        return try Self(
            bindings: BranchRouteBindings(membership: membership, bindings: retained + addedBindings),
            forest: forest, nodes: nodes, roots: roots, seed: seed
        )
    }

    func selection(for id: String) throws -> BranchRouteBindings.Route {
        switch bindings.status(of: id) {
        case .bound(let route):
            return route
        case .unbound:
            // The initializer accepts only a seeded automatic projection, whose only unbound IDs are roots.
            return .init(path: [], rootID: id)
        case .unknown:
            throw Self.error("unknownRetryTaxon", owner: id, path: ["selectedID"],
                             reason: "The selected taxon is absent from the current automatic projection.")
        }
    }
}

private extension BranchRetryBindings.Assembly {
    mutating func append(
        _ shape: BranchTrial.Shape, at route: BranchRouteBindings.Route, parentID: String?, parentRetained: Bool,
        changes: [BranchComparison.Path: BranchComparison.Change], prior: BranchRouteBindings,
        branchID: (BranchRouteBindings.Route) throws -> String
    ) throws -> (id: String, terminalIDs: [String]) {
        let retainedID = previousID(at: route, parentRetained: parentRetained, change: changes[route.path], prior: prior)
        let id = try retainedID ?? takeID(at: route, branchID: branchID)
        let index = nodes.endIndex
        nodes.append(.init(id: id, parentID: parentID, rootID: route.rootID))
        switch shape {
        case .terminal:
            return (id, [id])
        case .split(let left, let right):
            let l = BranchRouteBindings.Route(path: route.path + [.left], rootID: route.rootID)
            let r = BranchRouteBindings.Route(path: route.path + [.right], rootID: route.rootID)
            let first = try append(left, at: l, parentID: id, parentRetained: retainedID != nil,
                                   changes: changes, prior: prior, branchID: branchID)
            let second = try append(right, at: r, parentID: id, parentRetained: retainedID != nil,
                                    changes: changes, prior: prior, branchID: branchID)
            nodes[index] = .init(id: id, parentID: parentID, rootID: route.rootID, childIDs: [first.id, second.id])
            return (id, first.terminalIDs + second.terminalIDs)
        }
    }

    func previousID(
        at route: BranchRouteBindings.Route, parentRetained: Bool, change: BranchComparison.Change?, prior: BranchRouteBindings
    ) -> String? {
        if route.path.isEmpty { return route.rootID }
        guard parentRetained else { return nil }
        switch change {
        case nil, .unchanged:
            return prior.branchID(at: route)
        case .absent, .introduced, .splitToTerminal, .terminalToSplit:
            return nil
        }
    }

    mutating func takeID(at route: BranchRouteBindings.Route, branchID: (BranchRouteBindings.Route) throws -> String) throws -> String {
        let id = try branchID(route)
        let path = ["routes", route.path.map(\.rawValue).joined(), "branchID"]
        if (try? GenerationIdentifier<BranchRetryBindings.ProvisionalBranchIDDomain>(rawValue: id)) == nil {
            throw BranchRetryBindings.error(
                "invalidRetryBranchID", owner: route.rootID, path: path,
                reason: "The provisional ID does not meet the generator identifier syntax."
            )
        }
        if !usedIDs.insert(id).inserted {
            throw BranchRetryBindings.error(
                "duplicateRetryBranchID", owner: route.rootID, path: path,
                reason: "The provisional ID is live, historically reserved or already allocated by this preview."
            )
        }
        bindings.append(.init(branchID: id, route: route))
        return id
    }
}

private extension BranchRetryBindings.Root {
    func replacing(with replay: BranchVariantReplay, scope: BranchRouteBindings.Route, terminalIDs: [String]) -> Self {
        let prefix = scope.path.map(\.rawValue).joined()
        let outside = state.draws.filter { !$0.request.route.rawValue.hasPrefix(prefix) }
        let draws = (outside + replay.draws).sorted { $0.request.route.rawValue < $1.request.route.rawValue }
        return Self(
            state: .init(birth: state.birth, draws: draws, id: state.id, kind: state.kind, snapshot: replay.proposed),
            terminals: terminalIDs.map { $0 == scope.rootID ? .lineage(state.id) : .branch($0) }
        )
    }
}
