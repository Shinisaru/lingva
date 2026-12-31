import Dispatch
@testable import LingvaGenerator
import XCTest

@MainActor
final class T01BranchDrawStreamTests: XCTestCase {
    func testAcceptedReplacementChangesBirthAndPreservesTheOtherRoot() async throws {
        let history = try await acceptedReplacement()
        let before = try expand(history.before, roots: [history.previousID, history.otherID])
        let after = try expand(history.after, roots: [history.replacementID, history.otherID])
        let reordered = try expand(history.after, roots: [history.otherID, history.replacementID])
        let prior = try XCTUnwrap(before.roots.first)
        let replacement = try XCTUnwrap(after.roots.first)

        XCTAssertEqual(prior.birth, .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 1))
        XCTAssertEqual(replacement.birth, .init(birthSlot: 1, occurrence: 3, sourceOrdinal: 1))
        XCTAssertNotEqual(prior.id, replacement.id)
        XCTAssertEqual(try LineageHistory(record: history.after).births[prior.id], prior.birth)
        XCTAssertEqual(prior.trial.activeRequests.map(\.route), [.left, .right])
        XCTAssertEqual(replacement.trial.activeRequests.map(\.route), [.left, .right, .rightLeft, .rightRight])
        XCTAssertEqual(prior.trial.shape, .split(left: .terminal, right: .terminal))
        XCTAssertEqual(
            replacement.trial.shape,
            .split(left: .terminal, right: .split(left: .terminal, right: .split(left: .terminal, right: .terminal)))
        )
        XCTAssertEqual(before.roots.last, after.roots.last)
        XCTAssertEqual(reordered.roots, Array(after.roots.reversed()))

        let request = BranchTrial.Request(bound: .max, route: .left)
        XCTAssertEqual(try BranchDrawStream(seed: 42, birth: prior.birth, variant: 0).draw(request), 0xE197_67A1_F3C5_4DA1)
        XCTAssertEqual(
            try BranchDrawStream(seed: 42, birth: replacement.birth, variant: 0).draw(request), 0x815D_C1AC_196D_FE85
        )
    }

    func testDrawOrderAndConcurrentReplayUseTheSameCoordinates() throws {
        let stream = try BranchDrawStream(seed: 42, birth: .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 1), variant: 0)
        let routes: [BranchTrial.Route] = [.left, .right, .leftLeft, .leftRight, .rightLeft, .rightRight]
        let expected: [UInt64] = [1, 2, 3, 3, 0, 3]
        let order = [5, 1, 4, 2, 0, 3, 5, 4, 0]
        DispatchQueue.concurrentPerform(iterations: order.count) { position in
            let index = order[position]
            XCTAssertEqual(try? stream.draw(.init(bound: 4, route: routes[index])), expected[index])
        }
        let reverse = try routes.reversed().map { try stream.draw(.init(bound: 4, route: $0)) }
        XCTAssertEqual(reverse, Array(expected.reversed()))
    }

    func testInjectedRejectionRestartsAtZeroAndAcceptsTheThreshold() throws {
        let request = BranchTrial.Request(bound: 10, route: .rightLeft)
        let stream = try BranchDrawStream(seed: 42, birth: firstBirth, variant: 1) { supplied, attempt in
            XCTAssertEqual(supplied, request)
            switch attempt {
            case 0: return 0
            case 1: return 5
            case 2: return 6
            default:
                XCTFail("Unexpected draw attempt \(attempt)")
                return 16
            }
        }
        XCTAssertEqual(try stream.draw(request), 6)
        XCTAssertEqual(try stream.draw(request), 6)
    }

    func testPythonVectorsCoverEveryRouteAndFullWidthFields() throws {
        // Generated with Python hashlib and struct.pack(">7Q", ...).
        let initial = try BranchDrawStream(seed: 42, birth: firstBirth, variant: 0)
        XCTAssertEqual(try draws(initial, bound: .max), [
            0xE197_67A1_F3C5_4DA1, 0x304C_C490_E046_32CA, 0xD297_0C72_AF41_0647,
            0xD109_37CE_960F_809F, 0xDC1F_34B1_D822_5C2C, 0x6F81_C521_B3BD_F32F
        ])
        let wide = try BranchDrawStream(
            seed: .max, birth: .init(birthSlot: .max, occurrence: 0x8899_AABB_CCDD_EEFF, sourceOrdinal: 0x0102_0304_0506_0708),
            variant: .max
        )
        XCTAssertEqual(try draws(wide, bound: .max), [
            0xA656_A023_B10E_50A8, 0xDF78_714B_84E7_DAD1, 0x2798_A1B5_9898_250E,
            0x6EE7_7F71_420A_174C, 0x4E25_35CC_BC73_91CE, 0x45E3_C455_DB21_8BE4
        ])
    }

    func testPythonVectorsIncludeRejectionsInTheDefaultCandidate() throws {
        let stream = try BranchDrawStream(seed: 42, birth: firstBirth, variant: 0)
        let bound = (UInt64(1) << 63) + 1
        // Python accepts R on attempt 1 and RR on attempt 4 with this bound.
        XCTAssertEqual(try draws(stream, bound: bound), [
            0x6197_67A1_F3C5_4DA0, 0x6238_7902_4CB3_FCCC, 0x5297_0C72_AF41_0646,
            0x5109_37CE_960F_809E, 0x5C1F_34B1_D822_5C2B, 0x74D1_56AF_DD7A_01E5
        ])
    }

    func testScopedRetryReusesBirthCoordinatesAndLeavesDisjointBranchesAlone() async throws {
        let history = try await acceptedReplacement()
        let current = try expand(history.after, roots: [history.replacementID, history.otherID])
        let root = try XCTUnwrap(current.roots.first)
        let membership = try BranchMembership(nodes: current.nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        let bindings = current.nodes.compactMap { node -> BranchRouteBindings.Binding? in
            switch current.bindings.status(of: node.id) {
            case .bound(let route): .init(branchID: node.id, route: route)
            case .unbound, .unknown: nil
            }
        }
        let selected = try XCTUnwrap(current.bindings.branchID(at: .init(path: [.right], rootID: root.id.rawValue)))
        let kinds = Dictionary(uniqueKeysWithValues: current.roots.map { ($0.id.rawValue, $0.kind) })
        let previous = Dictionary(uniqueKeysWithValues: current.roots.map { ($0.id.rawValue, $0.trial.shape) })

        let same = try BranchDrawStream(seed: history.after.seed, birth: root.birth, variant: 0)
        var sameCalls: [BranchTrial.Request] = []
        let replay = try BranchRetryPreview.make(
            selectedID: selected, in: membership, bindings: bindings, lineageKinds: kinds, previousShapes: previous
        ) { request in
            sameCalls.append(request)
            return try same.draw(request)
        }
        XCTAssertEqual(replay.activeRequests, sameCalls)
        XCTAssertEqual(sameCalls.map(\.route), [.right, .rightLeft, .rightRight])
        XCTAssertEqual(replay.trial.shape, root.trial.shape)
        XCTAssertTrue(replay.differences.allSatisfy { $0.change == .unchanged(.split) || $0.change == .unchanged(.terminal) })

        let alternate = try BranchDrawStream(seed: history.after.seed, birth: root.birth, variant: 4)
        var alternateCalls: [BranchTrial.Request] = []
        let scoped = try BranchRetryPreview.make(
            selectedID: selected, in: membership, bindings: bindings, lineageKinds: kinds, previousShapes: previous
        ) { request in
            alternateCalls.append(request)
            return try alternate.draw(request)
        }
        let whole = try BranchTrial.run(kind: .family, draw: alternate.draw)
        XCTAssertEqual(whole.shape, .split(left: .split(left: .terminal, right: .terminal), right: .terminal))
        XCTAssertEqual(scoped.activeRequests, alternateCalls)
        XCTAssertEqual(alternateCalls.map(\.route), [.right])
        XCTAssertEqual(scoped.trial.shape, .split(left: .terminal, right: .terminal))
        XCTAssertEqual(scoped.scope, [.right])
        XCTAssertTrue(scoped.differences.allSatisfy { $0.path.first == .right })
        XCTAssertEqual(scoped.differences.first?.change, .splitToTerminal)
    }

    func testZeroCoordinatesAndBoundsFailAtTheAuthoredField() throws {
        let invalid: [(LineageHistory.Birth, String)] = [
            (.init(birthSlot: 1, occurrence: 1, sourceOrdinal: 0), "sourceOrdinal"),
            (.init(birthSlot: 0, occurrence: 1, sourceOrdinal: 1), "birthSlot"),
            (.init(birthSlot: 1, occurrence: 0, sourceOrdinal: 1), "occurrence")
        ]
        invalid.forEach { birth, field in
            do {
                _ = try BranchDrawStream(seed: 0, birth: birth, variant: 0)
                XCTFail("Accepted invalid \(field)")
            } catch {
                XCTAssertEqual((error as? GenerationError)?.code, "invalidValue")
                XCTAssertEqual((error as? GenerationError)?.path, [field])
            }
        }
        let stream = try BranchDrawStream(seed: 0, birth: firstBirth, variant: 0) { request, attempt in
            XCTAssertEqual(request.bound, 1)
            XCTAssertEqual(attempt, 0)
            return .max
        }
        XCTAssertThrowsError(try stream.draw(.init(bound: 0, route: .left))) { error in
            XCTAssertEqual((error as? GenerationError)?.path, ["bound"])
        }
        XCTAssertEqual(try stream.draw(.init(bound: 1, route: .left)), 0)
    }
}

private extension T01BranchDrawStreamTests {
    struct Replacement {
        let after: ProjectRecord
        let before: ProjectRecord
        let otherID: LineageID
        let previousID: LineageID
        let replacementID: LineageID
    }

    func acceptedReplacement() async throws -> Replacement {
        let project = try GenerationProject(seed: 42, sources: [
            SourceSpec(name: "Same", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Same", counts: .exact(families: 1, isolates: 0))
        ])
        let initial = try await project.run(.families())
        _ = try await project.acceptProposal(initial.token)
        let beforeRecord = await project.record
        let before = try ProjectRecord.decode(beforeRecord.encode())
        let source = try XCTUnwrap(before.sources.first?.snapshot)
        let previous = try XCTUnwrap(source.lineages.first)
        let other = try XCTUnwrap(before.sources.last?.snapshot.lineages.first)
        let isolate = try await project.run(.families(for: source.id, counts: .exact(families: 0, isolates: 1)))
        _ = try await project.acceptProposal(isolate.token)
        let regrowth = try await project.run(.families(for: source.id, counts: .exact(families: 1, isolates: 0)))
        _ = try await project.acceptProposal(regrowth.token)
        let afterRecord = await project.record
        let after = try ProjectRecord.decode(afterRecord.encode())
        let replacement = try XCTUnwrap(after.sources.first?.snapshot.lineages.first)
        return Replacement(after: after, before: before, otherID: other.id, previousID: previous.id, replacementID: replacement.id)
    }

    func draws(_ stream: BranchDrawStream, bound: UInt64) throws -> [UInt64] {
        let routes: [BranchTrial.Route] = [.left, .right, .leftLeft, .leftRight, .rightLeft, .rightRight]
        return try routes.map { try stream.draw(.init(bound: bound, route: $0)) }
    }

    func expand(_ record: ProjectRecord, roots: [LineageID]) throws -> AutomaticBranchForest {
        try AutomaticBranchForest.run(record: record, rootIDs: roots) { birth, request in
            try BranchDrawStream(seed: record.seed, birth: birth, variant: 0).draw(request)
        } branchID: { route in
            "preview:\(route.rootID):\(route.path.map(\.rawValue).joined())"
        }
    }

    var firstBirth: LineageHistory.Birth {
        .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 1)
    }
}
