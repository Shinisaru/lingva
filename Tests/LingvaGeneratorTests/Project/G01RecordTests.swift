import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class G01RecordTests: XCTestCase {
    func testDivergentSessionsCannotUseEachOthersApprovals() async throws {
        let store = RecordDrafts()
        let url = store.url("fork")
        let initial = try GenerationProject(seed: 0, sources: [], planner: recordPlanner, storage: store.service)
        try await initial.save(to: url)
        let first = try await GenerationProject.open(from: url, planner: recordPlanner, storage: store.service)
        let second = try await GenerationProject.open(from: url, planner: recordPlanner, storage: store.service)
        let source = await initial.inspect().sources[0].id
        let firstPreview = try await first.propose(edits: [.renameSource(source, "First")])
        let secondPreview = try await second.propose(edits: [.renameSource(source, "Second")])
        XCTAssertNotEqual(firstPreview.token, secondPreview.token)
        await refuses("staleReview") { try await second.acceptProposal(firstPreview.token) }
        await refuses("staleReview") { try await first.acceptProposal(secondPreview.token) }

        try await first.save(to: url)
        let peer = try await GenerationProject.open(from: url, planner: recordPlanner, storage: store.service)
        let accepted = try await first.decide([firstPreview.changes[0].id: .accept], in: firstPreview.token)
        let rejected = try await peer.decide([firstPreview.changes[0].id: .reject], in: firstPreview.token)
        XCTAssertNotEqual(accepted.token, rejected.token)
        await refuses("staleReview") { try await peer.apply(accepted.token) }
        _ = try await first.apply(accepted.token)
        let name = await first.inspect().sources[0].specification.name
        XCTAssertEqual(name, "First")
    }

    func testApplyingMultipleReplacementsAllocatesFreeSlotsAndReopens() async throws {
        let store = RecordDrafts()
        let url = store.url("replacement")
        let project = try GenerationProject(seed: 0, sources: [], planner: recordPlanner, storage: store.service)
        let source = await project.inspect().sources[0].id
        let review = try await project.run(.families())
        let choices: [ChangeID: Decision] = [
            review.changes[0].id: .replace(.addLineage(to: source, kind: .family, label: "First")),
            review.changes[1].id: .replace(.addLineage(to: source, kind: .isolate, label: "Second"))
        ]
        let decided = try await project.decide(choices, in: review.token)
        try await project.save(to: url)
        let reopened = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        _ = try await reopened.apply(decided.token)
        let lineages = await reopened.inspect().sources[0].lineages
        XCTAssertEqual(lineages.map(\.slot), [1, 2])
        XCTAssertEqual(lineages.map(\.label), ["First", "Second"])
        XCTAssertEqual(lineages.map(\.kind), [.family, .isolate])
        XCTAssertTrue(lineages.allSatisfy { $0.origin == .authored })
        try await reopened.save(to: url)
        let verified = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        let verifiedLineages = await verified.inspect().sources[0].lineages
        XCTAssertEqual(verifiedLineages, lineages)
    }

    func testInFlightPlanRejectsChangedSourceAndKeepsDisjointEdits() async throws {
        for editTarget in [0, 1] {
            let store = RecordDrafts()
            let gate = DispatchSemaphore(value: 0)
            let (started, signaling) = AsyncStream<Void>.makeStream()
            let project = try GenerationProject(
                seed: 42, sources: [SourceSpec(), SourceSpec()],
                planner: { source, counts, draw in
                    signaling.yield(())
                    if gate.wait(timeout: .now() + 5) != .success {
                        throw GenerationError("plannerTimeout", operation: "test", reason: "Planner stalled.", action: "Retry.")
                    }
                    return try recordPlanner(source, counts, draw)
                },
                storage: store.service
            )
            let initial = await project.inspect()
            let plan = Task { try await project.run(.families(for: initial.sources[0].id)) }
            var iterator = started.makeAsyncIterator()
            _ = await iterator.next()

            let afterEdit: Snapshot
            do {
                let edit = try await project.propose(edits: [
                    .addLineage(to: initial.sources[editTarget].id, kind: .isolate, label: "Authored")
                ])
                _ = try await project.acceptProposal(edit.token)
                afterEdit = await project.inspect()
                gate.signal()
            } catch {
                gate.signal()
                throw error
            }
            if editTarget == 0 {
                await refuses("changedDuringRun") { try await plan.value }
                let afterPlan = await project.inspect()
                XCTAssertEqual(afterPlan, afterEdit)
            } else {
                let preview = try await plan.value
                _ = try await project.acceptProposal(preview.token)
                let afterPlan = await project.inspect()
                XCTAssertEqual(afterPlan.sources[0].lineages.count, 2)
                XCTAssertEqual(afterPlan.sources[1], afterEdit.sources[1])
                let url = store.url("async-plan")
                try await project.save(to: url)
                let reopened = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
                let reloaded = await reopened.inspect()
                XCTAssertEqual(reloaded, afterPlan)
            }
        }
    }

    func testExactUnsignedSeedAndVariantRoundTripWithAuditHistory() async throws {
        let store = RecordDrafts()
        let url = store.url("original")
        let project = try GenerationProject(seed: .max, sources: [], planner: recordPlanner, storage: store.service)
        let first = try await project.run(.families(), variation: .alternative(.max))
        let discarded = try await project.decide([first.changes[0].id: .reject], in: first.token)
        _ = try await project.discard(discarded.token)

        let second = try await project.run(.families(), variation: .alternative(.max))
        _ = try await project.acceptProposal(second.token)
        let accepted = await project.inspect()
        XCTAssertEqual(accepted.seed, .max)
        XCTAssertEqual(accepted.sources[0].variant, .max)
        XCTAssertNotEqual(first.changes[0].content, second.changes[0].content, "A reserved lineage ID cannot be reused.")

        try await project.save(to: url)
        let bytes = try XCTUnwrap(store.bytes(url))
        let json = String(decoding: bytes, as: UTF8.self)
        XCTAssertTrue(json.contains("\"seed\":18446744073709551615"))
        XCTAssertTrue(json.contains("\"variant\":18446744073709551615"))

        let reopened = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        let reopenedState = await reopened.inspect()
        let rejectedHistory = try await reopened.review(first.id)
        let acceptedHistory = try await reopened.review(second.id)
        XCTAssertEqual(reopenedState, accepted)
        XCTAssertEqual(rejectedHistory, discarded)
        XCTAssertTrue(acceptedHistory.changes.allSatisfy { $0.decision == .accept })
        try await reopened.save(to: url)
        XCTAssertEqual(store.bytes(url), bytes)
    }

    func testRenameOfUngeneratedExactSourcePreservesItsUnrealizedCounts() async throws {
        let store = RecordDrafts()
        let url = store.url("exact-rename")
        let counts = RootCounts.exact(families: 0, isolates: 1)
        let project = try GenerationProject(
            seed: 0, sources: [SourceSpec(counts: counts)], planner: noReplayPlanner, storage: store.service
        )
        let before = await project.inspect().sources[0]
        let preview = try await project.propose(edits: [.renameSource(before.id, "Named")])
        _ = try await project.acceptProposal(preview.token)
        try await project.save(to: url)
        let reopened = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        let after = await reopened.inspect().sources[0]
        XCTAssertEqual(after.id, before.id)
        XCTAssertTrue(after.lineages.isEmpty)
        XCTAssertEqual(after.specification.counts, counts)
        XCTAssertEqual(after.specification.name, "Named")
    }

    func testStrictDecoderRejectsModifiedHeaderFieldsAndOwnership() async throws {
        let store = RecordDrafts()
        let url = store.url("checks")
        let project = try GenerationProject(seed: 42, sources: [], planner: recordPlanner, storage: store.service)
        let pending = try await project.run(.families())
        try await project.save(to: url)
        let bytes = try XCTUnwrap(store.bytes(url))
        let json = String(decoding: bytes, as: UTF8.self)
        let edits: [(old: String, new: String, code: String)] = [
            ("\"format\":1,\"initialSources\"", "\"format\":2,\"initialSources\"", "unsupportedFormat"),
            ("\"requiredFeatures\":[]", "\"requiredFeatures\":[\"future\"]", "unsupportedFeature"),
            ("\"seed\":42", "\"seed\":42,\"seed\":42", "duplicateKey"),
            ("\"seed\":42", "\"seed\":42.0000000000000000001", "invalidInteger"),
            ("\"seed\":42", "\"seed\":18446744073709551616", "invalidInteger"),
            ("\"seed\":42", "\"seed\":42,\"spurious\":true", "unknownKey"),
            ("\"nextLineage\":3", "\"nextLineage\":2", "invalidProject"),
            ("\"nextToken\":2", "\"nextToken\":3", "invalidProject"),
            ("\"token\":\"\(pending.token.rawValue)\"", "\"token\":\"elsewhere:token:1\"", "invalidProject"),
            ("\"finalizedFiles\":[]", "\"finalizedFiles\":[\"extra.json\"]", "invalidProject"),
            ("\"revision\":1,\"seed\"", "\"revision\":2,\"seed\"", "invalidProject")
        ]
        for edit in edits {
            XCTAssertTrue(json.contains(edit.old), edit.old)
            let damaged = Data(json.replacingOccurrences(of: edit.old, with: edit.new).utf8)
            XCTAssertThrowsError(try ProjectRecord.decode(damaged), edit.old) { error in
                XCTAssertEqual((error as? GenerationError)?.code, edit.code, String(describing: error))
            }
        }

        let foreign = try XCTUnwrap(ProjectRecord.decode(bytes).sources.first?.snapshot.id.rawValue)
        let damagedOwner = json.replacingOccurrences(
            of: "\"source\":\"\(foreign)\"", with: "\"source\":\"another-project:source:1\""
        )
        XCTAssertNotEqual(damagedOwner, json)
        XCTAssertThrowsError(try ProjectRecord.decode(Data(damagedOwner.utf8)))
        XCTAssertNoThrow(try ProjectRecord.decode(bytes))
    }

    func testMissingPinsPermitInspectionAndIndependentExplicitUpgradeCopy() async throws {
        let store = RecordDrafts()
        let original = store.url("original")
        let destination = store.url("upgraded")
        let project = try GenerationProject(seed: 7, sources: [], planner: recordPlanner, storage: store.service)
        let accepted = try await project.run(.families())
        _ = try await project.acceptProposal(accepted.token)
        let pending = try await project.run(.families(), variation: .alternative(2))
        let sourceID = await project.inspect().sources[0].id
        let authored = try await project.propose(edits: [.renameSource(sourceID, "Authored before upgrade")])
        try await project.save(to: original)
        let before = try XCTUnwrap(store.bytes(original))
        let snapshot = await project.inspect()
        let older = snapshot.pins
        let newer = VersionPins(
            algorithms: ["taxonomy.families": "2"], dataDigests: [:], engine: older.engine,
            format: older.format, profiles: older.profiles, seedEncoding: older.seedEncoding
        )
        let blocked = try await GenerationProject.open(
            from: original, planner: noReplayPlanner, storage: store.service, availablePins: newer
        )
        let inspection = await blocked.inspect()
        let reviewed = try await blocked.review(pending.id)
        XCTAssertEqual(inspection, snapshot)
        XCTAssertEqual(reviewed, pending)
        let report = await blocked.replayReport()
        XCTAssertEqual(report.findings.map(\.path), [["pins", "algorithms", "taxonomy.families"], ["pins", "dataDigests", "families.calibration"]])
        await refuses("unavailablePins") { try await blocked.run(.families()) }
        await refuses("unavailablePins") { try await blocked.save(to: destination) }
        XCTAssertNil(store.bytes(destination))

        let adapter = ProjectUpgradeAdapter(sourcePins: older, targetPins: newer)
        let refused = try await blocked.previewUpgrade(using: adapter)
        try await blocked.discardUpgrade(refused.token)
        await refuses("staleUpgrade") { try await blocked.applyUpgrade(refused.token, to: destination) }
        XCTAssertNil(store.bytes(destination))

        let stale = try await blocked.previewUpgrade(using: adapter)
        let approved = try await blocked.previewUpgrade(using: adapter)
        await refuses("staleUpgrade") { try await blocked.applyUpgrade(stale.token, to: destination) }
        await refuses("upgradeDestination") { try await blocked.applyUpgrade(approved.token, to: original) }
        store.failCommit = true
        await refuses("testWriteFailure") { try await blocked.applyUpgrade(approved.token, to: destination) }
        store.failCommit = false
        XCTAssertNil(store.bytes(destination))
        XCTAssertEqual(store.bytes(original), before)

        let result = try await blocked.applyUpgrade(approved.token, to: destination)
        XCTAssertEqual(result, approved.report)
        XCTAssertEqual(result.findings.last?.ownerID, snapshot.sources[0].id.rawValue)
        await refuses("staleUpgrade") { try await blocked.applyUpgrade(approved.token, to: destination) }
        let upgraded = try await GenerationProject.open(
            from: destination, planner: recordPlanner, storage: store.service, availablePins: newer
        )
        let saved = await upgraded.inspect()
        let copiedHistory = try await upgraded.review(pending.id)
        let originalState = await blocked.inspect()
        XCTAssertEqual(saved.projectID, snapshot.projectID)
        XCTAssertEqual(saved.sources, snapshot.sources)
        XCTAssertEqual(saved.pins, newer)
        XCTAssertEqual(saved.pending, [authored.id])
        XCTAssertEqual(copiedHistory, pending)
        await refuses("staleReview") { try await upgraded.apply(pending.token) }
        _ = try await upgraded.acceptProposal(authored.token)
        let renamed = await upgraded.inspect().sources[0].specification.name
        XCTAssertEqual(renamed, "Authored before upgrade")
        try await upgraded.save(to: destination)
        let reopenedCopy = try await GenerationProject.open(
            from: destination, planner: noReplayPlanner, storage: store.service, availablePins: newer
        )
        let reopenedName = await reopenedCopy.inspect().sources[0].specification.name
        XCTAssertEqual(reopenedName, renamed)
        XCTAssertEqual(originalState, snapshot)
        XCTAssertEqual(store.bytes(original), before)
        let upgradeReport = await upgraded.replayReport()
        XCTAssertEqual(upgradeReport.findings.map(\.code), ["reviewAfterUpgrade"])
    }

    func testPinOmittedFromDraftCannotSilentlyReplay() async throws {
        let store = RecordDrafts()
        let original = store.url("omitted")
        let source = try GenerationProject(seed: 0, sources: [], planner: recordPlanner, storage: store.service)
        try await source.save(to: original)
        let bytes = try XCTUnwrap(store.bytes(original))
        var record = try ProjectRecord.decode(bytes)
        let pins = record.pins
        record.pins = VersionPins(
            algorithms: [:], dataDigests: pins.dataDigests, engine: pins.engine, format: pins.format,
            profiles: pins.profiles, seedEncoding: pins.seedEncoding
        )
        store.set(try record.encode(), for: original)
        let opened = try await GenerationProject.open(from: original, planner: noReplayPlanner, storage: store.service)
        let report = await opened.replayReport()
        XCTAssertEqual(report.findings.map(\.path), [["pins", "algorithms", "taxonomy.families"]])
        await refuses("unavailablePins") { try await opened.run(.families()) }
    }

    func testMatchingDuplicateDecisionAndReservationIDsAreRejectedAtTheDecisionIndex() async throws {
        let store = RecordDrafts()
        let url = store.url("duplicate-decisions")
        let project = try GenerationProject(seed: 42, sources: [], planner: recordPlanner, storage: store.service)
        let source = await project.inspect().sources[0].id
        let proposed = try await project.run(.families())
        let choices = Dictionary(uniqueKeysWithValues: proposed.changes.enumerated().map { index, change in
            (change.id, Decision.replace(.addLineage(to: source, kind: .family, label: "Choice \(index)")))
        })
        _ = try await project.decide(choices, in: proposed.token)
        try await project.save(to: url)
        let clean = try XCTUnwrap(store.bytes(url))
        var record = try ProjectRecord.decode(clean)
        let version = record.reviews[0].versions[1]
        let review = version.review
        let first = review.changes[0]
        let second = review.changes[1]
        let duplicate = Change(content: second.content, decision: second.decision, id: first.id)
        let reservations = [
            version.replacements[0], ProjectReplacement(id: first.id, insertedID: version.replacements[1].insertedID)
        ]
        let malformed = Review(
            affectedTargets: review.affectedTargets, changes: [first, duplicate], findings: review.findings,
            id: review.id, token: review.token
        )
        record.reviews[0].versions[1] = ProjectReviewVersion(
            replacements: reservations, review: malformed, revision: version.revision
        )
        store.set(try record.encode(), for: url)
        await refuses("invalidProject", path: ["reviews", "0", "versions", "1", "review", "changes", "1", "id"]) {
            try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        }
        record.reviews[0].versions[1] = ProjectReviewVersion(
            replacements: reservations, review: review, revision: version.revision
        )
        store.set(try record.encode(), for: url)
        await refuses("invalidProject", path: ["reviews", "0", "versions", "1", "replacements", "1", "id"]) {
            try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        }
        store.set(clean, for: url)
        let cleanProject = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        _ = try await cleanProject.apply(review.token)
    }

    func testCompetingDecisionsStayPendingAndCanBeCorrectedAfterReopen() async throws {
        for replaceBoth in [false, true] {
            let store = RecordDrafts()
            let url = store.url("competing-decisions")
            let project = try GenerationProject(seed: 42, sources: [], planner: noReplayPlanner, storage: store.service)
            let source = await project.inspect().sources[0].id
            let proposed = try await project.propose(edits: [
                .renameSource(source, "First"), .addLineage(to: source, kind: .family, label: "New lineage")
            ])
            let insertion = proposed.changes[0].id
            let name = proposed.changes[1].id
            let revised = try await project.decide([
                insertion: .replace(.renameSource(source, "Second")),
                name: replaceBoth ? .replace(.renameSource(source, "First")) : .accept
            ], in: proposed.token)
            let pending = await project.inspect()
            await refuses("conflictingDecisions") { try await project.apply(revised.token) }
            let afterRefusal = await project.inspect()
            XCTAssertEqual(afterRefusal, pending)
            try await project.save(to: url)
            let saved = try XCTUnwrap(store.bytes(url))
            let reopened = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
            let choices = try await reopened.review(proposed.id)
            XCTAssertEqual(choices, revised)
            await refuses("conflictingDecisions") { try await reopened.apply(revised.token) }

            var forged = try ProjectRecord.decode(saved)
            let revision = try forged.advance()
            forged.reviews[0].closure = ProjectReviewClosure(acceptedAll: false, revision: revision, status: .applied)
            let baseline = forged.sources[0].snapshot
            let lastWins = replaceBoth ? "First" : "Second"
            let altered = try ProjectChanges.replacing(
                baseline, lineages: [], specification: SourceSpec(name: lastWins), variant: baseline.variant
            )
            forged.sources[0] = ProjectSource(revision: revision, snapshot: altered)
            XCTAssertThrowsError(try ProjectRecord.decode(forged.encode())) { error in
                XCTAssertEqual((error as? GenerationError)?.path, ["reviews", "0", "closure"])
            }

            let corrected = try await reopened.decide([insertion: .accept, name: .accept], in: revised.token)
            _ = try await reopened.apply(corrected.token)
            let after = await reopened.inspect()
            XCTAssertEqual(after.sources[0].specification.name, "First")
            XCTAssertEqual(after.sources[0].lineages.map(\.label), ["New lineage"])
        }
    }

    func testIndependentDecisionsCanRenameAndProtectOneInitiallyUnlockedLineage() async throws {
        let store = RecordDrafts()
        let url = store.url("rename-and-protect")
        let project = try GenerationProject(seed: 42, sources: [], planner: recordPlanner, storage: store.service)
        let seeded = try await project.run(.families())
        _ = try await project.acceptProposal(seeded.token)
        let source = await project.inspect().sources[0]
        let root = source.lineages[0].id
        let proposed = try await project.propose(edits: [
            .protectLineage(root, true), .addLineage(to: source.id, kind: .family, label: "Unused")
        ])
        let decided = try await project.decide([
            proposed.changes[0].id: .accept,
            proposed.changes[1].id: .replace(.renameLineage(root, "Reviewed"))
        ], in: proposed.token)
        _ = try await project.apply(decided.token)
        try await project.save(to: url)
        let reopened = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        let lineages = await reopened.inspect().sources[0].lineages
        XCTAssertEqual(lineages.count, source.lineages.count)
        XCTAssertEqual(lineages[0].label, "Reviewed")
        XCTAssertTrue(lineages[0].isProtected)
    }

    func testFindingOwnerMustBelongToThePlannedSourceAndSurvivesItsHistoricalRetirement() async throws {
        let store = RecordDrafts()
        let url = store.url("finding-owner")
        let project = try GenerationProject(
            seed: 42, sources: [SourceSpec(), SourceSpec()], planner: recordPlanner, storage: store.service
        )
        let seeded = try await project.run(.families())
        _ = try await project.acceptProposal(seeded.token)
        try await project.save(to: url)
        let snapshot = await project.inspect()
        let source = snapshot.sources[0]
        let neighbor = snapshot.sources[1].lineages[0].id.rawValue
        let retirement = source.lineages[0].id
        let kept = source.lineages[1]
        let projectOwner = snapshot.projectID.rawValue
        let step = try GenerationStep(path: "1")
        let foreignPlanner: FamilyPlanner = { source, counts, draw in
            let plan = try recordPlanner(source, counts, draw)
            let finding = Finding(code: "foreign", ownerID: neighbor, path: [], reason: "Wrong source.", severity: .blocker, step: step)
            return FamilyPlan(findings: [finding], removed: plan.removed, slots: plan.slots)
        }
        let wrongOwner = try await GenerationProject.open(from: url, planner: foreignPlanner, storage: store.service)
        await refuses("invalidFindingOwner", path: ["findings", "0", "ownerID"]) {
            try await wrongOwner.run(.families())
        }
        let afterRefusal = await wrongOwner.inspect()
        XCTAssertEqual(afterRefusal, snapshot)

        let validPlanner: FamilyPlanner = { source, _, _ in
            let findings = [projectOwner, source.id.rawValue, retirement.rawValue].map { owner in
                Finding(code: "retirement", ownerID: owner, path: [], reason: "Review retirement.", severity: .warning, step: step)
            }
            return FamilyPlan(
                findings: findings, removed: [retirement],
                slots: [PlannedSlot(kind: kept.kind, retainedID: kept.id, slot: kept.slot)]
            )
        }
        let reloaded = try await GenerationProject.open(from: url, planner: validPlanner, storage: store.service)
        let preview = try await reloaded.run(.families(for: source.id))
        _ = try await reloaded.acceptProposal(preview.token)
        try await reloaded.save(to: url)
        let reopened = try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        let accepted = await reopened.inspect()
        let history = try await reopened.review(preview.id)
        XCTAssertEqual(accepted.sources[0].lineages, [kept])
        XCTAssertEqual(history.findings.map(\.ownerID), [projectOwner, source.id.rawValue, retirement.rawValue])

        var record = try ProjectRecord.decode(XCTUnwrap(store.bytes(url)))
        let version = record.reviews[1].versions[0]
        let oldReview = version.review
        let foreign = Finding(code: "foreign", ownerID: neighbor, path: [], reason: "Wrong source.", severity: .warning, step: step)
        record.reviews[1].versions[0] = ProjectReviewVersion(
            replacements: version.replacements,
            review: Review(
                affectedTargets: [], changes: oldReview.changes, findings: [foreign], id: oldReview.id, token: oldReview.token
            ),
            revision: version.revision
        )
        store.set(try record.encode(), for: url)
        await refuses("invalidProject", path: ["reviews", "1", "versions", "0", "review", "findings", "0", "ownerID"]) {
            try await GenerationProject.open(from: url, planner: noReplayPlanner, storage: store.service)
        }
    }

    private func refuses<T>(_ code: String, path: [String]? = nil, _ operation: () async throws -> T) async {
        do {
            _ = try await operation()
            XCTFail("Expected \(code)")
        } catch {
            XCTAssertEqual((error as? GenerationError)?.code, code, String(describing: error))
            if let path { XCTAssertEqual((error as? GenerationError)?.path, path) }
        }
    }
}

private final class RecordDrafts: @unchecked Sendable {
    private let lock = NSLock()
    private var archives: [URL: Data] = [:]
    private var failure = false

    var failCommit: Bool {
        get { lock.withLock { failure } }
        set { lock.withLock { failure = newValue } }
    }

    var service: DraftStorage {
        DraftStorage(
            prepare: { destination, payload, expected in
                PreparedDraft(cancel: {}, commit: { try self.commit(payload, to: destination, expecting: expected) })
            },
            read: { destination in
                guard let payload = self.bytes(destination) else { throw Self.error("testMissing") }
                return OpenedDraft(archive: payload, payload: payload)
            }
        )
    }

    func bytes(_ url: URL) -> Data? {
        lock.withLock { archives[url] }
    }

    func set(_ bytes: Data, for url: URL) {
        lock.withLock { archives[url] = bytes }
    }

    func url(_ name: String) -> URL {
        URL(fileURLWithPath: "/G01RecordStore/\(name).lingva")
    }

    private func commit(_ payload: Data, to destination: URL, expecting expected: Data?) throws -> Data {
        try lock.withLock {
            if failure { throw Self.error("testWriteFailure") }
            if archives[destination] != expected { throw Self.error("testConflict") }
            archives[destination] = payload
            return payload
        }
    }

    private static func error(_ code: String) -> GenerationError {
        GenerationError(code, operation: "test", reason: "Injected storage error", action: "Retry.")
    }
}

private let noReplayPlanner: FamilyPlanner = { _, _, _ in
    throw GenerationError("plannerInvoked", operation: "test", reason: "Unexpected replay.", action: "Inspect the draft.")
}

private let recordPlanner: FamilyPlanner = { source, _, _ in
    FamilyPlan(
        findings: [], removed: [],
        slots: [1, 2].map { slot in
            PlannedSlot(kind: .family, retainedID: source.lineages.first { $0.slot == slot }?.id, slot: slot)
        }
    )
}
