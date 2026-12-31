import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02LocalityMapTests: XCTestCase {
    func testCanonicalIDJoinsKeepTheAuthoredLocalitySpelling() throws {
        let eligibleID = "e\u{301}"
        let descent = try OrderedBranchForest(nodes: [.init(id: "é", rootID: "é")])
        let map = try LocalityMap(
            descent: descent, population: [root("é")], eligibleIDs: [eligibleID], blocks: [["é"]],
            ordering: .exact, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        let locality = try XCTUnwrap(map.localities.first)
        XCTAssertEqual(Array(locality.id.utf8), Array(eligibleID.utf8))
        XCTAssertEqual(locality.placement, .placed(blockIndex: 0, localityIndex: 0))
        XCTAssertEqual(locality.population.shares.id, "é")
        XCTAssertEqual(locality.descentRootID, "é")
    }

    func testEligibilityChecksBothForestsAtOriginalIndicesBeforeDrawing() throws {
        let descent = try OrderedBranchForest(nodes: ["a", "only-descent", "é"].map { .init(id: $0, rootID: $0) })
        let population = [root("parent"), child("a", "parent", .automatic), root("only-population"), root("é")]
        let cases: [([String], String, String, String)] = [
            (["a", "only-descent"], "missingLocalityPopulation", "only-descent", "1"),
            (["a", "only-population"], "missingLocalityDescent", "only-population", "1"),
            (["a", "é", "a"], "duplicateLocalityID", "a", "2"),
            (["a", "é", "e\u{301}"], "duplicateLocalityID", "e\u{301}", "2"),
            (["absent"], "missingLocalityDescent", "absent", "0")
        ]

        try cases.forEach { ids, code, owner, offset in
            var draws: [String] = []
            XCTAssertThrowsError(try LocalityMap(
                descent: descent, population: population, eligibleIDs: ids,
                blocks: [["a"]], ordering: .ranked { draws.append($0); return 0 },
                populationDraw: { draws.append($0.id); return 0 }
            )) {
                let error = $0 as? GenerationError
                XCTAssertEqual(error?.category, .input)
                XCTAssertEqual(error?.code, code)
                XCTAssertEqual(error?.ownerID, owner)
                XCTAssertEqual(error?.operation, "projectLocalityMap")
                XCTAssertEqual(error?.path, ["eligibleIDs", offset])
            }
            XCTAssertEqual(draws, [])
        }
    }

    func testExpandedFixtureAndNestedEditKeepNeighbourAndDescentFacts() throws {
        let descent = try g05Descent()
        let eligible = ["tari", "sola-inlet", "luma-meadow-ford", "luma-ridge-ford", "luma-meadow-bend",
                        "luma-meadow-plain", "luma-ridge-pass", "luma-lake-quay", "sola-shore"]
        let blocks = [["luma-meadow-bend", "luma-ridge-ford"], ["sola-shore"], ["sola-inlet"],
                      ["luma-meadow-ford"], ["luma-meadow-plain"], ["luma-ridge-pass", "tari"]]
        let includes: [LocalityPlacement.Pair] = Tree.neighbours.map { ($0.first, $0.second) }

        let original = try LocalityMap(
            descent: descent, population: g05Population(edited: false), eligibleIDs: eligible,
            blocks: blocks, ordering: .exact, inclusions: includes, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        XCTAssertEqual(original.localities.map(\.id), eligible)
        XCTAssertEqual(original.blocks, blocks)
        let before = byID(original)
        try original.localities.forEach { locality in
            let ancestry = try XCTUnwrap(Tree.expectedMembership[locality.id])
            XCTAssertEqual(locality.descentParentID, ancestry.parentID)
            XCTAssertEqual(locality.descentRootID, ancestry.ancestors.last)
            XCTAssertEqual(Set(locality.neighbours.keys), Tree.expectedNeighbours[locality.id, default: []])
            if let share = Tree.shares[locality.id] {
                XCTAssertEqual(locality.population.shares.shareOfParent, .init(share.numerator, share.denominator))
            } else {
                XCTAssertNil(locality.population.shares.shareOfParent)
            }
        }
        XCTAssertEqual(Set(Tree.nodes.filter { $0.name == "Ford" }.map(\.id)), ["luma-meadow-ford", "luma-ridge-ford"])
        XCTAssertEqual(before["luma-meadow-ford"]?.descentRootID, "aven")
        XCTAssertEqual(before["sola-inlet"]?.descentRootID, "sola")
        XCTAssertEqual(before["luma-meadow-ford"]?.neighbours["sola-inlet"], [.explicitlyIncluded])
        XCTAssertEqual(before["sola-inlet"]?.neighbours["luma-meadow-ford"], [.explicitlyIncluded])
        XCTAssertEqual(before["luma-ridge-ford"]?.neighbours, ["luma-meadow-bend": [.consecutive, .explicitlyIncluded]])
        XCTAssertEqual(before["luma-lake-quay"]?.placement, .unplaced)
        XCTAssertEqual(before["luma-lake-quay"]?.neighbours, [:])
        XCTAssertEqual(before["sola-shore"]?.placement, .placed(blockIndex: 1, localityIndex: 0))
        XCTAssertEqual(before["sola-shore"]?.neighbours, [:])
        XCTAssertEqual(before["sola-shore"]?.population.shares.populationRootID, "sola")
        XCTAssertEqual(before["tari"]?.population.shares.populationRootID, "tari")
        XCTAssertEqual(before["luma-meadow-ford"]?.population.shares.shareOfRoot, .init(11, 60))
        XCTAssertEqual(before["luma-ridge-ford"]?.population.shares.shareOfRoot, .init(9, 50))

        var trace: [PopulationTrial.RankRequest] = []
        let edited = try LocalityMap(
            descent: descent, population: Array(g05Population(edited: true).reversed()), eligibleIDs: eligible,
            blocks: blocks, ordering: .exact, inclusions: includes
        ) { request in
            trace.append(request)
            return 1
        }
        XCTAssertEqual(trace, [.init(bound: 4, id: "luma-meadow-bend")])
        XCTAssertEqual(edited.pairs, original.pairs)
        XCTAssertEqual(edited.blocks, original.blocks)
        let after = byID(edited)
        XCTAssertEqual(after["luma-meadow-ford"]?.population.shares.shareOfParent, .init(2, 5))
        XCTAssertEqual(after["luma-meadow-ford"]?.population.shares.shareOfRoot, .init(1, 5))
        XCTAssertEqual(after["luma-meadow-plain"]?.population.shares.shareOfRoot, .init(1, 10))
        XCTAssertEqual(after["luma-meadow-bend"]?.population.shares.shareOfRoot, .init(1, 5))
        XCTAssertEqual(after["luma-meadow-bend"]?.population.weight, 2)
        XCTAssertEqual(after["luma-ridge-ford"]?.population.shares.shareOfRoot, .init(21, 100))
        XCTAssertEqual(after["sola-inlet"], before["sola-inlet"])
        zip(original.localities, edited.localities).forEach { old, new in
            XCTAssertEqual(new.id, old.id)
            XCTAssertEqual(new.descentParentID, old.descentParentID)
            XCTAssertEqual(new.descentRootID, old.descentRootID)
            XCTAssertEqual(new.neighbours, old.neighbours)
        }
    }

    func testGermanPopulationCutsAcrossDescentWithIndependentGeographicRanks() throws {
        // The roadmap's stylized relationships, with illustrative and independently supplied shares.
        let west = "west-germanic"
        let branchNodes: [OrderedBranchForest.Node] = [
            .init(id: west, rootID: west, childIDs: ["north-sea", "low-franconian", "high"]),
            .init(id: "north-sea", parentID: west, rootID: west, childIDs: ["frisian", "low"]),
            .init(id: "high", parentID: west, rootID: west, childIDs: ["upper", "central"]),
            .init(id: "low-franconian", parentID: west, rootID: west),
            .init(id: "frisian", parentID: "north-sea", rootID: west),
            .init(id: "low", parentID: "north-sea", rootID: west),
            .init(id: "upper", parentID: "high", rootID: west),
            .init(id: "central", parentID: "high", rootID: west)
        ]
        let descent = try OrderedBranchForest(nodes: Array(branchNodes.reversed()))
        let population = [child("central", "german", .automatic), root("frisian"), root("german"),
                          child("upper", "german", .weighted(3)), root("low-franconian"),
                          child("low", "german", .fixed(.init(3, 10)))]
        let eligible = ["upper", "frisian", "low", "low-franconian", "central"]
        let ranks: [String: UInt64] = ["upper": 7, "low": 1, "central": 1, "frisian": 4]
        var trace: [String] = []
        let map = try LocalityMap(
            descent: descent, population: population, eligibleIDs: eligible,
            blocks: [["upper", "low", "central"], ["frisian"]], ordering: .ranked { id in
                trace.append("placement/\(id)")
                return try XCTUnwrap(ranks[id])
            },
            inclusions: [("frisian", "low"), ("central", "low-franconian"), ("upper", "low")],
            exclusions: [("low", "central")]
        ) { request in
            trace.append("population/\(request.id)")
            XCTAssertEqual(request.bound, 4)
            return 1
        }

        XCTAssertEqual(trace, ["population/central", "placement/upper", "placement/low", "placement/central", "placement/frisian"])
        XCTAssertEqual(map.blocks, [["central", "low", "upper"], ["frisian"]])
        XCTAssertEqual(map.localities.map(\.id), eligible)
        let rows = byID(map)
        XCTAssertTrue(map.localities.allSatisfy { $0.descentRootID == west })
        XCTAssertEqual(rows["low"]?.descentParentID, "north-sea")
        XCTAssertEqual(rows["central"]?.descentParentID, "high")
        XCTAssertEqual(rows["upper"]?.descentParentID, "high")
        XCTAssertEqual(rows["low"]?.population.shares.populationRootID, "german")
        XCTAssertEqual(rows["central"]?.population.shares.populationRootID, "german")
        XCTAssertEqual(rows["upper"]?.population.shares.populationRootID, "german")
        XCTAssertEqual(rows["low"]?.population.shares.shareOfRoot, .init(3, 10))
        XCTAssertEqual(rows["central"]?.population.shares.shareOfRoot, .init(7, 25))
        XCTAssertEqual(rows["upper"]?.population.shares.shareOfRoot, .init(21, 50))
        XCTAssertEqual(rows["frisian"]?.population.shares.populationRootID, "frisian")
        XCTAssertNil(rows["frisian"]?.population.shares.shareOfParent)
        XCTAssertEqual(rows["low-franconian"]?.population.shares.populationRootID, "low-franconian")
        XCTAssertEqual(rows["low-franconian"]?.placement, .unplaced)
        XCTAssertEqual(rows["low"]?.neighbours, ["upper": [.consecutive, .explicitlyIncluded], "frisian": [.explicitlyIncluded]])
        XCTAssertEqual(rows["central"]?.neighbours, ["low-franconian": [.explicitlyIncluded]])
        XCTAssertEqual(map.pairs.map(\.first), ["low", "frisian", "central"])
    }

    func testLargeDeepDescentAndSparseExplicitStar() throws {
        let ids = (0..<12_288).map { "locality-\($0)" }
        let hub = ids[0]
        let descent = try OrderedBranchForest(nodes: ids.indices.reversed().map { index in
            .init(id: ids[index], parentID: index == 0 ? nil : ids[index - 1], rootID: hub,
                  childIDs: index + 1 == ids.count ? [] : [ids[index + 1]])
        })
        let population = ids.map(root)
        let map = try LocalityMap(
            descent: descent, population: population, eligibleIDs: Array(ids.reversed()), blocks: [], ordering: .exact,
            inclusions: ids.dropFirst().map { ($0, hub) }, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        XCTAssertEqual(map.localities.count, ids.count)
        XCTAssertEqual(map.localities.first?.id, ids.last)
        XCTAssertEqual(map.localities.first?.descentParentID, ids[ids.count - 2])
        XCTAssertEqual(map.localities.first?.population.shares.populationRootID, ids.last)
        XCTAssertTrue(map.localities.allSatisfy { $0.descentRootID == hub && $0.placement == .unplaced })
        XCTAssertEqual(map.localities.last?.neighbours.count, ids.count - 1)
        XCTAssertEqual(map.localities.first?.neighbours, [hub: [.explicitlyIncluded]])
        XCTAssertEqual(map.pairs.count, ids.count - 1)
    }

    func testPopulationAndPlacementErrorsPreserveInputPathsAndDrawOrder() throws {
        let descent = try OrderedBranchForest(nodes: ["a", "structural"].map { .init(id: $0, rootID: $0) })
        let validPopulation = [root("p"), child("a", "p", .automatic), root("structural")]
        var trace: [String] = []
        let ordering = RankedPlacement.Ordering.ranked { id in
            trace.append("placement/\(id)")
            return 0
        }

        XCTAssertThrowsError(try LocalityMap(
            descent: descent, population: validPopulation, eligibleIDs: ["a"], blocks: [["a", "structural"]],
            ordering: ordering, populationDraw: { trace.append($0.id); return 0 }
        )) {
            XCTAssertEqual(($0 as? GenerationError)?.path, ["placement", "blocks", "0", "localityIDs", "1"])
        }
        XCTAssertThrowsError(try LocalityMap(
            descent: descent, population: validPopulation, eligibleIDs: ["a"], blocks: [["a"]], ordering: ordering,
            inclusions: [("a", "structural")], populationDraw: { trace.append($0.id); return 0 }
        )) {
            XCTAssertEqual(($0 as? GenerationError)?.path, ["placement", "inclusions", "0", "second"])
        }
        let invalidPopulation = validPopulation + [child("bad", "p", .fixed(.init(1, 0)))]
        XCTAssertThrowsError(try LocalityMap(
            descent: descent, population: invalidPopulation, eligibleIDs: ["a"], blocks: [["a"]],
            ordering: ordering, populationDraw: { trace.append($0.id); return 0 }
        )) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.code, "invalidShare")
            XCTAssertEqual(error?.operation, "allocateSpeakerShares")
            XCTAssertEqual(error?.path, ["nodes", "3", "share", "denominator"])
        }
        XCTAssertEqual(trace, [])

        XCTAssertThrowsError(try LocalityMap(
            descent: descent, population: validPopulation, eligibleIDs: ["a"], blocks: [["a"]], ordering: ordering
        ) { request in
            trace.append("population/\(request.id)")
            throw ProbeError.population
        }) {
            XCTAssertEqual($0 as? ProbeError, .population)
        }
        XCTAssertEqual(trace, ["population/a"])

        XCTAssertThrowsError(try LocalityMap(
            descent: descent, population: validPopulation, eligibleIDs: ["a"], blocks: [["a"]],
            ordering: .ranked { id in
                trace.append("placement/\(id)")
                throw ProbeError.placement
            }
        ) { request in
            trace.append("population/\(request.id)")
            return 0
        }) {
            XCTAssertEqual($0 as? ProbeError, .placement)
        }
        XCTAssertEqual(trace, ["population/a", "population/a", "placement/a"])
    }

    func testUnlistedPopulationSiblingsStillContributeToTheDenominator() throws {
        let descent = try OrderedBranchForest(nodes: [
            .init(id: "a", rootID: "a", childIDs: ["descent-only"]),
            .init(id: "descent-only", parentID: "a", rootID: "a")
        ])
        let population = [child("a", "population-only", .weighted(2)),
                          child("other-speakers", "population-only", .automatic), root("population-only")]
        var trace: [PopulationTrial.RankRequest] = []
        let map = try LocalityMap(
            descent: descent, population: population, eligibleIDs: ["a"], blocks: [], ordering: .exact
        ) {
            trace.append($0)
            return 2
        }
        XCTAssertEqual(trace, [.init(bound: 4, id: "other-speakers")])
        let first = try XCTUnwrap(map.localities.first)
        XCTAssertEqual(map.localities.map(\.id), ["a"])
        XCTAssertNil(first.descentParentID)
        XCTAssertEqual(first.descentRootID, "a")
        XCTAssertEqual(first.population.shares.populationRootID, "population-only")
        XCTAssertEqual(first.population.shares.shareOfParent, .init(2, 5))
        XCTAssertEqual(first.population.shares.shareOfRoot, .init(2, 5))
        XCTAssertEqual(first.placement, .unplaced)
        XCTAssertEqual(first.neighbours, [:])

        let empty = try LocalityMap(
            descent: descent, population: [root("a")], eligibleIDs: [], blocks: [[]], ordering: .exact,
            populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        XCTAssertEqual(empty.localities, [])
        XCTAssertEqual(empty.blocks, [[]])
        XCTAssertEqual(empty.pairs, [])
    }
}

private extension T02LocalityMapTests {
    enum ProbeError: Error, Equatable {
        case placement
        case population
        case unexpectedRank
    }

    typealias Tree = ExpandedTreeExamples

    func byID(_ map: LocalityMap) -> [String: LocalityMap.Locality] {
        Dictionary(uniqueKeysWithValues: map.localities.map { ($0.id, $0) })
    }

    func child(_ id: String, _ parentID: String, _ request: PopulationTrial.Request) -> PopulationTrial.Node {
        .init(id: id, placement: .child(parentID: parentID, request: request))
    }

    func g05Descent() throws -> OrderedBranchForest {
        let children = Tree.nodes.reduce(into: [String: [String]]()) { groups, node in
            if let parent = node.parentID { groups[parent, default: []].append(node.id) }
        }
        let nodes = try Tree.nodes.reversed().map { node -> OrderedBranchForest.Node in
            let ancestry = try XCTUnwrap(Tree.expectedMembership[node.id])
            return .init(id: node.id, parentID: node.parentID, rootID: ancestry.ancestors.last ?? node.id, childIDs: children[node.id, default: []])
        }
        return try OrderedBranchForest(nodes: nodes)
    }

    func g05Population(edited: Bool) -> [PopulationTrial.Node] {
        let roots: Set<String> = ["luma", "sola", "tari"]
        let changes: [String: PopulationTrial.Request] = [
            "luma-meadow": .fixed(.init(1, 2)), "luma-ridge": .fixed(.init(7, 20)), "luma-lake": .fixed(.init(3, 20)),
            "luma-meadow-ford": .fixed(.init(2, 5)), "luma-meadow-plain": .weighted(1), "luma-meadow-bend": .automatic
        ]
        return Tree.nodes.compactMap { node in
            if roots.contains(node.id) { return root(node.id) }
            guard let share = Tree.shares[node.id], let parent = node.parentID else { return nil }
            let request = (edited ? changes[node.id] : nil) ?? .fixed(.init(share.numerator, share.denominator))
            return child(node.id, parent, request)
        } + [root("other-population")]
    }

    func root(_ id: String) -> PopulationTrial.Node {
        .init(id: id, placement: .root)
    }
}
