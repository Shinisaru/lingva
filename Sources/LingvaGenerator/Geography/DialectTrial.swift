/// The bounded Step 3 calibration trial for one supplied population and geography.
struct DialectTrial {
    /// Extra opportunities and realized local units each use zero-based positions.
    enum Choice: Equatable, Sendable {
        case extraUnit(Int)
        case splitUnit(Int)
    }

    enum Geography: String, CaseIterable, Sendable {
        case archipelago, compact, continuous, dispersed, mountainous
    }

    struct Plan: Equatable, Sendable {
        /// The initial unit first, then the successful extras in decision order.
        let unitSplits: [Bool]
    }

    enum Population: String, CaseIterable, Sendable {
        case large, medium, small
    }

    struct RankRequest: Equatable, Sendable {
        let bound: UInt64
        let choice: Choice
    }

    private static let rankBound: UInt64 = 8

    static func plan(
        population: Population, geography: Geography, draw: (RankRequest) throws -> UInt64
    ) throws -> Plan {
        let wins = unitWins(population: population, geography: geography)
        let unitCount = try (0..<2).reduce(1) { count, opportunity in
            let rank = try checkedRank(for: .extraUnit(opportunity), draw: draw)
            return count + (rank < wins ? 1 : 0)
        }
        let splits = try (0..<unitCount).map { unit in
            try checkedRank(for: .splitUnit(unit), draw: draw) == 0
        }
        return Plan(unitSplits: splits)
    }
}

extension DialectTrial.Plan {
    var localUnitCount: Int { unitSplits.count }
    var terminalVarietyCount: Int { unitSplits.reduce(0) { $0 + ($1 ? 2 : 1) } }
}

private extension DialectTrial {
    static func checkedRank(for choice: Choice, draw: (RankRequest) throws -> UInt64) throws -> UInt64 {
        let rank = try draw(RankRequest(bound: rankBound, choice: choice))
        if rank >= rankBound {
            let field: String
            let index: Int
            switch choice {
            case .extraUnit(let position): (field, index) = ("extraUnit", position)
            case .splitUnit(let position): (field, index) = ("splitUnit", position)
            }
            throw GenerationError(
                "drawOutOfBounds", category: .failure, operation: "planDialectTrial",
                path: ["draw", field, String(index)],
                reason: "The injected draw returned \(rank) outside 0..<\(rankBound).",
                action: "Correct the bounded draw provider and retry."
            )
        }
        return rank
    }

    static func unitWins(population: Population, geography: Geography) -> UInt64 {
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
