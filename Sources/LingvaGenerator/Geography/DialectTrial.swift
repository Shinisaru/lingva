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

    static func plan(
        population: Population, geography: Geography, draw: (RankRequest) throws -> UInt64
    ) throws -> Plan {
        // The calibration tapes address only realized units, in order.
        var compactUnit = 0
        let plan = try DialectSubdivision.plan(
            population: population, geography: geography, layout: .automatic, capacity: 6
        ) { request in
            switch request.choice {
            case .extraUnit(let opportunity):
                return try checkedRank(for: .extraUnit(opportunity), draw: draw)
            case .splitUnit:
                let rank = try checkedRank(for: .splitUnit(compactUnit), draw: draw)
                compactUnit += 1
                return rank
            }
        }
        return Plan(unitSplits: plan.units.map { $0.terminalCount == 2 })
    }
}

extension DialectTrial.Plan {
    var localUnitCount: Int { unitSplits.count }
    var terminalVarietyCount: Int { unitSplits.reduce(0) { $0 + ($1 ? 2 : 1) } }
}

private extension DialectTrial {
    static func checkedRank(for choice: Choice, draw: (RankRequest) throws -> UInt64) throws -> UInt64 {
        let rankBound = DialectSubdivision.rankBound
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
}
