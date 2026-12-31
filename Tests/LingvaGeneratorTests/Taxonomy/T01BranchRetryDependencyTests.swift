@testable import LingvaGenerator
import XCTest

final class T01BranchRetryDependencyTests: XCTestCase {
    func testChildListReadsDistinguishOrderFromAncestryAndMissingFromEmpty() throws {
        let original = family(shape: split())
        let before = try snapshot(original)
        let selection = Dependencies.Selection.branch(id: "west/L", route: route([.left]))
        let ancestryOnly = Dependencies(selection: selection, snapshot: before)
        let sharedOrder = Dependencies(selection: selection, snapshot: before,
                                       readingChildListsOf: ["west", "west/R", "separate"])
        let reorder = Fixture(bindings: original.bindings, nodes: original.nodes.map { node in
            node.id == "west" ? Node(id: "west", rootID: "west", childIDs: ["west/R", "west/L"]) : node
        })
        let reordered = try snapshot(reorder, reversed: true)
        XCTAssertEqual(ancestryOnly.rechecked(in: reordered), ancestryOnly)
        XCTAssertNotEqual(sharedOrder.rechecked(in: reordered), sharedOrder)
        XCTAssertEqual(sharedOrder.childLists, [
            .init(childIDs: nil, parentID: "separate"),
            .init(childIDs: ["west/L", "west/R"], parentID: "west"),
            .init(childIDs: [], parentID: "west/R"),
        ])
        let newRoot = try snapshot(original + family(root: "separate", shape: .terminal))
        XCTAssertEqual(ancestryOnly.rechecked(in: newRoot), ancestryOnly)
        XCTAssertEqual(sharedOrder.rechecked(in: newRoot).childLists.first,
                       .init(childIDs: [], parentID: "separate"))
        XCTAssertNotEqual(sharedOrder.rechecked(in: newRoot), sharedOrder)
    }

    func testDeepAttachmentComparesWithoutRecursivePathsPerNode() throws {
        let before = family(shape: split())
        let ids = (0..<4096).map { "manual-\($0)" }
        let withChain = try addManual(ids, under: "west/L", in: before)
        let reads = Dependencies(selection: .branch(id: "west/L", route: route([.left])),
                                 snapshot: try snapshot(withChain))
        XCTAssertEqual(reads, reads.rechecked(in: try snapshot(withChain, reversed: true)))
        let extended = try addManual(["tail"], under: try XCTUnwrap(ids.last), in: withChain)
        XCTAssertNotEqual(reads, reads.rechecked(in: try snapshot(extended)))
    }

    func testIsolateRetirementAndKindAreExplicit() throws {
        let isolate = family(root: "alone", shape: .terminal)
        let preview = try retry("alone", in: isolate, kind: .isolate) { _ in
            XCTFail("An isolate has no automatic draws")
            return 0
        }
        let reads = Dependencies(selection: .init(preview: preview),
                                 snapshot: try snapshot(isolate, kinds: ["alone": .isolate]),
                                 readingChildListsOf: ["alone"])
        let absent = reads.rechecked(in: try snapshot(family(root: "new", shape: .terminal)))
        XCTAssertEqual(reads.root, .present(.isolate))
        XCTAssertEqual(reads.route, .unused)
        XCTAssertEqual(reads.childLists.first, .init(childIDs: [], parentID: "alone"))
        XCTAssertEqual(absent.root, .absent)
        XCTAssertEqual(absent.selected, .absent)
        XCTAssertEqual(absent.childLists.first, .init(childIDs: nil, parentID: "alone"))
        let unplannedFamily = reads.rechecked(in: try snapshot(isolate))
        XCTAssertEqual(unplannedFamily.root, .present(.family))

        let nested = try addManual(["alone"], under: "other", in: family(root: "other", shape: .terminal))
        XCTAssertEqual(reads.rechecked(in: try snapshot(nested)).root, .nonroot(parentID: "other"))
    }

    func testLiveRouteRoleAndAncestryChangeIndependently() throws {
        let before = family(shape: split())
        let selection = Dependencies.Selection.branch(id: "west/L", route: route([.left]))
        let reads = Dependencies(selection: selection, snapshot: try snapshot(before))
        let swapped = Fixture(bindings: [
            .init(branchID: "west/R", route: route([.left])),
            .init(branchID: "west/L", route: route([.right])),
        ], nodes: before.nodes)
        let rebound = reads.rechecked(in: try snapshot(swapped))
        XCTAssertEqual(rebound.route, .bound("west/R"))
        XCTAssertEqual(rebound.selected,
                       .present(ancestry: ["west"], subtree: [observedLeaf(route: route([.right]))]))

        let role = reads.rechecked(in: try snapshot(before, roles: ["west/L": .branch]))
        XCTAssertEqual(role.route, reads.route)
        XCTAssertEqual(role.selected,
                       .present(ancestry: ["west"], subtree: [observedLeaf(role: .branch, route: route([.left]))]))

        let unbound = Fixture(bindings: before.bindings.filter { $0.branchID != "west/L" }, nodes: before.nodes)
        let detached = reads.rechecked(in: try snapshot(unbound))
        XCTAssertEqual(detached.route, .unoccupied)
        XCTAssertEqual(detached.selected, .present(ancestry: ["west"], subtree: [observedLeaf()]))
        let moved = Fixture(bindings: unbound.bindings, nodes: [
            .init(id: "west", rootID: "west", childIDs: ["west/R"]),
            .init(id: "west/R", parentID: "west", rootID: "west", childIDs: ["west/L"]),
            .init(id: "west/L", parentID: "west/R", rootID: "west"),
        ])
        let checked = detached.rechecked(in: try snapshot(moved))
        XCTAssertEqual(checked.route, detached.route)
        XCTAssertEqual(checked.selected, .present(ancestry: ["west/R", "west"], subtree: [
            .init(childIDs: [], id: "west/L", parentID: "west/R", role: .languagePlacement, route: nil),
        ]))
        XCTAssertNotEqual(checked, detached)
    }

    func testMalformedBindingsCannotDescribeAnotherForest() throws {
        let before = family(shape: split())
        let invalid = Fixture(bindings: [.init(branchID: "west/L", route: .init(path: [.left], rootID: "east"))],
                              nodes: before.nodes + family(root: "east", shape: .terminal).nodes)
        XCTAssertThrowsError(try snapshot(invalid)) { failure in
            let issue = failure as? GenerationError
            XCTAssertEqual(issue?.code, "routeParentMismatch")
            XCTAssertEqual(issue?.ownerID, "west/L")
        }
    }
    func testManualAttachmentsAreReadOnlyInScopeAndFollowAuthoredOrder() throws {
        let before = family(shape: split(split(), .terminal))
        let reads = Dependencies(selection: .branch(id: "west/L", route: route([.left])),
                                 snapshot: try snapshot(before))
        let inScope = try addManual(["m-2", "m-1"], under: "west/LL", in: before)
        let outOfScope = try addManual(["m-R"], under: "west/R", in: before)
        let checked = reads.rechecked(in: try snapshot(inScope, reversed: true))
        XCTAssertEqual(reads, reads.rechecked(in: try snapshot(outOfScope)))
        XCTAssertNotEqual(reads, checked)
        XCTAssertEqual(checked.selected,
                       .present(ancestry: ["west"], subtree: [
                            .init(childIDs: ["west/LL", "west/LR"], id: "west/L", parentID: "west",
                                  role: .branch, route: route([.left])),
                            .init(childIDs: ["m-2"], id: "west/LL", parentID: "west/L",
                                  role: .branch, route: route([.left, .left])),
                            .init(childIDs: ["m-1"], id: "m-2", parentID: "west/LL", role: .branch, route: nil),
                            .init(childIDs: [], id: "m-1", parentID: "m-2", role: .languagePlacement, route: nil),
                            .init(childIDs: [], id: "west/LR", parentID: "west/L",
                                  role: .languagePlacement, route: route([.left, .right])),
                       ]))

        let sibling = try addManual(["m-3"], under: "west/LL", in: inScope)
        let reordered = Fixture(bindings: sibling.bindings, nodes: sibling.nodes.map { node in
            node.id == "west/LL" ? Node(id: node.id, parentID: node.parentID, rootID: node.rootID,
                                        childIDs: Array(node.childIDs.reversed())) : node
        })
        let originalOrder = reads.rechecked(in: try snapshot(sibling))
        XCTAssertNotEqual(originalOrder, originalOrder.rechecked(in: try snapshot(reordered)))
    }

    func testNonstructuralEvidenceDoesNotChangeTheReadSet() throws {
        let before = family(shape: split(split(), .terminal))
        let reads = Dependencies(selection: .root(id: "west"), snapshot: try snapshot(before))
        let metadataChanged = try snapshot(before, revisedEvidence: true)
        XCTAssertEqual(reads, reads.rechecked(in: metadataChanged))
    }

    func testRouteDisappearsAndReappearsWithFreshIDWithoutRetargeting() throws {
        let before = family(shape: split(split(), .terminal))
        let selection = try retry("west/LL", in: before) { $0.bound - 1 }
        let collapse = try retry("west/L", in: before) { $0.bound - 1 }
        let collapsed = family(shape: collapse.trial.shape)
        let regrow = try retry("west/L", in: collapsed) { request in
            request.route == .left ? 0 : request.bound - 1
        }
        let reopened = family(shape: regrow.trial.shape, ids: ["LL": "fresh", "LR": "fresh-sibling"])

        let original = Dependencies(selection: .init(preview: selection), snapshot: try snapshot(before))
        let missing = original.rechecked(in: try snapshot(collapsed))
        let restored = original.rechecked(in: try snapshot(reopened, reversed: true))
        XCTAssertEqual(original.route, .bound("west/LL"))
        XCTAssertEqual(missing.root, .present(.family))
        XCTAssertEqual(missing.selected, .absent)
        XCTAssertEqual(missing.route, .unoccupied)
        XCTAssertEqual(restored.selected, .absent)
        XCTAssertEqual(restored.route, .bound("fresh"))
        XCTAssertEqual(restored.selection, original.selection)
        XCTAssertNotEqual(missing, restored)
        // The same structure and identities at both endpoints compare equal.
        XCTAssertEqual(original, original.rechecked(in: try snapshot(before, reversed: true)))
    }

    func testScopedRetryLeavesIndependentBranchesReadableInEitherInputOrder() throws {
        let before = family(shape: split(split(), split()))
        let other = family(root: "east", shape: split())
        let scope = try retry("west/L", in: before) { $0.bound - 1 }
        let change = try retry("west/R", in: before) { $0.bound - 1 }
        let after = family(shape: change.trial.shape)

        let original = try snapshot(before + other)
        let reads = Dependencies(selection: .init(preview: scope), snapshot: original, readingChildListsOf: ["west"])
        let whole = Dependencies(selection: .root(id: "west"), snapshot: original)
        try [false, true].forEach { reversed in
            let current = try snapshot(after + other, reversed: reversed)
            XCTAssertEqual(reads, reads.rechecked(in: current))
            XCTAssertNotEqual(whole, whole.rechecked(in: current))
            let changedOther = family(root: "east", shape: split(split(), split()))
            XCTAssertEqual(whole, whole.rechecked(in: try snapshot(before + changedOther, reversed: reversed)))
        }
    }
}

private extension T01BranchRetryDependencyTests {
    typealias Dependencies = BranchRetryDependencies
    typealias Node = OrderedBranchForest.Node
    typealias Shape = BranchTrial.Shape

    struct Fixture {
        let bindings: [BranchRouteBindings.Binding]
        let nodes: [Node]
        var shape: Shape = .terminal
    }

    func addManual(_ ids: [String], under parent: String, in fixture: Fixture) throws -> Fixture {
        let first = try XCTUnwrap(ids.first)
        let node = try XCTUnwrap(fixture.nodes.first { $0.id == parent })
        let additions = ids.enumerated().map { index, id in
            ManualBranchExpansion.Addition(
                id: id, parentID: index == 0 ? parent : ids[index - 1], rootID: node.rootID,
                childIDs: index + 1 == ids.count ? [] : [ids[index + 1]]
            )
        }
        let result = try ManualBranchExpansion.preview(
            existingNodes: fixture.nodes, bindings: fixture.bindings, eligibleParentIDs: [parent],
            additions: additions, childOrders: [.init(parentID: parent, childIDs: node.childIDs + [first])]
        )
        return Fixture(bindings: fixture.bindings, nodes: result.nodes, shape: fixture.shape)
    }

    func family(root: String = "west", shape: Shape, ids: [String: String] = [:]) -> Fixture {
        func id(_ text: String) -> String { text.isEmpty ? root : ids[text] ?? "\(root)/\(text)" }

        func node(_ shape: Shape, at text: String, path: [ScopedBranchTrial.Direction]) -> Fixture {
            let below: Fixture
            let children: [String]
            switch shape {
            case .terminal:
                below = Fixture(bindings: [], nodes: [])
                children = []
            case .split(let left, let right):
                let l = text + "L"
                let r = text + "R"
                below = node(left, at: l, path: path + [.left]) + node(right, at: r, path: path + [.right])
                children = [id(l), id(r)]
            }
            let record = Node(id: id(text), parentID: text.isEmpty ? nil : id(String(text.dropLast())),
                              rootID: root, childIDs: children)
            let binding = text.isEmpty ? [] : [BranchRouteBindings.Binding(branchID: id(text), route: route(path, root: root))]
            return Fixture(bindings: binding + below.bindings, nodes: [record] + below.nodes, shape: shape)
        }

        return node(shape, at: "", path: [])
    }

    func observedLeaf(role: BranchRoles.Role = .languagePlacement, route: BranchRouteBindings.Route? = nil) -> Dependencies.Node {
        .init(childIDs: [], id: "west/L", parentID: "west", role: role, route: route)
    }

    func retry(_ id: String, in fixture: Fixture, kind: LineageKind = .family,
               draw: (BranchTrial.Request) throws -> UInt64) throws -> BranchRetryPreview {
        let owner = try XCTUnwrap(fixture.nodes.first { $0.id == id }).rootID
        let forest = try BranchMembership(nodes: fixture.nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        return try BranchRetryPreview.make(selectedID: id, in: forest, bindings: fixture.bindings,
                                           lineageKinds: [owner: kind], previousShapes: [owner: fixture.shape], draw: draw)
    }

    func route(_ path: [ScopedBranchTrial.Direction], root: String = "west") -> BranchRouteBindings.Route {
        .init(path: path, rootID: root)
    }

    func snapshot(_ fixture: Fixture, reversed: Bool = false, kinds: [String: LineageKind] = [:],
                  roles: [String: BranchRoles.Role] = [:], revisedEvidence: Bool = false) throws -> Dependencies.Snapshot {
        let nodes = reversed ? Array(fixture.nodes.reversed()) : fixture.nodes
        let forest = try OrderedBranchForest(nodes: nodes)
        let rootKinds = forest.roots.map { BranchRoles.RootKind(id: $0, kind: kinds[$0] ?? .family) }
        let records = nodes.map { node in
            let role: BranchRoles.Role
            if let override = roles[node.id] {
                role = override
            } else if node.parentID == nil {
                role = kinds[node.id] == .isolate ? .languagePlacement : .familyAnchor
            } else {
                role = node.childIDs.isEmpty ? .languagePlacement : .branch
            }
            return BranchRoles.Evidence(
                id: node.id, label: revisedEvidence ? "New label" : node.id, role: role,
                completeness: revisedEvidence ? .unfinished : .complete,
                historicalStatus: revisedEvidence ? .extinct : .unresolved
            )
        }
        let index = try BranchRoles(forest: forest, rootKinds: rootKinds, evidence: records)
        return try Dependencies.Snapshot(roles: index, bindings: reversed ? Array(fixture.bindings.reversed()) : fixture.bindings)
    }

    func split(_ left: Shape = .terminal, _ right: Shape = .terminal) -> Shape {
        .split(left: left, right: right)
    }
}

private extension T01BranchRetryDependencyTests.Fixture {
    static func + (left: Self, right: Self) -> Self {
        Self(bindings: left.bindings + right.bindings, nodes: left.nodes + right.nodes)
    }
}
