import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class T03ContactEventOrderTests: XCTestCase {
    func testAdditionalOrderFailuresKeepOriginalIndexAndPrecedence() throws {
        let row = opportunity("a", [.init(order: .before, splitID: "s"), .init(order: .before, splitID: "s")])
        let edges: [Bridge.Constraint] = [
            .after(.split("s"), .opportunity("a")), .before(.split("s"), .opportunity("a")),
            .before(.split("missing"), .split("s"))
        ]
        XCTAssertThrowsError(try build(splits: ["s"], contacts: [row], orders: edges)) {
            self.check($0, code: "relativeEventCycle", owner: "s", path: ["orders", "1"],
                       reason: #"Strict precedence closes a cycle: "split:s" → "opportunity:a" → "split:s"."#)
        }
        let missing = "\u{301}:foreign"
        XCTAssertThrowsError(try build(
            splits: ["s"], contacts: [row],
            orders: [.before(.opportunity("a"), .split(missing)), edges[1]]
        )) {
            self.check($0, code: "unknownEventID", owner: missing, path: ["orders", "0", "anchorID"])
        }
        XCTAssertThrowsError(try build(
            splits: ["s"], contacts: [row], orders: [.before(.split("s"), .split("s"))]
        )) {
            self.check($0, code: "selfEventOrder", owner: "s", path: ["orders", "0"])
        }
    }

    func testAnchorsCloseTheFirstCycleAtItsAuthoredRowAndOffset() throws {
        let a = opportunity("a", [.init(order: .before, splitID: "x"), .init(order: .after, splitID: "y")])
        let b = opportunity("b", [
            .init(order: .before, splitID: "y"), .init(order: .before, splitID: "y"), .init(order: .after, splitID: "x")
        ])
        XCTAssertThrowsError(try build(
            splits: ["y", "x"], contacts: [a, b], orders: [.before(.split("missing"), .split("x"))]
        )) {
            self.check($0, code: "relativeEventCycle", owner: "b", path: ["contacts", "1", "anchors", "2"],
                       reason: #"Strict precedence closes a cycle: "split:x" → "opportunity:b" → "split:y" → "opportunity:a" → "split:x"."#)
        }
        let contradictory = opportunity("a", [.init(order: .before, splitID: "x"), .init(order: .after, splitID: "x")])
        XCTAssertThrowsError(try build(splits: ["x"], contacts: [contradictory])) {
            self.check($0, code: "relativeEventCycle", owner: "a", path: ["contacts", "0", "anchors", "1"])
        }
    }

    func testAvenSolaPreservesIndependentSplitsAndOppositeDirections() throws {
        let map = WorldMapExamples.avenAndSola
        let rows = try fixtureRows(map)
        let splits = map.splits.map(\.id)
        let luma = Bridge.EventID.split("luma-split")
        let meadow = Bridge.EventID.split("meadow-split")
        let sola = Bridge.EventID.split("sola-split")
        let outgoing = Bridge.EventID.opportunity("inlet-to-meadow-ford")
        let incoming = Bridge.EventID.opportunity("meadow-ford-to-inlet")
        let implicit = try fixture(map, splitIDs: splits, contacts: rows)
        XCTAssertEqual(implicit.relation(luma, to: meadow), .incomparable)
        let orders: [Bridge.Constraint] = [.before(luma, meadow)]
        let explicit = try fixture(map, splitIDs: splits, contacts: rows, orders: orders)
        let reversed = try fixture(map, splitIDs: Array(splits.reversed()), contacts: Array(rows.reversed()), orders: orders)
        XCTAssertEqual(explicit.relation(luma, to: meadow), .earlier)
        XCTAssertEqual(explicit.relation(sola, to: luma), .incomparable)
        XCTAssertEqual(explicit.relation(sola, to: meadow), .incomparable)
        XCTAssertEqual(explicit.relation(.opportunity("before-luma-and-sola-splits"), to: outgoing), .earlier)
        XCTAssertEqual(explicit.relation(outgoing, to: incoming), .incomparable)
        XCTAssertEqual(explicit.inspectionOrder, reversed.inspectionOrder)
        XCTAssertEqual(opportunityIDs(explicit), rows.map(\.id))
        XCTAssertEqual(opportunityIDs(reversed), Array(rows.map(\.id).reversed()))
        let sequential = try fixture(map, splitIDs: splits, contacts: rows, orders: orders + [.after(incoming, outgoing)])
        XCTAssertEqual(sequential.relation(outgoing, to: incoming), .earlier)
    }

    func testGermanContactPresenceSurvivesIdenticalOrder() throws {
        let map = WorldMapExamples.german
        XCTAssertEqual(map.blocks.reduce(0) { $0 + max($1.count - 1, 0) } + map.neighbourOverrides.count, 4)
        XCTAssertEqual(map.contacts, .supplied([]))
        let supplied = try fixture(map, splitIDs: [], contacts: fixtureRows(map))
        let missing = try Bridge(eligibleVarietyIDs: map.localityIDs, stages: [], splitIDs: [], contacts: .unprovided)
        XCTAssertEqual(supplied.inspectionOrder, [])
        XCTAssertEqual(supplied.inspectionOrder, missing.inspectionOrder)
        XCTAssertEqual(opportunityIDs(supplied), [])
        XCTAssertNil(opportunityIDs(missing))
        XCTAssertEqual(supplied.relation(.opportunity("low"), to: .opportunity("low")), .unknown)
    }

    func testReferenceFailuresTakePriorityOverAllOrderChecks() throws {
        let a = opportunity("a", [.init(order: .before, splitID: "s"), .init(order: .after, splitID: "s")])
        let b = opportunity("b", [.init(order: .before, splitID: "missing")])
        XCTAssertThrowsError(try build(
            splits: ["s"], contacts: [a, b], orders: [.before(.split("s"), .split("s"))]
        )) {
            self.check($0, code: "unknownContactSplitID", owner: "b", path: ["contacts", "1", "anchors", "0", "splitID"],
                       operation: "resolveContactReferences")
        }
        let bad = Refs.Opportunity(
            anchors: [], domains: [], donorStageID: "donor", id: "b", recipientStageID: "missing", strength: "raw"
        )
        XCTAssertThrowsError(try build(splits: ["s"], contacts: [a, bad])) {
            self.check($0, code: "unknownContactStageID", owner: "b", path: ["contacts", "1", "recipientStageID"],
                       operation: "resolveContactReferences")
        }
    }

    func testStageAssociationRemainsSeparateFromFeasibleOrder() throws {
        let map = WorldMapExamples.avenAndSola
        let rows = try fixtureRows(map)
        let ridge = Refs.Opportunity(
            anchors: rows[1].anchors, domains: rows[1].domains, donorStageID: rows[1].donorStageID,
            id: "ridge-control", recipientStageID: "ridge-ford-stage", strength: rows[1].strength
        )
        let order = try fixture(map, splitIDs: map.splits.map(\.id), contacts: [rows[0], ridge])
        XCTAssertEqual(order.relation(.split("meadow-split"), to: .opportunity("ridge-control")), .earlier)
        XCTAssertEqual(opportunityIDs(order), [rows[0].id, "ridge-control"])
    }

    func testTypedNamespacesKeepIdenticallySpelledEventsDistinct() throws {
        let declared = "é:split"
        let authored = "e\u{301}:split"
        let opp = Bridge.EventID.opportunity(authored)
        let split = Bridge.EventID.split(declared)
        let row = opportunity(authored, [.init(order: .before, splitID: authored)])
        let order = try build(splits: [declared, "independent"], contacts: [row])
        XCTAssertEqual(order.relation(opp, to: split), .earlier)
        XCTAssertEqual(order.relation(.opportunity(declared), to: opp), .same)
        XCTAssertEqual(order.relation(.split(authored), to: .split("independent")), .incomparable)
        XCTAssertEqual(order.relation(.opportunity("independent"), to: split), .unknown)
        switch order.inspectionOrder.last {
        case .split(let raw): XCTAssertEqual(Array(raw.utf8), Array(declared.utf8))
        default: XCTFail("Expected the split declaration after the opportunity")
        }
        XCTAssertThrowsError(try build(splits: [declared], contacts: [row], orders: [.before(split, opp)])) {
            self.check($0, code: "relativeEventCycle", owner: declared, path: ["orders", "0"],
                       reason: "Strict precedence closes a cycle: \"split:\(declared)\" → \"opportunity:\(authored)\" → \"split:\(declared)\".")
        }
    }
}

private extension T03ContactEventOrderTests {
    struct MissingFixtureContacts: Error {}

    typealias Bridge = ContactEventOrder<String, String>
    typealias Refs = Bridge.References

    func build(splits: [String], contacts: [Refs.Opportunity], orders: [Bridge.Constraint] = []) throws -> Bridge {
        try Bridge(eligibleVarietyIDs: ["one", "two"], stages: [
            .init(id: "donor", varietyID: "one"), .init(id: "recipient", varietyID: "two")
        ], splitIDs: splits, contacts: .supplied(contacts), orders: orders)
    }

    func check(
        _ error: Error, code: String, owner: String, path: [String], reason: String? = nil,
        operation: String = "validateContactEventOrder", file: StaticString = #filePath, line: UInt = #line
    ) {
        let error = error as? GenerationError
        XCTAssertEqual(error?.code, code, file: file, line: line)
        XCTAssertEqual(error?.ownerID, owner, file: file, line: line)
        XCTAssertEqual(error?.path, path, file: file, line: line)
        XCTAssertEqual(error?.operation, operation, file: file, line: line)
        if let reason { XCTAssertEqual(error?.reason, reason, file: file, line: line) }
    }

    func fixture(
        _ map: WorldMapExamples.Map, splitIDs: [String], contacts: [Refs.Opportunity], orders: [Bridge.Constraint] = []
    ) throws -> Bridge {
        try Bridge(
            eligibleVarietyIDs: Array(Set(map.stages.map(\.varietyID))).sorted(),
            stages: map.stages.map { .init(id: $0.id, varietyID: $0.varietyID) },
            splitIDs: splitIDs, contacts: .supplied(contacts), orders: orders
        )
    }

    func fixtureRows(_ map: WorldMapExamples.Map) throws -> [Refs.Opportunity] {
        switch map.contacts {
        case .unprovided: throw MissingFixtureContacts()
        case .supplied(let contacts):
            return contacts.map {
                .init(anchors: $0.anchors.map { .init(order: $0.order == .before ? .before : .after, splitID: $0.splitID) },
                      domains: $0.domains.map { String(describing: $0) }, donorStageID: $0.donorStageID,
                      id: $0.id, recipientStageID: $0.recipientStageID, strength: String(describing: $0.strength))
            }
        }
    }

    func opportunity(_ id: String, _ anchors: [Refs.Anchor]) -> Refs.Opportunity {
        .init(anchors: anchors, domains: ["domain"], donorStageID: "donor", id: id, recipientStageID: "recipient", strength: "raw")
    }

    func opportunityIDs(_ bridge: Bridge) -> [String]? {
        switch bridge.evidence {
        case .unprovided: nil
        case .supplied(let rows): rows.map(\.opportunity.id)
        }
    }
}
