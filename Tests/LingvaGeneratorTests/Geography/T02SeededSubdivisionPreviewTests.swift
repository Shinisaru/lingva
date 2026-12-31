import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T02SeededSubdivisionPreviewTests: XCTestCase {
    func testAcceptedDraftReopensWithSameOrderedProfilesPlansAndDraws() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("accepted.lingvagen")
        let project = try await acceptedProject(seed: 0)
        let record = await project.record
        try await project.save(to: archive)
        let bytes = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let restored = await reopened.record
        XCTAssertEqual(restored, record)
        let ids = try rootIDs(record)
        let branches = try preview(record, roots: ids)
        let restoredBranches = try preview(restored, roots: ids.reversed())

        let first = try scope(branches, root: ids[0], coordinate: 7)
        let second = try scope(
            branches, root: ids[1], coordinate: 8, geography: .continuous,
            layout: .explicit([
                .init(id: "first", terminalCount: .automatic),
                .init(id: "exact-unaddressed", terminalCount: .exact(3)),
                .init(id: "last", terminalCount: .automatic),
            ]), slots: [.init(coordinate: 1, id: "first"), .init(coordinate: 2, id: "last")]
        )
        let isolate = try scope(branches, root: ids[2], coordinate: .max, variant: 21, population: .small,
                                geography: .compact, layout: .explicit([.init(id: "isolate-unit", terminalCount: .exact(2))]))
        let inputs = [second, isolate, first]
        let result = try Preview.make(in: branches, scopes: inputs)
        XCTAssertEqual(result.seed, record.seed)
        XCTAssertEqual(result.scopes.map(\.rootID), [ids[1], ids[2], ids[0]])
        XCTAssertEqual(result.scopes.map(\.terminal), [second.terminal, .lineage(ids[2]), first.terminal])
        XCTAssertEqual(result.scopes.map(\.coordinate), [8, .max, 7])
        XCTAssertEqual(result.scopes.map(\.variant), [0, 21, 0])
        XCTAssertEqual(result.scopes[0].authoredSlotCoordinates, ["first": 1, "last": 2])
        XCTAssertEqual(result.scopes[0].profile.plan.units, [
            .init(slot: .authored("first"), terminalCount: 1),
            .init(slot: .authored("exact-unaddressed"), terminalCount: 3),
            .init(slot: .authored("last"), terminalCount: 2),
        ])
        XCTAssertEqual(result.scopes[0].draws.map(\.request.choice), [
            .populationClass, .subdivision(.splitUnit(.authored("first"))), .subdivision(.splitUnit(.authored("last"))),
        ])
        XCTAssertTrue(result.scopes[1].draws.isEmpty)
        XCTAssertEqual(result.scopes[1].profile.plan.terminalVarietyCount, 2)
        XCTAssertEqual(result.scopes[2].profile.population, .medium)
        XCTAssertEqual(result.scopes[2].profile.geography, .dispersed)
        XCTAssertEqual(result.scopes[2].profile.plan.units, [
            .init(slot: .initial, terminalCount: 1), .init(slot: .extra(1), terminalCount: 2),
        ])
        XCTAssertEqual(result.scopes[2].draws.map(\.request.choice), [
            .populationClass, .geography, .subdivision(.extraUnit(0)), .subdivision(.extraUnit(1)),
            .subdivision(.splitUnit(.initial)), .subdivision(.splitUnit(.extra(1))),
        ])
        try zip(result.scopes, inputs).forEach { plan, input in
            try assertRanks(plan, input: input, seed: result.seed)
        }

        let reordered = try Preview.make(in: restoredBranches, scopes: inputs.reversed())
        XCTAssertEqual(reordered.scopes, result.scopes.reversed())
        XCTAssertEqual(reordered.seed, result.seed)
        XCTAssertEqual(try Preview.make(in: restoredBranches, scopes: [first]).scopes, [result.scopes[2]])
        XCTAssertEqual(try Data(contentsOf: archive), bytes)
        let after = await reopened.record
        XCTAssertEqual(after, record)
    }

    func testCoordinatesStayWithTerminalsWhenProvisionalIDsAndUnitOrderChange() async throws {
        let project = try await acceptedProject(seed: 42)
        let record = await project.record
        let ids = try rootIDs(record)
        let before = try preview(record, roots: ids, prefix: "before")
        let after = try preview(record, roots: ids.reversed(), prefix: "after")
        let units: [DialectSubdivision.UnitRequest] = [
            .init(id: "first", terminalCount: .automatic), .init(id: "second", terminalCount: .automatic),
        ]
        let slots: [SubdivisionDrawStream.AuthoredSlot] = [.init(coordinate: 47, id: "first"),
                                                          .init(coordinate: 39, id: "second")]
        let previous = try scope(before, root: ids[0], coordinate: 9, variant: 5, population: .medium,
                                 geography: .continuous, layout: .explicit(units), slots: slots)
        let next = try scope(after, root: ids[0], coordinate: 9, variant: 5, population: .medium,
                             geography: .continuous, layout: .explicit(units.reversed()), slots: slots.reversed())
        XCTAssertNotEqual(previous.terminal, next.terminal)
        let a = try XCTUnwrap(Preview.make(in: before, scopes: [previous]).scopes.first)
        let b = try XCTUnwrap(Preview.make(in: after, scopes: [next]).scopes.first)
        XCTAssertEqual(a.rootID, b.rootID)
        XCTAssertEqual(a.authoredSlotCoordinates, b.authoredSlotCoordinates)
        XCTAssertEqual(a.profile.plan.units, b.profile.plan.units.reversed())
        XCTAssertEqual(a.draws.map(\.request.choice), b.draws.map(\.request.choice).reversed())
        XCTAssertEqual(a.draws.map(\.value), b.draws.map(\.value).reversed())
        XCTAssertNotEqual(a.profile.scopeID, b.profile.scopeID)
    }

    func testExactOverridesAndVariantChangesLeaveOtherScopesUntouched() async throws {
        let project = try await acceptedProject(seed: 0)
        let record = await project.record
        let ids = try rootIDs(record)
        let branches = try preview(record, roots: ids)
        let first = try scope(branches, root: ids[0], coordinate: 7)
        let second = try scope(branches, root: ids[2], coordinate: 8)
        let original = try Preview.make(in: branches, scopes: [first, second])
        let firstPlan = original.scopes[0]
        let fixed = try scope(branches, root: ids[0], coordinate: 7, population: firstPlan.profile.population,
                              geography: firstPlan.profile.geography)
        let withFixed = try Preview.make(in: branches, scopes: [fixed, second])
        XCTAssertEqual(withFixed.scopes[0].profile.plan, firstPlan.profile.plan)
        XCTAssertEqual(withFixed.scopes[0].draws, Array(firstPlan.draws.dropFirst(2)))
        XCTAssertEqual(withFixed.scopes[1], original.scopes[1])

        let varied = try scope(branches, root: ids[0], coordinate: 7, variant: 1)
        let changed = try Preview.make(in: branches, scopes: [varied, second])
        XCTAssertEqual(changed.scopes[0].profile.population, .small)
        XCTAssertEqual(changed.scopes[0].profile.geography, .compact)
        XCTAssertTrue(changed.scopes[0].profile.plan.reusesExistingVariety)
        XCTAssertEqual(changed.scopes[0].variant, 1)
        XCTAssertEqual(changed.scopes[1], original.scopes[1])
    }

    func testExplicitSelectionCanUseTwoTerminalsOfOneRootOrNone() async throws {
        let project = try await acceptedProject(seed: 42)
        let record = await project.record
        let ids = try rootIDs(record)
        let branches = try preview(record, roots: ids)
        let root = try XCTUnwrap(branches.automatic.roots.first)
        let terminals = try [XCTUnwrap(root.terminals.first), XCTUnwrap(root.terminals.dropFirst().first)]
        let selected = try [
            scope(branches, root: ids[0], terminal: terminals[1], coordinate: 1),
            scope(branches, root: ids[0], terminal: terminals[0], coordinate: .max),
        ]
        let actual = try Preview.make(in: branches, scopes: selected)
        XCTAssertEqual(actual.scopes.map(\.rootID), [ids[0], ids[0]])
        XCTAssertEqual(actual.scopes.map(\.terminal), terminals.reversed())
        XCTAssertEqual(actual.scopes.map(\.coordinate), [1, .max])
        try zip(actual.scopes, selected).forEach { plan, input in
            try assertRanks(plan, input: input, seed: actual.seed)
        }
        let empty = try Preview.make(in: branches, scopes: [])
        XCTAssertEqual(empty.seed, record.seed)
        XCTAssertTrue(empty.scopes.isEmpty)
    }

    func testIndexedSelectionAndCoordinateFailuresLeaveTheAcceptedDraftIntact() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("accepted.lingvagen")
        let project = try await acceptedProject(seed: 42)
        try await project.save(to: archive)
        let bytes = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let record = await reopened.record
        let state = await reopened.inspect()
        let ids = try rootIDs(record)
        let branches = try preview(record, roots: [ids[0], ids[2]])
        let family = try scope(branches, root: ids[0], coordinate: 11)
        let isolate = try scope(branches, root: ids[2], coordinate: 12)
        let familyID = terminalID(family.terminal)
        let internalBranch = try XCTUnwrap(branches.automatic.bindings.branchID(at: .init(path: [.right], rootID: ids[0].rawValue)))
        let coordinateError = "invalidValue"
        let selectionCases: [(Scope, String, String, String)] = try [
            (scope(branches, root: ids[1], terminal: family.terminal, coordinate: 12),
             "missingSubdivisionRoot", ids[1].rawValue, "rootID"),
            (scope(branches, root: ids[2], terminal: .branch("missing"), coordinate: 12),
             "missingSubdivisionTerminal", "missing", "terminal"),
            (scope(branches, root: ids[2], terminal: family.terminal, coordinate: 12),
             "foreignSubdivisionTerminal", familyID, "terminal"),
            (scope(branches, root: ids[2], terminal: .branch(ids[2].rawValue), coordinate: 12),
             "subdivisionTerminalKindMismatch", ids[2].rawValue, "terminal"),
            (scope(branches, root: ids[0], terminal: .lineage(ids[0]), coordinate: 12),
             "nonterminalSubdivisionTaxon", ids[0].rawValue, "terminal"),
            (scope(branches, root: ids[0], terminal: .branch(internalBranch), coordinate: 12),
             "nonterminalSubdivisionTaxon", internalBranch, "terminal"),
            (scope(branches, root: ids[0], terminal: family.terminal, coordinate: 12),
             "duplicateSubdivisionTerminal", familyID, "terminal"),
            (scope(branches, root: ids[2], coordinate: 11, variant: .max),
             coordinateError, ids[2].rawValue, "coordinate"),
            (scope(branches, root: ids[2], coordinate: 0), coordinateError, ids[2].rawValue, "coordinate"),
        ]
        selectionCases.forEach { invalid, code, id, field in
            assertError(code, owner: id, path: ["scopes", "1", field]) {
                try Preview.make(in: branches, scopes: [family, invalid])
            }
        }

        let layout = DialectSubdivision.Layout.explicit([
            .init(id: "exact", terminalCount: .exact(2)), .init(id: "needs-draw", terminalCount: .automatic),
        ])
        let missingAddress = try scope(branches, root: ids[2], coordinate: 12, layout: layout)
        assertError(coordinateError, owner: ids[2].rawValue, path: ["scopes", "1", "units", "1", "coordinate"]) {
            try Preview.make(in: branches, scopes: [family, missingAddress])
        }
        let duplicateAddress = try scope(branches, root: ids[2], coordinate: 12, layout: layout, slots: [
            .init(coordinate: 1, id: "exact"), .init(coordinate: 1, id: "needs-draw"),
        ])
        assertError(coordinateError, owner: ids[2].rawValue, path: ["scopes", "1", "authoredSlots", "1", "coordinate"]) {
            try Preview.make(in: branches, scopes: [family, duplicateAddress])
        }
        let tooSmall = try scope(branches, root: ids[2], coordinate: 12, layout: layout, capacity: 1)
        assertError("subdivisionCapacityExceeded", owner: ids[2].rawValue, path: ["scopes", "1", "units", "0", "terminalCount"]) {
            try Preview.make(in: branches, scopes: [family, tooSmall])
        }

        XCTAssertEqual(try Data(contentsOf: archive), bytes)
        let after = await reopened.record
        let afterState = await reopened.inspect()
        XCTAssertEqual(after, record)
        XCTAssertEqual(afterState, state)
        let valid = try Preview.make(in: branches, scopes: [family, isolate])
        XCTAssertEqual(valid.scopes.count, 2)
    }
}

private extension T02SeededSubdivisionPreviewTests {
    typealias Preview = SeededSubdivisionPreview
    typealias Scope = Preview.Scope

    func acceptedProject(seed: UInt64) async throws -> GenerationProject {
        let project = try GenerationProject(seed: seed, sources: [
            SourceSpec(name: "West", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "East", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Isolate", counts: .exact(families: 0, isolates: 1)),
        ])
        let proposal = try await project.run(.families())
        _ = try await project.acceptProposal(proposal.token)
        return project
    }

    func assertError(
        _ code: String, owner: String, path: [String], file: StaticString = #filePath, line: UInt = #line,
        _ run: () throws -> Preview
    ) {
        XCTAssertThrowsError(try run(), file: file, line: line) { failure in
            let issue = failure as? GenerationError
            XCTAssertEqual(issue?.code, code, file: file, line: line)
            XCTAssertEqual(issue?.ownerID, owner, file: file, line: line)
            XCTAssertEqual(issue?.path, path, file: file, line: line)
            XCTAssertFalse(issue?.action.isEmpty ?? true, file: file, line: line)
        }
    }

    func assertRanks(_ plan: Preview.ScopePlan, input: Scope, seed: UInt64,
                     file: StaticString = #filePath, line: UInt = #line) throws {
        let id = terminalID(input.terminal)
        let stream = try SubdivisionDrawStream(seed: seed, scopes: [
            .init(authoredSlots: input.authoredSlots, coordinate: input.coordinate, id: id, variant: input.variant),
        ])
        let expected = try XCTUnwrap(SubdivisionProfileTrial.plan([
            .init(id: id, population: input.population, geography: input.geography, layout: input.layout, capacity: input.capacity),
        ], draw: stream.draw).first)
        XCTAssertEqual(plan.profile, expected, file: file, line: line)
        XCTAssertEqual(plan.draws.map(\.request), expected.requests, file: file, line: line)
        XCTAssertEqual(plan.draws.map(\.value), try expected.requests.map(stream.draw), file: file, line: line)
    }

    func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(
            "T02SeededProfiles-\(UUID().uuidString)", isDirectory: true
        )
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }

    func preview(_ record: ProjectRecord, roots: [LineageID], prefix: String = "seeded") throws -> SeededBranchPreview {
        try SeededBranchPreview.make(record: record, rootIDs: roots, settings: .init(splitRate: .oneQuarter, rootVariant: 4)) {
            "\(prefix):\($0.rootID):\($0.path.map(\.rawValue).joined())"
        }
    }

    func rootIDs(_ record: ProjectRecord) throws -> [LineageID] {
        try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
    }

    func scope(
        _ preview: SeededBranchPreview, root: LineageID, terminal: AutomaticBranchForest.Terminal? = nil,
        coordinate: UInt64, variant: UInt64 = 0, population: DialectTrial.Population? = nil,
        geography: DialectTrial.Geography? = nil, layout: DialectSubdivision.Layout = .automatic,
        capacity: Int = 8, slots: [SubdivisionDrawStream.AuthoredSlot] = []
    ) throws -> Scope {
        let selected = try terminal ?? XCTUnwrap(preview.automatic.roots.first { $0.id == root }?.terminals.first)
        return Scope(rootID: root, terminal: selected, coordinate: coordinate, variant: variant, population: population,
                     geography: geography, layout: layout, capacity: capacity, authoredSlots: slots)
    }

    func terminalID(_ terminal: AutomaticBranchForest.Terminal) -> String {
        switch terminal {
        case .branch(let id): id
        case .lineage(let id): id.rawValue
        }
    }
}
