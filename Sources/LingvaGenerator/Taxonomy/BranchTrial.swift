/// The bounded Step 2 branching trial under a caller-supplied draw function.
struct BranchTrial: Equatable, Sendable {
    struct Request: Equatable, Sendable {
        let bound: UInt64
        let route: Route
    }

    /// The six possible split decisions, measured from the depth-zero root.
    enum Route: String, Hashable, Sendable {
        case left = "L"
        case leftLeft = "LL"
        case leftRight = "LR"
        case right = "R"
        case rightLeft = "RL"
        case rightRight = "RR"
    }

    indirect enum Shape: Equatable, Sendable {
        case split(left: Shape, right: Shape)
        case terminal
    }

    /// The denominator for a split probability of one over this value.
    enum SplitRate: UInt64, Sendable {
        case oneEighth = 8
        case oneHalf = 2
        case oneQuarter = 4
    }

    /// The requests actually made, in left-first depth-first order.
    let activeRequests: [Request]
    let shape: Shape

    private init(activeRequests: [Request], shape: Shape) {
        self.activeRequests = activeRequests
        self.shape = shape
    }

    /// A draw of zero splits an active branch. Every other in-range draw stops it.
    static func run(
        kind: LineageKind,
        splitRate: SplitRate = .oneQuarter,
        draw: (Request) throws -> UInt64
    ) throws -> Self {
        if kind == .isolate {
            return Self(activeRequests: [], shape: .terminal)
        }

        // Two children are obligatory. Only the children and their children may split.
        var requests: [Request] = []
        let bound = splitRate.rawValue
        let left = try expand(.left, bound: bound, requests: &requests, draw: draw)
        let right = try expand(.right, bound: bound, requests: &requests, draw: draw)
        return Self(activeRequests: requests, shape: .split(left: left, right: right))
    }
}

private extension BranchTrial {
    static func childRoutes(of route: Route) -> (left: Route, right: Route)? {
        switch route {
        case .left: (.leftLeft, .leftRight)
        case .right: (.rightLeft, .rightRight)
        case .leftLeft, .leftRight, .rightLeft, .rightRight: nil
        }
    }

    static func expand(
        _ route: Route,
        bound: UInt64,
        requests: inout [Request],
        draw: (Request) throws -> UInt64
    ) throws -> Shape {
        let request = Request(bound: bound, route: route)
        requests.append(request)
        let value = try draw(request)
        if value >= bound {
            throw GenerationError(
                "invalidBranchDraw", category: .failure, operation: "branchTrial", path: ["routes", route.rawValue],
                reason: "The draw value \(value) is outside the requested bound \(bound).",
                action: "Supply an unsigned draw below the requested bound."
            )
        }
        guard value == 0 else { return .terminal }
        guard let routes = childRoutes(of: route) else {
            return .split(left: .terminal, right: .terminal)
        }

        let left = try expand(routes.left, bound: bound, requests: &requests, draw: draw)
        let right = try expand(routes.right, bound: bound, requests: &requests, draw: draw)
        return .split(left: left, right: right)
    }
}
