/// Structural changes within an automatic retry, using the previous live bindings.
struct BranchComparison {
    enum Change: Equatable, Sendable {
        case absent(Role)
        case introduced(Role)
        case splitToTerminal
        case terminalToSplit
        case unchanged(Role)
    }

    struct Difference: Equatable, Sendable {
        let change: Change
        let path: Path
        /// The previous live branch at this path, when the path had a binding.
        let previousID: String?
    }

    typealias Path = [ScopedBranchTrial.Direction]

    enum Role: Equatable, Sendable {
        case split
        case terminal
    }

    private static let maximumDepth = 3
    private static let orderedPaths = paths(under: [])

    /// Includes every route in either selected subtree, in parent-first, left-first order.
    /// The caller supplies the forest root ID, including for a lineage with no branch bindings.
    static func compare(
        previous: BranchTrial.Shape, proposed: BranchTrial.Shape, rootID: String, scope: Path,
        bindings: BranchRouteBindings
    ) throws -> [Difference] {
        if scope.count > maximumDepth {
            throw error("comparisonScopeTooDeep", owner: rootID, path: ["scope", String(maximumDepth)],
                        reason: "An automatic scope can be at most \(maximumDepth) directions deep.")
        }
        let before = try roles(in: previous, field: "previous", rootID: rootID)
        let after = try roles(in: proposed, field: "proposed", rootID: rootID)
        if before[[]] != after[[]] {
            throw error("comparisonRootRoleChanged", owner: rootID, path: ["proposed", "routes", "root"],
                        reason: "An automatic retry preserves the lineage's root role.")
        }
        let previousIDs = try validatedBindings(bindings, for: before, rootID: rootID)
        if before[scope] == nil || after[scope] == nil {
            let missing = before[scope] == nil ? "previous" : "proposed"
            throw error("missingComparisonScope", owner: rootID, path: ["scope"],
                        reason: "The scope \(label(scope)) is absent from the \(missing) shape.")
        }
        if let outside = orderedPaths.first(where: { !$0.starts(with: scope) && before[$0] != after[$0] }) {
            throw error("outOfScopeBranchChange", owner: rootID, path: ["proposed", "routes", label(outside)],
                        reason: "The route \(label(outside)) changed outside the selected scope.")
        }

        return orderedPaths.compactMap { path in
            guard path.starts(with: scope) else { return nil }
            let change: Change
            switch (before[path], after[path]) {
            case (nil, nil): return nil
            case (.some(let role), nil): change = .absent(role)
            case (nil, .some(let role)): change = .introduced(role)
            case (.some(.split), .some(.terminal)): change = .splitToTerminal
            case (.some(.terminal), .some(.split)): change = .terminalToSplit
            case (.some(let role), .some): change = .unchanged(role)
            }
            return Difference(change: change, path: path, previousID: previousIDs[path])
        }
    }
}

private extension BranchComparison {
    static func error(_ code: String, owner: String, path: [String], reason: String) -> GenerationError {
        GenerationError(
            code, operation: "compareBranches", ownerID: owner, path: path, reason: reason,
            action: "Supply a complete prior automatic shape and bindings, and a proposal limited to its scope."
        )
    }

    static func label(_ path: Path) -> String {
        path.isEmpty ? "root" : path.map(\.rawValue).joined()
    }

    static func paths(under prefix: Path) -> [Path] {
        if prefix.count == maximumDepth { return [prefix] }
        return [prefix] + paths(under: prefix + [.left]) + paths(under: prefix + [.right])
    }

    static func roles(in shape: BranchTrial.Shape, field: String, rootID: String) throws -> [Path: Role] {
        var result: [Path: Role] = [:]
        // Check the bound before descending, even if an input was fabricated with extreme depth.
        func visit(_ shape: BranchTrial.Shape, at path: Path) throws {
            switch shape {
            case .terminal:
                result[path] = .terminal
            case .split(let left, let right):
                if path.count == maximumDepth {
                    throw error("invalidComparisonShapeDepth", owner: rootID, path: [field, "routes", label(path)],
                                reason: "The \(field) shape splits at automatic terminal depth \(maximumDepth).")
                }
                result[path] = .split
                try visit(left, at: path + [.left])
                try visit(right, at: path + [.right])
            }
        }
        try visit(shape, at: [])
        return result
    }

    static func validatedBindings(
        _ bindings: BranchRouteBindings, for roles: [Path: Role], rootID: String
    ) throws -> [Path: String] {
        switch bindings.status(of: rootID) {
        case .unbound: break
        case .unknown, .bound:
            throw error("invalidComparisonRoot", owner: rootID, path: ["rootID"],
                        reason: "The supplied root must be a known ID without its own branch route.")
        }

        return try orderedPaths.dropFirst().reduce(into: [Path: String]()) { ids, path in
            let id = bindings.branchID(at: .init(path: path, rootID: rootID))
            switch (roles[path], id) {
            case (.some, .some(let branchID)): ids[path] = branchID
            case (.some, nil):
                throw error("missingComparisonBinding", owner: rootID, path: ["bindings", label(path)],
                            reason: "The previous shape has a route without a live binding.")
            case (nil, .some(let branchID)):
                throw error("unexpectedComparisonBinding", owner: branchID, path: ["bindings", label(path)],
                            reason: "The live binding has no route in the previous shape.")
            case (nil, nil): break
            }
        }
    }
}
