/// Exact structural reads for retrying the same selected ID and automatic route.
struct BranchRetryDependencies: Equatable, Sendable {
    struct ChildList: Equatable, Sendable {
        /// Nil means the parent is absent. An empty list belongs to a present node.
        let childIDs: [String]?
        let parentID: String
    }

    struct Node: Equatable, Sendable {
        let childIDs: [String]
        let id: String
        let parentID: String?
        let role: BranchRoles.Role
        let route: BranchRouteBindings.Route?
    }

    enum Root: Equatable, Sendable {
        case absent
        case nonroot(parentID: String)
        case present(LineageKind)
    }

    enum Route: Equatable, Sendable {
        case bound(String)
        case unoccupied
        case unused
    }

    enum Selected: Equatable, Sendable {
        case absent
        /// Ancestry starts at the immediate parent. The subtree includes the selected node in preorder.
        case present(ancestry: [String], subtree: [Node])
    }

    enum Selection: Equatable, Sendable {
        case branch(id: String, route: BranchRouteBindings.Route)
        case root(id: String)

        init(preview: BranchRetryPreview) {
            self = preview.scope.isEmpty
                ? .root(id: preview.selectedID)
                : .branch(id: preview.selectedID, route: .init(path: preview.scope, rootID: preview.rootID))
        }
    }

    /// The role evidence and the bindings are checked against the same ordered forest.
    struct Snapshot: Sendable {
        let roles: BranchRoles
        fileprivate let bindings: BranchRouteBindings

        init(roles: BranchRoles, bindings: [BranchRouteBindings.Binding]) throws {
            let membership = try BranchMembership(nodes: roles.forest.depthFirst.map { id in
                .init(id: id, parentID: roles.forest.parent(of: id))
            })
            self.bindings = try BranchRouteBindings(membership: membership, bindings: bindings)
            self.roles = roles
        }
    }

    let childLists: [ChildList]
    let root: Root
    let route: Route
    let selected: Selected
    let selection: Selection

    /// A node's ancestry reads its parent links. A caller that also read an
    /// ancestor's ordered children must explicitly record that child list.
    init(selection: Selection, snapshot: Snapshot, readingChildListsOf parents: Set<String> = []) {
        let rootID: String
        let selectedID: String
        switch selection {
        case .branch(let id, let route):
            rootID = route.rootID
            selectedID = id
            self.route = snapshot.bindings.branchID(at: route).map(Route.bound) ?? .unoccupied
        case .root(let id):
            rootID = id
            selectedID = id
            route = .unused
        }

        let forest = snapshot.roles.forest
        if let kind = snapshot.roles.rootKind(of: rootID) {
            root = .present(kind)
        } else if let parentID = forest.parent(of: rootID) {
            root = .nonroot(parentID: parentID)
        } else {
            root = .absent
        }

        childLists = parents.sorted().map { id in ChildList(childIDs: forest.children(of: id), parentID: id) }
        selected = Self.readSelected(selectedID, in: snapshot)
        self.selection = selection
    }

    /// Compare this value to the returned reads to check the two endpoints.
    /// A change reverted between snapshots needs a version or event record.
    /// Birth and draw settings, labels, protection, historical and completeness
    /// evidence, and downstream references need separate reads when used.
    func rechecked(in snapshot: Snapshot) -> Self {
        Self(selection: selection, snapshot: snapshot, readingChildListsOf: Set(childLists.map(\.parentID)))
    }
}

private extension BranchRetryDependencies {
    static func readSelected(_ id: String, in snapshot: Snapshot) -> Selected {
        let forest = snapshot.roles.forest
        guard let ancestry = forest.ancestors(of: id), let descendants = forest.descendants(of: id) else {
            return .absent
        }
        let subtree = ([id] + descendants).map { nodeID in
            let route: BranchRouteBindings.Route?
            switch snapshot.bindings.status(of: nodeID) {
            case .bound(let binding): route = binding
            case .unbound, .unknown: route = nil
            }
            // Both lookups are total on the known IDs of the validated forest and role index.
            return Node(
                childIDs: forest.children(of: nodeID)!, id: nodeID, parentID: forest.parent(of: nodeID),
                role: snapshot.roles.evidence(for: nodeID)!.role, route: route
            )
        }
        return .present(ancestry: ancestry, subtree: subtree)
    }
}
