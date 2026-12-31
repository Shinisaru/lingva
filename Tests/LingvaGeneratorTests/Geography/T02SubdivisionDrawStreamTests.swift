@testable import LingvaGenerator
import XCTest

final class T02SubdivisionDrawStreamTests: XCTestCase {
    func testCoordinatesSurviveRenamedAndReorderedBindings() throws {
        let before = try Stream(seed: 42, scopes: [
            address("one", 7, slots: [.init(coordinate: 1, id: "first"), .init(coordinate: 2, id: "second")]),
            address("two", 8, slots: [.init(coordinate: 1, id: "first"), .init(coordinate: 2, id: "second")])
        ])
        let after = try Stream(seed: 42, scopes: [
            address("new-two", 8, slots: [.init(coordinate: 2, id: "west"), .init(coordinate: 1, id: "east")]),
            address("new-one", 7, slots: [.init(coordinate: 2, id: "west"), .init(coordinate: 1, id: "east")])
        ])
        let rows = [("one", "new-one"), ("two", "new-two")]
        let prior = try rows.map { first, _ in try draws(before, scopeID: first, slots: ["first", "second"], bound: .max) }
        let proposed = try rows.map { _, second in try draws(after, scopeID: second, slots: ["east", "west"], bound: .max) }
        XCTAssertEqual(proposed, prior)
        XCTAssertNotEqual(prior[0], prior[1])
    }

    func testIndexedBindingValidationRejectsUnaddressableAndAmbiguousKeys() throws {
        let known = address("é", 1, slots: [.init(coordinate: 7, id: "known")])
        let invalid: [(Stream.Scope, [String])] = [
            (address(" \t", 2), ["id"]),
            (address("e\u{301}", 2), ["id"]),
            (address("new", 0), ["coordinate"]),
            (address("new", 1, variant: 4), ["coordinate"]),
            (address("new", 2, slots: [.init(coordinate: 3, id: "")]), ["authoredSlots", "0", "id"]),
            (address("new", 2, slots: [.init(coordinate: 0, id: "slot")]), ["authoredSlots", "0", "coordinate"]),
            (address("new", 2, slots: [.init(coordinate: 1, id: "ñ"), .init(coordinate: 2, id: "n\u{303}")]),
             ["authoredSlots", "1", "id"]),
            (address("new", 2, slots: [.init(coordinate: 1, id: "first"), .init(coordinate: 1, id: "second")]),
             ["authoredSlots", "1", "coordinate"])
        ]
        try invalid.forEach { scope, path in
            XCTAssertThrowsError(try Stream(seed: .max, scopes: [known, scope])) { error in
                self.check(error, owner: scope.id, path: ["scopes", "1"] + path)
            }
        }
    }

    func testInjectedRejectionAcceptsThresholdAndRestartsEachDraw() throws {
        let scope = address("scope", 1)
        let expected = request("scope", .subdivision(.splitUnit(.extra(1))), 10)
        let stream = try Stream(seed: 0, scopes: [scope]) { request, attempt in
            XCTAssertEqual(request, expected)
            switch attempt {
            case 0: return 0
            case 1: return 5
            case 2: return 6
            default:
                XCTFail("Unexpected draw attempt \(attempt)")
                return 16
            }
        }
        XCTAssertEqual(try stream.draw(expected), 6)
        XCTAssertEqual(try stream.draw(expected), 6)

        let one = try Stream(seed: 0, scopes: [scope]) { request, attempt in
            XCTAssertEqual(request.bound, 1)
            XCTAssertEqual(attempt, 0)
            return .max
        }
        XCTAssertEqual(try one.draw(request("scope", .populationClass, 1)), 0)
    }

    func testInvalidRequestsFailBeforeCandidateAndCanonicalIDsResolve() throws {
        let known = address("é", 1, slots: [.init(coordinate: 8, id: "ñ")])
        let invalid: [(Request, String)] = [
            (request("é", .populationClass, 0), "bound"),
            (request("foreign", .geography, 5), "scopeID"),
            (request("é", .subdivision(.splitUnit(.authored("foreign"))), 8), "slotID"),
            (request("é", .subdivision(.extraUnit(Int.min)), 8), "opportunity"),
            (request("é", .subdivision(.extraUnit(2)), 8), "opportunity"),
            (request("é", .subdivision(.splitUnit(.extra(-1))), 8), "opportunity"),
            (request("é", .subdivision(.splitUnit(.extra(Int.max))), 8), "opportunity")
        ]
        let stream = try Stream(seed: 0, scopes: [known]) { _, _ in
            XCTFail("Invalid request reached the candidate")
            return 7
        }
        try invalid.forEach { request, field in
            XCTAssertThrowsError(try stream.draw(request)) { error in
                self.check(error, owner: request.scopeID, path: ["draw", field])
            }
        }

        let canonical = try Stream(seed: 0, scopes: [known])
        let composed = request("é", .subdivision(.splitUnit(.authored("ñ"))), .max)
        let decomposed = request("e\u{301}", .subdivision(.splitUnit(.authored("n\u{303}"))), .max)
        XCTAssertEqual(try canonical.draw(composed), try canonical.draw(decomposed))
        let empty = try Stream(seed: 0, scopes: [])
        XCTAssertThrowsError(try empty.draw(composed)) { self.check($0, owner: "é", path: ["draw", "scopeID"]) }
    }

    func testMultiScopePlansReplaySkippedExtraAndExactOverrides() throws {
        let automatic = trialScope("a")
        let manual = trialScope("b", geography: .continuous, layout: .explicit([
            .init(id: "first", terminalCount: .automatic),
            .init(id: "exact-unaddressed", terminalCount: .exact(3)),
            .init(id: "last", terminalCount: .automatic)
        ]))
        let authored: [Stream.AuthoredSlot] = [.init(coordinate: 1, id: "first"), .init(coordinate: 2, id: "last")]
        let addresses = [address("a", 7), address("b", 8, slots: authored)]
        let stream = try Stream(seed: 0, scopes: addresses)
        let baseline = try Trial.plan([automatic, manual], draw: stream.draw)
        let reordered = try Stream(seed: 0, scopes: Array(addresses.reversed()))
        XCTAssertEqual(try Trial.plan([manual, automatic], draw: reordered.draw), Array(baseline.reversed()))

        XCTAssertEqual(baseline[0].population, .medium)
        XCTAssertEqual(baseline[0].geography, .dispersed)
        XCTAssertEqual(baseline[0].plan.units, [.init(slot: .initial, terminalCount: 1), .init(slot: .extra(1), terminalCount: 2)])
        XCTAssertEqual(baseline[0].requests, [
            request("a", .populationClass, 3), request("a", .geography, 5),
            request("a", .subdivision(.extraUnit(0)), 8), request("a", .subdivision(.extraUnit(1)), 8),
            request("a", .subdivision(.splitUnit(.initial)), 8), request("a", .subdivision(.splitUnit(.extra(1))), 8)
        ])
        XCTAssertEqual(baseline[1].plan.units, [
            .init(slot: .authored("first"), terminalCount: 1),
            .init(slot: .authored("exact-unaddressed"), terminalCount: 3),
            .init(slot: .authored("last"), terminalCount: 2)
        ])
        XCTAssertEqual(baseline[1].requests, [
            request("b", .populationClass, 3), request("b", .subdivision(.splitUnit(.authored("first"))), 8),
            request("b", .subdivision(.splitUnit(.authored("last"))), 8)
        ])

        let fixed = trialScope("a", population: .medium, geography: .dispersed)
        let override = try Trial.plan([fixed, manual], draw: stream.draw)
        XCTAssertEqual(override[0].plan, baseline[0].plan)
        XCTAssertEqual(override[0].requests, Array(baseline[0].requests.dropFirst(2)))
        XCTAssertEqual(override[1], baseline[1])
    }

    func testPythonVectorsCoverEncodingAndDefaultRejection() throws {
        // Independent hashlib / struct.pack(">7Q", ...) vectors. With the odd half-range
        // bound, extra opportunity 0 rejects attempts 0 and 1 before accepting 2.
        let slots = [Stream.AuthoredSlot(coordinate: 1, id: "first"), .init(coordinate: 2, id: "last")]
        let ordinary = try Stream(seed: 42, scopes: [address("scope", 7, slots: slots)])
        XCTAssertEqual(try draws(ordinary, scopeID: "scope", slots: ["first", "last"], bound: .max), [
            0x7D39_BEC8_221E_57B5, 0xA7F5_1FD3_BF2B_BD45, 0x1FC7_1A39_5776_4C79,
            0x5692_C0FA_11A1_A534, 0xC6E4_65E1_C12E_066B, 0x219E_F3FC_79D6_C7C9,
            0x6462_64D0_BE94_CCD0, 0xAA1D_9E36_91F3_394A, 0x5EFB_52CF_918E_E099
        ])
        let halfRange = (UInt64(1) << 63) + 1
        XCTAssertEqual(try draws(ordinary, scopeID: "scope", slots: ["first", "last"], bound: halfRange), [
            0x7E5A_59E0_53B0_14E7, 0x27F5_1FD3_BF2B_BD44, 0x77A1_6596_62BE_D9D1,
            0x4A4F_BF38_B0FE_0FE0, 0x46E4_65E1_C12E_066A, 0x62D1_8F53_0A8C_B760,
            0x6B25_5F26_6A1A_D7AD, 0x2A1D_9E36_91F3_3949, 0x4684_C70B_C2EC_2A66
        ])

        let wide = try Stream(seed: .max, scopes: [
            address("scope", 0x0102_0304_0506_0708, variant: .max, slots: [
                .init(coordinate: .max, id: "first"), .init(coordinate: 2, id: "last")
            ])
        ])
        XCTAssertEqual(try draws(wide, scopeID: "scope", slots: ["first", "last"], bound: .max), [
            0xD64E_8925_84E6_684C, 0xC896_7B56_986A_64A9, 0xAC2F_DBFF_0763_2A7D,
            0xE5D7_3677_A7F1_D8BD, 0x86C7_EF9C_F3EB_0E61, 0xA2D7_08DA_4461_7BF7,
            0xBDEB_0327_FD91_57C5, 0x70DC_4481_1284_C1FE, 0xB350_5355_DD97_03BC
        ])
    }

    func testVariantRerollsOnlyItsScope() throws {
        let plans = [trialScope("a"), trialScope("b")]
        let original = try Stream(seed: 0, scopes: [address("a", 7), address("b", 8)])
        let changed = try Stream(seed: 0, scopes: [address("a", 7, variant: 1), address("b", 8)])
        let first = try Trial.plan(plans, draw: original.draw)
        let second = try Trial.plan(plans, draw: changed.draw)
        XCTAssertEqual(first[1], second[1])
        XCTAssertEqual(second[0].population, .small)
        XCTAssertEqual(second[0].geography, .compact)
        XCTAssertTrue(second[0].plan.reusesExistingVariety)
        XCTAssertEqual(try draws(original, scopeID: "b", slots: [], bound: .max), try draws(changed, scopeID: "b", slots: [], bound: .max))
        XCTAssertNotEqual(try draws(original, scopeID: "a", slots: [], bound: .max), try draws(changed, scopeID: "a", slots: [], bound: .max))
    }
}

private extension T02SubdivisionDrawStreamTests {
    typealias Request = SubdivisionProfileTrial.RankRequest
    typealias Stream = SubdivisionDrawStream
    typealias Trial = SubdivisionProfileTrial

    func address(_ id: String, _ coordinate: UInt64, variant: UInt64 = 0, slots: [Stream.AuthoredSlot] = []) -> Stream.Scope {
        .init(authoredSlots: slots, coordinate: coordinate, id: id, variant: variant)
    }

    func check(_ error: any Error, owner: String, path: [String], file: StaticString = #filePath, line: UInt = #line) {
        let failure = error as? GenerationError
        XCTAssertEqual(failure?.code, "invalidValue", file: file, line: line)
        XCTAssertEqual(failure?.operation, "subdivisionDraw", file: file, line: line)
        XCTAssertEqual(failure?.ownerID, owner, file: file, line: line)
        XCTAssertEqual(failure?.path, path, file: file, line: line)
    }

    func draws(_ stream: Stream, scopeID: String, slots: [String], bound: UInt64) throws -> [UInt64] {
        let choices: [Trial.Choice] = [
            .populationClass, .geography, .subdivision(.extraUnit(0)), .subdivision(.extraUnit(1)),
            .subdivision(.splitUnit(.initial)), .subdivision(.splitUnit(.extra(0))), .subdivision(.splitUnit(.extra(1)))
        ] + slots.map { .subdivision(.splitUnit(.authored($0))) }
        return try choices.map { try stream.draw(request(scopeID, $0, bound)) }
    }

    func request(_ id: String, _ choice: Trial.Choice, _ bound: UInt64) -> Request {
        .init(bound: bound, choice: choice, scopeID: id)
    }

    func trialScope(
        _ id: String, population: DialectTrial.Population? = nil, geography: DialectTrial.Geography? = nil,
        layout: DialectSubdivision.Layout = .automatic
    ) -> Trial.Scope {
        .init(id: id, population: population, geography: geography, layout: layout, capacity: 6)
    }
}
