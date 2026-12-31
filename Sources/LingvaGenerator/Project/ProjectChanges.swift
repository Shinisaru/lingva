struct ProjectChanges {
    let projectID: ProjectID
    var counters: ProjectCounters

    init(counters: ProjectCounters, projectID: ProjectID) {
        self.projectID = projectID
        self.counters = counters
    }

    static func apply(_ change: ReviewedChange, to sources: inout [SourceSnapshot]) throws {
        guard let index = sources.firstIndex(where: { $0.id == change.sourceID }) else {
            throw invalidChange(change, "The change has no matching source.")
        }
        let source = sources[index]
        var lineages = source.lineages
        var specification = source.specification
        var variant = source.variant
        switch change {
        case .insertion(let lineage):
            if lineages.contains(where: { $0.slot == lineage.slot || $0.id == lineage.id }) {
                throw invalidChange(change, "The insertion would duplicate a lineage or slot.")
            }
            lineages.append(lineage)
        case .removal(let lineage):
            guard let position = lineages.firstIndex(of: lineage) else {
                throw invalidChange(change, "The lineage to remove does not match the reviewed value.")
            }
            try checkUnlocked(lineage, operation: "apply")
            lineages.remove(at: position)
        case .modification(let before, let after):
            guard let position = lineages.firstIndex(of: before),
                before.id == after.id, before.kind == after.kind, before.slot == after.slot,
                before.origin == after.origin, before.source == after.source,
                !before.hasManualEdits || after.hasManualEdits,
                before.label == after.label || after.hasManualEdits else {
                throw invalidChange(change, "The modification does not preserve the reviewed lineage identity.")
            }
            if before.label != after.label { try checkUnlocked(before, operation: "apply") }
            lineages[position] = after
        case .settings(let before, let after, _):
            if specification != before { throw invalidChange(change, "The source settings have changed.") }
            specification = after
        case .variant(let before, let after, _):
            if variant != before { throw invalidChange(change, "The source variant has changed.") }
            variant = after
        }
        sources[index] = try replacing(source, lineages: lineages, specification: specification, variant: variant)
    }

    static func checkCounts(_ source: SourceSnapshot) throws {
        switch source.specification.counts {
        case .automatic:
            break
        case .exact(let families, let isolates):
            let familyCount = source.lineages.filter { $0.kind == .family }.count
            if familyCount != families || source.lineages.count - familyCount != isolates {
                throw GenerationError(
                    "incompatibleCounts", category: .prerequisite, operation: "apply", ownerID: source.id.rawValue,
                    path: ["counts"], reason: "The selected changes do not produce the exact counts.",
                    action: "Review a compatible set of lineage and count changes."
                )
            }
        }
    }

    static func checkUnlocked(_ lineage: Lineage, operation: String) throws {
        if lineage.isProtected {
            throw GenerationError(
                "protectedLineage", category: .prerequisite, operation: operation, ownerID: lineage.id.rawValue,
                path: ["lineageID"], reason: "The lineage is protected.", action: "Review and apply an unlock first."
            )
        }
    }

    static func findingOwners(project: ProjectID, sources: [SourceSnapshot]) -> Set<String> {
        sources.reduce(into: Set([project.rawValue])) { owners, source in
            owners.insert(source.id.rawValue)
            owners.formUnion(source.lineages.map(\.id.rawValue))
        }
    }

    static func lineage(_ id: LineageID, in sources: [SourceSnapshot], operation: String) throws -> Lineage {
        guard let lineage = sources.lazy.compactMap({ $0.lineages.first { $0.id == id } }).first else {
            throw unknown(id.rawValue, field: "lineageID", operation: operation)
        }
        return lineage
    }

    static func replacing(
        _ source: SourceSnapshot, lineages: [Lineage], specification: SourceSpec, variant: UInt64
    ) throws -> SourceSnapshot {
        try SourceSnapshot(
            creationOrdinal: source.creationOrdinal, id: source.id, lineages: lineages.sorted { $0.slot < $1.slot },
            specification: specification, variant: variant
        )
    }

    static func source(_ id: SourceID, in sources: [SourceSnapshot], operation: String) throws -> SourceSnapshot {
        guard let source = sources.first(where: { $0.id == id }) else {
            throw unknown(id.rawValue, field: "sourceID", operation: operation)
        }
        return source
    }

    static func unknown(_ id: String, field: String, operation: String) -> GenerationError {
        GenerationError(
            "unknownID", operation: operation, ownerID: id, path: [field],
            reason: "The identifier does not identify an available object in this project.",
            action: "Inspect this project and supply an identifier from its records."
        )
    }

    func changes(from before: SourceSnapshot, to after: SourceSnapshot) -> [ReviewedChange] {
        let old = Dictionary(uniqueKeysWithValues: before.lineages.map { ($0.id, $0) })
        let new = Dictionary(uniqueKeysWithValues: after.lineages.map { ($0.id, $0) })
        var changes: [ReviewedChange] = before.lineages.compactMap { lineage in
            guard let next = new[lineage.id] else { return .removal(lineage) }
            return next == lineage ? nil : .modification(before: lineage, after: next)
        }
        changes += after.lineages.filter { old[$0.id] == nil }.map(ReviewedChange.insertion)
        if before.specification != after.specification {
            changes.append(.settings(before: before.specification, after: after.specification, source: before.id))
        }
        if before.variant != after.variant {
            changes.append(.variant(before: before.variant, after: after.variant, source: before.id))
        }
        return changes
    }

    mutating func editChange(
        _ edit: Edit, in sources: [SourceSnapshot], reservedID: LineageID? = nil
    ) throws -> ReviewedChange? {
        switch edit {
        case .addLineage(let id, let kind, let label):
            let source = try Self.source(id, in: sources, operation: "edit")
            let occupied = Set(source.lineages.map(\.slot))
            guard let slot = (1...UInt64(GenerationLimits.lineagesPerSource)).first(where: { !occupied.contains($0) }) else {
                throw GenerationError.invalid("lineages", "This source already has 256 lineages.")
            }
            return .insertion(try lineage(source: id, kind: kind, slot: slot, label: label, reservedID: reservedID))
        case .protectLineage(let id, let protection):
            let before = try Self.lineage(id, in: sources, operation: "edit")
            guard before.isProtected != protection else { return nil }
            let after = try Lineage(
                hasManualEdits: before.hasManualEdits, id: id, isProtected: protection, kind: before.kind,
                label: before.label, origin: before.origin, slot: before.slot, source: before.source
            )
            return .modification(before: before, after: after)
        case .removeLineage(let id):
            let before = try Self.lineage(id, in: sources, operation: "edit")
            try Self.checkUnlocked(before, operation: "edit")
            return .removal(before)
        case .renameLineage(let id, let label):
            let before = try Self.lineage(id, in: sources, operation: "edit")
            guard before.label != label else { return nil }
            try Self.checkUnlocked(before, operation: "edit")
            let after = try Lineage(
                hasManualEdits: true, id: id, isProtected: false, kind: before.kind, label: label,
                origin: before.origin, slot: before.slot, source: before.source
            )
            return .modification(before: before, after: after)
        case .renameSource(let id, let name):
            let source = try Self.source(id, in: sources, operation: "edit")
            let after = try SourceSpec(name: name, counts: source.specification.counts)
            guard after != source.specification else { return nil }
            return .settings(before: source.specification, after: after, source: id)
        }
    }

    mutating func editing(_ edit: Edit, in sources: inout [SourceSnapshot]) throws {
        if let change = try editChange(edit, in: sources) {
            try Self.apply(change, to: &sources)
        }
    }

    mutating func lineage(
        source: SourceID, kind: LineageKind, slot: UInt64, label: String? = nil, reservedID: LineageID? = nil
    ) throws -> Lineage {
        let authored = label != nil
        return try Lineage(
            hasManualEdits: authored, id: reservedID ?? counters.lineage(projectID), isProtected: false, kind: kind,
            label: label ?? (kind == .family ? "Family \(slot)" : "Isolate \(slot)"),
            origin: authored ? .authored : .generated, slot: slot, source: source
        )
    }

    mutating func reserveReplacement(
        _ edit: Edit, for change: Change, in dependencies: [SourceSnapshot]
    ) throws -> ProjectReplacement {
        let source = try edit.source(in: dependencies, operation: "decide")
        if source != change.content.sourceID {
            throw GenerationError.invalid("replacement", "A replacement must stay within the source of the reviewed change.")
        }
        let insertedID: LineageID?
        switch edit {
        case .addLineage(_, _, let label):
            try GenerationError.checkLabel(label, field: "label")
            insertedID = try counters.lineage(projectID)
        default:
            _ = try editChange(edit, in: dependencies)
            insertedID = nil
        }
        return ProjectReplacement(id: change.id, insertedID: insertedID)
    }

    private static func invalidChange(_ change: ReviewedChange, _ reason: String) -> GenerationError {
        GenerationError(
            "incompatibleChange", category: .prerequisite, operation: "apply", ownerID: change.sourceID.rawValue,
            path: ["changes"], reason: reason, action: "Review a compatible set of changes."
        )
    }
}

extension ReviewedChange {
    var sourceID: SourceID {
        switch self {
        case .insertion(let lineage), .removal(let lineage), .modification(let lineage, _): lineage.source
        case .settings(_, _, let source), .variant(_, _, let source): source
        }
    }
}
