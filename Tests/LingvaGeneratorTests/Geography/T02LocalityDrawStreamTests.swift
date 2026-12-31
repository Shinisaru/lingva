@testable import LingvaGenerator
import os
import XCTest

final class T02LocalityDrawStreamTests: XCTestCase {
    func testExactPlacementAndPreselectedInputsUseNoBindings() throws {
        let stream = try Stream(seed: 0, population: [], placement: []) { _, _, _ in
            XCTFail("An authored input requested a rank")
            return 0
        }
        let map = try LocalityMap(
            descent: descent(), population: population(automatic: false), eligibleIDs: ids,
            blocks: [["a", "c", "b"], ["island"]], ordering: .exact, inclusions: [("a", "unplaced")],
            populationDraw: stream.weightRank
        )
        let rows = byID(map)
        XCTAssertEqual(map.blocks, [["a", "c", "b"], ["island"]])
        XCTAssertEqual(rows["a"]?.population.weight, 4)
        XCTAssertEqual(rows["b"]?.population.weight, 3)
        XCTAssertNil(rows["c"]?.population.weight)
        XCTAssertEqual(rows["shore"]?.population.weight, 2)
        XCTAssertEqual(rows["unplaced"]?.population.weight, 1)
        XCTAssertEqual(rows["unplaced"]?.placement, .unplaced)
        XCTAssertEqual(rows["unplaced"]?.neighbours["a"], [.explicitlyIncluded])
    }

    func testInterruptedBoundedAttemptPropagatesAndFreshCallRestarts() throws {
        let trace = OSAllocatedUnfairLock(initialState: [UInt64]())
        let stream = try Stream(seed: 0, population: [binding("node", 1)], placement: []) { purpose, id, attempt in
            XCTAssertEqual(purpose, .populationWeight)
            XCTAssertEqual(id, "node")
            let count = trace.withLock {
                $0.append(attempt)
                return $0.count
            }
            if count == 2 { throw ProbeError.interrupted }
            return attempt == 0 ? 5 : 6
        }
        let request = PopulationTrial.RankRequest(bound: 10, id: "node")
        XCTAssertThrowsError(try stream.weightRank(request)) { error in
            XCTAssertEqual(error as? ProbeError, .interrupted)
        }
        XCTAssertEqual(try stream.weightRank(request), 6)
        XCTAssertEqual(trace.withLock { $0 }, [0, 1, 0, 1])
    }

    func testInterruptedPopulationStopsMapBeforePlacement() throws {
        let stream = try Stream(seed: 0, population: [binding("a", 1), binding("b", 2)], placement: []) { purpose, id, attempt in
            XCTAssertEqual(purpose, .populationWeight)
            XCTAssertEqual(attempt, 0)
            if id == "b" { throw ProbeError.interrupted }
            return 3
        }
        var populationCalls: [String] = []
        XCTAssertThrowsError(try LocalityMap(
            descent: descent(), population: population(), eligibleIDs: ids,
            blocks: [["a", "b"]], ordering: .ranked { _ in
                XCTFail("Placement began after an interrupted population draw")
                return 0
            }, populationDraw: { request in
                populationCalls.append(request.id)
                return try stream.weightRank(request)
            }
        )) {
            XCTAssertEqual($0 as? ProbeError, .interrupted)
        }
        XCTAssertEqual(populationCalls, ["a", "b"])
    }

    func testInvalidBindingsAndRequestsAreIndexedPerNamespace() throws {
        let valid = binding("é", 7)
        let invalid: [(Stream.Binding, String)] = [
            (binding(" \t", 2), "id"), (binding("e\u{301}", 2), "id"),
            (binding("other", 0), "coordinate"), (binding("other", 7, variant: 2), "coordinate")
        ]
        try invalid.forEach { bad, field in
            XCTAssertThrowsError(try Stream(seed: 0, population: [valid, bad], placement: [valid])) {
                self.check($0, owner: bad.id, path: ["population", "1", field])
            }
            XCTAssertThrowsError(try Stream(seed: 0, population: [valid], placement: [valid, bad])) {
                self.check($0, owner: bad.id, path: ["placement", "1", field])
            }
        }
        let stream = try Stream(seed: 0, population: [valid], placement: [binding("map-only", 7)]) { _, _, _ in
            XCTFail("Invalid request reached the candidate")
            return .max
        }
        XCTAssertThrowsError(try stream.weightRank(.init(bound: 0, id: "é"))) {
            self.check($0, owner: "é", path: ["population", "bound"])
        }
        XCTAssertThrowsError(try stream.weightRank(.init(bound: 4, id: "map-only"))) {
            self.check($0, owner: "map-only", path: ["population", "id"])
        }
        XCTAssertThrowsError(try stream.placementRank("é")) {
            self.check($0, owner: "é", path: ["placement", "id"])
        }
        let canonical = try Stream(seed: 42, population: [valid], placement: [valid])
        XCTAssertEqual(try canonical.weightRank(.init(bound: 4, id: "e\u{301}")), 1)
        XCTAssertEqual(try canonical.placementRank("e\u{301}"), 0xDCBE_12BC_AC7F_A7AF)
    }

    func testMapUsesIndependentForestsAndRankedBlocksUnderReordering() throws {
        let stream = try fixtureStream()
        var populationCalls: [String] = []
        var placementCalls: [String] = []
        let map = try LocalityMap(
            descent: descent(), population: population(), eligibleIDs: ids,
            blocks: [["a", "b", "c"], ["shore"], ["island"]], ordering: .ranked { id in
                placementCalls.append(id)
                return try stream.placementRank(id)
            }, inclusions: [("a", "unplaced")], populationDraw: { request in
                XCTAssertTrue(placementCalls.isEmpty)
                populationCalls.append(request.id)
                return try stream.weightRank(request)
            }
        )
        XCTAssertEqual(populationCalls, ["a", "b"])
        XCTAssertEqual(placementCalls, ["a", "b", "c", "shore", "island"])
        try checkMap(map)

        let reorderedStream = try fixtureStream(reversed: true)
        let reordered = try LocalityMap(
            descent: descent(reversed: true), population: Array(population().reversed()), eligibleIDs: Array(ids.reversed()),
            blocks: [["c", "a", "b"], ["shore"], ["island"]], ordering: .ranked(reorderedStream.placementRank),
            inclusions: [("unplaced", "a")], populationDraw: reorderedStream.weightRank
        )
        XCTAssertEqual(reordered.localities.map(\.id), Array(ids.reversed()))
        XCTAssertEqual(reordered.blocks, map.blocks)
        XCTAssertEqual(byID(reordered), byID(map))
        XCTAssertEqual(reordered.pairs, map.pairs)
    }

    func testNumericBindingsPreserveRanksAfterRenameAndIsolateVariantChanges() throws {
        let stream = try Stream(
            seed: 42, population: [binding("shared", 7), binding("other", 8)], placement: [binding("shared", 7), binding("other", 8)]
        )
        let renamed = try Stream(
            seed: 42, population: [binding("renamed-other", 8), binding("renamed", 7)],
            placement: [binding("renamed", 7), binding("renamed-other", 8)]
        )
        XCTAssertEqual(try renamed.weightRank(.init(bound: .max, id: "renamed")), try stream.weightRank(.init(bound: .max, id: "shared")))
        XCTAssertEqual(try renamed.placementRank("renamed"), try stream.placementRank("shared"))
        XCTAssertEqual(try renamed.placementRank("renamed-other"), try stream.placementRank("other"))

        let changed = try Stream(
            seed: 42, population: [binding("shared", 7, variant: 1), binding("other", 8)],
            placement: [binding("shared", 7), binding("other", 8)]
        )
        XCTAssertEqual(try changed.weightRank(.init(bound: .max, id: "shared")), 0x91E7_2C2C_2246_0294)
        XCTAssertEqual(try changed.weightRank(.init(bound: .max, id: "other")), try stream.weightRank(.init(bound: .max, id: "other")))
        XCTAssertEqual(try changed.placementRank("shared"), try stream.placementRank("shared"))
        XCTAssertEqual(try changed.placementRank("other"), try stream.placementRank("other"))
    }

    func testPlacementUsesFullWidthIncludingMaximumAndZeroInMap() throws {
        let stream = try Stream(seed: 0, population: [], placement: [binding("a", 1), binding("b", 2)]) { purpose, id, attempt in
            XCTAssertEqual(purpose, .placementRank)
            XCTAssertEqual(attempt, 0)
            return id == "a" ? .max : 0
        }
        XCTAssertEqual(try stream.placementRank("a"), .max)
        XCTAssertEqual(try stream.placementRank("b"), 0)
        let map = try LocalityMap(
            descent: OrderedBranchForest(nodes: [.init(id: "a", rootID: "a"), .init(id: "b", rootID: "b")]),
            population: [.init(id: "a", placement: .root), .init(id: "b", placement: .root)],
            eligibleIDs: ["a", "b"], blocks: [["a", "b"]], ordering: .ranked(stream.placementRank), populationDraw: stream.weightRank
        )
        XCTAssertEqual(map.blocks, [["b", "a"]])
        XCTAssertEqual(byID(map)["a"]?.neighbours["b"], [.consecutive])
    }

    func testPythonVectorsExerciseDistinctPurposesAndRejection() throws {
        // Independent hashlib / struct.pack(">5Q", ...) vectors. With the odd half-range
        // bound the ordinary population draw accepts at attempt 5 and the wide draw at attempt 2.
        let ordinary = try Stream(seed: 42, population: [binding("shared", 7)], placement: [binding("shared", 7)])
        let wideAddress = binding("shared", 0x0102_0304_0506_0708, variant: .max)
        let wide = try Stream(seed: .max, population: [wideAddress], placement: [wideAddress])
        let extreme = try Stream(seed: 0, population: [binding("shared", .max, variant: .max)], placement: [binding("shared", .max, variant: .max)])
        let bounds: [UInt64] = [1, 4, .max, (UInt64(1) << 63) + 1]
        XCTAssertEqual(try bounds.map { try ordinary.weightRank(.init(bound: $0, id: "shared")) }, [
            0, 1, 0x1ABA_57CF_10FC_9675, 0x28AD_58DD_ED50_3110
        ])
        XCTAssertEqual(try bounds.map { try wide.weightRank(.init(bound: $0, id: "shared")) }, [
            0, 2, 0x65C8_B044_9ECD_48D6, 0x353B_7D47_B3A0_DC8A
        ])
        XCTAssertEqual(try bounds.map { try extreme.weightRank(.init(bound: $0, id: "shared")) }, [
            0, 2, 0xB878_E10F_C78C_7CEA, 0x3878_E10F_C78C_7CE9
        ])
        XCTAssertEqual(try ordinary.placementRank("shared"), 0xDCBE_12BC_AC7F_A7AF)
        XCTAssertEqual(try wide.placementRank("shared"), 0x08DA_6A09_A1D5_3951)
        XCTAssertEqual(try extreme.placementRank("shared"), 0x9415_5B91_1035_7BB2)
    }

    func testSubdivisionMapUsesTheSameRanksAndRetainsBindings() throws {
        let stream = try fixtureStream()
        let scopes = try [
            subdivision("east", terminals: ["a", "c"]),
            subdivision("west", terminals: ["b", "shore", "unplaced"]),
            SubdivisionMap.Scope(
                id: "island", plan: DialectSubdivision.plan(
                    population: .small, geography: .compact, layout: .automatic, capacity: 6
                ) { _ in 7 },
                terminals: [.init(id: "island", position: 0, slot: .initial)]
            )
        ]
        let result = try SubdivisionMap(
            scopes: scopes, descent: descent(), population: population(),
            blocks: [["a", "b", "c"], ["shore"], ["island"]],
            ordering: .ranked(stream.placementRank), inclusions: [("a", "unplaced")], populationDraw: stream.weightRank
        )
        XCTAssertEqual(result.scopes, scopes)
        XCTAssertEqual(result.map.localities.map(\.id), ["a", "c", "b", "shore", "unplaced", "island"])
        try checkMap(result.map)
    }
}

private extension T02LocalityDrawStreamTests {
    enum ProbeError: Error {
        case interrupted
    }

    typealias Stream = LocalityDrawStream

    var ids: [String] { ["a", "b", "c", "shore", "unplaced", "island"] }

    func binding(_ id: String, _ coordinate: UInt64, variant: UInt64 = 0) -> Stream.Binding {
        .init(coordinate: coordinate, id: id, variant: variant)
    }

    func byID(_ map: LocalityMap) -> [String: LocalityMap.Locality] {
        Dictionary(uniqueKeysWithValues: map.localities.map { ($0.id, $0) })
    }

    func check(_ error: any Error, owner: String, path: [String], file: StaticString = #filePath, line: UInt = #line) {
        let failure = error as? GenerationError
        XCTAssertEqual(failure?.code, "invalidValue", file: file, line: line)
        XCTAssertEqual(failure?.operation, "drawLocalityRank", file: file, line: line)
        XCTAssertEqual(failure?.ownerID, owner, file: file, line: line)
        XCTAssertEqual(failure?.path, path, file: file, line: line)
    }

    func checkMap(_ map: LocalityMap, file: StaticString = #filePath, line: UInt = #line) throws {
        let rows = byID(map)
        let a = try XCTUnwrap(rows["a"], file: file, line: line)
        let b = try XCTUnwrap(rows["b"], file: file, line: line)
        XCTAssertEqual(map.blocks, [["b", "c", "a"], ["shore"], ["island"]], file: file, line: line)
        XCTAssertEqual(a.descentRootID, "east", file: file, line: line)
        XCTAssertEqual(b.descentRootID, "west", file: file, line: line)
        XCTAssertEqual(a.population.shares.populationRootID, "pool", file: file, line: line)
        XCTAssertEqual(b.population.shares.populationRootID, "pool", file: file, line: line)
        XCTAssertEqual(a.population.weight, 4, file: file, line: line)
        XCTAssertEqual(b.population.weight, 3, file: file, line: line)
        XCTAssertEqual(a.population.shares.shareOfRoot, .init(3, 10), file: file, line: line)
        XCTAssertEqual(b.population.shares.shareOfRoot, .init(9, 40), file: file, line: line)
        XCTAssertEqual(rows["c"]?.population.shares.shareOfRoot, .init(1, 4), file: file, line: line)
        XCTAssertEqual(rows["shore"]?.population.shares.shareOfRoot, .init(3, 20), file: file, line: line)
        XCTAssertEqual(rows["unplaced"]?.population.shares.shareOfRoot, .init(3, 40), file: file, line: line)
        XCTAssertEqual(rows["unplaced"]?.placement, .unplaced, file: file, line: line)
        XCTAssertEqual(rows["shore"]?.neighbours, [:], file: file, line: line)
        XCTAssertEqual(rows["island"]?.neighbours, [:], file: file, line: line)
        XCTAssertEqual(b.neighbours, ["c": [.consecutive]], file: file, line: line)
        XCTAssertEqual(a.neighbours, ["c": [.consecutive], "unplaced": [.explicitlyIncluded]], file: file, line: line)
    }

    func descent(reversed: Bool = false) throws -> OrderedBranchForest {
        let nodes: [OrderedBranchForest.Node] = [
            .init(id: "east", rootID: "east", childIDs: ["a", "c"]),
            .init(id: "west", rootID: "west", childIDs: ["b", "shore", "unplaced"]),
            .init(id: "island", rootID: "island"),
            .init(id: "a", parentID: "east", rootID: "east"),
            .init(id: "b", parentID: "west", rootID: "west"),
            .init(id: "c", parentID: "east", rootID: "east"),
            .init(id: "shore", parentID: "west", rootID: "west"),
            .init(id: "unplaced", parentID: "west", rootID: "west")
        ]
        return try OrderedBranchForest(nodes: reversed ? Array(nodes.reversed()) : nodes)
    }

    func fixtureStream(reversed: Bool = false) throws -> Stream {
        let weights = [binding("a", 1), binding("b", 2)]
        let positions = [binding("a", 1), binding("b", 2), binding("c", 3), binding("shore", 4), binding("island", 5)]
        return try Stream(
            seed: 42, population: reversed ? Array(weights.reversed()) : weights,
            placement: reversed ? Array(positions.reversed()) : positions
        )
    }

    func population(automatic: Bool = true) -> [PopulationTrial.Node] {
        [
            .init(id: "pool", placement: .root), .init(id: "island", placement: .root),
            .init(id: "a", placement: .child(parentID: "pool", request: automatic ? .automatic : .weighted(4))),
            .init(id: "b", placement: .child(parentID: "pool", request: automatic ? .automatic : .weighted(3))),
            .init(id: "c", placement: .child(parentID: "pool", request: .fixed(.init(1, 4)))),
            .init(id: "shore", placement: .child(parentID: "pool", request: .weighted(2))),
            .init(id: "unplaced", placement: .child(parentID: "pool", request: .languageClass(.small)))
        ]
    }

    func subdivision(_ id: String, terminals: [String]) throws -> SubdivisionMap.Scope {
        let plan = try DialectSubdivision.plan(
            population: .small, geography: .compact,
            layout: .explicit([.init(id: "group", terminalCount: .exact(terminals.count))]), capacity: 6
        ) { _ in throw ProbeError.interrupted }
        return .init(id: id, plan: plan, terminals: terminals.enumerated().map { index, terminal in
            .init(id: terminal, position: index, slot: .authored("group"))
        })
    }
}
