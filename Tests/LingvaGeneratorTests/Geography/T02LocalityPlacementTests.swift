import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02LocalityPlacementTests: XCTestCase {
    func testAuthoredPlacementUsesStableIDsIndependentlyOfNamesAndAncestry() throws {
        let nodes = ExpandedTreeExamples.nodes
        let membership = try BranchMembership(nodes: nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        let meadowFord = "luma-meadow-ford"
        let ridgeFord = "luma-ridge-ford"
        let bend = "luma-meadow-bend"
        let inlet = "sola-inlet"
        let shore = "sola-shore"
        let eligible: Set<String> = [meadowFord, ridgeFord, bend, inlet, shore]
        let authorOrder = [[bend, meadowFord], [ridgeFord], [inlet, shore]]
        let reverseOrder = authorOrder.reversed().map { Array($0.reversed()) }

        XCTAssertEqual(Set(nodes.filter { $0.name == "Ford" }.map(\.id)), [meadowFord, ridgeFord])
        XCTAssertEqual(membership.ancestors(of: meadowFord), ["luma-meadow", "luma", "aven-west", "aven"])
        XCTAssertEqual(membership.ancestors(of: inlet), ["sola"])

        try [authorOrder, reverseOrder].enumerated().forEach { offset, blocks in
            let bridge: LocalityPlacement.Pair = offset == 0 ? (meadowFord, inlet) : (inlet, meadowFord)
            let placement = try LocalityPlacement(eligibleIDs: eligible, blocks: blocks, inclusions: [bridge])
            XCTAssertEqual(placement.blocks, blocks)
            XCTAssertEqual(placement.status(of: meadowFord), .placed(blockIndex: offset == 0 ? 0 : 2,
                                                                     localityIndex: offset == 0 ? 1 : 0))
            XCTAssertEqual(placement.neighbours(of: meadowFord), [bend, inlet])
            XCTAssertEqual(placement.neighbours(of: ridgeFord), [])
            XCTAssertEqual(placement.neighbours(of: inlet), [meadowFord, shore])
            XCTAssertNil(placement.status(of: "aven"))
            XCTAssertNil(placement.status(of: "Ford"))
        }
    }

    func testEmptyAndPartialFramesDistinguishUnknownUnplacedAndUnconnected() throws {
        let empty = try LocalityPlacement(eligibleIDs: [], blocks: [])
        XCTAssertTrue(empty.blocks.isEmpty)
        XCTAssertTrue(empty.pairs.isEmpty)
        XCTAssertNil(empty.status(of: "a"))
        XCTAssertNil(empty.neighbours(of: "a"))

        let omittedPositions = try LocalityPlacement(eligibleIDs: ["a"], blocks: [])
        XCTAssertEqual(omittedPositions.status(of: "a"), .unplaced)
        XCTAssertEqual(omittedPositions.neighbours(of: "a"), [])

        let blocks = [[], ["a"], []]
        let partial = try LocalityPlacement(eligibleIDs: ["a", "b", "c"], blocks: blocks, inclusions: [("c", "b")])
        XCTAssertEqual(partial.blocks, blocks)
        XCTAssertEqual(partial.status(of: "a"), .placed(blockIndex: 1, localityIndex: 0))
        XCTAssertEqual(partial.neighbours(of: "a"), [])
        XCTAssertEqual(partial.status(of: "b"), .unplaced)
        XCTAssertEqual(partial.neighbours(of: "b"), ["c"])
        XCTAssertEqual(partial.status(of: "c"), .unplaced)
        XCTAssertEqual(partial.neighbours(of: "c"), ["b"])
        XCTAssertNil(partial.neighbours(of: "foreign"))
    }

    func testExcludedEdgesLeaveGapsAndAuthoredPairsCoalesceInTraversalOrder() throws {
        let placement = try LocalityPlacement(
            eligibleIDs: ["a", "b", "c", "d", "e", "f"],
            blocks: [["c", "b", "a"], ["e", "d"], ["f"]],
            inclusions: [("d", "e"), ("f", "b"), ("b", "f"), ("a", "d")],
            exclusions: [("a", "b"), ("b", "a"), ("f", "e")]
        )
        XCTAssertEqual(placement.pairs.map { [$0.first, $0.second] }, [["b", "c"], ["d", "e"], ["b", "f"], ["a", "d"]])
        XCTAssertEqual(placement.neighbours(of: "a"), ["d"])
        XCTAssertEqual(placement.neighbours(of: "b"), ["c", "f"])
        XCTAssertEqual(placement.neighbours(of: "c"), ["b"])
        XCTAssertEqual(placement.neighbours(of: "e"), ["d"])
    }

    func testFrameFailuresReportTheFirstOffendingAuthoredPosition() throws {
        let cases: [(blocks: [[String]], code: String, block: String, slot: String)] = [
            ([["a", "foreign"], ["a"]], "ineligibleLocality", "0", "1"),
            ([["a", "b", "c"], ["d", "b", "e"]], "duplicateLocality", "1", "1"),
            ([["a", "b", "c", "b", "d"]], "duplicateLocality", "0", "3"),
            ([[], ["a"], [], ["foreign", "a"]], "ineligibleLocality", "3", "0"),
            ([["é"], ["e\u{301}"]], "duplicateLocality", "1", "0")
        ]

        try cases.forEach { row in
            XCTAssertThrowsError(try LocalityPlacement(eligibleIDs: ["a", "b", "c", "d", "e", "é"], blocks: row.blocks)) {
                let error = $0 as? GenerationError
                XCTAssertEqual(error?.category, .input)
                XCTAssertEqual(error?.operation, "validate")
                XCTAssertEqual(error?.code, row.code)
                XCTAssertEqual(error?.path, ["placement", "blocks", row.block, "localityIDs", row.slot])
            }
        }
    }

    func testOverrideFailuresKeepAuthoredIndicesAndEndpointOrientation() throws {
        let cases: [(pair: LocalityPlacement.Pair, code: String, field: String)] = [
            (("foreign", "a"), "ineligibleNeighbourEndpoint", "first"),
            (("a", "foreign"), "ineligibleNeighbourEndpoint", "second"),
            (("foreign", "foreign"), "ineligibleNeighbourEndpoint", "first"),
            (("a", "a"), "selfNeighbour", "second")
        ]
        try [true, false].forEach { isInclusion in
            try cases.forEach { row in
                let pairs: [LocalityPlacement.Pair] = [("b", "c"), ("c", "b"), row.pair, ("z", "z")]
                XCTAssertThrowsError(try LocalityPlacement(
                    eligibleIDs: ["a", "b", "c"], blocks: [["a"]],
                    inclusions: isInclusion ? pairs : [], exclusions: isInclusion ? [] : pairs
                )) {
                    let error = $0 as? GenerationError
                    XCTAssertEqual(error?.category, .input)
                    XCTAssertEqual(error?.operation, "validate")
                    XCTAssertEqual(error?.code, row.code)
                    XCTAssertEqual(error?.path, ["placement", isInclusion ? "inclusions" : "exclusions", "2", row.field])
                }
            }
        }
    }

    func testReversedOverridesConflictAtTheFirstConflictingInclusion() {
        XCTAssertThrowsError(try LocalityPlacement(
            eligibleIDs: ["a", "b", "c", "d"], blocks: [["a", "b"]],
            inclusions: [("c", "d"), ("b", "a"), ("a", "c")], exclusions: [("a", "c"), ("a", "b")]
        )) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.code, "conflictingLocalityPair")
            XCTAssertEqual(error?.path, ["placement", "inclusions", "1"])
        }
    }

    func testSmallFramesAndOverridesAgreeWithDirectPairScans() throws {
        let ids = ["a", "b", "c"]
        let possiblePairs: [LocalityPlacement.Pair] = [("a", "b"), ("a", "c"), ("b", "c")]
        let frames = (0..<(1 << ids.count)).flatMap { mask in
            Self.frames(for: ids.enumerated().compactMap { mask & (1 << $0.offset) == 0 ? nil : $0.element })
        }
        XCTAssertEqual(frames.count, 40)

        try frames.forEach { blocks in
            try (0..<(1 << possiblePairs.count)).forEach { includeMask in
                try (0..<(1 << possiblePairs.count)).forEach { excludeMask in
                    let inclusions = possiblePairs.enumerated().compactMap {
                        includeMask & (1 << $0.offset) == 0 ? nil : ($0.element.second, $0.element.first)
                    }
                    let exclusions = possiblePairs.enumerated().compactMap {
                        excludeMask & (1 << $0.offset) == 0 ? nil : $0.element
                    }
                    let conflicts = inclusions.firstIndex { first, second in
                        exclusions.contains { $0.first == second && $0.second == first }
                    }
                    if let conflicts {
                        XCTAssertThrowsError(try LocalityPlacement(
                            eligibleIDs: Set(ids), blocks: blocks, inclusions: inclusions, exclusions: exclusions
                        )) {
                            XCTAssertEqual(($0 as? GenerationError)?.path, ["placement", "inclusions", String(conflicts)])
                        }
                    } else {
                        let placement = try LocalityPlacement(
                            eligibleIDs: Set(ids), blocks: blocks, inclusions: inclusions, exclusions: exclusions
                        )
                        ids.forEach { first in
                            let expected = ids.filter { second in
                                let included = inclusions.contains { Set([$0.0, $0.1]) == Set([first, second]) }
                                let excluded = exclusions.contains { Set([$0.first, $0.second]) == Set([first, second]) }
                                return included || (!excluded && blocks.contains { block in
                                    guard let a = block.firstIndex(of: first), let b = block.firstIndex(of: second) else {
                                        return false
                                    }
                                    return abs(a - b) == 1
                                })
                            }
                            XCTAssertEqual(placement.neighbours(of: first), Set(expected), "\(blocks), \(includeMask), \(excludeMask)")
                        }
                    }
                }
            }
        }
    }

    func testSparseBlocksAndManualLinksAtScale() throws {
        let ids = (0..<32_768).map { "locality-\($0)" }
        let blocks = stride(from: 0, to: 16_384, by: 4).map { Array(ids[$0..<($0 + 4)]) }
        let hub = ids[20_000]
        let manual: [LocalityPlacement.Pair] = ids[21_000..<25_096].map { (hub, $0) }
        let exclusions: [LocalityPlacement.Pair] = blocks.map { ($0[2], $0[1]) }
        let placement = try LocalityPlacement(
            eligibleIDs: Set(ids), blocks: blocks,
            inclusions: manual + manual.reversed().map { ($0.second, $0.first) }, exclusions: exclusions
        )
        XCTAssertEqual(placement.pairs.count, 12_288)
        XCTAssertEqual(placement.status(of: ids[16_383]), .placed(blockIndex: 4_095, localityIndex: 3))
        XCTAssertEqual(placement.neighbours(of: ids[1]), [ids[0]])
        XCTAssertEqual(placement.neighbours(of: ids[2]), [ids[3]])
        XCTAssertEqual(placement.status(of: hub), .unplaced)
        XCTAssertEqual(placement.neighbours(of: hub), Set(ids[21_000..<25_096]))
        XCTAssertEqual(placement.neighbours(of: ids[25_096]), [])
    }

    func testValidationChecksPositionsAndEndpointsBeforePairConflicts() {
        let eligible: Set<String> = ["a", "b"]
        let validPair: LocalityPlacement.Pair = ("b", "a")
        let foreignPair: LocalityPlacement.Pair = ("b", "foreign")
        XCTAssertThrowsError(try LocalityPlacement(
            eligibleIDs: eligible, blocks: [["foreign"]], inclusions: [foreignPair], exclusions: [foreignPair]
        )) {
            XCTAssertEqual(($0 as? GenerationError)?.path, ["placement", "blocks", "0", "localityIDs", "0"])
        }
        XCTAssertThrowsError(try LocalityPlacement(
            eligibleIDs: eligible, blocks: [], inclusions: [foreignPair], exclusions: [foreignPair]
        )) {
            XCTAssertEqual(($0 as? GenerationError)?.path, ["placement", "exclusions", "0", "second"])
        }
        XCTAssertThrowsError(try LocalityPlacement(
            eligibleIDs: eligible, blocks: [], inclusions: [validPair, foreignPair], exclusions: [validPair]
        )) {
            XCTAssertEqual(($0 as? GenerationError)?.path, ["placement", "inclusions", "1", "second"])
        }
    }
}

private extension T02LocalityPlacementTests {
    /// All ordered partitions of the selected IDs, with each ID appearing once.
    static func frames(for ids: [String]) -> [[[String]]] {
        guard !ids.isEmpty else { return [[]] }
        return ids.indices.flatMap { index in
            var tail = ids
            let id = tail.remove(at: index)
            return frames(for: tail).flatMap { blocks -> [[[String]]] in
                let separate = [[id]] + blocks
                guard let first = blocks.first else { return [separate] }
                return [separate, [[id] + first] + blocks.dropFirst()]
            }
        }
    }
}
