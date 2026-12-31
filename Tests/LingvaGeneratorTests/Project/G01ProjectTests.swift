import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class G01ProjectTests: XCTestCase {
    func testBlockerRequiresCompatibleCountsOrASeparateUnlock() async throws {
        let project = try makeProject(planner: { source, counts, _ in
            guard counts == .exact(families: 0, isolates: 1),
                let protected = source.lineages.first(where: { $0.isProtected }) else {
                return slotPlan(for: source, kinds: [.family])
            }
            return FamilyPlan(findings: [
                Finding(
                    code: "lockedCount", ownerID: protected.id.rawValue, path: ["counts", "exact"],
                    reason: "A protected family cannot fit in an all-isolate plan.",
                    severity: .blocker, step: try GenerationStep(path: "1")
                )
            ], removed: [], slots: [])
        })
        let initial = try await project.run(.families())
        _ = try await project.acceptProposal(initial.token)
        let source = try await firstSource(project)
        let root = try XCTUnwrap(source.lineages.first)
        let protection = try await project.propose(edits: [.protectLineage(root.id, true)])
        _ = try await project.acceptProposal(protection.token)
        let locked = await project.inspect()

        do {
            _ = try await project.run(.families(for: source.id, counts: .exact(families: 0, isolates: 1)))
            XCTFail("Expected the protected family to block the incompatible counts")
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, "lockedCount")
            XCTAssertEqual(error.category, .prerequisite)
            XCTAssertEqual(error.ownerID, root.id.rawValue)
            XCTAssertEqual(error.path, ["counts", "exact"])
        }
        let after = await project.inspect()
        XCTAssertEqual(after, locked)
    }

    func testExactCountsAndInvalidRequests() async throws {
        let project = try makeProject(
            sources: [
                SourceSpec(counts: .exact(families: 0, isolates: 1)),
                SourceSpec(counts: .exact(families: 256, isolates: 0))
            ],
            planner: { source, counts, _ in
                guard case .exact(let families, let isolates) = counts else {
                    throw ProjectTestError.unexpectedPlan
                }
                return slotPlan(
                    for: source,
                    kinds: Array(repeating: .family, count: families) + Array(repeating: .isolate, count: isolates)
                )
            }
        )
        let before = await project.inspect()
        XCTAssertEqual(before.sources.map(\.creationOrdinal), [1, 2])
        let first = try XCTUnwrap(before.sources.first)
        let foreign = try makeProject()
        let foreignSnapshot = await foreign.inspect()
        let foreignSource = try XCTUnwrap(foreignSnapshot.sources.first).id
        await expectRefusal { try await project.run(.families(for: foreignSource)) }
        await expectRefusal(path: ["counts", "automatic", "breadth"]) {
            try await project.run(.families(for: first.id, counts: .automatic(breadth: 101)))
        }
        await expectRefusal(path: ["counts", "exact"]) {
            try await project.run(.families(for: first.id, counts: .exact(families: .max, isolates: .max)))
        }
        await expectRefusal(path: ["counts", "exact"]) {
            try await project.run(.families(for: first.id, counts: .exact(families: 0, isolates: 0)))
        }
        await expectRefusal(path: ["variant"]) { try await project.run(.families(), variation: .alternative(0)) }
        let afterInvalid = await project.inspect()
        XCTAssertEqual(afterInvalid, before)

        let preview = try await project.run(.families())
        XCTAssertEqual(preview.changes.count, 257)
        let pending = await project.inspect()
        XCTAssertEqual(pending.sources, before.sources)
        XCTAssertEqual(pending.pending, [preview.id])
        _ = try await project.acceptProposal(preview.token)
        let accepted = await project.inspect()
        XCTAssertEqual(accepted.sources[0].lineages.map(\.kind), [.isolate])
        XCTAssertEqual(accepted.sources[1].lineages.map(\.kind), Array(repeating: .family, count: 256))
        XCTAssertEqual(Set(accepted.sources.flatMap(\.lineages).map(\.id)).count, 257)
        XCTAssertTrue(accepted.pending.isEmpty)
    }

    func testFailedSaveKeepsLastArchiveAndNewerAcceptedWork() async throws {
        let store = MemoryDrafts()
        let project = try makeProject(storage: store.service())
        let source = try await firstSource(project)
        try await project.save(to: testURL)
        let initial = try XCTUnwrap(store.bytes(at: testURL))
        let edit = try await project.propose(edits: [.renameSource(source.id, "Unsaved")])
        _ = try await project.acceptProposal(edit.token)
        let dirty = await project.inspect()
        store.setCommitFailure(true)

        do {
            try await project.save(to: testURL)
            XCTFail("Expected the injected commit failure")
        } catch ProjectTestError.commitFailed {
        } catch let error as GenerationError {
            XCTAssertEqual(error.category, .failure)
        }
        let afterFailure = await project.inspect()
        XCTAssertEqual(afterFailure, dirty)
        XCTAssertEqual(store.bytes(at: testURL), initial)

        store.setCommitFailure(false)
        try await project.save(to: testURL)
        let reopened = try await GenerationProject.open(from: testURL, planner: defaultPlanner, storage: store.service())
        let saved = await reopened.inspect()
        XCTAssertEqual(saved, dirty)
        XCTAssertNotEqual(store.bytes(at: testURL), initial)
    }

    func testManualEditsAndProtectionSurviveReplanning() async throws {
        let project = try makeProject()
        let source = try await firstSource(project)
        let add = try await project.propose(edits: [.addLineage(to: source.id, kind: .family, label: "Authored")])
        _ = try await project.acceptProposal(add.token)
        let withAdded = try await firstSource(project)
        let authored = try XCTUnwrap(withAdded.lineages.first)
        XCTAssertEqual(authored.origin, .authored)
        XCTAssertEqual(authored.label, "Authored")

        let rename = try await project.propose(edits: [.renameLineage(authored.id, "Changed")])
        _ = try await project.acceptProposal(rename.token)
        let unprotected = try await firstSource(project)
        XCTAssertEqual(unprotected.lineages.first?.label, "Changed")
        let unprotectedReplay = try await project.run(.families(for: source.id))
        XCTAssertTrue(unprotectedReplay.changes.isEmpty)
        _ = try await project.discard(unprotectedReplay.token)

        let lock = try await project.propose(edits: [.protectLineage(authored.id, true)])
        _ = try await project.acceptProposal(lock.token)
        let protectedSource = try await firstSource(project)
        let protected = try XCTUnwrap(protectedSource.lineages.first)
        XCTAssertEqual(protected.id, authored.id)
        XCTAssertEqual(protected.label, "Changed")
        XCTAssertTrue(protected.hasManualEdits)
        XCTAssertTrue(protected.isProtected)

        let preview = try await project.run(.families(for: source.id), variation: .alternative(5))
        XCTAssertFalse(preview.changes.contains { change in
            change.content == .removal(protected)
        })
        _ = try await project.acceptProposal(preview.token)
        let replayed = try await firstSource(project)
        XCTAssertEqual(replayed.lineages.first, protected)

        await expectRefusal {
            let removal = try await project.propose(edits: [
                .protectLineage(authored.id, false), .removeLineage(authored.id)
            ])
            return try await project.acceptProposal(removal.token)
        }
        let stillProtected = try await firstSource(project)
        XCTAssertEqual(stillProtected.lineages.first, protected)

        let unlock = try await project.propose(edits: [.protectLineage(authored.id, false)])
        _ = try await project.acceptProposal(unlock.token)
        let removal = try await project.propose(edits: [.removeLineage(authored.id)])
        _ = try await project.acceptProposal(removal.token)
        let empty = try await firstSource(project)
        XCTAssertTrue(empty.lineages.isEmpty)

        let next = try await project.propose(edits: [.addLineage(to: source.id, kind: .family, label: "New")])
        _ = try await project.acceptProposal(next.token)
        let withReplacement = try await firstSource(project)
        let replacement = try XCTUnwrap(withReplacement.lineages.first)
        XCTAssertNotEqual(replacement.id, authored.id)
    }

    func testPartialDecisionsAndReplacementSurviveReopen() async throws {
        let store = MemoryDrafts()
        let project = try makeProject(
            sources: [SourceSpec(name: "First"), SourceSpec(name: "Second"), SourceSpec(name: "Third")],
            storage: store.service()
        )
        let initial = await project.inspect()
        let owners = initial.sources.map(\.id)
        let proposal = try await project.propose(edits: [
            .renameSource(owners[0], "Accepted"),
            .renameSource(owners[1], "Rejected"),
            .renameSource(owners[2], "Suggested")
        ])
        let first = try settingChange(in: proposal, owner: owners[0])
        let second = try settingChange(in: proposal, owner: owners[1])
        let third = try settingChange(in: proposal, owner: owners[2])
        let partial = try await project.decide([first: .accept], in: proposal.token)
        XCTAssertNotEqual(partial.token, proposal.token)
        await expectRefusal { try await project.apply(proposal.token) }
        await expectRefusal { try await project.apply(partial.token) }
        await expectRefusal { try await project.acceptProposal(partial.token) }
        let pending = await project.inspect()
        XCTAssertEqual(pending.sources, initial.sources)

        try await project.save(to: testURL)
        let restored = try await GenerationProject.open(from: testURL, planner: defaultPlanner, storage: store.service())
        let reopened = await restored.inspect()
        XCTAssertEqual(reopened, pending)
        let restoredReview = try await restored.review(proposal.id)
        XCTAssertEqual(restoredReview, partial)

        let replacement = Edit.renameSource(owners[2], "Replacement")
        let decided = try await restored.decide([second: .reject, third: .replace(replacement)], in: restoredReview.token)
        XCTAssertNotEqual(decided.token, partial.token)
        XCTAssertEqual(decided.changes.first { $0.id == third }?.decision, .replace(replacement))
        try await restored.save(to: testURL)
        let resolving = try await GenerationProject.open(from: testURL, planner: defaultPlanner, storage: store.service())
        let restoredDecisions = try await resolving.review(proposal.id)
        XCTAssertEqual(restoredDecisions, decided)
        await expectRefusal { try await resolving.discard(partial.token) }
        _ = try await resolving.apply(decided.token)
        let accepted = await resolving.inspect()
        XCTAssertEqual(accepted.sources.map { $0.specification.name }, ["Accepted", "Second", "Replacement"])
        XCTAssertTrue(accepted.pending.isEmpty)
        await expectRefusal { try await resolving.apply(decided.token) }
        let closed = try await resolving.review(proposal.id)
        XCTAssertEqual(closed.changes.map(\.decision), decided.changes.map(\.decision))
    }

    func testPendingDisjointReviewAndOverlappingAbsentLineageAfterReopen() async throws {
        let store = MemoryDrafts()
        let project = try makeProject(sources: [SourceSpec(name: "A"), SourceSpec(name: "B")], storage: store.service())
        let initial = await project.inspect()
        let owners = initial.sources.map(\.id)
        let firstAddition = try await project.propose(
            edits: [.addLineage(to: owners[0], kind: .isolate, label: "A root")]
        )
        let overlapping = try await project.propose(
            edits: [.addLineage(to: owners[0], kind: .family, label: "Overlapping")]
        )
        let disjoint = try await project.propose(
            edits: [.addLineage(to: owners[1], kind: .family, label: "B root")]
        )
        let foreign = try makeProject()
        await expectRefusal { try await foreign.acceptProposal(disjoint.token) }
        _ = try await project.acceptProposal(firstAddition.token)
        try await project.save(to: testURL)

        let reopened = try await GenerationProject.open(from: testURL, planner: defaultPlanner, storage: store.service())
        let reopenedDisjoint = try await reopened.review(disjoint.id)
        XCTAssertEqual(reopenedDisjoint, disjoint)
        _ = try await reopened.acceptProposal(disjoint.token)
        await expectRefusal { try await reopened.acceptProposal(overlapping.token) }

        let accepted = await reopened.inspect()
        XCTAssertEqual(accepted.sources.map { $0.lineages.map(\.label) }, [["A root"], ["B root"]])
        XCTAssertEqual(Set(accepted.sources.flatMap(\.lineages).map(\.id)).count, 2)
    }

    func testRevalidatesExactSettingsAfterIndividualDecisions() async throws {
        let project = try makeProject(planner: { source, _, _ in
            slotPlan(for: source, kinds: [.family, .isolate])
        })
        let before = try await firstSource(project)
        let proposal = try await project.run(.families(for: before.id, counts: .exact(families: 1, isolates: 1)))
        let settings = try settingChange(in: proposal, owner: before.id)
        let decisions = Dictionary(uniqueKeysWithValues: proposal.changes.map { change in
            (change.id, change.id == settings ? Decision.accept : Decision.reject)
        })
        let inconsistent = try await project.decide(decisions, in: proposal.token)
        await expectRefusal(path: ["counts"]) { try await project.apply(inconsistent.token) }
        let after = try await firstSource(project)
        XCTAssertEqual(after, before)
    }

    func testRunReplacesKindWithFreshIdentityAndKeepsAHighSlot() async throws {
        let project = try makeProject(planner: { source, _, _ in
            guard let durable = source.lineages.first(where: { $0.slot == 7 }) else {
                return FamilyPlan(findings: [], removed: [], slots: [
                    PlannedSlot(kind: .family, retainedID: nil, slot: 1),
                    PlannedSlot(kind: .family, retainedID: nil, slot: 7)
                ])
            }
            return FamilyPlan(findings: [], removed: source.lineages.filter { $0.slot != 7 }.map(\.id), slots: [
                PlannedSlot(kind: .isolate, retainedID: nil, slot: 1),
                PlannedSlot(kind: .family, retainedID: durable.id, slot: 7)
            ])
        })
        let first = try await project.run(.families())
        _ = try await project.acceptProposal(first.token)
        let accepted = try await firstSource(project)
        let old = try XCTUnwrap(accepted.lineages.first { $0.slot == 1 })
        let durable = try XCTUnwrap(accepted.lineages.first { $0.slot == 7 })
        let lock = try await project.propose(edits: [.protectLineage(durable.id, true)])
        _ = try await project.acceptProposal(lock.token)

        let second = try await project.run(.families(for: accepted.id, counts: .exact(families: 1, isolates: 1)))
        XCTAssertTrue(second.changes.contains { $0.content == .removal(old) })
        let inserted = try XCTUnwrap(second.changes.compactMap { change -> Lineage? in
            switch change.content {
            case .insertion(let lineage): return lineage
            default: return nil
            }
        }.first)
        XCTAssertNotEqual(inserted.id, old.id)
        XCTAssertEqual(inserted.slot, 1)
        XCTAssertEqual(inserted.kind, .isolate)
        _ = try await project.acceptProposal(second.token)

        let after = try await firstSource(project)
        XCTAssertEqual(after.lineages.map(\.slot), [1, 7])
        XCTAssertEqual(after.lineages[0], inserted)
        XCTAssertEqual(after.lineages[1].id, durable.id)
        XCTAssertTrue(after.lineages[1].isProtected)
        XCTAssertEqual(after.specification.counts, .exact(families: 1, isolates: 1))
    }

    func testSuspendedSaveCannotPublishOverNewerState() async throws {
        let store = MemoryDrafts()
        let baseline = try makeProject(storage: store.service())
        try await baseline.save(to: testURL)
        let initial = try XCTUnwrap(store.bytes(at: testURL))
        let gate = PreparationGate()
        let project = try await GenerationProject.open(
            from: testURL, planner: defaultPlanner, storage: store.service(gate: gate)
        )
        let source = try await firstSource(project)
        let beforeSave = try await project.propose(edits: [.renameSource(source.id, "Before saving")])
        _ = try await project.acceptProposal(beforeSave.token)
        let saving = Task {
            do {
                try await project.save(to: testURL)
            } catch {
                await gate.release()
                throw error
            }
            await gate.release()
        }
        let started = await gate.waitUntilStarted()
        guard started else {
            XCTFail("The save finished before storage preparation")
            _ = await saving.result
            return
        }

        let edit: Result<Report, Error>
        do {
            let proposal = try await project.propose(edits: [.renameSource(source.id, "While saving")])
            edit = .success(try await project.acceptProposal(proposal.token))
        } catch {
            edit = .failure(error)
        }
        await gate.release()
        _ = try edit.get()
        switch await saving.result {
        case .success: XCTFail("The archive was prepared against an older project state")
        case .failure(let error): XCTAssertTrue(error is GenerationError)
        }
        XCTAssertEqual(store.cancellations, 1)
        XCTAssertEqual(store.bytes(at: testURL), initial)
        let changed = try await firstSource(project)
        XCTAssertEqual(changed.specification.name, "While saving")

        try await project.save(to: testURL)
        let reopened = try await GenerationProject.open(from: testURL, planner: defaultPlanner, storage: store.service())
        let saved = try await firstSource(reopened)
        XCTAssertEqual(saved, changed)
    }

    func testVariantOnlyCommitAndCurrentReuseSavedSettings() async throws {
        let calls = PlannerCalls()
        let store = MemoryDrafts()
        let planner: FamilyPlanner = { source, counts, _ in
            calls.append(source: source, counts: counts)
            return slotPlan(for: source, kinds: [.family])
        }
        let project = try makeProject(planner: planner, storage: store.service())
        let original = try await firstSource(project)
        let setting = RootCounts.automatic(breadth: 73)
        let initial = try await project.run(.families(for: original.id, counts: setting))
        _ = try await project.acceptProposal(initial.token)
        let source = try await firstSource(project)
        XCTAssertEqual(source.specification.counts, setting)
        XCTAssertEqual(source.variant, 0)
        let root = try XCTUnwrap(source.lineages.first)

        let discarded = try await project.run(.families(for: source.id), variation: .alternative(6))
        XCTAssertEqual(discarded.changes.map(\.content), [.variant(before: 0, after: 6, source: source.id)])
        _ = try await project.discard(discarded.token)
        let afterDiscard = try await firstSource(project)
        XCTAssertEqual(afterDiscard, source)
        await expectRefusal { try await project.acceptProposal(discarded.token) }

        let pending = try await project.run(.families(for: source.id), variation: .alternative(.max))
        XCTAssertEqual(pending.changes.map(\.content), [.variant(before: 0, after: .max, source: source.id)])
        let beforeApply = try await firstSource(project)
        XCTAssertEqual(beforeApply, source)
        try await project.save(to: testURL)
        let reopened = try await GenerationProject.open(from: testURL, planner: planner, storage: store.service())
        let restored = try await reopened.review(pending.id)
        XCTAssertEqual(restored, pending)
        let reopenedSource = try await firstSource(reopened)
        XCTAssertEqual(reopenedSource, source)
        _ = try await reopened.acceptProposal(pending.token)
        let after = try await firstSource(reopened)
        XCTAssertEqual(after.variant, .max)
        XCTAssertEqual(after.lineages, [root])
        let replay = try await reopened.run(.families(for: source.id))
        XCTAssertTrue(replay.changes.isEmpty)
        XCTAssertEqual(calls.values.map(\.counts), Array(repeating: setting, count: 4))
        XCTAssertEqual(calls.values.map(\.variant), [0, 6, .max, .max])
    }
}

private extension G01ProjectTests {
    var testURL: URL { URL(fileURLWithPath: "/virtual/project.lingvagen") }

    func expectRefusal<T: Sendable>(
        path: [String]? = nil,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ operation: @MainActor () async throws -> T
    ) async {
        do {
            _ = try await operation()
            XCTFail("Expected the project to refuse the operation", file: file, line: line)
        } catch let error as GenerationError {
            if let path { XCTAssertEqual(error.path, path, file: file, line: line) }
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }

    func firstSource(_ project: GenerationProject) async throws -> SourceSnapshot {
        let snapshot = await project.inspect()
        return try XCTUnwrap(snapshot.sources.first)
    }

    func makeProject(
        sources: [SourceSpec] = [],
        planner: @escaping FamilyPlanner = defaultPlanner,
        storage: DraftStorage = MemoryDrafts().service()
    ) throws -> GenerationProject {
        try GenerationProject(seed: .max, sources: sources, planner: planner, storage: storage)
    }

    func settingChange(in review: Review, owner: SourceID) throws -> ChangeID {
        try XCTUnwrap(review.changes.first { change in
            switch change.content {
            case .settings(_, _, let source): return source == owner
            default: return false
            }
        }).id
    }
}

private final class MemoryDrafts: @unchecked Sendable {
    private let lock = NSLock()
    private var archives: [URL: Data] = [:]
    private var cancellationCount = 0
    private var commitFails = false

    var cancellations: Int { lock.withLock { cancellationCount } }

    func bytes(at url: URL) -> Data? {
        lock.withLock { archives[url] }
    }

    func service(gate: PreparationGate? = nil) -> DraftStorage {
        DraftStorage(
            prepare: { url, payload, expected in
                if let gate { await gate.pause() }
                return PreparedDraft(
                    cancel: { self.lock.withLock { self.cancellationCount += 1 } },
                    commit: {
                        try self.lock.withLock {
                            if self.commitFails { throw ProjectTestError.commitFailed }
                            if self.archives[url] != expected { throw ProjectTestError.archiveChanged }
                            self.archives[url] = payload
                            return payload
                        }
                    }
                )
            },
            read: { url in
                guard let payload = self.bytes(at: url) else { throw ProjectTestError.missingArchive }
                return OpenedDraft(archive: payload, payload: payload)
            }
        )
    }

    func setCommitFailure(_ fails: Bool) {
        lock.withLock { commitFails = fails }
    }
}

private final class PlannerCalls: @unchecked Sendable {
    struct Call {
        let counts: RootCounts
        let variant: UInt64
    }

    private let lock = NSLock()
    private var calls: [Call] = []

    var values: [Call] { lock.withLock { calls } }

    func append(source: SourceSnapshot, counts: RootCounts) {
        lock.withLock { calls.append(Call(counts: counts, variant: source.variant)) }
    }
}

private actor PreparationGate {
    private var observers: [CheckedContinuation<Bool, Never>] = []
    private var prepared: CheckedContinuation<Void, Never>?
    private var released = false
    private var started = false

    func pause() async {
        if released { return }
        await withCheckedContinuation { continuation in
            prepared = continuation
            started = true
            observers.forEach { $0.resume(returning: true) }
            observers.removeAll()
        }
    }

    func release() {
        released = true
        prepared?.resume()
        prepared = nil
        observers.forEach { $0.resume(returning: false) }
        observers.removeAll()
    }

    func waitUntilStarted() async -> Bool {
        if started { return true }
        if released { return false }
        return await withCheckedContinuation { observers.append($0) }
    }
}

private enum ProjectTestError: Error {
    case archiveChanged
    case commitFailed
    case missingArchive
    case unexpectedPlan
}

private let defaultPlanner: FamilyPlanner = { source, _, _ in
    slotPlan(for: source, kinds: [.family])
}

private func slotPlan(for source: SourceSnapshot, kinds: [LineageKind]) -> FamilyPlan {
    let lineages = Dictionary(uniqueKeysWithValues: source.lineages.map { ($0.slot, $0) })
    let slots = kinds.enumerated().map { index, kind in
        let slot = UInt64(index + 1)
        let lineage = lineages[slot]
        return PlannedSlot(kind: kind, retainedID: lineage?.kind == kind ? lineage?.id : nil, slot: slot)
    }
    let retained = Set(slots.compactMap(\.retainedID))
    return FamilyPlan(findings: [], removed: source.lineages.map(\.id).filter { !retained.contains($0) }, slots: slots)
}

