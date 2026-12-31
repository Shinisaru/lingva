@testable import LingvaGenerator
import XCTest

final class T01LineageRetirementReadTests: XCTestCase {
    func testDeepAndWideTreesPreserveTheirSeparateAuthorOrder() throws {
        let deep = try id("deep")
        let wide = try id("wide")
        let count = 4_096
        let chain = (0..<count).map { "d-\($0)" }
        let siblings = (0..<count).map { "s-\($0)" }.reversed()
        let nodes = [
            Node(id: "deep", rootID: "deep", childIDs: [chain[0]]),
            Node(id: "wide", rootID: "wide", childIDs: Array(siblings)),
        ] + chain.enumerated().map { index, id in
            Node(id: id, parentID: index == 0 ? "deep" : chain[index - 1], rootID: "deep",
                 childIDs: index + 1 == count ? [] : [chain[index + 1]])
        } + siblings.map { Node(id: $0, parentID: "wide", rootID: "wide") }

        let request = [wide, deep]
        let previous = try Reads(lineageIDs: request, snapshot: snapshot(request, nodes: nodes))
        let reversed = try snapshot(request.reversed(), nodes: nodes.reversed())
        XCTAssertEqual(previous.rechecked(in: reversed), previous)
        XCTAssertEqual(previous.entries[0].tree?.nodes.map(\.evidence.id), ["wide"] + siblings)
        XCTAssertEqual(previous.entries[1].tree?.nodes.map(\.evidence.id), ["deep"] + chain)

        let tail = try XCTUnwrap(chain.last)
        let changed = nodes.map { node in
            node.id == tail ? Node(id: tail, parentID: node.parentID, rootID: "deep", childIDs: ["last"]) : node
        } + [.init(id: "last", parentID: tail, rootID: "deep")]
        let rechecked = previous.rechecked(in: try snapshot(request, nodes: changed))
        XCTAssertEqual(previous.entries[0], rechecked.entries[0])
        XCTAssertNotEqual(previous.entries[1], rechecked.entries[1])
        XCTAssertEqual(rechecked.entries[1].tree?.nodes.last?.evidence.id, "last")
    }

    func testMissingLineageAndMissingTreeAreDistinctFromARootOnlyPlacement() throws {
        let alone = try id("alone")
        let request = [alone]
        let missing = try Reads(lineageIDs: request, snapshot: snapshot([]))
        let unplanned = missing.rechecked(in: try snapshot(request))
        XCTAssertFalse(missing.entries[0].isAccepted)
        XCTAssertTrue(unplanned.entries[0].isAccepted)
        XCTAssertNil(missing.entries[0].tree)
        XCTAssertNil(unplanned.entries[0].tree)
        XCTAssertNotEqual(missing, unplanned)

        let reference = Reads.Reference(lineageID: alone, referenceID: "final-file-A", taxonID: "alone")
        let withReference = unplanned.rechecked(in: try snapshot(request, references: [reference]))
        XCTAssertEqual(withReference.entries[0].references, [reference])
        XCTAssertNil(withReference.entries[0].tree)
        XCTAssertNotEqual(unplanned, withReference)

        let placed = withReference.rechecked(in: try snapshot(
            request, nodes: [.init(id: "alone", rootID: "alone")], isolates: ["alone"], references: [reference]
        ))
        XCTAssertEqual(placed.entries[0].tree?.kind, .isolate)
        XCTAssertEqual(placed.entries[0].tree?.nodes.map(\.evidence.role), [.languagePlacement])
        XCTAssertEqual(placed.entries[0].tree?.nodes[0].childIDs, [])
        XCTAssertEqual(placed.entries[0].references, [reference])
        XCTAssertNotEqual(withReference, placed)
    }

    func testOpaqueReferenceKeysPreserveLiteralBytesAndStableOrder() throws {
        let west = try id("west")
        let composed = Reads.Reference(lineageID: west, referenceID: "caf\u{00E9}", taxonID: "west")
        let decomposed = Reads.Reference(lineageID: west, referenceID: "cafe\u{0301}", taxonID: "west")
        XCTAssertEqual(composed.referenceID, decomposed.referenceID)
        XCTAssertNotEqual(composed, decomposed)

        let original = try Reads(lineageIDs: [west], snapshot: snapshot([west], references: [composed]))
        let changed = original.rechecked(in: try snapshot([west], references: [decomposed]))
        XCTAssertNotEqual(original, changed)

        let both = original.rechecked(in: try snapshot([west], references: [composed, decomposed]))
        XCTAssertEqual(both.entries[0].references, [decomposed, composed])
        XCTAssertEqual(both, both.rechecked(in: try snapshot([west], references: [decomposed, composed])))
    }

    func testOrderedManualDescendantsAndOpaqueOverlaysMatchADirectScan() throws {
        let west = try id("west")
        let bare = try id("bare")
        let absent = try id("absent")
        let nodes = [
            Node(id: "west", rootID: "west", childIDs: ["z", "a"]),
            Node(id: "a", parentID: "west", rootID: "west"),
            Node(id: "z", parentID: "west", rootID: "west"),
        ]
        let expanded = try ManualBranchExpansion.preview(
            existingNodes: nodes, bindings: [], eligibleParentIDs: ["z"],
            additions: [
                .init(id: "manual", parentID: "z", rootID: "west", childIDs: ["leaf"]),
                .init(id: "leaf", parentID: "manual", rootID: "west"),
            ],
            childOrders: [.init(parentID: "z", childIDs: ["manual"])]
        )
        let protections = [
            Reads.Protection(isProtected: false, taxonID: "manual"),
            .init(isProtected: true, taxonID: "west"),
            .init(isProtected: true, taxonID: "bare"),
        ]
        let references = [
            Reads.Reference(lineageID: west, referenceID: "y", taxonID: "leaf"),
            .init(lineageID: bare, referenceID: "link", taxonID: "bare"),
            .init(lineageID: absent, referenceID: "unresolved", taxonID: "old-placement"),
            .init(lineageID: west, referenceID: "x", taxonID: "leaf"),
            .init(lineageID: west, referenceID: "x", taxonID: "west"),
        ]
        let request = [bare, west, absent]
        let accepted = [west, bare]
        let before = try snapshot(accepted, nodes: expanded.nodes, protections: protections, references: references)
        let reads = try Reads(lineageIDs: request, snapshot: before)
        XCTAssertEqual(reads.entries.map(\.lineageID), request)
        XCTAssertEqual(reads.entries.map(\.isAccepted), [true, true, false])
        XCTAssertEqual(reads.entries[1].tree?.nodes.map(\.evidence.id), ["west", "z", "manual", "leaf", "a"])

        reads.entries.forEach { entry in
            let root = entry.lineageID.rawValue
            let members = expanded.nodes.filter { $0.rootID == root }
            let expected = ordered(root, in: members)
            XCTAssertEqual(entry.tree?.nodes.map(\.evidence.id) ?? [], expected.map(\.id))
            XCTAssertEqual(entry.tree?.nodes.map(\.parentID) ?? [], expected.map(\.parentID))
            XCTAssertEqual(entry.tree?.nodes.map(\.childIDs) ?? [], expected.map(\.childIDs))
            XCTAssertEqual(entry.tree?.nodes.map(\.evidence.role) ?? [], expected.map { role(for: $0) })
            let known = Set(members.map(\.id) + [root])
            XCTAssertEqual(entry.protections, protections.filter { known.contains($0.taxonID) }
                .sorted { $0.taxonID < $1.taxonID })
            XCTAssertEqual(entry.references, references.filter { $0.lineageID == entry.lineageID }
                .sorted { "\($0.taxonID)/\($0.referenceID)" < "\($1.taxonID)/\($1.referenceID)" })
        }

        let reordered = try snapshot(accepted.reversed(), nodes: expanded.nodes.reversed(),
                                     protections: protections.reversed(), references: references.reversed())
        XCTAssertEqual(reads.rechecked(in: reordered), reads)
    }

    func testProtectionOmissionDiffersFromAnExplicitUnprotectedRecord() throws {
        let west = try id("west")
        let nodes = [
            Node(id: "west", rootID: "west", childIDs: ["child"]),
            Node(id: "child", parentID: "west", rootID: "west"),
        ]
        let original = try Reads(lineageIDs: [west], snapshot: snapshot([west], nodes: nodes))
        let unprotected = original.rechecked(in: try snapshot([west], nodes: nodes, protections: [
            .init(isProtected: false, taxonID: "child"),
        ]))
        let protected = original.rechecked(in: try snapshot([west], nodes: nodes, protections: [
            .init(isProtected: true, taxonID: "child"),
        ]))
        XCTAssertEqual(original.entries[0].protections, [])
        XCTAssertEqual(unprotected.entries[0].protections, [.init(isProtected: false, taxonID: "child")])
        XCTAssertNotEqual(original, unprotected)
        XCTAssertNotEqual(unprotected, protected)

        let roleChanged = original.rechecked(in: try snapshot([west], nodes: nodes, branchRoles: ["child": .branch]))
        XCTAssertEqual(original.entries[0].tree?.nodes.last?.evidence.role, .languagePlacement)
        XCTAssertEqual(roleChanged.entries[0].tree?.nodes.last?.evidence.role, .branch)
        XCTAssertNotEqual(original, roleChanged)
    }

    func testReferencesStayVisibleWhenTheRequestedLineageAndTreeAreRemoved() throws {
        let west = try id("west")
        let nodes = [
            Node(id: "west", rootID: "west", childIDs: ["branch"]),
            Node(id: "branch", parentID: "west", rootID: "west"),
        ]
        let linked = Reads.Reference(lineageID: west, referenceID: "object@1", taxonID: "branch")
        let original = try Reads(lineageIDs: [west], snapshot: snapshot([west], nodes: nodes, references: [linked]))
        let nowAbsent = original.rechecked(in: try snapshot([], references: [linked]))
        XCTAssertFalse(nowAbsent.entries[0].isAccepted)
        XCTAssertNil(nowAbsent.entries[0].tree)
        XCTAssertEqual(nowAbsent.entries[0].references, [linked])
        XCTAssertNotEqual(original, nowAbsent)

        let revised = Reads.Reference(lineageID: west, referenceID: "object@2", taxonID: "branch")
        XCTAssertNotEqual(nowAbsent, nowAbsent.rechecked(in: try snapshot([], references: [revised])))
        XCTAssertEqual(original, nowAbsent.rechecked(in: try snapshot([west], nodes: nodes, references: [linked])))
    }

    func testUnrelatedEditsSurviveAndSharedOpaqueKeysRemainEndpointLocal() throws {
        let west = try id("west")
        let east = try id("east")
        let nodes = [
            Node(id: "west", rootID: "west", childIDs: ["left"]),
            Node(id: "left", parentID: "west", rootID: "west"),
        ]
        let request = [west]
        let original = try Reads(lineageIDs: request, snapshot: snapshot([east, west], nodes: nodes))
        let expanded = nodes + [
            .init(id: "east", rootID: "east", childIDs: ["right"]),
            .init(id: "right", parentID: "east", rootID: "east"),
        ]
        let unrelated = Reads.Reference(lineageID: east, referenceID: "shared", taxonID: "right")
        let protection = Reads.Protection(isProtected: true, taxonID: "east")
        let after = try snapshot([west, east], nodes: expanded, protections: [protection], references: [unrelated])
        XCTAssertEqual(original.rechecked(in: after), original)

        let related = Reads.Reference(lineageID: west, referenceID: "shared", taxonID: "left")
        let new = original.rechecked(in: try snapshot(
            [east, west], nodes: expanded, protections: [protection], references: [unrelated, related]
        ))
        XCTAssertEqual(new.entries[0].references, [related])
        XCTAssertNotEqual(original, new)
    }

    func testValidatesIndexedSelectionsAndLineageRoots() throws {
        let west = try id("west")
        let branch = try id("branch")
        let east = try id("east")
        let nodes = [
            Node(id: "west", rootID: "west", childIDs: ["branch"]),
            Node(id: "branch", parentID: "west", rootID: "west"),
        ]
        let before = try snapshot([west], nodes: nodes)
        checkError("emptyRetirementSelection", path: ["lineageIDs"], owner: nil) {
            _ = try Reads(lineageIDs: [], snapshot: before)
        }
        checkError("duplicateRetirementSelection", path: ["lineageIDs", "2"], owner: "west") {
            _ = try Reads(lineageIDs: [west, east, west], snapshot: before)
        }
        checkError("duplicateAcceptedLineage", path: ["lineageIDs", "2"], owner: "west") {
            _ = try snapshot([west, east, west], nodes: nodes)
        }
        checkError("acceptedLineageIsBranch", path: ["lineageIDs", "1"], owner: "branch") {
            _ = try snapshot([west, branch], nodes: nodes)
        }
        checkError("unacceptedRetirementRoot", path: ["roots", "1"], owner: "west") {
            _ = try snapshot([east], nodes: nodes + [.init(id: "east", rootID: "east")])
        }
    }

    func testValidatesProtectionAndReferenceEvidenceAtItsDeclarationIndex() throws {
        let west = try id("west")
        let east = try id("east")
        let nodes = [
            Node(id: "west", rootID: "west", childIDs: ["branch"]),
            Node(id: "branch", parentID: "west", rootID: "west"),
        ]
        let retained = [west, east]
        let westProtection = Reads.Protection(isProtected: false, taxonID: "west")
        checkError("unknownRetirementProtectionTaxon", path: ["protections", "1", "taxonID"], owner: "missing") {
            _ = try snapshot(retained, nodes: nodes, protections: [
                westProtection, .init(isProtected: true, taxonID: "missing"),
            ])
        }
        checkError("duplicateRetirementProtection", path: ["protections", "1", "taxonID"], owner: "west") {
            _ = try snapshot(retained, nodes: nodes, protections: [westProtection, westProtection])
        }

        let edge = Reads.Reference(lineageID: west, referenceID: "external", taxonID: "branch")
        checkError("duplicateRetirementReference", path: ["references", "1", "referenceID"], owner: "branch") {
            _ = try snapshot(retained, nodes: nodes, references: [edge, edge])
        }
        checkError("emptyRetirementReferenceField", path: ["references", "1", "referenceID"], owner: "east") {
            _ = try snapshot(retained, nodes: nodes, references: [
                edge, .init(lineageID: east, referenceID: "", taxonID: "east"),
            ])
        }
        checkError("emptyRetirementReferenceField", path: ["references", "1", "taxonID"], owner: "west") {
            _ = try snapshot(retained, nodes: nodes, references: [
                edge, .init(lineageID: west, referenceID: "other", taxonID: ""),
            ])
        }
        checkError("retirementReferenceOwnerMismatch", path: ["references", "1", "lineageID"], owner: "branch") {
            _ = try snapshot(retained, nodes: nodes, references: [
                edge, .init(lineageID: east, referenceID: "other", taxonID: "branch"),
            ])
        }
        checkError("retirementReferenceOwnerMismatch", path: ["references", "1", "lineageID"], owner: "east") {
            _ = try snapshot(retained, nodes: nodes, references: [
                edge, .init(lineageID: west, referenceID: "other", taxonID: "east"),
            ])
        }
        checkError("retirementReferenceOwnerMismatch", path: ["references", "1", "lineageID"], owner: "vacant") {
            _ = try snapshot(retained, nodes: nodes, references: [
                .init(lineageID: west, referenceID: "unresolved", taxonID: "vacant"),
                .init(lineageID: east, referenceID: "another", taxonID: "vacant"),
            ])
        }
    }
}

private extension T01LineageRetirementReadTests {
    typealias Node = OrderedBranchForest.Node
    typealias Reads = LineageRetirementReads

    func checkError(
        _ code: String, path: [String], owner: String?, file: StaticString = #filePath, line: UInt = #line,
        _ run: () throws -> Void
    ) {
        XCTAssertThrowsError(try run(), file: file, line: line) { failure in
            let issue = failure as? GenerationError
            XCTAssertEqual(issue?.code, code, file: file, line: line)
            XCTAssertEqual(issue?.operation, "readLineageRetirement", file: file, line: line)
            XCTAssertEqual(issue?.path, path, file: file, line: line)
            XCTAssertEqual(issue?.ownerID, owner, file: file, line: line)
            XCTAssertFalse(issue?.action.isEmpty ?? true, file: file, line: line)
        }
    }

    func id(_ value: String) throws -> LineageID {
        try LineageID(rawValue: value)
    }

    func ordered(_ id: String, in nodes: [Node]) -> [Node] {
        guard let node = nodes.first(where: { $0.id == id }) else { return [] }
        return [node] + node.childIDs.flatMap { ordered($0, in: nodes) }
    }

    func role(for node: Node, isolates: Set<String> = []) -> BranchRoles.Role {
        if node.parentID == nil { return isolates.contains(node.id) ? .languagePlacement : .familyAnchor }
        return node.childIDs.isEmpty ? .languagePlacement : .branch
    }

    func snapshot(
        _ lineages: [LineageID], nodes: [Node] = [], isolates: Set<String> = [],
        branchRoles: [String: BranchRoles.Role] = [:], protections: [Reads.Protection] = [],
        references: [Reads.Reference] = []
    ) throws -> Reads.Snapshot {
        let forest = try OrderedBranchForest(nodes: nodes)
        let roles = try BranchRoles(
            forest: forest, rootKinds: forest.roots.map { .init(id: $0, kind: isolates.contains($0) ? .isolate : .family) },
            evidence: nodes.map { node in
                .init(id: node.id, label: "Label for \(node.id)", role: branchRoles[node.id] ?? role(for: node, isolates: isolates),
                      completeness: .complete, historicalStatus: .unresolved)
            }
        )
        return try Reads.Snapshot(lineageIDs: lineages, roles: roles, protections: protections, references: references)
    }
}
