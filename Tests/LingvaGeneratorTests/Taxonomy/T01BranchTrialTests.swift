@testable import LingvaGenerator
import XCTest

final class T01BranchTrialTests: XCTestCase {
    func testAllForcedTapesMatchOrderedShapesAndDrawTracesAtEveryRate() throws {
        try rates.forEach { rate, bound in
            var shapes: Set<String> = []
            var counts: [Int: Int] = [:]
            try (0..<64).forEach { tape in
                let decisions = (0..<6).map { coordinate in tape & (1 << (5 - coordinate)) != 0 }
                let expected = reference(decisions)
                let detail = "bound \(bound), tape \(decisions.map { $0 ? "1" : "0" }.joined())"
                var observed: [Request] = []
                let result = try BranchTrial.run(kind: .family, splitRate: rate) { request in
                    observed.append(request)
                    let coordinate = try XCTUnwrap(coordinates.firstIndex(of: request.route.rawValue), detail)
                    return decisions[coordinate] ? 0 : bound - 1
                }
                let shape = shapeCode(result.shape)
                XCTAssertEqual(shape, expected.shape, detail)
                assertTrace(observed, expectedRoutes: expected.routes, bound: bound, detail: detail)
                assertTrace(result.activeRequests, expectedRoutes: expected.routes, bound: bound, detail: detail)
                shapes.insert(shape)
                counts[observed.count, default: 0] += 1
            }
            XCTAssertEqual(shapes.count, 25, "bound \(bound)")
            XCTAssertEqual(counts, [2: 16, 4: 32, 6: 16], "bound \(bound)")
        }
    }

    func testEveryPositiveValueBelowTheBoundStopsAtBothDecisionDepths() throws {
        try rates.forEach { rate, bound in
            try (1..<bound).forEach { stop in
                try [false, true].forEach { splitFirstLevel in
                    var observed: [Request] = []
                    let result = try BranchTrial.run(kind: .family, splitRate: rate) { request in
                        observed.append(request)
                        switch request.route {
                        case .left, .right: return splitFirstLevel ? 0 : stop
                        default: return stop
                        }
                    }
                    let detail = "bound \(bound), stop \(stop), first-level splits \(splitFirstLevel)"
                    let routes = splitFirstLevel ? allActiveRoutes : ["L", "R"]
                    XCTAssertEqual(shapeCode(result.shape), splitFirstLevel ? "((.,.),(.,.))" : "(.,.)", detail)
                    assertTrace(observed, expectedRoutes: routes, bound: bound, detail: detail)
                    assertTrace(result.activeRequests, expectedRoutes: routes, bound: bound, detail: detail)
                }
            }
        }
    }

    func testInjectedDrawErrorPropagatesWithoutDrawingLaterRoutes() {
        let injected = DrawRefusal(reason: "refused at left-right")
        var observed: [Request] = []
        XCTAssertThrowsError(try BranchTrial.run(kind: .family) { request in
            observed.append(request)
            if request.route.rawValue == "LR" { throw injected }
            return 0
        }) {
            XCTAssertEqual($0 as? DrawRefusal, injected)
        }
        assertTrace(observed, expectedRoutes: ["L", "LL", "LR"], bound: 4)
    }

    func testInvalidDrawsReportTheCurrentRouteAndStopConsumption() {
        rates.forEach { rate, bound in
            [bound, UInt64.max].forEach { invalid in
                allActiveRoutes.enumerated().forEach { index, route in
                    let detail = "bound \(bound), value \(invalid), route \(route)"
                    var observed: [Request] = []
                    do {
                        _ = try BranchTrial.run(kind: .family, splitRate: rate) { request in
                            observed.append(request)
                            return request.route.rawValue == route ? invalid : 0
                        }
                        XCTFail("Expected draw rejection, \(detail)")
                    } catch let error as GenerationError {
                        XCTAssertEqual(error.code, "invalidBranchDraw", detail)
                        XCTAssertEqual(error.operation, "branchTrial", detail)
                        XCTAssertEqual(error.category, .failure, detail)
                        XCTAssertEqual(error.path, ["routes", route], detail)
                    } catch {
                        XCTFail("Unexpected error \(error), \(detail)")
                    }
                    assertTrace(observed, expectedRoutes: Array(allActiveRoutes.prefix(index + 1)), bound: bound, detail: detail)
                }
            }
        }
    }

    func testIsolateIsTerminalWithoutAnyRequestsAtEveryRate() throws {
        try rates.forEach { rate, bound in
            var observed: [Request] = []
            let result = try BranchTrial.run(kind: .isolate, splitRate: rate) { request in
                observed.append(request)
                throw DrawRefusal(reason: "an isolate must never draw")
            }
            XCTAssertEqual(shapeCode(result.shape), ".", "bound \(bound)")
            XCTAssertTrue(observed.isEmpty, "bound \(bound)")
            XCTAssertTrue(result.activeRequests.isEmpty, "bound \(bound)")
        }
    }

    func testMirroredShapesPreserveSiblingOrderAndUseDefaultQuarterBound() throws {
        let left = try assertDefaultTrial(
            values: ["L": 0, "LL": 0, "LR": 1, "R": 1],
            routes: ["L", "LL", "LR", "R"]
        )
        let right = try assertDefaultTrial(
            values: ["L": 1, "R": 0, "RL": 1, "RR": 0],
            routes: ["L", "R", "RL", "RR"]
        )
        XCTAssertEqual(left, "(((.,.),.),.)")
        XCTAssertEqual(right, "(.,(.,(.,.)))")
        XCTAssertNotEqual(left, right)
    }

    func testOnlyActiveRoutesDrawAndDepthThreeAlwaysTerminates() throws {
        let stopped = try assertDefaultTrial(
            values: ["L": 1, "R": 3], routes: ["L", "R"]
        )
        let complete = try assertDefaultTrial(
            values: Dictionary(uniqueKeysWithValues: allActiveRoutes.map { ($0, 0) }),
            routes: allActiveRoutes
        )
        XCTAssertEqual(stopped, "(.,.)")
        XCTAssertEqual(complete, "(((.,.),(.,.)),((.,.),(.,.)))")
    }
}

private extension T01BranchTrialTests {
    struct DrawRefusal: Equatable, Error {
        let reason: String
    }

    typealias Request = BranchTrial.Request
    typealias Shape = BranchTrial.Shape

    var allActiveRoutes: [String] { ["L", "LL", "LR", "R", "RL", "RR"] }
    var coordinates: [String] { ["L", "R", "LL", "LR", "RL", "RR"] }
    var rates: [(BranchTrial.SplitRate, UInt64)] { [(.oneEighth, 8), (.oneQuarter, 4), (.oneHalf, 2)] }

    func assertDefaultTrial(
        values: [String: UInt64],
        routes: [String],
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> String {
        var observed: [Request] = []
        let result = try BranchTrial.run(kind: .family) { request in
            observed.append(request)
            let route = request.route.rawValue
            return try XCTUnwrap(values[route], "Unexpected route \(route)", file: file, line: line)
        }
        assertTrace(observed, expectedRoutes: routes, bound: 4, file: file, line: line)
        assertTrace(result.activeRequests, expectedRoutes: routes, bound: 4, file: file, line: line)
        return shapeCode(result.shape)
    }

    func assertTrace(
        _ requests: [Request],
        expectedRoutes: [String],
        bound: UInt64,
        detail: String = "",
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(requests.map(\.route.rawValue), expectedRoutes, detail, file: file, line: line)
        XCTAssertEqual(requests.map(\.bound), Array(repeating: bound, count: expectedRoutes.count), detail, file: file, line: line)
    }

    func reference(_ split: [Bool]) -> (shape: String, routes: [String]) {
        // The tape has fixed coordinates. Compose child shapes directly from the
        // assigned bits so the reference has no traversal or draw implementation.
        let pairs = split.dropFirst(2).map { $0 ? "(.,.)" : "." }
        let left = split[0] ? "(\(pairs[0]),\(pairs[1]))" : "."
        let right = split[1] ? "(\(pairs[2]),\(pairs[3]))" : "."
        let routes = ["L"] + (split[0] ? ["LL", "LR"] : []) + ["R"] + (split[1] ? ["RL", "RR"] : [])
        return ("(\(left),\(right))", routes)
    }

    func shapeCode(_ shape: Shape) -> String {
        switch shape {
        case .terminal: "."
        case .split(let left, let right): "(\(shapeCode(left)),\(shapeCode(right)))"
        }
    }
}

