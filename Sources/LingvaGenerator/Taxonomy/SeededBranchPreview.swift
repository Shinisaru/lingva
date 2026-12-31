/// An in-memory seeded projection of accepted Step 1 roots.
struct SeededBranchPreview: Sendable {
    struct Retry: Equatable, Sendable {
        let replay: BranchVariantReplay
        let structural: BranchRetryPreview
    }

    struct Root: Equatable, Sendable {
        let birth: LineageHistory.Birth
        let draws: [BranchVariantReplay.Draw]
        let id: LineageID
        let kind: LineageKind
        let snapshot: BranchVariantReplay.Snapshot
    }

    /// The common initial settings supplied for this preview's selected roots.
    struct Settings: Equatable, Sendable {
        let rootVariant: UInt64
        let splitRate: BranchTrial.SplitRate

        init(splitRate: BranchTrial.SplitRate, rootVariant: UInt64) {
            self.rootVariant = rootVariant
            self.splitRate = splitRate
        }
    }

    let automatic: AutomaticBranchForest
    let roots: [Root]
    let seed: UInt64
    private let bindings: [BranchRouteBindings.Binding]
    private let membership: BranchMembership

    private init(
        automatic: AutomaticBranchForest, roots: [Root], seed: UInt64, bindings: [BranchRouteBindings.Binding],
        membership: BranchMembership
    ) {
        self.automatic = automatic
        self.roots = roots
        self.seed = seed
        self.bindings = bindings
        self.membership = membership
    }

    /// Captures the same bounded draws that produced the automatic structure.
    static func make(
        record: ProjectRecord, rootIDs: [LineageID], settings: Settings,
        branchID: (BranchRouteBindings.Route) throws -> String
    ) throws -> Self {
        var traces: [BirthKey: [BranchVariantReplay.Draw]] = [:]
        let automatic = try AutomaticBranchForest.run(
            record: record, rootIDs: rootIDs, splitRate: settings.splitRate,
            draw: { birth, request in
                let stream = try BranchDrawStream(seed: record.seed, birth: birth, variant: settings.rootVariant)
                let value = try stream.draw(request)
                traces[BirthKey(birth), default: []].append(.init(request: request, value: value, variant: settings.rootVariant))
                return value
            }, branchID: branchID
        )

        let roots = try automatic.roots.map { root in
            let draws = traces[BirthKey(root.birth), default: []]
            if draws.map(\.request) != root.trial.activeRequests {
                throw traceMismatch(root.id.rawValue)
            }
            let variants = Dictionary(uniqueKeysWithValues: draws.map { ($0.request.route, $0.variant) })
            let snapshot = BranchVariantReplay.Snapshot(
                shape: root.trial.shape, splitRate: settings.splitRate, rootVariant: settings.rootVariant, variants: variants
            )
            return Root(birth: root.birth, draws: draws, id: root.id, kind: root.kind, snapshot: snapshot)
        }
        let membership = try BranchMembership(nodes: automatic.nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        let bindings = automatic.nodes.compactMap { node -> BranchRouteBindings.Binding? in
            switch automatic.bindings.status(of: node.id) {
            case .bound(let route): return .init(branchID: node.id, route: route)
            case .unbound, .unknown: return nil
            }
        }
        return Self(automatic: automatic, roots: roots, seed: record.seed, bindings: bindings, membership: membership)
    }

    /// Previews a retry against this original automatic projection.
    func retry(selectedID: String, variation: Variation = .current) throws -> Retry {
        let selection = try selection(for: selectedID)
        guard let root = roots.first(where: { $0.id.rawValue == selection.rootID }) else {
            throw Self.traceMismatch(selection.rootID)
        }
        let replay = try BranchVariantReplay.run(
            in: root.snapshot, at: selection.path, seed: seed, birth: root.birth, variation: variation
        )

        // The structural helper consumes the recorded decisions instead of drawing again.
        var position = 0
        let structural = try BranchRetryPreview.make(
            selectedID: selectedID, in: membership, bindings: bindings, lineageKinds: [selection.rootID: root.kind],
            previousShapes: [selection.rootID: root.snapshot.shape], splitRate: root.snapshot.splitRate
        ) { request in
            guard position < replay.draws.count, replay.draws[position].request == request else {
                throw Self.traceMismatch(selection.rootID)
            }
            let value = replay.draws[position].value
            position += 1
            return value
        }
        if position != replay.draws.count || structural.trial != replay.trial {
            throw Self.traceMismatch(selection.rootID)
        }
        return Retry(replay: replay, structural: structural)
    }
}

private extension SeededBranchPreview {
    struct BirthKey: Hashable {
        let birthSlot: UInt64
        let occurrence: UInt64
        let sourceOrdinal: UInt64

        init(_ birth: LineageHistory.Birth) {
            birthSlot = birth.birthSlot
            occurrence = birth.occurrence
            sourceOrdinal = birth.sourceOrdinal
        }
    }

    static func traceMismatch(_ rootID: String) -> GenerationError {
        GenerationError(
            "seededBranchTraceMismatch", category: .failure, operation: "seededBranchPreview", ownerID: rootID,
            path: ["draws"], reason: "The structural trial did not match the recorded draw trace.",
            action: "Recreate the preview from the supplied Step 1 draft."
        )
    }

    func selection(for id: String) throws -> BranchRouteBindings.Route {
        switch automatic.bindings.status(of: id) {
        case .bound(let route):
            return route
        case .unbound:
            // In an initial automatic projection, only roots have no binding.
            return .init(path: [], rootID: id)
        case .unknown:
            throw GenerationError(
                "unknownRetryTaxon", operation: "previewBranchRetry", ownerID: id, path: ["selectedID"],
                reason: "The selected taxon is absent from the current forest.",
                action: "Use a current lineage root or bound branch and its matching automatic snapshot."
            )
        }
    }
}
