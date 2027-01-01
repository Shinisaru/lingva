import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T01BranchRetryBindingTests: XCTestCase {
    func testAllocationFailuresStopAtTheRequestedRouteAndLeaveTheProjectionUntouched() async throws {
        let (_, seeded) = try await source()
        let current = BranchRetryBindings(seeded)
        let family = try XCTUnwrap(seeded.roots.last)
        let left = try id(at: [.left], under: family, in: current)
        let sibling = try id(at: [.right], under: family, in: current)
        let unrelated = try XCTUnwrap(seeded.roots.first).id.rawValue
        let original = current.nodes.map(\.id)
        let cases = [
            ("", "invalidRetryBranchID"), (" ", "invalidRetryBranchID"), ("É", "invalidRetryBranchID"),
            (String(repeating: "x", count: 257), "invalidRetryBranchID"),
            (left, "duplicateRetryBranchID"), (sibling, "duplicateRetryBranchID"),
            (unrelated, "duplicateRetryBranchID"), ("past-reserved", "duplicateRetryBranchID")
        ]
        cases.forEach { supplied, code in
            var requests: [Path] = []
            assertError(code, owner: family.id.rawValue, path: ["routes", "L", "branchID"]) {
                try current.retry(selectedID: left, variation: .alternative(5), reservedIDs: ["past-reserved"]) { route in
                    requests.append(route.path)
                    return supplied
                }
            }
            XCTAssertEqual(requests, [[.left]])
        }

        var requests: [Path] = []
        assertError("duplicateRetryBranchID", owner: family.id.rawValue, path: ["routes", "LL", "branchID"]) {
            try current.retry(selectedID: left, variation: .alternative(5), reservedIDs: []) { route in
                requests.append(route.path)
                return "new"
            }
        }
        XCTAssertEqual(requests, [[.left], [.left, .left]])
        XCTAssertThrowsError(try current.retry(selectedID: left, variation: .alternative(5), reservedIDs: []) { _ in
            throw Refusal()
        }) { error in
            XCTAssertEqual(error as? Refusal, Refusal())
        }
        assertError("unknownRetryTaxon", owner: "unknown", path: ["selectedID"]) {
            try current.retry(selectedID: "unknown", reservedIDs: []) { _ in throw Refusal() }
        }
        XCTAssertThrowsError(try current.retry(selectedID: left, variation: .alternative(0), reservedIDs: []) { _ in
            XCTFail("Invalid variation reached the allocator")
            throw Refusal()
        }) { error in
            XCTAssertEqual((error as? GenerationError)?.path, ["variant"])
        }
        XCTAssertEqual(current.nodes.map(\.id), original)
        XCTAssertEqual(current.bindings.status(of: left), .bound(.init(path: [.left], rootID: family.id.rawValue)))
    }

    func testMixedRootsMatchDirectSeededRetriesAndAnIndependentBindingScan() async throws {
        let (record, seeded) = try await source()
        var comparisons = 0
        var changed = 0
        var noDraws = 0
        try [BranchTrial.SplitRate.oneHalf, .oneQuarter, .oneEighth].forEach { rate in
            let snapshot = try SeededBranchPreview.make(
                record: record, rootIDs: seeded.roots.map(\.id), settings: .init(splitRate: rate, rootVariant: 4),
                branchID: { makeID("initial", $0) }
            )
            let source = BranchRetryBindings(snapshot)
            let inputs: [Variation] = [.current] + (1...12).map { .alternative(UInt64($0)) }
            try source.nodes.forEach { selected in
                try inputs.forEach { variation in
                    let direct = try snapshot.retry(selectedID: selected.id, variation: variation)
                    var requests: [Route] = []
                    let result = try source.retry(selectedID: selected.id, variation: variation, reservedIDs: []) { route in
                        requests.append(route)
                        return makeID("next", route)
                    }
                    XCTAssertEqual(result.replay, direct.replay)
                    XCTAssertEqual(result.scope, .init(path: direct.structural.scope, rootID: selected.rootID))
                    XCTAssertEqual(result.differences, direct.structural.differences)
                    try assertMatchesScan(result, from: source, requests: requests)
                    comparisons += 1
                    if !requests.isEmpty { changed += 1 }
                    if direct.replay.draws.isEmpty { noDraws += 1 }
                }
            }
        }
        XCTAssertGreaterThan(comparisons, 300)
        XCTAssertGreaterThan(changed, 100)
        XCTAssertGreaterThan(noDraws, 30)
    }

    func testSameShapeRetryKeepsIDsAndUpdatesOnlyScopedDrawEvidence() async throws {
        let (record, seeded) = try await source()
        let initial = BranchRetryBindings(seeded)
        let family = try XCTUnwrap(seeded.roots.last)
        let right = try id(at: [.right], under: family, in: initial)
        let result = try initial.retry(selectedID: right, variation: .alternative(10), reservedIDs: []) { _ in throw Refusal() }
        XCTAssertEqual(result.replay.proposed.shape, family.snapshot.shape)
        XCTAssertEqual(result.replay.draws.map(\.variant), [10, 10, 10])
        XCTAssertEqual(result.retainedIDs, initial.nodes.map(\.id))
        XCTAssertTrue(result.retiredIDs.isEmpty && result.provisionalIDs.isEmpty)
        let updated = try XCTUnwrap(result.projection.roots.last)
        XCTAssertEqual(updated.state.draws.map(\.variant), [4, 10, 10, 10])
        XCTAssertEqual(updated.state.draws.map(\.request.route), [.left, .right, .rightLeft, .rightRight])
        XCTAssertEqual(result.projection.roots.dropLast(), initial.roots.dropLast())
        let replayed = try result.projection.retry(selectedID: family.id.rawValue, reservedIDs: []) { _ in throw Refusal() }
        XCTAssertEqual(replayed.replay.draws, updated.state.draws)
        XCTAssertEqual(replayed.projection.roots, result.projection.roots)
        XCTAssertEqual(replayed.retainedIDs, result.retainedIDs)
        XCTAssertTrue(replayed.retiredIDs.isEmpty && replayed.provisionalIDs.isEmpty)

        let snapshot = try SeededBranchPreview.make(
            record: record, rootIDs: [family.id], settings: .init(splitRate: .oneQuarter, rootVariant: 9),
            branchID: { makeID("deep", $0) }
        )
        let deep = BranchRetryBindings(snapshot)
        let terminal = try id(at: [.right, .left, .left], under: family, in: deep)
        let noDraw = try deep.retry(selectedID: terminal, variation: .alternative(11), reservedIDs: []) { _ in throw Refusal() }
        XCTAssertTrue(noDraw.replay.draws.isEmpty && noDraw.provisionalIDs.isEmpty && noDraw.retiredIDs.isEmpty)
        XCTAssertEqual(noDraw.projection.roots, deep.roots)
        let isolate = try XCTUnwrap(initial.roots.first { $0.state.kind == .isolate })
        let unchanged = try initial.retry(selectedID: isolate.state.id.rawValue, reservedIDs: []) { _ in throw Refusal() }
        XCTAssertTrue(unchanged.replay.draws.isEmpty && unchanged.provisionalIDs.isEmpty && unchanged.retiredIDs.isEmpty)
        XCTAssertEqual(unchanged.projection.roots, initial.roots)
        XCTAssertEqual(isolate.terminals, [.lineage(isolate.state.id)])
    }

    func testShrinkAndRegrowthRetireChangedRolesAndNeverReuseReservedIDs() async throws {
        let project = try await acceptedProject()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("T01RetryBindings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("draft.lingvagen")
        try await project.save(to: archive)
        let frozen = try Data(contentsOf: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let record = await reopened.record
        let initial = BranchRetryBindings(try seeded(record))
        let original = try XCTUnwrap(initial.roots.last)
        let family = original.state
        let right = try id(at: [.right], under: family, in: initial)
        let rightLeft = try id(at: [.right, .left], under: family, in: initial)
        let rightRight = try id(at: [.right, .right], under: family, in: initial)
        let shrink = try initial.retry(selectedID: right, variation: .alternative(5), reservedIDs: []) { makeID("shrink", $0) }
        let shrunken = shrink.projection
        let terminal = try id(at: [.right], under: family, in: shrunken)
        XCTAssertNotEqual(terminal, right)
        XCTAssertEqual(shrink.retiredIDs, [right, rightLeft, rightRight])
        XCTAssertEqual(shrink.provisionalIDs, [terminal])
        XCTAssertEqual(shrunken.forest.children(of: terminal), [])
        XCTAssertEqual(shrunken.bindings.status(of: right), .unknown)
        assertError("unknownRetryTaxon", owner: right, path: ["selectedID"]) {
            try shrunken.retry(selectedID: right, reservedIDs: []) { _ in throw Refusal() }
        }

        let reservations = Set(shrink.retiredIDs)
        assertError("duplicateRetryBranchID", owner: family.id.rawValue, path: ["routes", "R", "branchID"]) {
            try shrunken.retry(selectedID: terminal, variation: .alternative(4), reservedIDs: reservations) { _ in right }
        }
        assertError("duplicateRetryBranchID", owner: family.id.rawValue, path: ["routes", "RL", "branchID"]) {
            try shrunken.retry(selectedID: terminal, variation: .alternative(4), reservedIDs: reservations) { route in
                route.path == [.right, .left] ? rightLeft : makeID("regrow", route)
            }
        }
        var requests: [Route] = []
        let regrowth = try shrunken.retry(selectedID: terminal, variation: .alternative(4), reservedIDs: reservations) { route in
            requests.append(route)
            return makeID("next", route)
        }
        XCTAssertEqual(requests.map(\.path), [[.right], [.right, .left], [.right, .right]])
        XCTAssertEqual(regrowth.retiredIDs, [terminal])
        XCTAssertTrue(Set(regrowth.provisionalIDs).isDisjoint(with: reservations))
        XCTAssertEqual(regrowth.projection.roots.last?.state, original.state)
        XCTAssertEqual(regrowth.projection.roots.dropLast(), initial.roots.dropLast())
        try assertMatchesScan(regrowth, from: shrunken, requests: requests)
        XCTAssertEqual(initial.forest.children(of: right), [rightLeft, rightRight])
        let after = await reopened.record
        XCTAssertEqual(after, record)
        XCTAssertEqual(try Data(contentsOf: archive), frozen)
    }
}

private extension T01BranchRetryBindingTests {
    struct PathRole {
        let path: Path
        let split: Bool
    }

    struct Refusal: Equatable, Error {}

    typealias Path = BranchComparison.Path
    typealias Route = BranchRouteBindings.Route

    func acceptedProject() async throws -> GenerationProject {
        let project = try GenerationProject(seed: 42, sources: [
            .init(name: "Same", counts: .exact(families: 1, isolates: 0)),
            .init(name: "Same", counts: .exact(families: 1, isolates: 0)),
            .init(name: "Isolate", counts: .exact(families: 0, isolates: 1))
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        return project
    }

    func assertError<T>(
        _ code: String, owner: String, path: [String], file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            let diagnostic = error as? GenerationError
            XCTAssertEqual(diagnostic?.code, code, file: file, line: line)
            XCTAssertEqual(diagnostic?.ownerID, owner, file: file, line: line)
            XCTAssertEqual(diagnostic?.path, path, file: file, line: line)
        }
    }

    func assertMatchesScan(_ result: BranchRetryBindings.Result, from source: BranchRetryBindings, requests: [Route]) throws {
        var expectedRequests: [Route] = []
        let projection = result.projection
        let oldIDs = Set(source.nodes.map(\.id))
        let proposedIDs = Set(projection.nodes.map(\.id))
        let expectedNodes = try zip(source.roots, projection.roots).flatMap { before, after in
            let rootID = before.state.id.rawValue
            let prior = Dictionary(uniqueKeysWithValues: scan(before.state.snapshot.shape).map { ($0.path, $0.split) })
            let proposed = scan(after.state.snapshot.shape)
            var assigned: [Path: String] = [:]
            let expected = try proposed.map { node in
                let route = Route(path: node.path, rootID: rootID)
                if route.path.isEmpty {
                    assigned[[]] = rootID
                    return rootID
                }
                let parent = try XCTUnwrap(assigned[Array(route.path.dropLast())])
                let oldID = source.bindings.branchID(at: route)
                let expectedID: String
                if let oldID, prior[node.path] == node.split, source.forest.parent(of: oldID) == parent {
                    expectedID = oldID
                } else {
                    expectedRequests.append(route)
                    expectedID = makeID("next", route)
                }
                assigned[node.path] = expectedID
                XCTAssertEqual(projection.forest.parent(of: expectedID), parent)
                XCTAssertEqual(projection.bindings.status(of: expectedID), .bound(route))
                XCTAssertEqual(projection.bindings.branchID(at: route), expectedID)
                return expectedID
            }

            try proposed.forEach { node in
                let expectedID = try XCTUnwrap(assigned[node.path])
                let children = proposed.filter { $0.path.count == node.path.count + 1 && $0.path.starts(with: node.path) }
                XCTAssertEqual(projection.forest.children(of: expectedID), children.compactMap { assigned[$0.path] })
            }
            let terminals = try proposed.filter { !$0.split }.map { node -> AutomaticBranchForest.Terminal in
                if node.path.isEmpty { return .lineage(before.state.id) }
                return .branch(try XCTUnwrap(assigned[node.path]))
            }
            XCTAssertEqual(after.terminals, terminals)
            return expected
        }
        XCTAssertEqual(expectedRequests, requests)
        XCTAssertEqual(projection.nodes.map(\.id), expectedNodes)
        XCTAssertEqual(result.provisionalIDs, expectedNodes.filter { !oldIDs.contains($0) })
        XCTAssertEqual(result.retainedIDs, expectedNodes.filter { oldIDs.contains($0) })
        XCTAssertEqual(result.retiredIDs, source.nodes.map(\.id).filter { !proposedIDs.contains($0) })
        XCTAssertEqual(projection.roots.map(\.state.id), source.roots.map(\.state.id))
    }

    func id(at path: Path, under root: SeededBranchPreview.Root, in projection: BranchRetryBindings) throws -> String {
        try XCTUnwrap(projection.bindings.branchID(at: Route(path: path, rootID: root.id.rawValue)))
    }

    func makeID(_ prefix: String, _ route: Route) -> String {
        "\(prefix):\(route.rootID):\(route.path.map(\.rawValue).joined())"
    }

    func scan(_ shape: BranchTrial.Shape, at path: Path = []) -> [PathRole] {
        switch shape {
        case .terminal:
            [.init(path: path, split: false)]
        case .split(let left, let right):
            [.init(path: path, split: true)] + scan(left, at: path + [.left]) + scan(right, at: path + [.right])
        }
    }

    func seeded(_ record: ProjectRecord) throws -> SeededBranchPreview {
        let roots = try record.sources.map { try XCTUnwrap($0.snapshot.lineages.first).id }
        return try SeededBranchPreview.make(
            record: record, rootIDs: [roots[1], roots[2], roots[0]], settings: .init(splitRate: .oneQuarter, rootVariant: 4),
            branchID: { makeID("initial", $0) }
        )
    }

    func source() async throws -> (ProjectRecord, SeededBranchPreview) {
        let project = try await acceptedProject()
        let record = await project.record
        let checked = try ProjectRecord.decode(record.encode())
        return (checked, try seeded(checked))
    }
}
