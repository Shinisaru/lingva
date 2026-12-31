import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T01MembershipTests: XCTestCase {
    func testCycleDiagnosticFollowsFirstAuthoredChase() {
        let nodes: [Node] = [
            .init(id: "alpha", parentID: "gamma"),
            .init(id: "beta", parentID: "alpha"),
            .init(id: "gamma", parentID: "beta")
        ]
        assertInvalid(nodes, code: "branchCycle", index: 0, owner: "alpha")
        assertInvalid(Array(nodes.reversed()), code: "branchCycle", index: 0, owner: "gamma")
    }

    func testCycleDiagnosticReportsTheRepeatedCycleMemberAfterAChain() {
        let nodes: [Node] = [
            .init(id: "healthy-root"),
            .init(id: "healthy-child", parentID: "healthy-root"),
            .init(id: "tail", parentID: "bridge"),
            .init(id: "cycle-other", parentID: "cycle-entry"),
            .init(id: "bridge", parentID: "cycle-entry"),
            .init(id: "cycle-entry", parentID: "cycle-other"),
            .init(id: "other-a", parentID: "other-b"),
            .init(id: "other-b", parentID: "other-a")
        ]
        assertInvalid(nodes, code: "branchCycle", index: 5, owner: "cycle-entry")
        let withoutTail = Array(nodes.prefix(2)) + Array(nodes.dropFirst(3))
        assertInvalid(withoutTail, code: "branchCycle", index: 2, owner: "cycle-other")
    }

    func testDeepChainWithLeafAuthoredFirst() throws {
        let count = 40_000
        let ids = (0..<count).map { "node-\($0)" }
        let nodes = ids.indices.reversed().map { index in
            Node(id: ids[index], parentID: index == 0 ? nil : ids[index - 1])
        }
        let membership = try BranchMembership(nodes: nodes)
        let root = try XCTUnwrap(ids.first)
        let leaf = try XCTUnwrap(ids.last)

        XCTAssertEqual(membership.roots, [root])
        XCTAssertTrue(membership.contains(leaf))
        XCTAssertEqual(membership.parent(of: leaf), ids[count - 2])
        XCTAssertEqual(membership.ancestors(of: leaf), Array(ids.dropLast().reversed()))
        XCTAssertEqual(membership.ancestors(of: root), [])
        XCTAssertEqual(membership.descendants(of: root), Array(ids.dropFirst()))
        XCTAssertEqual(membership.descendants(of: leaf), [])
        XCTAssertTrue(membership.isAncestor(root, of: leaf))
        XCTAssertFalse(membership.isAncestor(leaf, of: root))
        XCTAssertFalse(membership.isAncestor(leaf, of: leaf))
    }

    func testDuplicateIDDiagnosticPrecedesReferenceFailures() {
        let nodes: [Node] = [
            .init(id: "dangling", parentID: "absent"),
            .init(id: "repeat"),
            .init(id: "repeat", parentID: "repeat"),
            .init(id: "dangling")
        ]
        assertInvalid(nodes, code: "duplicateNodeID", index: 2, owner: "repeat", field: "id")
    }

    func testEmptyForestAndIndependentRoots() throws {
        let empty = try BranchMembership(nodes: [])
        XCTAssertEqual(empty.roots, [])
        assertUnknown("missing", in: empty)

        let forest = try BranchMembership(nodes: [
            .init(id: "zulu"), .init(id: "child", parentID: "alpha"), .init(id: "alpha")
        ])
        XCTAssertEqual(forest.roots, ["alpha", "zulu"])
        XCTAssertTrue(forest.contains("zulu"))
        XCTAssertNil(forest.parent(of: "zulu"))
        XCTAssertEqual(forest.ancestors(of: "zulu"), [])
        XCTAssertEqual(forest.descendants(of: "zulu"), [])
        XCTAssertEqual(forest.descendants(of: "alpha"), ["child"])
        XCTAssertEqual(forest.ancestors(of: "child"), ["alpha"])
        XCTAssertTrue(forest.isAncestor("alpha", of: "child"))
        XCTAssertFalse(forest.isAncestor("zulu", of: "child"))
        XCTAssertFalse(forest.isAncestor("alpha", of: "alpha"))
        XCTAssertFalse(forest.isAncestor("child", of: "missing"))
        XCTAssertFalse(forest.isAncestor("missing", of: "child"))
        assertUnknown("missing", in: forest)
    }

    func testExpandedFixtureInBothOrdersWithOptionalExtinctBranch() throws {
        let extinct = Example.optionalExtinctBranch
        let base = Example.nodes.map { Node(id: $0.id, parentID: $0.parentID) }
        let expanded = base + [Node(id: extinct.id, parentID: extinct.parentID)]
        let expectedExpanded = Example.expectedMembership.merging([extinct.id: Example.expectedExtinctMembership]) { _, added in
            added
        }
        var expectedExtinctDescendants = Example.expectedDescendants
        expectedExtinctDescendants["aven", default: []].insert(extinct.id)
        expectedExtinctDescendants["aven-east", default: []].insert(extinct.id)
        try [base, Array(base.reversed())].forEach { nodes in
            let membership = try BranchMembership(nodes: nodes)
            assertMembership(membership, matches: Example.expectedMembership)
            assertDescendantSets(membership, matches: Example.expectedDescendants)
            assertUnknown(extinct.id, in: membership)
        }
        try [expanded, Array(expanded.reversed())].forEach { nodes in
            let membership = try BranchMembership(nodes: nodes)
            assertMembership(membership, matches: expectedExpanded)
            assertDescendantSets(membership, matches: expectedExtinctDescendants)
        }
    }

    func testReferencesRejectTheFirstAuthoredFailureBeforeCycleAnalysis() {
        let selfParent = Node(id: "self-parent", parentID: "self-parent")
        let missingParent = Node(id: "dangling", parentID: "absent")
        let first = Node(id: "first", parentID: "second")
        let second = Node(id: "second", parentID: "first")
        assertInvalid([first, second, selfParent, missingParent], code: "selfParent", index: 2, owner: "self-parent")
        assertInvalid([first, second, missingParent, selfParent], code: "missingParent", index: 2, owner: "dangling")
    }

    func testSeededForestsAgreeWithReferenceAfterShuffling() throws {
        try (0..<12).forEach { seed in
            var random = ForestRandom(state: UInt64(seed))
            // Decouple lexical ID order from the order used to assign parents.
            let ids = (0..<73).map { "branch-\($0 * 37 % 73)" }
            let reference = ids.enumerated().reduce(into: [String: Example.Membership]()) { memberships, item in
                let (index, id) = item
                if index < 3 || Int.random(in: 0..<7, using: &random) == 0 {
                    memberships[id] = .init()
                } else {
                    let parent = ids[Int.random(in: 0..<index, using: &random)]
                    memberships[id] = .init(parentID: parent, ancestors: [parent] + memberships[parent, default: .init()].ancestors)
                }
            }
            let authored = ids.map { Node(id: $0, parentID: reference[$0]?.parentID) }
            let shuffled = authored.shuffled(using: &random)
            try [authored, shuffled].forEach { nodes in
                let membership = try BranchMembership(nodes: nodes)
                assertMembership(membership, matches: reference, context: "seed \(seed)")
                assertUnknown("unknown-branch", in: membership)
            }
        }
    }
}

private extension T01MembershipTests {
    typealias Example = ExpandedTreeExamples
    typealias Node = BranchMembership.Node

    func assertDescendantSets(
        _ membership: BranchMembership,
        matches expected: [String: Set<String>],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        expected.forEach { id, descendants in
            XCTAssertEqual(Set(membership.descendants(of: id) ?? []), descendants, id, file: file, line: line)
        }
    }

    func assertInvalid(
        _ nodes: [Node],
        code: String,
        index: Int,
        owner: String,
        field: String = "parentID",
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try BranchMembership(nodes: nodes), file: file, line: line) {
            guard let error = $0 as? GenerationError else {
                XCTFail("Unexpected error \($0)", file: file, line: line)
                return
            }
            XCTAssertEqual(error.code, code, file: file, line: line)
            XCTAssertEqual(error.category, .input, file: file, line: line)
            XCTAssertEqual(error.operation, "validateBranchMembership", file: file, line: line)
            XCTAssertEqual(error.ownerID, owner, file: file, line: line)
            XCTAssertEqual(error.path, ["nodes", String(index), field], file: file, line: line)
        }
    }

    func assertMembership(
        _ membership: BranchMembership,
        matches expected: [String: Example.Membership],
        context: String = "",
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let roots = expected.keys.filter { expected[$0]?.parentID == nil }.sorted()
        XCTAssertEqual(membership.roots, roots, context, file: file, line: line)
        // Sorting complete ancestry paths gives preorder without walking child lists.
        let path: (String) -> [String] = { id in
            Array(expected[id, default: .init()].ancestors.reversed()) + [id]
        }
        let preorder = expected.keys.sorted { path($0).lexicographicallyPrecedes(path($1)) }
        preorder.forEach { id in
            let reference = expected[id, default: .init()]
            let ancestors = Set(reference.ancestors)
            let descendants = preorder.filter { expected[$0]?.ancestors.contains(id) == true }
            let detail = "\(context) \(id)"
            XCTAssertTrue(membership.contains(id), detail, file: file, line: line)
            XCTAssertEqual(membership.parent(of: id), reference.parentID, detail, file: file, line: line)
            XCTAssertEqual(membership.ancestors(of: id), reference.ancestors, detail, file: file, line: line)
            XCTAssertEqual(membership.descendants(of: id), descendants, detail, file: file, line: line)
            preorder.forEach { candidate in
                XCTAssertEqual(
                    membership.isAncestor(candidate, of: id), ancestors.contains(candidate),
                    "\(detail) via \(candidate)", file: file, line: line
                )
            }
        }
    }

    func assertUnknown(
        _ id: String,
        in membership: BranchMembership,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertFalse(membership.contains(id), file: file, line: line)
        XCTAssertNil(membership.parent(of: id), file: file, line: line)
        XCTAssertNil(membership.ancestors(of: id), file: file, line: line)
        XCTAssertNil(membership.descendants(of: id), file: file, line: line)
        XCTAssertFalse(membership.isAncestor(id, of: id), file: file, line: line)
    }
}

private struct ForestRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state = state &* 2_862_933_555_777_941_757 &+ 3_037_000_493
        return state
    }
}

