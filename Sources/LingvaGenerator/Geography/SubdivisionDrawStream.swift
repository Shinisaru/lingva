import CryptoKit

/// Provisional random-access ranks for the Step 3 subdivision trial.
/// Scope and authored slot IDs look up coordinates; only the numeric coordinates enter the draw.
struct SubdivisionDrawStream: Sendable {
    struct AuthoredSlot: Sendable {
        let coordinate: UInt64
        let id: String
    }

    struct Scope: Sendable {
        let authoredSlots: [AuthoredSlot]
        let coordinate: UInt64
        let id: String
        let variant: UInt64
    }

    private static let domain = Array("Lingva|rng1|geography.subdivisions|".utf8)

    private let candidate: (@Sendable (SubdivisionProfileTrial.RankRequest, UInt64) -> UInt64)?
    private let scopes: [String: Address]
    private let seed: UInt64

    init(
        seed: UInt64, scopes: [Scope],
        candidate: (@Sendable (SubdivisionProfileTrial.RankRequest, UInt64) -> UInt64)? = nil
    ) throws {
        self.candidate = candidate
        self.scopes = try Self.addresses(scopes)
        self.seed = seed
    }

    func draw(_ request: SubdivisionProfileTrial.RankRequest) throws -> UInt64 {
        if request.bound == 0 {
            throw Self.invalid(request.scopeID, at: ["draw", "bound"], reason: "A draw bound must be positive.")
        }
        guard let address = scopes[request.scopeID] else {
            throw Self.invalid(request.scopeID, at: ["draw", "scopeID"], reason: "No coordinate was supplied for this scope.")
        }
        let route = try Self.route(for: request, address: address)
        let threshold = (0 &- request.bound) % request.bound
        var attempt: UInt64 = 0
        while true {
            let value = candidate?(request, attempt) ?? Self.digestCandidate(
                seed: seed, address: address, route: route, attempt: attempt
            )
            if value >= threshold {
                return value % request.bound
            }
            if attempt == UInt64.max {
                throw GenerationError(
                    "drawExhausted", category: .failure, operation: "subdivisionDraw", ownerID: request.scopeID,
                    path: ["draw"], reason: "The subdivision draw exhausted its rejection attempts.",
                    action: "Use a different seed or scope variant."
                )
            }
            attempt += 1
        }
    }
}

private extension SubdivisionDrawStream {
    struct Address {
        let authoredSlots: [String: UInt64]
        let coordinate: UInt64
        let variant: UInt64
    }

    struct Route {
        let purpose: UInt64
        let slotCoordinate: UInt64
        let slotType: UInt64
    }

    static func addresses(_ scopes: [Scope]) throws -> [String: Address] {
        var scopeCoordinates = Set<UInt64>()
        return try scopes.enumerated().reduce(into: [:]) { addresses, entry in
            let (index, scope) = entry
            let path = ["scopes", String(index)]
            if scope.id.allSatisfy(\.isWhitespace) || addresses[scope.id] != nil {
                throw invalid(scope.id, at: path + ["id"], reason: "Each scope must have a distinct nonblank ID.")
            }
            if scope.coordinate == 0 || !scopeCoordinates.insert(scope.coordinate).inserted {
                throw invalid(scope.id, at: path + ["coordinate"], reason: "Each scope must have a distinct positive coordinate.")
            }
            let slots = try slotCoordinates(for: scope, at: path)
            addresses[scope.id] = Address(authoredSlots: slots, coordinate: scope.coordinate, variant: scope.variant)
        }
    }

    // Seven big-endian UInt64 fields follow the literal UTF-8 domain, with no bound or text ID.
    // Order: seed, scope coordinate, scope variant, purpose, slot type, slot coordinate, attempt.
    static func digestCandidate(seed: UInt64, address: Address, route: Route, attempt: UInt64) -> UInt64 {
        var input = domain
        let fields = [seed, address.coordinate, address.variant, route.purpose, route.slotType, route.slotCoordinate, attempt]
        fields.forEach { field in
            withUnsafeBytes(of: field.bigEndian) { input.append(contentsOf: $0) }
        }
        return SHA256.hash(data: input).prefix(8).reduce(0) { ($0 << 8) | UInt64($1) }
    }

    static func extraCoordinate(_ opportunity: Int, for request: SubdivisionProfileTrial.RankRequest) throws -> UInt64 {
        if !(0..<2).contains(opportunity) {
            throw invalid(request.scopeID, at: ["draw", "opportunity"], reason: "The extra unit opportunity must be 0 or 1.")
        }
        return UInt64(opportunity) + 1
    }

    static func invalid(_ scopeID: String, at path: [String], reason: String) -> GenerationError {
        GenerationError(
            "invalidValue", operation: "subdivisionDraw", ownerID: scopeID, path: path,
            reason: reason, action: "Correct the indicated value and retry."
        )
    }

    // Purposes: population class 1, geography 2, extra unit 3, unit split 4.
    // Slot types: no slot 0, initial 1, extra 2, authored 3.
    // No slot uses coordinate 0, the initial uses 1, and extras use their one-based opportunity.
    static func route(for request: SubdivisionProfileTrial.RankRequest, address: Address) throws -> Route {
        switch request.choice {
        case .populationClass:
            return Route(purpose: 1, slotCoordinate: 0, slotType: 0)
        case .geography:
            return Route(purpose: 2, slotCoordinate: 0, slotType: 0)
        case .subdivision(.extraUnit(let opportunity)):
            return Route(purpose: 3, slotCoordinate: try extraCoordinate(opportunity, for: request), slotType: 2)
        case .subdivision(.splitUnit(.initial)):
            return Route(purpose: 4, slotCoordinate: 1, slotType: 1)
        case .subdivision(.splitUnit(.extra(let opportunity))):
            return Route(purpose: 4, slotCoordinate: try extraCoordinate(opportunity, for: request), slotType: 2)
        case .subdivision(.splitUnit(.authored(let id))):
            guard let coordinate = address.authoredSlots[id] else {
                throw invalid(request.scopeID, at: ["draw", "slotID"], reason: "No coordinate was supplied for this authored slot.")
            }
            return Route(purpose: 4, slotCoordinate: coordinate, slotType: 3)
        }
    }

    static func slotCoordinates(for scope: Scope, at scopePath: [String]) throws -> [String: UInt64] {
        var coordinates = Set<UInt64>()
        return try scope.authoredSlots.enumerated().reduce(into: [:]) { slots, entry in
            let (index, slot) = entry
            let path = scopePath + ["authoredSlots", String(index)]
            if slot.id.allSatisfy(\.isWhitespace) || slots[slot.id] != nil {
                throw invalid(scope.id, at: path + ["id"], reason: "Each authored slot in this scope must have a distinct nonblank ID.")
            }
            if slot.coordinate == 0 || !coordinates.insert(slot.coordinate).inserted {
                throw invalid(scope.id, at: path + ["coordinate"], reason: "Each authored slot in this scope must have a distinct positive coordinate.")
            }
            slots[slot.id] = slot.coordinate
        }
    }
}
