import Foundation

struct ProjectRecord: Codable, Equatable, Sendable {
    static let currentPins = VersionPins(
        algorithms: ["taxonomy.families": "1"],
        dataDigests: ["families.calibration": "a9c55f7b393545690b4c30d296a02f335a91a1af323b2d37db7b0b4517247e99"],
        engine: "1", format: 1, profiles: ["families": "1"], seedEncoding: "rng1"
    )

    let finalizedFiles: [String]
    let format: Int
    let initialSources: [SourceSpec]
    let projectID: ProjectID
    let requiredFeatures: [String]
    let seed: UInt64
    var counters = ProjectCounters()
    var pins: VersionPins
    var reviews: [ProjectReview]
    var revision: UInt64
    var sources: [ProjectSource]
    var upgrades: [ProjectUpgradeRecord]

    init(seed: UInt64, sources: [SourceSpec], pins: VersionPins) throws {
        if sources.count > GenerationLimits.sources {
            throw GenerationError.invalid("sources", "Supply at most \(GenerationLimits.sources) sources.")
        }
        let projectID = try ProjectID(rawValue: "project-\(UUID().uuidString.lowercased())")
        let specifications = try sources.isEmpty ? [SourceSpec()] : sources
        self.finalizedFiles = []
        self.format = 1
        self.initialSources = specifications
        self.pins = pins
        self.projectID = projectID
        self.requiredFeatures = []
        self.reviews = []
        self.revision = 0
        self.seed = seed
        self.sources = try Self.initialState(specifications, projectID: projectID)
        self.upgrades = []
    }

    static func decode(_ payload: Data) throws -> Self {
        // Check the header before decoding a format that may have another shape.
        let header = try DraftHeader.decode(payload)
        if header.format != 1 {
            throw invalid(["format"], "Unsupported project format \(header.format).", code: "unsupportedFormat")
        }
        if let required = header.requiredFeatures, !required.isEmpty {
            throw invalid(["requiredFeatures"], "This project requires an unsupported feature.", code: "unsupportedFeature")
        }
        let record = try GeneratorJSON.decode(Self.self, from: payload)
        try record.validate()
        return record
    }

    static func initialState(_ specifications: [SourceSpec], projectID: ProjectID) throws -> [ProjectSource] {
        try specifications.enumerated().map { index, specification in
            let ordinal = UInt64(index + 1)
            let id: SourceID = try ProjectCounters.id(projectID, kind: "source", number: ordinal)
            return try ProjectSource(
                revision: 0,
                snapshot: SourceSnapshot(creationOrdinal: ordinal, id: id, lineages: [], specification: specification, variant: 0)
            )
        }
    }

    static func invalid(_ path: [String], _ reason: String, code: String = "invalidProject") -> GenerationError {
        GenerationError(
            code, operation: "open", path: path, reason: reason,
            action: "Use a supported draft archive with its original project records."
        )
    }

    mutating func advance() throws -> UInt64 {
        revision = try ProjectCounters.increment(revision)
        return revision
    }

    func encode() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(self)
        if payload.count > GenerationLimits.payloadBytes {
            throw GenerationError.invalid("project", "The project payload exceeds the draft size limit.")
        }
        return payload
    }

    func snapshot() -> Snapshot {
        Snapshot(
            pending: reviews.filter { $0.closure == nil }.map { $0.current.review.id },
            pins: pins, projectID: projectID, revision: revision, seed: seed, sources: sources.map(\.snapshot),
            stages: [], targets: []
        )
    }
}

struct ProjectCounters: Codable, Equatable, Sendable {
    var nextChange: UInt64 = 1
    var nextLineage: UInt64 = 1
    var nextReview: UInt64 = 1
    var nextToken: UInt64 = 1

    static func id<Domain>(_ project: ProjectID, kind: String, number: UInt64) throws -> GenerationIdentifier<Domain> {
        try GenerationIdentifier(rawValue: "\(project.rawValue):\(kind):\(number)")
    }

    static func increment(_ value: UInt64) throws -> UInt64 {
        let (next, overflow) = value.addingReportingOverflow(1)
        if overflow { throw GenerationError.invalid("counter", "This project has exhausted an allocation counter.") }
        return next
    }

    static func number<Domain>(of id: GenerationIdentifier<Domain>, project: ProjectID, kind: String) -> UInt64? {
        let prefix = "\(project.rawValue):\(kind):"
        guard id.rawValue.hasPrefix(prefix) else { return nil }
        let suffix = id.rawValue.dropFirst(prefix.count)
        guard let number = UInt64(suffix), number > 0, String(number) == suffix else { return nil }
        return number
    }

    static func tokenNumber(_ token: ReviewToken, project: ProjectID) -> UInt64? {
        let prefix = "\(project.rawValue):token:"
        guard token.rawValue.hasPrefix(prefix) else { return nil }
        let fields = token.rawValue.dropFirst(prefix.count).split(separator: ":", omittingEmptySubsequences: false)
        guard fields.count == 2, let number = UInt64(fields[0]), number > 0, String(number) == fields[0],
            let nonce = UUID(uuidString: String(fields[1])), nonce.uuidString.lowercased() == fields[1] else { return nil }
        return number
    }

    mutating func change(_ project: ProjectID) throws -> ChangeID {
        try Self.take(&nextChange, project: project, kind: "change")
    }

    mutating func lineage(_ project: ProjectID) throws -> LineageID {
        try Self.take(&nextLineage, project: project, kind: "lineage")
    }

    mutating func review(_ project: ProjectID) throws -> ReviewID {
        try Self.take(&nextReview, project: project, kind: "review")
    }

    mutating func token(_ project: ProjectID) throws -> ReviewToken {
        let nonce = UUID().uuidString.lowercased()
        let token = try ReviewToken(rawValue: "\(project.rawValue):token:\(nextToken):\(nonce)")
        nextToken = try Self.increment(nextToken)
        return token
    }

    private static func take<Domain>(
        _ next: inout UInt64, project: ProjectID, kind: String
    ) throws -> GenerationIdentifier<Domain> {
        let id: GenerationIdentifier<Domain> = try Self.id(project, kind: kind, number: next)
        next = try increment(next)
        return id
    }
}

struct ProjectReview: Codable, Equatable, Sendable {
    let dependencies: [ProjectSource]
    let origin: ProjectReviewOrigin
    let pins: VersionPins
    var closure: ProjectReviewClosure?
    var versions: [ProjectReviewVersion]
}

extension ProjectReview {
    var current: ProjectReviewVersion { versions[versions.count - 1] }

    // Derive the public context from the original dependencies, even after subsequent edits.
    var presentedReview: Review {
        let review = current.review
        let sources: [ReviewSource]?
        switch origin {
        case .authored:
            sources = nil
        case .generation(let request, let variation):
            sources = dependencies.map { dependency in
                let source = dependency.snapshot
                return ReviewSource(
                    counts: request.counts ?? source.specification.counts, id: source.id,
                    protectedIDs: source.lineages.filter(\.isProtected).map(\.id), variant: variation.resolved(for: source)
                )
            }
        }
        let changes = closure?.acceptedAll == true
            ? review.changes.map { Change(content: $0.content, decision: .accept, id: $0.id) }
            : review.changes
        return Review(
            affectedTargets: review.affectedTargets, changes: changes, findings: review.findings,
            id: review.id, sources: sources, token: review.token
        )
    }
}

struct ProjectReviewClosure: Codable, Equatable, Sendable {
    enum Status: String, Codable, Sendable { case applied, discarded, invalidated }

    let acceptedAll: Bool?
    let revision: UInt64
    let status: Status
}

enum ProjectReviewOrigin: Codable, Equatable, Sendable {
    case authored([Edit])
    case generation(GenerationRequest, Variation)
}

extension ProjectReviewOrigin {
    var usesPlanner: Bool {
        switch self {
        case .generation: true
        case .authored: false
        }
    }
}

struct ProjectReviewVersion: Codable, Equatable, Sendable {
    let replacements: [ProjectReplacement]
    let review: Review
    let revision: UInt64
}

extension ProjectReviewVersion {
    func candidate(in dependencies: [ProjectSource], acceptingAll: Bool, projectID: ProjectID) throws -> [SourceSnapshot] {
        var candidate = dependencies.map(\.snapshot)
        let reservations = Dictionary(uniqueKeysWithValues: replacements.map { ($0.id, $0) })
        var edits = ProjectChanges(counters: ProjectCounters(), projectID: projectID)
        let selections = try review.changes.enumerated().compactMap { index, change -> ResolvedProjectChoice? in
            let action: ResolvedProjectEdit
            let decision = acceptingAll ? .accept : change.decision
            switch decision {
            case .accept:
                action = .original(change.content)
            case .replace(let edit):
                guard let reservation = reservations[change.id] else {
                    throw GenerationError.invalid("replacements", "Every replacement needs its recorded reservation.")
                }
                action = .replacement(edit, insertedID: reservation.insertedID)
            case .reject:
                return nil
            case nil:
                throw GenerationError(
                    "undecidedChange", category: .prerequisite, operation: "apply", ownerID: change.id.rawValue,
                    path: ["changes"], reason: "A change still needs a decision.",
                    action: "Accept, reject or replace each change before applying."
                )
            }
            return ResolvedProjectChoice(action: action, index: index, source: change.content.sourceID)
        }
        let ordered = selections.sorted { ($0.action.priority, $0.index) < ($1.action.priority, $1.index) }
        try ordered.forEach { try $0.action.apply(to: &candidate, using: &edits) }

        let bySource = Dictionary(uniqueKeysWithValues: candidate.map { ($0.id, $0) })
        if let conflict = selections.first(where: { choice in
            guard let source = bySource[choice.source] else { return true }
            return !choice.action.isSatisfied(by: source)
        }) {
            throw GenerationError(
                "conflictingDecisions", category: .prerequisite, operation: "apply", ownerID: conflict.source.rawValue,
                path: ["changes", String(conflict.index), "decision"],
                reason: "The result would overwrite an accepted or replacement decision.",
                action: "Revise the conflicting choices and apply again."
            )
        }
        try zip(dependencies, candidate).forEach { old, new in
            let before = old.snapshot
            if before.lineages.map(\.kind) != new.lineages.map(\.kind) ||
                before.specification.counts != new.specification.counts || before.variant != new.variant {
                try ProjectChanges.checkCounts(new)
            }
        }
        return candidate
    }
}

struct ProjectReplacement: Codable, Equatable, Sendable {
    let id: ChangeID
    let insertedID: LineageID?
}

struct ProjectSource: Codable, Equatable, Sendable {
    let revision: UInt64
    let snapshot: SourceSnapshot
}

struct ProjectUpgradeRecord: Codable, Equatable, Sendable {
    let after: VersionPins
    let before: VersionPins
    let findings: [Finding]
    let revision: UInt64
}

extension ProjectUpgradeRecord {
    func invalidates(_ origin: ProjectReviewOrigin) -> Bool {
        before.engine != after.engine || origin.usesPlanner
    }
}

private struct ResolvedProjectChoice {
    let action: ResolvedProjectEdit
    let index: Int
    let source: SourceID
}

private enum ResolvedProjectEdit {
    case original(ReviewedChange)
    case replacement(Edit, insertedID: LineageID?)
}

private extension ResolvedProjectEdit {
    // Retire occupied slots first and apply new locks after edits to initially unlocked roots.
    var priority: Int {
        switch self {
        case .original(.removal), .replacement(.removeLineage, _): 0
        case .original(let change): Self.protectionEdit(for: change) == nil ? 1 : 3
        case .replacement(.protectLineage, _): 3
        case .replacement: 2
        }
    }

    static func protectionEdit(for change: ReviewedChange) -> Edit? {
        switch change {
        case .modification(let before, let after)
            where before.label == after.label && before.hasManualEdits == after.hasManualEdits &&
                before.isProtected != after.isProtected:
            .protectLineage(before.id, after.isProtected)
        default:
            nil
        }
    }

    func apply(to sources: inout [SourceSnapshot], using edits: inout ProjectChanges) throws {
        switch self {
        case .original(let change):
            if let protection = Self.protectionEdit(for: change) {
                try edits.editing(protection, in: &sources)
            } else {
                try ProjectChanges.apply(change, to: &sources)
            }
        case .replacement(let edit, let insertedID):
            if let change = try edits.editChange(edit, in: sources, reservedID: insertedID) {
                try ProjectChanges.apply(change, to: &sources)
            }
        }
    }

    func isSatisfied(by source: SourceSnapshot) -> Bool {
        func lineage(_ id: LineageID) -> Lineage? {
            source.lineages.first { $0.id == id }
        }

        // Test modified fields independently so a count change and a rename can coexist.
        switch self {
        case .original(.insertion(let inserted)):
            return lineage(inserted.id) == inserted
        case .original(.removal(let removed)):
            return lineage(removed.id) == nil
        case .original(.modification(let before, let after)):
            guard let result = lineage(after.id) else { return false }
            return (before.label == after.label || result.label == after.label) &&
                (before.isProtected == after.isProtected || result.isProtected == after.isProtected) &&
                (before.hasManualEdits == after.hasManualEdits || result.hasManualEdits == after.hasManualEdits)
        case .original(.settings(let before, let after, _)):
            return (before.name == after.name || source.specification.name == after.name) &&
                (before.counts == after.counts || source.specification.counts == after.counts)
        case .original(.variant(_, let after, _)):
            return source.variant == after
        case .replacement(.addLineage(_, let kind, let label), let insertedID):
            guard let insertedID, let result = lineage(insertedID) else { return false }
            return result.kind == kind && result.label == label && result.origin == .authored
        case .replacement(.protectLineage(let id, let isProtected), _):
            return lineage(id)?.isProtected == isProtected
        case .replacement(.removeLineage(let id), _):
            return lineage(id) == nil
        case .replacement(.renameLineage(let id, let label), _):
            return lineage(id)?.label == label
        case .replacement(.renameSource(_, let name), _):
            return source.specification.name == name
        }
    }
}

private struct DraftHeader: Decodable {
    let format: Int
    let requiredFeatures: [String]?

    static func decode(_ payload: Data) throws -> Self {
        try GeneratorJSON.validate(payload)
        do {
            return try JSONDecoder().decode(Self.self, from: payload)
        } catch {
            throw ProjectRecord.invalid(["format"], "Expected a draft format and required-features array.")
        }
    }
}
