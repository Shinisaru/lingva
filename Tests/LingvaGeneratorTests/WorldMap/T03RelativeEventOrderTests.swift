import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T03RelativeEventOrderTests: XCTestCase {
    func testAllFourEventGraphsMatchIndependentClosure() throws {
        let ids = ["a", "b", "c", "d"]
        let possible = ids.indices.flatMap { first in
            ids.indices.filter { first != $0 }.map { (first, $0) }
        }
        try (0..<(1 << possible.count)).forEach { mask in
            let edges = possible.enumerated().compactMap { mask & (1 << $0.offset) != 0 ? $0.element : nil }
            try [edges, Array(edges.reversed())].forEach { authored in
                let constraints = authored.enumerated().map { index, edge in
                    index.isMultiple(of: 2) ? Order.Constraint.before(ids[edge.0], ids[edge.1]) : .after(ids[edge.1], ids[edge.0])
                }
                var graph = Array(repeating: Array(repeating: false, count: ids.count), count: ids.count)
                let firstCycle = authored.enumerated().first { _, edge in
                    graph[edge.0][edge.1] = true
                    graph = closure(graph)
                    return ids.indices.contains { graph[$0][$0] }
                }
                if let firstCycle {
                    try checkError(ids, constraints, code: "relativeEventCycle", path: ["orders", String(firstCycle.offset)])
                } else {
                    let order = try Order(eventIDs: ids, constraints: constraints)
                    let reverse = try Order(eventIDs: Array(ids.reversed()), constraints: Array(constraints.reversed()))
                    XCTAssertEqual(order.inspectionOrder, reverse.inspectionOrder, "mask \(mask)")
                    let positions = Dictionary(uniqueKeysWithValues: order.inspectionOrder.enumerated().map { ($0.element, $0.offset) })
                    XCTAssertEqual(Set(positions.keys), Set(ids))
                    XCTAssertTrue(authored.allSatisfy { positions[ids[$0.0]]! < positions[ids[$0.1]]! })
                    ids.indices.forEach { first in
                        ids.indices.forEach { second in
                            let expected: Order.Relation = first == second ? .same
                                : graph[first][second] ? .earlier : graph[second][first] ? .later : .incomparable
                            XCTAssertEqual(order.relation(ids[first], to: ids[second]), expected, "mask \(mask)")
                        }
                    }
                }
            }
        }
    }

    func testCycleClosesAtOriginalIndexWithDeterministicShortestWitness() throws {
        let ids = ["start", "a", "b", "end", "c"]
        let prefix: [Order.Constraint] = [
            .before("start", "b"), .before("b", "end"), .after("a", "start"),
            .before("a", "end"), .before("start", "c"), .after("a", "c"), .after("end", "a")
        ]
        let closing = Order.Constraint.after("start", "end")
        let reason = #"Strict precedence closes a cycle: "end" → "start" → "a" → "end"."#
        try checkError(
            ids, prefix + [closing, .before("foreign", "a")],
            code: "relativeEventCycle", path: ["orders", "7"], reason: reason
        )
        try checkError(
            Array(ids.reversed()), Array(prefix.reversed()) + [closing], code: "relativeEventCycle",
            path: ["orders", "7"], reason: reason
        )
        try checkError(
            ids, prefix + [.before("foreign", "b"), closing], code: "unknownEventID", path: ["orders", "7", "eventID"]
        )
    }

    func testDeepChainAndClosingConstraint() throws {
        let ids = (0..<50_000).map(String.init)
        let chain = zip(ids, ids.dropFirst()).map { Order.Constraint.before($0, $1) }
        let order = try Order(eventIDs: Array(ids.reversed()) + ["independent"], constraints: Array(chain.reversed()))
        XCTAssertEqual(order.inspectionOrder.count, ids.count + 1)
        XCTAssertEqual(order.relation("0", to: "49999"), .earlier)
        XCTAssertEqual(order.relation("49999", to: "0"), .later)
        XCTAssertEqual(order.relation("0", to: "independent"), .incomparable)
        let cyclic = Array(chain.reversed()) + [.before("49999", "0")]
        try checkError(ids, cyclic, code: "relativeEventCycle", path: ["orders", "49999"])
    }

    func testExpandedFixtureKeepsUnrelatedEventsIncomparable() throws {
        let fixture = WorldMapExamples.avenAndSola
        let rows = try fixtureRows(fixture.contacts)
        let ids = fixture.splits.map(\.id) + rows.ids
        let nested = Order.Constraint.before("luma-split", "meadow-split")
        let order = try Order(eventIDs: ids, constraints: rows.constraints + [nested])
        XCTAssertEqual(order.relation("before-luma-and-sola-splits", to: "meadow-split"), .earlier)
        XCTAssertEqual(order.relation("sola-split", to: "luma-split"), .incomparable)
        XCTAssertEqual(order.relation("sola-split", to: "meadow-split"), .incomparable)
        XCTAssertEqual(order.relation("inlet-to-meadow-ford", to: "meadow-ford-to-inlet"), .incomparable)
        XCTAssertEqual(order.relation("luma-split", to: "meadow-split"), .earlier)
        let withoutNested = try Order(eventIDs: ids, constraints: rows.constraints)
        XCTAssertEqual(withoutNested.relation("luma-split", to: "meadow-split"), .incomparable)
        try checkError(
            ids, rows.constraints + [nested, .before("meadow-split", "luma-split")],
            code: "relativeEventCycle", path: ["orders", String(rows.constraints.count + 1)],
            reason: #"Strict precedence closes a cycle: "meadow-split" → "luma-split" → "meadow-split"."#
        )
    }

    func testGermanContactPresenceSuppliesNoHistoricalOrdering() throws {
        let fixture = WorldMapExamples.german
        let pairs = fixture.blocks.reduce(0) { $0 + max($1.count - 1, 0) } + fixture.neighbourOverrides.count
        XCTAssertEqual(pairs, 4)
        XCTAssertEqual(fixture.contacts, .supplied([]))
        XCTAssertNotEqual(fixture.contacts, .unprovided)
        try [fixture.contacts, .unprovided].forEach { contacts in
            let rows = try fixtureRows(contacts)
            let order = try Order(eventIDs: fixture.splits.map(\.id) + rows.ids, constraints: rows.constraints)
            XCTAssertTrue(order.inspectionOrder.isEmpty)
            XCTAssertEqual(order.relation("low", to: "central"), .unknown)
        }
    }

    func testRedundancyAndValidationUseAuthoredIdentities() throws {
        let order = try Order(eventIDs: ["é", "b", "c", "other"], constraints: [
            .before("e\u{301}", "b"), .after("b", "é"), .before("b", "c"), .before("é", "c")
        ])
        XCTAssertEqual(order.inspectionOrder, ["other", "é", "b", "c"])
        XCTAssertEqual(order.relation("é", to: "e\u{301}"), .same)
        XCTAssertEqual(order.relation("missing", to: "missing"), .unknown)
        XCTAssertEqual(order.relation("b", to: "missing"), .unknown)
        XCTAssertEqual(order.relation("é", to: "c"), .earlier)
        XCTAssertEqual(order.relation("c", to: "e\u{301}"), .later)
        XCTAssertEqual(order.relation("other", to: "c"), .incomparable)

        try checkError(["a", " \t"], [], code: "invalidEventID", path: ["eventIDs", "1"])
        try checkError(["é", "e\u{301}"], [], code: "duplicateEventID", path: ["eventIDs", "1"])
        try checkError(["a"], [.after("other", "a")], code: "unknownEventID", path: ["orders", "0", "eventID"])
        try checkError(["a"], [.after("a", "other")], code: "unknownEventID", path: ["orders", "0", "anchorID"])
        try checkError(["é"], [.after("é", "e\u{301}")], code: "selfEventOrder", path: ["orders", "0"])
    }

    func testSuppliedEndEventAndContactMayBeOrderedEitherWayUntilConstrained() throws {
        let fixture = WorldMapExamples.avenAndSola
        let rows = try fixtureRows(fixture.contacts)
        let end = "inlet-end"
        let encounter = "inlet-to-meadow-ford"
        let ids = fixture.splits.map(\.id) + rows.ids + [end]
        let edges = rows.constraints + [.before("luma-split", "meadow-split"), .before("sola-split", end)]
        let order = try Order(eventIDs: ids, constraints: edges)
        XCTAssertEqual(order.relation(end, to: encounter), .incomparable)
        XCTAssertEqual(order.relation(end, to: "meadow-ford-to-inlet"), .incomparable)
        let before = try Order(eventIDs: ids, constraints: edges + [.before(end, encounter)])
        let after = try Order(eventIDs: ids, constraints: edges + [.after(end, encounter)])
        XCTAssertEqual(before.relation(end, to: encounter), .earlier)
        XCTAssertEqual(after.relation(end, to: encounter), .later)
        try checkError(
            ids, edges + [.before(end, encounter), .after(end, encounter)],
            code: "relativeEventCycle", path: ["orders", String(edges.count + 1)]
        )
    }
}

private extension T03RelativeEventOrderTests {
    typealias Order = RelativeEventOrder

    func checkError(
        _ ids: [String], _ constraints: [Order.Constraint], code: String, path: [String], reason: String? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        XCTAssertThrowsError(try Order(eventIDs: ids, constraints: constraints), file: file, line: line) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.code, code, file: file, line: line)
            XCTAssertEqual(error?.operation, "validateRelativeEventOrder", file: file, line: line)
            XCTAssertEqual(error?.path, path, file: file, line: line)
            if let reason { XCTAssertEqual(error?.reason, reason, file: file, line: line) }
        }
    }

    func closure(_ edges: [[Bool]]) -> [[Bool]] {
        // Floyd–Warshall over a tiny matrix, independent of production traversal and cycle search.
        edges.indices.reduce(edges) { previous, pivot in
            previous.indices.map { first in
                previous.indices.map { last in previous[first][last] || (previous[first][pivot] && previous[pivot][last]) }
            }
        }
    }

    func fixtureRows(_ contacts: WorldMapExamples.Contacts) throws -> (ids: [String], constraints: [Order.Constraint]) {
        switch contacts {
        case .unprovided:
            return ([], [])
        case .supplied(let rows):
            return (rows.map(\.id), rows.flatMap { row in
                row.anchors.map { anchor in
                    switch anchor.order {
                    case .after: .after(row.id, anchor.splitID)
                    case .before: .before(row.id, anchor.splitID)
                    }
                }
            })
        }
    }
}
