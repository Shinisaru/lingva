/// The first automatic expansion of selected roots from a validated format 1 draft.
struct AutomaticBranchForest: Sendable {
    struct Root: Equatable, Sendable {
        let birth: LineageHistory.Birth
        let id: LineageID
        let kind: LineageKind
        let terminals: [Terminal]
        let trial: BranchTrial
    }

    enum Terminal: Equatable, Sendable {
        case branch(String)
        case lineage(LineageID)
    }

    let bindings: BranchRouteBindings
    let forest: OrderedBranchForest
    /// Node records in root request order, in preorder within each root.
    let nodes: [OrderedBranchForest.Node]
    let roots: [Root]

    private init(
        bindings: BranchRouteBindings, forest: OrderedBranchForest, nodes: [OrderedBranchForest.Node], roots: [Root]
    ) {
        self.bindings = bindings
        self.forest = forest
        self.nodes = nodes
        self.roots = roots
    }

    /// Uses the supplied providers for each root in request order. Each trial
    /// completes its draws before requesting provisional IDs in preorder.
    static func run(
        record: ProjectRecord,
        rootIDs: [LineageID],
        splitRate: BranchTrial.SplitRate = .oneQuarter,
        draw: (LineageHistory.Birth, BranchTrial.Request) throws -> UInt64,
        branchID: (BranchRouteBindings.Route) throws -> String
    ) throws -> Self {
        let history = try LineageHistory(record: record)
        let inputs = try resolve(rootIDs, in: record, history: history)
        var assembly = Assembly(usedIDs: Set(history.births.keys.map(\.rawValue)))
        let roots = try inputs.enumerated().map { index, input in
            let (lineage, birth) = input
            let trial = try BranchTrial.run(kind: lineage.kind, splitRate: splitRate) { request in
                try draw(birth, request)
            }
            let route = BranchRouteBindings.Route(path: [], rootID: lineage.id.rawValue)
            let tree = try assembly.append(trial.shape, at: route, parentID: nil, rootIndex: index, branchID: branchID)
            let terminals = tree.terminalIDs.map { id in
                id == route.rootID ? Terminal.lineage(lineage.id) : .branch(id)
            }
            return Root(birth: birth, id: lineage.id, kind: lineage.kind, terminals: terminals, trial: trial)
        }

        let forest = try OrderedBranchForest(nodes: assembly.nodes)
        let membership = try BranchMembership(nodes: assembly.nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        let bindings = try BranchRouteBindings(membership: membership, bindings: assembly.bindings)
        return Self(bindings: bindings, forest: forest, nodes: assembly.nodes, roots: roots)
    }
}

private extension AutomaticBranchForest {
    struct Assembly {
        var bindings: [BranchRouteBindings.Binding] = []
        var nodes: [OrderedBranchForest.Node] = []
        var usedIDs: Set<String>
    }

    struct ProvisionalBranchIDDomain {}

    static func error(_ code: String, ownerID: String, path: [String], reason: String, action: String) -> GenerationError {
        GenerationError(code, operation: "automaticBranchForest", ownerID: ownerID, path: path, reason: reason, action: action)
    }

    static func resolve(
        _ rootIDs: [LineageID], in record: ProjectRecord, history: LineageHistory
    ) throws -> [(Lineage, LineageHistory.Birth)] {
        let active = Dictionary(uniqueKeysWithValues: record.sources.flatMap { source in
            source.snapshot.lineages.map { ($0.id, $0) }
        })
        var seen = Set<LineageID>()
        return try rootIDs.enumerated().map { index, id in
            let path = ["roots", String(index)]
            if !seen.insert(id).inserted {
                throw error(
                    "duplicateAutomaticRoot", ownerID: id.rawValue, path: path,
                    reason: "This root was already requested.", action: "Request each lineage ID once."
                )
            }
            guard let lineage = active[id] else {
                let retired = history.births[id] != nil
                throw error(
                    retired ? "retiredAutomaticRoot" : "missingAutomaticRoot", ownerID: id.rawValue, path: path,
                    reason: retired ? "This lineage has retired." : "This ID does not name an accepted lineage.",
                    action: "Select an active accepted lineage."
                )
            }
            guard let birth = history.births[id] else {
                throw ProjectRecord.invalid(path, "The active lineage has no accepted birth in its draft history.")
            }
            return (lineage, birth)
        }
    }
}

private extension AutomaticBranchForest.Assembly {
    mutating func append(
        _ shape: BranchTrial.Shape, at route: BranchRouteBindings.Route, parentID: String?, rootIndex: Int,
        branchID: (BranchRouteBindings.Route) throws -> String
    ) throws -> (id: String, terminalIDs: [String]) {
        let id = try parentID == nil ? route.rootID : takeID(at: route, rootIndex: rootIndex, branchID: branchID)
        let position = nodes.endIndex
        nodes.append(.init(id: id, parentID: parentID, rootID: route.rootID))

        switch shape {
        case .terminal:
            return (id, [id])
        case .split(let left, let right):
            let leftRoute = BranchRouteBindings.Route(path: route.path + [.left], rootID: route.rootID)
            let rightRoute = BranchRouteBindings.Route(path: route.path + [.right], rootID: route.rootID)
            let first = try append(left, at: leftRoute, parentID: id, rootIndex: rootIndex, branchID: branchID)
            let second = try append(right, at: rightRoute, parentID: id, rootIndex: rootIndex, branchID: branchID)
            nodes[position] = .init(id: id, parentID: parentID, rootID: route.rootID, childIDs: [first.id, second.id])
            return (id, first.terminalIDs + second.terminalIDs)
        }
    }

    mutating func takeID(
        at route: BranchRouteBindings.Route, rootIndex: Int, branchID: (BranchRouteBindings.Route) throws -> String
    ) throws -> String {
        let id = try branchID(route)
        let path = ["roots", String(rootIndex), "routes", route.path.map(\.rawValue).joined(), "branchID"]
        if (try? GenerationIdentifier<AutomaticBranchForest.ProvisionalBranchIDDomain>(rawValue: id)) == nil {
            throw AutomaticBranchForest.error(
                "invalidAutomaticBranchID", ownerID: route.rootID, path: path,
                reason: "The provisional ID does not meet the generator identifier syntax.",
                action: "Use 1–256 ASCII letters, digits, hyphens, underscores, periods or colons."
            )
        }
        if !usedIDs.insert(id).inserted {
            throw AutomaticBranchForest.error(
                "duplicateAutomaticBranchID", ownerID: route.rootID, path: path,
                reason: "The provisional ID is already used by an accepted lineage or a branch in this expansion.",
                action: "Supply a distinct provisional ID for this route."
            )
        }
        bindings.append(.init(branchID: id, route: route))
        return id
    }
}
