/// Indexes caller-supplied geographic pairs over an independent set of eligible IDs.
struct NeighbourIndex: Sendable {
    typealias Pair = (first: String, second: String)

    private let adjacency: [String: Set<String>]
    private let eligibleIDs: Set<String>

    init(eligibleIDs: Set<String>, pairs: [Pair]) throws {
        self.eligibleIDs = eligibleIDs
        adjacency = try pairs.enumerated().reduce(into: [:]) { adjacency, row in
            let (index, pair) = row
            if !eligibleIDs.contains(pair.first) {
                throw Self.ineligible(pair.first, path: ["neighbours", String(index), "first"])
            }
            if !eligibleIDs.contains(pair.second) {
                throw Self.ineligible(pair.second, path: ["neighbours", String(index), "second"])
            }
            if pair.first == pair.second {
                throw GenerationError(
                    "selfNeighbour", operation: "validate", path: ["neighbours", String(index), "second"],
                    reason: "A geographic pair requires two distinct eligible IDs.",
                    action: "Choose a different eligible ID or remove the pair."
                )
            }
            adjacency[pair.first, default: []].insert(pair.second)
            adjacency[pair.second, default: []].insert(pair.first)
        }
    }

    func contains(_ id: String) -> Bool {
        eligibleIDs.contains(id)
    }

    /// Returns an empty set for an eligible ID with no neighbours and nil for a foreign ID.
    func neighbours(of id: String) -> Set<String>? {
        if let neighbours = adjacency[id] { return neighbours }
        return contains(id) ? [] : nil
    }

    private static func ineligible(_ id: String, path: [String]) -> GenerationError {
        GenerationError(
            "ineligibleNeighbourEndpoint", operation: "validate", path: path,
            reason: "The ID `\(id)` is outside the supplied set of eligible geographic IDs.",
            action: "Use an eligible stable ID at this endpoint."
        )
    }
}
