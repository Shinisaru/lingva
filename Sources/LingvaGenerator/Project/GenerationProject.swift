import Foundation

/// A draft with explicit, source-scoped review and atomic save operations.
public actor GenerationProject {
    let availablePins: VersionPins
    let planner: FamilyPlanner
    let storage: DraftStorage
    var archives: [URL: Data]
    var pendingUpgrade: ProjectUpgradePreview?
    var record: ProjectRecord
    var saveInProgress = false
    var saveWaiters: [CheckedContinuation<Void, Never>] = []

    init(seed: UInt64, sources: [SourceSpec], planner: @escaping FamilyPlanner, storage: DraftStorage) throws {
        self.init(
            record: try ProjectRecord(seed: seed, sources: sources, pins: ProjectRecord.currentPins),
            archives: [:], planner: planner, storage: storage, availablePins: ProjectRecord.currentPins
        )
    }

    private init(
        record: ProjectRecord, archives: [URL: Data], planner: @escaping FamilyPlanner,
        storage: DraftStorage, availablePins: VersionPins
    ) {
        self.availablePins = availablePins
        self.planner = planner
        self.storage = storage
        self.archives = archives
        self.record = record
    }

    public func acceptProposal(_ token: ReviewToken) throws -> Report {
        try close(token, applying: true, acceptingAll: true, operation: "accept")
    }

    public func apply(_ token: ReviewToken) throws -> Report {
        try close(token, applying: true, acceptingAll: false, operation: "apply")
    }

    public func decide(_ choices: [ChangeID: Decision], in token: ReviewToken) throws -> Review {
        try requirePins(operation: "decide")
        let index = try pendingIndex(token, operation: "decide")
        let entry = record.reviews[index]
        let previous = entry.current
        let dependencies = entry.dependencies.map(\.snapshot)
        guard !choices.isEmpty else { throw GenerationError.invalid("choices", "Supply at least one decision.") }
        let known = Set(previous.review.changes.map(\.id))
        if let unknown = choices.keys.filter({ !known.contains($0) }).min(by: { $0.rawValue < $1.rawValue }) {
            throw ProjectChanges.unknown(unknown.rawValue, field: "changeID", operation: "decide")
        }

        var next = record
        var edits = ProjectChanges(counters: next.counters, projectID: next.projectID)
        var replacements: [ProjectReplacement] = []
        let priorReplacements = Dictionary(uniqueKeysWithValues: previous.replacements.map { ($0.id, $0) })
        let changes = try previous.review.changes.map { change in
            guard let decision = choices[change.id] else {
                if let replacement = priorReplacements[change.id] { replacements.append(replacement) }
                return change
            }
            switch decision {
            case .replace(let edit):
                replacements.append(try edits.reserveReplacement(edit, for: change, in: dependencies))
            case .accept, .reject:
                break
            }
            return Change(content: change.content, decision: decision, id: change.id)
        }

        next.counters = edits.counters
        let revision = try next.advance()
        let review = try Review(
            affectedTargets: [], changes: changes, findings: previous.review.findings,
            id: previous.review.id, token: next.counters.token(next.projectID)
        )
        next.reviews[index].versions.append(ProjectReviewVersion(replacements: replacements, review: review, revision: revision))
        record = next
        return next.reviews[index].presentedReview
    }

    public func discard(_ token: ReviewToken) throws -> Report {
        try close(token, applying: false, acceptingAll: false, operation: "discard")
    }

    public func inspect() -> Snapshot {
        record.snapshot()
    }

    public func propose(edits requested: [Edit]) throws -> Review {
        try requirePins(operation: "edit")
        if requested.isEmpty { throw GenerationError.invalid("edits", "Supply at least one edit.") }

        let accepted = record.sources.map(\.snapshot)
        let affected = try Set(requested.map { try $0.source(in: accepted, operation: "edit") })
        let dependencies = record.sources.filter { affected.contains($0.snapshot.id) }
        let before = dependencies.map(\.snapshot)
        var candidate = before
        var edits = ProjectChanges(counters: record.counters, projectID: record.projectID)
        try requested.forEach { try edits.editing($0, in: &candidate) }
        let changes = zip(before, candidate).flatMap { edits.changes(from: $0, to: $1) }
        try checkAuthoredChanges(changes, dependencies: dependencies)
        return try appendReview(
            .authored(requested), dependencies: dependencies, changes: changes, findings: [], counters: edits.counters
        )
    }

    public func review(_ id: ReviewID) throws -> Review {
        guard let entry = record.reviews.first(where: { $0.current.review.id == id }) else {
            throw ProjectChanges.unknown(id.rawValue, field: "reviewID", operation: "review")
        }
        return entry.presentedReview
    }

    public func run(_ request: GenerationRequest, variation: Variation = .current) async throws -> Review {
        try request.validate()
        try variation.validate()
        try requirePins(operation: "run")
        try Task.checkCancellation()
        let dependencies: [ProjectSource]
        if let id = request.sourceID {
            guard let source = record.sources.first(where: { $0.snapshot.id == id }) else {
                throw ProjectChanges.unknown(id.rawValue, field: "sourceID", operation: "run")
            }
            dependencies = [source]
        } else {
            dependencies = record.sources
        }

        let plans = try await Self.plan(
            dependencies.map(\.snapshot), seed: record.seed, counts: request.counts, variation: variation, using: planner
        )
        try Task.checkCancellation()
        if !dependencies.allSatisfy({ record.sources.contains($0) }) {
            throw GenerationError(
                "changedDuringRun", category: .prerequisite, operation: "run", path: ["sources"],
                reason: "A source changed while its generation plan was being prepared.",
                action: "Inspect the updated source and run the request again."
            )
        }

        var edits = ProjectChanges(counters: record.counters, projectID: record.projectID)
        var findings: [Finding] = []
        let changes = try zip(dependencies, plans).flatMap { dependency, plan in
            let source = dependency.snapshot
            let counts = request.counts ?? source.specification.counts
            let variant = variation.resolved(for: source)
            let owners = ProjectChanges.findingOwners(project: record.projectID, sources: [source])
            if let invalidOwner = plan.findings.firstIndex(where: { !owners.contains($0.ownerID) }) {
                throw GenerationError(
                    "invalidFindingOwner", category: .failure, operation: "run", ownerID: source.id.rawValue,
                    path: ["findings", String(invalidOwner), "ownerID"],
                    reason: "The planner finding names a value outside this project and source.",
                    action: "Use a planner that reports findings for the supplied source and its lineages."
                )
            }
            if let blocker = plan.findings.first(where: { $0.severity == .blocker }) {
                throw GenerationError(
                    blocker.code, category: .prerequisite, operation: "run", ownerID: blocker.ownerID, path: blocker.path,
                    reason: blocker.reason, action: "Use compatible counts or submit a separate reviewed edit."
                )
            }
            findings += plan.findings
            let next = try plan.candidate(from: source, counts: counts, variant: variant, edits: &edits)
            return edits.changes(from: source, to: next)
        }
        if let index = RetirementPolicy.surplusWarning(in: findings, for: changes) {
            throw GenerationError(
                "invalidFamilyPlan", category: .failure, operation: "run", ownerID: findings[index].ownerID,
                path: ["findings", String(index)],
                reason: "A removal warning has no matching edited lineage removal.",
                action: "Use a planner that reports one warning per retired edit."
            )
        }
        try Task.checkCancellation()
        return try appendReview(
            .generation(request, variation), dependencies: dependencies, changes: changes, findings: findings,
            counters: edits.counters
        )
    }

    public func save(to archive: URL) async throws {
        try requirePins(operation: "save")
        await acquireSave()
        defer { releaseSave() }
        try Task.checkCancellation()
        let destination = archive.standardizedFileURL
        let captured = record.revision
        let prepared = try await storage.prepare(destination, record.encode(), archives[destination])
        var committed = false
        defer { if !committed { prepared.cancel() } }
        try Task.checkCancellation()
        try checkSaveRevision(captured, operation: "save")
        archives[destination] = try prepared.commit()
        committed = true
    }

    static func open(from archive: URL, planner: @escaping FamilyPlanner, storage: DraftStorage) async throws -> GenerationProject {
        try await open(from: archive, planner: planner, storage: storage, availablePins: ProjectRecord.currentPins)
    }

    static func open(
        from archive: URL, planner: @escaping FamilyPlanner, storage: DraftStorage,
        availablePins: VersionPins
    ) async throws -> GenerationProject {
        let destination = archive.standardizedFileURL
        let draft = try await storage.read(destination)
        try Task.checkCancellation()
        return GenerationProject(
            record: try ProjectRecord.decode(draft.payload), archives: [destination: draft.archive], planner: planner,
            storage: storage, availablePins: availablePins
        )
    }

    func acquireSave() async {
        if saveInProgress {
            await withCheckedContinuation { saveWaiters.append($0) }
        } else {
            saveInProgress = true
        }
    }

    func checkSaveRevision(_ captured: UInt64, operation: String) throws {
        if captured != record.revision {
            throw GenerationError(
                "changedDuringSave", category: .prerequisite, operation: operation, path: ["revision"],
                reason: "The project changed while the file was being prepared.",
                action: "Save again to include the newer work."
            )
        }
    }

    func releaseSave() {
        if saveWaiters.isEmpty {
            saveInProgress = false
        } else {
            saveWaiters.removeFirst().resume()
        }
    }

    func requirePins(operation: String) throws {
        let missing = replayReport().findings.filter { $0.code == "unavailablePin" }
        if !missing.isEmpty {
            throw GenerationError(
                "unavailablePins", category: .prerequisite, operation: operation, ownerID: record.projectID.rawValue,
                path: ["pins"], reason: missing.map(\.reason).joined(separator: " "),
                action: "Inspect the saved results or preview an upgrade to a separate draft."
            )
        }
    }
}

private extension GenerationProject {
    @concurrent
    static func plan(
        _ sources: [SourceSnapshot], seed: UInt64, counts: RootCounts?, variation: Variation, using planner: FamilyPlanner
    ) async throws -> [FamilyPlan] {
        try sources.map { source in
            try Task.checkCancellation()
            let variant = variation.resolved(for: source)
            let input = try ProjectChanges.replacing(
                source, lineages: source.lineages, specification: source.specification, variant: variant
            )
            let stream = FamilyDrawStream(seed: seed, ordinal: source.creationOrdinal, variant: variant)
            return try planner(input, counts ?? source.specification.counts, stream.draw)
        }
    }

    func appendReview(
        _ origin: ProjectReviewOrigin, dependencies: [ProjectSource], changes: [ReviewedChange],
        findings: [Finding], counters: ProjectCounters
    ) throws -> Review {
        var next = record
        next.counters = counters
        let revision = try next.advance()
        let identified = try changes.map { content in
            try Change(content: content, decision: nil, id: next.counters.change(next.projectID))
        }
        let review = try Review(
            affectedTargets: [], changes: identified, findings: findings,
            id: next.counters.review(next.projectID), token: next.counters.token(next.projectID)
        )
        let entry = ProjectReview(
            dependencies: dependencies, origin: origin, pins: next.pins,
            versions: [ProjectReviewVersion(replacements: [], review: review, revision: revision)]
        )
        next.reviews.append(entry)
        record = next
        return entry.presentedReview
    }

    func checkAuthoredChanges(_ changes: [ReviewedChange], dependencies: [ProjectSource]) throws {
        var candidate = dependencies.map(\.snapshot)
        try changes.forEach { try ProjectChanges.apply($0, to: &candidate) }
    }

    func close(_ token: ReviewToken, applying: Bool, acceptingAll: Bool, operation: String) throws -> Report {
        try requirePins(operation: operation)
        let index = try pendingIndex(token, operation: operation)
        let entry = record.reviews[index]
        if acceptingAll && entry.versions.count > 1 {
            throw GenerationError(
                "individualDecisions", category: .prerequisite, operation: operation, ownerID: entry.current.review.id.rawValue,
                path: ["token"], reason: "This proposal already has individual decisions.", action: "Finish deciding and apply."
            )
        }

        var next = record
        let revision = try next.advance()
        next.reviews[index].closure = ProjectReviewClosure(
            acceptedAll: applying ? acceptingAll : nil, revision: revision, status: applying ? .applied : .discarded
        )
        if applying {
            let candidate = try entry.current.candidate(in: entry.dependencies, acceptingAll: acceptingAll, projectID: next.projectID)
            let changed = next.updateSources(candidate, revision: revision)
            next.invalidateReviews(of: changed, at: revision)
        }
        record = next
        return Report(affectedTargets: [], findings: entry.current.review.findings)
    }

    func pendingIndex(_ token: ReviewToken, operation: String) throws -> Int {
        guard let index = record.reviews.firstIndex(where: { $0.current.review.token == token && $0.closure == nil }),
            record.reviews[index].dependencies.allSatisfy({ record.sources.contains($0) }) else {
            throw GenerationError(
                "staleReview", category: .prerequisite, operation: operation, ownerID: token.rawValue, path: ["token"],
                reason: "This token does not identify a current review in the project.",
                action: "Inspect the project and create or review a current proposal."
            )
        }
        return index
    }
}

extension ProjectRecord {
    mutating func invalidateReviews(
        of changed: Set<SourceID>, at revision: UInt64, upgrade: ProjectUpgradeRecord? = nil
    ) {
        reviews.indices.filter { index in
            let review = reviews[index]
            return review.closure == nil && (upgrade?.invalidates(review.origin) ?? true) &&
                review.dependencies.contains { changed.contains($0.snapshot.id) }
        }.forEach { index in
            reviews[index].closure = ProjectReviewClosure(acceptedAll: nil, revision: revision, status: .invalidated)
        }
    }

    mutating func updateSources(_ candidate: [SourceSnapshot], revision: UInt64) -> Set<SourceID> {
        let byID = Dictionary(uniqueKeysWithValues: candidate.map { ($0.id, $0) })
        return sources.indices.reduce(into: Set<SourceID>()) { changed, index in
            let before = sources[index].snapshot
            if let after = byID[before.id], after != before {
                sources[index] = ProjectSource(revision: revision, snapshot: after)
                changed.insert(before.id)
            }
        }
    }
}

extension Edit {
    func source(in sources: [SourceSnapshot], operation: String) throws -> SourceID {
        switch self {
        case .addLineage(let id, _, _), .renameSource(let id, _):
            try ProjectChanges.source(id, in: sources, operation: operation).id
        case .protectLineage(let id, _), .removeLineage(let id), .renameLineage(let id, _):
            try ProjectChanges.lineage(id, in: sources, operation: operation).source
        }
    }
}

extension Variation {
    func resolved(for source: SourceSnapshot) -> UInt64 {
        switch self {
        case .current: source.variant
        case .alternative(let variant): variant
        }
    }
}

private extension FamilyPlan {
    func candidate(
        from source: SourceSnapshot, counts: RootCounts, variant: UInt64, edits: inout ProjectChanges
    ) throws -> SourceSnapshot {
        guard !slots.isEmpty, slots.count <= GenerationLimits.lineagesPerSource,
            Set(slots.map(\.slot)).count == slots.count else {
            throw invalid(source, "The planner returned an invalid number of roots or repeated slots.")
        }
        let old = Dictionary(uniqueKeysWithValues: source.lineages.map { ($0.id, $0) })
        let retained = Set(slots.compactMap(\.retainedID))
        let retirements = Set(old.keys).subtracting(retained)
        guard Set(removed).count == removed.count, Set(removed) == retirements else {
            throw invalid(source, "The planner did not account for each retired lineage.")
        }
        let policy = RetirementPolicy(counts: counts, findings: findings, source: source)
        if let protected = source.lineages.first(where: {
            retirements.contains($0.id) && !policy.permits($0)
        }) {
            throw GenerationError(
                "retainedLineageConflict", category: .prerequisite, operation: "run", ownerID: protected.id.rawValue,
                path: ["lineages"], reason: "A protected lineage cannot be removed. Removing an edit requires exact counts and a warning.",
                action: "Use compatible counts or review an explicit edit."
            )
        }

        let lineages = try slots.sorted { $0.slot < $1.slot }.map { slot in
            if let id = slot.retainedID {
                guard let lineage = old[id], lineage.slot == slot.slot, lineage.kind == slot.kind else {
                    throw invalid(source, "A retained lineage must keep its source, slot and kind.")
                }
                return lineage
            }
            return try edits.lineage(source: source.id, kind: slot.kind, slot: slot.slot)
        }
        let candidate = try ProjectChanges.replacing(
            source, lineages: lineages, specification: SourceSpec(name: source.specification.name, counts: counts),
            variant: variant
        )
        try ProjectChanges.checkCounts(candidate)
        return candidate
    }

    func invalid(_ source: SourceSnapshot, _ reason: String) -> GenerationError {
        GenerationError(
            "invalidFamilyPlan", category: .failure, operation: "run", ownerID: source.id.rawValue,
            path: ["lineages"], reason: reason, action: "Use a planner that returns a complete family plan."
        )
    }
}
