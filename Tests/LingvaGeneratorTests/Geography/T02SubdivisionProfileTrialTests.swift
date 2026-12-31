@testable import LingvaGenerator
import XCTest

final class T02SubdivisionProfileTrialTests: XCTestCase {
    func testAllProfilesAndPublishedMeansWithIndependentTapeWeights() throws {
        let expected = [121_408, 17_344, 145_040, 41_440, 2_960, 109_417, 46_893, 6_699, 319]
        let cells = ["1/1", "1/2", "2/2", "2/3", "2/4", "3/3", "3/4", "3/5", "3/6"]
        var totals: [String: Int] = [:]
        var totalUnits = 0
        var totalTerminals = 0
        var totalWeight = 0

        try populations.enumerated().forEach { p, population in
            try geographies.enumerated().forEach { g, geography in
                let wins = 1 + 2 * p + (g < 2 ? 0 : 2)
                let id = "\(population.rawValue)/\(geography.rawValue)"
                try (0..<32).forEach { tape in
                    let won = (0..<5).map { tape & (1 << $0) != 0 }
                    let weight = won.enumerated().reduce(1) { total, bit in
                        let cutoff = bit.offset < 2 ? wins : 1
                        return total * (bit.element ? cutoff : (8 - cutoff))
                    }
                    let slots: [DialectSubdivision.Slot] = [.initial] + (0..<2).compactMap { won[$0] ? .extra($0) : nil }
                    var splitIndex = 2
                    let result = try Trial.plan([scope(id)]) { request in
                        XCTAssertEqual(request.scopeID, id)
                        switch request.choice {
                        case .populationClass:
                            XCTAssertEqual(request.bound, 3)
                            return UInt64(p)
                        case .geography:
                            XCTAssertEqual(request.bound, 5)
                            return UInt64(g)
                        case .subdivision(.extraUnit(let index)):
                            XCTAssertEqual(request.bound, 8)
                            return UInt64(won[index] ? wins - 1 : wins)
                        case .subdivision(.splitUnit(let slot)):
                            XCTAssertEqual(request.bound, 8)
                            XCTAssertEqual(slot, slots.dropFirst(splitIndex - 2).first)
                            defer { splitIndex += 1 }
                            return won[splitIndex] ? 0 : 7
                        }
                    }
                    let scopePlan = try XCTUnwrap(result.first)
                    XCTAssertEqual(scopePlan.population, population)
                    XCTAssertEqual(scopePlan.geography, geography)
                    XCTAssertEqual(scopePlan.plan.units.map(\.slot), slots)
                    XCTAssertEqual(splitIndex, 2 + slots.count)
                    let terminals = scopePlan.plan.terminalVarietyCount
                    totals["\(slots.count)/\(terminals)", default: 0] += weight
                    totalWeight += weight
                    totalUnits += slots.count * weight
                    totalTerminals += terminals * weight
                }
            }
        }

        XCTAssertEqual(totals, Dictionary(uniqueKeysWithValues: zip(cells, expected)))
        XCTAssertEqual(totalWeight, 491_520)
        XCTAssertEqual(totalUnits * 20, totalWeight * 41)
        XCTAssertEqual(totalTerminals * 160, totalWeight * 369)
    }

    func testExactCountsDrawOnlyUnspecifiedProfileFields() throws {
        let exact: DialectSubdivision.Layout = .explicit([.init(id: "unit", terminalCount: .exact(Int.max))])
        let inputs = [
            scope("both", layout: exact, capacity: Int.max),
            scope("class", geography: .compact, layout: exact, capacity: Int.max),
            scope("place", population: .small, layout: exact, capacity: Int.max),
            scope("neither", population: .medium, geography: .dispersed, layout: exact, capacity: Int.max)
        ]
        let results = try Trial.plan(inputs) { request in
            switch request.choice {
            case .populationClass: return 2
            case .geography: return 4
            case .subdivision: throw ProbeError.unexpectedRequest
            }
        }
        XCTAssertEqual(results.map(\.scopeID), ["both", "class", "place", "neither"])
        XCTAssertEqual(results.map(\.population), [.large, .large, .small, .medium])
        XCTAssertEqual(results.map(\.geography), [.dispersed, .compact, .dispersed, .dispersed])
        XCTAssertEqual(results.map(\.requests), [
            [request("both", .populationClass, 3), request("both", .geography, 5)],
            [request("class", .populationClass, 3)],
            [request("place", .geography, 5)],
            []
        ])
        XCTAssertTrue(results.allSatisfy {
            $0.plan.units == [.init(slot: .authored("unit"), terminalCount: Int.max)] && $0.plan.terminalVarietyCount == Int.max
        })

        XCTAssertTrue(try Trial.plan([]) { _ in throw ProbeError.unexpectedRequest }.isEmpty)
    }

    func testIndexedPreflightRejectsEveryDeterministicFailureBeforeDrawing() throws {
        let cases: [(Scope, String, [String])] = [
            (scope(" \t"), "invalidSubdivisionProfileScopeID", ["id"]),
            (scope("é"), "duplicateSubdivisionProfileScopeID", ["id"]),
            (scope("bad", capacity: 0), "invalidSubdivisionCapacity", ["capacity"]),
            (scope("bad", layout: .explicit([])), "emptySubdivision", ["units"]),
            (scope("bad", layout: .explicit([.init(id: "", terminalCount: .automatic)])),
             "invalidSubdivisionUnitID", ["units", "0", "id"]),
            (scope("bad", layout: .explicit([.init(id: "unit", terminalCount: .exact(1)), .init(id: "unit", terminalCount: .automatic)])),
             "duplicateSubdivisionUnitID", ["units", "1", "id"]),
            (scope("bad", layout: .explicit([.init(id: "unit", terminalCount: .exact(-4))])),
             "invalidSubdivisionTerminalCount", ["units", "0", "terminalCount"]),
            (scope("bad", layout: .explicit([.init(id: "a", terminalCount: .exact(2)), .init(id: "b", terminalCount: .automatic)]), capacity: 2),
             "subdivisionCapacityExceeded", ["units", "1", "terminalCount"]),
            (scope("bad", layout: .explicit([.init(id: "a", terminalCount: .exact(Int.max)),
                                            .init(id: "b", terminalCount: .automatic)]), capacity: Int.max),
             "subdivisionCountOverflow", ["units", "1", "terminalCount"])
        ]
        try cases.forEach { bad, code, path in
            try assertFailure(
                [scope("e\u{301}"), bad], code: code, owner: bad.id, path: ["scopes", "1"] + path,
                expectedRequests: []
            ) { _ in throw ProbeError.unexpectedRequest }
        }
    }

    func testKeyedReplayAndDisjointOverridesPreserveOtherScopes() throws {
        let a = scope("a")
        let b = scope("b", geography: .mountainous)
        let first = try Trial.plan([a, b], draw: keyed)
        let reversed = try Trial.plan([b, a], draw: keyed)
        XCTAssertEqual(reversed, Array(first.reversed()))

        let overrideA = scope("a", population: .small, geography: .compact)
        let changed = try Trial.plan([overrideA, b], draw: keyed)
        XCTAssertEqual(changed[1], first[1])
        XCTAssertEqual(changed[0].plan, first[0].plan)
        XCTAssertEqual(changed[0].requests, Array(first[0].requests.dropFirst(2)))
        XCTAssertEqual(first[0].plan.units, [.init(slot: .initial, terminalCount: 1), .init(slot: .extra(1), terminalCount: 2)])
        XCTAssertEqual(first[0].requests, [
            request("a", .populationClass, 3), request("a", .geography, 5),
            request("a", .subdivision(.extraUnit(0)), 8), request("a", .subdivision(.extraUnit(1)), 8),
            request("a", .subdivision(.splitUnit(.initial)), 8), request("a", .subdivision(.splitUnit(.extra(1))), 8)
        ])
        XCTAssertEqual(first[1].requests.first, request("b", .populationClass, 3))
    }

    func testMixedAuthoredLayoutsKeyDrawsByScopeAndUnit() throws {
        let layout: DialectSubdivision.Layout = .explicit([
            .init(id: "first", terminalCount: .exact(Int.max - 3)),
            .init(id: "shared", terminalCount: .automatic),
            .init(id: "last", terminalCount: .exact(1))
        ])
        let inputs = [
            scope("left", population: .small, geography: .compact, layout: layout, capacity: Int.max),
            scope("right", population: .large, geography: .archipelago, layout: layout, capacity: Int.max)
        ]
        let split: Trial.Choice = .subdivision(.splitUnit(.authored("shared")))
        let first = request("left", split, 8)
        let second = request("right", split, 8)
        var requests: [RankRequest] = []
        let plans = try Trial.plan(inputs) { request in
            requests.append(request)
            return request.scopeID == "left" ? 0 : 7
        }
        XCTAssertEqual(requests, [first, second])
        XCTAssertEqual(plans.map(\.requests), [[first], [second]])
        XCTAssertEqual(plans.map { $0.plan.terminalVarietyCount }, [Int.max, Int.max - 1])
        XCTAssertEqual(plans.map { $0.plan.units.map(\.terminalCount) }, [
            [Int.max - 3, 2, 1], [Int.max - 3, 1, 1]
        ])

        let overflow = scope(
            "overflow", population: .medium, geography: .dispersed,
            layout: .explicit([.init(id: "first", terminalCount: .exact(Int.max - 1)),
                               .init(id: "shared", terminalCount: .automatic)]),
            capacity: Int.max
        )
        try assertFailure(
            [overflow], code: "subdivisionCountOverflow", owner: "overflow", path: ["scopes", "0", "units", "1", "terminalCount"],
            expectedRequests: [request("overflow", split, 8)]
        ) { _ in 0 }
    }

    func testRankBoundsReportScopeAndActualSplitSlot() throws {
        let scopes = [scope("quiet", population: .small, geography: .compact, layout: .explicit([.init(id: "one", terminalCount: .exact(1))])),
                      scope("ranked")]
        let population = request("ranked", .populationClass, 3)
        let geography = request("ranked", .geography, 5)
        let extra0 = request("ranked", .subdivision(.extraUnit(0)), 8)
        let extra1 = request("ranked", .subdivision(.extraUnit(1)), 8)
        let initial = request("ranked", .subdivision(.splitUnit(.initial)), 8)
        let last = request("ranked", .subdivision(.splitUnit(.extra(1))), 8)
        let cases: [(RankRequest, [RankRequest], [String])] = [
            (population, [population], ["populationClass"]),
            (geography, [population, geography], ["geography"]),
            (last, [population, geography, extra0, extra1, initial, last], ["splitUnit", "extra", "1"])
        ]

        try cases.forEach { invalid, trace, path in
            try [invalid.bound, UInt64.max].forEach { rank in
                try assertFailure(
                    scopes, code: "drawOutOfBounds", owner: "ranked", path: ["scopes", "1", "draw"] + path,
                    category: .failure, expectedRequests: trace
                ) { request in
                    if request == invalid { return rank }
                    return try keyed(request)
                }
            }
        }
    }

    func testRuntimeCapacityFailureAndProviderErrorStopTheTrial() throws {
        let scopes = [scope("risk", capacity: 1), scope("later")]
        let population = request("risk", .populationClass, 3)
        let geography = request("risk", .geography, 5)
        let extra0 = request("risk", .subdivision(.extraUnit(0)), 8)
        try assertFailure(
            scopes, code: "subdivisionCapacityExceeded", owner: "risk", path: ["scopes", "0", "units", "1", "terminalCount"],
            expectedRequests: [population, geography, extra0]
        ) { _ in 0 }

        let fits = try Trial.plan([scope("risk", population: .large, geography: .archipelago, capacity: 1)]) { _ in 7 }
        XCTAssertEqual(fits.first?.plan.terminalVarietyCount, 1)
        XCTAssertEqual(fits.first?.requests.count, 3)

        let error = GenerationError(
            "drawOutOfBounds", category: .failure, operation: "planDialectSubdivision", ownerID: "external",
            path: ["draw", "custom"], reason: "Provider stopped.", action: "Retry the provider."
        )
        var trace: [RankRequest] = []
        XCTAssertThrowsError(try Trial.plan(scopes) { request in
            trace.append(request)
            if request == extra0 { throw error }
            return 0
        }) {
            XCTAssertEqual($0 as? GenerationError, error)
        }
        XCTAssertEqual(trace, [population, geography, extra0])
    }

    func testTrialPlansJoinTheExistingSubdivisionMap() throws {
        let plans = try Trial.plan([
            scope("a"), scope("sola", population: .small, geography: .compact)
        ]) { request in
            if request.scopeID == "sola" { return 7 }
            return try keyed(request)
        }
        let a = try XCTUnwrap(plans.first)
        let sola = try XCTUnwrap(plans.last)
        let scopes: [SubdivisionMap.Scope] = [
            .init(id: a.scopeID, plan: a.plan, terminals: [
                .init(id: "main", position: 0, slot: .initial),
                .init(id: "inlet", position: 0, slot: .extra(1)),
                .init(id: "shore", position: 1, slot: .extra(1))
            ]),
            .init(id: sola.scopeID, plan: sola.plan, terminals: [.init(id: "sola", position: 0, slot: .initial)])
        ]
        let descent = try OrderedBranchForest(nodes: [
            .init(id: "a", rootID: "a", childIDs: ["main", "inlet", "shore"]),
            .init(id: "main", parentID: "a", rootID: "a"),
            .init(id: "inlet", parentID: "a", rootID: "a"),
            .init(id: "shore", parentID: "a", rootID: "a"),
            .init(id: "sola", rootID: "sola")
        ])
        let population: [PopulationTrial.Node] = [.init(id: "cohort", placement: .root), .init(id: "sola", placement: .root)]
            + ["main", "inlet", "shore"].map { .init(id: $0, placement: .child(parentID: "cohort", request: .weighted(1))) }
        let map = try SubdivisionMap(
            scopes: scopes, descent: descent, population: population,
            blocks: [["inlet", "shore"], ["sola"]], ordering: .exact, inclusions: [("inlet", "sola")],
            populationDraw: { _ in throw ProbeError.unexpectedRequest }
        )
        XCTAssertEqual(map.scopes.map(\.plan), plans.map(\.plan))
        XCTAssertEqual(map.map.localities.map(\.id), ["main", "inlet", "shore", "sola"])
        XCTAssertEqual(map.map.localities.map(\.descentRootID), ["a", "a", "a", "sola"])
        XCTAssertEqual(map.map.localities.map(\.population.shares.populationRootID), ["cohort", "cohort", "cohort", "sola"])
        XCTAssertEqual(map.map.localities[1].neighbours, ["shore": [.consecutive], "sola": [.explicitlyIncluded]])
        XCTAssertTrue(sola.plan.reusesExistingVariety)
    }
}

private extension T02SubdivisionProfileTrialTests {
    enum ProbeError: Error {
        case unexpectedRequest
    }

    typealias Choice = SubdivisionProfileTrial.Choice
    typealias RankRequest = SubdivisionProfileTrial.RankRequest
    typealias Scope = SubdivisionProfileTrial.Scope
    typealias Trial = SubdivisionProfileTrial

    var geographies: [DialectTrial.Geography] { [.compact, .continuous, .mountainous, .archipelago, .dispersed] }
    var populations: [DialectTrial.Population] { [.small, .medium, .large] }

    func assertFailure(
        _ scopes: [Scope], code: String, owner: String, path: [String], category: GenerationError.Category = .input,
        expectedRequests: [RankRequest], draw: (RankRequest) throws -> UInt64
    ) throws {
        var trace: [RankRequest] = []
        XCTAssertThrowsError(try Trial.plan(scopes) { request in
            trace.append(request)
            return try draw(request)
        }) {
            let error = $0 as? GenerationError
            XCTAssertEqual(error?.category, category)
            XCTAssertEqual(error?.code, code)
            XCTAssertEqual(error?.ownerID, owner)
            XCTAssertEqual(error?.path, path)
        }
        XCTAssertEqual(trace, expectedRequests)
    }

    func keyed(_ request: RankRequest) throws -> UInt64 {
        switch request.choice {
        case .populationClass: return request.scopeID == "b" ? 1 : 0
        case .geography: return 0
        case .subdivision(.extraUnit(0)): return 7
        case .subdivision(.extraUnit(1)): return 0
        case .subdivision(.splitUnit(.initial)): return 7
        case .subdivision(.splitUnit(.extra(1))): return 0
        default: throw ProbeError.unexpectedRequest
        }
    }

    func request(_ id: String, _ choice: Choice, _ bound: UInt64) -> RankRequest {
        .init(bound: bound, choice: choice, scopeID: id)
    }

    func scope(
        _ id: String, population: DialectTrial.Population? = nil, geography: DialectTrial.Geography? = nil,
        layout: DialectSubdivision.Layout = .automatic, capacity: Int = 6
    ) -> Scope {
        .init(id: id, population: population, geography: geography, layout: layout, capacity: capacity)
    }
}
