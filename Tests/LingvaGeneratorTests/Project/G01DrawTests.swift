import Dispatch
@testable import LingvaGenerator
import XCTest

final class G01DrawTests: XCTestCase {
    func testCompactReferenceDrawsInEitherOrder() throws {
        let expected: [(ordinal: UInt64, coarse: UInt64, fine: UInt64, rank: UInt64)] = [
            (1, 3, 155, 2255), (2, 1, 85, 785), (3, 2, 297, 1697)
        ]
        let orders = [expected, Array(expected.reversed())]
        try orders.forEach { order in
            try order.forEach { ordinal, coarse, fine, rank in
                let stream = FamilyDrawStream(seed: 42, ordinal: ordinal, variant: 0)
                let actualFine = try stream.draw(.init(bound: 700, purpose: 2, slot: 0))
                let actualCoarse = try stream.draw(.init(bound: 4, purpose: 0, slot: 0))
                XCTAssertEqual(actualCoarse, coarse)
                XCTAssertEqual(actualFine, fine)
                XCTAssertEqual(700 * actualCoarse + actualFine, rank)
            }
        }

        let first = FamilyDrawStream(seed: 42, ordinal: 1, variant: 0)
        let kinds = try (1...4).map { try first.draw(.init(bound: 4, purpose: 1, slot: $0)) }
        let secondRetry = FamilyDrawStream(seed: 42, ordinal: 2, variant: 1)
        let retryKinds = try (1...3).map { try secondRetry.draw(.init(bound: 4, purpose: 1, slot: $0)) }
        XCTAssertEqual(kinds, [2, 0, 2, 0])
        XCTAssertEqual(retryKinds, [2, 1, 0])
    }

    func testDigestPrefixAndFullWidthInputs() throws {
        // For this bound these nonzero prefixes are returned unchanged.
        let first = FamilyDrawStream(seed: 42, ordinal: 1, variant: 0)
        let wide = FamilyDrawStream(seed: .max, ordinal: 0x0102_0304_0506_0708, variant: .max)
        XCTAssertEqual(
            try first.draw(.init(bound: .max, purpose: 0, slot: 0)),
            0xC6D3_11E9_BA92_4AF7
        )
        XCTAssertEqual(
            try wide.draw(.init(bound: .max, purpose: 2, slot: 7)),
            0xA46B_3413_DD20_2216
        )
    }

    func testDigestRetriesWhenFirstCandidateIsBelowThreshold() throws {
        let stream = FamilyDrawStream(seed: 0, ordinal: 1, variant: 0)
        let request = DrawRequest(bound: 9_223_372_036_854_775_809, purpose: 1, slot: 1)
        XCTAssertEqual(try stream.draw(request), 940_936_791_839_853_341)
        XCTAssertEqual(try stream.draw(request), 940_936_791_839_853_341)
    }

    func testDrawsFromTheSameStreamCanRunConcurrently() {
        let stream = FamilyDrawStream(seed: 42, ordinal: 1, variant: 0)
        let slots: [UInt64] = [4, 3, 2, 1, 2, 4, 1, 3]
        let expected: [UInt64] = [0, 2, 0, 2, 0, 0, 2, 2]
        DispatchQueue.concurrentPerform(iterations: slots.count) { index in
            let request = DrawRequest(bound: 4, purpose: 1, slot: slots[index])
            XCTAssertEqual(try? stream.draw(request), expected[index])
        }
    }

    func testRejectionAdvancesOnlyTheAttemptAndAcceptsThreshold() throws {
        let request = DrawRequest(bound: 10, purpose: 2, slot: 0)
        let stream = FamilyDrawStream(seed: 42, ordinal: 2, variant: 1) { actual, attempt in
            XCTAssertEqual(actual, request)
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

    func testUnitAndInvalidBounds() throws {
        let stream = FamilyDrawStream(seed: 42, ordinal: 1, variant: 0) { request, attempt in
            XCTAssertEqual(request.bound, 1)
            XCTAssertEqual(attempt, 0)
            return .max
        }
        XCTAssertEqual(try stream.draw(.init(bound: 1, purpose: 1, slot: 1)), 0)
        XCTAssertThrowsError(try stream.draw(.init(bound: 0, purpose: 1, slot: 1))) { error in
            XCTAssertEqual((error as? GenerationError)?.path, ["bound"])
        }
    }
}
