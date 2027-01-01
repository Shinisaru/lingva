/// Expands selected terminal varieties in a seeded automatic branch projection.
struct SubdivisionExpansion {
    /// The scope and slot identify the local group. Position identifies a terminal within that group.
    struct Address: Equatable, Sendable {
        let position: Int
        let scopeID: String
        let slot: DialectSubdivision.Slot
    }

    /// The bindings retain local group membership independently of descent.
    let bindings: [SeededMapPreview.TerminalBinding]
    let descent: OrderedBranchForest
    /// Preorder within each root, in the original branch projection's root order.
    let nodes: [OrderedBranchForest.Node]
    let subdivision: SeededSubdivisionPreview

    /// Reserve unavailable IDs outside the source projection, including previously allocated or retired IDs.
    /// Allocation starts after all scopes have planned successfully. Requests follow scope, unit and position
    /// order. A failure returns no expansion, but does not roll back effects of earlier callback invocations.
    static func make(
        in branches: SeededBranchPreview, scopes: [SeededSubdivisionPreview.Scope], reservedIDs: Set<String>,
        allocateID: (Address) throws -> String
    ) throws -> Self {
        let subdivision = try SeededSubdivisionPreview.make(in: branches, scopes: scopes)
        let original = branches.automatic.nodes
        let priorIDs = Set(original.map(\.id))
        var newIDs = Set<String>()
        var childrenByScope: [String: [OrderedBranchForest.Node]] = [:]
        let bindings = try subdivision.scopes.enumerated().map { scopeIndex, scope in
            let id = scope.profile.scopeID
            let plan = scope.profile.plan
            if plan.reusesExistingVariety {
                return SeededMapPreview.TerminalBinding(scopeID: id, terminals: [.init(id: id, position: 0, slot: .initial)])
            }

            let terminals = try plan.units.enumerated().reduce(into: [SubdivisionMap.Terminal]()) { result, unit in
                try (0..<unit.element.terminalCount).forEach { position in
                    let address = Address(position: position, scopeID: id, slot: unit.element.slot)
                    let terminalID = try allocateID(address)
                    try check(terminalID, scope: scopeIndex, unit: unit.offset, address: address,
                              priorIDs: priorIDs, reservedIDs: reservedIDs, newIDs: &newIDs)
                    result.append(.init(id: terminalID, position: position, slot: address.slot))
                }
            }
            childrenByScope[id] = terminals.map { .init(id: $0.id, parentID: id, rootID: scope.rootID.rawValue) }
            return SeededMapPreview.TerminalBinding(scopeID: id, terminals: terminals)
        }
        let nodes = original.flatMap { node in
            guard let children = childrenByScope[node.id] else { return [node] }
            let parent = OrderedBranchForest.Node(
                id: node.id, parentID: node.parentID, rootID: node.rootID, childIDs: children.map(\.id)
            )
            return [parent] + children
        }
        let descent = childrenByScope.isEmpty ? branches.automatic.forest : try OrderedBranchForest(nodes: nodes)
        return Self(bindings: bindings, descent: descent, nodes: nodes, subdivision: subdivision)
    }
}

private extension SubdivisionExpansion {
    static func check(
        _ id: String, scope: Int, unit: Int, address: Address, priorIDs: Set<String>, reservedIDs: Set<String>,
        newIDs: inout Set<String>
    ) throws {
        let path = ["scopes", String(scope), "plan", "units", String(unit), "terminals", String(address.position), "id"]
        if id.allSatisfy(\.isWhitespace) {
            throw error("invalidSubdivisionExpansionID", owner: address.scopeID, path: path,
                        reason: "A provisional terminal ID must be nonblank.")
        }
        if priorIDs.contains(id) {
            throw error("priorSubdivisionExpansionID", owner: address.scopeID, path: path,
                        reason: "The ID is already present in the branch projection.")
        }
        if reservedIDs.contains(id) {
            throw error("reservedSubdivisionExpansionID", owner: address.scopeID, path: path,
                        reason: "The caller reserved this ID outside the branch projection.")
        }
        if !newIDs.insert(id).inserted {
            throw error("duplicateSubdivisionExpansionID", owner: address.scopeID, path: path,
                        reason: "Another terminal in this expansion already received this ID.")
        }
    }

    static func error(_ code: String, owner: String, path: [String], reason: String) -> GenerationError {
        GenerationError(code, operation: "expandSubdivision", ownerID: owner, path: path, reason: reason,
                        action: "Supply a fresh provisional ID for this scope, slot and position.")
    }
}
