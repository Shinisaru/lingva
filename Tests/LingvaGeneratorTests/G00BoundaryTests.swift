import Foundation
@testable import LingvaGenerator
import XCTest

final class G00BoundaryTests: XCTestCase {
    func testInjectedPlannerCanRetainAnIsolateAcrossAGap() throws {
        let id = try SourceID(rawValue: "elves")
        let root = try Lineage(
            hasManualEdits: true, id: LineageID(rawValue: "elves:7"), isProtected: true, kind: .isolate,
            label: "Island", origin: .authored, slot: 7, source: id
        )
        let specification = try SourceSpec(counts: .exact(families: 0, isolates: 1))
        let source = try SourceSnapshot(
            creationOrdinal: 1, id: id, lineages: [root], specification: specification, variant: 0
        )
        let planner: FamilyPlanner = { input, settings, _ in
            try settings.validate()
            let slots = input.lineages.map { PlannedSlot(kind: $0.kind, retainedID: $0.id, slot: $0.slot) }
            return FamilyPlan(findings: [], removed: [], slots: slots)
        }
        let plan = try planner(source, specification.counts) { _ in
            throw GenerationError.invalid("draw", "Exact counts require no draws.")
        }
        XCTAssertEqual(plan.slots, [PlannedSlot(kind: .isolate, retainedID: root.id, slot: 7)])
    }

    @MainActor
    func testPreparedSaveUsesOpenedBytes() async throws {
        let url = URL(fileURLWithPath: "test.lingva")
        let baseline = Data([1, 2, 3])
        let storage = DraftStorage(
            prepare: { _, payload, expected in
                guard expected == baseline else { throw GenerationError.invalid("baseline", "Stale file") }
                return PreparedDraft(cancel: {}, commit: { baseline + payload })
            },
            read: { _ in OpenedDraft(archive: baseline, payload: Data("{}".utf8)) }
        )
        let opened = try await storage.read(url)
        let prepared = try await storage.prepare(url, opened.payload, opened.archive)
        XCTAssertEqual(try prepared.commit(), baseline + opened.payload)
    }
}
