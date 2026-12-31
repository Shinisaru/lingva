/// Resolves each supplied subdivision scope's profile and runs its bounded subdivision trial.
struct SubdivisionProfileTrial {
    enum Choice: Equatable, Sendable {
        case populationClass
        case geography
        case subdivision(DialectSubdivision.Choice)
    }

    struct RankRequest: Equatable, Sendable {
        let bound: UInt64
        let choice: Choice
        let scopeID: String
    }

    struct Scope {
        let capacity: Int
        let geography: DialectTrial.Geography?
        let id: String
        let layout: DialectSubdivision.Layout
        let population: DialectTrial.Population?

        init(
            id: String, population: DialectTrial.Population?, geography: DialectTrial.Geography?,
            layout: DialectSubdivision.Layout, capacity: Int
        ) {
            self.capacity = capacity
            self.geography = geography
            self.id = id
            self.layout = layout
            self.population = population
        }
    }

    struct ScopePlan: Equatable, Sendable {
        let geography: DialectTrial.Geography
        let plan: DialectSubdivision.Plan
        let population: DialectTrial.Population
        let requests: [RankRequest]
        let scopeID: String
    }

    private static let geographies: [DialectTrial.Geography] = [.compact, .continuous, .mountainous, .archipelago, .dispersed]
    private static let populations: [DialectTrial.Population] = [.small, .medium, .large]

    /// Checks the entire request before the first caller draw, then follows the supplied scope order.
    static func plan(_ scopes: [Scope], draw: (RankRequest) throws -> UInt64) throws -> [ScopePlan] {
        try checkIDs(scopes)
        let deterministic = try scopes.enumerated().map { index, scope in
            try deterministicPlan(for: scope, at: index)
        }
        return try scopes.enumerated().map { index, scope in
            var requests: [RankRequest] = []
            func record(_ request: RankRequest) throws -> UInt64 {
                requests.append(request)
                return try draw(request)
            }

            let population = try resolve(
                scope.population, from: populations, choice: .populationClass, scope: scope, index: index, draw: record
            )
            let geography = try resolve(
                scope.geography, from: geographies, choice: .geography, scope: scope, index: index, draw: record
            )
            let result = try deterministic[index] ?? subdivisionPlan(
                scope, at: index, population: population, geography: geography
            ) { request in
                do {
                    return try record(.init(bound: request.bound, choice: .subdivision(request.choice), scopeID: scope.id))
                } catch {
                    throw ProviderFailure(error: error)
                }
            }
            return ScopePlan(geography: geography, plan: result, population: population, requests: requests, scopeID: scope.id)
        }
    }
}

private extension SubdivisionProfileTrial {
    struct ProviderFailure: Error {
        let error: any Error
    }

    static func checkIDs(_ scopes: [Scope]) throws {
        var seen = Set<String>()
        try scopes.enumerated().forEach { index, scope in
            if scope.id.allSatisfy(\.isWhitespace) {
                throw GenerationError(
                    "invalidSubdivisionProfileScopeID", operation: "planSubdivisionProfileTrial",
                    ownerID: scope.id, path: ["scopes", String(index), "id"],
                    reason: "A subdivision profile scope requires a nonblank ID.",
                    action: "Supply a stable scope ID."
                )
            }
            if !seen.insert(scope.id).inserted {
                throw GenerationError(
                    "duplicateSubdivisionProfileScopeID", operation: "planSubdivisionProfileTrial",
                    ownerID: scope.id, path: ["scopes", String(index), "id"],
                    reason: "This scope ID is already listed in the trial.",
                    action: "Use one request per scope ID."
                )
            }
        }
    }

    static func deterministicPlan(for scope: Scope, at index: Int) throws -> DialectSubdivision.Plan? {
        var usesSubdivisionRanks = false
        // The last rank suppresses every extra unit and split, giving the minimum feasible count.
        let minimum = try subdivisionPlan(
            scope, at: index, population: scope.population ?? .small, geography: scope.geography ?? .compact
        ) { request in
            usesSubdivisionRanks = true
            return request.bound - 1
        }
        return usesSubdivisionRanks ? nil : minimum
    }

    static func resolve<Value>(
        _ supplied: Value?, from values: [Value], choice: Choice, scope: Scope, index: Int,
        draw: (RankRequest) throws -> UInt64
    ) throws -> Value {
        if let supplied { return supplied }
        let bound = UInt64(values.count)
        let rank = try draw(.init(bound: bound, choice: choice, scopeID: scope.id))
        if rank >= bound {
            let field = choice == .populationClass ? "populationClass" : "geography"
            throw GenerationError(
                "drawOutOfBounds", category: .failure, operation: "planSubdivisionProfileTrial",
                ownerID: scope.id, path: ["scopes", String(index), "draw", field],
                reason: "The injected draw returned \(rank) outside 0..<\(bound).",
                action: "Correct the bounded draw provider and retry."
            )
        }
        return values[Int(rank)]
    }

    static func subdivisionPlan(
        _ scope: Scope, at index: Int, population: DialectTrial.Population, geography: DialectTrial.Geography,
        draw: (DialectSubdivision.RankRequest) throws -> UInt64
    ) throws -> DialectSubdivision.Plan {
        do {
            return try DialectSubdivision.plan(
                population: population, geography: geography, layout: scope.layout, capacity: scope.capacity, draw: draw
            )
        } catch let failure as ProviderFailure {
            throw failure.error
        } catch let error as GenerationError {
            throw GenerationError(
                error.code, category: error.category, operation: error.operation, ownerID: scope.id,
                path: ["scopes", String(index)] + error.path, reason: error.reason, action: error.action
            )
        }
    }
}
