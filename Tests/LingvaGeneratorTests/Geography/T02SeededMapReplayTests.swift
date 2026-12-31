import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T02SeededMapReplayTests: XCTestCase {
    func testAcceptedMapReplaysAcrossReopenReorderingAndIndependentIDs() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        for seed: UInt64 in [0, 42] {
            let project = try await accepted(seed: seed)
            let acceptedRecord = await project.record
            let archive = directory.appendingPathComponent("map-\(seed).lingvagen")
            try await project.save(to: archive)
            let bytes = try Data(contentsOf: archive)
            let original = try replay(acceptedRecord, prefix: "original")

            let reopened = try await GenerationProject.open(from: archive)
            let restored = await reopened.record
            XCTAssertEqual(restored, acceptedRecord)
            XCTAssertEqual(try replay(restored, prefix: "reopened", reversed: true), original)

            let freshProject = try await accepted(seed: seed)
            let fresh = await freshProject.record
            XCTAssertNotEqual(fresh.projectID, acceptedRecord.projectID)
            XCTAssertEqual(try replay(fresh, prefix: "fresh", reversed: true), original)

            let exact = try replay(restored, prefix: "exact", exact: true)
            XCTAssertEqual(exact.blocks, [["South", "North"], ["Sola"]])
            XCTAssertEqual(exact.pairs, original.pairs)
            XCTAssertEqual(exact.localities, original.localities)
            XCTAssertEqual(exact.profiles, original.profiles)
            let edited = try replay(restored, prefix: "edit", reversed: true, excludeFordPair: true)
            XCTAssertEqual(edited.blocks, original.blocks)
            XCTAssertEqual(edited.profiles, original.profiles)
            XCTAssertEqual(edited.localities, original.localities)
            XCTAssertEqual(edited.pairs, [Set(["North", "Sola"]): [.explicitlyIncluded]])
            XCTAssertEqual(try Data(contentsOf: archive), bytes)
            let after = await reopened.record
            XCTAssertEqual(after, acceptedRecord)
        }
    }

    func testMalformedNeighbourIsIndexedAndCannotChangeTheAcceptedDraft() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("malformed.lingvagen")
        let project = try await accepted(seed: 0)
        try await project.save(to: archive)
        let bytes = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let before = await reopened.record
        XCTAssertThrowsError(try replay(before, prefix: "bad", malformed: true)) { failure in
            let issue = failure as? GenerationError
            XCTAssertEqual(issue?.code, "ineligibleNeighbourEndpoint")
            XCTAssertEqual(issue?.path, ["placement", "inclusions", "1", "second"])
        }
        let after = await reopened.record
        XCTAssertEqual(after, before)
        XCTAssertEqual(try Data(contentsOf: archive), bytes)
        _ = try replay(after, prefix: "valid")
    }
}

private extension T02SeededMapReplayTests {
    typealias Reasons = Set<RankedPlacement.Reason>

    struct Locality: Equatable {
        let parent: String?
        let populationRoot: String
        let root: String
        let share: SpeakerShares.Fraction
        let shareOfParent: SpeakerShares.Fraction?
        let weight: Int?
    }

    struct MapRead: Equatable {
        let blocks: [[String]]
        let fordRoute: [ScopedBranchTrial.Direction]
        let localities: [String: Locality]
        let pairs: [Set<String>: Reasons]
        let profiles: [String: Profile]
    }

    struct Profile: Equatable {
        let draws: [SeededSubdivisionPreview.Draw]
        let geography: DialectTrial.Geography
        let plan: DialectSubdivision.Plan
        let population: DialectTrial.Population
    }

    func accepted(seed: UInt64) async throws -> GenerationProject {
        let project = try GenerationProject(seed: seed, sources: [
            SourceSpec(name: "Aven", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Sola", counts: .exact(families: 0, isolates: 1)),
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        return project
    }

    func checkScan(
        _ result: SubdivisionMap, read: MapRead, names: [String: String], ranks: [String: UInt64],
        northWeight: Int, exact: Bool, excludeFordPair: Bool
    ) throws {
        // Only this fixture's two-place block is ranked. No opaque ID is used to break a tie.
        if !exact { XCTAssertNotEqual(ranks["North"], ranks["South"]) }
        let southFirst = exact || ranks["South", default: 0] < ranks["North", default: 0]
        let expected = southFirst ? [["South", "North"], ["Sola"]] : [["North", "South"], ["Sola"]]
        XCTAssertEqual(read.blocks, expected)
        var pairs: [Set<String>: Reasons] = [Set(["North", "Sola"]): [.explicitlyIncluded]]
        if !excludeFordPair { pairs[Set(expected[0])] = [.consecutive] }
        XCTAssertEqual(read.pairs, pairs)

        // North takes its weight from the remaining 3/4, with the off-map weight 2 still in the denominator.
        let northShare = [SpeakerShares.Fraction(1, 4), .init(3, 8), .init(9, 20), .init(1, 2)][northWeight - 1]
        XCTAssertEqual(read.localities, [
            "North": .init(parent: "Ford", populationRoot: "Coast", root: "Aven",
                           share: northShare, shareOfParent: northShare, weight: northWeight),
            "South": .init(parent: "Ford", populationRoot: "South", root: "Aven",
                           share: .init(1, 1), shareOfParent: nil, weight: nil),
            "Sola": .init(parent: nil, populationRoot: "Coast", root: "Sola",
                          share: .init(1, 4), shareOfParent: .init(1, 4), weight: nil),
        ])
        let rawPositions = result.map.blocks.enumerated().flatMap { block, ids in
            ids.enumerated().map { index, id in (id, LocalityPlacement.Status.placed(blockIndex: block, localityIndex: index)) }
        }
        let positions = Dictionary(uniqueKeysWithValues: rawPositions)
        try result.map.localities.forEach { locality in
            let label = try XCTUnwrap(names[locality.id])
            XCTAssertEqual(locality.placement, positions[locality.id])
            let expectedNeighbours = pairs.reduce(into: [String: Reasons]()) { neighbours, pair in
                if pair.key.contains(label), let other = pair.key.first(where: { $0 != label }) {
                    neighbours[other] = pair.value
                }
            }
            let actualNeighbours = try Dictionary(uniqueKeysWithValues: locality.neighbours.map { id, reasons in
                (try XCTUnwrap(names[id]), reasons)
            })
            XCTAssertEqual(actualNeighbours, expectedNeighbours)
        }
    }

    func makeDirectory() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("T02MapReplay-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        return folder
    }

    func replay(
        _ record: ProjectRecord, prefix: String, reversed: Bool = false, exact: Bool = false,
        excludeFordPair: Bool = false, malformed: Bool = false
    ) throws -> MapRead {
        let ids = try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
        let branches = try SeededBranchPreview.make(
            record: record, rootIDs: reversed ? ids.reversed() : ids,
            settings: .init(splitRate: .oneQuarter, rootVariant: 4)
        ) { route in "\(prefix):\(route.rootID):\(route.path.map(\.rawValue).joined())" }
        let family = try XCTUnwrap(branches.automatic.roots.first { $0.id == ids[0] })
        let selected = try XCTUnwrap(family.terminals.first)
        let branchID: String?
        switch selected {
        case .branch(let id): branchID = id
        case .lineage: branchID = nil
        }
        let ford = try XCTUnwrap(branchID)
        let route: BranchRouteBindings.Route?
        switch branches.automatic.bindings.status(of: ford) {
        case .bound(let value): route = value
        case .unbound, .unknown: route = nil
        }
        let fordRoute = try XCTUnwrap(route)
        XCTAssertEqual(fordRoute.rootID, ids[0].rawValue)
        let sola = ids[1].rawValue
        let north = "\(prefix):north"
        let south = "\(prefix):south"
        let names = [ids[0].rawValue: "Aven", ford: "Ford", sola: "Sola", north: "North", south: "South", "coast": "Coast"]
        func name(_ id: String) throws -> String { try XCTUnwrap(names[id]) }

        let scopes = [
            SeededSubdivisionPreview.Scope(
                rootID: ids[0], terminal: selected, coordinate: 8, variant: 0, population: .medium, geography: nil,
                layout: .explicit([.init(id: "north-unit", terminalCount: .exact(1)),
                                   .init(id: "south-unit", terminalCount: .exact(1))]), capacity: 2
            ),
            .init(rootID: ids[1], terminal: .lineage(ids[1]), coordinate: 7, variant: record.seed == 0 ? 1 : 0,
                  population: .small, geography: .compact, layout: .automatic, capacity: 6),
        ]
        let profiles = try SeededSubdivisionPreview.make(in: branches, scopes: reversed ? scopes.reversed() : scopes)
        XCTAssertEqual(profiles.scopes.map(\.profile.scopeID), reversed ? [sola, ford] : [ford, sola])
        let mapScopes = profiles.scopes.map { scope -> SubdivisionMap.Scope in
            if scope.profile.scopeID == sola {
                XCTAssertTrue(scope.profile.plan.reusesExistingVariety)
                XCTAssertEqual(scope.draws.map(\.request.choice), [
                    .subdivision(.extraUnit(0)), .subdivision(.extraUnit(1)), .subdivision(.splitUnit(.initial)),
                ])
                return .init(id: sola, plan: scope.profile.plan, terminals: [.init(id: sola, position: 0, slot: .initial)])
            }
            XCTAssertEqual(scope.draws.map(\.request.choice), [.geography])
            let bindings: [SubdivisionMap.Terminal] = [
                .init(id: north, position: 0, slot: .authored("north-unit")),
                .init(id: south, position: 0, slot: .authored("south-unit")),
            ]
            return .init(id: ford, plan: scope.profile.plan, terminals: reversed ? bindings.reversed() : bindings)
        }

        let nodes = branches.automatic.nodes.map { node in
            node.id == ford ? OrderedBranchForest.Node(id: ford, parentID: node.parentID, rootID: node.rootID,
                                                       childIDs: [north, south]) : node
        } + [.init(id: north, parentID: ford, rootID: ids[0].rawValue),
             .init(id: south, parentID: ford, rootID: ids[0].rawValue)]
        let descent = try OrderedBranchForest(nodes: reversed ? nodes.reversed() : nodes)
        let population: [PopulationTrial.Node] = [
            .init(id: "coast", placement: .root),
            .init(id: north, placement: .child(parentID: "coast", request: .automatic)),
            .init(id: sola, placement: .child(parentID: "coast", request: .fixed(.init(1, 4)))),
            .init(id: "off-map", placement: .child(parentID: "coast", request: .weighted(2))),
            .init(id: south, placement: .root),
        ]
        let ranks: [LocalityDrawStream.Binding] = [
            .init(coordinate: 41, id: north, variant: 3),
            .init(coordinate: 42, id: south, variant: 3),
            .init(coordinate: 43, id: sola, variant: 3),
        ]
        let draw = try LocalityDrawStream(
            seed: profiles.seed, population: malformed ? [] : [.init(coordinate: 31, id: north, variant: 2)],
            placement: exact || malformed ? [] : reversed ? ranks.reversed() : ranks
        )
        let bridges = reversed ? [(sola, north)] : [(north, sola)]
        let joined = try SubdivisionMap(
            scopes: mapScopes, descent: descent, population: reversed ? population.reversed() : population,
            blocks: [reversed ? [north, south] : [south, north], [sola]],
            ordering: exact ? .exact : .ranked(draw.placementRank),
            inclusions: bridges + (malformed ? [(sola, "foreign-locality")] : []),
            exclusions: excludeFordPair ? [(north, south)] : [], populationDraw: draw.weightRank
        )
        XCTAssertEqual(joined.map.localities.map(\.id), mapScopes.flatMap { $0.terminals.map(\.id) })
        let read = try MapRead(
            blocks: joined.map.blocks.map { try $0.map(name) },
            fordRoute: fordRoute.path,
            localities: Dictionary(uniqueKeysWithValues: joined.map.localities.map { locality in
                let shares = locality.population.shares
                return (try name(locality.id), Locality(parent: try locality.descentParentID.map(name),
                    populationRoot: try name(shares.populationRootID), root: try name(locality.descentRootID),
                    share: shares.shareOfRoot, shareOfParent: shares.shareOfParent, weight: locality.population.weight))
            }),
            pairs: Dictionary(uniqueKeysWithValues: joined.map.pairs.map { pair in
                (Set([try name(pair.first), try name(pair.second)]), pair.reasons)
            }),
            profiles: Dictionary(uniqueKeysWithValues: profiles.scopes.map { scope in
                let label = try name(scope.profile.scopeID)
                let ranks = scope.draws.map { rank in
                    SeededSubdivisionPreview.Draw(
                        request: .init(bound: rank.request.bound, choice: rank.request.choice, scopeID: label), value: rank.value
                    )
                }
                return (label, Profile(draws: ranks, geography: scope.profile.geography, plan: scope.profile.plan,
                                       population: scope.profile.population))
            })
        )
        let rankValues = exact ? [:] : ["North": try draw.placementRank(north), "South": try draw.placementRank(south)]
        try checkScan(joined, read: read, names: names, ranks: rankValues, northWeight: Int(draw.weightRank(.init(bound: 4, id: north))) + 1,
                      exact: exact, excludeFordPair: excludeFordPair)
        return read
    }
}
