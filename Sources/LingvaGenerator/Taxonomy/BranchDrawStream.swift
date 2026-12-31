import CryptoKit

/// Provisional random-access draws for testing Step 2 replay on supplied birth coordinates.
struct BranchDrawStream: Sendable {
    private static let domain = Array("Lingva|rng1|taxonomy.branches|".utf8)

    private let candidate: @Sendable (BranchTrial.Request, UInt64) -> UInt64

    init(
        seed: UInt64, birth: LineageHistory.Birth, variant: UInt64,
        candidate: (@Sendable (BranchTrial.Request, UInt64) -> UInt64)? = nil
    ) throws {
        if birth.sourceOrdinal == 0 {
            throw GenerationError.invalid("sourceOrdinal", "A source birth ordinal must be positive.")
        }
        if birth.birthSlot == 0 {
            throw GenerationError.invalid("birthSlot", "A lineage birth slot must be positive.")
        }
        if birth.occurrence == 0 {
            throw GenerationError.invalid("occurrence", "A lineage birth occurrence must be positive.")
        }
        self.candidate = candidate ?? { request, attempt in
            Self.digestCandidate(seed: seed, birth: birth, variant: variant, route: request.route, attempt: attempt)
        }
    }

    func draw(_ request: BranchTrial.Request) throws -> UInt64 {
        if request.bound == 0 {
            throw GenerationError.invalid("bound", "A draw bound must be positive.")
        }

        // Match Step 1's bounded reduction and advance only this draw's attempt.
        let threshold = (0 &- request.bound) % request.bound
        var attempt: UInt64 = 0
        while true {
            let value = candidate(request, attempt)
            if value >= threshold {
                return value % request.bound
            }
            if attempt == UInt64.max {
                throw GenerationError(
                    "drawExhausted", category: .failure, operation: "branchDraw", path: ["routes", request.route.rawValue],
                    reason: "The branch draw exhausted its rejection attempts.",
                    action: "Use a different seed or variant."
                )
            }
            attempt += 1
        }
    }

    private static func digestCandidate(
        seed: UInt64, birth: LineageHistory.Birth, variant: UInt64, route: BranchTrial.Route, attempt: UInt64
    ) -> UInt64 {
        var input = domain
        let fields = [seed, birth.sourceOrdinal, birth.birthSlot, birth.occurrence, variant, routeCode(route), attempt]
        fields.forEach { field in
            withUnsafeBytes(of: field.bigEndian) { input.append(contentsOf: $0) }
        }
        return SHA256.hash(data: input).prefix(8).reduce(0) { ($0 << 8) | UInt64($1) }
    }

    private static func routeCode(_ route: BranchTrial.Route) -> UInt64 {
        switch route {
        case .left: 2
        case .right: 3
        case .leftLeft: 4
        case .leftRight: 5
        case .rightLeft: 6
        case .rightRight: 7
        }
    }
}
