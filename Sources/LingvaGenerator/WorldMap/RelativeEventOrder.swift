/// The strict precedence implied by explicitly supplied historical constraints.
struct RelativeEventOrder: Sendable {
    enum Constraint: Equatable, Sendable {
        case after(String, String)
        case before(String, String)
    }

    enum Relation: Equatable, Sendable {
        case earlier, incomparable, later, same, unknown
    }

    /// A deterministic topological traversal. Precedence queries use the supplied graph.
    let inspectionOrder: [String]

    private let indices: [String: Int]
    private let positions: [Int]
    private let successors: [[Int]]

    init(eventIDs: [String], constraints: [Constraint]) throws {
        let ids = try Self.checkedIDs(eventIDs)
        let indices = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($0.element, $0.offset) })
        var authored: [(offset: Int, edge: Edge)] = []
        var seen = Set<Edge>()
        var invalid: GenerationError?
        for (offset, constraint) in constraints.enumerated() {
            do {
                let edge = try Self.resolve(constraint, at: offset, indices: indices)
                if seen.insert(edge).inserted {
                    authored.append((offset, edge))
                }
            } catch {
                invalid = error
                break
            }
        }

        let successors = Self.adjacency(ids.count, authored[...]).map { $0.sorted() }
        guard let order = Self.topologicalOrder(successors) else {
            throw Self.cycleError(ids: ids, authored: authored)
        }
        if let invalid { throw invalid }

        var positions = Array(repeating: 0, count: ids.count)
        order.enumerated().forEach { positions[$0.element] = $0.offset }
        self.indices = indices
        self.positions = positions
        self.successors = successors
        inspectionOrder = order.map { ids[$0] }
    }

    func relation(_ firstID: String, to secondID: String) -> Relation {
        guard let first = indices[firstID], let second = indices[secondID] else { return .unknown }
        if first == second { return .same }
        if positions[first] < positions[second] {
            return reaches(second, from: first) ? .earlier : .incomparable
        }
        return reaches(first, from: second) ? .later : .incomparable
    }
}

private extension RelativeEventOrder {
    struct Edge: Hashable {
        let first: Int
        let second: Int
    }

    static func adjacency(_ size: Int, _ edges: ArraySlice<(offset: Int, edge: Edge)>) -> [[Int]] {
        edges.reduce(into: Array(repeating: [Int](), count: size)) { result, row in
            result[row.edge.first].append(row.edge.second)
        }
    }

    static func checkedIDs(_ eventIDs: [String]) throws -> [String] {
        var seen = Set<String>()
        try eventIDs.enumerated().forEach { index, id in
            let path = ["eventIDs", String(index)]
            if id.allSatisfy(\.isWhitespace) {
                throw error("invalidEventID", owner: id, path: path, reason: "An event ID must be nonblank.")
            }
            if !seen.insert(id).inserted {
                throw error("duplicateEventID", owner: id, path: path, reason: "This event ID already has a declaration.")
            }
        }
        return eventIDs.sorted()
    }

    static func cycleError(ids: [String], authored: [(offset: Int, edge: Edge)]) -> GenerationError {
        // Only a cyclic input needs the prefix search. Duplicate edges cannot close a cycle.
        var lower = 1
        var upper = authored.count
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            if topologicalOrder(adjacency(ids.count, authored.prefix(middle))) == nil {
                upper = middle
            } else {
                lower = middle + 1
            }
        }
        let closing = authored[lower - 1]
        let previous = adjacency(ids.count, authored.prefix(lower - 1)).map { $0.sorted() }
        let witness = cycleWitness(closing.edge, in: previous).map { String(reflecting: ids[$0]) }
        return error(
            "relativeEventCycle", owner: ids[closing.edge.first], path: ["orders", String(closing.offset)],
            reason: "Strict precedence closes a cycle: \(witness.joined(separator: " → "))."
        )
    }

    static func cycleWitness(_ closing: Edge, in previous: [[Int]]) -> [Int] {
        // Breadth-first traversal of successors in stable ID order gives a deterministic witness.
        var parents = [closing.second: closing.second]
        var queue = [closing.second]
        var offset = 0
        while offset < queue.count && parents[closing.first] == nil {
            let event = queue[offset]
            previous[event].forEach { next in
                if parents[next] == nil {
                    parents[next] = event
                    queue.append(next)
                }
            }
            offset += 1
        }
        var path = [closing.first]
        var current = closing.first
        while current != closing.second, let parent = parents[current] {
            path.append(parent)
            current = parent
        }
        return [closing.first] + path.reversed()
    }

    static func error(_ code: String, owner: String, path: [String], reason: String) -> GenerationError {
        GenerationError(
            code, operation: "validateRelativeEventOrder", ownerID: owner, path: path, reason: reason,
            action: "Correct the indicated declaration or precedence constraint."
        )
    }

    static func resolve(_ constraint: Constraint, at offset: Int, indices: [String: Int]) throws(GenerationError) -> Edge {
        let firstID: String
        let secondID: String
        let before: Bool
        switch constraint {
        case .before(let first, let second): (firstID, secondID, before) = (first, second, true)
        case .after(let first, let second): (firstID, secondID, before) = (first, second, false)
        }
        let path = ["orders", String(offset)]
        guard let first = indices[firstID] else {
            throw error("unknownEventID", owner: firstID, path: path + ["eventID"], reason: "The event ID is absent from the declarations.")
        }
        guard let second = indices[secondID] else {
            throw error("unknownEventID", owner: secondID, path: path + ["anchorID"], reason: "The anchor ID is absent from the declarations.")
        }
        if first == second {
            throw error("selfEventOrder", owner: firstID, path: path, reason: "An event cannot strictly precede or follow itself.")
        }
        return before ? Edge(first: first, second: second) : Edge(first: second, second: first)
    }

    static func topologicalOrder(_ successors: [[Int]]) -> [Int]? {
        var incoming = Array(repeating: 0, count: successors.count)
        successors.forEach { row in row.forEach { incoming[$0] += 1 } }
        var order = incoming.indices.filter { incoming[$0] == 0 }
        var offset = 0
        while offset < order.count {
            let event = order[offset]
            successors[event].forEach { successor in
                incoming[successor] -= 1
                if incoming[successor] == 0 { order.append(successor) }
            }
            offset += 1
        }
        return order.count == successors.count ? order : nil
    }

    func reaches(_ target: Int, from first: Int) -> Bool {
        var seen = Set([first])
        var pending = [first]
        while let event = pending.popLast() {
            for successor in successors[event] {
                if successor == target { return true }
                if positions[successor] < positions[target], seen.insert(successor).inserted {
                    pending.append(successor)
                }
            }
        }
        return false
    }
}
