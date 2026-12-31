import Foundation

/// A slot is retained only when the identity and kind survive unchanged.
struct PlannedSlot: Equatable, Sendable {
    let kind: LineageKind
    let retainedID: LineageID?
    let slot: UInt64
}

struct FamilyPlan: Equatable, Sendable {
    let findings: [Finding]
    let removed: [LineageID]
    let slots: [PlannedSlot]
}

struct DrawRequest: Equatable, Sendable {
    let bound: UInt64
    let purpose: UInt64
    let slot: UInt64
}

typealias Draw = @Sendable (DrawRequest) throws -> UInt64
typealias FamilyPlanner = @Sendable (SourceSnapshot, RootCounts, Draw) throws -> FamilyPlan

/// The project owns record encoding and validation. The archive owns framing, integrity and publication.
struct OpenedDraft: Sendable {
    let archive: Data
    let payload: Data
}

/// Dispose of an unpublished file on cancellation or failure. Commit synchronously inside the actor.
struct PreparedDraft: Sendable {
    let cancel: @Sendable () -> Void
    let commit: @Sendable () throws -> Data
}

struct DraftStorage: Sendable {
    let prepare: @Sendable (_ destination: URL, _ payload: Data, _ expectedArchive: Data?) async throws -> PreparedDraft
    let read: @Sendable (URL) async throws -> OpenedDraft
}
