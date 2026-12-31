/// An index over a supplied forest with at most one parent per node.
struct BranchMembership: Sendable {
    struct Node: Sendable {
        let id: String
        let parentID: String?

        init(id: String, parentID: String? = nil) {
            self.id = id
            self.parentID = parentID
        }
    }

    /// Root IDs in ascending order.
    let roots: [String]
    private let entries: [String: Entry]
    private let preorder: [String]

    init(nodes: [Node]) throws {
        let indices = try Self.indexIDs(in: nodes)
        let parents = try Self.parentIndices(in: nodes, indices: indices)
        try Self.validateCycles(in: nodes, parents: parents)
        let index = Self.buildIndex(for: nodes, parents: parents)
        roots = index.roots
        entries = index.entries
        preorder = index.preorder
    }

    /// The immediate parent through the root, or nil for an unknown node.
    func ancestors(of id: String) -> [String]? {
        guard let entry = entries[id] else { return nil }
        var result: [String] = []
        var next = entry.parentID
        while let parent = next {
            result.append(parent)
            next = entries[parent]?.parentID
        }
        return result
    }

    func contains(_ id: String) -> Bool {
        entries[id] != nil
    }

    /// Strict descendants in depth-first order with siblings sorted by ID.
    /// Returns nil for an unknown node and an empty array for a leaf.
    func descendants(of id: String) -> [String]? {
        guard let span = entries[id]?.subtree else { return nil }
        return Array(preorder[(span.lowerBound + 1)..<span.upperBound])
    }

    /// Tests strict ancestry in constant time after the two ID lookups.
    func isAncestor(_ possibleAncestor: String, of id: String) -> Bool {
        guard let ancestor = entries[possibleAncestor]?.subtree, let position = entries[id]?.subtree.lowerBound else {
            return false
        }
        return position > ancestor.lowerBound && position < ancestor.upperBound
    }

    /// Returns nil for a root or an unknown node.
    func parent(of id: String) -> String? {
        entries[id]?.parentID
    }
}

private extension BranchMembership {
    struct Entry: Sendable {
        let parentID: String?
        let subtree: Range<Int>
    }

    enum Visit {
        case enter(Int)
        case exit(Int, start: Int)
    }

    static func buildIndex(
        for nodes: [Node], parents: [Int?]
    ) -> (roots: [String], entries: [String: Entry], preorder: [String]) {
        var children = [[Int]](repeating: [], count: nodes.count)
        var roots: [Int] = []
        nodes.indices.sorted { nodes[$0].id < nodes[$1].id }.forEach { index in
            if let parent = parents[index] {
                children[parent].append(index)
            } else {
                roots.append(index)
            }
        }

        // Every subtree occupies one contiguous interval. Store a range per node
        // and one shared traversal to avoid keeping all ancestor or descendant paths.
        var entries = [String: Entry](minimumCapacity: nodes.count)
        var preorder: [String] = []
        preorder.reserveCapacity(nodes.count)
        var pending = roots.reversed().map(Visit.enter)
        while let visit = pending.popLast() {
            switch visit {
            case .enter(let index):
                let start = preorder.count
                preorder.append(nodes[index].id)
                pending.append(.exit(index, start: start))
                pending.append(contentsOf: children[index].reversed().lazy.map(Visit.enter))
            case .exit(let index, let start):
                let node = nodes[index]
                entries[node.id] = Entry(parentID: node.parentID, subtree: start..<preorder.count)
            }
        }
        return (roots.map { nodes[$0].id }, entries, preorder)
    }

    static func error(
        _ code: String, node: Node, at index: Int, field: String, reason: String, action: String
    ) -> GenerationError {
        GenerationError(
            code, operation: "validateBranchMembership", ownerID: node.id, path: ["nodes", String(index), field],
            reason: reason, action: action
        )
    }

    static func indexIDs(in nodes: [Node]) throws -> [String: Int] {
        try nodes.enumerated().reduce(into: [String: Int](minimumCapacity: nodes.count)) { indices, record in
            let (index, node) = record
            if let first = indices.updateValue(index, forKey: node.id) {
                throw error(
                    "duplicateNodeID", node: node, at: index, field: "id",
                    reason: "This identifier was already declared at nodes/\(first)/id.",
                    action: "Use a distinct stable ID for each node."
                )
            }
        }
    }

    static func parentIndices(in nodes: [Node], indices: [String: Int]) throws -> [Int?] {
        try nodes.enumerated().map { index, node in
            guard let parentID = node.parentID else { return nil }
            if parentID == node.id {
                throw error(
                    "selfParent", node: node, at: index, field: "parentID",
                    reason: "A node cannot be its own parent.", action: "Supply a different parent ID or omit it for a root."
                )
            }
            guard let parent = indices[parentID] else {
                throw error(
                    "missingParent", node: node, at: index, field: "parentID",
                    reason: "The parent ID \(parentID) has no node in this forest.",
                    action: "Supply the parent node or correct the parent ID."
                )
            }
            return parent
        }
    }

    static func validateCycles(in nodes: [Node], parents: [Int?]) throws {
        // A node visited by an earlier walk has already been checked. A node
        // visited twice in the current walk identifies an edge inside a cycle.
        var visitedBy = [Int?](repeating: nil, count: nodes.count)
        try nodes.indices.forEach { start in
            var next: Int? = start
            while let index = next {
                if let previous = visitedBy[index] {
                    if previous == start {
                        throw error(
                            "branchCycle", node: nodes[index], at: index, field: "parentID",
                            reason: "This parent link belongs to a cycle.",
                            action: "Revise a parent link in the cycle so the branch leads to a root."
                        )
                    }
                    break
                }
                visitedBy[index] = start
                next = parents[index]
            }
        }
    }
}
