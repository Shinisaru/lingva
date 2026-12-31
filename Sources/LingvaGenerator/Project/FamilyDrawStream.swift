import CryptoKit

/// A random-access stream whose keys depend only on persisted Step 1 inputs.
struct FamilyDrawStream: Sendable {
    private static let domain = Array("Lingva|rng1|taxonomy.families|".utf8)

    private let candidate: @Sendable (DrawRequest, UInt64) -> UInt64

    init(
        seed: UInt64,
        ordinal: UInt64,
        variant: UInt64,
        candidate: (@Sendable (DrawRequest, UInt64) -> UInt64)? = nil
    ) {
        self.candidate = candidate ?? { request, attempt in
            Self.digestCandidate(
                seed: seed, ordinal: ordinal, variant: variant, request: request, attempt: attempt
            )
        }
    }

    func draw(_ request: DrawRequest) throws -> UInt64 {
        if request.bound == 0 {
            throw GenerationError.invalid("bound", "A draw bound must be positive.")
        }

        // Wrapping subtraction is 2^64 - bound, which has the same remainder as 2^64.
        let threshold = (0 &- request.bound) % request.bound
        var attempt: UInt64 = 0
        while true {
            let value = candidate(request, attempt)
            if value >= threshold {
                return value % request.bound
            }
            if attempt == UInt64.max {
                throw GenerationError(
                    "drawExhausted", category: .failure, operation: "run", path: ["draw"],
                    reason: "The draw exhausted its rejection attempts.",
                    action: "Use a different seed or variant."
                )
            }
            attempt += 1
        }
    }

    private static func digestCandidate(
        seed: UInt64,
        ordinal: UInt64,
        variant: UInt64,
        request: DrawRequest,
        attempt: UInt64
    ) -> UInt64 {
        var input = domain
        let fields = [seed, ordinal, variant, request.purpose, request.slot, attempt]
        fields.forEach { field in
            withUnsafeBytes(of: field.bigEndian) { input.append(contentsOf: $0) }
        }
        return SHA256.hash(data: input).prefix(8).reduce(0) { ($0 << 8) | UInt64($1) }
    }
}
