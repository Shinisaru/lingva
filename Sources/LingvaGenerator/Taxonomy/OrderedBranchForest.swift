/// An index over a supplied forest with explicit ownership and child order.
struct OrderedBranchForest: Sendable {
    struct Node: Sendable {
        let childIDs: [String]
        let id: String
        let parentID: String?
        let rootID: String

        init(id: String, parentID: String? = nil, rootID: String, childIDs: [String] = []) {
            self.childIDs = childIDs
            self.id = id
            self.parentID = parentID
            self.rootID = rootID
        }
    }

    /// Preorder including roots. Roots are visited in ascending ID order.
    let depthFirst: [String]
    private let indices: [String: Int]
    private let membership: BranchMembership
    private let nodes: [Node]
    private let subtrees: [Range<Int>]

    init(nodes: [Node]) throws {
        let membership = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        let indices = Dictionary(uniqueKeysWithValues: nodes.indices.map { (nodes[$0].id, $0) })
        let children = try Self.childIndices(in: nodes, indices: indices)
        let roots = membership.roots.compactMap { indices[$0] }
        let order = try Self.buildOrder(for: nodes, children: children, roots: roots)
        depthFirst = order.ids
        self.indices = indices
        self.membership = membership
        self.nodes = nodes
        subtrees = order.subtrees
    }

    /// Immediate parent through the root, or nil for an unknown node.
    func ancestors(of id: String) -> [String]? {
        membership.ancestors(of: id)
    }

    /// Immediate children in supplied order, or nil for an unknown node.
    func children(of id: String) -> [String]? {
        indices[id].map { nodes[$0].childIDs }
    }

    func contains(_ id: String) -> Bool {
        membership.contains(id)
    }

    /// Strict descendants in supplied depth-first order, or nil for an unknown node.
    func descendants(of id: String) -> [String]? {
        guard let index = indices[id] else { return nil }
        let span = subtrees[index]
        return Array(depthFirst[(span.lowerBound + 1)..<span.upperBound])
    }

    func isAncestor(_ possibleAncestor: String, of id: String) -> Bool {
        membership.isAncestor(possibleAncestor, of: id)
    }

    /// Returns nil for a root or an unknown node.
    func parent(of id: String) -> String? {
        membership.parent(of: id)
    }

    /// A root owns itself. Returns nil for an unknown node.
    func root(of id: String) -> String? {
        indices[id].map { nodes[$0].rootID }
    }

    /// Root IDs in ascending order, independent of record order.
    var roots: [String] {
        membership.roots
    }
}

private extension OrderedBranchForest {
    enum Visit {
        case enter(Int, rootID: String)
        case exit(Int, start: Int)
    }

    static func buildOrder(
        for nodes: [Node], children: [[Int]], roots: [Int]
    ) throws -> (ids: [String], subtrees: [Range<Int>]) {
        var ids: [String] = []
        ids.reserveCapacity(nodes.count)
        var subtrees = Array(repeating: 0..<0, count: nodes.count)
        var pending = roots.reversed().map { Visit.enter($0, rootID: nodes[$0].id) }
        while let visit = pending.popLast() {
            switch visit {
            case .enter(let index, let rootID):
                let node = nodes[index]
                if node.rootID != rootID {
                    throw error(
                        "wrongRoot", node: node, index: index, field: ["rootID"],
                        reason: "The parent chain reaches root \(rootID).",
                        action: "Set the owner to the root reached through the parent links."
                    )
                }
                let start = ids.count
                ids.append(node.id)
                pending.append(.exit(index, start: start))
                pending.append(contentsOf: children[index].reversed().lazy.map { Visit.enter($0, rootID: rootID) })
            case .exit(let index, let start):
                // Every subtree is contiguous in the shared preorder.
                subtrees[index] = start..<ids.count
            }
        }
        return (ids, subtrees)
    }

    static func childIndices(in nodes: [Node], indices: [String: Int]) throws -> [[Int]] {
        // After a reciprocal link is confirmed, only that parent can list this child.
        var listed = Array(repeating: false, count: nodes.count)
        let children = try nodes.enumerated().map { index, node in
            try node.childIDs.enumerated().map { position, childID in
                let field = ["childIDs", String(position)]
                guard let child = indices[childID] else {
                    throw error(
                        "unknownChild", node: node, index: index, field: field,
                        reason: "The child ID \(childID) has no node in this forest.",
                        action: "Supply the child node or correct the child ID."
                    )
                }
                if nodes[child].parentID != node.id {
                    throw error(
                        "wrongChildParent", node: node, index: index, field: field,
                        reason: "The child's parent link does not name this node.",
                        action: "Make the child list agree with the parent link."
                    )
                }
                if listed[child] {
                    throw error(
                        "duplicateChild", node: node, index: index, field: field,
                        reason: "This child is already listed under the parent.",
                        action: "List each child exactly once."
                    )
                }
                listed[child] = true
                return child
            }
        }
        try nodes.enumerated().forEach { index, node in
            if !listed[index], let parentID = node.parentID, let parent = indices[parentID] {
                throw error(
                    "missingChild", node: nodes[parent], index: parent, field: ["childIDs"],
                    reason: "Node \(node.id) names this parent but is absent from the child list.",
                    action: "Add the missing child in the intended order."
                )
            }
        }
        return children
    }

    static func error(
        _ code: String, node: Node, index: Int, field: [String], reason: String, action: String
    ) -> GenerationError {
        GenerationError(
            code, operation: "validateOrderedBranchForest", ownerID: node.id, path: ["nodes", String(index)] + field,
            reason: reason, action: action
        )
    }
}
