@testable import LingvaGenerator
import XCTest

final class T01ScopedBranchTrialTests: XCTestCase {
    func testActivationAndCollapsePreserveTheOppositeBranch() throws {
        let left: Shape = .split(left: .terminal, right: .split(left: .terminal, right: .terminal))
        let original: Shape = .split(left: left, right: .terminal)
        let opened = try Trial.run(in: original, at: [.right]) { request in
            switch request.route {
            case .right, .rightLeft: 0
            case .rightRight: 1
            default: throw ProbeError.unexpectedDraw
            }
        }
        let right: Shape = .split(left: .split(left: .terminal, right: .terminal), right: .terminal)
        XCTAssertEqual(opened.scopedShape, right)
        XCTAssertEqual(opened.shape, .split(left: left, right: right))
        XCTAssertEqual(opened.activeRequests, requests([.right, .rightLeft, .rightRight], bound: 4))

        let collapsed = try Trial.run(in: opened.shape, at: [.right]) { request in
            guard request.route == .right else { throw ProbeError.unexpectedDraw }
            return 3
        }
        XCTAssertEqual(collapsed.scopedShape, .terminal)
        XCTAssertEqual(collapsed.shape, original)
        XCTAssertEqual(collapsed.activeRequests, requests([.right], bound: 4))
    }

    func testEveryExistingScopeAcrossAllPriorAndReplacementTapes() throws {
        let coordinateBits = Dictionary(uniqueKeysWithValues: coordinates.enumerated().map { ($0.element, 1 << (5 - $0.offset)) })
        let tapes = (0..<64).map(reference)
        var checked = 0
        try rates.forEach { rate in
            try tapes.enumerated().forEach { oldTape, oldScopes in
                let original = try XCTUnwrap(oldScopes[""])
                try oldScopes.keys.sorted().forEach { scope in
                    let path = try scope.map { try XCTUnwrap(Trial.Direction(rawValue: String($0))) }
                    let scopeMask = coordinateBits.filter { $0.key.rawValue.hasPrefix(scope) }.values.reduce(0, |)
                    try (0..<64).forEach { newTape in
                        // Splice the six decision bits, then read the independent full-tree projection.
                        let updatedTape = (oldTape & ~scopeMask) | (newTape & scopeMask)
                        let updated = tapes[updatedTape]
                        let expectedRoutes = traversal.filter { $0.rawValue.hasPrefix(scope) && updated[$0.rawValue] != nil }
                        var observed: [BranchTrial.Request] = []
                        let result = try Trial.run(in: original, at: path, splitRate: rate) { request in
                            observed.append(request)
                            let bit = try XCTUnwrap(coordinateBits[request.route])
                            return newTape & bit != 0 ? 0 : request.bound - 1
                        }
                        if result.shape != updated[""] || result.scopedShape != updated[scope]
                            || observed != requests(expectedRoutes, bound: rate.rawValue) || result.activeRequests != observed {
                            throw ProbeError.mismatch(bound: rate.rawValue, prior: oldTape, replacement: newTape, scope: scope)
                        }
                        checked += 1
                    }
                }
            }
        }
        XCTAssertEqual(checked, 86_016)
    }

    func testInvalidPathsFailBeforeDrawing() throws {
        let shallow: Shape = .split(left: .terminal, right: .split(left: .terminal, right: .terminal))
        let complete = try XCTUnwrap(reference(63)[""])
        let cases: [(Shape, [Trial.Direction], String, Int)] = [
            (.terminal, [.left], "missingBranchScope", 0),
            (shallow, [.left, .right], "missingBranchScope", 1),
            (shallow, [.right, .left, .right], "missingBranchScope", 2),
            (complete, [.left, .left, .left, .left], "branchScopeTooDeep", 3)
        ]
        cases.forEach { shape, path, code, failingIndex in
            var observed: [BranchTrial.Request] = []
            do {
                _ = try Trial.run(in: shape, at: path) { request in
                    observed.append(request)
                    return 0
                }
                XCTFail("Accepted invalid path \(path)")
            } catch let error as GenerationError {
                XCTAssertEqual(error.code, code)
                XCTAssertEqual(error.operation, "scopedBranchTrial")
                XCTAssertEqual(error.path, ["path", String(failingIndex)])
            } catch {
                XCTFail("Unexpected error \(error)")
            }
            XCTAssertTrue(observed.isEmpty)
        }
    }

    func testInvalidRanksKeepTheInheritedRouteAndStopDrawing() {
        let original: Shape = .split(left: .terminal, right: .terminal)
        var observed: [BranchTrial.Request] = []
        do {
            _ = try Trial.run(in: original, at: [.left]) { request in
                observed.append(request)
                return request.route == .leftRight ? request.bound : 0
            }
            XCTFail("Accepted an invalid branch rank")
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, "invalidBranchDraw")
            XCTAssertEqual(error.operation, "branchTrial")
            XCTAssertEqual(error.category, .failure)
            XCTAssertEqual(error.path, ["routes", "LR"])
        } catch {
            XCTFail("Unexpected error \(error)")
        }
        XCTAssertEqual(observed, requests([.left, .leftLeft, .leftRight], bound: 4))
    }

    func testIsolateRootAndDepthThreeLeafMakeNoRequests() throws {
        let complete = try XCTUnwrap(reference(63)[""])
        try rates.forEach { rate in
            let isolate = try Trial.run(in: .terminal, at: [], splitRate: rate) { _ in
                throw ProbeError.unexpectedDraw
            }
            XCTAssertEqual(isolate.shape, .terminal)
            XCTAssertEqual(isolate.scopedShape, .terminal)
            XCTAssertTrue(isolate.activeRequests.isEmpty)

            let leaf = try Trial.run(in: complete, at: [.right, .left, .right], splitRate: rate) { _ in
                throw ProbeError.unexpectedDraw
            }
            XCTAssertEqual(leaf.shape, complete)
            XCTAssertEqual(leaf.scopedShape, .terminal)
            XCTAssertTrue(leaf.activeRequests.isEmpty)
        }
    }

    func testThrowingProviderLeavesTheSuppliedShapeAvailable() {
        let original: Shape = .split(left: .terminal, right: .terminal)
        var published = original
        var observed: [BranchTrial.Request] = []
        do {
            let result = try Trial.run(in: original, at: [.right]) { request in
                observed.append(request)
                if request.route == .rightLeft { throw ProbeError.refused }
                return 0
            }
            published = result.shape
            XCTFail("Accepted a throwing provider")
        } catch let error as ProbeError {
            XCTAssertEqual(error, .refused)
        } catch {
            XCTFail("Unexpected error \(error)")
        }
        XCTAssertEqual(observed, requests([.right, .rightLeft], bound: 4))
        XCTAssertEqual(published, original)
    }
}

private extension T01ScopedBranchTrialTests {
    enum ProbeError: Equatable, Error {
        case mismatch(bound: UInt64, prior: Int, replacement: Int, scope: String)
        case refused
        case unexpectedDraw
    }

    typealias Shape = BranchTrial.Shape
    typealias Trial = ScopedBranchTrial

    var coordinates: [BranchTrial.Route] { [.left, .right, .leftLeft, .leftRight, .rightLeft, .rightRight] }
    var rates: [BranchTrial.SplitRate] { [.oneEighth, .oneQuarter, .oneHalf] }
    var traversal: [BranchTrial.Route] { [.left, .leftLeft, .leftRight, .right, .rightLeft, .rightRight] }

    func reference(_ tape: Int) -> [String: Shape] {
        let split = (0..<6).map { tape & (1 << (5 - $0)) != 0 }
        var scopes: [String: Shape] = [:]
        let halves = ["L", "R"].enumerated().map { index, prefix -> Shape in
            guard split[index] else {
                scopes[prefix] = .terminal
                return .terminal
            }
            let children = ["L", "R"].enumerated().map { offset, side -> Shape in
                let child = prefix + side
                if split[2 + 2 * index + offset] {
                    scopes[child] = .split(left: .terminal, right: .terminal)
                    scopes[child + "L"] = .terminal
                    scopes[child + "R"] = .terminal
                    return .split(left: .terminal, right: .terminal)
                }
                scopes[child] = .terminal
                return .terminal
            }
            let half = Shape.split(left: children[0], right: children[1])
            scopes[prefix] = half
            return half
        }
        scopes[""] = .split(left: halves[0], right: halves[1])
        return scopes
    }

    func requests(_ routes: [BranchTrial.Route], bound: UInt64) -> [BranchTrial.Request] {
        routes.map { .init(bound: bound, route: $0) }
    }
}
