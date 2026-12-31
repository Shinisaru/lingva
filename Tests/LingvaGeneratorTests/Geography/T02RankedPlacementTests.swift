import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02RankedPlacementTests: XCTestCase {
    func testAuthoredBlocksKeepTheirOrderAndEmptyPositions() throws {
        let blocks = [[], ["c", "a", "b"], [], ["d"]]
        let result = try RankedPlacement(
            eligibleIDs: ["a", "b", "c", "d", "e"], blocks: blocks, ordering: .exact,
            inclusions: [("a", "c"), ("e", "d")]
        )

        XCTAssertEqual(result.placement.blocks, blocks)
        XCTAssertEqual(result.placement.status(of: "c"), .placed(blockIndex: 1, localityIndex: 0))
        XCTAssertEqual(result.placement.status(of: "e"), .unplaced)
        XCTAssertNil(result.placement.status(of: "foreign"))
        XCTAssertEqual(result.placement.neighbours(of: "e"), ["d"])
        XCTAssertEqual(result.pairs, [
            edge("a", "c", [.consecutive, .explicitlyIncluded]),
            edge("a", "b", [.consecutive]),
            edge("d", "e", [.explicitlyIncluded])
        ])

        let empty = try RankedPlacement(eligibleIDs: ["a"], blocks: [], ordering: .exact)
        XCTAssertEqual(empty.placement.blocks, [])
        XCTAssertEqual(empty.pairs, [])
        XCTAssertEqual(empty.placement.neighbours(of: "a"), [])
        XCTAssertEqual(empty.placement.status(of: "a"), .unplaced)
    }

    func testBothReasonsUseFinalPositionsAndExplicitLinks() throws {
        let blocks = [["a", "b", "c", "d"], ["island"]]
        let ranks: [String: UInt64] = ["d": 0, "c": 1, "a": 2, "b": 3, "island": 0]
        let (result, trace) = try replay(
            eligibleIDs: Set(ranks.keys), blocks: blocks, ranks: ranks,
            inclusions: [("d", "c"), ("c", "d"), ("b", "a"), ("b", "d")],
            exclusions: [("a", "c")]
        )
        XCTAssertEqual(trace, ["a", "b", "c", "d", "island"])
        XCTAssertEqual(result.placement.blocks, [["d", "c", "a", "b"], ["island"]])
        XCTAssertEqual(result.placement.neighbours(of: "c"), ["d"])
        XCTAssertEqual(result.placement.neighbours(of: "island"), [])
        XCTAssertEqual(result.pairs, [
            edge("c", "d", [.consecutive, .explicitlyIncluded]),
            edge("a", "b", [.consecutive, .explicitlyIncluded]),
            edge("b", "d", [.explicitlyIncluded])
        ])

        let (reordered, _) = try replay(
            eligibleIDs: ["a", "b", "c"], blocks: [["b", "a", "c"]], ranks: ["a": 0, "b": 2, "c": 1],
            inclusions: [("a", "b")]
        )
        XCTAssertEqual(reordered.pairs, [
            edge("a", "c", [.consecutive]), edge("b", "c", [.consecutive]), edge("a", "b", [.explicitlyIncluded])
        ])
    }

    func testEmptyAndPartialRankedFramesOnlyRequestSuppliedIDs() throws {
        let empty = try RankedPlacement(eligibleIDs: ["unplaced"], blocks: [[], []], ordering: .ranked { _ in
            throw ProbeError.unexpectedRank
        })
        XCTAssertEqual(empty.placement.blocks, [[], []])
        XCTAssertEqual(empty.placement.status(of: "unplaced"), .unplaced)
        XCTAssertEqual(empty.pairs, [])

        let (partial, trace) = try replay(
            eligibleIDs: ["island", "other", "unplaced"], blocks: [["island"], [], ["other"]],
            ranks: ["island": UInt64.max, "other": 0], inclusions: [("unplaced", "other")]
        )
        XCTAssertEqual(trace, ["island", "other"])
        XCTAssertEqual(partial.placement.blocks, [["island"], [], ["other"]])
        XCTAssertEqual(partial.placement.neighbours(of: "island"), [])
        XCTAssertEqual(partial.placement.status(of: "unplaced"), .unplaced)
        XCTAssertEqual(partial.pairs, [edge("other", "unplaced", [.explicitlyIncluded])])
    }

    func testProviderFailureStopsWithoutReorderingOrRequestingLaterIDs() throws {
        let blocks = [["b", "a", "c"], ["later"]]
        var trace: [String] = []
        XCTAssertThrowsError(try RankedPlacement(eligibleIDs: ["a", "b", "c", "later"], blocks: blocks, ordering: .ranked {
            trace.append($0)
            if $0 == "a" { throw ProbeError.provider }
            return UInt64.max
        })) {
            XCTAssertEqual($0 as? ProbeError, .provider)
        }
        XCTAssertEqual(trace, ["b", "a"])
        XCTAssertEqual(blocks, [["b", "a", "c"], ["later"]])
    }

    func testRankTiesUseStableIDsAcrossAllPermutations() throws {
        let ranks: [String: UInt64] = ["a": UInt64.max, "b": 7, "c": 7, "d": 0]
        try Self.permutations(["a", "b", "c", "d"]).forEach { permutation in
            let (result, trace) = try replay(eligibleIDs: Set(ranks.keys), blocks: [permutation], ranks: ranks)
            XCTAssertEqual(trace, permutation)
            XCTAssertEqual(result.placement.blocks, [["d", "b", "c", "a"]])
            XCTAssertEqual(result.pairs, [
                edge("b", "d", [.consecutive]), edge("b", "c", [.consecutive]), edge("a", "c", [.consecutive])
            ])
        }
    }

    func testRankedSparseBlocksAndManualStarAtScale() throws {
        let ids = (0..<32_768).map { "locality-\($0)" }
        let blocks = stride(from: 0, to: 16_384, by: 4).map { Array(ids[$0..<($0 + 4)]) }
        let ranks = Dictionary(uniqueKeysWithValues: ids.prefix(16_384).enumerated().map { ($0.element, UInt64(16_384 - $0.offset)) })
        let exclusions: [LocalityPlacement.Pair] = blocks.map { ($0[2], $0[1]) }
        let hub = ids[20_000]
        let inclusions: [LocalityPlacement.Pair] = ids[21_000..<25_096].map { ($0, hub) }
        let (result, trace) = try replay(
            eligibleIDs: Set(ids), blocks: blocks, ranks: ranks, inclusions: inclusions, exclusions: exclusions
        )

        XCTAssertEqual(trace, Array(ids.prefix(16_384)))
        XCTAssertEqual(result.placement.blocks.first, Array(ids[0..<4].reversed()))
        XCTAssertEqual(result.placement.status(of: ids[16_383]), .placed(blockIndex: 4_095, localityIndex: 0))
        XCTAssertEqual(result.pairs.filter { $0.reasons == [.consecutive] }.count, 8_192)
        XCTAssertEqual(result.pairs.filter { $0.reasons == [.explicitlyIncluded] }.count, 4_096)
        XCTAssertEqual(result.placement.neighbours(of: ids[1]), [ids[0]])
        XCTAssertEqual(result.placement.neighbours(of: ids[2]), [ids[3]])
        XCTAssertEqual(result.placement.neighbours(of: hub), Set(ids[21_000..<25_096]))
        XCTAssertEqual(result.placement.status(of: hub), .unplaced)
    }

    func testSameNameLocalitiesAndCanonicalUnicodeUseIDIdentity() throws {
        let fords = ExpandedTreeExamples.nodes.filter { $0.name == "Ford" }.map(\.id)
        XCTAssertEqual(fords, ["luma-meadow-ford", "luma-ridge-ford"])
        let inlet = "sola-inlet"
        let ranks: [String: UInt64] = [fords[0]: 1, fords[1]: 1, "é": 1, inlet: 1]
        let (map, _) = try replay(
            eligibleIDs: Set(ranks.keys), blocks: [[fords[1], fords[0], "é"], [inlet]], ranks: ranks,
            inclusions: [(inlet, fords[0]), ("e\u{301}", fords[1])]
        )
        XCTAssertEqual(map.placement.blocks, [[fords[0], fords[1], "é"], [inlet]])
        XCTAssertEqual(map.placement.neighbours(of: fords[0]), [fords[1], inlet])
        XCTAssertEqual(map.placement.neighbours(of: fords[1]), [fords[0], "é"])
        XCTAssertEqual(map.placement.neighbours(of: inlet), [fords[0]])
        XCTAssertEqual(map.pairs, [
            edge(fords[0], fords[1], [.consecutive]),
            edge(fords[1], "é", [.consecutive, .explicitlyIncluded]),
            edge(fords[0], inlet, [.explicitlyIncluded])
        ])
        XCTAssertNil(map.placement.status(of: "Ford"))
    }

    func testValidationReportsOriginalPositionsBeforeAnyRankRequest() throws {
        let eligible: Set<String> = ["a", "b", "c", "é"]
        let cases: [(
            blocks: [[String]], includes: [LocalityPlacement.Pair], excludes: [LocalityPlacement.Pair],
            code: String, path: [String]
        )] = [
            ([["b", "a"], [], ["c", "foreign"]], [], [], "ineligibleLocality", ["blocks", "2", "localityIDs", "1"]),
            ([["b", "a"], ["c", "a"]], [], [], "duplicateLocality", ["blocks", "1", "localityIDs", "1"]),
            ([["é"], ["e\u{301}"]], [], [], "duplicateLocality", ["blocks", "1", "localityIDs", "0"]),
            ([["b", "a"]], [], [("a", "c"), ("c", "c")], "selfNeighbour", ["exclusions", "1", "second"]),
            ([["b", "a"]], [("a", "c"), ("foreign", "b")], [], "ineligibleNeighbourEndpoint", ["inclusions", "1", "first"]),
            ([["b", "a"]], [("a", "c"), ("b", "a")], [("a", "b")], "conflictingLocalityPair", ["inclusions", "1"])
        ]

        try cases.forEach { row in
            var trace: [String] = []
            let modes: [RankedPlacement.Ordering] = [.exact, .ranked { id in
                trace.append(id)
                return 0
            }]
            try modes.forEach { mode in
                XCTAssertThrowsError(try RankedPlacement(
                    eligibleIDs: eligible, blocks: row.blocks, ordering: mode,
                    inclusions: row.includes, exclusions: row.excludes
                )) {
                    let diagnostic = $0 as? GenerationError
                    XCTAssertEqual(diagnostic?.code, row.code)
                    XCTAssertEqual(diagnostic?.path, ["placement"] + row.path)
                }
                XCTAssertEqual(trace, [])
            }
        }
    }
}

private extension T02RankedPlacementTests {
    enum ProbeError: Error, Equatable {
        case provider
        case unexpectedRank
    }

    static func permutations(_ ids: [String]) -> [[String]] {
        if ids.isEmpty { return [[]] }
        return ids.indices.flatMap { index in
            var tail = ids
            let first = tail.remove(at: index)
            return permutations(tail).map { [first] + $0 }
        }
    }

    func edge(_ first: String, _ second: String, _ reasons: Set<RankedPlacement.Reason>) -> RankedPlacement.PairExplanation {
        .init(first: first, reasons: reasons, second: second)
    }

    func replay(
        eligibleIDs: Set<String>, blocks: [[String]], ranks: [String: UInt64],
        inclusions: [LocalityPlacement.Pair] = [], exclusions: [LocalityPlacement.Pair] = []
    ) throws -> (RankedPlacement, [String]) {
        var trace: [String] = []
        let result = try RankedPlacement(
            eligibleIDs: eligibleIDs, blocks: blocks, ordering: .ranked { id in
                trace.append(id)
                guard let rank = ranks[id] else { throw ProbeError.unexpectedRank }
                return rank
            }, inclusions: inclusions, exclusions: exclusions
        )
        return (result, trace)
    }
}
