import Foundation

public extension GenerationProject {
    /// Start an unsaved draft. An empty source list creates one automatic source.
    init(seed: UInt64, sources: [SourceSpec] = []) throws {
        try self.init(seed: seed, sources: sources, planner: FamilyPlanning.plan, storage: .live)
    }

    /// Reopen a draft, retaining its exact archive bytes for the next same-path save.
    static func open(from archive: URL) async throws -> GenerationProject {
        try await open(from: archive, planner: FamilyPlanning.plan, storage: .live)
    }
}
