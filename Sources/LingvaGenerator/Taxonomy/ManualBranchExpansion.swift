/// A checked additive preview for a supplied ordered forest.
struct ManualBranchExpansion: Sendable {
    struct Addition: Sendable {
        let childIDs: [String]
        let id: String
        let parentID: String
        let rootID: String

        init(id: String, parentID: String, rootID: String, childIDs: [String] = []) {
            self.childIDs = childIDs
            self.id = id
            self.parentID = parentID
            self.rootID = rootID
        }
    }

    /// The full desired child list of an eligible existing parent.
    struct ChildOrder: Sendable {
        let childIDs: [String]
        let parentID: String

        init(parentID: String, childIDs: [String]) {
            self.childIDs = childIDs
            self.parentID = parentID
        }
    }

    /// Newly added IDs in the resulting forest's preorder.
    let addedIDs: [String]
    /// Existing parents with changed child lists, in the resulting forest's preorder.
    let affectedParentIDs: [String]
    let bindings: BranchRouteBindings
    let forest: OrderedBranchForest
    let nodes: [OrderedBranchForest.Node]

    private init(
        addedIDs: [String], affectedParentIDs: [String], bindings: BranchRouteBindings,
        forest: OrderedBranchForest, nodes: [OrderedBranchForest.Node]
    ) {
        self.addedIDs = addedIDs
        self.affectedParentIDs = affectedParentIDs
        self.bindings = bindings
        self.forest = forest
        self.nodes = nodes
    }

    static func preview(
        existingNodes: [OrderedBranchForest.Node], bindings: [BranchRouteBindings.Binding],
        eligibleParentIDs: Set<String>, reservedIDs: Set<String> = [], additions: [Addition], childOrders: [ChildOrder]
    ) throws -> Self {
        // Validate the baseline on its own so additions cannot repair a missing
        // baseline link or satisfy a binding that never belonged to the old forest.
        _ = try OrderedBranchForest(nodes: existingNodes)
        _ = try checkedBindings(bindings, in: existingNodes)
        let existing = Dictionary(uniqueKeysWithValues: existingNodes.map { ($0.id, $0) })
        let added = try additionIDs(additions, existing: existing, reservedIDs: reservedIDs)
        let orders = try checkedOrders(childOrders, existing: existing, eligibleParentIDs: eligibleParentIDs)
        try validateParents(of: additions, existing: existing, added: added, eligibleParentIDs: eligibleParentIDs, orders: orders)

        let merged = existingNodes.map { node in
            guard let order = orders[node.id] else { return node }
            return OrderedBranchForest.Node(
                id: node.id, parentID: node.parentID, rootID: node.rootID, childIDs: order.childIDs
            )
        } + additions.map { addition in
            OrderedBranchForest.Node(
                id: addition.id, parentID: addition.parentID, rootID: addition.rootID, childIDs: addition.childIDs
            )
        }
        let forest = try checkedForest(merged, existingCount: existingNodes.count, orders: orders)
        let expandedBindings = try checkedBindings(bindings, in: merged)
        let nodesByID = Dictionary(uniqueKeysWithValues: merged.map { ($0.id, $0) })
        return Self(
            addedIDs: forest.depthFirst.filter { added.contains($0) },
            affectedParentIDs: forest.depthFirst.filter { id in
                guard let order = orders[id], let original = existing[id] else { return false }
                return order.childIDs != original.childIDs
            },
            bindings: expandedBindings, forest: forest, nodes: forest.depthFirst.compactMap { nodesByID[$0] }
        )
    }
}

private extension ManualBranchExpansion {
    struct IndexedOrder {
        let childIDs: [String]
        let index: Int
    }

    struct ProvisionalBranchIDDomain {}

    static func additionIDs(
        _ additions: [Addition], existing: [String: OrderedBranchForest.Node], reservedIDs: Set<String>
    ) throws -> Set<String> {
        try additions.enumerated().reduce(into: Set<String>(minimumCapacity: additions.count)) { ids, record in
            let (index, addition) = record
            let path = ["additions", String(index), "id"]
            if (try? GenerationIdentifier<ProvisionalBranchIDDomain>(rawValue: addition.id)) == nil {
                throw error(
                    "invalidManualBranchID", owner: addition.id, path: path,
                    reason: "Use 1–256 ASCII letters, digits, hyphens, underscores, periods or colons."
                )
            }
            if existing[addition.id] != nil || !ids.insert(addition.id).inserted {
                throw error(
                    "duplicateManualBranchID", owner: addition.id, path: path,
                    reason: "This identifier already names an existing or proposed node."
                )
            }
            if reservedIDs.contains(addition.id) {
                throw error(
                    "reservedManualBranchID", owner: addition.id, path: path,
                    reason: "This identifier is reserved outside the supplied live forest."
                )
            }
        }
    }

    static func changedChildOrder(owner: String, path: [String]) -> GenerationError {
        error(
            "existingManualChildOrderChanged", owner: owner, path: path + ["childIDs"],
            reason: "Keep every existing child once and in its original relative order."
        )
    }

    static func checkedBindings(
        _ bindings: [BranchRouteBindings.Binding], in nodes: [OrderedBranchForest.Node]
    ) throws -> BranchRouteBindings {
        let membership = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        return try BranchRouteBindings(membership: membership, bindings: bindings)
    }

    static func checkedForest(
        _ nodes: [OrderedBranchForest.Node], existingCount: Int, orders: [String: IndexedOrder]
    ) throws -> OrderedBranchForest {
        do {
            return try OrderedBranchForest(nodes: nodes)
        } catch let failure as GenerationError {
            // Recover the caller's record address from the combined forest index.
            let path = failure.path
            guard path.count >= 3, path[0] == "nodes", let index = Int(path[1]), nodes.indices.contains(index) else {
                throw failure
            }
            let prefix: [String]
            if index >= existingCount {
                prefix = ["additions", String(index - existingCount)]
            } else if path[2] == "childIDs", let order = orders[nodes[index].id] {
                prefix = ["childOrders", String(order.index)]
            } else {
                throw failure
            }
            throw GenerationError(
                failure.code, category: failure.category, operation: failure.operation, ownerID: failure.ownerID,
                path: prefix + path.dropFirst(2), reason: failure.reason, action: failure.action
            )
        }
    }

    static func checkedOrders(
        _ orders: [ChildOrder], existing: [String: OrderedBranchForest.Node], eligibleParentIDs: Set<String>
    ) throws -> [String: IndexedOrder] {
        try orders.enumerated().reduce(into: [String: IndexedOrder](minimumCapacity: orders.count)) { checked, record in
            let (index, order) = record
            let path = ["childOrders", String(index)]
            let id = order.parentID
            guard let parent = existing[id] else {
                throw error(
                    "unknownManualOrderParent", owner: id, path: path + ["parentID"],
                    reason: "Supply an existing parent here. New parents carry their order on the addition."
                )
            }
            if !eligibleParentIDs.contains(id) {
                throw error(
                    "ineligibleManualParent", owner: id, path: path + ["parentID"],
                    reason: "This existing parent is outside the supplied expansion scope."
                )
            }
            if checked[id] != nil {
                throw error(
                    "duplicateManualChildOrder", owner: id, path: path + ["parentID"],
                    reason: "Supply one desired child list per existing parent."
                )
            }

            var remaining = parent.childIDs.makeIterator()
            let childIDs = try order.childIDs.enumerated().map { position, childID in
                guard let child = existing[childID] else { return childID }
                if child.parentID != id {
                    throw error(
                        "foreignManualChild", owner: id, path: path + ["childIDs", String(position)],
                        reason: "Existing child \(childID) belongs elsewhere in the forest."
                    )
                }
                guard let original = remaining.next(), original == childID else {
                    throw changedChildOrder(owner: id, path: path)
                }
                return original
            }
            if remaining.next() != nil {
                throw changedChildOrder(owner: id, path: path)
            }
            checked[id] = IndexedOrder(childIDs: childIDs, index: index)
        }
    }

    static func error(_ code: String, owner: String, path: [String], reason: String) -> GenerationError {
        GenerationError(
            code, operation: "manualBranchExpansion", ownerID: owner, path: path, reason: reason,
            action: "Correct the indicated manual expansion record."
        )
    }

    static func validateParents(
        of additions: [Addition], existing: [String: OrderedBranchForest.Node], added: Set<String>,
        eligibleParentIDs: Set<String>, orders: [String: IndexedOrder]
    ) throws {
        try additions.enumerated().forEach { index, addition in
            let parent = addition.parentID
            let path = ["additions", String(index), "parentID"]
            if existing[parent] != nil {
                if !eligibleParentIDs.contains(parent) {
                    throw error(
                        "ineligibleManualParent", owner: addition.id, path: path,
                        reason: "Parent \(parent) is outside the supplied expansion scope."
                    )
                }
                if orders[parent] == nil {
                    throw error(
                        "missingManualChildOrder", owner: addition.id, path: path,
                        reason: "Supply a child order for existing parent \(parent) to place this child."
                    )
                }
            } else if !added.contains(parent) {
                throw error(
                    "missingManualParent", owner: addition.id, path: path,
                    reason: "Parent \(parent) is absent from both the forest and the proposed additions."
                )
            }
        }
    }
}
