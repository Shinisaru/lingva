import CryptoKit

/// Provisional ranks for supplied population and placement coordinates.
/// IDs only look up coordinates in their own namespace. Each binding carries its own variant.
struct LocalityDrawStream: Sendable {
    struct Binding: Sendable {
        let coordinate: UInt64
        let id: String
        let variant: UInt64
    }

    enum Purpose: UInt64, Sendable {
        case populationWeight = 1
        case placementRank = 2
    }

    private static let domain = Array("Lingva|rng1|geography.localities|".utf8)

    private let candidate: (@Sendable (Purpose, String, UInt64) throws -> UInt64)?
    private let placement: [String: Binding]
    private let population: [String: Binding]
    private let seed: UInt64

    init(
        seed: UInt64, population: [Binding], placement: [Binding],
        candidate: (@Sendable (Purpose, String, UInt64) throws -> UInt64)? = nil
    ) throws {
        self.candidate = candidate
        self.population = try Self.index(population, field: "population")
        self.placement = try Self.index(placement, field: "placement")
        self.seed = seed
    }

    /// The candidate at attempt zero is the rank, including either UInt64 endpoint.
    func placementRank(_ id: String) throws -> UInt64 {
        guard let binding = placement[id] else {
            throw Self.invalid(id, path: ["placement", "id"], reason: "No placement coordinate was supplied for this ID.")
        }
        return try value(for: binding, id: id, purpose: .placementRank, attempt: 0)
    }

    func weightRank(_ request: PopulationTrial.RankRequest) throws -> UInt64 {
        if request.bound == 0 {
            throw Self.invalid(request.id, path: ["population", "bound"], reason: "A draw bound must be positive.")
        }
        guard let binding = population[request.id] else {
            throw Self.invalid(request.id, path: ["population", "id"], reason: "No population coordinate was supplied for this ID.")
        }

        // Match the generator's bounded reduction and keep rejection attempts local to this request.
        let threshold = (0 &- request.bound) % request.bound
        var attempt: UInt64 = 0
        while true {
            let drawn = try value(for: binding, id: request.id, purpose: .populationWeight, attempt: attempt)
            if drawn >= threshold {
                return drawn % request.bound
            }
            if attempt == UInt64.max {
                throw GenerationError(
                    "drawExhausted", category: .failure, operation: "drawLocalityRank", ownerID: request.id,
                    path: ["population"], reason: "The population weight draw exhausted its rejection attempts.",
                    action: "Use a different seed or population variant."
                )
            }
            attempt += 1
        }
    }
}

private extension LocalityDrawStream {
    static func index(_ bindings: [Binding], field: String) throws -> [String: Binding] {
        var coordinates = Set<UInt64>()
        return try bindings.enumerated().reduce(into: [:]) { index, row in
            let (offset, binding) = row
            let path = [field, String(offset)]
            if binding.id.allSatisfy(\.isWhitespace) || index[binding.id] != nil {
                throw invalid(binding.id, path: path + ["id"], reason: "Each binding in this namespace needs a distinct nonblank ID.")
            }
            if binding.coordinate == 0 || !coordinates.insert(binding.coordinate).inserted {
                throw invalid(binding.id, path: path + ["coordinate"], reason: "Each binding in this namespace needs a distinct positive coordinate.")
            }
            index[binding.id] = binding
        }
    }

    static func invalid(_ id: String, path: [String], reason: String) -> GenerationError {
        GenerationError(
            "invalidValue", operation: "drawLocalityRank", ownerID: id, path: path,
            reason: reason, action: "Correct the indicated value and retry."
        )
    }

    // The UTF-8 domain is followed by five big-endian UInt64s:
    // seed, coordinate, binding variant, purpose (1 for weight, 2 for placement), attempt.
    func value(for binding: Binding, id: String, purpose: Purpose, attempt: UInt64) throws -> UInt64 {
        if let candidate {
            return try candidate(purpose, id, attempt)
        }
        var input = Self.domain
        let fields = [seed, binding.coordinate, binding.variant, purpose.rawValue, attempt]
        fields.forEach { field in
            withUnsafeBytes(of: field.bigEndian) { input.append(contentsOf: $0) }
        }
        return SHA256.hash(data: input).prefix(8).reduce(0) { ($0 << 8) | UInt64($1) }
    }
}
