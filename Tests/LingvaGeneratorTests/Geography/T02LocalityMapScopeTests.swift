@testable import LingvaGenerator
import XCTest

final class T02LocalityMapScopeTests: XCTestCase {
    func testAddedAndMissingScopedLocalitiesKeepTheOutsideEndpoint() throws {
        let ids = ["old", "new", "outside"]
        let previous = try simpleMap(ids, eligible: ["old", "outside"], inclusions: [("old", "outside")])
        let proposed = try simpleMap(ids, eligible: ["outside", "new"], inclusions: [("outside", "new")])
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: ["old", "new"])
        XCTAssertEqual(report.insideLocalityChanges.map(\.id), ["new", "old"])
        guard case .added(let added) = report.insideLocalityChanges.first,
              case .missing(let missing) = report.insideLocalityChanges.last else {
            return XCTFail("Expected one scoped addition and one scoped removal")
        }
        XCTAssertEqual(added.id, "new")
        XCTAssertEqual(missing.id, "old")
        XCTAssertEqual(report.outsideIncidentIDs, ["outside"])
        XCTAssertEqual(report.incidentOnlyLocalityChanges.map(\.id), ["outside"])
        XCTAssertEqual(report.crossingPairChanges, [
            pair("new", "outside", before: nil, after: [.explicitlyIncluded]),
            pair("old", "outside", before: [.explicitlyIncluded], after: nil)
        ])
        XCTAssertNil(report.outsidePresentationOrder)
        XCTAssertFalse(report.hasUnrelatedChanges)
    }

    func testBlockShiftsAreOutsideEvidenceEvenIfOutsideOrderIsStable() throws {
        let ids = ["x", "a", "y"]
        let previous = try simpleMap(ids, eligible: ids, blocks: [["a", "x", "y"]])
        let proposed = try simpleMap(ids, eligible: ["a", "x", "y"], blocks: [["x", "y", "a"]])
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: ["a"])

        XCTAssertEqual(report.outsideIncidentIDs, ["x", "y"])
        XCTAssertTrue(report.incidentOnlyLocalityChanges.isEmpty)
        XCTAssertEqual(report.unrelatedLocalityChanges.map(\.id), ["x", "y"])
        report.unrelatedLocalityChanges.forEach { change in
            guard case .changed(_, _, let fields) = change else { return XCTFail("Expected a retained outside row") }
            XCTAssertEqual(fields, [.placement, .adjacency])
        }
        XCTAssertEqual(report.crossingPairChanges, [
            pair("a", "x", before: [.consecutive], after: nil),
            pair("a", "y", before: nil, after: [.consecutive])
        ])
        XCTAssertTrue(report.outsidePairChanges.isEmpty)
        XCTAssertNil(report.outsidePresentationOrder)
        XCTAssertTrue(report.hasUnrelatedChanges)
    }

    func testDenominatorChangeAndIncidentPairRemainSeparate() throws {
        let descent = try OrderedBranchForest(nodes: ["a", "x"].map { .init(id: $0, rootID: $0) })
        let previous = try LocalityMap(
            descent: descent, population: [root("a"), root("old"), child("x", of: "old")], eligibleIDs: ["a", "x"],
            blocks: [], ordering: .exact, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        let proposed = try LocalityMap(
            descent: descent, population: [root("a"), root("new"), child("x", of: "new")], eligibleIDs: ["a", "x"],
            blocks: [], ordering: .exact, inclusions: [("x", "a")], populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: ["a"])
        XCTAssertEqual(report.outsideIncidentIDs, ["x"])
        XCTAssertEqual(report.unrelatedLocalityChanges.map(\.id), ["x"])
        XCTAssertTrue(report.incidentOnlyLocalityChanges.isEmpty)
        guard case .changed(let old, let new, let fields) = report.unrelatedLocalityChanges.first else {
            return XCTFail("Expected a retained outside row")
        }
        XCTAssertEqual(fields, [.adjacency, .populationRoot])
        XCTAssertEqual(old.population.shares.shareOfParent, new.population.shares.shareOfParent)
        XCTAssertEqual(old.population.shares.shareOfRoot, new.population.shares.shareOfRoot)
        XCTAssertEqual(old.population.shares.populationRootID, "old")
        XCTAssertEqual(new.population.shares.populationRootID, "new")
        XCTAssertEqual(report.crossingPairChanges, [pair("a", "x", before: nil, after: [.explicitlyIncluded])])
        XCTAssertTrue(report.hasUnrelatedChanges)
    }

    func testEmptyScopeReportsEveryChangeAsOutside() throws {
        let ids = ["a", "b", "c"]
        let previous = try simpleMap(ids, eligible: ["a", "b", "c"])
        let proposed = try simpleMap(ids, eligible: ["b", "a"], inclusions: [("a", "b")])
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: [])
        XCTAssertTrue(report.insideLocalityChanges.isEmpty)
        XCTAssertTrue(report.insidePairChanges.isEmpty)
        XCTAssertTrue(report.crossingPairChanges.isEmpty)
        XCTAssertTrue(report.incidentOnlyLocalityChanges.isEmpty)
        XCTAssertTrue(report.outsideIncidentIDs.isEmpty)
        XCTAssertEqual(report.unrelatedLocalityChanges.map(\.id), ["a", "b", "c"])
        XCTAssertEqual(report.outsidePairChanges, [pair("a", "b", before: nil, after: [.explicitlyIncluded])])
        XCTAssertEqual(report.outsidePresentationOrder, .init(previous: ["a", "b"], proposed: ["b", "a"]))
        XCTAssertTrue(report.hasUnrelatedChanges)

        let noOp = try LocalityMapScope(previous: previous, proposed: previous, affectedIDs: [])
        XCTAssertFalse(noOp.hasUnrelatedChanges)
        XCTAssertNil(noOp.outsidePresentationOrder)
    }

    func testLargeSparseCrossingStarKeepsAllIncidentOnlyRows() throws {
        let ids = (0..<8_192).map { "locality-\($0)" }
        let hub = ids[0]
        let previous = try simpleMap(ids, eligible: ids)
        let proposed = try simpleMap(ids, eligible: ids, inclusions: ids.dropFirst().map { ($0, hub) })
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: [hub])

        XCTAssertEqual(report.crossingPairChanges.count, ids.count - 1)
        XCTAssertEqual(report.outsideIncidentIDs, ids.dropFirst().sorted())
        XCTAssertEqual(report.incidentOnlyLocalityChanges.map(\.id), ids.dropFirst().sorted())
        XCTAssertEqual(report.insideLocalityChanges.map(\.id), [hub])
        XCTAssertFalse(report.hasUnrelatedChanges)
    }

    func testMixedOutsideAdjacencyFlagsRowsButOutsideReasonOnlyDoesNot() throws {
        let ids = ["a", "b", "x", "y", "z"]
        let previous = try simpleMap(
            ids, eligible: ids, blocks: [["x", "y"]],
            inclusions: [("a", "x"), ("a", "z"), ("x", "y")]
        )
        let proposed = try simpleMap(
            ids, eligible: ids, blocks: [["x", "y"]],
            inclusions: [("b", "x"), ("b", "z"), ("y", "z")]
        )
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: ["a", "b"])

        XCTAssertEqual(report.outsideIncidentIDs, ["x", "z"])
        XCTAssertEqual(report.incidentOnlyLocalityChanges.map(\.id), ["x"])
        XCTAssertEqual(report.unrelatedLocalityChanges.map(\.id), ["y", "z"])
        XCTAssertEqual(report.outsidePairChanges, [
            pair("x", "y", before: [.consecutive, .explicitlyIncluded], after: [.consecutive]),
            pair("y", "z", before: nil, after: [.explicitlyIncluded])
        ])
        XCTAssertEqual(report.crossingPairChanges, [
            pair("a", "x", before: [.explicitlyIncluded], after: nil),
            pair("a", "z", before: [.explicitlyIncluded], after: nil),
            pair("b", "x", before: nil, after: [.explicitlyIncluded]),
            pair("b", "z", before: nil, after: [.explicitlyIncluded])
        ])
        XCTAssertTrue(report.hasUnrelatedChanges)
    }

    func testOutsideRelativeOrderIsIndependentOfMovementsAcrossScope() throws {
        let ids = ["x", "a", "y", "b", "z"]
        let previous = try simpleMap(ids, eligible: ids)
        let movements = try simpleMap(ids, eligible: ["b", "x", "y", "z", "a"])
        let unchanged = try LocalityMapScope(previous: previous, proposed: movements, affectedIDs: ["a", "b"])
        XCTAssertNil(unchanged.outsidePresentationOrder)
        XCTAssertFalse(unchanged.hasUnrelatedChanges)

        let reordered = try simpleMap(ids, eligible: ["b", "y", "z", "a", "x"])
        let changed = try LocalityMapScope(previous: previous, proposed: reordered, affectedIDs: ["a", "b"])
        XCTAssertEqual(changed.outsidePresentationOrder, .init(previous: ["x", "y", "z"], proposed: ["y", "z", "x"]))
        XCTAssertTrue(changed.unrelatedLocalityChanges.isEmpty)
        XCTAssertTrue(changed.outsidePairChanges.isEmpty)
        XCTAssertTrue(changed.hasUnrelatedChanges)
    }

    func testPairBucketsIncludeReasonOnlyEndpointsWithoutAdjacencyRows() throws {
        let ids = ["a", "b", "x", "y", "z"]
        let blocks = [["a", "x"], ["y", "z"], ["b"]]
        let previous = try simpleMap(ids, eligible: ids, blocks: blocks, inclusions: [("y", "z")])
        let proposed = try simpleMap(ids, eligible: ids, blocks: blocks, inclusions: [("x", "a"), ("a", "b")])
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: ["a", "b"])

        XCTAssertEqual(report.insidePairChanges, [pair("a", "b", before: nil, after: [.explicitlyIncluded])])
        XCTAssertEqual(report.crossingPairChanges, [pair("a", "x", before: [.consecutive], after: [.consecutive, .explicitlyIncluded])])
        XCTAssertEqual(report.outsidePairChanges, [pair("y", "z", before: [.consecutive, .explicitlyIncluded], after: [.consecutive])])
        XCTAssertEqual(report.outsideIncidentIDs, ["x"])
        XCTAssertEqual(report.insideLocalityChanges.map(\.id), ["a", "b"])
        XCTAssertTrue(report.incidentOnlyLocalityChanges.isEmpty)
        XCTAssertTrue(report.unrelatedLocalityChanges.isEmpty)
        XCTAssertTrue(report.hasUnrelatedChanges)

        let crossingOnly = try simpleMap(ids, eligible: ids, blocks: blocks, inclusions: [("z", "y"), ("a", "x")])
        let incident = try LocalityMapScope(previous: previous, proposed: crossingOnly, affectedIDs: ["a"])
        XCTAssertEqual(incident.outsideIncidentIDs, ["x"])
        XCTAssertTrue(incident.incidentOnlyLocalityChanges.isEmpty)
        XCTAssertFalse(incident.hasUnrelatedChanges)
    }

    func testScopeUsesCanonicalIdentityAndRejectsAnIDOutsideBothMaps() throws {
        let ids = ["a", "é"]
        let previous = try simpleMap(ids, eligible: ids, blocks: [["a", "é"]])
        let proposed = try simpleMap(ids, eligible: ["a", "e\u{301}"], blocks: [["a", "é"]], inclusions: [("a", "é")])
        let report = try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: ["é"])
        XCTAssertEqual(report.insideLocalityChanges.map(\.id), ["e\u{301}"])
        XCTAssertEqual(report.outsideIncidentIDs, ["a"])
        XCTAssertEqual(report.crossingPairChanges.count, 1)
        XCTAssertFalse(report.hasUnrelatedChanges)

        XCTAssertThrowsError(try LocalityMapScope(previous: previous, proposed: proposed, affectedIDs: ["é", "unknown"])) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.category, .input)
            XCTAssertEqual(error?.code, "unknownMapScopeLocality")
            XCTAssertEqual(error?.operation, "inspectLocalityMapScope")
            XCTAssertEqual(error?.ownerID, "unknown")
            XCTAssertEqual(error?.path, ["affectedIDs", "unknown"])
        }
    }
}

private extension T02LocalityMapScopeTests {
    enum ProbeError: Error {
        case unexpectedRank
    }

    typealias Reason = RankedPlacement.Reason

    func child(_ id: String, of parent: String) -> PopulationTrial.Node {
        .init(id: id, placement: .child(parentID: parent, request: .weighted(1)))
    }

    func pair(_ first: String, _ second: String, before: Set<Reason>?, after: Set<Reason>?) -> LocalityMapChanges.PairChange {
        .init(first: first, previousReasons: before, proposedReasons: after, second: second)
    }

    func root(_ id: String) -> PopulationTrial.Node {
        .init(id: id, placement: .root)
    }

    func simpleMap(
        _ ids: [String], eligible: [String], blocks: [[String]] = [], inclusions: [LocalityPlacement.Pair] = []
    ) throws -> LocalityMap {
        let descent = try OrderedBranchForest(nodes: ids.map { .init(id: $0, rootID: $0) })
        return try LocalityMap(
            descent: descent, population: ids.map(root), eligibleIDs: eligible,
            blocks: blocks, ordering: .exact, inclusions: inclusions, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
    }
}
