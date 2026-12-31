/// Resamples a reachable subtree of an existing automatic branching trial.
struct ScopedBranchTrial: Equatable, Sendable {
    enum Direction: String, Sendable {
        case left = "L"
        case right = "R"
    }

    /// Only the requests forwarded to the caller, in trial traversal order.
    let activeRequests: [BranchTrial.Request]
    let scopedShape: BranchTrial.Shape
    let shape: BranchTrial.Shape

    private static let terminalDepth = 3

    /// An empty path selects the lineage root, including the terminal isolate root.
    static func run(
        in shape: BranchTrial.Shape,
        at path: [Direction],
        splitRate: BranchTrial.SplitRate = .oneQuarter,
        draw: (BranchTrial.Request) throws -> UInt64
    ) throws -> Self {
        let previous = try locate(path, in: shape)
        if path.count == terminalDepth {
            return Self(activeRequests: [], scopedShape: previous.selected, shape: shape)
        }

        let scope = path.map(\.rawValue).joined()
        var forwarded: [BranchTrial.Request] = []
        let trial = try BranchTrial.run(kind: shape == .terminal ? .isolate : .family, splitRate: splitRate) { request in
            let route = request.route.rawValue
            if route.hasPrefix(scope) {
                forwarded.append(request)
                return try draw(request)
            }
            // Reach the selected subtree by opening its ancestors and stopping disjoint routes.
            return scope.hasPrefix(route) ? 0 : 1
        }

        let replacement = try locate(path, in: trial.shape).selected
        let updated = previous.ancestors.reversed().reduce(replacement) { selected, ancestor in
            switch ancestor.direction {
            case .left: .split(left: selected, right: ancestor.sibling)
            case .right: .split(left: ancestor.sibling, right: selected)
            }
        }
        return Self(activeRequests: forwarded, scopedShape: replacement, shape: updated)
    }
}

private extension ScopedBranchTrial {
    struct Ancestor {
        let direction: Direction
        let sibling: BranchTrial.Shape
    }

    static func locate(_ path: [Direction], in shape: BranchTrial.Shape) throws -> (
        ancestors: [Ancestor], selected: BranchTrial.Shape
    ) {
        var selected = shape
        let ancestors = try path.enumerated().map { index, direction in
            if index >= terminalDepth {
                throw GenerationError(
                    "branchScopeTooDeep", operation: "scopedBranchTrial", path: ["path", String(index)],
                    reason: "Automatic branching ends at depth \(terminalDepth).",
                    action: "Select a path within the automatic trial."
                )
            }
            switch selected {
            case .terminal:
                throw GenerationError(
                    "missingBranchScope", operation: "scopedBranchTrial", path: ["path", String(index)],
                    reason: "The path continues past a terminal node in the supplied shape.",
                    action: "Select an existing path in the supplied shape."
                )
            case .split(let left, let right):
                switch direction {
                case .left:
                    selected = left
                    return Ancestor(direction: direction, sibling: right)
                case .right:
                    selected = right
                    return Ancestor(direction: direction, sibling: left)
                }
            }
        }
        return (ancestors, selected)
    }
}
