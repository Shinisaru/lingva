import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

@MainActor
final class T01ManualBranchExpansionTests: XCTestCase {
    func testAutomaticForestKeepsBindingsAndOrderWithInterleavedManualSiblings() async throws {
        let automatic = try await automaticForest()
        let family = try XCTUnwrap(automatic.roots.first { $0.kind == .family }).id.rawValue
        let isolate = try XCTUnwrap(automatic.roots.first { $0.kind == .isolate }).id.rawValue
        let bindings = automatic.nodes.compactMap { node -> Binding? in
            switch automatic.bindings.status(of: node.id) {
            case .bound(let route): .init(branchID: node.id, route: route)
            case .unbound, .unknown: nil
            }
        }
        let additions: [Addition] = [
            .init(id: "manual-unary", parentID: "manual-between", rootID: family),
            .init(id: "manual-left", parentID: "auto-L", rootID: family),
            .init(id: "manual-between", parentID: family, rootID: family, childIDs: ["manual-unary"])
        ]
        let orders: [ChildOrder] = [
            .init(parentID: family, childIDs: ["auto-L", "manual-between", "auto-R"]),
            .init(parentID: "auto-L", childIDs: ["auto-LL", "manual-left", "auto-LR"])
        ]
        let cases = [
            (automatic.nodes, bindings, additions, orders),
            (Array(automatic.nodes.reversed()), Array(bindings.reversed()), Array(additions.reversed()), Array(orders.reversed())),
            (automatic.nodes, Array(bindings.reversed()), Array(additions.reversed()), orders)
        ]
        try cases.forEach { nodes, suppliedBindings, suppliedAdditions, suppliedOrders in
            let result = try Expansion.preview(
                existingNodes: nodes, bindings: suppliedBindings, eligibleParentIDs: [family, "auto-L"],
                additions: suppliedAdditions, childOrders: suppliedOrders
            )
            let familyOrder = [family, "auto-L", "auto-LL", "manual-left", "auto-LR", "manual-between", "manual-unary", "auto-R"]
            let expected = [family, isolate].sorted().flatMap { $0 == family ? familyOrder : [isolate] }
            XCTAssertEqual(result.nodes.map(\.id), expected)
            XCTAssertEqual(result.forest.depthFirst, expected)
            XCTAssertEqual(result.forest.children(of: family), ["auto-L", "manual-between", "auto-R"])
            XCTAssertEqual(result.forest.children(of: "auto-L"), ["auto-LL", "manual-left", "auto-LR"])
            XCTAssertEqual(result.forest.ancestors(of: "manual-unary"), ["manual-between", family])
            XCTAssertEqual(result.forest.ancestors(of: "manual-left"), ["auto-L", family])
            XCTAssertEqual(result.addedIDs, ["manual-left", "manual-between", "manual-unary"])
            XCTAssertEqual(result.affectedParentIDs, [family, "auto-L"])
            automatic.nodes.forEach { node in
                XCTAssertEqual(result.forest.parent(of: node.id), node.parentID)
                XCTAssertEqual(result.forest.root(of: node.id), node.rootID)
                XCTAssertEqual(result.bindings.status(of: node.id), automatic.bindings.status(of: node.id))
            }
            bindings.forEach { XCTAssertEqual(result.bindings.branchID(at: $0.route), $0.branchID) }
            additions.forEach { XCTAssertEqual(result.bindings.status(of: $0.id), .unbound) }
        }
        XCTAssertEqual(automatic.forest.children(of: family), ["auto-L", "auto-R"])
        XCTAssertEqual(automatic.forest.children(of: "auto-L"), ["auto-LL", "auto-LR"])
        XCTAssertEqual(automatic.bindings.status(of: "manual-between"), .unknown)
    }

    func testBaselineGraphAndBindingMustBeValidBeforeTheDelta() {
        let broken = baseline.map { node in
            node.id == "root" ? Node(id: "root", rootID: "root", childIDs: ["z-old"]) : node
        }
        assertError("missingChild", owner: "root", path: ["nodes", "2", "childIDs"], operation: "validateOrderedBranchForest") {
            try expand(
                nodes: broken, additions: [.init(id: "new", parentID: "root", rootID: "root")],
                orders: [.init(parentID: "root", childIDs: ["z-old", "a-old", "new"])]
            )
        }

        let forged = Binding(branchID: "new", route: .init(path: [.right], rootID: "root"))
        assertError("missingRouteBranch", owner: "new", path: ["bindings", "1", "branchID"], operation: "validateBranchRouteBindings") {
            try expand(
                bindings: baselineBindings + [forged], additions: [.init(id: "new", parentID: "root", rootID: "root")],
                orders: [.init(parentID: "root", childIDs: ["z-old", "new", "a-old"])]
            )
        }
    }

    func testCanonicallyEquivalentExistingChildRetainsOriginalSpelling() throws {
        let original = "e\u{301}-old"
        let equivalent = "\u{e9}-old"
        XCTAssertEqual(original, equivalent)
        XCTAssertNotEqual(Array(original.utf8), Array(equivalent.utf8))
        let nodes: [Node] = [
            .init(id: original, parentID: "root", rootID: "root"),
            .init(id: "root", rootID: "root", childIDs: [original])
        ]
        let route = BranchRouteBindings.Route(path: [.left], rootID: "root")
        let result = try expand(
            nodes: nodes, bindings: [.init(branchID: original, route: route)],
            additions: [.init(id: "new", parentID: "root", rootID: "root")],
            orders: [.init(parentID: "root", childIDs: ["new", equivalent])]
        )
        let expected = ["new", original].map { Array($0.utf8) }
        let root = try XCTUnwrap(result.nodes.first { $0.id == "root" })
        let children = try XCTUnwrap(result.forest.children(of: "root"))
        XCTAssertEqual(root.childIDs.map { Array($0.utf8) }, expected)
        XCTAssertEqual(children.map { Array($0.utf8) }, expected)
        let bound = try XCTUnwrap(result.bindings.branchID(at: route))
        XCTAssertEqual(Array(bound.utf8), Array(original.utf8))
    }

    func testExistingSiblingDeletionsReordersAndMovesAreRefused() {
        [["a-old", "z-old"], ["z-old"]].forEach { changed in
            assertError("existingManualChildOrderChanged", owner: "root", path: ["childOrders", "0", "childIDs"]) {
                try expand(orders: [.init(parentID: "root", childIDs: changed)])
            }
        }
        assertError("foreignManualChild", owner: "root", path: ["childOrders", "0", "childIDs", "1"]) {
            try expand(orders: [.init(parentID: "root", childIDs: ["z-old", "elsewhere-child", "a-old"])])
        }
    }

    func testExpandedFixtureAddsAshBesideTariWithoutMovingExistingNodes() throws {
        let ash = Example.optionalExtinctBranch
        let existing = try Example.nodes.map { node in
            let expected = try XCTUnwrap(Example.expectedMembership[node.id])
            return Node(
                id: node.id, parentID: node.parentID, rootID: expected.ancestors.last ?? node.id,
                childIDs: Example.nodes.filter { $0.parentID == node.id }.map(\.id)
            )
        }
        let result = try Expansion.preview(
            existingNodes: Array(existing.reversed()), bindings: [], eligibleParentIDs: ["aven-east"],
            additions: [.init(id: ash.id, parentID: try XCTUnwrap(ash.parentID), rootID: "aven")],
            childOrders: [.init(parentID: "aven-east", childIDs: ["tari", ash.id])]
        )
        XCTAssertEqual(result.addedIDs, [ash.id])
        XCTAssertEqual(result.affectedParentIDs, ["aven-east"])
        XCTAssertEqual(result.forest.children(of: "aven-east"), ["tari", ash.id])
        XCTAssertEqual(result.forest.ancestors(of: ash.id), Example.expectedExtinctMembership.ancestors)
        XCTAssertEqual(result.forest.ancestors(of: "tari"), ["aven-east", "aven"])
        XCTAssertEqual(result.forest.children(of: "aven-pending"), [])
        XCTAssertEqual(result.forest.descendants(of: "sola"), ["sola-inlet", "sola-shore"])
        XCTAssertEqual(result.bindings.status(of: ash.id), .unbound)
        XCTAssertEqual(result.nodes.map(\.id), result.forest.depthFirst)
        existing.forEach { node in
            XCTAssertEqual(result.forest.parent(of: node.id), node.parentID)
            XCTAssertEqual(result.forest.ancestors(of: node.id), Example.expectedMembership[node.id]?.ancestors)
        }
    }

    func testIdentifierValidationRejectsInvalidExistingReservedAndRepeatedIDs() {
        ["", "bad/id", "é", String(repeating: "x", count: 257)].forEach { invalid in
            assertError("invalidManualBranchID", owner: invalid, path: ["additions", "0", "id"]) {
                try expand(
                    additions: [.init(id: invalid, parentID: "root", rootID: "root")],
                    orders: [.init(parentID: "root", childIDs: ["z-old", invalid, "a-old"])]
                )
            }
        }
        assertError("duplicateManualBranchID", owner: "z-old", path: ["additions", "0", "id"]) {
            try expand(additions: [.init(id: "z-old", parentID: "root", rootID: "root")])
        }
        assertError("reservedManualBranchID", owner: "retired", path: ["additions", "0", "id"]) {
            try expand(reserved: ["retired"], additions: [.init(id: "retired", parentID: "root", rootID: "root")])
        }
        let repeated = Addition(id: "new", parentID: "root", rootID: "root")
        assertError("duplicateManualBranchID", owner: "new", path: ["additions", "1", "id"]) {
            try expand(additions: [repeated, repeated], orders: [.init(parentID: "root", childIDs: ["z-old", "new", "a-old"])])
        }
    }

    func testInheritedGraphErrorsPointToTheAuthoredDeltaFields() {
        let order = ChildOrder(parentID: "root", childIDs: ["z-old", "new", "a-old"])
        assertError("unknownChild", owner: "new", path: ["additions", "0", "childIDs", "0"], operation: "validateOrderedBranchForest") {
            try expand(additions: [.init(id: "new", parentID: "root", rootID: "root", childIDs: ["ghost"])], orders: [order])
        }
        assertError("missingChild", owner: "new", path: ["additions", "0", "childIDs"], operation: "validateOrderedBranchForest") {
            try expand(additions: [
                .init(id: "new", parentID: "root", rootID: "root"),
                .init(id: "new-child", parentID: "new", rootID: "root")
            ], orders: [order])
        }
        assertError("wrongRoot", owner: "new", path: ["additions", "0", "rootID"], operation: "validateOrderedBranchForest") {
            try expand(additions: [.init(id: "new", parentID: "root", rootID: "elsewhere")], orders: [order])
        }
        assertError("unknownChild", owner: "root", path: ["childOrders", "0", "childIDs", "2"], operation: "validateOrderedBranchForest") {
            try expand(orders: [.init(parentID: "root", childIDs: ["z-old", "a-old", "ghost"])])
        }
        assertError("missingChild", owner: "root", path: ["childOrders", "0", "childIDs"], operation: "validateOrderedBranchForest") {
            try expand(
                additions: [.init(id: "new", parentID: "root", rootID: "root")],
                orders: [.init(parentID: "root", childIDs: ["z-old", "a-old"])]
            )
        }
        assertError("branchCycle", owner: "cycle-first", path: ["additions", "0", "parentID"], operation: "validateBranchMembership") {
            try expand(additions: [
                .init(id: "cycle-first", parentID: "cycle-second", rootID: "root", childIDs: ["cycle-second"]),
                .init(id: "cycle-second", parentID: "cycle-first", rootID: "root", childIDs: ["cycle-first"])
            ])
        }
    }

    func testNewParentsCanSupplyADeepUnaryChainInReverseRecordOrder() throws {
        let ids = (0..<12_000).map { "manual-\($0)" }
        let first = try XCTUnwrap(ids.first)
        let leaf = try XCTUnwrap(ids.last)
        let additions = ids.indices.reversed().map { index in
            Addition(
                id: ids[index], parentID: index == 0 ? "z-old" : ids[index - 1], rootID: "root",
                childIDs: index == ids.count - 1 ? [] : [ids[index + 1]]
            )
        }
        let result = try expand(
            eligible: ["z-old"], additions: additions, orders: [.init(parentID: "z-old", childIDs: [first])]
        )
        XCTAssertEqual(result.nodes.map(\.id), ["elsewhere", "elsewhere-child", "root", "z-old"] + ids + ["a-old"])
        XCTAssertEqual(result.forest.descendants(of: "z-old"), ids)
        XCTAssertEqual(result.forest.ancestors(of: leaf), Array(ids.dropLast().reversed()) + ["z-old", "root"])
        XCTAssertEqual(result.forest.root(of: leaf), "root")
        XCTAssertEqual(result.forest.children(of: leaf), [])
        XCTAssertEqual(result.addedIDs, ids)
        XCTAssertEqual(result.affectedParentIDs, ["z-old"])
        XCTAssertEqual(result.bindings.status(of: "z-old"), .bound(try XCTUnwrap(baselineBindings.first).route))
        XCTAssertEqual(result.bindings.status(of: leaf), .unbound)
    }

    func testParentEligibilityAndExplicitOrderAreRequired() {
        assertError("missingManualParent", owner: "new", path: ["additions", "0", "parentID"]) {
            try expand(additions: [.init(id: "new", parentID: "missing", rootID: "root")])
        }
        assertError("ineligibleManualParent", owner: "new", path: ["additions", "0", "parentID"]) {
            try expand(additions: [.init(id: "new", parentID: "elsewhere", rootID: "elsewhere")])
        }
        assertError("missingManualChildOrder", owner: "new", path: ["additions", "0", "parentID"]) {
            try expand(additions: [.init(id: "new", parentID: "root", rootID: "root")])
        }
        assertError("unknownManualOrderParent", owner: "missing", path: ["childOrders", "0", "parentID"]) {
            try expand(orders: [.init(parentID: "missing", childIDs: [])])
        }
        assertError("ineligibleManualParent", owner: "elsewhere", path: ["childOrders", "0", "parentID"]) {
            try expand(orders: [.init(parentID: "elsewhere", childIDs: ["elsewhere-child"])])
        }
        let order = ChildOrder(parentID: "root", childIDs: ["z-old", "a-old"])
        assertError("duplicateManualChildOrder", owner: "root", path: ["childOrders", "1", "parentID"]) {
            try expand(orders: [order, order])
        }
        assertError("unknownManualOrderParent", owner: "new", path: ["childOrders", "1", "parentID"]) {
            try expand(
                additions: [.init(id: "new", parentID: "root", rootID: "root")],
                orders: [.init(parentID: "root", childIDs: ["z-old", "new", "a-old"]), .init(parentID: "new", childIDs: [])]
            )
        }
    }

    func testZeroChangeCanonicalizesWithoutReportingAffectedParents() throws {
        try [[], [.init(parentID: "root", childIDs: ["z-old", "a-old"])] as [ChildOrder]].forEach { orders in
            let result = try expand(nodes: Array(baseline.reversed()), orders: orders)
            XCTAssertTrue(result.addedIDs.isEmpty)
            XCTAssertTrue(result.affectedParentIDs.isEmpty)
            XCTAssertEqual(result.nodes.map(\.id), ["elsewhere", "elsewhere-child", "root", "z-old", "a-old"])
            XCTAssertEqual(result.nodes.map(\.id), result.forest.depthFirst)
            XCTAssertEqual(result.forest.children(of: "root"), ["z-old", "a-old"])
            baselineBindings.forEach { binding in
                XCTAssertEqual(result.bindings.branchID(at: binding.route), binding.branchID)
            }
        }
    }
}

private extension T01ManualBranchExpansionTests {
    typealias Addition = ManualBranchExpansion.Addition
    typealias Binding = BranchRouteBindings.Binding
    typealias ChildOrder = ManualBranchExpansion.ChildOrder
    typealias Example = ExpandedTreeExamples
    typealias Expansion = ManualBranchExpansion
    typealias Node = OrderedBranchForest.Node

    var baseline: [Node] {
        [
            .init(id: "z-old", parentID: "root", rootID: "root"),
            .init(id: "elsewhere", rootID: "elsewhere", childIDs: ["elsewhere-child"]),
            .init(id: "root", rootID: "root", childIDs: ["z-old", "a-old"]),
            .init(id: "a-old", parentID: "root", rootID: "root"),
            .init(id: "elsewhere-child", parentID: "elsewhere", rootID: "elsewhere")
        ]
    }

    var baselineBindings: [Binding] {
        [.init(branchID: "z-old", route: .init(path: [.left], rootID: "root"))]
    }

    func assertError(
        _ code: String, owner: String, path: [String], operation: String = "manualBranchExpansion",
        file: StaticString = #filePath, line: UInt = #line, _ preview: () throws -> Expansion
    ) {
        do {
            _ = try preview()
            XCTFail("Expected \(code) at \(path)", file: file, line: line)
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, code, file: file, line: line)
            XCTAssertEqual(error.operation, operation, file: file, line: line)
            XCTAssertEqual(error.ownerID, owner, file: file, line: line)
            XCTAssertEqual(error.path, path, file: file, line: line)
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }

    func automaticForest() async throws -> AutomaticBranchForest {
        let project = try GenerationProject(seed: 42, sources: [
            SourceSpec(name: "Family", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Isolate", counts: .exact(families: 0, isolates: 1))
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        let state = await project.record
        let record = try ProjectRecord.decode(state.encode())
        let roots = record.sources.flatMap { $0.snapshot.lineages.map(\.id) }
        return try AutomaticBranchForest.run(record: record, rootIDs: roots) { _, request in
            request.route == .left ? 0 : 1
        } branchID: { route in
            "auto-\(route.path.map(\.rawValue).joined())"
        }
    }

    func expand(
        nodes: [Node]? = nil, bindings: [Binding]? = nil, eligible: Set<String> = ["root"],
        reserved: Set<String> = [], additions: [Addition] = [], orders: [ChildOrder] = []
    ) throws -> Expansion {
        try Expansion.preview(
            existingNodes: nodes ?? baseline, bindings: bindings ?? baselineBindings, eligibleParentIDs: eligible,
            reservedIDs: reserved, additions: additions, childOrders: orders
        )
    }
}

