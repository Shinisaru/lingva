import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02NeighbourTests: XCTestCase {
    func testChainsReturnOnlyImmediateNeighboursAndDeduplicatePairs() throws {
        let pairs: [NeighbourIndex.Pair] = [("a", "b"), ("b", "c"), ("b", "a"), ("a", "b")]
        let index = try NeighbourIndex(eligibleIDs: ["a", "b", "c", "isolated"], pairs: pairs)
        XCTAssertEqual(index.neighbours(of: "a"), ["b"])
        XCTAssertEqual(index.neighbours(of: "b"), ["a", "c"])
        XCTAssertEqual(index.neighbours(of: "c"), ["b"])
        XCTAssertEqual(index.neighbours(of: "isolated"), [])
    }

    func testEmptyAndIsolatedMembershipStaysIndependentOfAdjacency() throws {
        let empty = try NeighbourIndex(eligibleIDs: [], pairs: [])
        XCTAssertFalse(empty.contains("isolated"))
        XCTAssertNil(empty.neighbours(of: "isolated"))

        let isolated = try NeighbourIndex(eligibleIDs: ["isolated"], pairs: [])
        XCTAssertTrue(isolated.contains("isolated"))
        XCTAssertEqual(isolated.neighbours(of: "isolated"), [])
        XCTAssertFalse(isolated.contains("unknown"))
        XCTAssertNil(isolated.neighbours(of: "unknown"))
    }

    func testExpandedTreeQueriesKeepRepeatedLabelsAndCrossRootLinksSeparate() throws {
        let nodes = ExpandedTreeExamples.nodes
        let pairs: [NeighbourIndex.Pair] = ExpandedTreeExamples.neighbours.map { ($0.first, $0.second) }
        let orderings = [pairs, pairs.reversed().map { ($0.second, $0.first) }]

        try orderings.forEach { ordered in
            let index = try NeighbourIndex(eligibleIDs: Set(nodes.map(\.id)), pairs: ordered)
            nodes.forEach { node in
                XCTAssertTrue(index.contains(node.id))
                XCTAssertEqual(index.neighbours(of: node.id), ExpandedTreeExamples.expectedNeighbours[node.id, default: []], node.id)
            }
            let fords = nodes.filter { $0.name == "Ford" }
            XCTAssertEqual(Set(fords.map(\.id)), ["luma-meadow-ford", "luma-ridge-ford"])
            XCTAssertEqual(index.neighbours(of: "luma-meadow-ford"), ["sola-inlet"])
            XCTAssertEqual(index.neighbours(of: "luma-ridge-ford"), ["luma-meadow-bend"])
            XCTAssertFalse(index.contains("Ford"))
            XCTAssertNil(index.neighbours(of: "Ford"))
            XCTAssertEqual(index.neighbours(of: "sola"), [])
            XCTAssertEqual(index.neighbours(of: "sola-inlet"), ["luma-meadow-ford"])
        }
    }

    func testIndexedDiagnosticsForForeignEndpointsAndSelfPairs() throws {
        let eligible: Set<String> = ["luma-meadow-ford", "sola-inlet", "tari"]
        let valid: NeighbourIndex.Pair = ("luma-meadow-ford", "sola-inlet")
        let cases: [(pair: NeighbourIndex.Pair, code: String, field: String)] = [
            (("aven", "tari"), "ineligibleNeighbourEndpoint", "first"),
            (("tari", "aven"), "ineligibleNeighbourEndpoint", "second"),
            (("aven", "luma"), "ineligibleNeighbourEndpoint", "first"),
            (("tari", "tari"), "selfNeighbour", "second"),
            (("aven", "aven"), "ineligibleNeighbourEndpoint", "first")
        ]
        try cases.forEach { row in
            XCTAssertThrowsError(try NeighbourIndex(eligibleIDs: eligible, pairs: [valid, row.pair, ("unknown", "unknown")])) {
                let error = $0 as? GenerationError
                XCTAssertEqual(error?.category, .input)
                XCTAssertEqual(error?.operation, "validate")
                XCTAssertEqual(error?.code, row.code)
                XCTAssertEqual(error?.path, ["neighbours", "1", row.field])
                if row.code == "ineligibleNeighbourEndpoint" {
                    let expected = row.field == "first" ? row.pair.first : row.pair.second
                    XCTAssertTrue(error?.reason.contains("`\(expected)`") == true)
                }
            }
        }
    }

    func testSmallGraphsAgreeWithDirectPairScans() throws {
        let ids = (0..<5).map { "node-\($0)" }
        let eligible = Set(ids)
        let possiblePairs: [NeighbourIndex.Pair] = ids.indices.flatMap { first in
            ids.dropFirst(first + 1).map { (ids[first], $0) }
        }

        try (0..<(1 << possiblePairs.count)).forEach { mask in
            let pairs = possiblePairs.enumerated().compactMap { mask & (1 << $0.offset) == 0 ? nil : $0.element }
            let redundant = pairs.reversed().map { (first: $0.second, second: $0.first) } + pairs
            let index = try NeighbourIndex(eligibleIDs: eligible, pairs: redundant)
            ids.forEach { id in
                let direct = Set(pairs.compactMap { pair -> String? in
                    if pair.first == id { return pair.second }
                    return pair.second == id ? pair.first : nil
                })
                XCTAssertTrue(index.contains(id), "graph \(mask), \(id)")
                XCTAssertEqual(index.neighbours(of: id), direct, "graph \(mask), \(id)")
            }
        }
    }

    func testSparseInputsRetainUnconnectedEligibleIDs() throws {
        let eligible = Set((0..<8192).map { "id-\($0)" })
        let index = try NeighbourIndex(eligibleIDs: eligible, pairs: [("id-0", "id-8191")])
        XCTAssertEqual(index.neighbours(of: "id-0"), ["id-8191"])
        XCTAssertEqual(index.neighbours(of: "id-8191"), ["id-0"])
        XCTAssertTrue(index.contains("id-4096"))
        XCTAssertEqual(index.neighbours(of: "id-4096"), [])
        XCTAssertFalse(index.contains("id-8192"))
        XCTAssertNil(index.neighbours(of: "id-8192"))
    }
}
