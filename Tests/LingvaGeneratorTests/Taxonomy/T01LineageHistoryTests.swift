import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T01LineageHistoryTests: XCTestCase {
    func testAppliedHistoryIncludesRetiredBirthsAndSurvivesReopening() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("history.lingvagen")
        let project = try makeProject(names: ["A", "B"])
        let a = try await source(1, in: project)
        let b = try await source(2, in: project)

        let previewA = try await project.run(.families(for: a.id))
        let previewB = try await project.run(.families(for: b.id))
        _ = try await project.acceptProposal(previewB.token)
        let oldB = try insertion(at: 1, in: previewB).lineage
        let steadyB = try insertion(at: 4, in: previewB).lineage
        let removal = try await project.propose(edits: [.removeLineage(oldB.id)])
        _ = try await project.acceptProposal(removal.token)
        let regrowth = try await project.run(.families(for: b.id))
        _ = try await project.acceptProposal(regrowth.token)
        let newB = try insertion(at: 1, in: regrowth).lineage
        XCTAssertNotEqual(newB.id, oldB.id)
        _ = try await project.acceptProposal(previewA.token)
        let firstA = try insertion(at: 1, in: previewA).lineage
        let secondA = try insertion(at: 4, in: previewA).lineage

        let beforeSave = await project.inspect()
        XCTAssertEqual(beforeSave.sources.map { $0.lineages.map(\.slot) }, [[1, 4], [1, 4]])
        XCTAssertEqual(beforeSave.sources.last?.lineages.map(\.id), [newB.id, steadyB.id])
        try await project.save(to: archive)
        let saved = try await readRecord(at: archive)
        XCTAssertEqual(saved.reviews.prefix(2).map { $0.current.review.id }, [previewA.id, previewB.id])
        let firstEffect = try XCTUnwrap(entry(for: previewB, in: saved).closure?.revision)
        let lastEffect = try XCTUnwrap(entry(for: previewA, in: saved).closure?.revision)
        XCTAssertLessThan(firstEffect, lastEffect)
        let expected: [LineageID: Birth] = [
            firstA.id: .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 1),
            secondA.id: .init(birthSlot: 4, occurrence: 1, sourceOrdinal: 1),
            oldB.id: .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 2),
            steadyB.id: .init(birthSlot: 4, occurrence: 1, sourceOrdinal: 2),
            newB.id: .init(birthSlot: 1, occurrence: 2, sourceOrdinal: 2)
        ]
        XCTAssertEqual(try LineageHistory(record: saved).births, expected)

        let reopened = try await GenerationProject.open(from: archive)
        let reopenedSnapshot = await reopened.inspect()
        XCTAssertEqual(reopenedSnapshot, beforeSave)
        let edit = try await reopened.propose(edits: [
            .renameLineage(firstA.id, "Renamed"), .protectLineage(firstA.id, true)
        ])
        _ = try await reopened.acceptProposal(edit.token)
        let editedA = try await source(1, in: reopened)
        let edited = try XCTUnwrap(editedA.lineages.first { $0.id == firstA.id })
        XCTAssertEqual(edited.label, "Renamed")
        XCTAssertTrue(edited.isProtected)
        try await reopened.save(to: archive)
        let resaved = try await readRecord(at: archive)
        XCTAssertEqual(try LineageHistory(record: resaved).births, expected)
    }

    func testEquivalentAcceptedSlotsHaveEqualCoordinatesAcrossProjects() async throws {
        let first = try await equivalentHistory(names: ["Origin", "Other"], sourceOrder: [1, 2])
        let second = try await equivalentHistory(names: ["Other", "Origin"], sourceOrder: [2, 1])

        XCTAssertTrue(Set(first.ids).isDisjoint(with: second.ids))
        XCTAssertEqual(first.births, [
            .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 1),
            .init(birthSlot: 4, occurrence: 1, sourceOrdinal: 1),
            .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 2),
            .init(birthSlot: 4, occurrence: 1, sourceOrdinal: 2)
        ])
        XCTAssertEqual(first.births, second.births)
    }

    func testOnlyFinalAppliedReplacementReservesABirthAtTheActualSlot() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("decisions.lingvagen")
        let project = try makeProject(names: ["A"])
        let owner = try await source(1, in: project).id

        let discarded = try await project.propose(edits: [.addLineage(to: owner, kind: .family, label: "Discarded")])
        _ = try await project.discard(discarded.token)
        let stale = try await project.propose(edits: [.addLineage(to: owner, kind: .family, label: "Stale")])
        let original = try await project.propose(edits: [
            .addLineage(to: owner, kind: .family, label: "Rejected"),
            .addLineage(to: owner, kind: .family, label: "Original")
        ])
        let rejected = try insertion(at: 1, in: original)
        let replaced = try insertion(at: 2, in: original)
        let earlier = try await project.decide([
            rejected.changeID: .reject,
            replaced.changeID: .replace(.addLineage(to: owner, kind: .family, label: "Earlier replacement"))
        ], in: original.token)
        let final = try await project.decide([
            replaced.changeID: .replace(.addLineage(to: owner, kind: .isolate, label: "Accepted replacement"))
        ], in: earlier.token)
        _ = try await project.apply(final.token)
        do {
            _ = try await project.acceptProposal(stale.token)
            XCTFail("The overlapping preview should be stale")
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, "staleReview")
        }

        let accepted = try await source(1, in: project)
        let lineage = try XCTUnwrap(accepted.lineages.first)
        XCTAssertEqual(accepted.lineages.count, 1)
        XCTAssertEqual(lineage.label, "Accepted replacement")
        XCTAssertEqual(lineage.kind, .isolate)
        XCTAssertEqual(lineage.slot, 1)
        XCTAssertEqual(replaced.lineage.slot, 2)

        let pending = try await project.propose(edits: [.addLineage(to: owner, kind: .family, label: "Pending")])
        let pendingInsertion = try insertion(at: 2, in: pending)
        _ = try await project.decide([
            pendingInsertion.changeID: .replace(.addLineage(to: owner, kind: .family, label: "Pending replacement"))
        ], in: pending.token)
        try await project.save(to: archive)
        let saved = try await readRecord(at: archive)
        XCTAssertEqual(try entry(for: stale, in: saved).closure?.status, .invalidated)
        XCTAssertEqual(try entry(for: discarded, in: saved).closure?.status, .discarded)
        let originalEntry = try entry(for: original, in: saved)
        let earlierVersion = try XCTUnwrap(originalEntry.versions.dropFirst().first)
        let droppedID = try XCTUnwrap(earlierVersion.replacements.first?.insertedID)
        let acceptedID = try XCTUnwrap(originalEntry.current.replacements.first?.insertedID)
        XCTAssertEqual(acceptedID, lineage.id)
        let pendingEntry = try entry(for: pending, in: saved)
        XCTAssertNil(pendingEntry.closure)
        let pendingID = try XCTUnwrap(pendingEntry.current.replacements.first?.insertedID)

        let excluded = try [
            insertion(at: 1, in: discarded).lineage.id,
            insertion(at: 1, in: stale).lineage.id,
            rejected.lineage.id, replaced.lineage.id, droppedID, pendingInsertion.lineage.id, pendingID
        ]
        XCTAssertEqual(Set(excluded).count, 7)
        XCTAssertFalse(excluded.contains(acceptedID))
        let births = try LineageHistory(record: saved).births
        excluded.forEach { XCTAssertNil(births[$0]) }
        XCTAssertEqual(births, [acceptedID: .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 1)])
    }
}

private extension T01LineageHistoryTests {
    typealias Birth = LineageHistory.Birth

    static let fixedPlanner: FamilyPlanner = { source, _, _ in
        // Supply the higher slot first. Format 1 still presents the roots in slot order.
        let slots = [
            PlannedSlot(kind: .isolate, retainedID: source.lineages.first { $0.slot == 4 }?.id, slot: 4),
            PlannedSlot(kind: .family, retainedID: source.lineages.first { $0.slot == 1 }?.id, slot: 1)
        ]
        let retained = Set(slots.compactMap(\.retainedID))
        return FamilyPlan(findings: [], removed: source.lineages.map(\.id).filter { !retained.contains($0) }, slots: slots)
    }

    func entry(for review: Review, in record: ProjectRecord) throws -> ProjectReview {
        try XCTUnwrap(record.reviews.first { $0.current.review.id == review.id })
    }

    func equivalentHistory(
        names: [String], sourceOrder: [UInt64]
    ) async throws -> (ids: [LineageID], births: [Birth]) {
        let project = try makeProject(names: names)
        let first = try await source(sourceOrder[0], in: project)
        let second = try await source(sourceOrder[1], in: project)
        let firstPreview = try await project.run(.families(for: first.id))
        let secondPreview = try await project.run(.families(for: second.id))
        _ = try await project.acceptProposal(firstPreview.token)
        _ = try await project.acceptProposal(secondPreview.token)

        let record = await project.record
        let validated = try ProjectRecord.decode(record.encode())
        let history = try LineageHistory(record: validated)
        let ids = validated.sources.flatMap { $0.snapshot.lineages.map(\.id) }
        return try (ids, ids.map { try XCTUnwrap(history.births[$0]) })
    }

    func insertion(at slot: UInt64, in review: Review) throws -> (changeID: ChangeID, lineage: Lineage) {
        try XCTUnwrap(review.changes.compactMap { change -> (ChangeID, Lineage)? in
            switch change.content {
            case .insertion(let lineage) where lineage.slot == slot: (change.id, lineage)
            default: nil
            }
        }.first)
    }

    func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            "T01LineageHistory-\(UUID().uuidString)", isDirectory: true
        )
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    func makeProject(names: [String]) throws -> GenerationProject {
        try GenerationProject(
            seed: 42, sources: names.map { try SourceSpec(name: $0) },
            planner: Self.fixedPlanner, storage: .live
        )
    }

    func readRecord(at archive: URL) async throws -> ProjectRecord {
        let opened = try await DraftStorage.live.read(archive)
        return try ProjectRecord.decode(opened.payload)
    }

    func source(_ ordinal: UInt64, in project: GenerationProject) async throws -> SourceSnapshot {
        let snapshot = await project.inspect()
        return try XCTUnwrap(snapshot.sources.first { $0.creationOrdinal == ordinal })
    }
}

