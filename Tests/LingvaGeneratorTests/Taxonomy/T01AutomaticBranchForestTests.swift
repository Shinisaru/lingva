import Foundation
@testable import LingvaGenerator
import XCTest

@MainActor
final class T01AutomaticBranchForestTests: XCTestCase {
    func testAllForcedTapesProjectOrderedNodesBindingsAndTerminals() async throws {
        let fixture = try await acceptedRoots()
        let record = try await validatedRecord(of: fixture.project)
        let anchor = fixture.first.id
        let birth = Birth(birthSlot: 1, occurrence: 1, sourceOrdinal: 1)
        let coordinates = ["L", "R", "LL", "LR", "RL", "RR"]
        var shapes: Set<[String]> = []
        try (0..<64).forEach { tape in
            let splits = Set(coordinates.enumerated().compactMap { index, spelling in
                tape & (1 << index) == 0 ? nil : spelling
            })
            // A coordinate exists exactly when every proper nonempty prefix split.
            let paths = allPaths.filter { path in
                (1..<path.count).allSatisfy { splits.contains(String(path.prefix($0))) }
            }
            let leaves = paths.filter { !splits.contains($0) }
            let active = paths.filter { $0.count < 3 }
            var trace: [Event] = []
            let result = try AutomaticBranchForest.run(record: record, rootIDs: [anchor]) { actualBirth, request in
                trace.append(.draw(actualBirth, request.route.rawValue, request.bound))
                return splits.contains(request.route.rawValue) ? 0 : request.bound - 1
            } branchID: { route in
                trace.append(.allocate(route))
                return suppliedID(route)
            }

            try assertFamily(result, anchor: anchor, birth: birth, paths: paths, leaves: leaves, detail: "tape \(tape)")
            let root = try XCTUnwrap(result.roots.first)
            XCTAssertEqual(root.trial.activeRequests.map(\.route.rawValue), active, "tape \(tape)")
            XCTAssertEqual(trace, events(anchor: anchor, birth: birth, draws: active, paths: paths, bound: 4), "tape \(tape)")
            XCTAssertEqual(result.nodes.map(\.id), expectedIDs(anchor: anchor, paths: paths))
            XCTAssertEqual(result.forest.depthFirst, result.nodes.map(\.id))
            shapes.insert(shapePaths(root.trial.shape))
        }
        XCTAssertEqual(shapes.count, 25)
    }

    func testEmptyAndIsolateSelectionsDoNotCallProviders() async throws {
        let fixture = try await acceptedRoots()
        let record = try await validatedRecord(of: fixture.project)
        let isolate = fixture.isolate.id
        let refusal = ProviderRefusal(marker: "provider work is unexpected")
        try [[], [isolate]].forEach { requested in
            let result = try AutomaticBranchForest.run(record: record, rootIDs: requested) { _, _ in
                throw refusal
            } branchID: { _ in
                throw refusal
            }
            XCTAssertEqual(result.roots.map(\.id), requested)
            XCTAssertEqual(result.nodes.map(\.id), requested.map(\.rawValue))
            XCTAssertEqual(result.forest.roots, requested.map(\.rawValue))
            XCTAssertEqual(result.forest.depthFirst, requested.map(\.rawValue))
            if let root = result.roots.first {
                XCTAssertEqual(root.kind, .isolate)
                XCTAssertEqual(root.birth, .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 3))
                XCTAssertEqual(root.terminals, [.lineage(isolate)])
                XCTAssertEqual(root.trial.shape, .terminal)
                XCTAssertTrue(root.trial.activeRequests.isEmpty)
                XCTAssertEqual(result.forest.children(of: isolate.rawValue), [])
                XCTAssertEqual(result.bindings.status(of: isolate.rawValue), .unbound)
                XCTAssertNil(result.bindings.branchID(at: route(isolate, "L")))
            }
        }
    }

    func testMalformedRootRequestsFailPreflightBeforeEitherProvider() async throws {
        let fixture = try await acceptedRoots()
        let replacement = try await replaceFirst(in: fixture)
        let record = try await validatedRecord(of: fixture.project)
        let missing = try LineageID(rawValue: "never-accepted")
        let failures = [
            (replacement.id, "duplicateAutomaticRoot"),
            (fixture.first.id, "retiredAutomaticRoot"),
            (missing, "missingAutomaticRoot")
        ]
        failures.forEach { badID, code in
            var draws = 0
            var allocations = 0
            assertFailure(code, owner: badID, path: ["roots", "1"]) {
                try AutomaticBranchForest.run(record: record, rootIDs: [replacement.id, badID]) { _, _ in
                    draws += 1
                    return 1
                } branchID: { route in
                    allocations += 1
                    return suppliedID(route)
                }
            }
            XCTAssertEqual(draws, 0, code)
            XCTAssertEqual(allocations, 0, code)
        }
    }

    func testProviderErrorsPropagateWithoutFurtherCalls() async throws {
        let fixture = try await acceptedRoots()
        let record = try await validatedRecord(of: fixture.project)
        let anchor = fixture.first.id
        let before = Birth(birthSlot: 1, occurrence: 1, sourceOrdinal: 1)

        let drawRefusal = ProviderRefusal(marker: "draw LR")
        var drawTrace: [Event] = []
        XCTAssertThrowsError(try AutomaticBranchForest.run(record: record, rootIDs: [anchor]) { birth, request in
            drawTrace.append(.draw(birth, request.route.rawValue, request.bound))
            if request.route == .leftRight { throw drawRefusal }
            return request.route == .left ? 0 : 1
        } branchID: { route in
            drawTrace.append(.allocate(route))
            return suppliedID(route)
        }) {
            XCTAssertEqual($0 as? ProviderRefusal, drawRefusal)
        }
        XCTAssertEqual(drawTrace, events(anchor: anchor, birth: before, draws: ["L", "LL", "LR"], paths: [], bound: 4))

        let idRefusal = ProviderRefusal(marker: "allocate LR")
        var idTrace: [Event] = []
        XCTAssertThrowsError(try AutomaticBranchForest.run(record: record, rootIDs: [anchor]) { birth, request in
            idTrace.append(.draw(birth, request.route.rawValue, request.bound))
            return request.route == .left ? 0 : 1
        } branchID: { route in
            idTrace.append(.allocate(route))
            if spelling(route) == "LR" { throw idRefusal }
            return suppliedID(route)
        }) {
            XCTAssertEqual($0 as? ProviderRefusal, idRefusal)
        }
        XCTAssertEqual(idTrace, events(anchor: anchor, birth: before, draws: ["L", "LL", "LR", "R"], paths: ["L", "LL", "LR"], bound: 4))
    }

    func testRejectsMalformedBranchIDsAndAllAcceptedLineageCollisions() async throws {
        let fixture = try await acceptedRoots()
        let replacement = try await replaceFirst(in: fixture)
        let record = try await validatedRecord(of: fixture.project)
        let anchor = replacement.id
        let path = ["roots", "1", "routes", "R", "branchID"]
        let lexicalFailures = ["", "bad/id", "é", String(repeating: "x", count: 257)]
        lexicalFailures.forEach { malformed in
            assertFailure("invalidAutomaticBranchID", owner: anchor, path: path) {
                try AutomaticBranchForest.run(record: record, rootIDs: [fixture.isolate.id, anchor], draw: { _, _ in 1 }) { route in
                    spelling(route) == "R" ? malformed : suppliedID(route)
                }
            }
        }
        [anchor, fixture.isolate.id, fixture.second.id, fixture.first.id].forEach { collision in
            assertFailure("duplicateAutomaticBranchID", owner: anchor, path: path) {
                try AutomaticBranchForest.run(record: record, rootIDs: [fixture.isolate.id, anchor], draw: { _, _ in 1 }) { route in
                    spelling(route) == "R" ? collision.rawValue : suppliedID(route)
                }
            }
        }

        assertFailure(
            "duplicateAutomaticBranchID", owner: fixture.second.id, path: ["roots", "1", "routes", "L", "branchID"]
        ) {
            try AutomaticBranchForest.run(record: record, rootIDs: [anchor, fixture.second.id], draw: { _, _ in 1 }) { route in
                spelling(route) == "L" ? "shared-left" : suppliedID(route)
            }
        }
        assertFailure("duplicateAutomaticBranchID", owner: anchor, path: ["roots", "0", "routes", "LLR", "branchID"]) {
            try AutomaticBranchForest.run(record: record, rootIDs: [anchor], draw: { _, _ in 0 }) { route in
                ["L", "LLR"].contains(spelling(route)) ? "reused-id" : suppliedID(route)
            }
        }

        let maximum = String(repeating: "x", count: 249) + "Az0-_.:"
        let valid = try AutomaticBranchForest.run(record: record, rootIDs: [anchor], draw: { _, _ in 1 }) { route in
            spelling(route) == "L" ? maximum : suppliedID(route)
        }
        XCTAssertEqual(maximum.utf8.count, 256)
        XCTAssertEqual(valid.bindings.branchID(at: route(anchor, "L")), maximum)
    }

    func testZIPReopenAndRequestPermutationKeepScopedBirthsAndProjections() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            "T01AutomaticForest-\(UUID().uuidString)", isDirectory: true
        )
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = directory.appendingPathComponent("automatic.lingvagen")
        let fixture = try await acceptedRoots()
        XCTAssertEqual(fixture.first.label, fixture.second.label)
        let replacement = try await replaceFirst(in: fixture)
        XCTAssertNotEqual(replacement.id, fixture.first.id)
        XCTAssertEqual(replacement.slot, fixture.first.slot)
        XCTAssertEqual(replacement.label, fixture.second.label)

        let original = try await validatedRecord(of: fixture.project)
        try await fixture.project.save(to: archive)
        let reopened = try await GenerationProject.open(from: archive)
        let archived = try await validatedRecord(of: reopened)
        XCTAssertEqual(archived, original)

        let earlier = fixture.second.id
        let later = replacement.id
        let isolate = fixture.isolate.id
        let earlierBirth = Birth(birthSlot: 1, occurrence: 1, sourceOrdinal: 2)
        let laterBirth = Birth(birthSlot: 1, occurrence: 3, sourceOrdinal: 1)
        let earlierPaths = ["L", "R"]
        let laterPaths = ["L", "LL", "LLL", "LLR", "LR", "R"]
        let earlierEvents = events(anchor: earlier, birth: earlierBirth, draws: ["L", "R"], paths: earlierPaths, bound: 8)
        let laterEvents = events(anchor: later, birth: laterBirth, draws: ["L", "LL", "LR", "R"], paths: laterPaths, bound: 8)
        let expectedIDsByRoot = [
            earlier: expectedIDs(anchor: earlier, paths: earlierPaths),
            later: expectedIDs(anchor: later, paths: laterPaths),
            isolate: [isolate.rawValue]
        ]
        let request = [earlier, isolate, later]
        let reversed = [later, isolate, earlier]
        let cases = [(original, request, earlierEvents + laterEvents), (archived, request, earlierEvents + laterEvents),
                     (archived, reversed, laterEvents + earlierEvents)]
        try cases.forEach { record, requested, expected in
            var trace: [Event] = []
            let result = try AutomaticBranchForest.run(record: record, rootIDs: requested, splitRate: .oneEighth) { birth, request in
                trace.append(.draw(birth, request.route.rawValue, request.bound))
                return birth.sourceOrdinal == 1 && [.left, .leftLeft].contains(request.route) ? 0 : 1
            } branchID: { route in
                trace.append(.allocate(route))
                return suppliedID(route)
            }

            XCTAssertEqual(result.roots.map(\.id), requested)
            XCTAssertEqual(result.nodes.map(\.id), requested.flatMap { expectedIDsByRoot[$0, default: []] })
            let orderedRoots = requested.sorted { $0.rawValue < $1.rawValue }
            XCTAssertEqual(result.forest.roots, orderedRoots.map(\.rawValue))
            XCTAssertEqual(result.forest.depthFirst, orderedRoots.flatMap { expectedIDsByRoot[$0, default: []] })
            XCTAssertEqual(trace, expected)
            XCTAssertEqual(result.bindings.status(of: fixture.first.id.rawValue), .unknown)
            XCTAssertEqual(result.roots.first { $0.id == isolate }?.terminals, [.lineage(isolate)])
            try assertFamily(result, anchor: earlier, birth: earlierBirth, paths: earlierPaths, leaves: ["L", "R"])
            try assertFamily(result, anchor: later, birth: laterBirth, paths: laterPaths, leaves: ["LLL", "LLR", "LR", "R"])
        }
    }
}

private extension T01AutomaticBranchForestTests {
    enum Event: Equatable {
        case allocate(Route)
        case draw(Birth, String, UInt64)
    }

    struct Fixture {
        let first: Lineage
        let isolate: Lineage
        let project: GenerationProject
        let second: Lineage
    }

    struct ProviderRefusal: Equatable, Error {
        let marker: String
    }

    typealias Birth = LineageHistory.Birth
    typealias Route = BranchRouteBindings.Route

    var allPaths: [String] {
        ["L", "LL", "LLL", "LLR", "LR", "LRL", "LRR", "R", "RL", "RLL", "RLR", "RR", "RRL", "RRR"]
    }

    func acceptedRoots() async throws -> Fixture {
        let project = try GenerationProject(seed: 42, sources: [
            SourceSpec(name: "Same", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Same", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Isolate", counts: .exact(families: 0, isolates: 1))
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        let snapshot = await project.inspect()
        let lineages = snapshot.sources.flatMap(\.lineages)
        XCTAssertEqual(lineages.map(\.kind), [.family, .family, .isolate])
        return try Fixture(first: XCTUnwrap(lineages.first), isolate: XCTUnwrap(lineages.last),
                           project: project, second: XCTUnwrap(lineages.dropFirst().first))
    }

    func assertFailure(
        _ code: String, owner: LineageID, path: [String],
        file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> AutomaticBranchForest
    ) {
        do {
            _ = try operation()
            XCTFail("Expected \(code) at \(path)", file: file, line: line)
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, code, file: file, line: line)
            XCTAssertEqual(error.operation, "automaticBranchForest", file: file, line: line)
            XCTAssertEqual(error.ownerID, owner.rawValue, file: file, line: line)
            XCTAssertEqual(error.path, path, file: file, line: line)
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }

    func assertFamily(
        _ result: AutomaticBranchForest, anchor: LineageID, birth: Birth, paths: [String], leaves: [String],
        detail: String = "", file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let root = try XCTUnwrap(result.roots.first { $0.id == anchor }, detail, file: file, line: line)
        let nodes = result.nodes.filter { $0.rootID == anchor.rawValue }
        XCTAssertEqual(root.kind, .family, detail, file: file, line: line)
        XCTAssertEqual(root.birth, birth, detail, file: file, line: line)
        XCTAssertEqual(shapePaths(root.trial.shape), paths, detail, file: file, line: line)
        XCTAssertEqual(root.terminals, leaves.map { .branch(suppliedID(route(anchor, $0))) }, detail, file: file, line: line)
        let ids = expectedIDs(anchor: anchor, paths: paths)
        XCTAssertEqual(nodes.map(\.id), ids, detail, file: file, line: line)
        XCTAssertEqual(result.forest.descendants(of: anchor.rawValue), Array(ids.dropFirst()), detail, file: file, line: line)
        XCTAssertEqual(result.bindings.status(of: anchor.rawValue), .unbound, detail, file: file, line: line)

        zip([""] + paths, nodes).forEach { path, node in
            let parentRoute = String(path.dropLast())
            let parent = path.isEmpty ? nil : parentRoute.isEmpty ? anchor.rawValue : suppliedID(route(anchor, parentRoute))
            let children = paths.filter { $0.hasPrefix(path) && $0.count == path.count + 1 }.map { suppliedID(route(anchor, $0)) }
            XCTAssertEqual(node.parentID, parent, detail, file: file, line: line)
            XCTAssertEqual(node.childIDs, children, detail, file: file, line: line)
            XCTAssertEqual(result.forest.parent(of: node.id), parent, detail, file: file, line: line)
            XCTAssertEqual(result.forest.children(of: node.id), children, detail, file: file, line: line)
            XCTAssertEqual(result.forest.root(of: node.id), anchor.rawValue, detail, file: file, line: line)
            if !path.isEmpty {
                XCTAssertEqual(result.bindings.status(of: node.id), .bound(route(anchor, path)), detail, file: file, line: line)
            }
        }
        allPaths.forEach { path in
            let binding = route(anchor, path)
            let expected = paths.contains(path) ? suppliedID(binding) : nil
            XCTAssertEqual(result.bindings.branchID(at: binding), expected, detail, file: file, line: line)
        }
    }

    func events(anchor: LineageID, birth: Birth, draws: [String], paths: [String], bound: UInt64) -> [Event] {
        draws.map { .draw(birth, $0, bound) } + paths.map { .allocate(route(anchor, $0)) }
    }

    func expectedIDs(anchor: LineageID, paths: [String]) -> [String] {
        [anchor.rawValue] + paths.map { suppliedID(route(anchor, $0)) }
    }

    func replaceFirst(in fixture: Fixture) async throws -> Lineage {
        let source = fixture.first.source
        let isolate = try await fixture.project.run(.families(for: source, counts: .exact(families: 0, isolates: 1)))
        _ = try await fixture.project.acceptProposal(isolate.token)
        let family = try await fixture.project.run(.families(for: source, counts: .exact(families: 1, isolates: 0)))
        _ = try await fixture.project.acceptProposal(family.token)
        let accepted = await fixture.project.inspect()
        return try XCTUnwrap(accepted.sources.first { $0.id == source }?.lineages.first)
    }

    func route(_ root: LineageID, _ spelling: String) -> Route {
        Route(path: spelling.map { $0 == "L" ? .left : .right }, rootID: root.rawValue)
    }

    func shapePaths(_ shape: BranchTrial.Shape, at path: String = "") -> [String] {
        let here = path.isEmpty ? [] : [path]
        switch shape {
        case .terminal: return here
        case .split(let left, let right):
            return here + shapePaths(left, at: path + "L") + shapePaths(right, at: path + "R")
        }
    }

    func spelling(_ route: Route) -> String {
        route.path.map(\.rawValue).joined()
    }

    func suppliedID(_ route: Route) -> String {
        // IDs sort the right sibling before the left sibling.
        let reversed = route.path.map { $0 == .left ? "z" : "a" }.joined()
        return "branch:\(route.rootID):\(reversed)"
    }

    func validatedRecord(of project: GenerationProject) async throws -> ProjectRecord {
        let record = await project.record
        return try ProjectRecord.decode(record.encode())
    }
}

