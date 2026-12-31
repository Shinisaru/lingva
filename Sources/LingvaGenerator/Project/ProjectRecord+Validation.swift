import Foundation

extension ProjectRecord {
    func validate() throws {
        if format != 1 || pins.format != format || !requiredFeatures.isEmpty || !finalizedFiles.isEmpty {
            throw Self.invalid(["format"], "A format 1 draft cannot contain unsupported features or finalized files.")
        }
        let prefix = "project-"
        let suffix = String(projectID.rawValue.dropFirst(prefix.count))
        guard projectID.rawValue.hasPrefix(prefix), let uuid = UUID(uuidString: suffix),
            uuid.uuidString.lowercased() == suffix else {
            throw Self.invalid(["projectID"], "Expected the original project identifier.")
        }
        if !(1...GenerationLimits.sources).contains(initialSources.count) {
            throw Self.invalid(["initialSources"], "Expected one to 32 ordered source specifications.")
        }
        var validator = try ProjectHistoryValidation(self)
        try validator.validate()
    }
}

private struct ProjectHistoryValidation {
    enum Event {
        case closure(Int)
        case upgrade(Int)
        case version(Int, Int)
    }

    let record: ProjectRecord
    var allocations = ProjectCounters()
    var currentPins: VersionPins
    var events: [UInt64: Event] = [:]
    var expectedInvalidations: [UInt64: Set<Int>] = [:]
    var openBySource: [SourceID: Set<Int>] = [:]
    var state: [ProjectSource]

    init(_ record: ProjectRecord) throws {
        self.currentPins = record.upgrades.first?.before ?? record.pins
        self.record = record
        self.state = try ProjectRecord.initialState(record.initialSources, projectID: record.projectID)
    }

    mutating func addEvent(_ event: Event, at revision: UInt64) throws {
        if revision == 0 || revision > record.revision || events.updateValue(event, forKey: revision) != nil {
            throw invalid(["revision"], "Project actions need unique revisions in the recorded range.")
        }
    }

    mutating func invalidate(
        of sourceIDs: Set<SourceID>, revision: UInt64, upgrade: ProjectUpgradeRecord? = nil
    ) throws {
        let expected = expectedInvalidations.removeValue(forKey: revision) ?? []
        let actual = sourceIDs.reduce(into: Set<Int>()) { indices, id in
            if let open = openBySource[id] {
                indices.formUnion(open.filter { upgrade?.invalidates(record.reviews[$0].origin) ?? true })
            }
        }
        if actual != expected {
            throw invalid(["reviews"], "Closed reviews must match the sources affected by the recorded action.")
        }
        actual.forEach { index in removeOpen(index) }
    }

    func invalid(_ path: [String], _ reason: String) -> GenerationError {
        ProjectRecord.invalid(path, reason)
    }

    mutating func removeOpen(_ index: Int) {
        record.reviews[index].dependencies.forEach { dependency in
            openBySource[dependency.snapshot.id]?.remove(index)
        }
    }

    func reviewPath(_ index: Int) -> [String] {
        ["reviews", String(index)]
    }

    mutating func validate() throws {
        try record.reviews.enumerated().forEach { index, entry in
            if entry.versions.isEmpty {
                throw invalid(reviewPath(index), "A review needs its original preview.")
            }
            var previous: UInt64 = 0
            try entry.versions.enumerated().forEach { version, value in
                if value.revision <= previous {
                    throw invalid(versionPath(index, version), "Review versions must be in revision order.")
                }
                try addEvent(.version(index, version), at: value.revision)
                previous = value.revision
            }
            if let closure = entry.closure {
                if closure.revision <= previous {
                    throw invalid(reviewPath(index) + ["closure"], "A review cannot close before its last version.")
                }
                switch closure.status {
                case .invalidated:
                    if closure.acceptedAll != nil {
                        throw invalid(reviewPath(index) + ["closure"], "An invalidated review cannot apply choices.")
                    }
                    expectedInvalidations[closure.revision, default: []].insert(index)
                case .applied, .discarded:
                    try addEvent(.closure(index), at: closure.revision)
                }
            }
        }
        if zip(record.upgrades, record.upgrades.dropFirst()).contains(where: { earlier, later in earlier.revision >= later.revision }) {
            throw invalid(["upgrades"], "Upgrades must be in revision order.")
        }
        try record.upgrades.enumerated().forEach { index, upgrade in
            try addEvent(.upgrade(index), at: upgrade.revision)
        }
        if UInt64(events.count) != record.revision {
            throw invalid(["revision"], "The revision must match the recorded project actions.")
        }

        try events.keys.sorted().forEach { revision in
            guard let event = events[revision] else { return }
            switch event {
            case .version(let index, let version):
                try validateVersion(index, version)
            case .closure(let index):
                try validateClosure(index, revision: revision)
            case .upgrade(let index):
                try validateUpgrade(index, revision: revision)
            }
        }
        if !expectedInvalidations.isEmpty {
            throw invalid(["reviews"], "An invalidated review has no matching event.")
        }
        if record.counters != allocations {
            throw invalid(["counters"], "Counters must follow the allocated identifiers.")
        }
        if record.sources != state {
            throw invalid(["sources"], "Accepted source state must match its recorded changes and revisions.")
        }
        if record.pins != currentPins {
            throw invalid(["pins"], "The current pins do not match the upgrade history.")
        }
    }

    mutating func validateClosure(_ index: Int, revision: UInt64) throws {
        let entry = record.reviews[index]
        let path = reviewPath(index) + ["closure"]
        guard let closure = entry.closure,
            entry.dependencies.allSatisfy({ openBySource[$0.snapshot.id]?.contains(index) == true }) else {
            throw invalid(path, "The review was no longer open.")
        }
        removeOpen(index)
        var changed: Set<SourceID> = []
        switch closure.status {
        case .applied:
            guard let acceptedAll = closure.acceptedAll, !acceptedAll || entry.versions.count == 1 else {
                throw invalid(path, "Shortcut acceptance must precede individual choices.")
            }
            do {
                let candidate = try entry.current.candidate(in: entry.dependencies, acceptingAll: acceptedAll, projectID: record.projectID)
                let byID = Dictionary(uniqueKeysWithValues: candidate.map { ($0.id, $0) })
                state = state.map { source in
                    guard let next = byID[source.snapshot.id], next != source.snapshot else { return source }
                    changed.insert(next.id)
                    return ProjectSource(revision: revision, snapshot: next)
                }
            } catch {
                throw invalid(path, "The recorded decisions could not be applied to their source dependencies.")
            }
        case .discarded:
            if closure.acceptedAll != nil { throw invalid(path, "Discarding cannot accept choices.") }
        case .invalidated:
            throw invalid(path, "An invalidation needs an owning change.")
        }
        try invalidate(of: changed, revision: revision)
    }

    func validateGeneration(
        _ contents: [ReviewedChange], dependencies: [ProjectSource], findings: [Finding],
        request: GenerationRequest, variation: Variation, path: [String]
    ) throws {
        let policies = Dictionary(uniqueKeysWithValues: dependencies.map { dependency in
            let source = dependency.snapshot
            let counts = request.counts ?? source.specification.counts
            return (source.id, RetirementPolicy(counts: counts, findings: findings, source: source))
        })
        try contents.enumerated().forEach { index, change in
            let changePath = path + ["changes", String(index)]
            guard let policy = policies[change.sourceID] else {
                throw invalid(changePath, "The change owner lies outside the generation request.")
            }
            switch change {
            case .insertion(let lineage):
                if lineage.origin != .generated || lineage.hasManualEdits || lineage.isProtected {
                    throw invalid(changePath, "A new generated lineage cannot carry authored edits or protection.")
                }
            case .removal(let lineage):
                if !policy.permits(lineage) {
                    throw invalid(changePath, "Generation cannot retire a retained lineage.")
                }
            case .modification:
                throw invalid(changePath, "Generation preserves retained lineage records.")
            case .settings, .variant:
                break
            }
        }
        if let index = RetirementPolicy.surplusWarning(in: findings, for: contents) {
            throw invalid(path + ["findings", String(index)], "A removal warning has no matching edited lineage removal.")
        }
        var proposed = dependencies.map(\.snapshot)
        try contents.forEach { try ProjectChanges.apply($0, to: &proposed) }
        let edits = ProjectChanges(counters: allocations, projectID: record.projectID)
        let canonical = zip(dependencies, proposed).flatMap { edits.changes(from: $0.snapshot, to: $1) }
        if canonical != contents {
            throw invalid(path, "Generation must record each canonical source change once.")
        }
        try zip(dependencies, proposed).forEach { dependency, after in
            let before = dependency.snapshot
            if after.lineages.isEmpty || after.variant != variation.resolved(for: before) ||
                after.specification.name != before.specification.name ||
                after.specification.counts != (request.counts ?? before.specification.counts) {
                throw invalid(path, "The generation result does not match the reviewed input.")
            }
            try ProjectChanges.checkCounts(after)
        }
    }

    func validateLineageAllocations(_ changes: [ReviewedChange], at path: [String]) throws -> UInt64 {
        // Canonical source order can differ from allocation order for interleaved authored edits.
        let insertions = changes.enumerated().compactMap { index, change -> (Int, LineageID)? in
            switch change {
            case .insertion(let lineage): (index, lineage.id)
            default: nil
            }
        }
        let start = allocations.nextLineage
        let (end, overflow) = start.addingReportingOverflow(UInt64(insertions.count))
        if overflow { throw invalid(path, "The lineage allocations exceed the project counter limit.") }
        var seen = Set<UInt64>()
        try insertions.forEach { index, id in
            let field = path + [String(index), "content", "insertion", "_0", "id"]
            guard let number = ProjectCounters.number(of: id, project: record.projectID, kind: "lineage"),
                  (start..<end).contains(number) else {
                throw invalid(field, "The inserted lineage ID is outside this proposal's allocation range.")
            }
            if !seen.insert(number).inserted {
                throw invalid(field, "The proposal repeats a lineage allocation.")
            }
        }
        return end
    }

    mutating func validateOriginal(_ entry: ProjectReview, index: Int, path: [String]) throws {
        let review = entry.versions[0].review
        let expectedID = try allocations.review(record.projectID)
        if review.id != expectedID || UInt64(index) + 1 != allocations.nextReview - 1 {
            throw invalid(path + ["review", "id"], "Review identifiers must be unique and in creation order.")
        }
        if entry.pins != currentPins || review.findings.contains(where: {
            $0.severity == .blocker || $0.step.path != "1"
        }) || review.changes.contains(where: { $0.decision != nil }) || !entry.versions[0].replacements.isEmpty {
            throw invalid(path, "The original preview has inconsistent pins, findings or decisions.")
        }

        let accepted = state.map(\.snapshot)
        let contents = review.changes.map(\.content)
        try review.changes.enumerated().forEach { position, change in
            if change.id != (try allocations.change(record.projectID)) {
                throw invalid(path + ["review", "changes", String(position), "id"], "Invalid or reused change identifier.")
            }
        }

        // Validate before applying changes can obscure a duplicated ID. Authored replay
        // still needs the starting counter to reconstruct the original IDs.
        let nextLineage = try validateLineageAllocations(contents, at: path + ["review", "changes"])
        do {
            switch entry.origin {
            case .authored(let requested):
                if requested.isEmpty || !review.findings.isEmpty {
                    throw invalid(path, "Expected authored edits without planner findings.")
                }
                let affected = try Set(requested.map { try $0.source(in: accepted, operation: "open") })
                let dependencies = state.filter { affected.contains($0.snapshot.id) }
                if entry.dependencies != dependencies {
                    throw invalid(path, "The authored edits do not match their source dependencies.")
                }
                var candidate = dependencies.map(\.snapshot)
                var edits = ProjectChanges(counters: allocations, projectID: record.projectID)
                try requested.forEach { try edits.editing($0, in: &candidate) }
                let expected = zip(dependencies, candidate).flatMap { edits.changes(from: $0.snapshot, to: $1) }
                if expected != contents { throw invalid(path, "The recorded preview differs from the authored edits.") }
                var validated = dependencies.map(\.snapshot)
                try contents.forEach { try ProjectChanges.apply($0, to: &validated) }
            case .generation(let request, let variation):
                try request.validate()
                try variation.validate()
                let dependencies = state.filter { request.sourceID == nil || request.sourceID == $0.snapshot.id }
                if dependencies.isEmpty || entry.dependencies != dependencies {
                    throw invalid(path, "The generation request does not match its source dependencies.")
                }
                let owners = ProjectChanges.findingOwners(project: record.projectID, sources: dependencies.map(\.snapshot))
                if let invalidOwner = review.findings.firstIndex(where: { !owners.contains($0.ownerID) }) {
                    throw invalid(
                        path + ["review", "findings", String(invalidOwner), "ownerID"],
                        "The finding owner is outside the reviewed project and source dependencies."
                    )
                }
                try validateGeneration(
                    contents, dependencies: dependencies, findings: review.findings,
                    request: request, variation: variation, path: path + ["review"]
                )
            }
        } catch let error as GenerationError where error.code == "invalidProject" {
            throw error
        } catch {
            throw invalid(path, "The recorded preview cannot be validated against its source dependencies.")
        }

        allocations.nextLineage = nextLineage
        entry.dependencies.forEach { openBySource[$0.snapshot.id, default: []].insert(index) }
    }

    mutating func validateRevision(_ entry: ProjectReview, number: Int, index: Int, path: [String]) throws {
        let version = entry.versions[number]
        let previous = entry.versions[number - 1]
        let dependencies = entry.dependencies.map(\.snapshot)
        guard entry.dependencies.allSatisfy({ openBySource[$0.snapshot.id]?.contains(index) == true }),
            version.review.id == previous.review.id, version.review.findings == previous.review.findings,
            version.review.changes.count == previous.review.changes.count else {
            throw invalid(path, "A decision revision must preserve an open proposal.")
        }
        let changes = zip(previous.review.changes, version.review.changes)
        try changes.enumerated().forEach { position, pair in
            let (old, new) = pair
            let changePath = path + ["review", "changes", String(position)]
            if old.id != new.id {
                throw invalid(changePath + ["id"], "A decision revision must preserve the original change identifier at this index.")
            }
            if old.content != new.content || (old.decision != nil && new.decision == nil) {
                throw invalid(changePath, "A decision revision cannot replace the proposal or undo a choice.")
            }
        }
        let expectedIDs = version.review.changes.compactMap { change -> ChangeID? in
            switch change.decision {
            case .replace: change.id
            default: nil
            }
        }
        if version.replacements.count != expectedIDs.count {
            throw invalid(path + ["replacements"], "Each replacement decision needs one matching typed edit result.")
        }
        try zip(version.replacements, expectedIDs).enumerated().forEach { position, pair in
            if pair.0.id != pair.1 {
                throw invalid(
                    path + ["replacements", String(position), "id"],
                    "The replacement reservation must identify its corresponding decision."
                )
            }
        }
        // Every version now preserves the unique original change IDs before indexing reservations.
        let replacements = Dictionary(uniqueKeysWithValues: version.replacements.map { ($0.id, $0) })
        let prior = Dictionary(uniqueKeysWithValues: previous.replacements.map { ($0.id, $0) })
        try changes.forEach { old, new in
            guard let replacement = replacements[new.id], let decision = new.decision else { return }
            switch decision {
            case .replace(let edit):
                if new.decision != old.decision || prior[new.id] != replacement {
                    do {
                        var edits = ProjectChanges(counters: allocations, projectID: record.projectID)
                        if try edits.reserveReplacement(edit, for: new, in: dependencies) != replacement {
                            throw invalid(path, "The recorded replacement differs from its typed edit.")
                        }
                        allocations = edits.counters
                    } catch let error as GenerationError where error.code == "invalidProject" {
                        throw error
                    } catch {
                        throw invalid(path, "The replacement targets an unavailable or protected value.")
                    }
                }
            case .accept, .reject:
                throw invalid(path, "Unexpected replacement result.")
            }
        }
    }

    mutating func validateUpgrade(_ index: Int, revision: UInt64) throws {
        let upgrade = record.upgrades[index]
        let existingOwners = Set(state.map(\.snapshot.id.rawValue)).union([record.projectID.rawValue])
        if upgrade.before != currentPins || upgrade.after == upgrade.before ||
            upgrade.before.format != record.format || upgrade.after.format != record.format ||
            upgrade.findings.contains(where: { !existingOwners.contains($0.ownerID) || $0.step.path != "1" }) {
            throw invalid(["upgrades", String(index)], "The upgrade must preserve project ownership and record a change of pins.")
        }
        currentPins = upgrade.after
        try invalidate(of: Set(state.map(\.snapshot.id)), revision: revision, upgrade: upgrade)
    }

    mutating func validateVersion(_ index: Int, _ number: Int) throws {
        let entry = record.reviews[index]
        let version = entry.versions[number]
        let path = versionPath(index, number)
        if ProjectCounters.tokenNumber(version.review.token, project: record.projectID) != allocations.nextToken ||
            !version.review.affectedTargets.isEmpty || version.review.sources != nil {
            throw invalid(path, "The token, target list or derived source context does not belong to this draft review.")
        }
        allocations.nextToken = try ProjectCounters.increment(allocations.nextToken)
        if number == 0 {
            try validateOriginal(entry, index: index, path: path)
        } else {
            try validateRevision(entry, number: number, index: index, path: path)
        }
    }

    func versionPath(_ index: Int, _ version: Int) -> [String] {
        reviewPath(index) + ["versions", String(version)]
    }
}
