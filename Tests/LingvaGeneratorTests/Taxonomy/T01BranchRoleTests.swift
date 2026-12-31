import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

@MainActor
final class T01BranchRoleTests: XCTestCase {
    func testEmptyForestHasEmptyProjectionsAndUnknownQueries() throws {
        let forest = try OrderedBranchForest(nodes: [])
        let roles = try BranchRoles(forest: forest, rootKinds: [], evidence: [])
        XCTAssertEqual(roles.forest.depthFirst, [])
        XCTAssertTrue(roles.ordered.isEmpty)
        XCTAssertTrue(roles.placements.isEmpty)
        XCTAssertTrue(roles.unfinished.isEmpty)
        XCTAssertNil(roles.evidence(for: "unknown"))
        XCTAssertNil(roles.rootKind(of: "unknown"))
    }

    func testEvidenceMetadataMustCoverEveryNodeExactlyOnce() throws {
        let forest = try OrderedBranchForest(nodes: validationNodes)
        let evidence = validationEvidence
        assertError("unknownBranchRole", owner: "unknown", path: ["evidence", "4", "id"]) {
            try BranchRoles(forest: forest, rootKinds: validationRoots, evidence: evidence + [roleEvidence("unknown", .branch)])
        }
        assertError("duplicateBranchRole", owner: "leaf", path: ["evidence", "4", "id"]) {
            try BranchRoles(
                forest: forest, rootKinds: validationRoots,
                evidence: evidence + [roleEvidence("leaf", .branch, .unfinished, .extinct)]
            )
        }
        assertError("missingBranchRole", owner: "isolate", path: ["evidence"]) {
            try BranchRoles(forest: forest, rootKinds: validationRoots, evidence: evidence.filter { $0.id != "isolate" })
        }
    }

    func testExpandedFixtureProjectsStepTwoIncludingOptionalAshAndAnUnexpandedFamily() throws {
        let authored = Example.nodes.filter { $0.kind != .dialect && $0.kind != .dialectGroup }
        let base: [Node] = try authored.map { node in
            let expected = try XCTUnwrap(Example.expectedMembership[node.id])
            let children = authored.filter { $0.parentID == node.id }.map(\.id)
            return Node(id: node.id, parentID: node.parentID, rootID: expected.ancestors.last ?? node.id, childIDs: children)
        } + [.init(id: "unexpanded", rootID: "unexpanded")]
        let ash = Example.optionalExtinctBranch
        let kinds: [RootKind] = [
            .init(id: "unexpanded", kind: .family), .init(id: "sola", kind: .isolate), .init(id: "aven", kind: .family)
        ]
        let known: [Evidence] = [
            roleEvidence("tari", .languagePlacement, .complete, .extant, label: "Tari"),
            roleEvidence("aven-pending", .branch, .unfinished, .unresolved, label: "Marsh spur"),
            roleEvidence("aven", .familyAnchor, label: "Aven"),
            roleEvidence("sola", .languagePlacement, .complete, .extant, label: "Sola"),
            roleEvidence("aven-east", .branch, label: "Stone branch"),
            roleEvidence("luma", .languagePlacement, .complete, .extant, label: "Luma"),
            roleEvidence("unexpanded", .familyAnchor, .unfinished, .unresolved, label: "Unexpanded"),
            roleEvidence("aven-west", .branch, label: "Reed branch")
        ]

        try [false, true].forEach { includeAsh in
            let forest: OrderedBranchForest
            if includeAsh {
                forest = try ManualBranchExpansion.preview(
                    existingNodes: Array(base.reversed()), bindings: [], eligibleParentIDs: ["aven-east"],
                    additions: [.init(id: ash.id, parentID: try XCTUnwrap(ash.parentID), rootID: "aven")],
                    childOrders: [.init(parentID: "aven-east", childIDs: ["tari", ash.id])]
                ).forest
            } else {
                forest = try OrderedBranchForest(nodes: base)
            }
            let evidence = known + (includeAsh ? [roleEvidence(ash.id, .branch, .unresolved, .extinct, label: ash.name)] : [])
            let ordered = ["aven", "aven-west", "luma", "aven-east", "tari"]
                + (includeAsh ? [ash.id] : []) + ["aven-pending", "sola", "unexpanded"]
            try [(kinds, evidence), (Array(kinds.reversed()), Array(evidence.reversed()))].forEach { rootKinds, supplied in
                let roles = try BranchRoles(forest: forest, rootKinds: rootKinds, evidence: supplied)
                XCTAssertEqual(roles.ordered.map(\.id), ordered)
                XCTAssertEqual(roles.placements.map(\.id), ["luma", "tari", "sola"])
                XCTAssertEqual(roles.unfinished.map(\.id), ["aven-pending", "unexpanded"])
                XCTAssertEqual(roles.forest.children(of: "sola"), [])
                XCTAssertEqual(roles.forest.children(of: "unexpanded"), [])
                XCTAssertEqual(roles.rootKind(of: "aven"), .family)
                XCTAssertEqual(roles.rootKind(of: "sola"), .isolate)
                XCTAssertEqual(roles.rootKind(of: "unexpanded"), .family)
                XCTAssertNil(roles.rootKind(of: "aven-east"))
                XCTAssertEqual(roles.evidence(for: "aven-pending")?.role, .branch)
                XCTAssertEqual(roles.evidence(for: "aven-pending")?.historicalStatus, .unresolved)
                XCTAssertEqual(roles.evidence(for: "unexpanded")?.role, .familyAnchor)
                XCTAssertEqual(roles.evidence(for: ash.id)?.completeness, includeAsh ? .unresolved : nil)
                XCTAssertEqual(roles.evidence(for: ash.id)?.historicalStatus, includeAsh ? .extinct : nil)
                XCTAssertEqual(roles.forest.parent(of: ash.id), includeAsh ? "aven-east" : nil)
                XCTAssertEqual(roles.forest.parent(of: "tari"), "aven-east")
                Example.nodes.filter { $0.kind == .dialect || $0.kind == .dialectGroup }.forEach { node in
                    XCTAssertNil(roles.evidence(for: node.id))
                }
            }
        }
    }

    func testExplicitRolesAndStatusesStayIndependentForRepeatedLabels() throws {
        let children = ["unresolved-placement", "unfinished-placement", "extinct-placement", "childless-branch"]
        let nodes = children.reversed().map { Node(id: $0, parentID: "family", rootID: "family") }
            + [.init(id: "family", rootID: "family", childIDs: children)]
        let evidence = [
            roleEvidence("extinct-placement", .languagePlacement, .complete, .extinct, label: "Shared"),
            roleEvidence("family", .familyAnchor, .unfinished, .extinct),
            roleEvidence("childless-branch", .branch, .complete, .extant, label: "Shared"),
            roleEvidence("unresolved-placement", .languagePlacement, .unresolved, .unresolved, label: "Shared"),
            roleEvidence("unfinished-placement", .languagePlacement, .unfinished, .extant, label: "Shared")
        ]
        let roles = try BranchRoles(
            forest: OrderedBranchForest(nodes: nodes), rootKinds: [.init(id: "family", kind: .family)], evidence: evidence
        )

        XCTAssertEqual(roles.ordered.map(\.id), ["family"] + children)
        XCTAssertEqual(roles.placements.map(\.id), ["unresolved-placement", "unfinished-placement", "extinct-placement"])
        XCTAssertEqual(roles.placements.map(\.label), ["Shared", "Shared", "Shared"])
        XCTAssertEqual(roles.placements.map(\.completeness), [.unresolved, .unfinished, .complete])
        XCTAssertEqual(roles.placements.map(\.historicalStatus), [.unresolved, .extant, .extinct])
        XCTAssertEqual(roles.unfinished.map(\.id), ["family", "unfinished-placement"])
        XCTAssertEqual(roles.evidence(for: "childless-branch")?.role, .branch)
        XCTAssertEqual(roles.forest.children(of: "childless-branch"), [])
        XCTAssertEqual(roles.evidence(for: "unresolved-placement")?.completeness, .unresolved)
        XCTAssertEqual(roles.evidence(for: "unfinished-placement")?.historicalStatus, .extant)
        XCTAssertEqual(roles.evidence(for: "family")?.historicalStatus, .extinct)
    }

    func testRealAutomaticAndManualPreviewsSupportExplicitRoleProjections() async throws {
        let automatic = try await automaticForest()
        let family = try XCTUnwrap(automatic.roots.first { $0.kind == .family }).id.rawValue
        let isolate = try XCTUnwrap(automatic.roots.first { $0.kind == .isolate }).id.rawValue
        let roots = automatic.roots.map { RootKind(id: $0.id.rawValue, kind: $0.kind) }
        let evidence = [
            roleEvidence(family, .familyAnchor),
            roleEvidence(isolate, .languagePlacement, .complete, .extant),
            roleEvidence("auto-L", .languagePlacement, .complete, .unresolved),
            roleEvidence("auto-R", .languagePlacement, .complete, .unresolved)
        ]
        let initial = try BranchRoles(forest: automatic.forest, rootKinds: roots, evidence: evidence)
        XCTAssertEqual(initial.placements.map(\.id), ["auto-L", "auto-R", isolate])
        XCTAssertTrue(initial.unfinished.isEmpty)

        let bindings = automatic.nodes.compactMap { node -> BranchRouteBindings.Binding? in
            switch automatic.bindings.status(of: node.id) {
            case .bound(let route): .init(branchID: node.id, route: route)
            case .unbound, .unknown: nil
            }
        }
        let manual = try ManualBranchExpansion.preview(
            existingNodes: automatic.nodes, bindings: bindings, eligibleParentIDs: [family],
            additions: [
                .init(id: "manual-language", parentID: "manual-branch", rootID: family),
                .init(id: "manual-branch", parentID: family, rootID: family, childIDs: ["manual-language"])
            ],
            childOrders: [.init(parentID: family, childIDs: ["auto-L", "manual-branch", "auto-R"])]
        )
        let expanded = try BranchRoles(
            forest: manual.forest, rootKinds: Array(roots.reversed()),
            evidence: Array(evidence.reversed()) + [
                roleEvidence("manual-language", .languagePlacement, .complete, .extinct),
                roleEvidence("manual-branch", .branch, .unfinished, .unresolved)
            ]
        )
        XCTAssertEqual(expanded.ordered.map(\.id), [family, "auto-L", "manual-branch", "manual-language", "auto-R", isolate])
        XCTAssertEqual(expanded.placements.map(\.id), ["auto-L", "manual-language", "auto-R", isolate])
        XCTAssertEqual(expanded.unfinished.map(\.id), ["manual-branch"])
        XCTAssertEqual(expanded.forest.ancestors(of: "manual-language"), ["manual-branch", family])
        XCTAssertEqual(expanded.evidence(for: "manual-language")?.historicalStatus, .extinct)
        XCTAssertNil(expanded.rootKind(of: "manual-language"))
    }

    func testRootKindsMustCoverActualRootsExactlyOnce() throws {
        let forest = try OrderedBranchForest(nodes: validationNodes)
        let roots = validationRoots
        assertError("unknownRoleRoot", owner: "unknown", path: ["rootKinds", "2", "id"]) {
            try BranchRoles(forest: forest, rootKinds: roots + [.init(id: "unknown", kind: .family)], evidence: validationEvidence)
        }
        assertError("roleKindForNonRoot", owner: "leaf", path: ["rootKinds", "2", "id"]) {
            try BranchRoles(forest: forest, rootKinds: roots + [.init(id: "leaf", kind: .family)], evidence: validationEvidence)
        }
        assertError("duplicateRoleRootKind", owner: "family", path: ["rootKinds", "2", "id"]) {
            try BranchRoles(forest: forest, rootKinds: roots + [.init(id: "family", kind: .isolate)], evidence: validationEvidence)
        }
        assertError("missingRoleRootKind", owner: "family", path: ["rootKinds"]) {
            try BranchRoles(forest: forest, rootKinds: roots.filter { $0.id != "family" }, evidence: validationEvidence)
        }
    }

    func testStructuralRoleErrorsUseTheAuthoredEvidenceIndex() throws {
        let forest = try OrderedBranchForest(nodes: validationNodes)
        func changed(_ id: String, to role: BranchRoles.Role) -> [Evidence] {
            validationEvidence.map { $0.id == id ? roleEvidence(id, role) : $0 }
        }
        assertError("branchRoleRootKindMismatch", owner: "family", path: ["evidence", "3", "role"]) {
            try BranchRoles(forest: forest, rootKinds: validationRoots, evidence: changed("family", to: .branch))
        }
        assertError("branchRoleRootKindMismatch", owner: "isolate", path: ["evidence", "1", "role"]) {
            try BranchRoles(forest: forest, rootKinds: validationRoots, evidence: changed("isolate", to: .familyAnchor))
        }
        assertError("nonRootFamilyAnchor", owner: "branch", path: ["evidence", "2", "role"]) {
            try BranchRoles(forest: forest, rootKinds: validationRoots, evidence: changed("branch", to: .familyAnchor))
        }
        assertError("languagePlacementHasChildren", owner: "branch", path: ["evidence", "2", "role"]) {
            try BranchRoles(forest: forest, rootKinds: validationRoots, evidence: changed("branch", to: .languagePlacement))
        }

        let expandedIsolate: [Node] = validationNodes.map { node in
            node.id == "isolate" ? Node(id: "isolate", rootID: "isolate", childIDs: ["isolate-child"]) : node
        } + [.init(id: "isolate-child", parentID: "isolate", rootID: "isolate")]
        let invalidForest = try OrderedBranchForest(nodes: expandedIsolate)
        assertError("languagePlacementHasChildren", owner: "isolate", path: ["evidence", "1", "role"]) {
            try BranchRoles(
                forest: invalidForest, rootKinds: validationRoots,
                evidence: validationEvidence + [roleEvidence("isolate-child", .branch)]
            )
        }
    }
}

private extension T01BranchRoleTests {
    typealias Evidence = BranchRoles.Evidence
    typealias Example = ExpandedTreeExamples
    typealias Node = OrderedBranchForest.Node
    typealias RootKind = BranchRoles.RootKind

    var validationEvidence: [Evidence] {
        [
            roleEvidence("leaf", .languagePlacement), roleEvidence("isolate", .languagePlacement),
            roleEvidence("branch", .branch), roleEvidence("family", .familyAnchor)
        ]
    }

    var validationNodes: [Node] {
        [
            .init(id: "isolate", rootID: "isolate"),
            .init(id: "branch", parentID: "family", rootID: "family", childIDs: ["leaf"]),
            .init(id: "family", rootID: "family", childIDs: ["branch"]),
            .init(id: "leaf", parentID: "branch", rootID: "family")
        ]
    }

    var validationRoots: [RootKind] {
        [.init(id: "isolate", kind: .isolate), .init(id: "family", kind: .family)]
    }

    func assertError(
        _ code: String, owner: String, path: [String],
        file: StaticString = #filePath, line: UInt = #line, _ build: () throws -> BranchRoles
    ) {
        do {
            _ = try build()
            XCTFail("Expected \(code) at \(path)", file: file, line: line)
        } catch let error as GenerationError {
            XCTAssertEqual(error.code, code, file: file, line: line)
            XCTAssertEqual(error.category, .input, file: file, line: line)
            XCTAssertEqual(error.operation, "validateBranchRoles", file: file, line: line)
            XCTAssertEqual(error.ownerID, owner, file: file, line: line)
            XCTAssertEqual(error.path, path, file: file, line: line)
        } catch {
            XCTFail("Unexpected error \(error)", file: file, line: line)
        }
    }

    func automaticForest() async throws -> AutomaticBranchForest {
        let project = try GenerationProject(seed: 42, sources: [
            SourceSpec(name: "Family", counts: .exact(families: 1, isolates: 0)),
            SourceSpec(name: "Isolate", counts: .exact(families: 0, isolates: 1))
        ])
        let review = try await project.run(.families())
        _ = try await project.acceptProposal(review.token)
        let state = await project.record
        let record = try ProjectRecord.decode(state.encode())
        let roots = record.sources.flatMap { $0.snapshot.lineages.map(\.id) }
        return try AutomaticBranchForest.run(record: record, rootIDs: roots) { _, _ in
            1
        } branchID: { route in
            "auto-\(route.path.map(\.rawValue).joined())"
        }
    }

    func roleEvidence(
        _ id: String, _ role: BranchRoles.Role, _ completeness: BranchRoles.PlacementCompleteness = .complete,
        _ historicalStatus: BranchRoles.HistoricalStatus = .unresolved, label: String? = nil
    ) -> Evidence {
        Evidence(id: id, label: label ?? id, role: role, completeness: completeness, historicalStatus: historicalStatus)
    }
}

