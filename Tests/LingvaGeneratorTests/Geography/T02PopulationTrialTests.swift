import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02PopulationTrialTests: XCTestCase {
    func testAllBoundedWeightCombinationsInNestedMixedGroups() throws {
        let nodes = [
            child("upper", "west", .automatic), child("west", "main", .automatic),
            root("island"), child("hand", "west", .weighted(2)), child("east", "main", .automatic),
            child("locked", "main", .fixed(.init(1, 3))), root("main"),
            child("class", "main", .languageClass(.small)), child("lower", "west", .automatic),
            child("manual", "west", .fixed(.init(2, 5)))
        ]
        let automatic = ["west", "east", "lower", "upper"]
        try (0..<256).forEach { tape in
            let weights = (0..<4).map { ((tape >> (2 * $0)) & 3) + 1 }
            let ranks = Dictionary(uniqueKeysWithValues: zip(automatic, weights.map { UInt64($0 - 1) }))
            let (west, east, lower, upper) = (weights[0], weights[1], weights[2], weights[3])
            let mainTotal = west + east + 1
            let westTotal = lower + upper + 2
            let expected: [String: (Fraction, Fraction, Int?)] = [
                "west": (reduced(2 * west, 3 * mainTotal), reduced(2 * west, 3 * mainTotal), west),
                "east": (reduced(2 * east, 3 * mainTotal), reduced(2 * east, 3 * mainTotal), east),
                "class": (reduced(2, 3 * mainTotal), reduced(2, 3 * mainTotal), 1),
                "locked": (.init(1, 3), .init(1, 3), nil),
                "manual": (.init(2, 5), reduced(4 * west, 15 * mainTotal), nil),
                "lower": (reduced(3 * lower, 5 * westTotal), reduced(2 * west * lower, 5 * mainTotal * westTotal), lower),
                "upper": (reduced(3 * upper, 5 * westTotal), reduced(2 * west * upper, 5 * mainTotal * westTotal), upper),
                "hand": (reduced(6, 5 * westTotal), reduced(4 * west, 5 * mainTotal * westTotal), 2)
            ]
            try orders(nodes).forEach { order in
                let (allocations, trace) = try replay(order, ranks: ranks)
                XCTAssertEqual(trace, order.map(\.id).filter { ranks[$0] != nil }.map { .init(bound: 4, id: $0) })
                XCTAssertEqual(allocations.map(\.shares.id), order.map(\.id))
                try allocations.forEach { row in
                    let id = row.shares.id
                    if id == "main" || id == "island" {
                        XCTAssertEqual(row.shares.populationRootID, id)
                        XCTAssertNil(row.shares.shareOfParent)
                        XCTAssertEqual(row.shares.shareOfRoot, .init(1, 1))
                        XCTAssertNil(row.weight)
                    } else {
                        let entry = try XCTUnwrap(expected[id])
                        XCTAssertEqual(row.shares.populationRootID, "main")
                        XCTAssertEqual(row.shares.shareOfParent, entry.0)
                        XCTAssertEqual(row.shares.shareOfRoot, entry.1)
                        XCTAssertEqual(row.weight, entry.2)
                    }
                }
            }
        }
    }

    func testDeterministicPrecisionFailurePrecedesUnrelatedRanks() throws {
        let maximum = Int.max
        let forest = [
            child("auto", "other", .automatic), root("other"), root("main"),
            child("tiny", "main", .fixed(.init(1, maximum))),
            child("large", "main", .fixed(.init(maximum - 1, maximum))),
            child("first", "tiny", .fixed(.init(1, 2))), child("second", "tiny", .fixed(.init(1, 2)))
        ]
        try checkFailure(
            forest, code: "speakerShareLimit", owner: "first", path: ["nodes", "5", "share"],
            operation: "multiplySpeakerShares"
        )
    }

    func testEmptyAndUnsplitPopulationsAndSoleAutomaticSibling() throws {
        let (empty, reads) = try replay([], ranks: [:])
        XCTAssertTrue(empty.isEmpty)
        XCTAssertTrue(reads.isEmpty)

        let (rows, trace) = try replay(
            [child("unit", "parent", .automatic), root("other"), root("parent")], ranks: ["unit": 3]
        )
        XCTAssertEqual(trace, [.init(bound: 4, id: "unit")])
        XCTAssertEqual(rows.map(\.weight), [4, nil, nil])
        XCTAssertEqual(rows.map(\.shares.shareOfRoot), [.init(1, 1), .init(1, 1), .init(1, 1)])
        XCTAssertEqual(rows.map(\.shares.shareOfParent), [.init(1, 1), nil, nil])
        XCTAssertEqual(rows.map(\.shares.populationRootID), ["parent", "other", "parent"])
    }

    func testExpandedFixtureAndMixedMeadowAllocation() throws {
        let roots: Set<String> = ["luma", "sola", "tari"]
        try [false, true].forEach { mixed in
            let nodes = Tree.nodes.compactMap { node -> Trial.Node? in
                if roots.contains(node.id) { return root(node.id) }
                guard let share = Tree.shares[node.id], let parent = node.parentID else { return nil }
                switch node.id {
                case "luma-meadow-ford" where mixed: return child(node.id, parent, .fixed(.init(2, 5)))
                case "luma-meadow-plain" where mixed: return child(node.id, parent, .weighted(1))
                case "luma-meadow-bend" where mixed: return child(node.id, parent, .automatic)
                default: return child(node.id, parent, .fixed(.init(share.numerator, share.denominator)))
                }
            }
            let ranks: [String: UInt64] = mixed ? ["luma-meadow-bend": 1] : [:]
            let expectedDirect = mixed ? Tree.shares.merging(Tree.expectedMeadowOverrideShares) { _, override in override } : Tree.shares
            let expectedRoot = mixed ? Tree.expectedSharesOfPopulationRoot.merging(Tree.expectedMeadowOverrideSharesOfLuma) {
                _, override in override
            } : Tree.expectedSharesOfPopulationRoot
            try orders(nodes).forEach { order in
                let (rows, trace) = try replay(order, ranks: ranks)
                XCTAssertEqual(rows.map(\.shares.id), order.map(\.id))
                XCTAssertEqual(trace, mixed ? [.init(bound: 4, id: "luma-meadow-bend")] : [])
                try rows.forEach { row in
                    let id = row.shares.id
                    if roots.contains(id) {
                        XCTAssertEqual(row.shares.populationRootID, id)
                        XCTAssertNil(row.shares.shareOfParent)
                        XCTAssertNil(row.weight)
                    } else {
                        let direct = try XCTUnwrap(expectedDirect[id])
                        let effective = try XCTUnwrap(expectedRoot[id])
                        XCTAssertEqual(row.shares.shareOfParent, .init(direct.numerator, direct.denominator))
                        XCTAssertEqual(row.shares.shareOfRoot, .init(effective.numerator, effective.denominator))
                        XCTAssertEqual(row.shares.populationRootID, id.hasPrefix("sola-") ? "sola" : "luma")
                        let expectedWeight = mixed ? ["luma-meadow-plain": 1, "luma-meadow-bend": 2][id] : nil
                        XCTAssertEqual(row.weight, expectedWeight)
                    }
                }
            }
        }
    }

    func testFixedInputsAndForestErrorsAreCheckedBeforeDrawing() throws {
        let base = [child("automatic", "main", .automatic), root("main"), root("other")]
        try checkFailure(base + [child("orphan", "unknown", .automatic)], code: "missingParent", owner: "orphan",
                         path: ["nodes", "3", "parentID"], operation: "validateBranchMembership")
        try checkFailure(base + [child("self", "self", .automatic)], code: "selfParent", owner: "self",
                         path: ["nodes", "3", "parentID"], operation: "validateBranchMembership")
        try checkFailure(base + [root("automatic")], code: "duplicateNodeID", owner: "automatic",
                         path: ["nodes", "3", "id"], operation: "validateBranchMembership")
        let cycle = base + [child("a", "b", .automatic), child("b", "a", .automatic)]
        try checkFailure(cycle, code: "branchCycle", owner: "a", path: ["nodes", "3", "parentID"],
                         operation: "validateBranchMembership")
        try checkFailure(base + [child("bad", "other", .fixed(.init(1, 0)))], code: "invalidShare", owner: "bad",
                         path: ["nodes", "3", "share", "denominator"], operation: "allocateSpeakerShares")
        try checkFailure(base + [child("bad", "main", .fixed(.init(5, 4)))], code: "invalidShare", owner: "bad",
                         path: ["nodes", "3", "share", "numerator"], operation: "allocateSpeakerShares")
        try checkFailure(base + [child("bad", "other", .weighted(Int.min))], code: "invalidWeight", owner: "bad",
                         path: ["nodes", "3", "weight"], operation: "allocateSpeakerShares")
        try checkFailure(base + [child("fixed", "other", .fixed(.init(1, 2)))], code: "incompleteShares", owner: "other",
                         path: ["nodes", "2"], operation: "allocateSpeakerShares")
        try checkFailure(base + [child("fixed", "main", .fixed(.init(1, 1)))], code: "noUnallocatedShare",
                         owner: "automatic", path: ["nodes", "0", "weight"], operation: "allocateSpeakerShares")
        let excess = base + [child("first", "main", .fixed(.init(1, 2))), child("last", "main", .fixed(.init(3, 4)))]
        try checkFailure(excess, code: "excessFixedShares", owner: "last", path: ["nodes", "4", "share"],
                         operation: "allocateSpeakerShares")
    }

    func testLanguageClassAndExtremeSuppliedWeightsNeedNoDraws() throws {
        let (rows, trace) = try replay(
            [child("large", "main", .languageClass(.large)), child("fixed", "main", .fixed(.init(1, 5))),
             root("main"), child("small", "main", .languageClass(.small)), child("medium", "main", .languageClass(.medium)),
             child("supplied", "main", .weighted(2)), root("separate")], ranks: [:]
        )
        XCTAssertEqual(trace, [])
        XCTAssertEqual(rows.map(\.weight), [9, nil, nil, 1, 3, 2, nil])
        XCTAssertEqual(rows.map(\.shares.shareOfParent), [
            .init(12, 25), .init(1, 5), nil, .init(4, 75), .init(4, 25), .init(8, 75), nil
        ])
        let (extreme, reads) = try replay(
            [root("p"), child("a", "p", .weighted(Int.max)), child("b", "p", .weighted(Int.max))], ranks: [:]
        )
        XCTAssertTrue(reads.isEmpty)
        XCTAssertEqual(extreme.map(\.weight), [nil, Int.max, Int.max])
        XCTAssertEqual(extreme.map(\.shares.shareOfParent), [nil, .init(1, 2), .init(1, 2)])
    }

    func testPlaceholderPrecisionDoesNotBlockRepresentableRealizedWeights() throws {
        let maximum = Int.max
        let local = [
            root("root"), child("fixed", "root", .fixed(.init(maximum - 3, maximum))),
            child("known", "root", .weighted(1)), child("automatic", "root", .automatic)
        ]
        let nested = [
            root("root"), child("fixed", "root", .fixed(.init(maximum - 3, maximum))),
            child("branch", "root", .fixed(.init(3, maximum))),
            child("known", "branch", .weighted(1)), child("automatic", "branch", .automatic)
        ]
        try [local, nested].forEach { nodes in
            let (rows, trace) = try replay(nodes, ranks: ["automatic": 1])
            XCTAssertEqual(trace, [.init(bound: 4, id: "automatic")])
            XCTAssertEqual(rows.suffix(2).map(\.weight), [1, 2])
            XCTAssertEqual(rows.suffix(2).map(\.shares.shareOfRoot), [.init(1, maximum), .init(2, maximum)])
        }
        try checkFailure(
            local, code: "speakerShareLimit", owner: "known", path: ["nodes", "2", "weight"],
            operation: "allocateSpeakerShares", ranks: ["automatic": 0], reads: ["automatic"]
        )
        try checkFailure(
            nested, code: "speakerShareLimit", owner: "known", path: ["nodes", "3", "weight"],
            operation: "multiplySpeakerShares", ranks: ["automatic": 0], reads: ["automatic"]
        )
        try checkFailure(
            local + [root("other"), child("bad", "other", .fixed(.init(0, 1)))],
            code: "invalidShare", owner: "bad", path: ["nodes", "5", "share", "numerator"], operation: "allocateSpeakerShares"
        )
    }

    func testProviderFailureAndInvalidRanksAreDistinctAndStopLaterRequests() throws {
        let nodes = [root("one"), child("first", "one", .automatic), root("two"),
                     child("second", "two", .automatic), child("later", "two", .automatic)]
        var trace: [String] = []
        XCTAssertThrowsError(try Trial.allocate(nodes) { request in
            trace.append(request.id)
            if request.id == "second" { throw ProbeError.provider }
            return 0
        }) {
            XCTAssertEqual($0 as? ProbeError, .provider)
        }
        XCTAssertEqual(trace, ["first", "second"])
        try [4, UInt64.max].forEach { invalid in
            try checkFailure(
                nodes, code: "drawOutOfBounds", owner: "second", path: ["nodes", "3", "weight"],
                operation: "allocatePopulationTrial", category: .failure, ranks: ["first": 0, "second": invalid],
                reads: ["first", "second"]
            )
        }
    }
}

private extension T02PopulationTrialTests {
    enum ProbeError: Error, Equatable {
        case provider
        case unexpectedRank
    }

    typealias Fraction = SpeakerShares.Fraction
    typealias Tree = ExpandedTreeExamples
    typealias Trial = PopulationTrial

    func checkFailure(
        _ nodes: [Trial.Node], code: String, owner: String, path: [String], operation: String,
        category: GenerationError.Category = .input, ranks: [String: UInt64] = [:], reads: [String] = []
    ) throws {
        var trace: [String] = []
        XCTAssertThrowsError(try Trial.allocate(nodes) { request in
            trace.append(request.id)
            guard request.bound == 4, let rank = ranks[request.id] else { throw ProbeError.unexpectedRank }
            return rank
        }) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.category, category)
            XCTAssertEqual(error?.code, code)
            XCTAssertEqual(error?.operation, operation)
            XCTAssertEqual(error?.ownerID, owner)
            XCTAssertEqual(error?.path, path)
        }
        XCTAssertEqual(trace, reads)
    }

    func child(_ id: String, _ parentID: String, _ request: Trial.Request) -> Trial.Node {
        .init(id: id, placement: .child(parentID: parentID, request: request))
    }

    func orders(_ nodes: [Trial.Node]) -> [[Trial.Node]] {
        let even = stride(from: 0, to: nodes.count, by: 2).map { nodes[$0] }
        let odd = stride(from: 1, to: nodes.count, by: 2).map { nodes[$0] }
        return [nodes, Array(nodes.reversed()), odd + even]
    }

    func reduced(_ numerator: Int, _ denominator: Int) -> Fraction {
        let divisor = (1...min(numerator, denominator)).reversed().first {
            numerator % $0 == 0 && denominator % $0 == 0
        }!
        return .init(numerator / divisor, denominator / divisor)
    }

    func replay(_ nodes: [Trial.Node], ranks: [String: UInt64]) throws -> ([Trial.Allocation], [Trial.RankRequest]) {
        var trace: [Trial.RankRequest] = []
        let rows = try Trial.allocate(nodes) { request in
            trace.append(request)
            guard request.bound == 4, let rank = ranks[request.id] else { throw ProbeError.unexpectedRank }
            return rank
        }
        return (rows, trace)
    }

    func root(_ id: String) -> Trial.Node {
        .init(id: id, placement: .root)
    }
}
