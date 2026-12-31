import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class G05LiveTests: XCTestCase {
    func testEditedAndAuthoredRetirementsRequireExactCountsAndIndividualWarnings() async throws {
        let url = try draft()
        let project = try GenerationProject(seed: 42)
        let first = try await project.run(.families())
        _ = try await project.acceptProposal(first.token)
        let source = await project.inspect().sources[0]
        let renamed = source.lineages[0]
        let edit = try await project.propose(edits: [
            .renameLineage(renamed.id, "Aven"), .addLineage(to: source.id, kind: .family, label: "Tari")
        ])
        _ = try await project.acceptProposal(edit.token)
        let before = await project.inspect().sources[0]
        let authored = try XCTUnwrap(before.lineages.first { $0.origin == .authored })
        let override = GenerationRequest.families(for: source.id, counts: .exact(families: 0, isolates: 1))
        let review = try await project.run(override)
        XCTAssertEqual(review.findings.map(\.ownerID), [renamed.id.rawValue, authored.id.rawValue])
        XCTAssertTrue(review.findings.allSatisfy { $0.code == "editedLineageRemoval" && $0.severity == .warning })
        let policy = RetirementPolicy(counts: .automatic(breadth: 0), findings: review.findings, source: before)
        XCTAssertFalse(policy.permits(authored))
        try await project.save(to: url)
        let reopened = try await GenerationProject.open(from: url)
        let pending = try await reopened.review(review.id)
        XCTAssertEqual(pending, review)
        _ = try await reopened.discard(pending.token)
        let afterDiscard = await reopened.inspect().sources[0]
        XCTAssertEqual(afterDiscard, before)
        let retry = try await reopened.run(override)
        _ = try await reopened.acceptProposal(retry.token)
        try await reopened.save(to: url)
        let saved = try await GenerationProject.open(from: url)
        let final = await saved.inspect().sources[0]
        XCTAssertEqual(final.lineages.map(\.kind), [.isolate])
        let history = try await saved.review(retry.id)
        XCTAssertEqual(history.findings, review.findings)

        let data = try await DraftStorage.live.read(url).payload
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        let damaged = text.replacingOccurrences(of: "editedLineageRemoval", with: "otherWarning")
        XCTAssertNotEqual(text, damaged)
        XCTAssertThrowsError(try ProjectRecord.decode(Data(damaged.utf8))) { error in
            XCTAssertEqual((error as? GenerationError)?.code, "invalidProject")
        }
    }

    func testEmptyReviewKeepsItsOriginalSourceAcrossReopen() async throws {
        let url = try draft()
        let project = try GenerationProject(seed: 42, sources: [SourceSpec(), SourceSpec()])
        let first = try await project.run(.families())
        _ = try await project.acceptProposal(first.token)
        let second = await project.inspect().sources[1]
        let again = try await project.run(.families(for: second.id))
        XCTAssertTrue(again.changes.isEmpty)
        XCTAssertEqual(again.sources, [
            ReviewSource(counts: .automatic(breadth: 0), id: second.id, protectedIDs: [], variant: 0)
        ])
        try await project.save(to: url)
        let restored = try await GenerationProject.open(from: url).review(again.id)
        XCTAssertEqual(restored, again)
    }

    func testExactCountsPrioritizeCompatibleEditsEvenWithExtraWarnings() async throws {
        let project = try GenerationProject(seed: 42)
        let first = try await project.run(.families())
        _ = try await project.acceptProposal(first.token)
        let source = await project.inspect().sources[0]
        let rename = try await project.propose(edits: [.renameLineage(source.lineages[2].id, "Tari")])
        _ = try await project.acceptProposal(rename.token)
        let edited = await project.inspect().sources[0]
        let root = edited.lineages[2]
        let warning = try Finding(
            code: "editedLineageRemoval", ownerID: root.id.rawValue, path: ["lineages", "2"],
            reason: "Removal", severity: .warning, step: GenerationStep(path: "1")
        )
        let policy = RetirementPolicy(counts: .exact(families: 1, isolates: 0), findings: [warning], source: edited)
        XCTAssertFalse(policy.permits(root))
        XCTAssertTrue(policy.permits(edited.lineages[0]))
    }

    func testInterleavedAuthoredInsertionsKeepAllocationOrderAcrossReopen() async throws {
        let project = try GenerationProject(seed: 42, sources: [SourceSpec(name: "Same"), SourceSpec(name: "Same")])
        let sources = await project.inspect().sources
        let review = try await project.propose(edits: [
            .addLineage(to: sources[1].id, kind: .family, label: "Second source"),
            .addLineage(to: sources[0].id, kind: .isolate, label: "First source"),
            .addLineage(to: sources[1].id, kind: .isolate, label: "Second source again")
        ])
        let ids = review.changes.compactMap { change -> String? in
            switch change.content {
            case .insertion(let lineage): lineage.id.rawValue
            default: nil
            }
        }
        let projectID = await project.inspect().projectID.rawValue
        XCTAssertEqual(ids, [2, 1, 3].map { "\(projectID):lineage:\($0)" })
        let url = try draft()
        try await project.save(to: url)
        let reopened = try await GenerationProject.open(from: url)
        let pending = try await reopened.review(review.id)
        XCTAssertEqual(pending, review)
        _ = try await reopened.acceptProposal(pending.token)
        let next = try await reopened.propose(edits: [
            .addLineage(to: sources[0].id, kind: .family, label: "Next")
        ])
        guard case .insertion(let root) = next.changes.first?.content else { return XCTFail("Expected insertion") }
        XCTAssertEqual(root.id.rawValue, "\(projectID):lineage:4")
    }

    func testLiveUpgradeSimulationPreservesAcceptedStateAndOriginalBytes() async throws {
        let url = try draft()
        let copy = url.deletingLastPathComponent().appendingPathComponent("upgraded.lingva")
        let project = try GenerationProject(seed: 42)
        let initial = try await project.run(.families())
        _ = try await project.acceptProposal(initial.token)
        _ = try await project.run(.families(), variation: .alternative(1))
        let before = await project.inspect()
        try await project.save(to: url)
        let original = try Data(contentsOf: url)
        let pins = before.pins
        let future = VersionPins(
            algorithms: ["taxonomy.families": "2"], dataDigests: pins.dataDigests, engine: pins.engine,
            format: pins.format, profiles: pins.profiles, seedEncoding: pins.seedEncoding
        )
        let blocked = try await GenerationProject.open(
            from: url, planner: FamilyPlanning.plan, storage: .live, availablePins: future
        )
        let preview = try await blocked.previewUpgrade(using: .init(sourcePins: pins, targetPins: future))
        _ = try await blocked.applyUpgrade(preview.token, to: copy)
        let upgraded = try await GenerationProject.open(
            from: copy, planner: FamilyPlanning.plan, storage: .live, availablePins: future
        )
        let after = await upgraded.inspect()
        XCTAssertEqual(after.sources, before.sources)
        XCTAssertEqual(after.pins, future)
        XCTAssertTrue(after.pending.isEmpty)
        XCTAssertEqual(try Data(contentsOf: url), original)
        let retained = try await GenerationProject.open(from: url).inspect()
        XCTAssertEqual(retained, before)
    }

    func testOriginalAllocationAndChangeErrorsPointToStoredFields() async throws {
        let project = try GenerationProject(seed: 42)
        let preview = try await project.run(.families())
        let record = await project.record
        let text = try XCTUnwrap(String(data: record.encode(), encoding: .utf8))
        let first = preview.changes[0]
        let changes = ["reviews", "0", "versions", "0", "review", "changes", "0"]
        let duplicate = text.replacingOccurrences(of: first.id.rawValue, with: preview.changes[1].id.rawValue)
        assertInvalid(Data(duplicate.utf8), at: changes + ["id"])
        guard case .insertion(let lineage) = first.content else { return XCTFail("Expected an insertion") }
        let foreign = text.replacingOccurrences(of: lineage.id.rawValue, with: "foreign:lineage:1")
        let field = ["content", "insertion", "_0", "id"]
        assertInvalid(Data(foreign.utf8), at: changes + field)
        let high = text.replacingOccurrences(of: lineage.id.rawValue, with: "\(record.projectID.rawValue):lineage:999")
        assertInvalid(Data(high.utf8), at: changes + field)
        guard case .insertion(let second) = preview.changes[1].content else { return XCTFail("Expected insertion") }
        let repeated = text.replacingOccurrences(of: second.id.rawValue, with: lineage.id.rawValue)
        assertInvalid(Data(repeated.utf8), at: Array(changes.dropLast()) + ["1"] + field)
        let repeatedFirst = text.replacingOccurrences(of: lineage.id.rawValue, with: second.id.rawValue)
        assertInvalid(Data(repeatedFirst.utf8), at: Array(changes.dropLast()) + ["1"] + field)
    }

    func testProtectedSeventhSlotSurvivesContractionAndConflictingRetry() async throws {
        let url = try draft()
        let project = try GenerationProject(seed: 1, sources: [
            SourceSpec(counts: .exact(families: 6, isolates: 1))
        ])
        let first = try await project.run(.families())
        _ = try await project.acceptProposal(first.token)
        let source = await project.inspect().sources[0]
        let id = source.lineages[6].id
        let edit = try await project.propose(edits: [.protectLineage(id, true)])
        _ = try await project.acceptProposal(edit.token)
        let shrink = try await project.run(.families(for: source.id, counts: .exact(families: 0, isolates: 1)))
        _ = try await project.acceptProposal(shrink.token)
        try await project.save(to: url)
        let saved = try await GenerationProject.open(from: url)
        let snapshot = await saved.inspect()
        XCTAssertEqual(snapshot.sources[0].lineages.map(\.slot), [7])
        XCTAssertEqual(snapshot.sources[0].lineages.map(\.id), [id])
        do {
            _ = try await saved.run(.families(for: source.id, counts: .exact(families: 1, isolates: 0)))
            XCTFail("Expected protection conflict")
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, "protectedLineageConflict")
            XCTAssertEqual(error.ownerID, id.rawValue)
            XCTAssertTrue(error.reason.contains("1 family and 0 isolates"))
            XCTAssertTrue(error.action.contains("0 families and 1 isolate"))
        }
        let unchanged = await saved.inspect()
        XCTAssertEqual(unchanged, snapshot)
    }

    func testRetirementWarningsMatchTheProposalDespiteLaterChoices() async throws {
        let project = try GenerationProject(seed: 42)
        let first = try await project.run(.families())
        _ = try await project.acceptProposal(first.token)
        let source = await project.inspect().sources[0]
        let kept = source.lineages[0]
        let removed = source.lineages[2]
        let edits = try await project.propose(edits: [
            .renameLineage(kept.id, "Ford"), .renameLineage(removed.id, "Ford")
        ])
        _ = try await project.acceptProposal(edits.token)
        let proposal = try await project.run(.families(for: source.id, counts: .exact(families: 1, isolates: 2)))
        XCTAssertEqual(proposal.findings.map(\.ownerID), [removed.id.rawValue])
        let warning = try XCTUnwrap(proposal.findings.first)
        let surplus = Finding(
            code: warning.code, ownerID: kept.id.rawValue, path: ["lineages", "0"],
            reason: warning.reason.replacingOccurrences(of: "slot 3", with: "slot 1"),
            severity: .warning, step: warning.step
        )
        let record = await project.record
        let version = record.reviews[2].versions[0]
        let review = version.review
        func payload(_ findings: [Finding]) throws -> Data {
            var copy = record
            let modified = Review(
                affectedTargets: [], changes: review.changes, findings: findings,
                id: review.id, token: review.token
            )
            copy.reviews[2].versions[0] = ProjectReviewVersion(
                replacements: [], review: modified, revision: version.revision
            )
            return try copy.encode()
        }
        let path = ["reviews", "2", "versions", "0", "review"]
        assertInvalid(try payload([]), at: path + ["changes", "0"])
        assertInvalid(try payload([warning, surplus]), at: path + ["findings", "1"])
        let unrelated = Finding(
            code: "other", ownerID: kept.id.rawValue, path: ["lineages", "0"],
            reason: "Retained label", severity: .information, step: warning.step
        )
        XCTAssertNoThrow(try ProjectRecord.decode(payload([unrelated, warning])))

        let choices = Dictionary(uniqueKeysWithValues: proposal.changes.map { ($0.id, Decision.reject) })
        let decided = try await project.decide(choices, in: proposal.token)
        _ = try await project.apply(decided.token)
        let original = await project.record
        let restored = try ProjectRecord.decode(original.encode())
        XCTAssertEqual(restored.sources, record.sources)
        XCTAssertEqual(restored.reviews[2].current.review.findings, [warning])
    }

    private func assertInvalid(_ payload: Data, at path: [String]) {
        XCTAssertThrowsError(try ProjectRecord.decode(payload)) { error in
            XCTAssertEqual((error as? GenerationError)?.code, "invalidProject")
            XCTAssertEqual((error as? GenerationError)?.path, path)
        }
    }

    private func draft() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        return directory.appendingPathComponent("draft.lingva")
    }
}
