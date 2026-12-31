import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02SubdivisionMapTests: XCTestCase {
    func testAutomaticBindingsKeepSkippedOpportunityAndAuthoredOrder() throws {
        let plan = try automatic([7, 0, 0, 7])
        let terminals = [
            Terminal(id: "extra", position: 0, slot: .extra(1)),
            Terminal(id: "second", position: 1, slot: .initial),
            Terminal(id: "first", position: 0, slot: .initial)
        ]
        let scopes = [Scope(id: "scope", plan: plan, terminals: terminals)]
        let result = try simpleMap(scopes, ids: ["first", "extra", "second"])
        XCTAssertEqual(plan.units, [.init(slot: .initial, terminalCount: 2), .init(slot: .extra(1), terminalCount: 1)])
        XCTAssertEqual(result.scopes, scopes)
        XCTAssertEqual(result.map.localities.map(\.id), ["extra", "second", "first"])
        XCTAssertEqual(result.map.localities.map(\.placement), [.unplaced, .unplaced, .unplaced])
    }

    func testExpandedIsolateHasTwoDialectsAndAnIndependentNeighbour() throws {
        let descent = try g05Descent()
        let population = g05Population()
        let luma = try authored([("meadow", 3), ("ridge", 2), ("lake", 1)])
        let sola = try authored([("coast", 2)])
        let unsplit = try automatic([7, 7, 7])
        let scopes = [
            Scope(id: "sola", plan: sola, terminals: [
                terminal("sola-inlet", "coast", 0), terminal("sola-shore", "coast", 1)
            ]),
            Scope(id: "luma", plan: luma, terminals: [
                terminal("luma-meadow-ford", "meadow", 0), terminal("luma-meadow-plain", "meadow", 1),
                terminal("luma-meadow-bend", "meadow", 2), terminal("luma-ridge-ford", "ridge", 0),
                terminal("luma-ridge-pass", "ridge", 1), terminal("luma-lake-quay", "lake", 0)
            ]),
            reused("tari", unsplit),
            reused("isolate", unsplit)
        ]
        let blocks = [["sola-inlet"], ["luma-meadow-ford", "luma-meadow-bend"], ["isolate"]]
        let includes: [LocalityPlacement.Pair] = Tree.neighbours.map { ($0.first, $0.second) }
        let result = try SubdivisionMap(
            scopes: scopes, descent: descent, population: population,
            blocks: blocks, ordering: .exact, inclusions: includes, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
        let rows = byID(result.map)
        XCTAssertEqual(result.scopes, scopes)
        XCTAssertEqual(result.map.localities.map(\.id), scopes.flatMap { $0.terminals.map(\.id) })
        XCTAssertEqual(rows["sola-inlet"]?.descentRootID, "sola")
        XCTAssertEqual(rows["sola-shore"]?.descentParentID, "sola")
        XCTAssertEqual(rows["sola-shore"]?.placement, .unplaced)
        XCTAssertEqual(rows["sola-shore"]?.population.shares.shareOfRoot, .init(1, 2))
        XCTAssertEqual(rows["sola-inlet"]?.population.shares.populationRootID, "sola")
        XCTAssertEqual(rows["luma-meadow-ford"]?.descentRootID, "aven")
        XCTAssertEqual(rows["luma-meadow-ford"]?.population.shares.populationRootID, "luma")
        XCTAssertEqual(rows["sola-inlet"]?.neighbours["luma-meadow-ford"], [.explicitlyIncluded])
        XCTAssertEqual(rows["luma-ridge-ford"]?.neighbours["luma-meadow-bend"], [.explicitlyIncluded])
        XCTAssertEqual(rows["tari"]?.descentRootID, "aven")
        XCTAssertNil(rows["isolate"]?.descentParentID)
        XCTAssertEqual(rows["isolate"]?.descentRootID, "isolate")
        XCTAssertEqual(rows["isolate"]?.population.shares.shareOfRoot, .init(1, 1))
        XCTAssertEqual(rows["isolate"]?.placement, .placed(blockIndex: 2, localityIndex: 0))
        XCTAssertEqual(rows["isolate"]?.neighbours, [:])
    }

    func testGermanSubdivisionUsesThePopulationDenominatorAndSuppliedGeography() throws {
        let before = try germanMap(expanded: false)
        let after = try germanMap(expanded: true)
        let beforeRows = byID(before.map)
        let rows = byID(after.map)
        XCTAssertEqual(rows["low"]?.descentParentID, "north-sea")
        XCTAssertEqual(rows["central"]?.descentParentID, "high")
        XCTAssertEqual(rows["upper-west"]?.descentParentID, "upper")
        XCTAssertEqual(rows["upper-west"]?.descentRootID, "west-germanic")
        XCTAssertEqual(rows["upper-west"]?.population.shares.populationRootID, "german")
        XCTAssertEqual(beforeRows["upper-west"]?.population.shares.shareOfRoot, .init(3, 10))
        XCTAssertEqual(rows["upper-west"]?.population.shares.shareOfParent, .init(3, 5))
        XCTAssertEqual(rows["upper-west"]?.population.shares.shareOfRoot, .init(9, 50))
        XCTAssertEqual(rows["upper-east"]?.population.shares.shareOfRoot, .init(3, 25))
        XCTAssertEqual(rows["low"]?.population.shares.shareOfRoot, .init(3, 10))
        XCTAssertEqual(rows["central"]?.population.shares.shareOfRoot, .init(2, 5))
        XCTAssertEqual(rows["frisian"]?.population.shares.populationRootID, "frisian")
        XCTAssertEqual(rows["low-franconian"]?.population.shares.populationRootID, "low-franconian")
        XCTAssertEqual(rows["frisian"]?.neighbours, ["low": [.explicitlyIncluded]])
        XCTAssertEqual(rows["low-franconian"]?.neighbours, ["upper-east": [.explicitlyIncluded]])
        XCTAssertEqual(rows["low"], beforeRows["low"])

        let changes = LocalityMapChanges(previous: before.map, proposed: after.map)
        XCTAssertEqual(changes.localities.map(\.id), ["low-franconian", "upper-east", "upper-west"])
        XCTAssertEqual(changes.pairs.count, 3)
        XCTAssertTrue(changes.pairs.contains {
            $0.first == "low-franconian" && $0.second == "upper-west" &&
                $0.previousReasons == [.explicitlyIncluded] && $0.proposedReasons == nil
        })
        XCTAssertTrue(changes.pairs.contains {
            $0.first == "low-franconian" && $0.second == "upper-east" &&
                $0.previousReasons == nil && $0.proposedReasons == [.explicitlyIncluded]
        })
        XCTAssertNil(changes.presentationOrder)
    }

    func testInvalidCoordinatesAndMissingForestNodesUseAuthoredPaths() throws {
        let plan = try authored([("alpha", 2), ("beta", 1)])
        let valid = [terminal("one", "alpha", 0), terminal("two", "alpha", 1), terminal("three", "beta", 0)]
        let cases: [([Terminal], String, [String])] = [
            ([terminal("two", "absent", 1)], "unknownSubdivisionMapSlot", ["terminals", "0", "slot"]),
            ([terminal("two", "alpha", -1)], "invalidSubdivisionMapPosition", ["terminals", "0", "position"]),
            ([terminal("two", "alpha", 2)], "invalidSubdivisionMapPosition", ["terminals", "0", "position"]),
            ([valid[1], terminal("one", "alpha", 1)], "duplicateSubdivisionMapPosition", ["terminals", "1", "position"]),
            ([valid[1], terminal("two", "beta", 0)], "duplicateSubdivisionMapTerminalID", ["terminals", "1", "id"]),
            ([terminal(" ", "alpha", 0)], "invalidSubdivisionMapTerminalID", ["terminals", "0", "id"]),
            ([terminal("unknown", "alpha", 0)], "missingSubdivisionMapDescent", ["terminals", "0", "id"]),
            ([terminal("no-population", "alpha", 0)], "missingSubdivisionMapPopulation", ["terminals", "0", "id"]),
            ([valid[2], valid[1]], "missingSubdivisionMapPosition", ["plan", "units", "0", "terminals", "0"]),
            ([valid[1], valid[0]], "missingSubdivisionMapPosition", ["plan", "units", "1", "terminals", "0"])
        ]
        try cases.forEach { terminals, code, path in
            try checkFailure(
                [Scope(id: "scope", plan: plan, terminals: terminals)], code: code, path: ["scopes", "0"] + path
            )
        }
    }

    func testMalformedPlansAndLargeMissingPositionsStopBeforeDrawing() throws {
        let maximum = Int.max
        let cases: [(DialectSubdivision.Plan, [Terminal], String, [String])] = [
            (.init(terminalVarietyCount: 0, units: []), [], "emptySubdivisionMapPlan", ["units"]),
            (.init(terminalVarietyCount: 0, units: [.init(slot: .authored("a"), terminalCount: 0)]), [],
             "invalidSubdivisionMapTerminalCount", ["units", "0", "terminalCount"]),
            (.init(terminalVarietyCount: 1, units: [.init(slot: .extra(1), terminalCount: 1)]), [],
             "invalidSubdivisionMapSlot", ["units", "0", "slot"]),
            (.init(terminalVarietyCount: 2, units: [.init(slot: .initial, terminalCount: 1), .init(slot: .initial, terminalCount: 1)]),
             [], "duplicateSubdivisionMapSlot", ["units", "1", "slot"]),
            (.init(terminalVarietyCount: 2, units: [.init(slot: .authored("a"), terminalCount: 1)]), [],
             "inconsistentSubdivisionMapCount", ["terminalVarietyCount"]),
            (.init(terminalVarietyCount: maximum, units: [
                .init(slot: .authored("a"), terminalCount: maximum), .init(slot: .authored("b"), terminalCount: 1)
            ]), [], "subdivisionMapCountOverflow", ["units", "1", "terminalCount"]),
            (.init(terminalVarietyCount: maximum, units: [.init(slot: .authored("a"), terminalCount: maximum)]),
             [terminal("one", "a", maximum - 1)], "missingSubdivisionMapPosition", ["units", "0", "terminals", "0"])
        ]
        try cases.forEach { plan, terminals, code, path in
            try checkFailure(
                [Scope(id: "scope", plan: plan, terminals: terminals)], code: code, path: ["scopes", "0", "plan"] + path
            )
        }
    }

    func testScopeIDsAreReservedAndOnlyUnsplitAutomaticPlansReuseThem() throws {
        let auto = try automatic([7, 7, 7])
        let exact = try authored([("unit", 1)])
        let first = Scope(id: "first", plan: exact, terminals: [terminal("one", "unit", 0)])
        let second = Scope(id: "second", plan: exact, terminals: [terminal("two", "unit", 0)])
        let valid = try simpleMap([first, second, reused("three", auto)], ids: ["one", "two", "three"])
        XCTAssertEqual(valid.map.localities.map(\.id), ["one", "two", "three"])
        XCTAssertTrue(valid.scopes[2].plan.reusesExistingVariety)
        XCTAssertFalse(valid.scopes[0].plan.reusesExistingVariety)

        try checkFailure([], code: "emptySubdivisionMapScopes", path: ["scopes"])
        try checkFailure([Scope(id: " ", plan: exact, terminals: [])],
                         code: "invalidSubdivisionMapScopeID", path: ["scopes", "0", "id"])
        try checkFailure([first, first], code: "duplicateSubdivisionMapScopeID", path: ["scopes", "1", "id"])
        try checkFailure([Scope(id: "first", plan: auto, terminals: [.init(id: "one", position: 0, slot: .initial)])],
                         code: "expectedSubdivisionMapReuse", path: ["scopes", "0", "terminals", "0", "id"])
        try checkFailure([Scope(id: "one", plan: exact, terminals: [terminal("one", "unit", 0)])],
                         code: "reservedSubdivisionMapScopeID", path: ["scopes", "0", "terminals", "0", "id"])
        try checkFailure([Scope(id: "first", plan: exact, terminals: [terminal("second", "unit", 0)]), second],
                         code: "reservedSubdivisionMapScopeID", path: ["scopes", "0", "terminals", "0", "id"])
        try checkFailure([first, Scope(id: "second", plan: exact, terminals: [terminal("one", "unit", 0)])],
                         code: "duplicateSubdivisionMapTerminalID", path: ["scopes", "1", "terminals", "0", "id"])
    }
}

private extension T02SubdivisionMapTests {
    enum ProbeError: Error {
        case unexpectedRank
    }

    typealias Scope = SubdivisionMap.Scope
    typealias Terminal = SubdivisionMap.Terminal
    typealias Tree = ExpandedTreeExamples

    func authored(_ specs: [(String, Int)]) throws -> DialectSubdivision.Plan {
        try DialectSubdivision.plan(
            population: .small, geography: .compact,
            layout: .explicit(specs.map { .init(id: $0.0, terminalCount: .exact($0.1)) }), capacity: 16
        ) { _ in throw ProbeError.unexpectedRank }
    }

    func automatic(_ ranks: [UInt64]) throws -> DialectSubdivision.Plan {
        var index = 0
        let plan = try DialectSubdivision.plan(population: .small, geography: .compact, layout: .automatic, capacity: 6) { request in
            XCTAssertEqual(request.bound, 8)
            guard ranks.indices.contains(index) else { throw ProbeError.unexpectedRank }
            defer { index += 1 }
            return ranks[index]
        }
        XCTAssertEqual(index, ranks.count)
        return plan
    }

    func byID(_ map: LocalityMap) -> [String: LocalityMap.Locality] {
        Dictionary(uniqueKeysWithValues: map.localities.map { ($0.id, $0) })
    }

    func checkFailure(_ scopes: [Scope], code: String, path: [String]) throws {
        let descent = try OrderedBranchForest(nodes: ["one", "two", "three", "no-population"].map { .init(id: $0, rootID: $0) })
        let population: [PopulationTrial.Node] = ["one", "two", "three", "parent"].map(root)
            + [.init(id: "automatic", placement: .child(parentID: "parent", request: .automatic))]
        var reads: [String] = []
        XCTAssertThrowsError(try SubdivisionMap(
            scopes: scopes, descent: descent, population: population, blocks: [["one"]],
            ordering: .ranked { id in reads.append(id); return 0 },
            populationDraw: { request in reads.append(request.id); return 0 }
        )) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.category, .input)
            XCTAssertEqual(error?.code, code)
            XCTAssertEqual(error?.operation, "joinSubdivisionMap")
            XCTAssertEqual(error?.path, path)
        }
        XCTAssertTrue(reads.isEmpty)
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
        return try OrderedBranchForest(nodes: nodes + [.init(id: "isolate", rootID: "isolate")])
    }

    func g05Population() -> [PopulationTrial.Node] {
        let roots: Set<String> = ["luma", "sola", "tari"]
        return Tree.nodes.compactMap { node in
            if roots.contains(node.id) { return root(node.id) }
            guard let share = Tree.shares[node.id], let parent = node.parentID else { return nil }
            return .init(id: node.id, placement: .child(parentID: parent, request: .fixed(.init(share.numerator, share.denominator))))
        } + [root("isolate")]
    }

    func germanMap(expanded: Bool) throws -> SubdivisionMap {
        let west = "west-germanic"
        var branches: [OrderedBranchForest.Node] = [
            .init(id: west, rootID: west, childIDs: ["north-sea", "low-franconian", "high"]),
            .init(id: "north-sea", parentID: west, rootID: west, childIDs: ["frisian", "low"]),
            .init(id: "high", parentID: west, rootID: west, childIDs: ["upper", "central"]),
            .init(id: "low-franconian", parentID: west, rootID: west),
            .init(id: "frisian", parentID: "north-sea", rootID: west),
            .init(id: "low", parentID: "north-sea", rootID: west),
            .init(id: "upper", parentID: "high", rootID: west, childIDs: expanded ? ["upper-west", "upper-east"] : ["upper-west"]),
            .init(id: "central", parentID: "high", rootID: west),
            .init(id: "upper-west", parentID: "upper", rootID: west)
        ]
        var population: [PopulationTrial.Node] = [
            root("german"), root("frisian"), root("low-franconian"),
            .init(id: "central", placement: .child(parentID: "german", request: .automatic)),
            .init(id: "low", placement: .child(parentID: "german", request: .fixed(.init(3, 10)))),
            .init(id: "upper-population", placement: .child(parentID: "german", request: .fixed(.init(3, 10)))),
            .init(id: "upper-west", placement: .child(parentID: "upper-population", request: .weighted(3)))
        ]
        var terminals = [terminal("central", "central", 0), terminal("low", "low", 0), terminal("upper-west", "upper", 0)]
        if expanded {
            branches.append(.init(id: "upper-east", parentID: "upper", rootID: west))
            population.append(.init(id: "upper-east", placement: .child(parentID: "upper-population", request: .weighted(2))))
            terminals.append(terminal("upper-east", "upper", 1))
        }

        let plan = try authored([("low", 1), ("central", 1), ("upper", expanded ? 2 : 1)])
        let unsplit = try automatic([7, 7, 7])
        let scopes = [
            Scope(id: "german", plan: plan, terminals: terminals),
            reused("frisian", unsplit), reused("low-franconian", unsplit)
        ]
        let blocks = [["low", "central"], ["frisian"], expanded ? ["upper-west", "upper-east"] : ["upper-west"], ["low-franconian"]]
        let rank: [String: UInt64] = ["low": 1, "central": 2, "frisian": 0, "upper-west": 3, "upper-east": 4, "low-franconian": 0]
        var trace: [String] = []
        let result = try SubdivisionMap(
            scopes: scopes, descent: OrderedBranchForest(nodes: Array(branches.reversed())), population: population,
            blocks: blocks, ordering: .ranked { id in
                trace.append("placement/\(id)")
                return try XCTUnwrap(rank[id])
            },
            inclusions: [("frisian", "low"), ("low-franconian", expanded ? "upper-east" : "upper-west")]
        ) { request in
            trace.append("population/\(request.id)")
            XCTAssertEqual(request.bound, 4)
            return 1
        }
        XCTAssertEqual(trace, ["population/central"] + blocks.flatMap { $0 }.map { "placement/\($0)" })
        XCTAssertEqual(result.map.localities.map(\.id), scopes.flatMap { $0.terminals.map(\.id) })
        return result
    }

    func reused(_ id: String, _ plan: DialectSubdivision.Plan) -> Scope {
        .init(id: id, plan: plan, terminals: [.init(id: id, position: 0, slot: .initial)])
    }

    func root(_ id: String) -> PopulationTrial.Node {
        .init(id: id, placement: .root)
    }

    func simpleMap(_ scopes: [Scope], ids: [String]) throws -> SubdivisionMap {
        try SubdivisionMap(
            scopes: scopes, descent: OrderedBranchForest(nodes: ids.map { .init(id: $0, rootID: $0) }),
            population: ids.map(root), blocks: [], ordering: .exact, populationDraw: { _ in throw ProbeError.unexpectedRank }
        )
    }

    func terminal(_ id: String, _ slot: String, _ position: Int) -> Terminal {
        .init(id: id, position: position, slot: .authored(slot))
    }
}
