@testable import LingvaGenerator
import os
import XCTest

final class G02FamilyPlanningTests: XCTestCase {
    func testAutomaticRetainsEditedAndProtectedSlotsBeforeUsingVacancies() throws {
        let sourceID = try SourceID(rawValue: "source-1")
        let locked = try lineage(sourceID, slot: 7, kind: .isolate, isProtected: true)
        let edited = try lineage(sourceID, slot: 9, kind: .family, edited: true)
        let authored = try lineage(sourceID, slot: 12, kind: .family, origin: .authored)
        let source = try snapshot(sourceID, [authored, locked, edited])
        let retained = [locked, edited, authored].map { PlannedSlot(kind: $0.kind, retainedID: $0.id, slot: $0.slot) }
        let count = DrawRequest(bound: 2_100, purpose: 0, slot: 0)
        var histogram = [0, 0]
        try (0..<2_100).map { UInt64($0) }.forEach { rank in
            let addsSlot = rank >= 1_400
            let requests: [(DrawRequest, UInt64)] = [(count, rank)] + (addsSlot ? [(.init(bound: 4, purpose: 1, slot: 1), 0)] : [])
            let plan = try checkingDraws(requests) { try FamilyPlanning.plan(source, .automatic(breadth: 0), $0) }
            let added: [PlannedSlot] = addsSlot ? [.init(kind: .isolate, retainedID: nil, slot: 1)] : []
            XCTAssertEqual(plan, .init(findings: [], removed: [], slots: added + retained))
            histogram[addsSlot ? 1 : 0] += 1
        }
        XCTAssertEqual(histogram, [1_400, 700])
        let reversed = try snapshot(sourceID, Array(source.lineages.reversed()))
        let draws = [(count, UInt64(1_400)), (.init(bound: 4, purpose: 1, slot: 1), 0)]
        XCTAssertEqual(
            try checkingDraws(draws) { try FamilyPlanning.plan(source, .automatic(breadth: 0), $0) },
            try checkingDraws(draws) { try FamilyPlanning.plan(reversed, .automatic(breadth: 0), $0) }
        )
    }

    func testAutomaticSlotSelectionAndKindReplacementKeepStableIDs() throws {
        let sourceID = try SourceID(rawValue: "source-1")
        let locked = try lineage(sourceID, slot: 7, kind: .isolate, isProtected: true)
        let same = try lineage(sourceID, slot: 2, kind: .family)
        let replacement = try lineage(sourceID, slot: 4, kind: .isolate)
        let removed = try lineage(sourceID, slot: 5, kind: .family)
        let source = try snapshot(sourceID, [locked, removed, replacement, same])
        let plan = try checkingDraws([
            (.init(bound: 4, purpose: 0, slot: 0), 1), (.init(bound: 700, purpose: 2, slot: 0), 0),
            (.init(bound: 4, purpose: 1, slot: 2), 3), (.init(bound: 4, purpose: 1, slot: 4), 2)
        ]) { try FamilyPlanning.plan(source, .automatic(breadth: 0), $0) }
        XCTAssertEqual(plan, .init(findings: [], removed: [replacement.id, removed.id], slots: [
            .init(kind: .family, retainedID: same.id, slot: 2),
            .init(kind: .family, retainedID: nil, slot: 4),
            .init(kind: .isolate, retainedID: locked.id, slot: 7)
        ]))
    }

    func testCountRejectionsHappenBeforeAnyDraw() throws {
        let sourceID = try SourceID(rawValue: "source-1")
        let locks = try (1...5).map { try lineage(sourceID, slot: UInt64($0), kind: .isolate, isProtected: true) }
        let source = try snapshot(sourceID, Array(locks.reversed()))
        let noDraw: Draw = { _ in throw UnexpectedDraw() }
        XCTAssertThrowsError(try FamilyPlanning.plan(source, .exact(families: 6, isolates: 0), noDraw)) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.category, .prerequisite)
            XCTAssertEqual(failure?.code, "protectedLineageConflict")
            XCTAssertEqual(failure?.operation, "run")
            XCTAssertEqual(failure?.ownerID, locks[0].id.rawValue)
            XCTAssertEqual(failure?.path, ["lineages", "4", "isProtected"])
            XCTAssertTrue(failure?.reason.contains("slot 1") == true)
            XCTAssertTrue(failure?.action.contains("0 families and 5 isolates") == true)
            XCTAssertTrue(failure?.action.contains("unlocking") == true)
        }
        XCTAssertThrowsError(try FamilyPlanning.plan(source, .automatic(breadth: 0), noDraw)) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.code, "protectedLineageConflict")
            XCTAssertEqual(failure?.ownerID, locks[4].id.rawValue)
            XCTAssertEqual(failure?.path, ["lineages", "0", "isProtected"])
            XCTAssertTrue(failure?.action.contains("above zero") == true)
        }
        let edited = try (1...9).map { try lineage(sourceID, slot: UInt64($0), kind: .family, edited: true) }
        let editedSource = try snapshot(sourceID, edited)
        XCTAssertThrowsError(try FamilyPlanning.plan(editedSource, .automatic(breadth: 100), noDraw)) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.category, .prerequisite)
            XCTAssertEqual(failure?.code, "retainedLineagesExceedBreadth")
            XCTAssertEqual(failure?.path, ["counts", "automatic", "breadth"])
            XCTAssertTrue(failure?.action.contains("at least 9 families") == true)
        }
        let invalid: [RootCounts] = [
            .exact(families: 0, isolates: 0), .exact(families: .max, isolates: .max),
            .exact(families: 1, isolates: 256), .exact(families: .min, isolates: 1),
            .automatic(breadth: -1), .automatic(breadth: 101)
        ]
        try invalid.forEach { counts in
            XCTAssertThrowsError(try FamilyPlanning.plan(source, counts, noDraw)) {
                let failure = $0 as? GenerationError
                XCTAssertEqual(failure?.category, .input)
                XCTAssertEqual(failure?.code, "invalidValue")
                XCTAssertEqual(failure?.ownerID, sourceID.rawValue)
            }
        }
    }

    func testExactAllocatesOnlyFreeSlotsAndPrioritizesCompatibleEdits() throws {
        let sourceID = try SourceID(rawValue: "source-1")
        let freeGenerated = try lineage(sourceID, slot: 2, kind: .isolate)
        let edited = try lineage(sourceID, slot: 5, kind: .isolate, edited: true)
        let authored = try lineage(sourceID, slot: 8, kind: .family, origin: .authored)
        let locked = try lineage(sourceID, slot: 7, kind: .isolate, isProtected: true)
        let manualRemoval = try lineage(sourceID, slot: 9, kind: .isolate, edited: true)
        let source = try snapshot(sourceID, [locked, manualRemoval, freeGenerated, authored, edited])
        let noDraw: Draw = { _ in throw UnexpectedDraw() }
        let plan = try FamilyPlanning.plan(source, .exact(families: 2, isolates: 2), noDraw)
        XCTAssertEqual(plan.slots, [
            .init(kind: .family, retainedID: nil, slot: 1),
            .init(kind: .isolate, retainedID: edited.id, slot: 5),
            .init(kind: .isolate, retainedID: locked.id, slot: 7),
            .init(kind: .family, retainedID: authored.id, slot: 8)
        ])
        XCTAssertEqual(plan.removed, [freeGenerated.id, manualRemoval.id])
        let finding = try XCTUnwrap(plan.findings.first)
        XCTAssertEqual(plan.findings.count, 1)
        XCTAssertEqual(finding.ownerID, manualRemoval.id.rawValue)
        XCTAssertEqual(finding.path, ["lineages", "1"])
        XCTAssertEqual(finding.severity, .warning)
        XCTAssertEqual(finding.step.id, "taxonomy.families")
        XCTAssertEqual(source.lineages.map(\.id), [locked, manualRemoval, freeGenerated, authored, edited].map(\.id))
    }

    func testExactMinimumMaximumAndFamiliesBeforeIsolates() throws {
        let sourceID = try SourceID(rawValue: "source-1")
        let source = try snapshot(sourceID, [])
        let noDraw: Draw = { _ in throw UnexpectedDraw() }
        let isolate = try FamilyPlanning.plan(source, .exact(families: 0, isolates: 1), noDraw)
        XCTAssertEqual(isolate, .init(findings: [], removed: [], slots: [.init(kind: .isolate, retainedID: nil, slot: 1)]))
        let maximum = try FamilyPlanning.plan(source, .exact(families: 128, isolates: 128), noDraw)
        XCTAssertEqual(maximum.slots.map(\.slot), (1...256).map { UInt64($0) })
        XCTAssertEqual(maximum.slots.map(\.kind), Array(repeating: .family, count: 128) + Array(repeating: .isolate, count: 128))
        XCTAssertTrue(maximum.slots.allSatisfy { $0.retainedID == nil })
        let locked = try lineage(sourceID, slot: 7, kind: .isolate, isProtected: true)
        let withGap = try snapshot(sourceID, [locked])
        XCTAssertEqual(try FamilyPlanning.plan(withGap, .exact(families: 0, isolates: 1), noDraw).slots,
                       [.init(kind: .isolate, retainedID: locked.id, slot: 7)])
    }

    func testOutOfBoundsDrawDiagnosesProviderAndThrownErrorsPropagate() throws {
        let source = try snapshot(SourceID(rawValue: "source-1"), [])
        let invalid: Draw = { $0.bound }
        XCTAssertThrowsError(try FamilyPlanning.plan(source, .automatic(breadth: 0), invalid)) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.category, .failure)
            XCTAssertEqual(failure?.code, "drawOutOfBounds")
            XCTAssertEqual(failure?.path, ["draw", "value"])
            XCTAssertEqual(failure?.ownerID, source.id.rawValue)
        }
        let broken: Draw = { _ in throw UnexpectedDraw() }
        XCTAssertThrowsError(try FamilyPlanning.plan(source, .automatic(breadth: 0), broken)) {
            XCTAssertTrue($0 is UnexpectedDraw)
        }
    }
}

private extension G02FamilyPlanningTests {
    struct UnexpectedDraw: Error {}

    func checkingDraws(
        _ expected: [(DrawRequest, UInt64)], _ evaluate: (Draw) throws -> FamilyPlan, file: StaticString = #filePath, line: UInt = #line
    ) throws -> FamilyPlan {
        let next = OSAllocatedUnfairLock(initialState: 0)
        let plan = try evaluate { request in
            try next.withLock { index in
                guard expected.indices.contains(index), expected[index].0 == request else { throw UnexpectedDraw() }
                defer { index += 1 }
                return expected[index].1
            }
        }
        XCTAssertEqual(next.withLock { $0 }, expected.count, file: file, line: line)
        return plan
    }

    func lineage(
        _ source: SourceID, slot: UInt64, kind: LineageKind, edited: Bool = false,
        isProtected: Bool = false, origin: LineageOrigin = .generated
    ) throws -> Lineage {
        try .init(
            hasManualEdits: edited, id: LineageID(rawValue: "root-\(slot)"), isProtected: isProtected, kind: kind,
            label: "Lineage \(slot)", origin: origin, slot: slot, source: source
        )
    }

    func snapshot(_ id: SourceID, _ lineages: [Lineage]) throws -> SourceSnapshot {
        try .init(creationOrdinal: 1, id: id, lineages: lineages, specification: SourceSpec(), variant: 0)
    }
}
