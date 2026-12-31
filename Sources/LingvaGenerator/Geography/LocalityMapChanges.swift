/// Compares the locality and immediate pair evidence in two supplied maps.
struct LocalityMapChanges {
    enum Field: Hashable {
        case adjacency
        case descentParent
        case descentRoot
        case directShare
        /// Resolved block and locality coordinates, or unplaced status.
        case placement
        case populationRoot
        case rootShare
        /// The authored locality ID's UTF-8 spelling. Reference IDs use String identity.
        case spelling
        case weight
    }

    enum LocalityChange {
        case added(LocalityMap.Locality)
        case changed(previous: LocalityMap.Locality, proposed: LocalityMap.Locality, fields: Set<Field>)
        case missing(LocalityMap.Locality)
    }

    struct PairChange: Equatable {
        let first: String
        let previousReasons: Set<RankedPlacement.Reason>?
        let proposedReasons: Set<RankedPlacement.Reason>?
        let second: String
    }

    struct PresentationOrder: Equatable {
        let previous: [String]
        let proposed: [String]
    }

    /// Changes in stable ID order.
    let localities: [LocalityChange]
    /// Changes in unordered endpoint ID order. Endpoints use the proposed spelling when available.
    let pairs: [PairChange]
    /// A change in the relative presentation order of retained localities.
    let presentationOrder: PresentationOrder?

    init(previous: LocalityMap, proposed: LocalityMap) {
        let before = Dictionary(uniqueKeysWithValues: previous.localities.map { ($0.id, $0) })
        let after = Dictionary(uniqueKeysWithValues: proposed.localities.map { ($0.id, $0) })
        localities = Set(before.keys).union(after.keys).sorted().compactMap { id in
            switch (before[id], after[id]) {
            case (.some(let prior), .some(let next)):
                let changed = Self.fields(previous: prior, proposed: next)
                return changed.isEmpty ? nil : .changed(previous: prior, proposed: next, fields: changed)
            case (.none, .some(let next)): return .added(next)
            case (.some(let prior), .none): return .missing(prior)
            case (.none, .none): return nil
            }
        }

        let previousOrder = previous.localities.map(\.id).filter { after[$0] != nil }
        let proposedOrder = proposed.localities.map(\.id).filter { before[$0] != nil }
        presentationOrder = previousOrder == proposedOrder ? nil : .init(previous: previousOrder, proposed: proposedOrder)

        let previousPairs = Dictionary(uniqueKeysWithValues: previous.pairs.map { (PairID($0.first, $0.second), $0.reasons) })
        let proposedPairs = Dictionary(uniqueKeysWithValues: proposed.pairs.map { (PairID($0.first, $0.second), $0.reasons) })
        let pairIDs = Set(previousPairs.keys).union(proposedPairs.keys).sorted {
            ($0.first, $0.second) < ($1.first, $1.second)
        }
        pairs = pairIDs.compactMap { id in
            let previousReasons = previousPairs[id]
            let proposedReasons = proposedPairs[id]
            if previousReasons == proposedReasons { return nil }
            return PairChange(
                first: after[id.first]?.id ?? before[id.first]?.id ?? id.first,
                previousReasons: previousReasons, proposedReasons: proposedReasons,
                second: after[id.second]?.id ?? before[id.second]?.id ?? id.second
            )
        }
    }
}

extension LocalityMapChanges.LocalityChange {
    var id: String {
        switch self {
        case .added(let locality), .missing(let locality): locality.id
        case .changed(_, let proposed, _): proposed.id
        }
    }
}

private extension LocalityMapChanges {
    struct PairID: Hashable {
        let first: String
        let second: String

        init(_ first: String, _ second: String) {
            self.first = min(first, second)
            self.second = max(first, second)
        }
    }

    static func fields(previous: LocalityMap.Locality, proposed: LocalityMap.Locality) -> Set<Field> {
        var changed = Set<Field>()
        if !previous.id.utf8.elementsEqual(proposed.id.utf8) { changed.insert(.spelling) }
        if previous.descentParentID != proposed.descentParentID { changed.insert(.descentParent) }
        if previous.descentRootID != proposed.descentRootID { changed.insert(.descentRoot) }
        if previous.placement != proposed.placement { changed.insert(.placement) }
        if previous.population.weight != proposed.population.weight { changed.insert(.weight) }

        let prior = previous.population.shares
        let next = proposed.population.shares
        if prior.populationRootID != next.populationRootID { changed.insert(.populationRoot) }
        if prior.shareOfParent != next.shareOfParent { changed.insert(.directShare) }
        if prior.shareOfRoot != next.shareOfRoot { changed.insert(.rootShare) }

        if previous.neighbours.count != proposed.neighbours.count ||
            previous.neighbours.keys.contains(where: { proposed.neighbours[$0] == nil }) {
            changed.insert(.adjacency)
        }
        return changed
    }
}
