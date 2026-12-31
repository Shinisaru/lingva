@testable import LingvaGenerator
import XCTest

final class T02DialectSubdivisionTests: XCTestCase {
    func testAutomaticSingletonRemainsDistinctFromAuthoredStructure() throws {
        let (automatic, automaticDraws) = try replay([7, 7, 7], layout: .automatic, capacity: 1)
        XCTAssertEqual(automatic.units, [.init(slot: .initial, terminalCount: 1)])
        XCTAssertTrue(automatic.reusesExistingVariety)
        XCTAssertEqual(automaticDraws, [.extraUnit(0), .extraUnit(1), .splitUnit(.initial)])

        let (exact, exactDraws) = try replay([], layout: .explicit([unit("initial", .exact(1))]), capacity: 1)
        XCTAssertEqual(exact.units, [.init(slot: .authored("initial"), terminalCount: 1)])
        XCTAssertFalse(exact.reusesExistingVariety)
        XCTAssertTrue(exactDraws.isEmpty)

        let (authored, authoredDraws) = try replay([7], layout: .explicit([unit("initial", .automatic)]), capacity: 1)
        XCTAssertEqual(authored, exact)
        XCTAssertEqual(authoredDraws, [.splitUnit(.authored("initial"))])
    }

    func testCapacityIsCheckedAtEachRealizedDecisionWithoutReroll() throws {
        try checkFailure(
            [0], layout: .automatic, capacity: 1, code: "subdivisionCapacityExceeded",
            path: ["units", "1", "terminalCount"], choices: [.extraUnit(0)]
        )
        try checkFailure(
            [7, 0], layout: .automatic, capacity: 1, code: "subdivisionCapacityExceeded",
            path: ["units", "1", "terminalCount"], choices: [.extraUnit(0), .extraUnit(1)]
        )
        try checkFailure(
            [7, 7, 0], layout: .automatic, capacity: 1, code: "subdivisionCapacityExceeded",
            path: ["units", "0", "terminalCount"], choices: [.extraUnit(0), .extraUnit(1), .splitUnit(.initial)]
        )
        let twoUnits = Layout.explicit([unit("first", .automatic), unit("second", .automatic)])
        try checkFailure(
            [0], layout: twoUnits, capacity: 2, code: "subdivisionCapacityExceeded",
            path: ["units", "0", "terminalCount"], choices: [.splitUnit(.authored("first"))]
        )
        let (exact, trace) = try replay([7, 7], layout: twoUnits, capacity: 2)
        XCTAssertEqual(exact.terminalVarietyCount, 2)
        XCTAssertEqual(trace, [.splitUnit(.authored("first")), .splitUnit(.authored("second"))])
    }

    func testEveryAutomaticTapeMatchesReferenceAndSemanticDrawTrace() throws {
        let profiles: [(DialectTrial.Population, UInt64)] = [(.small, 1), (.medium, 3), (.large, 5)]
        let geographies: [(DialectTrial.Geography, UInt64)] = [
            (.compact, 0), (.continuous, 0), (.mountainous, 2), (.archipelago, 2), (.dispersed, 2)
        ]
        let reference: [UInt64: [Int]] = [
            1: [21_952, 3_136, 5_488, 1_568, 112, 343, 147, 21, 1],
            3: [11_200, 1_600, 11_760, 3_360, 240, 3_087, 1_323, 189, 9],
            5: [4_032, 576, 11_760, 3_360, 240, 8_575, 3_675, 525, 25],
            7: [448, 64, 5_488, 1_568, 112, 16_807, 7_203, 1_029, 49]
        ]
        let cells = ["1/1", "1/2", "2/2", "2/3", "2/4", "3/3", "3/4", "3/5", "3/6"]
        try profiles.forEach { population, base in
            try geographies.forEach { geography, boost in
                let cutoff = base + boost
                var observed: [String: Int] = [:]
                try (0..<32_768).forEach { tape in
                    let ranks = [12, 9, 6, 3, 0].map { UInt64((tape >> $0) & 7) }
                    let slots: [Subdivision.Slot] = [.initial] + ranks.prefix(2).enumerated().compactMap {
                        $0.element < cutoff ? .extra($0.offset) : nil
                    }
                    let expected = zip(slots, ranks.dropFirst(2)).map { slot, rank in
                        Subdivision.Unit(slot: slot, terminalCount: rank == 0 ? 2 : 1)
                    }
                    let terminals = expected.reduce(0) { $0 + $1.terminalCount }
                    let (plan, trace) = try replay(
                        ranks, layout: .automatic, capacity: 6, population: population, geography: geography
                    )
                    if plan.units != expected || plan.terminalVarietyCount != terminals
                        || trace != [.extraUnit(0), .extraUnit(1)] + slots.map(Choice.splitUnit)
                        || plan.reusesExistingVariety != (slots.count == 1 && terminals == 1) {
                        throw ProbeError.mismatch(population: population, geography: geography, tape: tape)
                    }
                    observed["\(plan.units.count)/\(plan.terminalVarietyCount)", default: 0] += 1
                }
                let expectedCounts = try XCTUnwrap(reference[cutoff])
                XCTAssertEqual(observed, Dictionary(uniqueKeysWithValues: zip(cells, expectedCounts)))
            }
        }
    }

    func testExplicitRequestsAreValidatedBeforeCallingTheProvider() throws {
        let invalid: [(Layout, Int, String, [String])] = [
            (.automatic, 0, "invalidSubdivisionCapacity", ["capacity"]),
            (.explicit([]), -1, "invalidSubdivisionCapacity", ["capacity"]),
            (.explicit([]), 4, "emptySubdivision", ["units"]),
            (.explicit([unit("", .automatic)]), 4, "invalidSubdivisionUnitID", ["units", "0", "id"]),
            (.explicit([unit("a", .automatic), unit(" \t", .automatic)]), 4,
             "invalidSubdivisionUnitID", ["units", "1", "id"]),
            (.explicit([unit("é", .automatic), unit("e\u{301}", .exact(2))]), 4,
             "duplicateSubdivisionUnitID", ["units", "1", "id"]),
            (.explicit([unit("a", .automatic), unit("b", .exact(0))]), 4,
             "invalidSubdivisionTerminalCount", ["units", "1", "terminalCount"]),
            (.explicit([unit("a", .exact(-1))]), 4, "invalidSubdivisionTerminalCount", ["units", "0", "terminalCount"]),
            (.explicit([unit("a", .automatic), unit("b", .exact(4))]), 4,
             "subdivisionCapacityExceeded", ["units", "1", "terminalCount"]),
            (.explicit([unit("a", .exact(Int.max)), unit("b", .automatic)]), Int.max,
             "subdivisionCountOverflow", ["units", "1", "terminalCount"])
        ]
        try invalid.forEach { layout, capacity, code, path in
            try checkFailure([], layout: layout, capacity: capacity, code: code, path: path, choices: [])
        }
    }

    func testExplicitSlotsKeepTheirOrderAndUseStableIDsAcrossReordering() throws {
        let units = [unit("x", .automatic), unit("initial", .exact(5)), unit("slash/1", .automatic), unit("end", .exact(3))]
        let ranks: [Subdivision.Slot: UInt64] = [.authored("x"): 0, .authored("slash/1"): 7]
        try [units, Array(units.reversed())].forEach { order in
            var trace: [Choice] = []
            let plan = try Subdivision.plan(
                population: .large, geography: .archipelago, layout: .explicit(order), capacity: 11
            ) { request in
                trace.append(request.choice)
                guard case .splitUnit(let slot) = request.choice, let rank = ranks[slot] else {
                    throw ProbeError.unexpectedRequest
                }
                XCTAssertEqual(request.bound, 8)
                return rank
            }
            let expected: [String: Int] = ["x": 2, "initial": 5, "slash/1": 1, "end": 3]
            XCTAssertEqual(plan.units.map(\.slot), order.map { .authored($0.id) })
            XCTAssertEqual(plan.units.map(\.terminalCount), order.compactMap { expected[$0.id] })
            XCTAssertEqual(plan.terminalVarietyCount, 11)
            XCTAssertEqual(trace, order.filter { $0.terminalCount == .automatic }.map { .splitUnit(.authored($0.id)) })
        }
    }

    func testExtraOpportunitySurvivesEarlierAbsenceAndReintroduction() throws {
        let firstRanks: [UInt64] = [7, 0]
        try firstRanks.forEach { first in
            var trace: [Choice] = []
            let plan = try Subdivision.plan(population: .small, geography: .compact, layout: .automatic, capacity: 6) {
                trace.append($0.choice)
                switch $0.choice {
                case .extraUnit(0): return first
                case .extraUnit(1), .splitUnit(.extra(1)): return 0
                case .splitUnit(.initial), .splitUnit(.extra(0)): return 7
                default: throw ProbeError.unexpectedRequest
                }
            }
            let prefix: [Choice] = [.extraUnit(0), .extraUnit(1), .splitUnit(.initial)]
            XCTAssertEqual(trace, prefix + (first == 0 ? [.splitUnit(.extra(0))] : []) + [.splitUnit(.extra(1))])
            XCTAssertEqual(plan.units.map(\.slot), first == 0 ? [.initial, .extra(0), .extra(1)] : [.initial, .extra(1)])
            XCTAssertEqual(plan.units.last, .init(slot: .extra(1), terminalCount: 2))
        }
    }

    func testLargeManualCountsAndPostDrawOverflow() throws {
        let layout = Layout.explicit((0..<8).map { unit("manual-\($0)", .exact(12)) })
        let (manual, reads) = try replay([], layout: layout, capacity: 96)
        XCTAssertEqual(manual.units.count, 8)
        XCTAssertEqual(manual.terminalVarietyCount, 96)
        XCTAssertTrue(reads.isEmpty)

        let single = Layout.explicit([unit("large", .exact(Int.max))])
        let (largest, largestReads) = try replay([], layout: single, capacity: Int.max)
        XCTAssertEqual(largest.units, [.init(slot: .authored("large"), terminalCount: Int.max)])
        XCTAssertEqual(largest.terminalVarietyCount, Int.max)
        XCTAssertTrue(largestReads.isEmpty)

        let mixed = Layout.explicit([unit("large", .exact(Int.max - 1)), unit("rest", .automatic)])
        let (fits, _) = try replay([7], layout: mixed, capacity: Int.max)
        XCTAssertEqual(fits.terminalVarietyCount, Int.max)
        try checkFailure(
            [0], layout: mixed, capacity: Int.max, code: "subdivisionCountOverflow",
            path: ["units", "1", "terminalCount"], choices: [.splitUnit(.authored("rest"))]
        )
    }

    func testProviderErrorsStopFurtherRequests() throws {
        let traced: [Choice] = [.extraUnit(0), .extraUnit(1), .splitUnit(.initial), .splitUnit(.extra(0)), .splitUnit(.extra(1))]
        try traced.enumerated().forEach { offset, choice in
            var trace: [Choice] = []
            XCTAssertThrowsError(try Subdivision.plan(
                population: .small, geography: .compact, layout: .automatic, capacity: 6
            ) { request in
                trace.append(request.choice)
                if request.choice == choice { throw ProbeError.provider }
                return 0
            }) {
                XCTAssertEqual($0 as? ProbeError, .provider)
            }
            XCTAssertEqual(trace, Array(traced.prefix(offset + 1)))
        }
    }

    func testRankBoundsReportStableCoordinates() throws {
        try [8, UInt64.max].forEach { rank in
            try checkFailure(
                [rank], layout: .automatic, capacity: 6, code: "drawOutOfBounds",
                path: ["draw", "extraUnit", "0"], choices: [.extraUnit(0)], category: .failure
            )
            try checkFailure(
                [7, 0, 7, rank], layout: .automatic, capacity: 6, code: "drawOutOfBounds",
                path: ["draw", "splitUnit", "extra", "1"],
                choices: [.extraUnit(0), .extraUnit(1), .splitUnit(.initial), .splitUnit(.extra(1))], category: .failure
            )
            try checkFailure(
                [rank], layout: .explicit([unit("initial/1", .automatic)]), capacity: 6, code: "drawOutOfBounds",
                path: ["draw", "splitUnit", "authored", "initial/1"], choices: [.splitUnit(.authored("initial/1"))],
                category: .failure
            )
        }
    }
}

private extension T02DialectSubdivisionTests {
    enum ProbeError: Error, Equatable {
        case mismatch(population: DialectTrial.Population, geography: DialectTrial.Geography, tape: Int)
        case provider
        case unexpectedRequest
    }

    typealias Choice = DialectSubdivision.Choice
    typealias Layout = DialectSubdivision.Layout
    typealias Subdivision = DialectSubdivision

    func checkFailure(
        _ ranks: [UInt64], layout: Layout, capacity: Int, code: String, path: [String],
        choices: [Choice], category: GenerationError.Category = .input
    ) throws {
        var trace: [Choice] = []
        XCTAssertThrowsError(try Subdivision.plan(
            population: .small, geography: .compact, layout: layout, capacity: capacity
        ) { request in
            trace.append(request.choice)
            guard ranks.indices.contains(trace.count - 1) else { throw ProbeError.unexpectedRequest }
            return ranks[trace.count - 1]
        }) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.category, category)
            XCTAssertEqual(error?.code, code)
            XCTAssertEqual(error?.operation, "planDialectSubdivision")
            XCTAssertEqual(error?.path, path)
        }
        XCTAssertEqual(trace, choices)
    }

    func replay(
        _ ranks: [UInt64], layout: Layout, capacity: Int,
        population: DialectTrial.Population = .small, geography: DialectTrial.Geography = .compact
    ) throws -> (Subdivision.Plan, [Choice]) {
        var trace: [Choice] = []
        let plan = try Subdivision.plan(population: population, geography: geography, layout: layout, capacity: capacity) {
            guard $0.bound == 8, ranks.indices.contains(trace.count) else { throw ProbeError.unexpectedRequest }
            trace.append($0.choice)
            return ranks[trace.count - 1]
        }
        return (plan, trace)
    }

    func unit(_ id: String, _ terminalCount: Subdivision.TerminalCount) -> Subdivision.UnitRequest {
        .init(id: id, terminalCount: terminalCount)
    }
}
