/// Projects a supplied map by joining independent descent, population and geography on locality IDs.
struct LocalityMap {
    struct Locality: Equatable {
        let descentParentID: String?
        let descentRootID: String
        let id: String
        let neighbours: [String: Set<RankedPlacement.Reason>]
        let placement: LocalityPlacement.Status
        let population: PopulationTrial.Allocation
    }

    let blocks: [[String]]
    /// Localities in the caller's eligibility order.
    let localities: [Locality]
    let pairs: [RankedPlacement.PairExplanation]

    /// Checks the ID join and authored geography before requesting ranks.
    /// Population allocation completes before placement ranking.
    init(
        descent: OrderedBranchForest, population: [PopulationTrial.Node], eligibleIDs: [String],
        blocks: [[String]], ordering: RankedPlacement.Ordering,
        inclusions: [LocalityPlacement.Pair] = [], exclusions: [LocalityPlacement.Pair] = [],
        populationDraw: (PopulationTrial.RankRequest) throws -> UInt64
    ) throws {
        let populationIDs = Set(population.map(\.id))
        var seen = Set<String>(minimumCapacity: eligibleIDs.count)
        let roots: [String] = try eligibleIDs.enumerated().map { index, id in
            if !seen.insert(id).inserted {
                throw Self.eligibilityError(
                    "duplicateLocalityID", id: id, index: index, reason: "This locality ID is already listed."
                )
            }
            guard let root = descent.root(of: id) else {
                throw Self.eligibilityError(
                    "missingLocalityDescent", id: id, index: index, reason: "This locality ID has no node in the descent forest."
                )
            }
            if !populationIDs.contains(id) {
                throw Self.eligibilityError(
                    "missingLocalityPopulation", id: id, index: index, reason: "This locality ID has no node in the population forest."
                )
            }
            return root
        }

        let exact: RankedPlacement?
        switch ordering {
        case .exact:
            exact = try RankedPlacement(
                eligibleIDs: seen, blocks: blocks, ordering: .exact, inclusions: inclusions, exclusions: exclusions
            )
        case .ranked:
            _ = try LocalityPlacement(eligibleIDs: seen, blocks: blocks, inclusions: inclusions, exclusions: exclusions)
            exact = nil
        }

        let allocations = try PopulationTrial.allocate(population, draw: populationDraw)
        let populations = Dictionary(uniqueKeysWithValues: allocations.map { ($0.shares.id, $0) })
        let geography = try exact ?? RankedPlacement(
            eligibleIDs: seen, blocks: blocks, ordering: ordering, inclusions: inclusions, exclusions: exclusions
        )

        let neighbours = geography.pairs.reduce(into: [String: [String: Set<RankedPlacement.Reason>]]()) { index, pair in
            index[pair.first, default: [:]][pair.second] = pair.reasons
            index[pair.second, default: [:]][pair.first] = pair.reasons
        }
        localities = try eligibleIDs.enumerated().map { index, id in
            guard let allocation = populations[id], let placement = geography.placement.status(of: id) else {
                throw GenerationError(
                    "missingLocalityProjection", category: .failure, operation: "projectLocalityMap",
                    ownerID: id, path: ["eligibleIDs", String(index)],
                    reason: "A validated locality did not receive a population or placement result.",
                    action: "Report the supplied forests and blocks so the projection can be corrected."
                )
            }
            return Locality(
                descentParentID: descent.parent(of: id), descentRootID: roots[index], id: id,
                neighbours: neighbours[id, default: [:]], placement: placement, population: allocation
            )
        }
        self.blocks = geography.placement.blocks
        pairs = geography.pairs
    }
}

private extension LocalityMap {
    static func eligibilityError(_ code: String, id: String, index: Int, reason: String) -> GenerationError {
        GenerationError(
            code, operation: "projectLocalityMap", ownerID: id, path: ["eligibleIDs", String(index)],
            reason: reason, action: "Supply each locality ID once and include it in both forests."
        )
    }
}
