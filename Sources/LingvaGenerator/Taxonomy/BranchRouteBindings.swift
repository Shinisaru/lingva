/// A reversible index of supplied live automatic routes in a validated forest.
struct BranchRouteBindings: Sendable {
    struct Binding: Equatable, Sendable {
        let branchID: String
        let route: Route
    }

    struct Route: Hashable, Sendable {
        let path: [ScopedBranchTrial.Direction]
        let rootID: String
    }

    enum Status: Equatable, Sendable {
        case bound(Route)
        case unbound
        case unknown
    }

    // The automatic trial ends at depth three, even when the forest contains deeper authored branches.
    private static let maximumDepth = 3

    private let idsByRoute: [Route: String]
    private let membership: BranchMembership
    private let routesByID: [String: Route]

    init(membership: BranchMembership, bindings: [Binding]) throws {
        var idsByRoute = [Route: String](minimumCapacity: bindings.count)
        var routesByID = [String: Route](minimumCapacity: bindings.count)
        try bindings.enumerated().forEach { index, binding in
            try Self.validate(binding, at: index, in: membership)
            if idsByRoute.updateValue(binding.branchID, forKey: binding.route) != nil {
                throw Self.error(
                    "duplicateBranchRoute", binding, at: index, field: ["route"],
                    reason: "This root and path already have a live binding.",
                    action: "Supply one branch ID for this route."
                )
            }
            if routesByID.updateValue(binding.route, forKey: binding.branchID) != nil {
                throw Self.error(
                    "duplicateRouteBranchID", binding, at: index, field: ["branchID"],
                    reason: "This branch ID already has a live route.",
                    action: "Supply at most one route for this branch ID."
                )
            }
        }

        // Check prefixes against the complete index, including bindings declared after their children.
        try bindings.enumerated().forEach { index, binding in
            let route = binding.route
            let parentID: String
            if route.path.count == 1 {
                parentID = route.rootID
            } else {
                let prefix = Route(path: Array(route.path.dropLast()), rootID: route.rootID)
                guard let prefixID = idsByRoute[prefix] else {
                    throw Self.error(
                        "missingRoutePrefix", binding, at: index, field: ["route", "path"],
                        reason: "The direct route prefix has no live binding under this root.",
                        action: "Supply the immediate parent's live binding at the direct prefix."
                    )
                }
                parentID = prefixID
            }
            if membership.parent(of: binding.branchID) != parentID {
                throw Self.error(
                    "routeParentMismatch", binding, at: index, field: ["branchID"],
                    reason: "This route requires \(parentID) as the branch's immediate parent.",
                    action: "Supply the branch ID belonging to the route's immediate parent."
                )
            }
        }

        self.idsByRoute = idsByRoute
        self.membership = membership
        self.routesByID = routesByID
    }

    func branchID(at route: Route) -> String? {
        idsByRoute[route]
    }

    func status(of id: String) -> Status {
        if let route = routesByID[id] {
            return .bound(route)
        }
        return membership.contains(id) ? .unbound : .unknown
    }
}

private extension BranchRouteBindings {
    static func error(
        _ code: String, _ binding: Binding, at index: Int, field: [String], reason: String, action: String
    ) -> GenerationError {
        GenerationError(
            code, operation: "validateBranchRouteBindings", ownerID: binding.branchID,
            path: ["bindings", String(index)] + field, reason: reason, action: action
        )
    }

    static func validate(_ binding: Binding, at index: Int, in membership: BranchMembership) throws {
        let route = binding.route
        if !(1...maximumDepth).contains(route.path.count) {
            throw error(
                "invalidBranchRouteDepth", binding, at: index, field: ["route", "path"],
                reason: "Automatic branch routes contain one to \(maximumDepth) directions.",
                action: "Supply a path to a branch within the bounded trial."
            )
        }
        if !membership.contains(route.rootID) {
            throw error(
                "missingRouteRoot", binding, at: index, field: ["route", "rootID"],
                reason: "The route root ID is absent from the forest.",
                action: "Supply an existing forest root ID."
            )
        }
        if membership.parent(of: route.rootID) != nil {
            throw error(
                "routeAnchorIsNotRoot", binding, at: index, field: ["route", "rootID"],
                reason: "The route root ID belongs to a nonroot node.",
                action: "Use the forest root as the route anchor."
            )
        }
        if !membership.contains(binding.branchID) {
            throw error(
                "missingRouteBranch", binding, at: index, field: ["branchID"],
                reason: "The bound branch ID is absent from the forest.",
                action: "Supply the live ID of an existing branch."
            )
        }
        if membership.parent(of: binding.branchID) == nil {
            throw error(
                "boundBranchIsRoot", binding, at: index, field: ["branchID"],
                reason: "A nonempty route must identify a nonroot branch.",
                action: "Supply the branch ID at the end of the route."
            )
        }
    }
}
