/// Plans a single subdivision scope from a supplied profile and bounded draws.
struct DialectSubdivision {
    enum Choice: Equatable, Sendable {
        case extraUnit(Int)
        case splitUnit(Slot)
    }

    enum Layout: Equatable, Sendable {
        case automatic
        case explicit([UnitRequest])
    }

    struct Plan: Equatable, Sendable {
        let terminalVarietyCount: Int
        let units: [Unit]
    }

    struct RankRequest: Equatable, Sendable {
        let bound: UInt64
        let choice: Choice
    }

    /// The extra coordinate identifies the original zero-based opportunity, even when the previous extra is absent.
    enum Slot: Hashable, Sendable {
        case initial
        case extra(Int)
        case authored(String)
    }

    enum TerminalCount: Equatable, Sendable {
        case automatic
        case exact(Int)
    }

    struct Unit: Equatable, Sendable {
        let slot: Slot
        let terminalCount: Int
    }

    struct UnitRequest: Equatable, Sendable {
        let id: String
        let terminalCount: TerminalCount
    }

    static let rankBound: UInt64 = 8

    /// Capacity is the maximum total number of terminal varieties in the scope.
    static func plan(
        population: DialectTrial.Population, geography: DialectTrial.Geography,
        layout: Layout, capacity: Int, draw: (RankRequest) throws -> UInt64
    ) throws -> Plan {
        if capacity <= 0 {
            throw GenerationError(
                "invalidSubdivisionCapacity", operation: "planDialectSubdivision", path: ["capacity"],
                reason: "A subdivision scope must allow at least one terminal variety.",
                action: "Set a positive terminal capacity."
            )
        }

        let requests: [Request]
        switch layout {
        case .automatic:
            requests = try automaticRequests(population: population, geography: geography, capacity: capacity, draw: draw)
        case .explicit(let units):
            requests = try explicitRequests(units)
        }

        var total = try requests.enumerated().reduce(0) { total, row in
            try checkedTotal(total, adding: row.element.exactCount ?? 1, capacity: capacity, index: row.offset)
        }
        let units = try requests.enumerated().map { index, request in
            if let count = request.exactCount {
                return Unit(slot: request.slot, terminalCount: count)
            }
            let splits = try checkedRank(for: .splitUnit(request.slot), draw: draw) == 0
            if splits {
                total = try checkedTotal(total, adding: 1, capacity: capacity, index: index)
            }
            return Unit(slot: request.slot, terminalCount: splits ? 2 : 1)
        }
        return Plan(terminalVarietyCount: total, units: units)
    }
}

extension DialectSubdivision.Plan {
    /// An unsplit automatic scope can represent the existing variety without a redundant grouping.
    var reusesExistingVariety: Bool {
        units.count == 1 && units.first?.slot == .initial && terminalVarietyCount == 1
    }
}

private extension DialectSubdivision {
    struct Request {
        let exactCount: Int?
        let slot: Slot
    }

    static func automaticRequests(
        population: DialectTrial.Population, geography: DialectTrial.Geography,
        capacity: Int, draw: (RankRequest) throws -> UInt64
    ) throws -> [Request] {
        let wins = unitWins(population: population, geography: geography)
        return try (0..<2).reduce(into: [Request(exactCount: nil, slot: .initial)]) { units, opportunity in
            if try checkedRank(for: .extraUnit(opportunity), draw: draw) < wins {
                _ = try checkedTotal(units.count, adding: 1, capacity: capacity, index: units.count)
                units.append(Request(exactCount: nil, slot: .extra(opportunity)))
            }
        }
    }

    static func checkedRank(for choice: Choice, draw: (RankRequest) throws -> UInt64) throws -> UInt64 {
        let rank = try draw(RankRequest(bound: rankBound, choice: choice))
        if rank >= rankBound {
            let path: [String]
            switch choice {
            case .extraUnit(let opportunity): path = ["extraUnit", String(opportunity)]
            case .splitUnit(.initial): path = ["splitUnit", "initial"]
            case .splitUnit(.extra(let opportunity)): path = ["splitUnit", "extra", String(opportunity)]
            case .splitUnit(.authored(let id)): path = ["splitUnit", "authored", id]
            }
            throw GenerationError(
                "drawOutOfBounds", category: .failure, operation: "planDialectSubdivision", path: ["draw"] + path,
                reason: "The injected draw returned \(rank) outside 0..<\(rankBound).",
                action: "Correct the bounded draw provider and retry."
            )
        }
        return rank
    }

    static func checkedTotal(_ total: Int, adding count: Int, capacity: Int, index: Int) throws -> Int {
        let (next, overflow) = total.addingReportingOverflow(count)
        if overflow || next > capacity {
            throw GenerationError(
                overflow ? "subdivisionCountOverflow" : "subdivisionCapacityExceeded",
                operation: "planDialectSubdivision", path: ["units", String(index), "terminalCount"],
                reason: overflow ? "The total terminal count cannot be represented." : "The terminal capacity of \(capacity) would be exceeded.",
                action: "Reduce the requested subdivision or supply a capacity that can hold the plan."
            )
        }
        return next
    }

    static func explicitRequests(_ units: [UnitRequest]) throws -> [Request] {
        if units.isEmpty {
            throw GenerationError(
                "emptySubdivision", operation: "planDialectSubdivision", path: ["units"],
                reason: "An explicit layout requires at least one unit.",
                action: "Supply a positive terminal count or an automatic request for at least one unit."
            )
        }
        var seen = Set<String>()
        return try units.enumerated().map { index, unit in
            let path = ["units", String(index)]
            if unit.id.allSatisfy(\.isWhitespace) {
                throw GenerationError(
                    "invalidSubdivisionUnitID", operation: "planDialectSubdivision", path: path + ["id"],
                    reason: "An authored unit requires a nonblank ID.",
                    action: "Supply a stable unit ID."
                )
            }
            if !seen.insert(unit.id).inserted {
                throw GenerationError(
                    "duplicateSubdivisionUnitID", operation: "planDialectSubdivision", path: path + ["id"],
                    reason: "The authored unit ID `\(unit.id)` is repeated in this scope.",
                    action: "Use a different stable unit ID or remove the repeated unit."
                )
            }
            let count: Int?
            switch unit.terminalCount {
            case .automatic: count = nil
            case .exact(let exact):
                if exact <= 0 {
                    throw GenerationError(
                        "invalidSubdivisionTerminalCount", operation: "planDialectSubdivision", path: path + ["terminalCount"],
                        reason: "An exact unit must contribute at least one terminal variety.",
                        action: "Set a positive terminal count."
                    )
                }
                count = exact
            }
            return Request(exactCount: count, slot: .authored(unit.id))
        }
    }

    static func unitWins(population: DialectTrial.Population, geography: DialectTrial.Geography) -> UInt64 {
        let base: UInt64 = switch population {
        case .small: 1
        case .medium: 3
        case .large: 5
        }
        let boost: UInt64 = switch geography {
        case .compact, .continuous: 0
        case .mountainous, .archipelago, .dispersed: 2
        }
        return base + boost
    }
}
