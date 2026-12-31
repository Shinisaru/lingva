import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T02SpeakerSharesTests: XCTestCase {
    func testAllocationMatchesIndependentCommonDenominator() throws {
        let choices: [(request: Shares.Request, twelfths: Int, weight: Int)] = [
            (.fixed(.init(1, 4)), 3, 0), (.fixed(.init(1, 3)), 4, 0),
            (.fixed(.init(2, 4)), 6, 0), (.fixed(.init(1, 1)), 12, 0),
            (.weighted(1), 0, 1), (.weighted(2), 0, 2), (.weighted(3), 0, 3)
        ]
        let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        let triples = choices.flatMap { first in choices.flatMap { second in choices.map { [first, second, $0] } } }
        try triples.forEach { triple in
            let fixed = triple.map(\.twelfths).reduce(0, +)
            let weight = triple.map(\.weight).reduce(0, +)
            try orders.forEach { order in
                let expected = order.map { triple[$0] }
                let input = order.map { Shares.Sibling(id: "ID \($0)", request: triple[$0].request) }
                if fixed > 12 || (weight == 0 ? fixed != 12 : fixed == 12) {
                    let code = fixed > 12 ? "excessFixedShares" : weight == 0 ? "incompleteShares" : "noUnallocatedShare"
                    XCTAssertThrowsError(try Shares.allocate(input)) {
                        XCTAssertEqual(($0 as? GenerationError)?.code, code)
                    }
                    return
                }
                let actual = try Shares.allocate(input)
                XCTAssertEqual(actual.map(\.id), input.map(\.id))
                zip(actual, expected).forEach { allocation, entry in
                    let share = allocation.share
                    let numerator = entry.weight == 0 ? entry.twelfths : (12 - fixed) * entry.weight
                    let denominator = entry.weight == 0 ? 12 : 12 * weight
                    XCTAssertGreaterThan(share.numerator, 0)
                    XCTAssertEqual(share.numerator * denominator, numerator * share.denominator)
                }
            }
        }
    }

    func testExpandedTreeAndMixedOverrideInBothOrders() throws {
        typealias Tree = ExpandedTreeExamples
        let edit = Tree.meadowOverride
        try [Tree.nodes, Array(Tree.nodes.reversed())].forEach { nodes in
            let parents = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0.parentID) })
            let groups = Dictionary(grouping: nodes.filter { Tree.shares[$0.id] != nil }, by: \.parentID)
            try [false, true].forEach { edited in
                var local: [String: Shares.Fraction] = [:]
                try groups.forEach { parent, children in
                    let inputs = try children.map { child in
                        let override = edited && parent == edit.parentID
                        if override, let weight = edit.freeWeights[child.id] {
                            return Shares.Sibling(id: child.id, request: .weighted(weight))
                        }
                        let share = try XCTUnwrap(override ? edit.fixed[child.id] : Tree.shares[child.id])
                        return Shares.Sibling(id: child.id, request: .fixed(.init(share.numerator, share.denominator)))
                    }
                    let allocations = try Shares.allocate(inputs)
                    XCTAssertEqual(allocations.map(\.id), inputs.map(\.id))
                    allocations.forEach { local[$0.id] = $0.share }
                }
                func shareOfRoot(_ id: String) throws -> Shares.Fraction {
                    let share = try XCTUnwrap(local[id])
                    guard let parent = parents[id] ?? nil, local[parent] != nil else { return share }
                    return try Shares.product(shareOfRoot(parent), share)
                }
                let expectedLocal = edited ? Tree.shares.merging(Tree.expectedMeadowOverrideShares) { _, edited in edited } : Tree.shares
                let expectedRoot = edited ? Tree.expectedSharesOfPopulationRoot.merging(Tree.expectedMeadowOverrideSharesOfLuma) {
                    _, edited in edited
                } : Tree.expectedSharesOfPopulationRoot
                XCTAssertEqual(local, expectedLocal.mapValues { .init($0.numerator, $0.denominator) })
                let actualRoot = try Dictionary(uniqueKeysWithValues: local.keys.map { ($0, try shareOfRoot($0)) })
                XCTAssertEqual(actualRoot, expectedRoot.mapValues { .init($0.numerator, $0.denominator) })
                XCTAssertEqual(actualRoot["luma-ridge-ford"], .init(9, 50))
            }
        }
    }

    func testIndexedDiagnosticsForInvalidInputsAndTotals() throws {
        assertError(try Shares.allocate([]), code: "emptySiblingGroup", path: ["siblings"])
        let duplicate = Shares.Sibling(id: "opaque ID", request: .weighted(1))
        assertError(
            try Shares.allocate([duplicate, duplicate]), code: "duplicateSibling",
            id: "opaque ID", path: ["siblings", "1", "id"]
        )
        [0, Int.min].forEach { bad in
            assertAllocationError([.weighted(1), .weighted(bad)], "invalidWeight", index: 1, field: ["weight"])
            assertAllocationError([.fixed(.init(bad, 4))], "invalidShare", index: 0, field: ["share", "numerator"])
            assertAllocationError([.fixed(.init(1, bad))], "invalidShare", index: 0, field: ["share", "denominator"])
        }
        assertAllocationError([.fixed(.init(2, 1))], "invalidShare", index: 0, field: ["share", "numerator"])
        assertAllocationError([.fixed(.init(3, 4)), .fixed(.init(1, 2))], "excessFixedShares", index: 0, field: ["share"])
        assertAllocationError([.weighted(1), .fixed(.init(1, 1))], "noUnallocatedShare", index: 0, field: ["weight"])
        assertError(
            try Shares.allocate(siblings([.fixed(.init(1, 2))])), code: "incompleteShares", path: ["siblings"]
        )
        assertError(
            try Shares.product(.init(1, 0), .init(1, 2)), code: "invalidShare", path: ["parentShare", "denominator"]
        )
        assertError(
            try Shares.product(.init(1, 2), .init(3, 2)), code: "invalidShare", path: ["childShare", "numerator"]
        )
    }

    func testLargeValuesCancelBeforeNarrowingAndLimitsAreIndexed() throws {
        let max = Int.max
        let factor = max / 3
        let common = 700_000_000_000_000_003
        let cases: [([Shares.Request], [Shares.Fraction])] = [
            ([.weighted(max)], [.init(1, 1)]),
            ([.weighted(max), .weighted(max), .weighted(max)], Array(repeating: .init(1, 3), count: 3)),
            ([.weighted(3 * factor), .weighted(2 * factor), .weighted(2 * factor), .weighted(2 * factor)],
             [.init(1, 3), .init(2, 9), .init(2, 9), .init(2, 9)]),
            ([.fixed(.init(max - 2, max)), .weighted(max), .weighted(max)],
             [.init(max - 2, max), .init(1, max), .init(1, max)]),
            ([.fixed(.init(common + 11, 11 * common)), .fixed(.init(common - 13, 13 * common)), .weighted(1)],
             [.init(common + 11, 11 * common), .init(common - 13, 13 * common), .init(119, 143)])
        ]
        try cases.forEach { requests, expected in
            let input = siblings(requests)
            let actual = try Shares.allocate(input)
            XCTAssertEqual(actual.map(\.share), expected)
            XCTAssertEqual(try Shares.allocate(input.reversed()), actual.reversed())
        }
        XCTAssertEqual(try Shares.product(.init(max - 1, max), .init(1, max - 1)), .init(1, max))
        assertError(try Shares.product(.init(1, max), .init(1, 2)), code: "speakerShareLimit", path: ["childShare"])
        assertAllocationError([.weighted(max), .weighted(max - 1)], "speakerShareLimit", index: 0, field: ["weight"])
        assertAllocationError(
            [.fixed(.init(1, max)), .fixed(.init(1, max - 1)), .weighted(1)],
            "speakerShareLimit", index: 2, field: ["weight"]
        )
        assertAllocationError(
            [.weighted(1), .fixed(.init(1, max - 1)), .fixed(.init(1, max))],
            "speakerShareLimit", index: 0, field: ["weight"]
        )
    }

    func testWideRemaindersYieldRepresentableShares() throws {
        let denominators = [5_000_000_003, 5_000_000_009, 5_000_000_011, 5_000_000_015, 5_000_000_017, 5_000_000_021]
        // The small shares come first in denominator order. Each pair totals one sixth.
        let small = denominators.map { Shares.Fraction(1, $0) }
        let complements = denominators.map { Shares.Fraction($0 - 6, 6 * $0) }
        let exact = small + complements
        let fixed = siblings(exact.map(Shares.Request.fixed))
        let actual = try Shares.allocate(fixed)
        XCTAssertEqual(actual.map(\.share), exact)
        XCTAssertEqual(try Shares.allocate(fixed.reversed()), actual.reversed())

        let p = 5_000_000_003
        let q = 5_000_000_005
        let n = 820_000_001
        let m = 820_000_009
        let right = Shares.Fraction(m, q)
        let left = Shares.Fraction(n, p)
        let first = Shares.Fraction(p - 6 * n, 2 * p)
        let second = Shares.Fraction(q - 6 * m, 2 * q)
        // Both components of the remainder and the total weight exceed a machine word.
        let leftWeights = Array(repeating: Shares.Request.weighted(n * q), count: 3)
        let rightWeights = Array(repeating: Shares.Request.weighted(m * p), count: 3)
        let fixedRequests: [Shares.Request] = [.fixed(first), .fixed(second)]
        let requests = fixedRequests + leftWeights + rightWeights
        let input = siblings(requests)
        let mixed = try Shares.allocate(input)
        let expected = [first, second, left, left, left, right, right, right]
        XCTAssertEqual(mixed.map(\.share), expected)
        XCTAssertEqual(try Shares.allocate(input.reversed()), mixed.reversed())
    }
}

private extension T02SpeakerSharesTests {
    typealias Shares = SpeakerShares

    func assertAllocationError(_ requests: [Shares.Request], _ code: String, index: Int, field: [String]) {
        let group = siblings(requests)
        assertError(try Shares.allocate(group), code: code, id: group[index].id, path: ["siblings", String(index)] + field)
    }

    func assertError(_ expression: @autoclosure () throws -> Any, code: String, id: String? = nil, path: [String]) {
        XCTAssertThrowsError(try expression()) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.code, code)
            XCTAssertEqual(failure?.ownerID, id)
            XCTAssertEqual(failure?.path, path)
            XCTAssertFalse(failure?.action.isEmpty ?? true)
        }
    }

    func siblings(_ requests: [Shares.Request]) -> [Shares.Sibling] {
        requests.enumerated().map { .init(id: "ID \($0.offset)", request: $0.element) }
    }
}
