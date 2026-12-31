import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02PopulationSharesTests: XCTestCase {
    func testDeepChildFirstChainKeepsEveryAllocation() throws {
        let depth = 25_000
        let nodes = (1...depth).reversed().map { child(String($0), of: String($0 - 1), .weighted(1)) } + [root("0")]
        let results = try Shares.allocate(nodes)
        XCTAssertEqual(results.map(\.id), nodes.map(\.id))
        XCTAssertTrue(results.allSatisfy { $0.populationRootID == "0" && $0.shareOfRoot == Fraction(1, 1) })
        XCTAssertTrue(results.dropLast().allSatisfy { $0.shareOfParent == Fraction(1, 1) })
        XCTAssertNil(results.last?.shareOfParent)
    }

    func testEmptyAndUnsplitPopulations() throws {
        XCTAssertEqual(try Shares.allocate([]), [])
        XCTAssertEqual(try Shares.allocate([root("second"), root("first")]), [
            Allocation(id: "second", populationRootID: "second", shareOfParent: nil, shareOfRoot: .init(1, 1)),
            Allocation(id: "first", populationRootID: "first", shareOfParent: nil, shareOfRoot: .init(1, 1))
        ])
    }

    func testExpandedFixtureAndRevisedMeadowInEachOrder() throws {
        let roots: Set<String> = ["luma", "sola", "tari"]
        let revision = Tree.meadowOverride
        try [false, true].forEach { edited in
            let nodes = try Tree.nodes.compactMap { node -> Shares.Node? in
                if roots.contains(node.id) { return root(node.id) }
                guard let share = Tree.shares[node.id], let parent = node.parentID else { return nil }
                if edited && parent == revision.parentID {
                    if let weight = revision.freeWeights[node.id] {
                        return child(node.id, of: parent, .weighted(weight))
                    }
                    let override = try XCTUnwrap(revision.fixed[node.id])
                    return child(node.id, of: parent, .fixed(.init(override.numerator, override.denominator)))
                }
                return child(node.id, of: parent, .fixed(.init(share.numerator, share.denominator)))
            }
            let expectedLocal = edited ? Tree.shares.merging(Tree.expectedMeadowOverrideShares) { _, revised in revised } : Tree.shares
            let expectedRoot = edited ? Tree.expectedSharesOfPopulationRoot.merging(Tree.expectedMeadowOverrideSharesOfLuma) {
                _, revised in revised
            } : Tree.expectedSharesOfPopulationRoot
            try orders(of: nodes).forEach { order in
                let results = try Shares.allocate(order)
                XCTAssertEqual(results.map(\.id), order.map(\.id))
                try results.forEach { result in
                    if roots.contains(result.id) {
                        XCTAssertEqual(result.populationRootID, result.id)
                        XCTAssertNil(result.shareOfParent)
                        XCTAssertEqual(result.shareOfRoot, .init(1, 1))
                    } else {
                        let immediate = try XCTUnwrap(expectedLocal[result.id])
                        let overall = try XCTUnwrap(expectedRoot[result.id])
                        XCTAssertEqual(result.populationRootID, ["sola-inlet", "sola-shore"].contains(result.id) ? "sola" : "luma")
                        XCTAssertEqual(result.shareOfParent, .init(immediate.numerator, immediate.denominator))
                        XCTAssertEqual(result.shareOfRoot, .init(overall.numerator, overall.denominator))
                    }
                }
            }
        }
    }

    func testGroupErrorsUseOriginalOwnerAndIndex() {
        let base = [child("free", of: "parent", .weighted(1)), root("outside"), root("parent")]
        assertError(base + [child("bad", of: "parent", .fixed(.init(1, 0)))],
                    code: "invalidShare", id: "bad", path: ["nodes", "3", "share", "denominator"])
        assertError(base + [child("bad", of: "parent", .weighted(0))],
                    code: "invalidWeight", id: "bad", path: ["nodes", "3", "weight"])
        assertError(base + [child("fixed", of: "parent", .fixed(.init(1, 1)))],
                    code: "noUnallocatedShare", id: "free", path: ["nodes", "0", "weight"])

        let excessive = [child("tooMuch", of: "parent", .fixed(.init(3, 4))), root("outside"),
                         child("half", of: "parent", .fixed(.init(1, 2))), root("parent")]
        assertError(excessive, code: "excessFixedShares", id: "tooMuch", path: ["nodes", "0", "share"])
        assertError(Array(excessive.reversed()), code: "excessFixedShares", id: "tooMuch", path: ["nodes", "3", "share"])
        assertError([child("half", of: "parent", .fixed(.init(1, 2))), root("outside"), root("parent")],
                    code: "incompleteShares", id: "parent", path: ["nodes", "2"])
    }

    func testNestedPrecisionUsesReducedProductsAndReportsTheChild() throws {
        let maximum = Int.max
        let cancel = [
            child("nested", of: "large", .fixed(.init(1, maximum - 1))),
            child("small", of: "root", .fixed(.init(1, maximum))), root("root"),
            child("complement", of: "large", .fixed(.init(maximum - 2, maximum - 1))),
            child("large", of: "root", .fixed(.init(maximum - 1, maximum)))
        ]
        let result = try Shares.allocate(cancel)
        XCTAssertEqual(result[0].shareOfParent, .init(1, maximum - 1))
        XCTAssertEqual(result[0].shareOfRoot, .init(1, maximum))
        XCTAssertEqual(result[3].shareOfRoot, .init(maximum - 2, maximum))

        let tinyBranch = [child("small", of: "root", .fixed(.init(1, maximum))), root("outside"),
                          root("root"), child("large", of: "root", .fixed(.init(maximum - 1, maximum)))]
        assertError(tinyBranch + [child("limit", of: "small", .weighted(1)), child("peer", of: "small", .weighted(1))],
                    code: "speakerShareLimit", id: "limit", path: ["nodes", "4", "weight"],
                    operation: "multiplySpeakerShares")
        let fixed = [child("limit", of: "small", .fixed(.init(1, 2)))] + tinyBranch
            + [child("peer", of: "small", .fixed(.init(1, 2)))]
        assertError(fixed, code: "speakerShareLimit", id: "limit", path: ["nodes", "0", "share"],
                    operation: "multiplySpeakerShares")
        assertError([root("outside"), child("limit", of: "root", .weighted(maximum)), root("root"),
                     child("peer", of: "root", .weighted(maximum - 1))],
                    code: "speakerShareLimit", id: "limit", path: ["nodes", "1", "weight"],
                    operation: "allocateSpeakerShares")
    }

    func testRecursiveMixedOverridesKeepTheirOwnPopulation() throws {
        let nodes = [
            child("west", of: "main", .weighted(2)), child("deep", of: "north-free", .fixed(.init(3, 5))),
            root("island"), child("north-free", of: "north", .weighted(1)), root("main"),
            child("east", of: "main", .weighted(1)), child("island-dialect", of: "island", .weighted(Int.max)),
            child("north-fixed", of: "north", .fixed(.init(1, 4))), child("north", of: "main", .fixed(.init(2, 5))),
            child("north-other", of: "north", .weighted(2)), child("deep-free", of: "north-free", .weighted(7))
        ]
        let expectedShares: [String: Fraction] = [
            "west": .init(2, 5), "deep": .init(3, 50), "island": .init(1, 1), "north-free": .init(1, 10),
            "main": .init(1, 1), "east": .init(1, 5), "island-dialect": .init(1, 1), "north-fixed": .init(1, 10),
            "north": .init(2, 5), "north-other": .init(1, 5), "deep-free": .init(1, 25)
        ]
        try orders(of: nodes).forEach { order in
            let results = try Shares.allocate(order)
            XCTAssertEqual(results.map(\.id), order.map(\.id))
            XCTAssertEqual(Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0.shareOfRoot) }), expectedShares)
            XCTAssertEqual(results.filter { $0.populationRootID == "island" }.map(\.id).sorted(), ["island", "island-dialect"])
            XCTAssertTrue(results.filter { $0.id != "island" && $0.id != "island-dialect" }.allSatisfy { $0.populationRootID == "main" })
            XCTAssertEqual(results.first { $0.id == "deep" }?.shareOfParent, .init(3, 5))
            XCTAssertEqual(results.first { $0.id == "deep-free" }?.shareOfParent, .init(2, 5))
        }
    }

    func testStructuralErrorsPreserveAuthoredLocations() {
        assertError([root("r"), child("leaf", of: "r", .weighted(1)), root("leaf")],
                    code: "duplicateNodeID", id: "leaf", path: ["nodes", "2", "id"])
        assertError([child("orphan", of: "absent", .weighted(1)), root("r")],
                    code: "missingParent", id: "orphan", path: ["nodes", "0", "parentID"])
        assertError([root("r"), child("self", of: "self", .weighted(1))],
                    code: "selfParent", id: "self", path: ["nodes", "1", "parentID"])
        let cycle = [child("tail", of: "a", .weighted(1)), root("r"),
                     child("b", of: "a", .weighted(1)), child("a", of: "b", .weighted(1))]
        assertError(cycle, code: "branchCycle", id: "a", path: ["nodes", "3", "parentID"])
    }
}

private extension T02PopulationSharesTests {
    typealias Allocation = PopulationShares.Allocation
    typealias Fraction = SpeakerShares.Fraction
    typealias Shares = PopulationShares
    typealias Tree = ExpandedTreeExamples

    func assertError(
        _ nodes: [Shares.Node], code: String, id: String, path: [String], operation: String? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try Shares.allocate(nodes), file: file, line: line) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.code, code, file: file, line: line)
            XCTAssertEqual(failure?.ownerID, id, file: file, line: line)
            XCTAssertEqual(failure?.path, path, file: file, line: line)
            if let operation { XCTAssertEqual(failure?.operation, operation, file: file, line: line) }
        }
    }

    func child(_ id: String, of parent: String, _ request: SpeakerShares.Request) -> Shares.Node {
        Shares.Node(id: id, placement: .child(parentID: parent, request: request))
    }

    func orders(of nodes: [Shares.Node]) -> [[Shares.Node]] {
        let evens = stride(from: 0, to: nodes.count, by: 2).map { nodes[$0] }
        let odds = stride(from: 1, to: nodes.count, by: 2).map { nodes[$0] }
        return [nodes, Array(nodes.reversed()), odds + evens]
    }

    func root(_ id: String) -> Shares.Node {
        Shares.Node(id: id, placement: .root)
    }
}
