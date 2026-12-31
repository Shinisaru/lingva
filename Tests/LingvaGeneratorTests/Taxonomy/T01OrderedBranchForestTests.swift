import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T01OrderedBranchForestTests: XCTestCase {
    func testAuthoredChildOrderChangesTraversalWithoutChangingMembership() throws {
        let root = Node(id: "alpha", rootID: "alpha", childIDs: ["z-branch", "a-leaf", "m-leaf"])
        let branch = Node(
            id: "z-branch", parentID: "alpha", rootID: "alpha", childIDs: ["z-subleaf", "a-subleaf"]
        )
        let leaves: [Node] = [
            .init(id: "a-subleaf", parentID: "z-branch", rootID: "alpha"),
            .init(id: "m-leaf", parentID: "alpha", rootID: "alpha"),
            .init(id: "a-leaf", parentID: "alpha", rootID: "alpha"),
            .init(id: "z-subleaf", parentID: "z-branch", rootID: "alpha")
        ]
        let other = Node(id: "zulu", rootID: "zulu")
        let nodes = [other, branch] + leaves + [root]
        let first = try OrderedBranchForest(nodes: nodes)
        XCTAssertEqual(first.roots, ["alpha", "zulu"])
        XCTAssertEqual(first.children(of: "alpha"), ["z-branch", "a-leaf", "m-leaf"])
        XCTAssertEqual(first.children(of: "z-branch"), ["z-subleaf", "a-subleaf"])
        XCTAssertEqual(first.depthFirst, ["alpha", "z-branch", "z-subleaf", "a-subleaf", "a-leaf", "m-leaf", "zulu"])
        XCTAssertEqual(first.descendants(of: "alpha"), ["z-branch", "z-subleaf", "a-subleaf", "a-leaf", "m-leaf"])
        XCTAssertEqual(first.descendants(of: "z-branch"), ["z-subleaf", "a-subleaf"])

        let reorderedRoot = Node(id: "alpha", rootID: "alpha", childIDs: ["m-leaf", "z-branch", "a-leaf"])
        let reorderedBranch = Node(
            id: "z-branch", parentID: "alpha", rootID: "alpha", childIDs: ["a-subleaf", "z-subleaf"]
        )
        let second = try OrderedBranchForest(nodes: [reorderedRoot] + Array(leaves.reversed()) + [other, reorderedBranch])
        XCTAssertEqual(second.roots, first.roots)
        XCTAssertEqual(second.children(of: "alpha"), ["m-leaf", "z-branch", "a-leaf"])
        XCTAssertEqual(second.children(of: "z-branch"), ["a-subleaf", "z-subleaf"])
        XCTAssertEqual(second.depthFirst, ["alpha", "m-leaf", "z-branch", "a-subleaf", "z-subleaf", "a-leaf", "zulu"])
        XCTAssertEqual(second.descendants(of: "alpha"), ["m-leaf", "z-branch", "a-subleaf", "z-subleaf", "a-leaf"])
        XCTAssertEqual(second.descendants(of: "z-branch"), ["a-subleaf", "z-subleaf"])
        try assertMembership(of: [first, second], for: nodes)
    }

    func testChildListDiagnosticsNameTheOwningRecordAndElement() {
        assertInvalid(childFixture(["owned-first", "absent", "owned-late"]),
            code: "unknownChild", owner: "alpha", path: ["nodes", "2", "childIDs", "1"])
        assertInvalid(childFixture(["owned-first", "owned-first", "owned-late"]),
            code: "duplicateChild", owner: "alpha", path: ["nodes", "2", "childIDs", "1"])
        assertInvalid(childFixture(["owned-first", "grandchild", "owned-late"]),
            code: "wrongChildParent", owner: "alpha", path: ["nodes", "2", "childIDs", "1"])
        assertInvalid(childFixture(["owned-late", "beta-child", "owned-first"]),
            code: "wrongChildParent", owner: "alpha", path: ["nodes", "2", "childIDs", "1"])
        assertInvalid(childFixture(["owned-first"]),
            code: "missingChild", owner: "alpha", path: ["nodes", "2", "childIDs"])
    }

    func testDeepUnaryForestWithLeafRecordFirst() throws {
        let ids = (0..<24_000).map { "node-\($0)" }
        let root = try XCTUnwrap(ids.first)
        let leaf = try XCTUnwrap(ids.last)
        let last = ids.count - 1
        let nodes = ids.indices.reversed().map { index in
            Node(
                id: ids[index], parentID: index > 0 ? ids[index - 1] : nil, rootID: root,
                childIDs: index < last ? [ids[index + 1]] : []
            )
        }
        let forest = try OrderedBranchForest(nodes: nodes)
        XCTAssertEqual(forest.depthFirst, ids)
        XCTAssertEqual(forest.roots, [root])
        XCTAssertEqual(forest.children(of: root), [ids[1]])
        XCTAssertEqual(forest.children(of: leaf), [])
        XCTAssertEqual(forest.parent(of: leaf), ids[last - 1])
        XCTAssertEqual(forest.ancestors(of: leaf), Array(ids.dropLast().reversed()))
        XCTAssertEqual(forest.descendants(of: root), Array(ids.dropFirst()))
        XCTAssertEqual(forest.root(of: leaf), root)
        XCTAssertTrue(forest.isAncestor(root, of: leaf))
        XCTAssertFalse(forest.isAncestor(leaf, of: root))
    }

    func testEmptyAndSingletonForestsDistinguishUnknownNodesFromLeaves() throws {
        let empty = try OrderedBranchForest(nodes: [])
        XCTAssertEqual(empty.roots, [])
        XCTAssertEqual(empty.depthFirst, [])
        assertUnknown("unknown", in: empty)

        let singleton = try OrderedBranchForest(nodes: [.init(id: "only", rootID: "only")])
        XCTAssertEqual(singleton.roots, ["only"])
        XCTAssertEqual(singleton.depthFirst, ["only"])
        XCTAssertTrue(singleton.contains("only"))
        XCTAssertNil(singleton.parent(of: "only"))
        XCTAssertEqual(singleton.root(of: "only"), "only")
        XCTAssertEqual(singleton.children(of: "only"), [])
        XCTAssertEqual(singleton.ancestors(of: "only"), [])
        XCTAssertEqual(singleton.descendants(of: "only"), [])
        XCTAssertFalse(singleton.isAncestor("only", of: "only"))
        XCTAssertFalse(singleton.isAncestor("only", of: "unknown"))
        XCTAssertFalse(singleton.isAncestor("unknown", of: "only"))
        assertUnknown("unknown", in: singleton)
    }

    func testExpandedFixtureInPermutedRecordOrdersWithOptionalExtinctBranch() throws {
        let beforeStone = [
            "aven", "aven-pending", "aven-west", "luma", "luma-ridge", "luma-ridge-pass", "luma-ridge-ford",
            "luma-meadow", "luma-meadow-plain", "luma-meadow-bend", "luma-meadow-ford",
            "luma-lake", "luma-lake-quay", "aven-east", "tari"
        ]
        let afterStone = ["sola", "sola-shore", "sola-inlet"]
        try [false, true].forEach { includeExtinct in
            let extinct = Example.optionalExtinctBranch
            let nodes = try expandedNodes(includeExtinct: includeExtinct)
            let expected = beforeStone + (includeExtinct ? [extinct.id] : []) + afterStone
            let variants = [nodes, Array(nodes.reversed()), Array(nodes.dropFirst(5)) + Array(nodes.prefix(5))]
            let forests = try variants.map { try OrderedBranchForest(nodes: $0) }
            try assertMembership(of: forests, for: nodes)
            forests.forEach { forest in
                XCTAssertEqual(forest.roots, ["aven", "sola"])
                XCTAssertEqual(forest.depthFirst, expected)
                XCTAssertEqual(forest.children(of: "aven"), ["aven-pending", "aven-west", "aven-east"])
                XCTAssertEqual(forest.descendants(of: "aven-east"), includeExtinct ? ["tari", extinct.id] : ["tari"])
                XCTAssertEqual(forest.children(of: "aven-pending"), [])
                XCTAssertEqual(forest.ancestors(of: "aven-pending"), ["aven"])
                XCTAssertEqual(forest.root(of: "aven-pending"), "aven")
                XCTAssertEqual(forest.parent(of: "luma-meadow-ford"), "luma-meadow")
                XCTAssertEqual(forest.parent(of: "luma-ridge-ford"), "luma-ridge")
                XCTAssertEqual(forest.descendants(of: "sola"), ["sola-shore", "sola-inlet"])
                if includeExtinct {
                    XCTAssertEqual(forest.ancestors(of: extinct.id), Example.expectedExtinctMembership.ancestors)
                    XCTAssertEqual(forest.root(of: extinct.id), "aven")
                } else {
                    assertUnknown(extinct.id, in: forest)
                }
            }
        }
    }

    func testParentGraphKeepsBranchMembershipDiagnostics() {
        let root = Node(id: "root", rootID: "root")
        let duplicate = Node(id: "root", rootID: "other")
        let lost = Node(id: "lost", parentID: "absent", rootID: "root")
        let selfParent = Node(id: "self-parent", parentID: "self-parent", rootID: "root")

        assertInvalid([root, duplicate], code: "duplicateNodeID", owner: "root", path: ["nodes", "1", "id"],
            operation: "validateBranchMembership")
        assertInvalid([root, lost], code: "missingParent", owner: "lost", path: ["nodes", "1", "parentID"],
            operation: "validateBranchMembership")
        assertInvalid([root, selfParent], code: "selfParent", owner: "self-parent", path: ["nodes", "1", "parentID"],
            operation: "validateBranchMembership")

        let cycle: [Node] = [
            root,
            .init(id: "tail", parentID: "entry", rootID: "root"),
            .init(id: "other", parentID: "entry", rootID: "root"),
            .init(id: "entry", parentID: "other", rootID: "root")
        ]
        assertInvalid(cycle, code: "branchCycle", owner: "entry", path: ["nodes", "3", "parentID"],
            operation: "validateBranchMembership")
    }

    func testWideRootPreservesSuppliedOrder() throws {
        let children = (0..<8_000).reversed().map { "leaf-\($0)" }
        let root = Node(id: "wide", rootID: "wide", childIDs: children)
        let nodes = children.reversed().map { Node(id: $0, parentID: "wide", rootID: "wide") } + [root]
        let forest = try OrderedBranchForest(nodes: nodes)
        let firstChild = try XCTUnwrap(children.first)
        XCTAssertEqual(forest.roots, ["wide"])
        XCTAssertEqual(forest.children(of: "wide"), children)
        XCTAssertEqual(forest.depthFirst, ["wide"] + children)
        XCTAssertEqual(forest.descendants(of: "wide"), children)
        XCTAssertEqual(forest.ancestors(of: firstChild), ["wide"])
        XCTAssertEqual(forest.root(of: firstChild), "wide")
    }

    func testWrongRootIdentifiesTheNodeDeclaringIt() {
        let beta = Node(id: "beta", rootID: "beta")
        let alpha = Node(id: "alpha", rootID: "alpha", childIDs: ["branch"])
        let branch = Node(id: "branch", parentID: "alpha", rootID: "alpha", childIDs: ["leaf"])
        let wrongLeaf = Node(id: "leaf", parentID: "branch", rootID: "beta")
        assertInvalid([beta, branch, wrongLeaf, alpha], code: "wrongRoot", owner: "leaf", path: ["nodes", "2", "rootID"])

        let wrongAlpha = Node(id: "alpha", rootID: "beta")
        assertInvalid([beta, wrongAlpha], code: "wrongRoot", owner: "alpha", path: ["nodes", "1", "rootID"])
    }
}

private extension T01OrderedBranchForestTests {
    typealias Example = ExpandedTreeExamples
    typealias Node = OrderedBranchForest.Node

    func assertInvalid(
        _ nodes: [Node],
        code: String,
        owner: String,
        path: [String],
        operation: String = "validateOrderedBranchForest",
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        do {
            _ = try OrderedBranchForest(nodes: nodes)
            XCTFail("Expected \(code) at \(path)", file: file, line: line)
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, code, file: file, line: line)
            XCTAssertEqual(error.category, .input, file: file, line: line)
            XCTAssertEqual(error.operation, operation, file: file, line: line)
            XCTAssertEqual(error.ownerID, owner, file: file, line: line)
            XCTAssertEqual(error.path, path, file: file, line: line)
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }

    func assertMembership(
        of forests: [OrderedBranchForest],
        for nodes: [Node],
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let membership = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        try forests.forEach { forest in
            XCTAssertEqual(forest.roots, membership.roots, file: file, line: line)
            try nodes.forEach { node in
                let id = node.id
                let ancestors = try XCTUnwrap(membership.ancestors(of: id), file: file, line: line)
                let descendants = try XCTUnwrap(membership.descendants(of: id), file: file, line: line)
                let orderedDescendants = try XCTUnwrap(forest.descendants(of: id), file: file, line: line)
                XCTAssertTrue(forest.contains(id), id, file: file, line: line)
                XCTAssertEqual(forest.children(of: id).map(Set.init), Set(node.childIDs), id, file: file, line: line)
                XCTAssertEqual(forest.parent(of: id), membership.parent(of: id), id, file: file, line: line)
                XCTAssertEqual(forest.ancestors(of: id), ancestors, id, file: file, line: line)
                XCTAssertEqual(forest.root(of: id), ancestors.last ?? id, id, file: file, line: line)
                XCTAssertEqual(Set(orderedDescendants), Set(descendants), id, file: file, line: line)
                XCTAssertEqual(orderedDescendants.count, descendants.count, id, file: file, line: line)
                nodes.forEach { possibleAncestor in
                    XCTAssertEqual(
                        forest.isAncestor(possibleAncestor.id, of: id), membership.isAncestor(possibleAncestor.id, of: id),
                        "\(possibleAncestor.id), \(id)", file: file, line: line
                    )
                }
            }
        }
    }

    func assertUnknown(
        _ id: String,
        in forest: OrderedBranchForest,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertFalse(forest.contains(id), file: file, line: line)
        XCTAssertNil(forest.parent(of: id), file: file, line: line)
        XCTAssertNil(forest.root(of: id), file: file, line: line)
        XCTAssertNil(forest.children(of: id), file: file, line: line)
        XCTAssertNil(forest.ancestors(of: id), file: file, line: line)
        XCTAssertNil(forest.descendants(of: id), file: file, line: line)
        XCTAssertFalse(forest.isAncestor(id, of: id), file: file, line: line)
    }

    func childFixture(_ alphaChildren: [String]) -> [Node] {
        [
            .init(id: "owned-first", parentID: "alpha", rootID: "alpha", childIDs: ["grandchild"]),
            .init(id: "beta", rootID: "beta", childIDs: ["beta-child"]),
            .init(id: "alpha", rootID: "alpha", childIDs: alphaChildren),
            .init(id: "owned-late", parentID: "alpha", rootID: "alpha"),
            .init(id: "beta-child", parentID: "beta", rootID: "beta"),
            .init(id: "grandchild", parentID: "owned-first", rootID: "alpha")
        ]
    }

    func expandedNodes(includeExtinct: Bool) throws -> [Node] {
        let extinct = Example.optionalExtinctBranch
        let fixture = Example.nodes + (includeExtinct ? [extinct] : [])
        let children = [
            "aven": ["aven-pending", "aven-west", "aven-east"],
            "aven-east": includeExtinct ? ["tari", extinct.id] : ["tari"],
            "aven-west": ["luma"],
            "luma": ["luma-ridge", "luma-meadow", "luma-lake"],
            "luma-lake": ["luma-lake-quay"],
            "luma-meadow": ["luma-meadow-plain", "luma-meadow-bend", "luma-meadow-ford"],
            "luma-ridge": ["luma-ridge-pass", "luma-ridge-ford"],
            "sola": ["sola-shore", "sola-inlet"]
        ]
        return try fixture.map { node in
            let expected = node.id == extinct.id
                ? Example.expectedExtinctMembership
                : try XCTUnwrap(Example.expectedMembership[node.id])
            return Node(
                id: node.id, parentID: node.parentID, rootID: expected.ancestors.last ?? node.id,
                childIDs: children[node.id, default: []]
            )
        }
    }
}

