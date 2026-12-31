public struct Change: Codable, Equatable, Sendable {
    public let content: ReviewedChange
    public let decision: Decision?
    public let id: ChangeID

    public init(
        content: ReviewedChange,
        decision: Decision?,
        id: ChangeID
    ) {
        self.content = content
        self.decision = decision
        self.id = id
    }
}

public enum Decision: Codable, Equatable, Sendable { case accept, reject, replace(Edit) }

public enum Edit: Codable, Equatable, Sendable {
    case addLineage(to: SourceID, kind: LineageKind, label: String)
    case protectLineage(LineageID, Bool)
    case removeLineage(LineageID)
    case renameLineage(LineageID, String)
    case renameSource(SourceID, String)
}

public struct Finding: Codable, Equatable, Sendable {
    public let code: String
    public let ownerID: String
    public let path: [String]
    public let reason: String
    public let severity: Severity
    public let step: GenerationStep

    public init(
        code: String,
        ownerID: String,
        path: [String],
        reason: String,
        severity: Severity,
        step: GenerationStep
    ) {
        self.code = code
        self.ownerID = ownerID
        self.path = path
        self.reason = reason
        self.severity = severity
        self.step = step
    }
}

public struct Report: Codable, Equatable, Sendable {
    public let affectedTargets: [TargetID]
    public let findings: [Finding]

    public init(
        affectedTargets: [TargetID],
        findings: [Finding]
    ) {
        self.affectedTargets = affectedTargets
        self.findings = findings
    }
}

public struct Review: Codable, Equatable, Sendable {
    public let affectedTargets: [TargetID]
    public let changes: [Change]
    public let findings: [Finding]
    public let id: ReviewID
    public let sources: [ReviewSource]?
    public let token: ReviewToken

    public init(
        affectedTargets: [TargetID],
        changes: [Change],
        findings: [Finding],
        id: ReviewID,
        sources: [ReviewSource]? = nil,
        token: ReviewToken
    ) {
        self.affectedTargets = affectedTargets
        self.changes = changes
        self.findings = findings
        self.id = id
        self.sources = sources
        self.token = token
    }
}

/// Inputs at the time of a generation review, including sources with no proposed changes.
public struct ReviewSource: Codable, Equatable, Sendable {
    public let counts: RootCounts
    public let id: SourceID
    public let protectedIDs: [LineageID]
    public let variant: UInt64

    public init(counts: RootCounts, id: SourceID, protectedIDs: [LineageID], variant: UInt64) {
        self.counts = counts
        self.id = id
        self.protectedIDs = protectedIDs
        self.variant = variant
    }
}

public enum ReviewedChange: Codable, Equatable, Sendable {
    case insertion(Lineage)
    case removal(Lineage)
    case modification(before: Lineage, after: Lineage)
    case settings(before: SourceSpec, after: SourceSpec, source: SourceID)
    case variant(before: UInt64, after: UInt64, source: SourceID)
}

public enum Severity: Codable, Equatable, Sendable { case information, warning, blocker }

public struct Snapshot: Codable, Equatable, Sendable {
    public let pending: [ReviewID]
    public let pins: VersionPins
    public let projectID: ProjectID
    public let revision: UInt64
    public let seed: UInt64
    public let sources: [SourceSnapshot]
    public let stages: [StageID]
    public let targets: [TargetID]

    public init(
        pending: [ReviewID],
        pins: VersionPins,
        projectID: ProjectID,
        revision: UInt64,
        seed: UInt64,
        sources: [SourceSnapshot],
        stages: [StageID],
        targets: [TargetID]
    ) {
        self.pending = pending
        self.pins = pins
        self.projectID = projectID
        self.revision = revision
        self.seed = seed
        self.sources = sources
        self.stages = stages
        self.targets = targets
    }
}

public struct VersionPins: Codable, Equatable, Sendable {
    public let algorithms: [String: String]
    public let dataDigests: [String: String]
    public let engine: String
    public let format: Int
    public let profiles: [String: String]
    public let seedEncoding: String

    public init(
        algorithms: [String: String],
        dataDigests: [String: String],
        engine: String,
        format: Int,
        profiles: [String: String],
        seedEncoding: String
    ) {
        self.algorithms = algorithms
        self.dataDigests = dataDigests
        self.engine = engine
        self.format = format
        self.profiles = profiles
        self.seedEncoding = seedEncoding
    }
}
