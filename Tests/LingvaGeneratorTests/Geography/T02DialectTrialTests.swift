@testable import LingvaGenerator
import XCTest

final class T02DialectTrialTests: XCTestCase {
    func testEveryTapeMatchesOrderedSplitsRequestsAndProfileCounts() throws {
        let geographies: [Trial.Geography] = [.compact, .continuous, .mountainous, .archipelago, .dispersed]
        let profiles: [(Trial.Population, [UInt64])] = [
            (.small, [1, 1, 3, 3, 3]), (.medium, [3, 3, 5, 5, 5]), (.large, [5, 5, 7, 7, 7])
        ]
        // Frozen exact joint numerators from the Step 3 reference, in (units, terminals) order.
        let numerators: [UInt64: [Int]] = [
            1: [21_952, 3_136, 5_488, 1_568, 112, 343, 147, 21, 1],
            3: [11_200, 1_600, 11_760, 3_360, 240, 3_087, 1_323, 189, 9],
            5: [4_032, 576, 11_760, 3_360, 240, 8_575, 3_675, 525, 25],
            7: [448, 64, 5_488, 1_568, 112, 16_807, 7_203, 1_029, 49]
        ]
        let cells = ["1/1", "1/2", "2/2", "2/3", "2/4", "3/3", "3/4", "3/5", "3/6"]

        XCTAssertEqual(Set(Trial.Population.allCases), Set(profiles.map(\.0)))
        XCTAssertEqual(Set(Trial.Geography.allCases), Set(geographies))
        try profiles.forEach { population, cutoffs in
            try zip(geographies, cutoffs).forEach { geography, wins in
                let context = "\(population.rawValue)/\(geography.rawValue)"
                let expectedRequests = (1...3).map { Array(allRequests.prefix(2 + $0)) }
                var counts: [String: Int] = [:]
                try (0..<32_768).forEach { tape in
                    let ranks = [12, 9, 6, 3, 0].map { UInt64((tape >> $0) & 7) }
                    let units = 1 + ranks.prefix(2).filter { $0 < wins }.count
                    let splits = ranks.dropFirst(2).prefix(units).map { $0 == 0 }
                    let terminals = units + splits.filter { $0 }.count
                    let (plan, requests) = try replay(ranks, population: population, geography: geography)
                    if plan.unitSplits != splits || plan.localUnitCount != units || plan.terminalVarietyCount != terminals
                        || requests != expectedRequests[units - 1] {
                        throw ProbeError.mismatch(profile: context, tape: tape)
                    }
                    counts["\(plan.localUnitCount)/\(plan.terminalVarietyCount)", default: 0] += 1
                }
                let expectedCounts = try XCTUnwrap(numerators[wins])
                XCTAssertEqual(counts, Dictionary(uniqueKeysWithValues: zip(cells, expectedCounts)), context)
            }
        }
    }

    func testOnlyRealizedUnitsRequestSplits() throws {
        let trials: [([UInt64], [Bool])] = [
            ([7, 7, 0], [true]),
            ([0, 7, 7, 0], [false, true]),
            ([7, 0, 0, 7], [true, false]),
            ([0, 0, 0, 7, 0], [true, false, true])
        ]
        try trials.forEach { ranks, expected in
            // Deliberately omit the inactive suffix. An inactive request fails the replay.
            let (plan, requests) = try replay(ranks, population: .small, geography: .compact)
            XCTAssertEqual(plan.unitSplits, expected)
            XCTAssertEqual(requests, Array(allRequests.prefix(ranks.count)))
        }
    }

    func testOutOfRangeRanksReportTheRequestedCoordinate() {
        let paths = [["extraUnit", "0"], ["extraUnit", "1"], ["splitUnit", "0"], ["splitUnit", "1"], ["splitUnit", "2"]]
        let expected = allRequests
        paths.enumerated().forEach { index, path in
            [8, UInt64.max].forEach { rank in
                var requests: [Trial.RankRequest] = []
                do {
                    _ = try Trial.plan(population: .large, geography: .dispersed) { request in
                        requests.append(request)
                        return request == expected[index] ? rank : 0
                    }
                    XCTFail("Accepted an out-of-range rank at \(path)")
                } catch {
                    let diagnostic = error as? GenerationError
                    XCTAssertEqual(diagnostic?.code, "drawOutOfBounds")
                    XCTAssertEqual(diagnostic?.category, .failure)
                    XCTAssertEqual(diagnostic?.path, ["draw"] + path)
                }
                XCTAssertEqual(requests, Array(expected.prefix(index + 1)))
            }
        }
    }

    func testProviderErrorsStopAtTheFailingRequest() {
        let expected = allRequests
        expected.enumerated().forEach { index, failure in
            var requests: [Trial.RankRequest] = []
            do {
                _ = try Trial.plan(population: .large, geography: .dispersed) { request in
                    requests.append(request)
                    if request == failure { throw ProbeError.provider }
                    return 0
                }
                XCTFail("Accepted a failed draw at \(failure)")
            } catch {
                XCTAssertEqual(error as? ProbeError, .provider)
            }
            XCTAssertEqual(requests, Array(expected.prefix(index + 1)))
        }
    }
}

private extension T02DialectTrialTests {
    enum ProbeError: Error, Equatable {
        case mismatch(profile: String, tape: Int)
        case provider
        case unexpectedRequest
    }

    typealias Trial = DialectTrial

    var allRequests: [Trial.RankRequest] {
        [.extraUnit(0), .extraUnit(1), .splitUnit(0), .splitUnit(1), .splitUnit(2)]
            .map { Trial.RankRequest(bound: 8, choice: $0) }
    }

    func replay(
        _ ranks: [UInt64], population: Trial.Population, geography: Trial.Geography
    ) throws -> (Trial.Plan, [Trial.RankRequest]) {
        var requests: [Trial.RankRequest] = []
        let plan = try Trial.plan(population: population, geography: geography) { request in
            requests.append(request)
            let position: Int
            switch request.choice {
            case .extraUnit(let index) where (0..<2).contains(index): position = index
            case .splitUnit(let index) where (0..<3).contains(index): position = index + 2
            default: throw ProbeError.unexpectedRequest
            }
            guard ranks.indices.contains(position) else { throw ProbeError.unexpectedRequest }
            return ranks[position]
        }
        return (plan, requests)
    }
}
