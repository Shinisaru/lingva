@testable import LingvaGenerator
import XCTest

@MainActor
final class T01BranchVariantReplayTests: XCTestCase {
    func testAlternativeRetiresDisappearedRoutesAndRecordsAnEqualShape() throws {
        let prior = Snapshot(
            shape: .split(left: .terminal, right: .split(left: .terminal, right: .terminal)), rootVariant: 7,
            variants: [.left: 11, .right: 41, .rightLeft: 51, .rightRight: 61]
        )
        let collapse = try BranchVariantReplay.run(in: prior, at: [.right], seed: 42, birth: birth, variation: .alternative(91)) {
            variant, request in
            XCTAssertEqual(variant, 91)
            XCTAssertEqual(request, .init(bound: 4, route: .right))
            return 1
        }
        XCTAssertEqual(collapse.proposed.shape, .split(left: .terminal, right: .terminal))
        XCTAssertEqual(collapse.proposed.variants, [.left: 11, .right: 91])
        XCTAssertEqual(collapse.retiredVariants, [.rightLeft: 51, .rightRight: 61])

        let equal = try BranchVariantReplay.run(
            in: collapse.proposed, at: [.right], seed: 42, birth: birth, variation: .alternative(.max)
        ) { _, _ in 2 }
        XCTAssertEqual(equal.proposed.shape, collapse.proposed.shape)
        XCTAssertEqual(equal.draws, [.init(request: .init(bound: 4, route: .right), value: 2, variant: .max)])
        XCTAssertEqual(equal.proposed.variants, [.left: 11, .right: .max])
        XCTAssertTrue(equal.retiredVariants.isEmpty)
        XCTAssertEqual(equal.proposed.rootVariant, 7)
    }

    func testCurrentInheritsNearestDecisionWhileAlternativeUsesOneVariant() throws {
        let prior = Snapshot(
            shape: .split(left: .terminal, right: .split(left: .terminal, right: .terminal)),
            splitRate: .oneEighth, rootVariant: 7, variants: [.left: 11, .right: 41, .rightLeft: 51, .rightRight: 61]
        )
        try [(Variation.current, UInt64(11)), (.alternative(19), 19)].forEach { variation, expected in
            var observed: [BranchTrial.Route] = []
            let result = try BranchVariantReplay.run(
                in: prior, at: [.left], seed: 42, birth: birth, variation: variation
            ) { variant, request in
                observed.append(request.route)
                XCTAssertEqual(variant, expected)
                XCTAssertEqual(request.bound, 8)
                return request.route == .left ? 0 : 1
            }
            XCTAssertEqual(observed, [.left, .leftLeft, .leftRight])
            XCTAssertEqual(result.draws.map(\.variant), [expected, expected, expected])
            XCTAssertEqual(result.draws.map(\.value), [0, 1, 1])
            XCTAssertEqual(result.trial.activeRequests, result.draws.map(\.request))
            XCTAssertEqual(result.proposed.shape, .split(
                left: .split(left: .terminal, right: .terminal), right: .split(left: .terminal, right: .terminal)
            ))
            XCTAssertEqual(result.proposed.variants, [
                .left: expected, .leftLeft: expected, .leftRight: expected, .right: 41, .rightLeft: 51, .rightRight: 61
            ])
            XCTAssertEqual(result.proposed.rootVariant, prior.rootVariant)
            XCTAssertEqual(result.proposed.splitRate, .oneEighth)
            XCTAssertTrue(result.retiredVariants.isEmpty)
        }
    }

    func testInvalidPriorDepthAndVariantCoordinatesRejectBeforeDrawing() {
        let flat = Shape.split(left: .terminal, right: .terminal)
        let split = Shape.split(left: .split(left: .terminal, right: .terminal), right: .terminal)
        let tooDeep = Shape.split(
            left: .split(left: .split(left: .split(left: .terminal, right: .terminal), right: .terminal), right: .terminal),
            right: .terminal
        )
        let cases: [(Snapshot, String, [String])] = [
            (.init(shape: split, rootVariant: 0, variants: [.left: 0, .right: 0, .leftRight: 0]),
             "missingBranchVariant", ["prior", "variants", "LL"]),
            (.init(shape: flat, rootVariant: 0, variants: [.left: 0, .right: 0, .leftLeft: 0]),
             "unexpectedBranchVariant", ["prior", "variants", "LL"]),
            (.init(shape: .terminal, rootVariant: 0, variants: [.left: 0]),
             "unexpectedBranchVariant", ["prior", "variants", "L"]),
            (.init(shape: tooDeep, rootVariant: 0, variants: [:]),
             "invalidVariantShapeDepth", ["prior", "shape", "LLL"])
        ]
        cases.forEach { prior, code, path in
            assertError(code, path: path) {
                try BranchVariantReplay.run(in: prior, at: [.right], seed: 42, birth: birth, draw: unexpectedDraw)
            }
        }
    }

    func testInvalidRequestsAndOutOfBoundDrawsKeepStructuredErrors() {
        let prior = Snapshot(shape: .split(left: .terminal, right: .terminal), rootVariant: 0, variants: [.left: 0, .right: 0])
        assertError("invalidValue", path: ["variant"]) {
            try BranchVariantReplay.run(
                in: prior, at: [], seed: 0, birth: birth, variation: .alternative(0), draw: unexpectedDraw
            )
        }
        assertError("invalidValue", path: ["occurrence"]) {
            try BranchVariantReplay.run(
                in: prior, at: [], seed: 0, birth: .init(birthSlot: 1, occurrence: 0, sourceOrdinal: 1), draw: unexpectedDraw
            )
        }
        assertError("missingBranchScope", path: ["path", "1"]) {
            try BranchVariantReplay.run(in: prior, at: [.left, .right], seed: 0, birth: birth, draw: unexpectedDraw)
        }
        assertError("invalidBranchDraw", path: ["routes", "R"]) {
            try BranchVariantReplay.run(in: prior, at: [.right], seed: 0, birth: birth) { _, request in request.bound }
        }
    }

    func testIsolateAndDepthThreeScopesPreserveSettingsWithoutDraws() throws {
        let isolate = Snapshot(shape: .terminal, rootVariant: 8, variants: [:])
        let deep = Snapshot(
            shape: .split(left: .split(left: .split(left: .terminal, right: .terminal), right: .terminal), right: .terminal),
            rootVariant: 7, variants: [.left: 11, .leftLeft: 12, .leftRight: 13, .right: 21]
        )
        let cases: [(Snapshot, [ScopedBranchTrial.Direction])] = [(isolate, []), (deep, [.left, .left, .right])]
        try cases.forEach { prior, scope in
            let result = try BranchVariantReplay.run(
                in: prior, at: scope, seed: 42, birth: birth, variation: .alternative(99), draw: unexpectedDraw
            )
            XCTAssertEqual(result.proposed, prior)
            XCTAssertTrue(result.draws.isEmpty)
            XCTAssertTrue(result.retiredVariants.isEmpty)
            XCTAssertEqual(result.trial.scopedShape, .terminal)
            XCTAssertTrue(result.trial.activeRequests.isEmpty)
        }
    }

    func testRealRetriesReplayMixedAlternativesWithDisjointManualEdits() async throws {
        let project = try GenerationProject(seed: 42, sources: [
            SourceSpec(name: "Family", counts: .exact(families: 1, isolates: 0))
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        let raw = await project.record
        let record = try ProjectRecord.decode(raw.encode())
        let family = try XCTUnwrap(record.sources.first?.snapshot.lineages.first)
        let initial = try expand(record: record, family: family.id) { _ in 0 }
        let root = try XCTUnwrap(initial.roots.first)
        XCTAssertEqual(root.birth, birth)
        let prior = Snapshot(
            shape: root.trial.shape, rootVariant: 0,
            variants: Dictionary(uniqueKeysWithValues: root.trial.activeRequests.map { ($0.route, UInt64(0)) })
        )
        let left = try replay(prior, at: [.left], variant: 5)
        let mixed = try replay(left.proposed, at: [.right], variant: 4)
        let right = try replay(prior, at: [.right], variant: 4)
        let reversed = try replay(right.proposed, at: [.left], variant: 5)
        XCTAssertEqual(mixed.proposed, reversed.proposed)
        XCTAssertEqual(mixed.proposed.variants, [
            .left: 5, .leftLeft: 5, .leftRight: 5, .right: 4, .rightLeft: 4, .rightRight: 4
        ])

        // Both right variants split R and stop its two children in the fixed Python example.
        let equal = try replay(mixed.proposed, at: [.right], variant: 10)
        XCTAssertEqual(equal.proposed.shape, mixed.proposed.shape)
        XCTAssertEqual(equal.draws.map(\.value), [0, 3, 1])
        XCTAssertEqual(equal.draws.map(\.variant), [10, 10, 10])
        XCTAssertTrue(equal.retiredVariants.isEmpty)

        let proposed = equal.proposed
        let rebuilt = try expand(record: record, family: family.id) { try XCTUnwrap(proposed.variants[$0]) }
        XCTAssertEqual(rebuilt.roots.first?.trial.shape, proposed.shape)
        let bindings = rebuilt.nodes.compactMap { node -> BranchRouteBindings.Binding? in
            switch rebuilt.bindings.status(of: node.id) {
            case .bound(let route): .init(branchID: node.id, route: route)
            case .unbound, .unknown: nil
            }
        }
        let owner = family.id.rawValue
        let leftID = try XCTUnwrap(rebuilt.bindings.branchID(at: .init(path: [.left], rootID: owner)))
        let rightID = try XCTUnwrap(rebuilt.bindings.branchID(at: .init(path: [.right], rootID: owner)))
        let rightOrder = try XCTUnwrap(rebuilt.forest.children(of: rightID))
        let edited = try ManualBranchExpansion.preview(
            existingNodes: rebuilt.nodes, bindings: bindings, eligibleParentIDs: [rightID],
            additions: [.init(id: "authored", parentID: rightID, rootID: owner)],
            childOrders: [.init(parentID: rightID, childIDs: ["authored"] + rightOrder)]
        )
        let membership = try BranchMembership(nodes: edited.nodes.map { .init(id: $0.id, parentID: $0.parentID) })
        let current = try BranchVariantReplay.run(in: proposed, at: [.left], seed: record.seed, birth: root.birth)
        var requests: [BranchTrial.Request] = []
        let actual = try BranchRetryPreview.make(
            selectedID: leftID, in: membership, bindings: bindings, lineageKinds: [owner: .family],
            previousShapes: [owner: proposed.shape], splitRate: proposed.splitRate
        ) { request in
            requests.append(request)
            let saved = try XCTUnwrap(proposed.variants[request.route])
            return try BranchDrawStream(seed: record.seed, birth: root.birth, variant: saved).draw(request)
        }
        XCTAssertEqual(actual.trial, current.trial)
        XCTAssertEqual(requests.map(\.route), [.left, .leftLeft, .leftRight])
        XCTAssertEqual(current.draws.map(\.variant), [5, 5, 5])
        XCTAssertEqual(current.draws.map(\.value), [0, 3, 0])
        XCTAssertEqual(current.proposed, proposed)
        XCTAssertTrue(actual.attachments.isEmpty)
        XCTAssertEqual(edited.bindings.status(of: "authored"), .unbound)
    }
}

private extension T01BranchVariantReplayTests {
    typealias Shape = BranchTrial.Shape
    typealias Snapshot = BranchVariantReplay.Snapshot

    func assertError(
        _ code: String, path: [String], file: StaticString = #filePath, line: UInt = #line,
        _ run: () throws -> BranchVariantReplay
    ) {
        do {
            _ = try run()
            XCTFail("Accepted invalid input at \(path)", file: file, line: line)
        } catch {
            XCTAssertEqual((error as? GenerationError)?.code, code, file: file, line: line)
            XCTAssertEqual((error as? GenerationError)?.path, path, file: file, line: line)
        }
    }

    func expand(
        record: ProjectRecord, family: LineageID, variant: (BranchTrial.Route) throws -> UInt64
    ) throws -> AutomaticBranchForest {
        try AutomaticBranchForest.run(record: record, rootIDs: [family]) { birth, request in
            try BranchDrawStream(seed: record.seed, birth: birth, variant: variant(request.route)).draw(request)
        } branchID: { route in
            "preview:\(route.rootID):\(route.path.map(\.rawValue).joined())"
        }
    }

    func replay(_ prior: Snapshot, at scope: [ScopedBranchTrial.Direction], variant: UInt64) throws -> BranchVariantReplay {
        try BranchVariantReplay.run(in: prior, at: scope, seed: 42, birth: birth, variation: .alternative(variant))
    }

    func unexpectedDraw(_ variant: UInt64, _ request: BranchTrial.Request) throws -> UInt64 {
        XCTFail("Unexpected draw at \(request.route.rawValue) with variant \(variant)")
        return 0
    }

    var birth: LineageHistory.Birth {
        .init(birthSlot: 1, occurrence: 1, sourceOrdinal: 1)
    }
}
