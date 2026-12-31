/// Validates an authored frame and computes immediate geographic pairs over caller-supplied IDs.
struct LocalityPlacement: Sendable {
    enum Status: Equatable, Sendable {
        case placed(blockIndex: Int, localityIndex: Int)
        case unplaced
    }

    typealias Pair = NeighbourIndex.Pair

    let blocks: [[String]]
    /// Pairs with endpoints in ID order, listed by block traversal and then first additional inclusion.
    let pairs: [Pair]

    private let index: NeighbourIndex
    private let positions: [String: Status]

    /// Checks positions, exclusion endpoints, inclusion endpoints, then conflicts.
    init(
        eligibleIDs: Set<String>,
        blocks: [[String]],
        inclusions: [Pair] = [],
        exclusions: [Pair] = []
    ) throws {
        self.blocks = blocks
        positions = try Self.checkedPositions(blocks, eligibleIDs: eligibleIDs)
        let excluded = try Self.checkedOverrides(exclusions, field: "exclusions", eligibleIDs: eligibleIDs)
        _ = try Self.checkedOverrides(inclusions, field: "inclusions", eligibleIDs: eligibleIDs)

        try inclusions.enumerated().forEach { offset, pair in
            if excluded.neighbours(of: pair.first)?.contains(pair.second) == true {
                throw GenerationError(
                    "conflictingLocalityPair", operation: "validate", path: ["placement", "inclusions", String(offset)],
                    reason: "The geographic pair is also excluded.",
                    action: "Remove the pair from either inclusions or exclusions."
                )
            }
        }

        let consecutive: [Pair] = blocks.flatMap { block in
            zip(block, block.dropFirst()).compactMap { first, second in
                excluded.neighbours(of: first)?.contains(second) == true ? nil : (first, second)
            }
        }
        var seen = Set<UndirectedPair>()
        pairs = (consecutive + inclusions).compactMap { pair in
            let key = UndirectedPair(pair)
            return seen.insert(key).inserted ? (key.first, key.second) : nil
        }
        index = try NeighbourIndex(eligibleIDs: eligibleIDs, pairs: pairs)
    }

    /// Returns an empty set for an eligible ID with no neighbours and nil for a foreign ID.
    func neighbours(of id: String) -> Set<String>? {
        index.neighbours(of: id)
    }

    /// Returns nil for a foreign ID. Explicit links do not place an eligible ID in a block.
    func status(of id: String) -> Status? {
        positions[id] ?? (index.contains(id) ? .unplaced : nil)
    }
}

private extension LocalityPlacement {
    struct UndirectedPair: Hashable {
        let first: String
        let second: String

        init(_ pair: Pair) {
            first = min(pair.first, pair.second)
            second = max(pair.first, pair.second)
        }
    }

    static func checkedOverrides(_ pairs: [Pair], field: String, eligibleIDs: Set<String>) throws -> NeighbourIndex {
        do {
            return try NeighbourIndex(eligibleIDs: eligibleIDs, pairs: pairs)
        } catch let error as GenerationError {
            throw GenerationError(
                error.code, category: error.category, operation: error.operation, ownerID: error.ownerID,
                path: ["placement", field] + error.path.dropFirst(), reason: error.reason, action: error.action
            )
        }
    }

    static func checkedPositions(_ blocks: [[String]], eligibleIDs: Set<String>) throws -> [String: Status] {
        try blocks.enumerated().reduce(into: [:]) { positions, block in
            try block.element.enumerated().forEach { offset, id in
                if !eligibleIDs.contains(id) {
                    throw GenerationError(
                        "ineligibleLocality", operation: "validate",
                        path: ["placement", "blocks", String(block.offset), "localityIDs", String(offset)],
                        reason: "The ID `\(id)` is outside the supplied set of eligible geographic IDs.",
                        action: "Use an eligible stable ID at this position."
                    )
                }
                if positions[id] != nil {
                    throw GenerationError(
                        "duplicateLocality", operation: "validate",
                        path: ["placement", "blocks", String(block.offset), "localityIDs", String(offset)],
                        reason: "The locality `\(id)` already has a position in the frame.",
                        action: "Keep one position for this locality."
                    )
                }
                positions[id] = .placed(blockIndex: block.offset, localityIndex: offset)
            }
        }
    }
}
