import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T03SeededMapRetryTests: XCTestCase {
    func testOffMapWeightRerollChangesNestedSharesWithoutChangingGeometry() async throws {
        let project = try await accepted(seed: 0)
        let record = await project.record
        let input = try inputs(record)
        let before = try direct(input)
        let address = try XCTUnwrap(input.populationCoordinates.first { $0.id == "off-map" })
        let original = try XCTUnwrap(before.populationDraws.first { $0.request.id == "off-map" })
        let variant = try weightVariant(input, address: address, matching: { $0 != original.rank })
        let request = Retry.Request(id: address.id, purpose: .populationWeight, variant: variant)
        let result = try Retry.make(in: input, requests: [request], affectedIDs: ["north"])
        XCTAssertEqual(result.variantChanges, [.init(coordinate: address.coordinate, previousVariant: address.variant, request: request)])
        XCTAssertEqual(result.before.map.blocks, result.proposed.map.blocks)
        XCTAssertEqual(result.before.map.pairs, result.proposed.map.pairs)
        XCTAssertEqual(result.before.placementDraws, result.proposed.placementDraws)
        XCTAssertEqual(result.before.scopes, result.proposed.scopes)
        let afterOffMap = try XCTUnwrap(result.proposed.populationDraws.first { $0.request.id == address.id })
        let sola = try XCTUnwrap(input.subdivision.scopes.first { $0.rootID.rawValue == $0.profile.scopeID })
        let solaWeight = try XCTUnwrap(before.populationDraws.first { $0.request.id == sola.profile.scopeID }).weight
        let beforeNorth = try XCTUnwrap(byID(result.before.map)["north"]).population.shares
        let afterNorth = try XCTUnwrap(byID(result.proposed.map)["north"]).population.shares
        XCTAssertEqual(beforeNorth.shareOfParent, .init(1, 2))
        XCTAssertEqual(afterNorth.shareOfParent, beforeNorth.shareOfParent)
        XCTAssertEqual(beforeNorth.shareOfRoot, .init(1, 2 + solaWeight + original.weight))
        XCTAssertEqual(afterNorth.shareOfRoot, .init(1, 2 + solaWeight + afterOffMap.weight))
        XCTAssertNotEqual(afterNorth.shareOfRoot, beforeNorth.shareOfRoot)
        XCTAssertEqual(result.effects.insideLocalityChanges.map(\.id), ["north"])
        XCTAssertTrue(result.effects.unrelatedLocalityChanges.map(\.id).contains(sola.profile.scopeID))
        XCTAssertTrue(result.effects.hasUnrelatedChanges)
        XCTAssertTrue(result.effects.crossingPairChanges.isEmpty)
        XCTAssertTrue(result.effects.outsidePairChanges.isEmpty)
        let expected = try direct(input, weight: replacing(input.populationCoordinates, id: address.id, variant: variant))
        compare(result.proposed, expected)
    }

    func testRankedRerollReopensAndReportsCrossingAndOutsidePairs() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("T03MapRetry-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = folder.appendingPathComponent("accepted.lingvagen")
        let project = try await accepted(seed: 42)
        let record = await project.record
        try await project.save(to: archive)
        let bytes = try Data(contentsOf: archive)
        let input = try inputs(record)
        let before = try direct(input)
        let moving = before.map.blocks[0][1]
        let remaining = before.map.blocks[0].filter { $0 != moving }
        let boundary = before.placementDraws.filter { remaining.contains($0.id) }.map(\.rank)
        let low = try XCTUnwrap(boundary.min())
        let high = try XCTUnwrap(boundary.max())
        let address = try XCTUnwrap(input.placementCoordinates.first { $0.id == moving })
        let variant = try XCTUnwrap((1...256).map(UInt64.init).first { variant in
            let stream = try LocalityDrawStream(
                seed: record.seed, population: [], placement: [.init(coordinate: address.coordinate, id: moving, variant: variant)]
            )
            let rank = try stream.placementRank(moving)
            return rank < low || rank > high
        })
        let requests = [Retry.Request(id: moving, purpose: .placementRank, variant: variant)]
        let result = try Retry.make(in: input, requests: requests, affectedIDs: [moving])
        let expected = try direct(input, placement: replacing(input.placementCoordinates, id: moving, variant: variant))
        compare(result.proposed, expected)
        XCTAssertNotEqual(result.before.map.blocks[0], result.proposed.map.blocks[0])
        XCTAssertEqual(result.before.map.blocks.dropFirst(), result.proposed.map.blocks.dropFirst())
        XCTAssertEqual(result.before.populationDraws, result.proposed.populationDraws)
        XCTAssertEqual(result.before.scopes, result.proposed.scopes)
        let unchangedRanks = result.before.placementDraws.filter { $0.id != moving }
        XCTAssertEqual(result.proposed.placementDraws.filter { $0.id != moving }, unchangedRanks)
        XCTAssertEqual(result.before.placementDraws.last, result.proposed.placementDraws.last)
        let changedPairs = adjacent(before.map.blocks[0]).symmetricDifference(adjacent(expected.map.blocks[0]))
        let crossing = changedPairs.filter { $0.contains(moving) }
        let outside = changedPairs.subtracting(crossing)
        XCTAssertFalse(crossing.isEmpty)
        XCTAssertFalse(outside.isEmpty)
        XCTAssertEqual(pairIDs(result.effects.crossingPairChanges), crossing)
        XCTAssertEqual(pairIDs(result.effects.outsidePairChanges), outside)
        XCTAssertTrue(result.effects.hasUnrelatedChanges)

        let reopened = try await GenerationProject.open(from: archive)
        let restored = await reopened.record
        XCTAssertEqual(restored, record)
        let permuted = try inputs(restored, reversed: true)
        let replay = try Retry.make(in: permuted, requests: requests, affectedIDs: [moving])
        XCTAssertEqual(replay.variantChanges, result.variantChanges)
        XCTAssertEqual(byID(replay.before.map), byID(result.before.map))
        XCTAssertEqual(byID(replay.proposed.map), byID(result.proposed.map))
        XCTAssertEqual(replay.proposed.map.blocks, result.proposed.map.blocks)
        XCTAssertEqual(replay.effects.crossingPairChanges, result.effects.crossingPairChanges)
        XCTAssertEqual(replay.effects.outsidePairChanges, result.effects.outsidePairChanges)
        assertError("unknownMapRetryDraw", ["requests", "1", "id"], owner: "foreign") {
            try Retry.make(in: permuted, requests: requests + [.init(id: "foreign", purpose: .placementRank, variant: 8)],
                           affectedIDs: [moving])
        }
        let after = await reopened.record
        XCTAssertEqual(after, record)
        XCTAssertEqual(try Data(contentsOf: archive), bytes)
    }

    func testSameIDInBothPurposesAndEqualOutputsKeepSettings() async throws {
        let project = try await accepted(seed: 0)
        let record = await project.record
        let input = try inputs(record)
        let base = try direct(input)
        let sola = try XCTUnwrap(base.map.blocks.last?.first)
        let weight = try XCTUnwrap(base.populationDraws.first { $0.request.id == sola })
        let address = try XCTUnwrap(input.populationCoordinates.first { $0.id == sola })
        let sameRank = try weightVariant(input, address: address, matching: { $0 == weight.rank })
        let requests: [Retry.Request] = [.init(id: sola, purpose: .placementRank, variant: .max),
                                         .init(id: sola, purpose: .populationWeight, variant: sameRank)]
        let retry = try Retry.make(in: input, requests: requests, affectedIDs: [])
        let expected = try direct(input, weight: replacing(input.populationCoordinates, id: sola, variant: sameRank),
                                  placement: replacing(input.placementCoordinates, id: sola, variant: .max))
        compare(retry.proposed, expected)
        XCTAssertEqual(retry.variantChanges.map(\.request), requests)
        XCTAssertEqual(retry.proposedPopulationCoordinates.first { $0.id == sola }?.variant, sameRank)
        XCTAssertEqual(retry.proposedPlacementCoordinates.first { $0.id == sola }?.variant, .max)
        XCTAssertEqual(retry.before.populationDraws, retry.proposed.populationDraws)
        XCTAssertNotEqual(retry.before.placementDraws.last?.rank, retry.proposed.placementDraws.last?.rank)
        XCTAssertEqual(retry.before.map.localities, retry.proposed.map.localities)
        XCTAssertEqual(retry.before.map.blocks, retry.proposed.map.blocks)
        XCTAssertFalse(retry.effects.hasUnrelatedChanges)
        XCTAssertTrue(retry.effects.insideLocalityChanges.isEmpty)
        XCTAssertTrue(retry.effects.crossingPairChanges.isEmpty)
        let permuted = try Retry.make(in: input, requests: requests.reversed(), affectedIDs: [sola])
        compare(permuted.proposed, retry.proposed)
        XCTAssertEqual(permuted.variantChanges, retry.variantChanges.reversed())

        let unchanged = try Retry.make(in: input, requests: [], affectedIDs: [])
        compare(unchanged.proposed, unchanged.before)
        XCTAssertTrue(unchanged.variantChanges.isEmpty)
        let sameVariant = try Retry.make(in: input, requests: [
            .init(id: sola, purpose: .populationWeight, variant: address.variant),
        ], affectedIDs: [])
        compare(sameVariant.proposed, sameVariant.before)
        XCTAssertEqual(sameVariant.variantChanges.first?.previousVariant, address.variant)
    }

    func testUnknownAndInactiveDrawsUseTheirOwnNamespaceAndInputIndex() async throws {
        let project = try await accepted(seed: 42)
        let record = await project.record
        let ranked = try inputs(record)
        let sola = try XCTUnwrap(ranked.blocks.last?.first)
        let valid = Retry.Request(id: "off-map", purpose: .populationWeight, variant: 4)
        let cases: [(Retry.Request, String)] = [
            (.init(id: valid.id, purpose: valid.purpose, variant: 0), "duplicateMapRetryDraw"),
            (.init(id: "off-map", purpose: .placementRank, variant: 0), "unknownMapRetryDraw"),
            (.init(id: "north", purpose: .populationWeight, variant: 1), "inactiveMapRetryDraw"),
            (.init(id: "remote", purpose: .placementRank, variant: 1), "inactiveMapRetryDraw"),
        ]
        cases.forEach { request, code in
            assertError(code, ["requests", "1", "id"], owner: request.id) {
                try Retry.make(in: ranked, requests: [valid, request], affectedIDs: [])
            }
        }
        let exact = try inputs(record, exact: true)
        let acceptedWeight = try Retry.make(in: exact, requests: [valid], affectedIDs: [sola])
        XCTAssertTrue(acceptedWeight.proposed.placementDraws.isEmpty)
        assertError("inactiveMapRetryDraw", ["requests", "1", "id"], owner: sola) {
            try Retry.make(in: exact, requests: [valid, .init(id: sola, purpose: .placementRank, variant: 8)], affectedIDs: [])
        }
        assertError("unknownMapScopeLocality", ["affectedIDs", "off-map"], owner: "off-map") {
            try Retry.make(in: ranked, requests: [valid], affectedIDs: ["off-map"])
        }
    }
}

private extension T03SeededMapRetryTests {
    typealias Retry = SeededMapRetry

    func accepted(seed: UInt64) async throws -> GenerationProject {
        let project = try GenerationProject(seed: seed, sources: [
            SourceSpec(name: "Aven", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Sola", counts: .exact(families: 0, isolates: 1)),
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        return project
    }

    func adjacent(_ ids: [String]) -> Set<Set<String>> {
        Set(zip(ids, ids.dropFirst()).map { Set([$0.0, $0.1]) })
    }

    func assertError(_ code: String, _ path: [String], owner: String, file: StaticString = #filePath, line: UInt = #line,
                     _ run: () throws -> Retry) {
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

    func compare(_ actual: SeededMapPreview, _ expected: SeededMapPreview, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual.map.blocks, expected.map.blocks, file: file, line: line)
        XCTAssertEqual(actual.map.localities, expected.map.localities, file: file, line: line)
        XCTAssertEqual(actual.map.pairs, expected.map.pairs, file: file, line: line)
        XCTAssertEqual(actual.placementDraws, expected.placementDraws, file: file, line: line)
        XCTAssertEqual(actual.populationDraws, expected.populationDraws, file: file, line: line)
        XCTAssertEqual(actual.scopes, expected.scopes, file: file, line: line)
    }

    func direct(_ input: Retry.Inputs, weight: [LocalityDrawStream.Binding]? = nil,
                placement: [LocalityDrawStream.Binding]? = nil) throws -> SeededMapPreview {
        try SeededMapPreview.make(
            subdivision: input.subdivision, bindings: input.bindings, descent: input.descent, population: input.population,
            blocks: input.blocks, ordering: input.ordering, inclusions: input.inclusions, exclusions: input.exclusions,
            populationCoordinates: weight ?? input.populationCoordinates, placementCoordinates: placement ?? input.placementCoordinates
        )
    }

    func inputs(_ record: ProjectRecord, reversed: Bool = false, exact: Bool = false) throws -> Retry.Inputs {
        let ids = try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
        let branches = try SeededBranchPreview.make(
            record: record, rootIDs: reversed ? ids.reversed() : ids, settings: .init(splitRate: .oneQuarter, rootVariant: 4)
        ) { "preview:\($0.rootID):\($0.path.map(\.rawValue).joined())" }
        let family = try XCTUnwrap(branches.automatic.roots.first { $0.id == ids[0] })
        let ford = try XCTUnwrap(family.terminals.compactMap { terminal -> String? in
            switch terminal {
            case .branch(let id): id
            case .lineage: nil
            }
        }.first)
        let root = ids[0].rawValue
        let sola = ids[1].rawValue
        let terminals = ["north", "south", "west", "east", "hill", "dale", "remote"]
        let scopes = [
            SeededSubdivisionPreview.Scope(
                rootID: ids[0], terminal: .branch(ford), coordinate: 8, variant: 0, population: .medium, geography: nil,
                layout: .explicit(terminals.map { .init(id: $0, terminalCount: .exact(1)) }), capacity: terminals.count
            ),
            .init(rootID: ids[1], terminal: .lineage(ids[1]), coordinate: 7, variant: record.seed == 0 ? 1 : 0,
                  population: .small, geography: .compact, layout: .automatic, capacity: 6),
        ]
        let profiles = try SeededSubdivisionPreview.make(in: branches, scopes: reversed ? scopes.reversed() : scopes)
        let bindings = [
            SeededMapPreview.TerminalBinding(scopeID: ford, terminals: terminals.map { .init(id: $0, position: 0, slot: .authored($0)) }),
            .init(scopeID: sola, terminals: [.init(id: sola, position: 0, slot: .initial)]),
        ]
        let nodes = branches.automatic.nodes.map { node in
            node.id == ford ? OrderedBranchForest.Node(id: ford, parentID: node.parentID, rootID: root, childIDs: terminals) : node
        } + terminals.map { .init(id: $0, parentID: ford, rootID: root) }
        let population: [PopulationTrial.Node] = [
            .init(id: "coast", placement: .root),
            .init(id: "ford-pool", placement: .child(parentID: "coast", request: .weighted(2))),
            .init(id: sola, placement: .child(parentID: "coast", request: .automatic)),
            .init(id: "off-map", placement: .child(parentID: "coast", request: .automatic)),
            .init(id: "north", placement: .child(parentID: "ford-pool", request: .fixed(.init(1, 2)))),
            .init(id: "south", placement: .child(parentID: "ford-pool", request: .automatic)),
            .init(id: "west", placement: .child(parentID: "ford-pool", request: .weighted(2))),
        ] + ["east", "hill", "dale", "remote"].map { .init(id: $0, placement: .root) }
        let blocks = [["north", "south", "west", "east"], ["hill", "dale"], [sola]]
        let placement = blocks.flatMap { $0 }.enumerated().map {
            LocalityDrawStream.Binding(coordinate: UInt64($0.offset) + 41, id: $0.element, variant: 0)
        }
        let weights: [LocalityDrawStream.Binding] = [
            .init(coordinate: 47, id: sola, variant: 0), .init(coordinate: 48, id: "off-map", variant: 0),
            .init(coordinate: 49, id: "south", variant: 0), .init(coordinate: 50, id: "north", variant: 0),
        ]
        return try Retry.Inputs(
            bindings: reversed ? bindings.reversed() : bindings,
            blocks: reversed ? blocks.map { $0.reversed() } : blocks,
            descent: OrderedBranchForest(nodes: reversed ? nodes.reversed() : nodes), exclusions: [], inclusions: [("north", sola)],
            ordering: exact ? .exact : .ranked, placementCoordinates: reversed ? placement.reversed() : placement,
            population: reversed ? population.reversed() : population, populationCoordinates: reversed ? weights.reversed() : weights,
            subdivision: profiles
        )
    }

    func pairIDs(_ changes: [LocalityMapChanges.PairChange]) -> Set<Set<String>> {
        Set(changes.map { Set([$0.first, $0.second]) })
    }

    func replacing(_ bindings: [LocalityDrawStream.Binding], id: String, variant: UInt64) -> [LocalityDrawStream.Binding] {
        bindings.map { $0.id == id ? .init(coordinate: $0.coordinate, id: id, variant: variant) : $0 }
    }

    func weightVariant(_ input: Retry.Inputs, address: LocalityDrawStream.Binding,
                       matching: (UInt64) -> Bool) throws -> UInt64 {
        try XCTUnwrap((1...128).map(UInt64.init).first { variant in
            let stream = try LocalityDrawStream(
                seed: input.subdivision.seed, population: [.init(coordinate: address.coordinate, id: address.id, variant: variant)],
                placement: []
            )
            return matching(try stream.weightRank(.init(bound: 4, id: address.id)))
        })
    }
}
