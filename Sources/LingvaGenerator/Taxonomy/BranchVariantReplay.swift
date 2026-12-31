/// A provisional replay of the effective draw variants in a supplied automatic snapshot.
struct BranchVariantReplay: Equatable, Sendable {
    struct Draw: Equatable, Sendable {
        let request: BranchTrial.Request
        let value: UInt64
        let variant: UInt64
    }

    struct Snapshot: Equatable, Sendable {
        let rootVariant: UInt64
        let shape: BranchTrial.Shape
        let splitRate: BranchTrial.SplitRate
        let variants: [BranchTrial.Route: UInt64]

        init(
            shape: BranchTrial.Shape, splitRate: BranchTrial.SplitRate = .oneQuarter, rootVariant: UInt64,
            variants: [BranchTrial.Route: UInt64]
        ) {
            self.rootVariant = rootVariant
            self.shape = shape
            self.splitRate = splitRate
            self.variants = variants
        }
    }

    /// The actual draws in scope, in trial traversal order.
    let draws: [Draw]
    let proposed: Snapshot
    /// The prior variants of decision routes absent from the proposed shape.
    let retiredVariants: [BranchTrial.Route: UInt64]
    let trial: ScopedBranchTrial

    static func run(
        in prior: Snapshot, at scope: [ScopedBranchTrial.Direction], seed: UInt64, birth: LineageHistory.Birth,
        variation: Variation = .current, draw: ((UInt64, BranchTrial.Request) throws -> UInt64)? = nil
    ) throws -> Self {
        try variation.validate()
        try validate(prior)
        let rootStream = try BranchDrawStream(seed: seed, birth: birth, variant: prior.rootVariant)
        let draw = draw ?? { variant, request in
            if variant == prior.rootVariant {
                return try rootStream.draw(request)
            }
            return try BranchDrawStream(seed: seed, birth: birth, variant: variant).draw(request)
        }

        var draws: [Draw] = []
        let trial = try ScopedBranchTrial.run(in: prior.shape, at: scope, splitRate: prior.splitRate) { request in
            let variant = effectiveVariant(for: request.route, in: prior, variation: variation)
            let value = try draw(variant, request)
            draws.append(Draw(request: request, value: value, variant: variant))
            return value
        }

        let prefix = scope.map(\.rawValue).joined()
        // The helper forwards every proposed decision in scope and keeps the rest of the prior shape.
        let outside = prior.variants.filter { !$0.key.rawValue.hasPrefix(prefix) }
        let live = draws.reduce(into: outside) { $0[$1.request.route] = $1.variant }
        let proposed = Snapshot(shape: trial.shape, splitRate: prior.splitRate, rootVariant: prior.rootVariant, variants: live)
        return Self(
            draws: draws, proposed: proposed, retiredVariants: prior.variants.filter { live[$0.key] == nil }, trial: trial
        )
    }
}

private extension BranchVariantReplay {
    static func activeRoutes(in shape: BranchTrial.Shape, at path: String = "") throws -> [BranchTrial.Route] {
        let current = BranchTrial.Route(rawValue: path).map { [$0] } ?? []
        switch shape {
        case .terminal:
            return current
        case .split(let left, let right):
            if path.count == 3 {
                throw error(
                    "invalidVariantShapeDepth", path: ["prior", "shape", path],
                    reason: "An automatic shape cannot split at depth three."
                )
            }
            return try current + activeRoutes(in: left, at: path + "L") + activeRoutes(in: right, at: path + "R")
        }
    }

    static func effectiveVariant(for route: BranchTrial.Route, in prior: Snapshot, variation: Variation) -> UInt64 {
        switch variation {
        case .alternative(let variant):
            return variant
        case .current:
            if let variant = prior.variants[route] {
                return variant
            }
            // Only depth-two decisions can have a decision ancestor in the bounded trial.
            let prefix = String(route.rawValue.dropLast())
            if let parent = BranchTrial.Route(rawValue: prefix), let inherited = prior.variants[parent] {
                return inherited
            }
            return prior.rootVariant
        }
    }

    static func error(_ code: String, path: [String], reason: String) -> GenerationError {
        GenerationError(
            code, operation: "replayBranchVariant", path: path, reason: reason,
            action: "Supply a bounded automatic shape with one prior variant per active decision."
        )
    }

    static func validate(_ prior: Snapshot) throws {
        let active = try activeRoutes(in: prior.shape)
        if let missing = active.first(where: { prior.variants[$0] == nil }) {
            throw error(
                "missingBranchVariant", path: ["prior", "variants", missing.rawValue],
                reason: "This decision is active in the prior shape and needs its recorded effective variant."
            )
        }
        let routes = Set(active)
        if let extra = prior.variants.keys.filter({ !routes.contains($0) }).min(by: { $0.rawValue < $1.rawValue }) {
            throw error(
                "unexpectedBranchVariant", path: ["prior", "variants", extra.rawValue],
                reason: "This decision is inactive in the prior shape."
            )
        }
    }
}
