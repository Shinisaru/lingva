@testable import LingvaGenerator
import XCTest

final class T01BranchComparisonTests: XCTestCase {
    func testEveryAutomaticShapeAndScopeAgainstIndependentProjections() throws {
        let boundedChild: [Shape] = [.terminal, .split(left: .terminal, right: .terminal)]
        let halves = [.terminal] + boundedChild.flatMap { left in boundedChild.map { Shape.split(left: left, right: $0) } }
        let shapes = halves.flatMap { left in halves.map { Shape.split(left: left, right: $0) } } + [.terminal]
        let maps = shapes.map(projectRoles)
        var checked = 0

        try shapes.enumerated().forEach { oldIndex, previous in
            let before = maps[oldIndex]
            let live = try makeBindings(before)
            try before.keys.sorted().forEach { scope in
                try shapes.enumerated().forEach { newIndex, proposed in
                    let after = maps[newIndex]
                    let union = Set(before.keys).union(after.keys).sorted()
                    let expectedError: String?
                    if before[""] != after[""] {
                        expectedError = "comparisonRootRoleChanged"
                    } else if after[scope] == nil {
                        expectedError = "missingComparisonScope"
                    } else if union.contains(where: { !$0.hasPrefix(scope) && before[$0] != after[$0] }) {
                        expectedError = "outOfScopeBranchChange"
                    } else {
                        expectedError = nil
                    }
                    let context = "previous \(oldIndex), proposed \(newIndex), scope \(scope)"
                    do {
                        let actual = try Comparison.compare(
                            previous: previous, proposed: proposed, rootID: "anchor", scope: path(scope), bindings: live
                        )
                        if let expectedError { throw ProbeError.mismatch("\(context): expected \(expectedError)") }
                        let expected = try union.filter { $0.hasPrefix(scope) }.map { route in
                            let change = try expectedChange(before[route], after[route])
                            let priorID = before[route] == nil || route.isEmpty ? nil : "old-" + route
                            return Difference(change: change, path: path(route), previousID: priorID)
                        }
                        if actual != expected { throw ProbeError.mismatch(context) }
                    } catch let error as GenerationError {
                        if error.code != expectedError {
                            throw ProbeError.mismatch("\(context): unexpected \(error.code)")
                        }
                    }
                    checked += 1
                }
            }
        }
        XCTAssertEqual(checked, 6_136)
    }

    func testFabricatedDeepShapesAndOverlongScopesFailBeforeDescent() throws {
        let live = try makeBindings(projectRoles(shallowFamily))
        var chain: [Shape] = [.terminal]
        let depth = 60_000
        (0..<depth).forEach { level in chain.append(.split(left: chain[level], right: .terminal)) }
        // Release outer nodes while their children still have independent owners.
        defer { while !chain.isEmpty { chain.removeLast() } }

        assertError(previous: chain[depth], proposed: shallowFamily, scope: "", bindings: live,
                    code: "invalidComparisonShapeDepth", location: ["previous", "routes", "LLL"])
        assertError(previous: shallowFamily, proposed: chain[depth], scope: "L", bindings: live,
                    code: "invalidComparisonShapeDepth", location: ["proposed", "routes", "LLL"])
        assertError(previous: shallowFamily, proposed: shallowFamily, scope: "RLRL", bindings: live,
                    code: "comparisonScopeTooDeep", location: ["scope", "3"])
    }

    func testMissingScopesAndOutOfScopeEditsAreRejected() throws {
        let shallow = try makeBindings(projectRoles(shallowFamily))
        let expanded = try makeBindings(projectRoles(leftSplitFamily))
        assertError(previous: shallowFamily, proposed: leftSplitFamily, scope: "LL", bindings: shallow,
                    code: "missingComparisonScope", location: ["scope"])
        assertError(previous: leftSplitFamily, proposed: shallowFamily, scope: "LL", bindings: expanded,
                    code: "missingComparisonScope", location: ["scope"])
        let rightSplit: Shape = .split(left: .terminal, right: .split(left: .terminal, right: .terminal))
        assertError(previous: shallowFamily, proposed: rightSplit, scope: "L", bindings: shallow,
                    code: "outOfScopeBranchChange", location: ["proposed", "routes", "R"])
    }

    func testReusedRoutesReportOnlyCurrentPreviousIDs() throws {
        let former = try makeBindings(projectRoles(leftSplitFamily), prefix: "former-")
        let collapsed = try Comparison.compare(
            previous: leftSplitFamily, proposed: shallowFamily, rootID: "anchor", scope: [.left], bindings: former
        )
        XCTAssertEqual(collapsed, [
            Difference(change: .splitToTerminal, path: path("L"), previousID: "former-L"),
            Difference(change: .absent(.terminal), path: path("LL"), previousID: "former-LL"),
            Difference(change: .absent(.terminal), path: path("LR"), previousID: "former-LR")
        ])

        let later = try makeBindings(projectRoles(shallowFamily), prefix: "later-")
        let reopened = try Comparison.compare(
            previous: shallowFamily, proposed: leftSplitFamily, rootID: "anchor", scope: [.left], bindings: later
        )
        XCTAssertEqual(reopened, [
            Difference(change: .terminalToSplit, path: path("L"), previousID: "later-L"),
            Difference(change: .introduced(.terminal), path: path("LL"), previousID: nil),
            Difference(change: .introduced(.terminal), path: path("LR"), previousID: nil)
        ])

        let fresh = try makeBindings(projectRoles(leftSplitFamily), prefix: "fresh-")
        let unchanged = try Comparison.compare(
            previous: leftSplitFamily, proposed: leftSplitFamily, rootID: "anchor", scope: path("LL"), bindings: fresh
        )
        XCTAssertEqual(unchanged, [Difference(change: .unchanged(.terminal), path: path("LL"), previousID: "fresh-LL")])
    }

    func testSelectedRootsRequireExactPriorBindingsIndependently() throws {
        let roles = projectRoles(shallowFamily)
        let live = try makeBindings(roles)
        let result = try Comparison.compare(
            previous: shallowFamily, proposed: shallowFamily, rootID: "anchor", scope: [], bindings: live
        )
        XCTAssertEqual(result, [
            Difference(change: .unchanged(.split), path: [], previousID: nil),
            Difference(change: .unchanged(.terminal), path: [.left], previousID: "old-L"),
            Difference(change: .unchanged(.terminal), path: [.right], previousID: "old-R")
        ])

        let missing = try makeBindings(roles, excluding: ["R"])
        assertError(previous: shallowFamily, proposed: shallowFamily, scope: "L", bindings: missing,
                    code: "missingComparisonBinding", location: ["bindings", "R"])
        let extra = try makeBindings(projectRoles(leftSplitFamily))
        assertError(previous: shallowFamily, proposed: shallowFamily, scope: "R", bindings: extra,
                    code: "unexpectedComparisonBinding", location: ["bindings", "LL"], owner: "old-LL")
    }

    func testUnknownAndBoundIDsCannotServeAsTheRoot() throws {
        let live = try makeBindings(projectRoles(shallowFamily))
        ["unknown", "old-L"].forEach { rootID in
            assertError(previous: .terminal, proposed: .terminal, rootID: rootID, scope: "", bindings: live,
                        code: "invalidComparisonRoot", location: ["rootID"])
        }
    }
}

private extension T01BranchComparisonTests {
    enum ProbeError: Error {
        case mismatch(String)
    }

    typealias Comparison = BranchComparison
    typealias Difference = BranchComparison.Difference
    typealias Role = BranchComparison.Role
    typealias Shape = BranchTrial.Shape

    var leftSplitFamily: Shape { .split(left: .split(left: .terminal, right: .terminal), right: .terminal) }
    var shallowFamily: Shape { .split(left: .terminal, right: .terminal) }

    func assertError(
        previous: Shape, proposed: Shape, rootID: String = "anchor", scope: String, bindings: BranchRouteBindings,
        code: String, location: [String], owner: String? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try Comparison.compare(previous: previous, proposed: proposed, rootID: rootID, scope: path(scope), bindings: bindings),
            file: file, line: line
        ) { error in
            let failure = error as? GenerationError
            XCTAssertEqual(failure?.code, code, file: file, line: line)
            XCTAssertEqual(failure?.operation, "compareBranches", file: file, line: line)
            XCTAssertEqual(failure?.path, location, file: file, line: line)
            XCTAssertEqual(failure?.ownerID, owner ?? rootID, file: file, line: line)
        }
    }

    func expectedChange(_ previous: Role?, _ proposed: Role?) throws -> Comparison.Change {
        if previous == proposed, let previous { return .unchanged(previous) }
        if previous == .terminal && proposed == .split { return .terminalToSplit }
        if previous == .split && proposed == .terminal { return .splitToTerminal }
        if let proposed { return .introduced(proposed) }
        if let previous { return .absent(previous) }
        throw ProbeError.mismatch("Both projected roles are absent")
    }

    func makeBindings(_ roles: [String: Role], prefix: String = "old-", excluding: Set<String> = []) throws -> BranchRouteBindings {
        var nodes: [BranchMembership.Node] = [
            .init(id: "anchor"), .init(id: "manual", parentID: "anchor"),
            .init(id: "other"), .init(id: "other-child", parentID: "other")
        ]
        var live: [BranchRouteBindings.Binding] = [
            .init(branchID: "other-child", route: .init(path: [.right], rootID: "other"))
        ]
        roles.keys.sorted().reversed().filter { !$0.isEmpty }.forEach { route in
            let id = prefix + route
            let parent = route.count == 1 ? "anchor" : prefix + String(route.dropLast())
            nodes.append(.init(id: id, parentID: parent))
            if !excluding.contains(route) {
                live.append(.init(branchID: id, route: .init(path: path(route), rootID: "anchor")))
            }
        }
        return try BranchRouteBindings(membership: BranchMembership(nodes: nodes), bindings: live)
    }

    func path(_ route: String) -> Comparison.Path {
        route.map { $0 == "L" ? .left : .right }
    }

    func projectRoles(_ shape: Shape) -> [String: Role] {
        func terminalPaths(_ shape: Shape, at prefix: String) -> [String] {
            switch shape {
            case .terminal: [prefix]
            case .split(let left, let right): terminalPaths(left, at: prefix + "L") + terminalPaths(right, at: prefix + "R")
            }
        }
        return terminalPaths(shape, at: "").reduce(into: [:]) { roles, terminal in
            roles[terminal] = .terminal
            (0..<terminal.count).forEach { roles[String(terminal.prefix($0))] = .split }
        }
    }
}
