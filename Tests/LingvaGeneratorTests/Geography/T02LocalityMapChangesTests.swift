import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02LocalityMapChangesTests: XCTestCase {
    func testAddedAndMissingIDsCarryWholeRowsAndPairPresence() throws {
        let ids = ["hold", "old", "new"]
        let previous = try simpleMap(ids: ids, eligible: ["hold", "old"], inclusions: [("old", "hold")])
        let proposed = try simpleMap(ids: ids, eligible: ["new", "hold"], inclusions: [("new", "hold")])
        let changes = LocalityMapChanges(previous: previous, proposed: proposed)
        XCTAssertEqual(changes.localities.map(\.id), ["hold", "new", "old"])
        try assertChanged(changes, "hold", fields: [.adjacency])
        guard case .added(let added) = changes.localities[1],
              case .missing(let missing) = changes.localities[2] else {
            return XCTFail("Expected distinct added and missing localities")
        }
        XCTAssertEqual(added, proposed.localities[0])
        XCTAssertEqual(missing, previous.localities[1])
        XCTAssertEqual(changes.pairs, [
            pair("hold", "new", previous: nil, proposed: [.explicitlyIncluded]),
            pair("hold", "old", previous: [.explicitlyIncluded], proposed: nil)
        ])
        XCTAssertNil(changes.presentationOrder)
    }

    func testCanonicalIDChangeRetainsTheBeforeAndAfterSpelling() throws {
        let prior = "é"
        let next = "e\u{301}"
        let ids = ["a", prior]
        let previous = try simpleMap(ids: ids, eligible: ["a", prior], blocks: [["a", prior]])
        let proposed = try simpleMap(
            ids: ids, eligible: ["a", next], blocks: [["a", prior]], inclusions: [(prior, "a")]
        )
        let changes = LocalityMapChanges(previous: previous, proposed: proposed)
        XCTAssertEqual(changes.localities.count, 1)
        let (old, new) = try assertChanged(changes, next, fields: [.spelling])
        XCTAssertEqual(Array(old.id.utf8), Array(prior.utf8))
        XCTAssertEqual(Array(new.id.utf8), Array(next.utf8))
        XCTAssertNil(changes.presentationOrder)
        XCTAssertEqual(changes.pairs, [pair("a", next, previous: [.consecutive], proposed: [.consecutive, .explicitlyIncluded])])
        XCTAssertEqual(Array(try XCTUnwrap(changes.pairs.first).second.utf8), Array(next.utf8))
    }

    func testExpandedFixtureNestedShareEditReportsBothFractions() throws {
        let descent = try g05Descent()
        let eligible = ["luma-ridge-pass", "tari", "luma-meadow-ford", "sola-inlet", "luma-ridge-ford",
                        "luma-meadow-plain", "luma-meadow-bend", "luma-lake-quay", "sola-shore"]
        let blocks = [["luma-meadow-bend", "luma-ridge-ford"], ["luma-meadow-ford"], ["sola-shore"], ["sola-inlet"]]
        let inclusions: [LocalityPlacement.Pair] = Tree.neighbours.map { ($0.first, $0.second) }
        let previous = try LocalityMap(
            descent: descent, population: g05Population(edited: false), eligibleIDs: eligible,
            blocks: blocks, ordering: .exact, inclusions: inclusions, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        let proposed = try LocalityMap(
            descent: descent, population: Array(g05Population(edited: true).reversed()), eligibleIDs: eligible,
            blocks: blocks, ordering: .exact, inclusions: inclusions
        ) { request in
            XCTAssertEqual(request, .init(bound: 4, id: "luma-meadow-bend"))
            return 1
        }
        let changes = LocalityMapChanges(previous: previous, proposed: proposed)
        XCTAssertEqual(changes.localities.map(\.id), [
            "luma-meadow-bend", "luma-meadow-ford", "luma-meadow-plain", "luma-ridge-ford", "luma-ridge-pass"
        ])
        let (prior, next) = try assertChanged(changes, "luma-meadow-ford", fields: [.directShare, .rootShare])
        XCTAssertEqual(prior.population.shares.shareOfParent, .init(1, 3))
        XCTAssertEqual(prior.population.shares.shareOfRoot, .init(11, 60))
        XCTAssertEqual(next.population.shares.shareOfParent, .init(2, 5))
        XCTAssertEqual(next.population.shares.shareOfRoot, .init(1, 5))
        let (ridgeBefore, ridgeAfter) = try assertChanged(changes, "luma-ridge-ford", fields: [.rootShare])
        XCTAssertEqual(ridgeBefore.population.shares.shareOfRoot, .init(9, 50))
        XCTAssertEqual(ridgeAfter.population.shares.shareOfRoot, .init(21, 100))
        let (_, bend) = try assertChanged(changes, "luma-meadow-bend", fields: [.directShare, .rootShare, .weight])
        XCTAssertEqual(bend.population.weight, 2)
        XCTAssertTrue(changes.pairs.isEmpty)
        XCTAssertNil(changes.presentationOrder)
    }

    func testLargeSparseStarReportsOnlyAffectedRowsAndPairs() throws {
        let ids = (0..<12_288).map { "locality-\($0)" }
        let hub = ids[0]
        let removed = try XCTUnwrap(ids.last)
        let addedReason = ids[1]
        let star: [LocalityPlacement.Pair] = ids.dropFirst().map { (hub, $0) }
        let previous = try simpleMap(ids: ids, eligible: ids, inclusions: star)
        let proposed = try simpleMap(
            ids: ids, eligible: Array(ids.reversed()), blocks: [[hub, addedReason]], inclusions: Array(star.dropLast())
        )
        let changes = LocalityMapChanges(previous: previous, proposed: proposed)
        XCTAssertEqual(changes.localities.map(\.id), [hub, addedReason, removed].sorted())
        try assertChanged(changes, hub, fields: [.placement, .adjacency])
        try assertChanged(changes, addedReason, fields: [.placement])
        try assertChanged(changes, removed, fields: [.adjacency])
        XCTAssertEqual(changes.pairs, [
            pair(hub, addedReason, previous: [.explicitlyIncluded], proposed: [.consecutive, .explicitlyIncluded]),
            pair(hub, removed, previous: [.explicitlyIncluded], proposed: nil)
        ])
        XCTAssertEqual(changes.presentationOrder?.previous, ids)
        XCTAssertEqual(changes.presentationOrder?.proposed, Array(ids.reversed()))
    }

    func testMovementOverridesAndExclusionReachAnOutsideIncidentEndpoint() throws {
        let ids = ["a", "b", "c", "d", "island"]
        let previous = try simpleMap(
            ids: ids, eligible: ids, blocks: [["a", "b", "d"], ["c"], [], ["island"]],
            inclusions: [("a", "b"), ("c", "a")]
        )
        let proposed = try simpleMap(
            ids: ids, eligible: ids, blocks: [["b", "d"], ["c"], ["a"]],
            inclusions: [("b", "a")], exclusions: [("d", "b")]
        )
        let changes = LocalityMapChanges(previous: previous, proposed: proposed)
        let (before, after) = try assertChanged(changes, "a", fields: [.placement, .adjacency])
        XCTAssertEqual(before.placement, .placed(blockIndex: 0, localityIndex: 0))
        XCTAssertEqual(after.placement, .placed(blockIndex: 2, localityIndex: 0))
        let (outsideBefore, outsideAfter) = try assertChanged(changes, "c", fields: [.adjacency])
        XCTAssertEqual(outsideBefore.placement, outsideAfter.placement)
        XCTAssertEqual(outsideBefore.neighbours, ["a": [.explicitlyIncluded]])
        XCTAssertTrue(outsideAfter.neighbours.isEmpty)
        let (islandBefore, islandAfter) = try assertChanged(changes, "island", fields: [.placement])
        XCTAssertEqual(islandBefore.placement, .placed(blockIndex: 3, localityIndex: 0))
        XCTAssertEqual(islandAfter.placement, .unplaced)
        XCTAssertEqual(islandBefore.neighbours, islandAfter.neighbours)
        XCTAssertEqual(changes.pairs, [
            pair("a", "b", previous: [.consecutive, .explicitlyIncluded], proposed: [.explicitlyIncluded]),
            pair("a", "c", previous: [.explicitlyIncluded], proposed: nil),
            pair("b", "d", previous: [.consecutive], proposed: nil)
        ])
    }

    func testPresentationOrderAndPairReasonsAreIndependentOfRowChanges() throws {
        let ids = ["a", "b", "c"]
        let previous = try simpleMap(
            ids: ids, eligible: ids, blocks: [["a", "b"]], inclusions: [("a", "c"), ("b", "c")]
        )
        let reordered = try simpleMap(
            ids: ids, eligible: ["c", "a", "b"], blocks: [["a", "b"], []], inclusions: [("c", "b"), ("c", "a")]
        )
        let orderOnly = LocalityMapChanges(previous: previous, proposed: reordered)
        XCTAssertTrue(orderOnly.localities.isEmpty)
        XCTAssertTrue(orderOnly.pairs.isEmpty)
        XCTAssertEqual(orderOnly.presentationOrder, .init(previous: ids, proposed: ["c", "a", "b"]))

        let reexplained = try simpleMap(
            ids: ids, eligible: ids, blocks: [["a", "b"]], inclusions: [("c", "b"), ("b", "a"), ("c", "a")]
        )
        let reasonOnly = LocalityMapChanges(previous: previous, proposed: reexplained)
        XCTAssertTrue(reasonOnly.localities.isEmpty)
        XCTAssertNil(reasonOnly.presentationOrder)
        XCTAssertEqual(reasonOnly.pairs, [
            pair("a", "b", previous: [.consecutive], proposed: [.consecutive, .explicitlyIncluded])
        ])
    }

    func testRootsAndWeightCanChangeWithTheSameExactFractions() throws {
        let previousDescent = try branch(root: "before", other: "after")
        let proposedDescent = try branch(root: "after", other: "before")
        let previous = try LocalityMap(
            descent: previousDescent, population: [root("old-denominator"), child("a", "old-denominator", .weighted(1)), root("b")],
            eligibleIDs: ["a", "b"], blocks: [], ordering: .exact, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        let proposed = try LocalityMap(
            descent: proposedDescent, population: [root("new-denominator"), child("a", "new-denominator", .weighted(4)), root("b")],
            eligibleIDs: ["a", "b"], blocks: [], ordering: .exact, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        let changes = LocalityMapChanges(previous: previous, proposed: proposed)
        let (old, new) = try assertChanged(changes, "a", fields: [.descentRoot, .populationRoot, .weight])
        XCTAssertEqual(old.descentParentID, "mid")
        XCTAssertEqual(new.descentParentID, "mid")
        XCTAssertEqual(old.descentRootID, "before")
        XCTAssertEqual(new.descentRootID, "after")
        XCTAssertEqual(old.population.shares.populationRootID, "old-denominator")
        XCTAssertEqual(new.population.shares.populationRootID, "new-denominator")
        XCTAssertEqual(old.population.shares.shareOfRoot, new.population.shares.shareOfRoot)
        XCTAssertEqual(old.population.shares.shareOfParent, new.population.shares.shareOfParent)
        XCTAssertEqual(old.population.weight, 1)
        XCTAssertEqual(new.population.weight, 4)
        try assertChanged(changes, "b", fields: [.descentParent, .descentRoot])
        XCTAssertTrue(changes.pairs.isEmpty)
    }
}

private extension T02LocalityMapChangesTests {
    enum ProbeError: Error {
        case unexpectedRank
    }

    typealias Reason = RankedPlacement.Reason
    typealias Tree = ExpandedTreeExamples

    @discardableResult
    func assertChanged(
        _ changes: LocalityMapChanges, _ id: String, fields: Set<LocalityMapChanges.Field>,
        file: StaticString = #filePath, line: UInt = #line
    ) throws -> (LocalityMap.Locality, LocalityMap.Locality) {
        let change = try XCTUnwrap(changes.localities.first { $0.id == id }, file: file, line: line)
        let result: (LocalityMap.Locality, LocalityMap.Locality, Set<LocalityMapChanges.Field>)?
        switch change {
        case .changed(let previous, let proposed, let fields): result = (previous, proposed, fields)
        default: result = nil
        }
        let (previous, proposed, actual) = try XCTUnwrap(result, file: file, line: line)
        XCTAssertEqual(actual, fields, file: file, line: line)
        return (previous, proposed)
    }

    func branch(root: String, other: String) throws -> OrderedBranchForest {
        try OrderedBranchForest(nodes: [
            .init(id: root, rootID: root, childIDs: ["mid", "b"]), .init(id: other, rootID: other),
            .init(id: "mid", parentID: root, rootID: root, childIDs: ["a"]),
            .init(id: "a", parentID: "mid", rootID: root), .init(id: "b", parentID: root, rootID: root)
        ])
    }

    func child(_ id: String, _ parentID: String, _ request: PopulationTrial.Request) -> PopulationTrial.Node {
        .init(id: id, placement: .child(parentID: parentID, request: request))
    }

    func g05Descent() throws -> OrderedBranchForest {
        let children = Tree.nodes.reduce(into: [String: [String]]()) { groups, node in
            if let parent = node.parentID { groups[parent, default: []].append(node.id) }
        }
        let nodes = try Tree.nodes.map { node -> OrderedBranchForest.Node in
            let ancestry = try XCTUnwrap(Tree.expectedMembership[node.id])
            return .init(id: node.id, parentID: node.parentID, rootID: ancestry.ancestors.last ?? node.id,
                         childIDs: children[node.id, default: []])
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
        }
    }

    func pair(_ first: String, _ second: String, previous: Set<Reason>?, proposed: Set<Reason>?) -> LocalityMapChanges.PairChange {
        .init(first: first, previousReasons: previous, proposedReasons: proposed, second: second)
    }

    func root(_ id: String) -> PopulationTrial.Node {
        .init(id: id, placement: .root)
    }

    func simpleMap(
        ids: [String], eligible: [String], blocks: [[String]] = [],
        inclusions: [LocalityPlacement.Pair] = [], exclusions: [LocalityPlacement.Pair] = []
    ) throws -> LocalityMap {
        let descent = try OrderedBranchForest(nodes: ids.map { .init(id: $0, rootID: $0) })
        return try LocalityMap(
            descent: descent, population: ids.map(root), eligibleIDs: eligible,
            blocks: blocks, ordering: .exact, inclusions: inclusions, exclusions: exclusions,
            populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
    }
}
