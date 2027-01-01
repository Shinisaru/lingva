import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T03SeededMapPreviewTests: XCTestCase {
    func testLiveDraftReplayMatchesDirectCompositionAndIndependentShares() async throws {
        let folder = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        for seed: UInt64 in [0, 42] {
            let project = try await accepted(seed)
            let record = await project.record
            let archive = folder.appendingPathComponent("accepted-\(seed).lingvagen")
            try await project.save(to: archive)
            let bytes = try Data(contentsOf: archive)
            let original = try fixture(record)
            let ranked = try make(original)
            try check(ranked, in: original, exact: false)

            let reopened = try await GenerationProject.open(from: archive)
            let restored = await reopened.record
            XCTAssertEqual(record, restored)
            let reordered = try fixture(restored, reversed: true)
            let repeated = try make(reordered)
            try check(repeated, in: reordered, exact: false)
            XCTAssertEqual(repeated.map.blocks, ranked.map.blocks)
            XCTAssertEqual(repeated.map.pairs, ranked.map.pairs)
            XCTAssertEqual(byID(repeated.map), byID(ranked.map))
            XCTAssertEqual(repeated.scopes.map(\.subdivision), ranked.scopes.map(\.subdivision).reversed())
            XCTAssertEqual(repeated.populationDraws, ranked.populationDraws.reversed())
            XCTAssertEqual(repeated.placementDraws.map(\.id), reordered.blocks.flatMap { $0 })

            let exact = try make(reordered, exact: true)
            try check(exact, in: reordered, exact: true)
            XCTAssertTrue(exact.placementDraws.isEmpty)
            XCTAssertEqual(exact.populationDraws, repeated.populationDraws)
            XCTAssertEqual(exact.map.blocks, reordered.blocks)

            let edited = try make(reordered, excludeFordPair: true)
            XCTAssertEqual(edited.map.blocks, repeated.map.blocks)
            XCTAssertEqual(edited.scopes, repeated.scopes)
            XCTAssertEqual(edited.placementDraws, repeated.placementDraws)
            XCTAssertEqual(edited.populationDraws, repeated.populationDraws)
            XCTAssertEqual(edited.map.pairs.map(\.reasons), [[.explicitlyIncluded]])
            XCTAssertEqual(edited.map.localities.map(\.population), repeated.map.localities.map(\.population))
            XCTAssertEqual(try Data(contentsOf: archive), bytes)
            let after = await reopened.record
            XCTAssertEqual(after, record)
        }
    }

    func testMalformedBindingsAndCoordinatesKeepIndexedPathsAndDraftBytes() async throws {
        let folder = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = folder.appendingPathComponent("accepted.lingvagen")
        let project = try await accepted(42)
        try await project.save(to: archive)
        let bytes = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let record = await reopened.record
        let input = try fixture(record)
        let family = input.bindings[0]
        let other = input.bindings[1]
        assertError("missingMapScopeBinding", ["scopes", "0", "id"], owner: other.scopeID) {
            try make(input, bindings: [family])
        }
        assertError("duplicateMapScopeBinding", ["bindings", "2", "scopeID"], owner: family.scopeID) {
            try make(input, bindings: [family, other, family])
        }
        assertError("foreignMapScopeBinding", ["bindings", "1", "scopeID"], owner: "foreign") {
            try make(input, bindings: [other, .init(scopeID: "foreign", terminals: family.terminals)])
        }
        let north = family.terminals[0]
        assertError("foreignMapTerminalDescent", ["bindings", "1", "terminals", "0", "id"], owner: input.sibling) {
            try make(input, bindings: [other, .init(scopeID: family.scopeID, terminals: [
                .init(id: input.sibling, position: north.position, slot: north.slot), family.terminals[1],
            ])])
        }
        assertError("missingSubdivisionMapPosition", ["scopes", "1", "plan", "units", "1", "terminals", "0"],
                    owner: family.scopeID) {
            try make(input, bindings: [other, .init(scopeID: family.scopeID, terminals: [north])], placementCoordinates: [])
        }
        assertError("duplicateSubdivisionMapPosition", ["scopes", "1", "terminals", "1", "position"], owner: family.scopeID) {
            try make(input, bindings: [other, .init(scopeID: family.scopeID, terminals: [north, north])], placementCoordinates: [])
        }
        assertError("missingMapCoordinate", ["population", "3", "coordinate"], owner: "off-map") {
            try make(input, populationCoordinates: [input.populationCoordinates[0]])
        }
        assertError("missingMapCoordinate", ["placement", "blocks", "1", "localityIDs", "0", "coordinate"], owner: other.scopeID) {
            try make(input, placementCoordinates: Array(input.placementCoordinates.dropLast()))
        }
        assertError("invalidValue", ["population", "1", "coordinate"], owner: "off-map") {
            try make(input, populationCoordinates: [input.populationCoordinates[0], .init(coordinate: 41, id: "off-map", variant: 8)])
        }
        assertError("foreignMapCoordinate", ["placement", "3", "id"], owner: "off-map") {
            try make(input, placementCoordinates: input.placementCoordinates + [.init(coordinate: 90, id: "off-map", variant: 0)])
        }
        XCTAssertEqual(try Data(contentsOf: archive), bytes)
        let after = await reopened.record
        XCTAssertEqual(after, record)
    }

    func testReclassifiedScopeAndNonterminalEndpointsAreRejected() async throws {
        let project = try await accepted(42)
        let record = await project.record
        let input = try fixture(record)
        let source = try XCTUnwrap(input.subdivision.scopes.first { $0.profile.scopeID == input.ford })
        let secondProfile = SubdivisionProfileTrial.ScopePlan(
            geography: source.profile.geography, plan: source.profile.plan, population: source.profile.population,
            requests: [], scopeID: input.sibling
        )
        let second = SeededSubdivisionPreview.ScopePlan(
            authoredSlotCoordinates: [:], coordinate: 9, draws: [], profile: secondProfile,
            rootID: source.rootID, terminal: .branch(input.sibling), variant: 0
        )
        let root = source.rootID.rawValue
        let overlapping = try OrderedBranchForest(nodes: [
            .init(id: root, rootID: root, childIDs: [input.ford]),
            .init(id: input.ford, parentID: root, rootID: root, childIDs: [input.north, input.south, input.sibling]),
            .init(id: input.north, parentID: input.ford, rootID: root),
            .init(id: input.south, parentID: input.ford, rootID: root),
            .init(id: input.sibling, parentID: input.ford, rootID: root),
        ])
        assertError("nestedMapScopeDescent", ["bindings", "1", "scopeID"], owner: input.sibling) {
            try SeededMapPreview.make(
                subdivision: .init(scopes: [source, second], seed: record.seed),
                bindings: [input.bindings[0], .init(scopeID: input.sibling, terminals: [])],
                descent: overlapping, population: [], blocks: [], ordering: .exact,
                inclusions: [], exclusions: [], populationCoordinates: [], placementCoordinates: []
            )
        }
        let nonterminal = try OrderedBranchForest(nodes: [
            .init(id: root, rootID: root, childIDs: [input.ford]),
            .init(id: input.ford, parentID: root, rootID: root, childIDs: [input.north, input.south]),
            .init(id: input.north, parentID: input.ford, rootID: root, childIDs: ["deep"]),
            .init(id: input.south, parentID: input.ford, rootID: root),
            .init(id: "deep", parentID: input.north, rootID: root),
        ])
        assertError("nonterminalMapBinding", ["bindings", "0", "terminals", "0", "id"], owner: input.north) {
            try SeededMapPreview.make(
                subdivision: .init(scopes: [source], seed: record.seed), bindings: [input.bindings[0]],
                descent: nonterminal, population: [], blocks: [], ordering: .exact,
                inclusions: [], exclusions: [], populationCoordinates: [], placementCoordinates: []
            )
        }
    }

}

private extension T03SeededMapPreviewTests {
    struct Fixture {
        let bindings: [SeededMapPreview.TerminalBinding]
        let blocks: [[String]]
        let descent: OrderedBranchForest
        let ford: String
        let north: String
        let placementCoordinates: [LocalityDrawStream.Binding]
        let population: [PopulationTrial.Node]
        let populationCoordinates: [LocalityDrawStream.Binding]
        let sibling: String
        let sola: String
        let south: String
        let subdivision: SeededSubdivisionPreview
    }

    func accepted(_ seed: UInt64) async throws -> GenerationProject {
        let project = try GenerationProject(seed: seed, sources: [
            SourceSpec(name: "Aven", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Sola", counts: .exact(families: 0, isolates: 1)),
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        return project
    }

    func assertError(_ code: String, _ path: [String], owner: String, file: StaticString = #filePath, line: UInt = #line,
                     _ run: () throws -> SeededMapPreview) {
        XCTAssertThrowsError(try run(), file: file, line: line) { failure in
            let issue = failure as? GenerationError
            XCTAssertEqual(issue?.code, code, file: file, line: line)
            XCTAssertEqual(issue?.path, path, file: file, line: line)
            XCTAssertEqual(issue?.ownerID, owner, file: file, line: line)
        }
    }

    func byID(_ map: LocalityMap) -> [String: LocalityMap.Locality] {
        Dictionary(uniqueKeysWithValues: map.localities.map { ($0.id, $0) })
    }

    func check(_ actual: SeededMapPreview, in input: Fixture, exact: Bool) throws {
        let stream = try LocalityDrawStream(seed: input.subdivision.seed, population: input.populationCoordinates,
                                           placement: input.placementCoordinates)
        let source = Dictionary(uniqueKeysWithValues: input.subdivision.scopes.map { ($0.profile.scopeID, $0) })
        let direct = try SubdivisionMap(
            scopes: input.bindings.map { .init(id: $0.scopeID, plan: source[$0.scopeID]!.profile.plan, terminals: $0.terminals) },
            descent: input.descent, population: input.population, blocks: input.blocks,
            ordering: exact ? .exact : .ranked(stream.placementRank), inclusions: [input.bridge],
            populationDraw: stream.weightRank
        )
        XCTAssertEqual(actual.seed, input.subdivision.seed)
        XCTAssertEqual(actual.map.blocks, direct.map.blocks)
        XCTAssertEqual(actual.map.localities, direct.map.localities)
        XCTAssertEqual(actual.map.pairs, direct.map.pairs)
        XCTAssertEqual(actual.scopes.map(\.subdivision), input.bindings.compactMap { source[$0.scopeID] })
        XCTAssertEqual(actual.scopes.map(\.terminals), input.bindings.map(\.terminals))
        XCTAssertEqual(actual.populationDraws.map(\.request.id), input.population.compactMap {
            switch $0.placement {
            case .child(_, .automatic): $0.id
            default: nil
            }
        })
        try actual.populationDraws.forEach { XCTAssertEqual($0.rank, try stream.weightRank($0.request)) }
        let northWeight = Int(try stream.weightRank(.init(bound: 4, id: input.north))) + 1
        let offMapWeight = Int(try stream.weightRank(.init(bound: 4, id: "off-map"))) + 1
        let north = try XCTUnwrap(byID(actual.map)[input.north])
        let south = try XCTUnwrap(byID(actual.map)[input.south])
        let sola = try XCTUnwrap(byID(actual.map)[input.sola])
        let fraction = north.population.shares.shareOfRoot
        XCTAssertEqual(fraction.numerator * 4 * (northWeight + offMapWeight), 3 * northWeight * fraction.denominator)
        XCTAssertEqual(north.population.weight, northWeight)
        XCTAssertEqual(actual.populationDraws.first { $0.request.id == "off-map" }?.weight, offMapWeight)
        XCTAssertEqual(north.descentParentID, input.ford)
        XCTAssertEqual(south.descentParentID, input.ford)
        XCTAssertEqual(north.population.shares.populationRootID, sola.population.shares.populationRootID)
        XCTAssertNotEqual(north.descentRootID, sola.descentRootID)
        XCTAssertEqual(sola.population.shares.shareOfRoot, .init(1, 4))
        XCTAssertEqual(south.population.shares.shareOfRoot, .init(1, 1))
        XCTAssertEqual(sola.neighbours, [input.north: [.explicitlyIncluded]])

        if !exact {
            let expected = try input.blocks.flatMap { $0 }.map { id in
                SeededMapPreview.PlacementDraw(id: id, rank: try stream.placementRank(id))
            }
            XCTAssertEqual(actual.placementDraws, expected)
            XCTAssertEqual(actual.placementDraws.last?.id, input.sola)
        }
    }

    func fixture(_ record: ProjectRecord, reversed: Bool = false) throws -> Fixture {
        let ids = try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
        let branches = try SeededBranchPreview.make(record: record, rootIDs: reversed ? ids.reversed() : ids,
                                                   settings: .init(splitRate: .oneQuarter, rootVariant: 4)) { route in
            "preview:\(route.rootID):\(route.path.map(\.rawValue).joined())"
        }
        let family = try XCTUnwrap(branches.automatic.roots.first { $0.id == ids[0] })
        let selected = try XCTUnwrap(family.terminals.first)
        let branchIDs = family.terminals.compactMap { terminal -> String? in
            switch terminal {
            case .branch(let id): id
            case .lineage: nil
            }
        }
        let ford = try XCTUnwrap(branchIDs.first)
        let sibling = try XCTUnwrap(branchIDs.last)
        XCTAssertNotEqual(ford, sibling)
        let sola = ids[1].rawValue
        let north = "north"
        let south = "south"
        let scopes = [
            SeededSubdivisionPreview.Scope(
                rootID: ids[1], terminal: .lineage(ids[1]), coordinate: 7, variant: record.seed == 0 ? 1 : 0,
                population: .small, geography: .compact, layout: .automatic, capacity: 6
            ),
            .init(rootID: ids[0], terminal: selected, coordinate: 8, variant: 0, population: .medium, geography: nil,
                  layout: .explicit([.init(id: "north-unit", terminalCount: .exact(1)),
                                     .init(id: "south-unit", terminalCount: .exact(1))]), capacity: 2),
        ]
        let subdivision = try SeededSubdivisionPreview.make(in: branches, scopes: reversed ? scopes.reversed() : scopes)
        let bindings = [
            SeededMapPreview.TerminalBinding(scopeID: ford, terminals: [
                .init(id: north, position: 0, slot: .authored("north-unit")),
                .init(id: south, position: 0, slot: .authored("south-unit")),
            ]),
            .init(scopeID: sola, terminals: [.init(id: sola, position: 0, slot: .initial)]),
        ]
        let nodes = branches.automatic.nodes.map { node in
            node.id == ford ? OrderedBranchForest.Node(id: ford, parentID: node.parentID, rootID: node.rootID,
                                                       childIDs: [north, south]) : node
        } + [.init(id: north, parentID: ford, rootID: ids[0].rawValue), .init(id: south, parentID: ford, rootID: ids[0].rawValue)]
        let population: [PopulationTrial.Node] = [
            .init(id: "coast", placement: .root),
            .init(id: north, placement: .child(parentID: "coast", request: .automatic)),
            .init(id: sola, placement: .child(parentID: "coast", request: .fixed(.init(1, 4)))),
            .init(id: "off-map", placement: .child(parentID: "coast", request: .automatic)),
            .init(id: south, placement: .root),
        ]
        let weight: [LocalityDrawStream.Binding] = [.init(coordinate: 41, id: north, variant: 2),
                                                   .init(coordinate: 92, id: "off-map", variant: 8)]
        let placement: [LocalityDrawStream.Binding] = [.init(coordinate: 41, id: north, variant: 3),
                                                      .init(coordinate: 42, id: south, variant: 3),
                                                      .init(coordinate: 43, id: sola, variant: 3)]
        return try Fixture(bindings: reversed ? bindings.reversed() : bindings,
                           blocks: [reversed ? [north, south] : [south, north], [sola]],
                           descent: OrderedBranchForest(nodes: reversed ? nodes.reversed() : nodes), ford: ford, north: north,
                           placementCoordinates: reversed ? placement.reversed() : placement,
                           population: reversed ? population.reversed() : population,
                           populationCoordinates: reversed ? weight.reversed() : weight, sibling: sibling, sola: sola, south: south,
                           subdivision: subdivision)
    }

    func make(
        _ input: Fixture, bindings: [SeededMapPreview.TerminalBinding]? = nil, exact: Bool = false,
        excludeFordPair: Bool = false, populationCoordinates: [LocalityDrawStream.Binding]? = nil,
        placementCoordinates: [LocalityDrawStream.Binding]? = nil
    ) throws -> SeededMapPreview {
        try SeededMapPreview.make(
            subdivision: input.subdivision, bindings: bindings ?? input.bindings, descent: input.descent,
            population: input.population, blocks: input.blocks, ordering: exact ? .exact : .ranked,
            inclusions: [input.bridge], exclusions: excludeFordPair ? [(input.north, input.south)] : [],
            populationCoordinates: populationCoordinates ?? input.populationCoordinates,
            placementCoordinates: placementCoordinates ?? (exact ? [] : input.placementCoordinates)
        )
    }

    func makeDirectory() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("T03SeededMap-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        return folder
    }
}

private extension T03SeededMapPreviewTests.Fixture {
    var bridge: LocalityPlacement.Pair { (north, sola) }
}
