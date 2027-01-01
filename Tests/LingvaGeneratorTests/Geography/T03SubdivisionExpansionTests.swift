import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T03SubdivisionExpansionTests: XCTestCase {
    func testAllocationFailuresAreIndexedAndInvalidScopesTakeNoIDs() async throws {
        let project = try await accepted()
        let record = await project.record
        let fixture = try source(record)
        let ford = authored(fixture.fordRoot, .branch(fixture.ford), coordinate: 8, counts: [("unit", 2)])
        let sola = authored(fixture.sola, .lineage(fixture.sola), coordinate: 9, counts: [("unary", 1)])
        let foreign = authored(fixture.sola, .branch(fixture.ford), coordinate: 9, counts: [("unary", 1)])
        let wrongLayout = authored(fixture.sola, .lineage(fixture.sola), coordinate: 9, counts: [("unary", 0)])
        var calls: [Address] = []
        func capture(_ request: Address) -> String {
            calls.append(request)
            return self.provisionalID(request)
        }
        checkError("foreignSubdivisionTerminal", ["scopes", "1", "terminal"], owner: fixture.ford) {
            try Expansion.make(in: fixture.branches, scopes: [ford, foreign], reservedIDs: [], allocateID: capture)
        }
        checkError("invalidSubdivisionTerminalCount", ["scopes", "1", "units", "0", "terminalCount"],
                   owner: fixture.sola.rawValue) {
            try Expansion.make(in: fixture.branches, scopes: [ford, wrongLayout], reservedIDs: [], allocateID: capture)
        }
        XCTAssertTrue(calls.isEmpty)

        let unprojected = try XCTUnwrap(record.sources.last?.snapshot.lineages.first).id.rawValue
        let cases = [
            (" \t", "invalidSubdivisionExpansionID"),
            (fixture.untouched, "priorSubdivisionExpansionID"),
            (unprojected, "reservedSubdivisionExpansionID"),
        ]
        cases.forEach { id, code in
            calls.removeAll()
            checkError(code, ["scopes", "0", "plan", "units", "0", "terminals", "1", "id"], owner: fixture.ford) {
                try Expansion.make(in: fixture.branches, scopes: [ford, sola], reservedIDs: [unprojected]) { request in
                    calls.append(request)
                    return request.position == 0 ? "fresh" : id
                }
            }
            XCTAssertEqual(calls.map(\.position), [0, 1])
            XCTAssertEqual(Set(calls.map(\.scopeID)), [fixture.ford])
        }
        checkError("duplicateSubdivisionExpansionID", ["scopes", "1", "plan", "units", "0", "terminals", "0", "id"],
                   owner: fixture.sola.rawValue) {
            try Expansion.make(in: fixture.branches, scopes: [ford, sola], reservedIDs: []) { request in
                request.position == 0 ? "same-id" : "another-id"
            }
        }
        XCTAssertEqual(fixture.branches.automatic.forest.children(of: fixture.ford), [])
    }

    func testAuthoredUnaryIsFreshAndAutomaticSlotsPreserveTheSkippedOpportunity() async throws {
        let project = try await accepted()
        let record = await project.record
        let fixture = try source(record)
        let ford = automatic(fixture.fordRoot, .branch(fixture.ford), coordinate: 7, variant: 0)
        let sola = authored(fixture.sola, .lineage(fixture.sola), coordinate: 8, counts: [("one", 1)])
        var calls: [Address] = []
        let expansion = try Expansion.make(in: fixture.branches, scopes: [ford, sola], reservedIDs: []) { address in
            calls.append(address)
            return provisionalID(address)
        }
        let expected: [Address] = [
            .init(position: 0, scopeID: fixture.ford, slot: .initial),
            .init(position: 0, scopeID: fixture.ford, slot: .extra(1)),
            .init(position: 1, scopeID: fixture.ford, slot: .extra(1)),
            .init(position: 0, scopeID: fixture.sola.rawValue, slot: .authored("one")),
        ]
        XCTAssertEqual(calls, expected)
        XCTAssertEqual(expansion.subdivision, try SeededSubdivisionPreview.make(in: fixture.branches, scopes: [ford, sola]))
        XCTAssertEqual(expansion.subdivision.scopes.map(\.rootID), [fixture.fordRoot, fixture.sola])
        XCTAssertEqual(expansion.bindings[0].terminals.map(\.slot), [.initial, .extra(1), .extra(1)])
        XCTAssertEqual(expansion.bindings[1].terminals.map(\.slot), [.authored("one")])
        XCTAssertNotEqual(expansion.bindings[1].terminals.first?.id, fixture.sola.rawValue)
        try checkDescent(expansion, in: fixture.branches)
        XCTAssertEqual(expansion.descent.children(of: fixture.untouched), [])

        let reorderedSource = try source(record, reversed: true)
        calls.removeAll()
        let reordered = try Expansion.make(in: reorderedSource.branches, scopes: [sola, ford], reservedIDs: []) { address in
            calls.append(address)
            return provisionalID(address)
        }
        XCTAssertEqual(calls, [expected[3]] + Array(expected.prefix(3)))
        XCTAssertEqual(reordered.bindings, expansion.bindings.reversed())
        XCTAssertEqual(reordered.subdivision.scopes, expansion.subdivision.scopes.reversed())
        XCTAssertEqual(reordered.descent.depthFirst, expansion.descent.depthFirst)
        XCTAssertEqual(reordered.nodes.first?.id, reorderedSource.branches.automatic.nodes.first?.id)
        try checkDescent(reordered, in: reorderedSource.branches)
    }

    func testEmptyAndUnsplitIsolateTakeNoIDsAndCallbackFailureStopsImmediately() async throws {
        let project = try await accepted()
        let record = await project.record
        let fixture = try source(record)
        let empty = try Expansion.make(in: fixture.branches, scopes: [], reservedIDs: []) { _ in
            XCTFail("An empty selection should not request IDs")
            throw Refusal()
        }
        XCTAssertTrue(empty.bindings.isEmpty)
        XCTAssertTrue(empty.subdivision.scopes.isEmpty)
        XCTAssertEqual(empty.nodes.map(\.id), fixture.branches.automatic.nodes.map(\.id))
        XCTAssertEqual(empty.descent.depthFirst, fixture.branches.automatic.forest.depthFirst)

        let sola = automatic(fixture.sola, .lineage(fixture.sola), coordinate: 7, variant: 1)
        let retained = try Expansion.make(in: fixture.branches, scopes: [sola], reservedIDs: [fixture.sola.rawValue]) { _ in
            XCTFail("An unsplit scope reuses its existing ID")
            throw Refusal()
        }
        XCTAssertEqual(retained.bindings, [
            .init(scopeID: fixture.sola.rawValue, terminals: [.init(id: fixture.sola.rawValue, position: 0, slot: .initial)]),
        ])
        XCTAssertEqual(retained.descent.children(of: fixture.sola.rawValue), [])
        XCTAssertEqual(retained.descent.depthFirst, empty.descent.depthFirst)

        let wide = authored(fixture.fordRoot, .branch(fixture.ford), coordinate: 8, counts: [("large", .max)], capacity: .max)
        var calls: [Address] = []
        XCTAssertThrowsError(try Expansion.make(in: fixture.branches, scopes: [wide], reservedIDs: []) { address in
            calls.append(address)
            throw Refusal()
        }) { XCTAssertEqual($0 as? Refusal, Refusal()) }
        XCTAssertEqual(calls, [.init(position: 0, scopeID: fixture.ford, slot: .authored("large"))])
        XCTAssertEqual(fixture.branches.automatic.forest.children(of: fixture.ford), [])
    }

    func testReopenedDraftExpandsThenMapsAndRetriesWithoutChangingArchive() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("T03SubdivisionExpansion-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = folder.appendingPathComponent("accepted.lingvagen")
        let project = try await accepted()
        try await project.save(to: archive)
        let bytes = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let record = await reopened.record
        let fixture = try source(record)
        let ford = authored(fixture.fordRoot, .branch(fixture.ford), coordinate: 8, counts: [("z", 1), ("a", 1)])
        let sola = automatic(fixture.sola, .lineage(fixture.sola), coordinate: 7, variant: 1)
        let expansion = try Expansion.make(in: fixture.branches, scopes: [ford, sola], reservedIDs: [], allocateID: provisionalID)
        let first = try XCTUnwrap(expansion.bindings[0].terminals.first?.id)
        let second = try XCTUnwrap(expansion.bindings[0].terminals.last?.id)
        let isolate = fixture.sola.rawValue
        XCTAssertEqual(expansion.bindings[0].terminals.map(\.slot), [.authored("z"), .authored("a")])
        let population: [PopulationTrial.Node] = [
            .init(id: "coast", placement: .root),
            .init(id: first, placement: .child(parentID: "coast", request: .automatic)),
            .init(id: isolate, placement: .child(parentID: "coast", request: .weighted(2))),
            .init(id: second, placement: .root),
        ]
        let positions: [LocalityDrawStream.Binding] = [.init(coordinate: 41, id: first, variant: 0),
                                                       .init(coordinate: 42, id: second, variant: 0),
                                                       .init(coordinate: 43, id: isolate, variant: 0)]
        let weights: [LocalityDrawStream.Binding] = [.init(coordinate: 51, id: first, variant: 0)]
        let blocks = [[first, second], [isolate]]
        let map = try SeededMapPreview.make(
            subdivision: expansion.subdivision, bindings: expansion.bindings, descent: expansion.descent,
            population: population, blocks: blocks, ordering: .ranked, inclusions: [(first, isolate)], exclusions: [],
            populationCoordinates: weights, placementCoordinates: positions
        )
        let retry = try SeededMapRetry.make(in: .init(
            bindings: expansion.bindings, blocks: blocks, descent: expansion.descent, exclusions: [],
            inclusions: [(first, isolate)], ordering: .ranked, placementCoordinates: positions, population: population,
            populationCoordinates: weights, subdivision: expansion.subdivision
        ), requests: [.init(id: first, purpose: .populationWeight, variant: .max)], affectedIDs: [first])
        XCTAssertEqual(retry.before.map.localities, map.map.localities)
        XCTAssertEqual(retry.before.map.pairs, map.map.pairs)
        XCTAssertEqual(retry.before.scopes, retry.proposed.scopes)
        XCTAssertEqual(retry.before.placementDraws, retry.proposed.placementDraws)
        XCTAssertEqual(retry.variantChanges.map(\.request.variant), [.max])
        XCTAssertEqual(retry.proposed.map.localities.first { $0.id == first }?.descentParentID, fixture.ford)
        XCTAssertNil(retry.proposed.map.localities.first { $0.id == isolate }?.descentParentID)
        XCTAssertEqual(try Data(contentsOf: archive), bytes)
        let after = await reopened.record
        XCTAssertEqual(after, record)
    }
}

private extension T03SubdivisionExpansionTests {
    typealias Address = SubdivisionExpansion.Address
    typealias Expansion = SubdivisionExpansion

    struct Refusal: Error, Equatable {}

    struct Source {
        let branches: SeededBranchPreview
        let ford: String
        let fordRoot: LineageID
        let sola: LineageID
        let untouched: String
    }

    func accepted() async throws -> GenerationProject {
        let project = try GenerationProject(seed: 0, sources: [
            SourceSpec(name: "Aven", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Sola", counts: .exact(families: 0, isolates: 1)),
            SourceSpec(name: "Ridge", counts: .exact(families: 0, isolates: 1)),
            SourceSpec(name: "Outside", counts: .exact(families: 0, isolates: 1)),
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        return project
    }

    func authored(_ root: LineageID, _ terminal: AutomaticBranchForest.Terminal, coordinate: UInt64,
                  counts: [(String, Int)], capacity: Int = 8) -> SeededSubdivisionPreview.Scope {
        .init(rootID: root, terminal: terminal, coordinate: coordinate, variant: 0, population: .medium, geography: .compact,
              layout: .explicit(counts.map { .init(id: $0.0, terminalCount: .exact($0.1)) }), capacity: capacity)
    }

    func automatic(_ root: LineageID, _ terminal: AutomaticBranchForest.Terminal, coordinate: UInt64,
                   variant: UInt64) -> SeededSubdivisionPreview.Scope {
        .init(rootID: root, terminal: terminal, coordinate: coordinate, variant: variant, population: nil,
              geography: nil, layout: .automatic, capacity: 6)
    }

    func checkDescent(_ expansion: Expansion, in branches: SeededBranchPreview) throws {
        let old = branches.automatic.forest
        let selected = Set(expansion.bindings.map(\.scopeID))
        let originalIDs = Set(old.depthFirst)
        let expandedIDs = expansion.nodes.map(\.id)
        XCTAssertEqual(expandedIDs.filter { originalIDs.contains($0) }, branches.automatic.nodes.map(\.id))
        XCTAssertEqual(expansion.descent.roots, old.roots)
        old.depthFirst.forEach { id in
            XCTAssertEqual(expansion.descent.parent(of: id), old.parent(of: id))
            XCTAssertEqual(expansion.descent.root(of: id), old.root(of: id))
            if !selected.contains(id) { XCTAssertEqual(expansion.descent.children(of: id), old.children(of: id)) }
        }
        try expansion.bindings.forEach { binding in
            let root = try XCTUnwrap(old.root(of: binding.scopeID))
            XCTAssertEqual(expansion.descent.children(of: binding.scopeID), binding.terminals.map(\.id))
            binding.terminals.forEach { item in
                XCTAssertEqual(expansion.descent.parent(of: item.id), binding.scopeID)
                XCTAssertEqual(expansion.descent.root(of: item.id), root)
                XCTAssertEqual(expansion.descent.children(of: item.id), [])
            }
        }
    }

    func checkError(_ code: String, _ path: [String], owner: String, file: StaticString = #filePath, line: UInt = #line,
                    _ run: () throws -> Expansion) {
        XCTAssertThrowsError(try run(), file: file, line: line) { failure in
            let issue = failure as? GenerationError
            XCTAssertEqual(issue?.code, code, file: file, line: line)
            XCTAssertEqual(issue?.path, path, file: file, line: line)
            XCTAssertEqual(issue?.ownerID, owner, file: file, line: line)
        }
    }

    func provisionalID(_ address: Address) -> String {
        let slot: String
        switch address.slot {
        case .initial: slot = "initial"
        case .extra(let opportunity): slot = "extra-\(opportunity)"
        case .authored(let id): slot = "authored-\(id)"
        }
        return "dialect:\(address.scopeID):\(slot):\(address.position)"
    }

    func source(_ record: ProjectRecord, reversed: Bool = false) throws -> Source {
        let ids = try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
        let selection = Array(ids.prefix(3))
        let branches = try SeededBranchPreview.make(
            record: record, rootIDs: reversed ? selection.reversed() : selection,
            settings: .init(splitRate: .oneQuarter, rootVariant: 4)
        ) { "preview:\($0.rootID):\($0.path.map(\.rawValue).joined())" }
        let family = try XCTUnwrap(branches.automatic.roots.first { $0.id == ids[0] })
        let branchIDs = family.terminals.compactMap { terminal -> String? in
            switch terminal {
            case .branch(let id): id
            case .lineage: nil
            }
        }
        return try Source(branches: branches, ford: XCTUnwrap(branchIDs.first), fordRoot: ids[0],
                          sola: ids[1], untouched: ids[2].rawValue)
    }
}
