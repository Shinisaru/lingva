/// Joins supplied subdivision plans to an independently supplied locality map.
struct SubdivisionMap {
    struct Scope: Equatable {
        /// The existing variety ID for this scope.
        let id: String
        let plan: DialectSubdivision.Plan
        let terminals: [Terminal]
    }

    struct Terminal: Equatable {
        let id: String
        /// Zero-based terminal position within the plan's unit.
        let position: Int
        let slot: DialectSubdivision.Slot
    }

    let map: LocalityMap
    /// The original plans and bindings. Scope and binding order determine map locality order.
    let scopes: [Scope]

    init(
        scopes: [Scope], descent: OrderedBranchForest, population: [PopulationTrial.Node],
        blocks: [[String]], ordering: RankedPlacement.Ordering,
        inclusions: [LocalityPlacement.Pair] = [], exclusions: [LocalityPlacement.Pair] = [],
        populationDraw: (PopulationTrial.RankRequest) throws -> UInt64
    ) throws {
        let scopeIDs = try Self.checkedScopeIDs(scopes)
        let populationIDs = Set(population.map(\.id))
        var usedTerminals = Set<String>()
        let eligibleIDs = try scopes.enumerated().flatMap { index, scope in
            try Self.checkedTerminals(
                scope, at: index, scopeIDs: scopeIDs, usedTerminals: &usedTerminals,
                descent: descent, populationIDs: populationIDs
            )
        }
        map = try LocalityMap(
            descent: descent, population: population, eligibleIDs: eligibleIDs,
            blocks: blocks, ordering: ordering, inclusions: inclusions, exclusions: exclusions,
            populationDraw: populationDraw
        )
        self.scopes = scopes
    }
}

private extension SubdivisionMap {
    static func checkedPlan(_ plan: DialectSubdivision.Plan, owner: String, path: [String]) throws -> [DialectSubdivision.Slot: Int] {
        guard let first = plan.units.first else {
            throw error("emptySubdivisionMapPlan", owner: owner, path: path + ["units"], reason: "The plan has no units.")
        }
        let authored: Bool
        switch first.slot {
        case .authored: authored = true
        default: authored = false
        }

        var counts: [DialectSubdivision.Slot: Int] = [:]
        var total = 0
        var lastExtra = -1
        try plan.units.enumerated().forEach { index, unit in
            let unitPath = path + ["units", String(index)]
            if counts.updateValue(unit.terminalCount, forKey: unit.slot) != nil {
                throw error("duplicateSubdivisionMapSlot", owner: owner, path: unitPath + ["slot"],
                            reason: "The plan already includes this unit slot.")
            }

            let validSlot: Bool
            switch unit.slot {
            case .initial:
                validSlot = !authored && index == 0
            case .extra(let opportunity):
                validSlot = !authored && index > 0 && (0..<2).contains(opportunity) && opportunity > lastExtra
                lastExtra = opportunity
            case .authored(let id):
                validSlot = authored && !id.allSatisfy(\.isWhitespace)
            }
            if !validSlot {
                throw error("invalidSubdivisionMapSlot", owner: owner, path: unitPath + ["slot"],
                            reason: "The unit slot is incompatible with the supplied plan's layout.")
            }

            if unit.terminalCount <= 0 || (!authored && unit.terminalCount > 2) {
                throw error("invalidSubdivisionMapTerminalCount", owner: owner, path: unitPath + ["terminalCount"],
                            reason: "The terminal count is outside the bounds for this unit.")
            }
            let (next, overflow) = total.addingReportingOverflow(unit.terminalCount)
            if overflow {
                throw error("subdivisionMapCountOverflow", owner: owner, path: unitPath + ["terminalCount"],
                            reason: "The sum of the unit terminal counts cannot be represented.")
            }
            total = next
        }
        if total != plan.terminalVarietyCount {
            throw error("inconsistentSubdivisionMapCount", owner: owner, path: path + ["terminalVarietyCount"],
                        reason: "The plan total must equal the sum of its unit terminal counts.")
        }
        return counts
    }

    static func checkedScopeIDs(_ scopes: [Scope]) throws -> Set<String> {
        if scopes.isEmpty {
            throw error("emptySubdivisionMapScopes", path: ["scopes"], reason: "The join requires at least one scope.")
        }
        return try scopes.enumerated().reduce(into: Set<String>()) { ids, row in
            let path = ["scopes", String(row.offset), "id"]
            if row.element.id.allSatisfy(\.isWhitespace) {
                throw error("invalidSubdivisionMapScopeID", owner: row.element.id, path: path,
                            reason: "A scope requires a nonblank variety ID.")
            }
            if !ids.insert(row.element.id).inserted {
                throw error("duplicateSubdivisionMapScopeID", owner: row.element.id, path: path,
                            reason: "This variety already has a supplied scope.")
            }
        }
    }

    static func checkedTerminals(
        _ scope: Scope, at scopeIndex: Int, scopeIDs: Set<String>, usedTerminals: inout Set<String>,
        descent: OrderedBranchForest, populationIDs: Set<String>
    ) throws -> [String] {
        let path = ["scopes", String(scopeIndex)]
        let counts = try checkedPlan(scope.plan, owner: scope.id, path: path + ["plan"])
        var positions: [DialectSubdivision.Slot: Set<Int>] = [:]

        let ids = try scope.terminals.enumerated().map { index, terminal in
            let bindingPath = path + ["terminals", String(index)]
            let idPath = bindingPath + ["id"]
            guard let count = counts[terminal.slot] else {
                throw error("unknownSubdivisionMapSlot", owner: scope.id, path: bindingPath + ["slot"],
                            reason: "This terminal names a slot that is absent from the plan.")
            }
            if terminal.position < 0 || terminal.position >= count {
                throw error("invalidSubdivisionMapPosition", owner: scope.id, path: bindingPath + ["position"],
                            reason: "The position is outside the unit's terminal count.")
            }
            if !positions[terminal.slot, default: []].insert(terminal.position).inserted {
                throw error("duplicateSubdivisionMapPosition", owner: scope.id, path: bindingPath + ["position"],
                            reason: "This unit position already has a supplied terminal.")
            }
            if terminal.id.allSatisfy(\.isWhitespace) {
                throw error("invalidSubdivisionMapTerminalID", owner: scope.id, path: idPath,
                            reason: "A terminal requires a nonblank ID.")
            }
            if scope.plan.reusesExistingVariety && terminal.id != scope.id {
                throw error("expectedSubdivisionMapReuse", owner: scope.id, path: idPath,
                            reason: "The unsplit automatic plan requires its existing variety ID.")
            }
            if scopeIDs.contains(terminal.id) && !scope.plan.reusesExistingVariety {
                throw error("reservedSubdivisionMapScopeID", owner: scope.id, path: idPath,
                            reason: "This terminal would reuse an ID reserved by a supplied scope.")
            }
            if !usedTerminals.insert(terminal.id).inserted {
                throw error("duplicateSubdivisionMapTerminalID", owner: scope.id, path: idPath,
                            reason: "This terminal ID is already bound to another position.")
            }
            if !descent.contains(terminal.id) {
                throw error("missingSubdivisionMapDescent", owner: terminal.id, path: idPath,
                            reason: "This terminal has no node in the supplied descent forest.")
            }
            if !populationIDs.contains(terminal.id) {
                throw error("missingSubdivisionMapPopulation", owner: terminal.id, path: idPath,
                            reason: "This terminal has no node in the supplied population forest.")
            }
            return terminal.id
        }

        if let missing = scope.plan.units.enumerated().first(where: { row in
            positions[row.element.slot, default: []].count != row.element.terminalCount
        }) {
            let supplied = positions[missing.element.slot, default: []]
            // The first missing position is at most the number of supplied positions.
            var firstMissing = 0
            while supplied.contains(firstMissing) { firstMissing += 1 }
            throw error("missingSubdivisionMapPosition", owner: scope.id,
                        path: path + ["plan", "units", String(missing.offset), "terminals", String(firstMissing)],
                        reason: "This plan position needs a supplied terminal ID.")
        }
        return ids
    }

    static func error(_ code: String, owner: String? = nil, path: [String], reason: String) -> GenerationError {
        GenerationError(
            code, operation: "joinSubdivisionMap", ownerID: owner, path: path, reason: reason,
            action: "Supply a complete plan and distinct terminal bindings for each variety scope."
        )
    }
}
