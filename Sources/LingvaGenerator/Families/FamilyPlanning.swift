/// Plans a source's lineages. The caller owns identity allocation and applying a review.
struct FamilyPlanning {
    static func plan(_ source: SourceSnapshot, _ counts: RootCounts, _ draw: Draw) throws -> FamilyPlan {
        _ = try GenerationRequest(sourceID: source.id, counts: counts)
        let ordered = source.lineages.sorted { $0.slot < $1.slot }
        switch counts {
        case let .automatic(breadth):
            return try automatic(source, ordered: ordered, breadth: breadth, draw: draw)
        case let .exact(families, isolates):
            return try exact(source, ordered: ordered, families: families, isolates: isolates)
        }
    }
}

private extension FamilyPlanning {
    enum Purpose: UInt64 {
        case coarse = 0
        case kind = 1
        case fine = 2
    }

    static func automatic(
        _ source: SourceSnapshot, ordered: [Lineage], breadth: Int, draw: Draw
    ) throws -> FamilyPlan {
        let retained = ordered.filter { $0.isProtected || isEdited($0) }
        let total = try automaticTotal(source, breadth: breadth, retained: retained, draw: draw)
        let needed = total - retained.count
        let occupants = ordered.filter { !$0.isProtected && !isEdited($0) }.prefix(needed)
        let occupied = Set(retained.map(\.slot) + occupants.map(\.slot))
        // Reuse existing positions before filling gaps. Kind draws are keyed by actual slot.
        let open = freeSlots(excluding: occupied, count: needed - occupants.count)
        let generated = try (occupants.map(\.slot) + open).sorted().map { slot in
            let kind: LineageKind = try checkedDraw(source, purpose: .kind, slot: slot, bound: 4, draw: draw) == 0 ? .isolate : .family
            let matching = occupants.first { $0.slot == slot && $0.kind == kind }
            return PlannedSlot(kind: kind, retainedID: matching?.id, slot: slot)
        }
        return finish(ordered, slots: retained.map(preserve) + generated)
    }

    static func automaticTotal(_ source: SourceSnapshot, breadth: Int, retained: [Lineage], draw: Draw) throws -> Int {
        let compactMultiplicities = [1, 2, 1, 0, 0, 0, 0]
        let weights = compactMultiplicities.enumerated().map { index, multiplicity in
            index + 2 < retained.count ? 0 : 7 * (100 - breadth) * multiplicity + 4 * breadth
        }
        let mass = weights.reduce(0, +)
        if mass == 0 {
            let maximum = breadth == 0 ? 4 : 8
            let protected = retained.filter(\.isProtected)
            let familyCount = retained.filter { $0.kind == .family }.count
            let explicit = "Request at least \(countDescription(familyCount, retained.count - familyCount))."
            let settings = breadth == 0 && retained.count <= 8 ? "Increase breadth above zero or use these exact counts. " + explicit : explicit
            if protected.count > maximum {
                throw protectedConflict(
                    source, lineage: protected[maximum], reason: "Automatic breadth \(breadth) allows at most \(maximum) lineages.",
                    action: settings + " To remove a protected lineage, separately review unlocking it first."
                )
            }
            throw GenerationError(
                "retainedLineagesExceedBreadth", category: .prerequisite, operation: "run", ownerID: source.id.rawValue,
                path: ["counts", "automatic", "breadth"],
                reason: "Automatic breadth \(breadth) allows at most \(maximum) lineages and \(retained.count) must be retained.",
                action: settings
            )
        }

        var rank: Int
        if retained.count >= 3 {
            rank = Int(try checkedDraw(source, purpose: .coarse, slot: 0, bound: UInt64(mass), draw: draw))
        } else {
            let coarse = try checkedDraw(source, purpose: .coarse, slot: 0, bound: 4, draw: draw)
            let fine = try checkedDraw(source, purpose: .fine, slot: 0, bound: 700, draw: draw)
            rank = Int(700 * coarse + fine)
        }
        let index = weights.firstIndex { weight in
            if rank < weight { return true }
            rank -= weight
            return false
        }
        guard let index else {
            throw GenerationError(
                "missingAutomaticTotal", category: .failure, operation: "run", ownerID: source.id.rawValue, path: ["counts", "automatic"],
                reason: "The bounded rank did not select a supported total.",
                action: "Report the source settings and retry after correcting the planner."
            )
        }
        return index + 2
    }

    static func checkedDraw(_ source: SourceSnapshot, purpose: Purpose, slot: UInt64, bound: UInt64, draw: Draw) throws -> UInt64 {
        let result = try draw(.init(bound: bound, purpose: purpose.rawValue, slot: slot))
        if result >= bound {
            throw GenerationError(
                "drawOutOfBounds", category: .failure, operation: "run", ownerID: source.id.rawValue, path: ["draw", "value"],
                reason: "Draw for purpose \(purpose.rawValue) at slot \(slot) returned \(result) outside 0..<\(bound).",
                action: "Correct the bounded draw provider and retry."
            )
        }
        return result
    }

    static func countDescription(_ families: Int, _ isolates: Int) -> String {
        let first = families == 1 ? "1 family" : "\(families) families"
        let second = isolates == 1 ? "1 isolate" : "\(isolates) isolates"
        return first + " and " + second
    }

    static func exact(
        _ source: SourceSnapshot, ordered: [Lineage], families: Int, isolates: Int
    ) throws -> FamilyPlan {
        let protected = ordered.filter(\.isProtected)
        let editable = ordered.filter { !$0.isProtected }
        // Keep compatible edits ahead of unchanged generated roots.
        let prioritized = protected + editable.filter(isEdited) + editable.filter { !isEdited($0) }
        var remaining = [LineageKind.family: families, .isolate: isolates]
        let selected = try prioritized.compactMap { lineage -> PlannedSlot? in
            if remaining[lineage.kind, default: 0] > 0 {
                remaining[lineage.kind, default: 0] -= 1
                return preserve(lineage)
            }
            if lineage.isProtected {
                let protectedFamilies = protected.filter { $0.kind == .family }.count
                throw protectedConflict(
                    source, lineage: lineage, reason: "The exact request of \(countDescription(families, isolates)) cannot retain it.",
                    action: "Request at least \(countDescription(protectedFamilies, protected.count - protectedFamilies)), "
                        + "or separately review unlocking this lineage."
                )
            }
            return nil
        }
        let selectedIDs = Set(selected.compactMap(\.retainedID))
        let editedRemovals = editable.filter { isEdited($0) && !selectedIDs.contains($0.id) }
        let findings: [Finding]
        if editedRemovals.isEmpty {
            findings = []
        } else {
            let step = try GenerationStep(path: "1")
            findings = editedRemovals.map { lineage in
                .init(
                    code: "editedLineageRemoval", ownerID: lineage.id.rawValue, path: lineagePath(in: source, for: lineage),
                    reason: "The exact counts would remove edited lineage \(lineage.label) at slot \(lineage.slot). "
                        + "Review the removal or increase the requested count.",
                    severity: .warning, step: step
                )
            }
        }

        let kinds = Array(repeating: LineageKind.family, count: remaining[.family, default: 0])
            + Array(repeating: .isolate, count: remaining[.isolate, default: 0])
        let open = freeSlots(excluding: Set(selected.map(\.slot)), count: kinds.count)
        let added = zip(open, kinds).map { PlannedSlot(kind: $0.1, retainedID: nil, slot: $0.0) }
        return finish(ordered, slots: selected + added, findings: findings)
    }

    static func finish(_ prior: [Lineage], slots: [PlannedSlot], findings: [Finding] = []) -> FamilyPlan {
        let retained = Set(slots.compactMap(\.retainedID))
        return .init(
            findings: findings, removed: prior.filter { !retained.contains($0.id) }.map(\.id),
            slots: slots.sorted { $0.slot < $1.slot }
        )
    }

    static func freeSlots(excluding occupied: Set<UInt64>, count: Int) -> [UInt64] {
        Array((1...UInt64(GenerationLimits.lineagesPerSource)).lazy.filter { !occupied.contains($0) }.prefix(count))
    }

    static func isEdited(_ lineage: Lineage) -> Bool {
        lineage.hasManualEdits || lineage.origin == .authored
    }

    static func lineagePath(in source: SourceSnapshot, for lineage: Lineage) -> [String] {
        let index = source.lineages.firstIndex { $0.id == lineage.id }
        return ["lineages"] + (index.map { [String($0)] } ?? [])
    }

    static func preserve(_ lineage: Lineage) -> PlannedSlot {
        .init(kind: lineage.kind, retainedID: lineage.id, slot: lineage.slot)
    }

    static func protectedConflict(_ source: SourceSnapshot, lineage: Lineage, reason: String, action: String) -> GenerationError {
        .init(
            "protectedLineageConflict", category: .prerequisite, operation: "run", ownerID: lineage.id.rawValue,
            path: lineagePath(in: source, for: lineage) + ["isProtected"],
            reason: "Protected lineage \(lineage.label) at slot \(lineage.slot) cannot be removed. " + reason, action: action
        )
    }
}
