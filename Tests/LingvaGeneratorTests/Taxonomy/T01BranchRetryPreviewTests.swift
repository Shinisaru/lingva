@testable import LingvaGenerator
import XCTest

final class T01BranchRetryPreviewTests: XCTestCase {
    func testAllReachableScopesMatchIndependentTapeProjections() throws {
        let tapes = (0..<64).map(reference)
        let coordinateBits = Dictionary(uniqueKeysWithValues: coordinates.enumerated().map { ($0.element, 1 << (5 - $0.offset)) })
        let previousShapes = tapes.map { project($0) }
        var checked = 0
        try [BranchTrial.SplitRate.oneEighth, .oneQuarter, .oneHalf].forEach { rate in
            try tapes.enumerated().forEach { oldTape, before in
                let old = previousShapes[oldTape]
                let data = fixture(root: "family", shape: before)
                let forest = try BranchMembership(nodes: data.nodes.reversed())
                try old.keys.sorted().forEach { scope in
                    let mask = coordinateBits.filter { $0.key.rawValue.hasPrefix(scope) }.values.reduce(0, |)
                    try [0, 63, oldTape, oldTape ^ 63].forEach { newTape in
                        let updatedTape = (oldTape & ~mask) | (newTape & mask)
                        let updated = previousShapes[updatedTape]
                        let expectedRoutes = traversal.filter { $0.rawValue.hasPrefix(scope) && updated[$0.rawValue] != nil }
                        var observed: [BranchTrial.Request] = []
                        let selectedID = id("family", scope)
                        let result = try Preview.make(
                            selectedID: selectedID, in: forest, bindings: data.bindings.reversed(),
                            lineageKinds: ["family": .family], previousShapes: ["family": before], splitRate: rate
                        ) { request in
                            observed.append(request)
                            let bit = try XCTUnwrap(coordinateBits[request.route])
                            return newTape & bit != 0 ? 0 : request.bound - 1
                        }
                        let expectedRequests = expectedRoutes.map { BranchTrial.Request(bound: rate.rawValue, route: $0) }
                        let differences = expectedDifferences(old, updated, root: "family", scope: scope)
                        if result.rootID != "family" || result.lineageKind != .family || result.scope != path(scope)
                            || result.selectedID != selectedID || result.trial.shape != tapes[updatedTape]
                            || result.trial.scopedShape != updated[scope] || result.activeRequests != expectedRequests
                            || observed != expectedRequests || result.differences != differences || !result.attachments.isEmpty {
                            throw ProbeError.mismatch(bound: rate.rawValue, prior: oldTape, replacement: newTape, scope: scope)
                        }
                        checked += 1
                    }
                }
            }
        }
        XCTAssertEqual(checked, 5_376)
    }

    func testAttachmentsFollowOnlyPriorNodesInTheSelectedSubtree() throws {
        let shape = reference(40)
        let data = fixture(root: "family", shape: shape)
        let other = fixture(root: "other", shape: reference(63))
        let forest = try BranchMembership(nodes: data.nodes + other.nodes + [
            .init(id: "mL", parentID: "family/L"), .init(id: "mL-tail", parentID: "mL"),
            .init(id: "mL-deep", parentID: "mL-tail"), .init(id: "mLLL", parentID: "family/LLL"),
            .init(id: "mLLL-deep", parentID: "mLLL"), .init(id: "mR", parentID: "family/R"),
            .init(id: "mRoot", parentID: "family"), .init(id: "mOther", parentID: "other/L")
        ])
        let expected = [
            Preview.Attachment(descendantIDs: ["mLLL-deep"], id: "mLLL", parentID: "family/LLL"),
            Preview.Attachment(descendantIDs: ["mL-tail", "mL-deep"], id: "mL", parentID: "family/L")
        ]
        let collapsed = try Preview.make(
            selectedID: "family/L", in: forest, bindings: data.bindings + other.bindings,
            lineageKinds: ["family": .family], previousShapes: ["family": shape]
        ) { request in
            XCTAssertEqual(request.route, .left)
            return 1
        }
        XCTAssertEqual(collapsed.attachments, expected)
        XCTAssertEqual(collapsed.trial.shape, reference(0))
        XCTAssertEqual(collapsed.differences, expectedDifferences(project(shape), project(reference(0)), root: "family", scope: "L"))

        let repeated = try Preview.make(
            selectedID: "family/L", in: forest, bindings: data.bindings + other.bindings,
            lineageKinds: ["family": .family], previousShapes: ["family": shape]
        ) { request in request.route == .leftRight ? 1 : 0 }
        XCTAssertEqual(repeated.trial.shape, shape)
        XCTAssertEqual(repeated.attachments, expected)
        XCTAssertEqual(forest.parent(of: "mLLL-deep"), "mLLL")
    }

    func testBranchlessIsolateAndDepthThreeLeafConsumeNoDraws() throws {
        let family = fixture(root: "family", shape: reference(63))
        let forest = try BranchMembership(nodes: family.nodes + [.init(id: "isolate")])
        let isolate = try Preview.make(
            selectedID: "isolate", in: forest, bindings: family.bindings, lineageKinds: ["isolate": .isolate], previousShapes: [:]
        ) { _ in throw ProbeError.unexpectedDraw }
        XCTAssertEqual(isolate.rootID, "isolate")
        XCTAssertEqual(isolate.lineageKind, .isolate)
        XCTAssertEqual(isolate.trial.shape, .terminal)
        XCTAssertEqual(isolate.differences, [.init(change: .unchanged(.terminal), path: [], previousID: nil)])
        XCTAssertTrue(isolate.activeRequests.isEmpty)

        let leaf = try Preview.make(
            selectedID: "family/RLR", in: forest, bindings: family.bindings,
            lineageKinds: ["family": .family], previousShapes: ["family": reference(63)]
        ) { _ in throw ProbeError.unexpectedDraw }
        XCTAssertEqual(leaf.scope, path("RLR"))
        XCTAssertEqual(leaf.trial.shape, reference(63))
        XCTAssertEqual(leaf.differences, [.init(change: .unchanged(.terminal), path: path("RLR"), previousID: "family/RLR")])
        XCTAssertTrue(leaf.activeRequests.isEmpty)
    }

    func testCurrentIdentityAndLineageKindAreCheckedBeforeDrawing() throws {
        let family = fixture(root: "family", shape: reference(0))
        let forest = try BranchMembership(nodes: family.nodes + [
            .init(id: "unbound", parentID: "family"), .init(id: "future"), .init(id: "isolate")
        ])
        let kinds: [String: LineageKind] = ["family": .family, "future": .family, "isolate": .isolate, "unbound": .isolate]
        let cases: [(String, [String: LineageKind], [String: Shape], String, String)] = [
            ("retired", kinds, [:], "unknownRetryTaxon", "retired"),
            ("unbound", kinds, [:], "unboundRetryTaxon", "unbound"),
            ("future", kinds, [:], "unplannedRetryFamily", "future"),
            ("family/L", kinds, [:], "unplannedRetryFamily", "family"),
            ("family/L", [:], [:], "missingRetryLineageKind", "family"),
            ("family", kinds, ["family": .terminal], "retryShapeKindMismatch", "family"),
            ("isolate", kinds, ["isolate": reference(0)], "retryShapeKindMismatch", "isolate")
        ]
        cases.forEach { id, kinds, shapes, code, owner in
            assertError(code, owner: owner) { draw in
                try Preview.make(
                    selectedID: id, in: forest, bindings: family.bindings, lineageKinds: kinds, previousShapes: shapes, draw: draw
                )
            }
        }
    }

    func testFullPriorBindingAndShapeConsistencyBeforeDrawing() throws {
        let before = reference(0)
        let family = fixture(root: "family", shape: reference(32))
        let forest = try BranchMembership(nodes: family.nodes)
        let shallow = family.bindings.filter { $0.route.path.count == 1 }
        let withoutRight = shallow.filter { $0.branchID != "family/R" }
        assertError("missingComparisonBinding", owner: "family", location: ["bindings", "R"]) { draw in
            try Preview.make(selectedID: "family/L", in: forest, bindings: withoutRight,
                             lineageKinds: ["family": .family], previousShapes: ["family": before], draw: draw)
        }
        assertError("unexpectedComparisonBinding", owner: "family/LL", location: ["bindings", "LL"]) { draw in
            try Preview.make(selectedID: "family/R", in: forest, bindings: family.bindings,
                             lineageKinds: ["family": .family], previousShapes: ["family": before], draw: draw)
        }
        let malformed = (0..<4).reduce(Shape.terminal) { shape, _ in .split(left: shape, right: .terminal) }
        assertError("invalidComparisonShapeDepth", owner: "family", location: ["previous", "routes", "LLL"]) { draw in
            try Preview.make(selectedID: "family", in: forest, bindings: shallow,
                             lineageKinds: ["family": .family], previousShapes: ["family": malformed], draw: draw)
        }
        let badParent = BranchRouteBindings.Binding(branchID: "family/LL", route: .init(path: [.right], rootID: "family"))
        assertError("routeParentMismatch", owner: "family/LL", location: ["bindings", "1", "branchID"]) { draw in
            try Preview.make(selectedID: "family/L", in: forest, bindings: withoutRight + [badParent],
                             lineageKinds: ["family": .family], previousShapes: ["family": before], draw: draw)
        }
        assertError("unexpectedComparisonBinding", owner: "family/L", location: ["bindings", "L"]) { draw in
            try Preview.make(selectedID: "family", in: forest, bindings: shallow,
                             lineageKinds: ["family": .isolate], previousShapes: [:], draw: draw)
        }
    }

    func testProviderInterruptionStopsAllLaterRequests() throws {
        let before = reference(0)
        let data = fixture(root: "family", shape: before)
        let forest = try BranchMembership(nodes: data.nodes)
        var observed: [BranchTrial.Route] = []
        do {
            _ = try Preview.make(selectedID: "family/R", in: forest, bindings: data.bindings,
                                 lineageKinds: ["family": .family], previousShapes: ["family": before]) { request in
                observed.append(request.route)
                if request.route == .rightLeft { throw ProbeError.refused }
                return 0
            }
            XCTFail("Accepted an interrupted draw")
        } catch ProbeError.refused {
            XCTAssertEqual(observed, [.right, .rightLeft])
        }

        observed.removeAll()
        do {
            _ = try Preview.make(selectedID: "family/R", in: forest, bindings: data.bindings,
                                 lineageKinds: ["family": .family], previousShapes: ["family": before]) { request in
                observed.append(request.route)
                return request.route == .rightRight ? request.bound : 0
            }
            XCTFail("Accepted an invalid rank")
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, "invalidBranchDraw")
            XCTAssertEqual(error.path, ["routes", "RR"])
            XCTAssertEqual(observed, [.right, .rightLeft, .rightRight])
        }
    }

    func testSameRoutesInDifferentRootsStayIndependentAfterReordering() throws {
        let west = fixture(root: "west", shape: reference(63))
        let east = fixture(root: "east", shape: reference(0))
        let nodes = west.nodes + east.nodes + [.init(id: "west/manual", parentID: "west/L")]
        let bindings = west.bindings + east.bindings
        let kinds: [String: LineageKind] = ["east": .family, "west": .family]
        let shapes: [String: Shape] = ["east": reference(0), "west": .terminal]
        let results = try [false, true].map { reverse in
            let forest = try BranchMembership(nodes: reverse ? nodes.reversed() : nodes)
            return try Preview.make(selectedID: "east/L", in: forest, bindings: reverse ? bindings.reversed() : bindings,
                                    lineageKinds: kinds, previousShapes: shapes) { request in request.route == .left ? 0 : 1 }
        }
        XCTAssertEqual(results[0], results[1])
        XCTAssertEqual(results[0].rootID, "east")
        XCTAssertEqual(results[0].differences, expectedDifferences(project(reference(0)), project(reference(32)), root: "east", scope: "L"))
        XCTAssertEqual(results[0].activeRequests.map(\.route), [.left, .leftLeft, .leftRight])
        XCTAssertTrue(results[0].attachments.isEmpty)
    }
}

private extension T01BranchRetryPreviewTests {
    enum ProbeError: Error {
        case mismatch(bound: UInt64, prior: Int, replacement: Int, scope: String)
        case refused
        case unexpectedDraw
    }

    typealias Preview = BranchRetryPreview
    typealias Shape = BranchTrial.Shape

    var coordinates: [BranchTrial.Route] { [.left, .right, .leftLeft, .leftRight, .rightLeft, .rightRight] }
    var traversal: [BranchTrial.Route] { [.left, .leftLeft, .leftRight, .right, .rightLeft, .rightRight] }

    func assertError(
        _ code: String, owner: String, location: [String]? = nil, file: StaticString = #filePath, line: UInt = #line,
        run: ((BranchTrial.Request) throws -> UInt64) throws -> Preview
    ) {
        var observed: [BranchTrial.Request] = []
        do {
            _ = try run { request in
                observed.append(request)
                throw ProbeError.unexpectedDraw
            }
            XCTFail("Accepted invalid input", file: file, line: line)
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, code, file: file, line: line)
            XCTAssertEqual(error.ownerID, owner, file: file, line: line)
            if let location { XCTAssertEqual(error.path, location, file: file, line: line) }
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
        XCTAssertTrue(observed.isEmpty, file: file, line: line)
    }

    func expectedDifferences(_ old: [String: Shape], _ new: [String: Shape], root: String, scope: String) -> [BranchComparison.Difference] {
        Set(old.keys).union(new.keys).sorted().filter { $0.hasPrefix(scope) }.map { route in
            let oldRole = old[route].map(role)
            let newRole = new[route].map(role)
            let change: BranchComparison.Change
            if let oldRole, let newRole {
                if oldRole == newRole {
                    change = .unchanged(oldRole)
                } else {
                    change = oldRole == .split ? .splitToTerminal : .terminalToSplit
                }
            } else if let newRole {
                change = .introduced(newRole)
            } else {
                change = .absent(oldRole!)
            }
            let previousID = oldRole != nil && !route.isEmpty ? id(root, route) : nil
            return .init(change: change, path: path(route), previousID: previousID)
        }
    }

    func fixture(root: String, shape: Shape) -> (nodes: [BranchMembership.Node], bindings: [BranchRouteBindings.Binding]) {
        var nodes: [BranchMembership.Node] = [.init(id: root)]
        var bindings: [BranchRouteBindings.Binding] = []
        project(shape).keys.sorted().filter { !$0.isEmpty }.forEach { route in
            let branch = id(root, route)
            nodes.append(.init(id: branch, parentID: id(root, String(route.dropLast()))))
            bindings.append(.init(branchID: branch, route: .init(path: path(route), rootID: root)))
        }
        return (nodes, bindings)
    }

    func id(_ root: String, _ path: String) -> String {
        path.isEmpty ? root : root + "/" + path
    }

    func path(_ route: String) -> BranchComparison.Path {
        route.map { $0 == "L" ? .left : .right }
    }

    func project(_ shape: Shape, at prefix: String = "") -> [String: Shape] {
        switch shape {
        case .terminal: [prefix: .terminal]
        case .split(let left, let right):
            [prefix: shape].merging(project(left, at: prefix + "L")) { first, _ in first }
                .merging(project(right, at: prefix + "R")) { first, _ in first }
        }
    }

    func reference(_ tape: Int) -> Shape {
        let split = (0..<6).map { tape & (1 << (5 - $0)) != 0 }
        let pair = split.dropFirst(2).map { $0 ? Shape.split(left: .terminal, right: .terminal) : .terminal }
        return .split(
            left: split[0] ? .split(left: pair[0], right: pair[1]) : .terminal,
            right: split[1] ? .split(left: pair[2], right: pair[3]) : .terminal
        )
    }

    func role(_ shape: Shape) -> BranchComparison.Role {
        shape == .terminal ? .terminal : .split
    }
}
