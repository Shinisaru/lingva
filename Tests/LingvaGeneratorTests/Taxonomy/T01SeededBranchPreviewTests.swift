import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T01SeededBranchPreviewTests: XCTestCase {
    func testFreshAndReopenedProjectsMatchIndependentTracesAtEveryRate() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("seeded.lingvagen")
        let first = try await acceptedProject(named: "First")
        let fresh = try await acceptedProject(named: "Fresh")
        let firstRecord = try await validatedRecord(first)
        let freshRecord = try await validatedRecord(fresh)
        try await first.save(to: archive)
        let saved = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let reopenedRecord = try await validatedRecord(reopened)
        XCTAssertEqual(firstRecord, reopenedRecord)

        let ids = try rootIDs(firstRecord)
        let freshIDs = try rootIDs(freshRecord)
        XCTAssertNotEqual(firstRecord.projectID, freshRecord.projectID)
        XCTAssertTrue(Set(ids).isDisjoint(with: freshIDs))
        let cases: [(Rate, [(Route, UInt64)], [(Route, UInt64)])] = [
            (.oneHalf, [(.left, 1), (.right, 0), (.rightLeft, 1), (.rightRight, 1)],
             [(.left, 0), (.leftLeft, 1), (.leftRight, 1), (.right, 1)]),
            (.oneQuarter, [(.left, 1), (.right, 0), (.rightLeft, 1), (.rightRight, 1)],
             [(.left, 0), (.leftLeft, 3), (.leftRight, 3), (.right, 1)]),
            (.oneEighth, [(.left, 5), (.right, 4)], [(.left, 0), (.leftLeft, 7), (.leftRight, 7), (.right, 5)])
        ]
        try cases.forEach { rate, firstTrace, secondTrace in
            let original = try preview(firstRecord, roots: ids, rate: rate)
            let restored = try preview(reopenedRecord, roots: Array(ids.reversed()), rate: rate)
            let other = try preview(freshRecord, roots: [freshIDs[1], freshIDs[0], freshIDs[2]], rate: rate)
            XCTAssertEqual(original.seed, 42)
            XCTAssertEqual(original.roots.map(\.id), ids)
            XCTAssertEqual(restored.roots.map(\.id), Array(ids.reversed()))
            XCTAssertEqual(other.roots.map(\.id), [freshIDs[1], freshIDs[0], freshIDs[2]])

            let expectations = [firstTrace, secondTrace, []]
            try ids.indices.forEach { index in
                let base = try XCTUnwrap(original.roots.first { $0.id == ids[index] })
                let reopened = try XCTUnwrap(restored.roots.first { $0.id == ids[index] })
                let independent = try XCTUnwrap(other.roots.first { $0.id == freshIDs[index] })
                XCTAssertEqual(base, reopened)
                XCTAssertEqual(base.draws, draws(expectations[index], bound: rate.rawValue, variant: 4))
                XCTAssertEqual(base.birth, .init(birthSlot: 1, occurrence: 1, sourceOrdinal: UInt64(index + 1)))
                XCTAssertEqual(independent.birth, base.birth)
                XCTAssertEqual(independent.snapshot, base.snapshot)
                XCTAssertEqual(independent.draws, base.draws)
                XCTAssertEqual(independent.kind, base.kind)
            }

            let right = try branchID(in: original, root: ids[0], path: [.right])
            let otherRight = try branchID(in: other, root: freshIDs[0], path: [.right])
            let firstRetry = try original.retry(selectedID: right)
            let secondRetry = try other.retry(selectedID: otherRight)
            XCTAssertEqual(firstRetry.replay, secondRetry.replay)
            XCTAssertEqual(firstRetry.structural.scope, [.right])
            XCTAssertEqual(firstRetry.structural.trial, secondRetry.structural.trial)
        }
        XCTAssertEqual(try Data(contentsOf: archive), saved)
        let current = try await validatedRecord(reopened)
        XCTAssertEqual(current, firstRecord)
    }

    func testInvalidSelectionAndFailedAllocationLeaveAcceptedDraftIntact() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("accepted.lingvagen")
        let owner = try await acceptedProject(named: "Saved")
        try await owner.save(to: archive)
        let saved = try Data(contentsOf: archive)
        let loaded = try await GenerationProject.open(from: archive)
        let accepted = try await validatedRecord(loaded)
        let originalState = await loaded.inspect()
        let ids = try rootIDs(accepted)
        let settings = SeededBranchPreview.Settings(splitRate: .oneQuarter, rootVariant: 4)
        let marker = AllocationRefusal()
        var requested: [BranchRouteBindings.Route] = []
        XCTAssertThrowsError(try SeededBranchPreview.make(record: accepted, rootIDs: [ids[0]], settings: settings) { route in
            requested.append(route)
            if requested.count == 2 { throw marker }
            return provisionalID(route)
        }) { error in
            XCTAssertEqual(error as? AllocationRefusal, marker)
        }
        XCTAssertEqual(requested.map(\.rootID), [ids[0].rawValue, ids[0].rawValue])
        XCTAssertEqual(requested.map(\.path), [[.left], [.right]])
        assertError("duplicateAutomaticBranchID", path: ["roots", "0", "routes", "R", "branchID"]) {
            try SeededBranchPreview.make(record: accepted, rootIDs: [ids[0]], settings: settings) { _ in "shared" }
        }

        let original = try preview(accepted, roots: [ids[0], ids[2]])
        [ids[1].rawValue, "unknown"].forEach { id in
            assertError("unknownRetryTaxon", path: ["selectedID"]) { try original.retry(selectedID: id) }
        }
        assertError("invalidValue", path: ["variant"]) { try original.retry(selectedID: ids[0].rawValue, variation: .alternative(0)) }
        let empty = try SeededBranchPreview.make(record: accepted, rootIDs: [], settings: settings) { _ in throw marker }
        XCTAssertTrue(empty.roots.isEmpty)
        XCTAssertTrue(empty.automatic.nodes.isEmpty)
        XCTAssertEqual(try Data(contentsOf: archive), saved)
        let after = try await validatedRecord(loaded)
        let afterState = await loaded.inspect()
        XCTAssertEqual(after, accepted)
        XCTAssertEqual(afterState, originalState)
        XCTAssertEqual(try preview(after, roots: [ids[0], ids[2]]).roots, original.roots)
    }

    func testIsolateAndDepthThreeSelectionsUseNoDraws() async throws {
        let project = try await acceptedProject(named: "Terminals")
        let record = try await validatedRecord(project)
        let ids = try rootIDs(record)
        let marker = AllocationRefusal()
        let isolate = try SeededBranchPreview.make(
            record: record, rootIDs: [ids[2]], settings: .init(splitRate: .oneHalf, rootVariant: 9)
        ) { _ in throw marker }
        let isolateRoot = try XCTUnwrap(isolate.roots.first)
        XCTAssertTrue(isolateRoot.draws.isEmpty)
        XCTAssertEqual(isolate.automatic.roots.first?.terminals, [.lineage(ids[2])])
        let isolateRetry = try isolate.retry(selectedID: ids[2].rawValue, variation: .alternative(10))
        XCTAssertTrue(isolateRetry.replay.draws.isEmpty)
        XCTAssertEqual(isolateRetry.replay.proposed, isolateRoot.snapshot)
        XCTAssertEqual(isolateRetry.structural.scope, [])
        XCTAssertEqual(isolateRetry.structural.trial.shape, .terminal)

        let family = try preview(record, roots: [ids[0]], variant: 9)
        let path: [ScopedBranchTrial.Direction] = [.right, .left, .left]
        let terminal = try branchID(in: family, root: ids[0], path: path)
        let terminalRetry = try family.retry(selectedID: terminal, variation: .alternative(11))
        XCTAssertEqual(terminalRetry.structural.scope, path)
        XCTAssertEqual(terminalRetry.structural.trial.scopedShape, .terminal)
        XCTAssertTrue(terminalRetry.replay.draws.isEmpty)
        XCTAssertTrue(terminalRetry.replay.retiredVariants.isEmpty)
        XCTAssertEqual(terminalRetry.replay.proposed, family.roots.first?.snapshot)
        XCTAssertEqual(terminalRetry.structural.differences.map(\.previousID), [terminal])
    }

    func testReplacementBirthAndUnrelatedAcceptedEditsRemainIndependent() async throws {
        let project = try await acceptedProject(named: "History")
        let initial = try await validatedRecord(project)
        let oldIDs = try rootIDs(initial)
        let first = try preview(initial, roots: oldIDs)
        let secondSource = try XCTUnwrap(initial.sources.dropFirst().first?.snapshot.id)
        let rename = try await project.propose(edits: [.renameSource(secondSource, "Renamed")])
        _ = try await project.acceptProposal(rename.token)
        let edited = try await validatedRecord(project)
        XCTAssertEqual(try preview(edited, roots: oldIDs).roots, first.roots)

        let firstSource = try XCTUnwrap(initial.sources.first?.snapshot.id)
        let isolate = try await project.run(.families(for: firstSource, counts: .exact(families: 0, isolates: 1)))
        _ = try await project.acceptProposal(isolate.token)
        let regrowth = try await project.run(.families(for: firstSource, counts: .exact(families: 1, isolates: 0)))
        _ = try await project.acceptProposal(regrowth.token)
        let current = try await validatedRecord(project)
        let newIDs = try rootIDs(current)
        let after = try preview(current, roots: newIDs)
        let replacement = try XCTUnwrap(after.roots.first)
        XCTAssertNotEqual(newIDs[0], oldIDs[0])
        XCTAssertEqual(replacement.birth, .init(birthSlot: 1, occurrence: 3, sourceOrdinal: 1))
        XCTAssertEqual(replacement.draws, draws([(.left, 0), (.leftLeft, 3), (.leftRight, 1), (.right, 1)], variant: 4))
        XCTAssertEqual(Array(after.roots.dropFirst()), Array(first.roots.dropFirst()))
        assertError("retiredAutomaticRoot", path: ["roots", "1"]) {
            try SeededBranchPreview.make(
                record: current, rootIDs: [newIDs[0], oldIDs[0]], settings: .init(splitRate: .oneQuarter, rootVariant: 4)
            ) { _ in
                XCTFail("No provisional allocation should occur for an invalid root list")
                return "unused"
            }
        }
    }

    func testSelectedRetriesShareOneTraceAndKeepTheOriginalProjection() async throws {
        let project = try await acceptedProject(named: "Retry")
        let record = try await validatedRecord(project)
        let ids = try rootIDs(record)
        let original = try preview(record, roots: [ids[0], ids[1]])
        let root = try XCTUnwrap(original.roots.first)
        let left = try branchID(in: original, root: root.id, path: [.left])
        let right = try branchID(in: original, root: root.id, path: [.right])
        let nodes = original.automatic.forest.depthFirst

        let current = try original.retry(selectedID: right)
        XCTAssertEqual(current.replay.proposed, root.snapshot)
        XCTAssertEqual(current.replay.draws, draws([(.right, 0), (.rightLeft, 1), (.rightRight, 1)], variant: 4))
        assertMatched(current)

        let equalShape = try original.retry(selectedID: right, variation: .alternative(10))
        XCTAssertEqual(equalShape.replay.proposed.shape, root.snapshot.shape)
        XCTAssertEqual(equalShape.replay.draws, draws([(.right, 0), (.rightLeft, 3), (.rightRight, 1)], variant: 10))
        XCTAssertEqual(equalShape.replay.proposed.variants, [.left: 4, .right: 10, .rightLeft: 10, .rightRight: 10])
        assertMatched(equalShape)

        let collapse = try original.retry(selectedID: right, variation: .alternative(5))
        XCTAssertEqual(collapse.replay.draws, draws([(.right, 3)], variant: 5))
        XCTAssertEqual(collapse.replay.retiredVariants, [.rightLeft: 4, .rightRight: 4])
        XCTAssertEqual(collapse.replay.proposed.variants, [.left: 4, .right: 5])
        XCTAssertEqual(collapse.structural.differences.first?.change, .splitToTerminal)
        assertMatched(collapse)

        let disjoint = try original.retry(selectedID: left, variation: .alternative(5))
        XCTAssertEqual(disjoint.replay.draws, draws([(.left, 0), (.leftLeft, 3), (.leftRight, 0)], variant: 5))
        XCTAssertEqual(disjoint.replay.proposed.variants, [
            .left: 5, .leftLeft: 5, .leftRight: 5, .right: 4, .rightLeft: 4, .rightRight: 4
        ])
        assertMatched(disjoint)
        XCTAssertEqual(try original.retry(selectedID: right), current)
        XCTAssertEqual(try original.retry(selectedID: left, variation: .alternative(5)), disjoint)
        XCTAssertEqual(original.automatic.forest.depthFirst, nodes)
        XCTAssertEqual(original.roots.first, root)
    }
}

private extension T01SeededBranchPreviewTests {
    struct AllocationRefusal: Equatable, Error {}

    typealias Rate = BranchTrial.SplitRate
    typealias Route = BranchTrial.Route

    func acceptedProject(named name: String) async throws -> GenerationProject {
        let project = try GenerationProject(seed: 42, sources: [
            SourceSpec(name: name, counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: name, counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Isolate", counts: .exact(families: 0, isolates: 1))
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        return project
    }

    func assertError<T>(
        _ code: String, path: [String], file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
    ) {
        do {
            _ = try operation()
            XCTFail("Expected \(code) at \(path)", file: file, line: line)
        } catch {
            XCTAssertEqual((error as? GenerationError)?.code, code, file: file, line: line)
            XCTAssertEqual((error as? GenerationError)?.path, path, file: file, line: line)
        }
    }

    func assertMatched(_ retry: SeededBranchPreview.Retry, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(retry.structural.trial, retry.replay.trial, file: file, line: line)
        XCTAssertEqual(retry.structural.activeRequests, retry.replay.draws.map(\.request), file: file, line: line)
        XCTAssertTrue(retry.structural.attachments.isEmpty, file: file, line: line)
    }

    func branchID(
        in preview: SeededBranchPreview, root: LineageID, path: [ScopedBranchTrial.Direction]
    ) throws -> String {
        try XCTUnwrap(preview.automatic.bindings.branchID(at: .init(path: path, rootID: root.rawValue)))
    }

    func draws(_ expected: [(Route, UInt64)], bound: UInt64 = 4, variant: UInt64) -> [BranchVariantReplay.Draw] {
        expected.map { .init(request: .init(bound: bound, route: $0.0), value: $0.1, variant: variant) }
    }

    func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            "T01SeededBranches-\(UUID().uuidString)", isDirectory: true
        )
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    func preview(
        _ record: ProjectRecord, roots: [LineageID], rate: Rate = .oneQuarter, variant: UInt64 = 4
    ) throws -> SeededBranchPreview {
        try SeededBranchPreview.make(
            record: record, rootIDs: roots, settings: .init(splitRate: rate, rootVariant: variant), branchID: provisionalID
        )
    }

    func provisionalID(_ route: BranchRouteBindings.Route) -> String {
        "preview:\(route.rootID):\(route.path.map(\.rawValue).joined())"
    }

    func rootIDs(_ record: ProjectRecord) throws -> [LineageID] {
        try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
    }

    func validatedRecord(_ project: GenerationProject) async throws -> ProjectRecord {
        let record = await project.record
        return try ProjectRecord.decode(record.encode())
    }
}
