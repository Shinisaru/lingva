/// Replays the same map inputs with an explicit set of replacement draw variants.
struct SeededMapRetry {
    struct Inputs {
        let bindings: [SeededMapPreview.TerminalBinding]
        let blocks: [[String]]
        let descent: OrderedBranchForest
        let exclusions: [LocalityPlacement.Pair]
        let inclusions: [LocalityPlacement.Pair]
        let ordering: SeededMapPreview.Ordering
        let placementCoordinates: [LocalityDrawStream.Binding]
        let population: [PopulationTrial.Node]
        let populationCoordinates: [LocalityDrawStream.Binding]
        let subdivision: SeededSubdivisionPreview
    }

    struct Request: Equatable {
        let id: String
        let purpose: LocalityDrawStream.Purpose
        let variant: UInt64
    }

    struct VariantChange: Equatable {
        let coordinate: UInt64
        let previousVariant: UInt64
        let request: Request
    }

    let before: SeededMapPreview
    let effects: LocalityMapScope
    let proposed: SeededMapPreview
    let proposedPlacementCoordinates: [LocalityDrawStream.Binding]
    let proposedPopulationCoordinates: [LocalityDrawStream.Binding]
    /// In request order, including settings whose outputs compare equal.
    let variantChanges: [VariantChange]

    /// Visibility classifies effects independently of the requested draw IDs.
    static func make(in inputs: Inputs, requests: [Request], affectedIDs: Set<String>) throws -> Self {
        let before = try inputs.preview(population: inputs.populationCoordinates, placement: inputs.placementCoordinates)
        let known: [LocalityDrawStream.Purpose: Set<String>] = [
            .populationWeight: Set(inputs.population.map(\.id)),
            .placementRank: Set(before.map.localities.map(\.id)),
        ]
        let active: [LocalityDrawStream.Purpose: Set<String>] = [
            .populationWeight: Set(before.populationDraws.map(\.request.id)),
            .placementRank: Set(before.placementDraws.map(\.id)),
        ]
        let addresses = Dictionary(uniqueKeysWithValues:
            inputs.populationCoordinates.map { (Key(id: $0.id, purpose: .populationWeight), $0) }
            + inputs.placementCoordinates.map { (Key(id: $0.id, purpose: .placementRank), $0) }
        )
        var replacements: [Key: UInt64] = [:]
        let changes = try requests.enumerated().map { index, request in
            let key = Key(id: request.id, purpose: request.purpose)
            if replacements[key] != nil {
                throw error("duplicateMapRetryDraw", id: request.id, index: index,
                            reason: "This draw already has a requested variant in this purpose.")
            }
            if known[request.purpose]?.contains(request.id) != true {
                throw error("unknownMapRetryDraw", id: request.id, index: index,
                            reason: "This ID is absent from the supplied data for this draw purpose.")
            }
            guard active[request.purpose]?.contains(request.id) == true, let address = addresses[key] else {
                throw error("inactiveMapRetryDraw", id: request.id, index: index,
                            reason: "The original preview did not request this draw.")
            }
            replacements[key] = request.variant
            return VariantChange(coordinate: address.coordinate, previousVariant: address.variant, request: request)
        }
        let population = updated(inputs.populationCoordinates, purpose: .populationWeight, replacements: replacements)
        let placement = updated(inputs.placementCoordinates, purpose: .placementRank, replacements: replacements)
        let proposed = try inputs.preview(population: population, placement: placement)
        let effects = try LocalityMapScope(previous: before.map, proposed: proposed.map, affectedIDs: affectedIDs)
        return Self(before: before, effects: effects, proposed: proposed, proposedPlacementCoordinates: placement,
                    proposedPopulationCoordinates: population, variantChanges: changes)
    }
}

private extension SeededMapRetry {
    struct Key: Hashable {
        let id: String
        let purpose: LocalityDrawStream.Purpose
    }

    static func error(_ code: String, id: String, index: Int, reason: String) -> GenerationError {
        GenerationError(code, operation: "previewSeededMapRetry", ownerID: id, path: ["requests", String(index), "id"],
                        reason: reason, action: "Request each active draw once for its original purpose.")
    }

    static func updated(
        _ addresses: [LocalityDrawStream.Binding], purpose: LocalityDrawStream.Purpose, replacements: [Key: UInt64]
    ) -> [LocalityDrawStream.Binding] {
        addresses.map { address in
            guard let variant = replacements[Key(id: address.id, purpose: purpose)] else { return address }
            return .init(coordinate: address.coordinate, id: address.id, variant: variant)
        }
    }
}

private extension SeededMapRetry.Inputs {
    func preview(population: [LocalityDrawStream.Binding], placement: [LocalityDrawStream.Binding]) throws -> SeededMapPreview {
        try SeededMapPreview.make(
            subdivision: subdivision, bindings: bindings, descent: descent, population: self.population, blocks: blocks,
            ordering: ordering, inclusions: inclusions, exclusions: exclusions, populationCoordinates: population,
            placementCoordinates: placement
        )
    }
}
