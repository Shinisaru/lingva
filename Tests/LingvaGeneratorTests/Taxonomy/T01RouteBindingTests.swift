@testable import LingvaGenerator
import XCTest

final class T01RouteBindingTests: XCTestCase {
    func testAllAutomaticShapesSupportSuppliedBindings() throws {
        let coordinates: [BranchTrial.Route] = [.left, .right, .leftLeft, .leftRight, .rightLeft, .rightRight]
        var knownShapes: [BranchTrial.Shape] = []
        try (0..<64).forEach { tape in
            let trial = try BranchTrial.run(kind: .family) { request in
                let bit = try XCTUnwrap(coordinates.firstIndex(of: request.route))
                return tape & (1 << bit) != 0 ? 0 : request.bound - 1
            }
            if knownShapes.contains(trial.shape) { return }
            knownShapes.append(trial.shape)

            var nodes: [BranchMembership.Node] = [.init(id: "family"), .init(id: "isolate")]
            var bindings: [Index.Binding] = []
            func record(_ shape: BranchTrial.Shape, spelling: String, parent: String) {
                var id = parent
                if !spelling.isEmpty {
                    // Opposite lexical order from the automatic left/right order.
                    id = "branch-" + spelling.map { $0 == "L" ? "z" : "a" }.joined()
                    nodes.append(.init(id: id, parentID: parent))
                    bindings.append(binding(id, "family", spelling))
                }
                switch shape {
                case .terminal: break
                case .split(let left, let right):
                    record(left, spelling: spelling + "L", parent: id)
                    record(right, spelling: spelling + "R", parent: id)
                }
            }
            record(trial.shape, spelling: "", parent: "family")
            let forest = try BranchMembership(nodes: nodes.reversed())
            let index = try Index(membership: forest, bindings: bindings.reversed())
            let expected = Dictionary(uniqueKeysWithValues: bindings.map { ($0.route, $0.branchID) })
            let paths = ["L", "R", "LL", "LR", "RL", "RR", "LLL", "LLR", "LRL", "LRR", "RLL", "RLR", "RRL", "RRR"]
            paths.forEach { path in
                let candidate = route("family", path)
                XCTAssertEqual(index.branchID(at: candidate), expected[candidate])
            }
            bindings.forEach { XCTAssertEqual(index.status(of: $0.branchID), .bound($0.route)) }
            XCTAssertEqual(index.status(of: "family"), .unbound)
            XCTAssertEqual(index.status(of: "isolate"), .unbound)
            XCTAssertNil(index.branchID(at: route("isolate", "L")))
        }
        XCTAssertEqual(knownShapes.count, 25)
    }

    func testDuplicateRoutesAndBranchIDsPointToTheRepeatedDeclaration() throws {
        let forest = try BranchMembership(nodes: fixture)
        let east = binding("east-left", "east", "L")
        let west = binding("west-left-z", "west", "L")
        assertError([east, west, binding("west-unbound", "west", "L")], in: forest,
                    code: "duplicateBranchRoute", owner: "west-unbound", index: 2, field: ["route"])
        assertError([west, east, binding("west-left-z", "east", "R")], in: forest,
                    code: "duplicateRouteBranchID", owner: "west-left-z", index: 2, field: ["branchID"])
    }

    func testInvalidCoordinatesAndUnknownOrMisplacedIDs() throws {
        let forest = try BranchMembership(nodes: fixture)
        let separate = binding("east-left", "east", "L")
        assertError([separate, binding("west-left-z", "west", "")], in: forest,
                    code: "invalidBranchRouteDepth", owner: "west-left-z", index: 1, field: ["route", "path"])
        assertError([binding("manual-depth-four", "west", "LLRL"), separate], in: forest,
                    code: "invalidBranchRouteDepth", owner: "manual-depth-four", index: 0, field: ["route", "path"])
        assertError([separate, binding("west-left-z", "absent", "L")], in: forest,
                    code: "missingRouteRoot", owner: "west-left-z", index: 1, field: ["route", "rootID"])
        assertError([binding("west-left-left", "west-left-z", "L"), separate], in: forest,
                    code: "routeAnchorIsNotRoot", owner: "west-left-left", index: 0, field: ["route", "rootID"])
        assertError([separate, binding("absent", "west", "L")], in: forest,
                    code: "missingRouteBranch", owner: "absent", index: 1, field: ["branchID"])
        assertError([separate, binding("isolate", "west", "L")], in: forest,
                    code: "boundBranchIsRoot", owner: "isolate", index: 1, field: ["branchID"])
    }

    func testReorderedBindingsKeepSuppliedRoutesAndLeaveManualNodesUnbound() throws {
        let bindings = [
            binding("west-depth-three", "west", "LLR"), binding("east-left-left", "east", "LL"),
            binding("west-right-a", "west", "R"), binding("west-left-z", "west", "L"),
            binding("east-left", "east", "L"), binding("west-left-left", "west", "LL")
        ]
        let interleaved = bindings.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
            + bindings.enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element)
        try [fixture, Array(fixture.reversed())].forEach { nodes in
            let forest = try BranchMembership(nodes: nodes)
            try [bindings, Array(bindings.reversed()), interleaved].forEach { order in
                let index = try Index(membership: forest, bindings: order)
                bindings.forEach {
                    XCTAssertEqual(index.branchID(at: $0.route), $0.branchID)
                    XCTAssertEqual(index.status(of: $0.branchID), .bound($0.route))
                }
                ["west", "east", "isolate", "west-unbound", "east-unbound", "manual-depth-four"].forEach {
                    XCTAssertEqual(index.status(of: $0), .unbound)
                }
                XCTAssertEqual(index.status(of: "absent"), .unknown)
                XCTAssertNil(index.branchID(at: route("east", "R")))
                XCTAssertNil(index.branchID(at: route("west", "LLRL")))
            }
        }
        let forest = try BranchMembership(nodes: fixture)
        let empty = try Index(membership: forest, bindings: [])
        XCTAssertEqual(empty.status(of: "west-left-z"), .unbound)
        XCTAssertNil(empty.branchID(at: route("west", "L")))
    }

    func testRequiresTheDirectPrefixUnderTheSameRootAndTheActualParent() throws {
        let forest = try BranchMembership(nodes: fixture)
        assertError([binding("east-left", "east", "L"), binding("west-left-left", "west", "LL")], in: forest,
                    code: "missingRoutePrefix", owner: "west-left-left", index: 1, field: ["route", "path"])
        assertError([binding("west-depth-three", "west", "LLR"), binding("west-left-z", "west", "L")], in: forest,
                    code: "missingRoutePrefix", owner: "west-depth-three", index: 0, field: ["route", "path"])
        assertError([binding("west-left-left", "west", "LL"), binding("west-right-a", "west", "L")], in: forest,
                    code: "routeParentMismatch", owner: "west-left-left", index: 0, field: ["branchID"])
        assertError([binding("east-left", "east", "L"), binding("west-right-a", "east", "R")], in: forest,
                    code: "routeParentMismatch", owner: "west-right-a", index: 1, field: ["branchID"])
    }

    func testRouteReuseDoesNotResolveThePreviousID() throws {
        let old = binding("old", "root", "L")
        let fresh = binding("new", "root", "L")
        let forest = try BranchMembership(nodes: [
            .init(id: "root"), .init(id: "old", parentID: "root"), .init(id: "new", parentID: "root")
        ])
        let original = try Index(membership: forest, bindings: [old])
        let rebound = try Index(membership: forest, bindings: [fresh])
        XCTAssertEqual(original.status(of: "old"), .bound(old.route))
        XCTAssertEqual(original.branchID(at: old.route), "old")
        XCTAssertEqual(rebound.status(of: "old"), .unbound)
        XCTAssertEqual(rebound.branchID(at: old.route), "new")
        XCTAssertEqual(rebound.status(of: "new"), .bound(old.route))

        let replacementForest = try BranchMembership(nodes: [.init(id: "new", parentID: "root"), .init(id: "root")])
        let replaced = try Index(membership: replacementForest, bindings: [fresh])
        XCTAssertEqual(replaced.status(of: "old"), .unknown)
        XCTAssertEqual(replaced.branchID(at: old.route), "new")
        assertError([old], in: replacementForest, code: "missingRouteBranch", owner: "old", index: 0, field: ["branchID"])
    }
}

private extension T01RouteBindingTests {
    typealias Index = BranchRouteBindings

    var fixture: [BranchMembership.Node] {
        [
            .init(id: "west-left-left", parentID: "west-left-z"), .init(id: "east"), .init(id: "west-right-a", parentID: "west"),
            .init(id: "west-depth-three", parentID: "west-left-left"), .init(id: "east-left", parentID: "east"),
            .init(id: "west-unbound", parentID: "west"), .init(id: "west"), .init(id: "isolate"),
            .init(id: "east-left-left", parentID: "east-left"), .init(id: "east-unbound", parentID: "east"),
            .init(id: "west-left-z", parentID: "west"), .init(id: "manual-depth-four", parentID: "west-depth-three")
        ]
    }

    func assertError(
        _ bindings: [Index.Binding], in forest: BranchMembership, code: String, owner: String, index: Int, field: [String],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try Index(membership: forest, bindings: bindings), file: file, line: line) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.code, code, file: file, line: line)
            XCTAssertEqual(failure?.category, .input, file: file, line: line)
            XCTAssertEqual(failure?.operation, "validateBranchRouteBindings", file: file, line: line)
            XCTAssertEqual(failure?.ownerID, owner, file: file, line: line)
            XCTAssertEqual(failure?.path, ["bindings", String(index)] + field, file: file, line: line)
        }
    }

    func binding(_ id: String, _ rootID: String, _ path: String) -> Index.Binding {
        Index.Binding(branchID: id, route: route(rootID, path))
    }

    func route(_ rootID: String, _ path: String) -> Index.Route {
        Index.Route(path: path.map { ScopedBranchTrial.Direction(rawValue: String($0))! }, rootID: rootID)
    }
}
