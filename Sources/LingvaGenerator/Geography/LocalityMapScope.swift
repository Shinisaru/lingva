/// Inspects the visible effects of a comparison under a caller-supplied locality scope.
struct LocalityMapScope {
    let crossingPairChanges: [LocalityMapChanges.PairChange]
    /// Retained outside rows whose changed adjacency consists entirely of crossing pairs.
    let incidentOnlyLocalityChanges: [LocalityMapChanges.LocalityChange]
    let insideLocalityChanges: [LocalityMapChanges.LocalityChange]
    let insidePairChanges: [LocalityMapChanges.PairChange]
    /// Outside endpoints of changed crossing pairs, including reason-only changes.
    let outsideIncidentIDs: [String]
    let outsidePairChanges: [LocalityMapChanges.PairChange]
    let outsidePresentationOrder: LocalityMapChanges.PresentationOrder?
    let unrelatedLocalityChanges: [LocalityMapChanges.LocalityChange]

    init(previous: LocalityMap, proposed: LocalityMap, affectedIDs: Set<String>) throws {
        let known = Set(previous.localities.map(\.id)).union(proposed.localities.map(\.id))
        if let unknown = affectedIDs.subtracting(known).min() {
            throw GenerationError(
                "unknownMapScopeLocality", operation: "inspectLocalityMapScope", ownerID: unknown,
                path: ["affectedIDs", unknown], reason: "This locality ID is absent from both supplied maps.",
                action: "Use locality IDs from the previous or proposed map."
            )
        }

        let changes = LocalityMapChanges(previous: previous, proposed: proposed)
        var inside: [LocalityMapChanges.PairChange] = []
        var crossing: [LocalityMapChanges.PairChange] = []
        var outside: [LocalityMapChanges.PairChange] = []
        var incident = Set<String>()
        var crossingAdjacency = Set<String>()
        var outsideAdjacency = Set<String>()
        changes.pairs.forEach { pair in
            let changedPresence = (pair.previousReasons == nil) != (pair.proposedReasons == nil)
            switch (affectedIDs.contains(pair.first), affectedIDs.contains(pair.second)) {
            case (true, true):
                inside.append(pair)
            case (false, false):
                outside.append(pair)
                if changedPresence {
                    outsideAdjacency.insert(pair.first)
                    outsideAdjacency.insert(pair.second)
                }
            case (let firstInside, _):
                crossing.append(pair)
                let endpoint = firstInside ? pair.second : pair.first
                incident.insert(endpoint)
                if changedPresence { crossingAdjacency.insert(endpoint) }
            }
        }
        crossingPairChanges = crossing
        insidePairChanges = inside
        outsidePairChanges = outside
        outsideIncidentIDs = incident.sorted()

        var inScope: [LocalityMapChanges.LocalityChange] = []
        var incidentOnly: [LocalityMapChanges.LocalityChange] = []
        var unrelated: [LocalityMapChanges.LocalityChange] = []
        changes.localities.forEach { change in
            if affectedIDs.contains(change.id) {
                inScope.append(change)
            } else {
                switch change {
                case .changed(_, _, let fields) where fields == [.adjacency] &&
                    crossingAdjacency.contains(change.id) && !outsideAdjacency.contains(change.id):
                    incidentOnly.append(change)
                default:
                    unrelated.append(change)
                }
            }
        }
        incidentOnlyLocalityChanges = incidentOnly
        insideLocalityChanges = inScope
        unrelatedLocalityChanges = unrelated

        if let order = changes.presentationOrder {
            let previousOutside = order.previous.filter { !affectedIDs.contains($0) }
            let proposedOutside = order.proposed.filter { !affectedIDs.contains($0) }
            outsidePresentationOrder = previousOutside == proposedOutside ? nil :
                .init(previous: previousOutside, proposed: proposedOutside)
        } else {
            outsidePresentationOrder = nil
        }
    }

    var hasUnrelatedChanges: Bool {
        !unrelatedLocalityChanges.isEmpty || !outsidePairChanges.isEmpty || outsidePresentationOrder != nil
    }
}
