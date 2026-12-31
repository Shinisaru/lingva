import Foundation
import LingvaGenerator
@testable import lingva

actor RecordingProject: CLIProject {
    enum Event: Equatable, Sendable {
        case accept(ReviewToken)
        case apply(ReviewToken)
        case create(UInt64, [SourceSpec])
        case decide([ChangeID: Decision], ReviewToken)
        case discard(ReviewToken)
        case edit([Edit])
        case inspect
        case open(String)
        case review(ReviewID)
        case run(GenerationRequest, Variation)
        case save(String)
    }

    private(set) var events: [Event] = []

    private let operationError: GenerationError?
    private let pending: Review
    private let saveError: (any Error)?
    private let snapshot: Snapshot

    init(operationError: GenerationError? = nil, saveError: (any Error)? = nil) throws {
        self.operationError = operationError
        self.saveError = saveError
        let source = try SourceID(rawValue: "source-1")
        pending = Review(
            affectedTargets: [],
            changes: [Change(content: .variant(before: 0, after: .max, source: source), decision: nil,
                             id: try ChangeID(rawValue: "change-1"))],
            findings: [], id: try ReviewID(rawValue: "review"), token: try ReviewToken(rawValue: "token")
        )
        snapshot = Snapshot(
            pending: [pending.id],
            pins: VersionPins(algorithms: [:], dataDigests: [:], engine: "test", format: 1, profiles: [:], seedEncoding: "test"),
            projectID: try ProjectID(rawValue: "test"), revision: 1, seed: .max,
            sources: [try SourceSnapshot(creationOrdinal: 1, id: source, lineages: [], specification: SourceSpec(), variant: .max)],
            stages: [], targets: []
        )
    }

    func acceptProposal(_ token: ReviewToken) throws -> Report {
        try record(.accept(token))
        return Report(affectedTargets: [], findings: [])
    }

    func apply(_ token: ReviewToken) throws -> Report {
        try record(.apply(token))
        return Report(affectedTargets: [], findings: [])
    }

    func create(_ seed: UInt64, _ sources: [SourceSpec]) -> Self {
        events.append(.create(seed, sources))
        return self
    }

    func decide(_ choices: [ChangeID: Decision], in token: ReviewToken) throws -> Review {
        try record(.decide(choices, token))
        return pending
    }

    func discard(_ token: ReviewToken) throws -> Report {
        try record(.discard(token))
        return Report(affectedTargets: [], findings: [])
    }

    func inspect() -> Snapshot {
        events.append(.inspect)
        return snapshot
    }

    func open(_ url: URL) -> Self {
        events.append(.open(url.path))
        return self
    }

    func propose(edits: [Edit]) throws -> Review {
        try record(.edit(edits))
        return pending
    }

    func review(_ id: ReviewID) throws -> Review {
        try record(.review(id))
        return pending
    }

    func run(_ request: GenerationRequest, variation: Variation) throws -> Review {
        try record(.run(request, variation))
        return pending
    }

    func save(to archive: URL) throws {
        events.append(.save(archive.path))
        if let saveError { throw saveError }
    }

    private func record(_ event: Event) throws {
        events.append(event)
        if let operationError { throw operationError }
    }
}
