import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T03RetrySubdivisionTests: XCTestCase {
    func testChainedRetriesRequireNewSelectionsAndKeepDisjointPlansAndDraws() async throws {
        let project = try await acceptedProject()
        let record = await project.record
        let fixture = try Fixture(record)
        let west = fixture.roots[0]
        let east = fixture.roots[1]
        let initialRight = try fixture.id([.right])
        let retiredLeaf = try fixture.id([.right, .left])
        let stable = try stableScopes(fixture)
        let retiring = branchScope(west, retiredLeaf, coordinate: 4, variant: 11)
        let originalScopes = stable + [retiring]
        // A bare function reference retains its inferred original signature.
        let make = Preview.make
        let original = try make(fixture.seeded, originalScopes)
        XCTAssertEqual(try Preview.makeAfterRetry(in: fixture.initial, scopes: originalScopes), original)
        XCTAssertTrue(original.scopes[2].profile.plan.reusesExistingVariety)

        let sameShape = try fixture.initial.retry(selectedID: initialRight, variation: .alternative(10), reservedIDs: []) { _ in
            throw UnexpectedAllocation()
        }
        XCTAssertFalse(sameShape.replay.draws.isEmpty)
        XCTAssertEqual(try Preview.makeAfterRetry(in: sameShape.projection, scopes: originalScopes), original)
        let shrink = try retry(sameShape.projection, selected: initialRight, variant: 5, prefix: "shrink")
        let shrunkenID = try fixture.id([.right], in: shrink.projection)
        XCTAssertTrue(shrink.retiredIDs.contains(retiredLeaf))
        assertError("missingSubdivisionTerminal", owner: retiredLeaf, path: ["scopes", "3", "terminal"]) {
            try Preview.makeAfterRetry(in: shrink.projection, scopes: originalScopes)
        }
        let stableOnly = try Preview.makeAfterRetry(in: shrink.projection, scopes: stable)
        XCTAssertEqual(stableOnly.scopes, Array(original.scopes.prefix(stable.count)))
        XCTAssertFalse(stableOnly.scopes.contains { $0.terminal == .branch(shrunkenID) })
        let selected = branchScope(west, shrunkenID, coordinate: 91, variant: 19)
        let collapsed = try Preview.makeAfterRetry(in: shrink.projection, scopes: [selected] + stable)
        XCTAssertEqual(collapsed.scopes.first?.terminal, selected.terminal)
        XCTAssertEqual(collapsed.scopes.first?.coordinate, 91)
        XCTAssertEqual(collapsed.scopes.first?.variant, 19)
        try assertDirectDraws(collapsed, scopes: [selected] + stable)

        let grow = try retry(shrink.projection, selected: shrunkenID, variant: 4, prefix: "grow", reserved: Set(shrink.retiredIDs))
        let replacement = try fixture.id([.right, .left], in: grow.projection)
        let inner = try fixture.id([.right], in: grow.projection)
        XCTAssertNotEqual(replacement, retiredLeaf)
        [retiring, selected].forEach { oldScope in
            assertError("missingSubdivisionTerminal", owner: id(oldScope.terminal), path: ["scopes", "1", "terminal"]) {
                try Preview.makeAfterRetry(in: grow.projection, scopes: [stable[0], oldScope])
            }
        }
        assertError("nonterminalSubdivisionTaxon", owner: inner, path: ["scopes", "1", "terminal"]) {
            try Preview.makeAfterRetry(in: grow.projection, scopes: [stable[0], branchScope(west, inner, coordinate: 92)])
        }
        assertError("foreignSubdivisionTerminal", owner: replacement, path: ["scopes", "1", "terminal"]) {
            try Preview.makeAfterRetry(in: grow.projection, scopes: [stable[0], branchScope(east, replacement, coordinate: 92)])
        }
        let newSelection = branchScope(west, replacement, coordinate: 92, variant: 23)
        let regrown = try Preview.makeAfterRetry(in: grow.projection, scopes: stable + [newSelection])
        let reversed = try Preview.makeAfterRetry(in: grow.projection, scopes: [newSelection] + stable.reversed())
        XCTAssertEqual(reversed.scopes, regrown.scopes.reversed())
        XCTAssertEqual(regrown.scopes.dropLast(), stableOnly.scopes[...])
        try assertDirectDraws(regrown, scopes: stable + [newSelection])
        XCTAssertEqual(try Preview.makeAfterRetry(in: grow.projection, scopes: []).scopes, [])

        let otherFamily = try retry(
            grow.projection, selected: east.rawValue, variant: 5, prefix: "east",
            reserved: Set(shrink.retiredIDs + grow.retiredIDs)
        )
        let unaffected = [newSelection, stable[2], stable[0]]
        let after = try Preview.makeAfterRetry(in: otherFamily.projection, scopes: unaffected)
        XCTAssertEqual(after.scopes, [regrown.scopes[3], regrown.scopes[2], regrown.scopes[0]])
    }

    func testInitialAndRetryEntryPointsPreserveExactDiagnosticsAndTheirPrecedence() async throws {
        let project = try await acceptedProject()
        let record = await project.record
        let fixture = try Fixture(record)
        let (west, east, isolate) = (fixture.roots[0], fixture.roots[1], fixture.roots[2])
        let valid = try stableScopes(fixture)
        let leaf = id(valid[0].terminal)
        let anchor = try fixture.id([.right])
        let missing = try LineageID(rawValue: "unknown-root")
        let layout = DialectSubdivision.Layout.explicit([.init(id: "fixed", terminalCount: .exact(2)),
                                                         .init(id: "auto", terminalCount: .automatic)])
        let cases: [(Scope, String, String, [String])] = [
            (branchScope(missing, leaf, coordinate: 91), "missingSubdivisionRoot", missing.rawValue, ["rootID"]),
            (branchScope(west, "unknown-leaf", coordinate: 91), "missingSubdivisionTerminal", "unknown-leaf", ["terminal"]),
            (branchScope(east, leaf, coordinate: 91), "foreignSubdivisionTerminal", leaf, ["terminal"]),
            (branchScope(west, anchor, coordinate: 91), "nonterminalSubdivisionTaxon", anchor, ["terminal"]),
            (branchScope(isolate, isolate.rawValue, coordinate: 91), "subdivisionTerminalKindMismatch", isolate.rawValue, ["terminal"]),
            (branchScope(west, leaf, coordinate: 91), "duplicateSubdivisionTerminal", leaf, ["terminal"]),
            (branchScope(east, id(valid[1].terminal), coordinate: valid[0].coordinate),
             "invalidValue", id(valid[1].terminal), ["coordinate"]),
            (Scope(rootID: east, terminal: valid[1].terminal, coordinate: 91, variant: 0, population: nil,
                   geography: nil, layout: layout, capacity: 6), "invalidValue", id(valid[1].terminal), ["units", "1", "coordinate"]),
            (Scope(rootID: east, terminal: valid[1].terminal, coordinate: 91, variant: 0, population: nil,
                   geography: nil, layout: layout, capacity: 1),
             "subdivisionCapacityExceeded", id(valid[1].terminal), ["units", "0", "terminalCount"])
        ]
        let retried = try fixture.initial.retry(selectedID: isolate.rawValue, reservedIDs: []) { _ in throw UnexpectedAllocation() }
        cases.forEach { bad, code, owner, path in
            let inputs = [valid[0], bad]
            let initial = diagnostic { try Preview.make(in: fixture.seeded, scopes: inputs) }
            let retry = diagnostic { try Preview.makeAfterRetry(in: retried.projection, scopes: inputs) }
            XCTAssertEqual(initial, retry)
            XCTAssertEqual(retry?.code, code)
            XCTAssertEqual(retry?.ownerID, owner)
            XCTAssertEqual(retry?.path, ["scopes", "1"] + path)
        }

        // All selected terminals are checked before constructing the stream, even with a bad earlier coordinate.
        let badCoordinate = branchScope(west, leaf, coordinate: 0)
        let badTerminal = branchScope(west, "unknown-leaf", coordinate: 91)
        assertError("missingSubdivisionTerminal", owner: "unknown-leaf", path: ["scopes", "1", "terminal"]) {
            try Preview.makeAfterRetry(in: retried.projection, scopes: [badCoordinate, badTerminal])
        }
    }

    func testReopenedDraftReachesTheMapThroughARetriedTerminal() async throws {
        let project = try await acceptedProject()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("T03RetrySubdivision-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("step1.lingvagen")
        let accepted = await project.record
        try await project.save(to: archive)
        let bytes = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let record = await reopened.record
        XCTAssertEqual(record, accepted)
        let fixture = try Fixture(record)
        let originalRight = try fixture.id([.right])
        let shrink = try retry(fixture.initial, selected: originalRight, variant: 5, prefix: "shrink")
        let right = try fixture.id([.right], in: shrink.projection)
        let grow = try retry(shrink.projection, selected: right, variant: 4, prefix: "grow", reserved: Set(shrink.retiredIDs))
        let path: [ScopedBranchTrial.Direction] = [.right, .left]
        let ford = try fixture.id(path, in: grow.projection)
        let sola = fixture.roots[2].rawValue
        let scope = Scope(
            rootID: fixture.roots[0], terminal: .branch(ford), coordinate: 8, variant: 0, population: .medium,
            geography: nil, layout: .explicit([.init(id: "north", terminalCount: .exact(1)),
                                              .init(id: "south", terminalCount: .exact(1))]), capacity: 2
        )
        let isolate = isolateScope(fixture.roots[2])
        let subdivision = try Preview.makeAfterRetry(in: grow.projection, scopes: [isolate, scope])
        try assertDirectDraws(subdivision, scopes: [isolate, scope])
        XCTAssertTrue(subdivision.scopes[0].profile.plan.reusesExistingVariety)

        // The map caller supplies final slot bindings, expanded descent, an independent speaker
        // allocation forest, placement blocks/links and coordinates for the requested draws.
        let north = "map:north"
        let south = "map:south"
        let bindings: [SeededMapPreview.TerminalBinding] = [
            .init(scopeID: ford, terminals: [.init(id: north, position: 0, slot: .authored("north")),
                                            .init(id: south, position: 0, slot: .authored("south"))]),
            .init(scopeID: sola, terminals: [.init(id: sola, position: 0, slot: .initial)])
        ]
        let nodes = grow.projection.nodes.map { node in
            node.id == ford ? OrderedBranchForest.Node(id: ford, parentID: node.parentID, rootID: node.rootID,
                                                       childIDs: [north, south]) : node
        } + [.init(id: north, parentID: ford, rootID: scope.rootID.rawValue),
             .init(id: south, parentID: ford, rootID: scope.rootID.rawValue)]
        let descent = try OrderedBranchForest(nodes: nodes)
        let population: [PopulationTrial.Node] = [
            .init(id: "coast", placement: .root),
            .init(id: north, placement: .child(parentID: "coast", request: .automatic)),
            .init(id: sola, placement: .child(parentID: "coast", request: .fixed(.init(1, 4)))),
            .init(id: "off-map", placement: .child(parentID: "coast", request: .weighted(2))),
            .init(id: south, placement: .root)
        ]
        let populationCoordinates: [LocalityDrawStream.Binding] = [.init(coordinate: 31, id: north, variant: 2)]
        let placementCoordinates: [LocalityDrawStream.Binding] = [
            .init(coordinate: 41, id: north, variant: 3), .init(coordinate: 42, id: south, variant: 3),
            .init(coordinate: 43, id: sola, variant: 3)
        ]
        let map = try SeededMapPreview.make(
            subdivision: subdivision, bindings: bindings, descent: descent, population: population,
            blocks: [[south, north], [sola]], ordering: .ranked, inclusions: [(north, sola)], exclusions: [(north, south)],
            populationCoordinates: populationCoordinates, placementCoordinates: placementCoordinates
        )

        let direct = try LocalityDrawStream(seed: record.seed, population: populationCoordinates, placement: placementCoordinates)
        let northRank = try direct.placementRank(north)
        let southRank = try direct.placementRank(south)
        let solaRank = try direct.placementRank(sola)
        XCTAssertEqual(map.placementDraws, [.init(id: south, rank: southRank), .init(id: north, rank: northRank),
                                           .init(id: sola, rank: solaRank)])
        XCTAssertEqual(map.map.blocks, [northRank <= southRank ? [north, south] : [south, north], [sola]])
        let request = PopulationTrial.RankRequest(bound: 4, id: north)
        let rank = try direct.weightRank(request)
        XCTAssertEqual(map.populationDraws, [.init(rank: rank, request: request)])
        let share = [SpeakerShares.Fraction(1, 4), .init(3, 8), .init(9, 20), .init(1, 2)][Int(rank)]
        XCTAssertEqual(map.map.localities.map(\.id), [north, south, sola])
        XCTAssertEqual(map.map.localities.map(\.descentParentID), [ford, ford, nil])
        XCTAssertEqual(map.map.localities.map(\.descentRootID), [scope.rootID.rawValue, scope.rootID.rawValue, sola])
        XCTAssertEqual(map.map.localities.map(\.population.shares.shareOfRoot), [share, .init(1, 1), .init(1, 4)])
        XCTAssertEqual(map.map.localities[0].neighbours, [sola: [.explicitlyIncluded]])
        XCTAssertTrue(map.map.localities[1].neighbours.isEmpty)
        XCTAssertEqual(map.map.localities[2].neighbours, [north: [.explicitlyIncluded]])
        XCTAssertEqual(map.scopes.map(\.subdivision), subdivision.scopes.reversed())
        XCTAssertEqual(try Data(contentsOf: archive), bytes)
        let after = await reopened.record
        XCTAssertEqual(after, record)
    }
}

private extension T03RetrySubdivisionTests {
    struct Fixture {
        let initial: BranchRetryBindings
        let roots: [LineageID]
        let seeded: SeededBranchPreview

        init(_ record: ProjectRecord) throws {
            let ids = try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
            let branches = try SeededBranchPreview.make(
                record: record, rootIDs: ids.reversed(), settings: .init(splitRate: .oneQuarter, rootVariant: 4)
            ) { route in "initial:\(route.rootID):\(route.path.map(\.rawValue).joined())" }
            self.initial = BranchRetryBindings(branches)
            self.roots = ids
            self.seeded = branches
        }
    }

    struct UnexpectedAllocation: Error {}

    typealias Preview = SeededSubdivisionPreview
    typealias Scope = Preview.Scope

    func acceptedProject() async throws -> GenerationProject {
        let project = try GenerationProject(seed: 42, sources: [
            .init(name: "West", counts: .exact(families: 1, isolates: 0)),
            .init(name: "East", counts: .exact(families: 1, isolates: 0)),
            .init(name: "Sola", counts: .exact(families: 0, isolates: 1))
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        return project
    }

    func assertDirectDraws(_ preview: Preview, scopes: [Scope]) throws {
        let stream = try SubdivisionDrawStream(seed: preview.seed, scopes: scopes.map {
            .init(authoredSlots: $0.authoredSlots, coordinate: $0.coordinate, id: id($0.terminal), variant: $0.variant)
        })
        try zip(preview.scopes, scopes).forEach { plan, input in
            XCTAssertEqual(plan.profile.requests, plan.draws.map(\.request))
            XCTAssertEqual(plan.profile.scopeID, id(input.terminal))
            XCTAssertEqual(plan.draws.map(\.value), try plan.draws.map { try stream.draw($0.request) })
        }
    }

    func assertError(_ code: String, owner: String, path: [String], file: StaticString = #filePath, line: UInt = #line,
                     _ operation: () throws -> Preview) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { failure in
            let issue = failure as? GenerationError
            XCTAssertEqual(issue?.code, code, file: file, line: line)
            XCTAssertEqual(issue?.ownerID, owner, file: file, line: line)
            XCTAssertEqual(issue?.path, path, file: file, line: line)
        }
    }

    func branchScope(_ root: LineageID, _ terminal: String, coordinate: UInt64, variant: UInt64 = 0) -> Scope {
        .init(rootID: root, terminal: .branch(terminal), coordinate: coordinate, variant: variant,
              population: nil, geography: nil, layout: .automatic, capacity: 6)
    }

    func diagnostic(_ operation: () throws -> Preview) -> GenerationError? {
        do {
            _ = try operation()
            XCTFail("Expected a subdivision error")
            return nil
        } catch {
            return error as? GenerationError
        }
    }

    func id(_ terminal: AutomaticBranchForest.Terminal) -> String {
        switch terminal {
        case .branch(let id): id
        case .lineage(let id): id.rawValue
        }
    }

    func isolateScope(_ id: LineageID) -> Scope {
        .init(rootID: id, terminal: .lineage(id), coordinate: 7, variant: 0,
              population: .small, geography: .compact, layout: .automatic, capacity: 6)
    }

    func retry(_ source: BranchRetryBindings, selected: String, variant: UInt64, prefix: String,
               reserved: Set<String> = []) throws -> BranchRetryBindings.Result {
        try source.retry(selectedID: selected, variation: .alternative(variant), reservedIDs: reserved) { route in
            "\(prefix):\(route.rootID):\(route.path.map(\.rawValue).joined())"
        }
    }

    func stableScopes(_ fixture: Fixture) throws -> [Scope] {
        let west = fixture.roots[0]
        let east = fixture.roots[1]
        let left = try fixture.id([.left])
        let eastRoot = try XCTUnwrap(fixture.initial.roots.first { $0.state.id == east })
        let terminal = try XCTUnwrap(eastRoot.terminals.first)
        return [branchScope(west, left, coordinate: 11), branchScope(east, id(terminal), coordinate: 21),
                isolateScope(fixture.roots[2])]
    }
}

private extension T03RetrySubdivisionTests.Fixture {
    func id(_ path: [ScopedBranchTrial.Direction], in projection: BranchRetryBindings? = nil) throws -> String {
        try XCTUnwrap((projection ?? initial).bindings.branchID(at: .init(path: path, rootID: roots[0].rawValue)))
    }
}
