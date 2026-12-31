import CryptoKit
import Foundation
import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class G02FamilyCalibrationTests: XCTestCase {
    func testAllRanksAtEveryBreadthMatchIndependentCDF() throws {
        let source = try snapshot(ordinal: 1, variant: 0, specification: SourceSpec())
        let compactCumulative = [1, 3, 4, 4, 4, 4, 4]
        let totals = 2...8
        let kinds: [LineageKind] = [.family, .family, .family, .isolate, .family, .family, .family, .isolate]
        var prior = Array(repeating: 0, count: 2_800)
        try (0...100).forEach { breadth in
            let thresholds = compactCumulative.enumerated().map { position, compact in
                7 * compact * (100 - breadth) + 4 * (position + 1) * breadth
            }
            var histogram = Array(repeating: 0, count: totals.count)
            try prior.indices.forEach { rank in
                let plan = try FamilyPlanning.plan(source, .automatic(breadth: breadth)) { request in
                    switch request {
                    case .init(bound: 4, purpose: 0, slot: 0): return UInt64(rank / 700)
                    case .init(bound: 700, purpose: 2, slot: 0): return UInt64(rank % 700)
                    default:
                        if request.bound == 4 && request.purpose == 1 && (1...8).contains(request.slot) {
                            return kinds[Int(request.slot) - 1] == .isolate ? 0 : 3
                        }
                        throw UnexpectedDraw()
                    }
                }
                let index = try XCTUnwrap(thresholds.firstIndex { rank < $0 })
                let total = plan.slots.count
                guard total == index + 2, total >= prior[rank], plan.slots.map(\.kind) == Array(kinds.prefix(total)),
                      plan.slots.map(\.slot) == (1...total).map({ UInt64($0) }),
                      plan.slots.allSatisfy({ $0.retainedID == nil }), plan.removed.isEmpty, plan.findings.isEmpty else {
                    throw CalibrationMismatch(reason: "Breadth \(breadth), rank \(rank): unexpected total, slot or kind")
                }
                prior[rank] = total
                histogram[index] += 1
            }
            let weightedSum = zip(totals, histogram).reduce(0) { $0 + $1.0 * $1.1 }
            XCTAssertEqual(weightedSum, 8_400 + 56 * breadth, "Breadth \(breadth)")
            XCTAssertEqual(histogram.enumerated().map { histogram.prefix($0.offset + 1).reduce(0, +) }, thresholds)
        }
    }

    func testCompactMatchesIndependentStreamFor65536Seeds() throws {
        let source = try snapshot(ordinal: 1, variant: 0, specification: SourceSpec())
        let compact = [2, 3, 3, 4]
        let expected = [
            [9_113, 6_286, 1_006],
            [13_801, 13_849, 4_619, 495],
            [5_262, 6_907, 3_385, 752, 61]
        ]
        let seeds: Range<UInt64> = 0..<65_536
        var cells = expected.map { $0.map { _ in 0 } }
        try seeds.forEach { seed in
            let stream = ReferenceStream(seed: seed, source: 1, variant: 0)
            let total = compact[Int(stream.draw(.init(bound: 4, purpose: 0, slot: 0)))]
            let expectedKinds: [LineageKind] = (1...UInt64(total)).map { slot in
                stream.draw(.init(bound: 4, purpose: 1, slot: slot)) == 0 ? .isolate : .family
            }
            let plan = try FamilyPlanning.plan(source, .automatic(breadth: 0), stream.draw)
            let actual = plan.slots.map(\.kind)
            guard actual == expectedKinds else { throw CalibrationMismatch(reason: "Compact order differs at seed \(seed)") }
            cells[total - 2][actual.filter { $0 == .isolate }.count] += 1
        }
        XCTAssertEqual(cells, expected)
        let deviations = cells.enumerated().flatMap { row, buckets in
            let total = row + 2
            let totalProbability = total == 3 ? 0.5 : 0.25
            return buckets.enumerated().map { isolates, observed in
                let combinations = (0..<isolates).reduce(1.0) { ways, i in
                    ways * Double(total - i) / Double(i + 1)
                }
                let p = totalProbability * combinations * pow(0.25, Double(isolates)) * pow(0.75, Double(total - isolates))
                let mean = Double(seeds.count) * p
                return abs(Double(observed) - mean) / sqrt(mean * (1 - p))
            }
        }
        let maxDeviation = try XCTUnwrap(deviations.max())
        XCTAssertLessThan(maxDeviation, 5)
        print("G02 Compact cells by total and isolate count \(cells), max standard deviations \(maxDeviation)")
    }

    func testFrozenVectorsAndSingleKindAutomaticPlans() throws {
        try FamilyExamples.vectors.forEach { row in
            let specs = try FamilyExamples.sources(breadth: row.breadth)
            try row.variants.indices.forEach { index in
                let ordinal = UInt64(index + 1)
                let variant = row.variants[index]
                let source = try snapshot(ordinal: ordinal, variant: variant, specification: specs[index])
                let stream = ReferenceStream(seed: row.seed, source: ordinal, variant: variant)
                let plan = try FamilyPlanning.plan(source, source.specification.counts, stream.draw)
                let symbols = String(plan.slots.map { Character($0.kind == .family ? "F" : "I") })
                XCTAssertEqual(symbols, row.results[index], "Seed \(row.seed), source \(ordinal), variant \(variant)")
            }
        }
        let sources = try FamilyExamples.sources()
        let coarseFine = [(3, 155), (1, 85), (2, 297)]
        sources.indices.forEach { index in
            let stream = ReferenceStream(seed: 42, source: UInt64(index + 1), variant: 0)
            XCTAssertEqual(stream.draw(.init(bound: 4, purpose: 0, slot: 0)), UInt64(coarseFine[index].0))
            XCTAssertEqual(stream.draw(.init(bound: 700, purpose: 2, slot: 0)), UInt64(coarseFine[index].1))
        }
        let stream = ReferenceStream(seed: 42, source: 1, variant: 0)
        XCTAssertEqual((1...4).map { stream.draw(.init(bound: 4, purpose: 1, slot: UInt64($0))) }, [2, 0, 2, 0])

        let source = try snapshot(ordinal: 1, variant: 0, specification: SourceSpec())
        let families = try FamilyPlanning.plan(source, source.specification.counts) { $0.purpose == 1 ? 3 : 0 }
        let isolates = try FamilyPlanning.plan(source, source.specification.counts) { _ in 0 }
        XCTAssertEqual(families.slots.map(\.kind), [.family, .family])
        XCTAssertEqual(isolates.slots.map(\.kind), [.isolate, .isolate])
    }
}

private extension G02FamilyCalibrationTests {
    struct CalibrationMismatch: Error {
        let reason: String
    }

    struct ReferenceStream: Sendable {
        let seed: UInt64
        let source: UInt64
        let variant: UInt64
    }

    struct UnexpectedDraw: Error {}

    func snapshot(ordinal: UInt64, variant: UInt64, specification: SourceSpec) throws -> SourceSnapshot {
        try .init(
            creationOrdinal: ordinal, id: SourceID(rawValue: "source-\(ordinal)"), lineages: [],
            specification: specification, variant: variant
        )
    }
}

private extension G02FamilyCalibrationTests.ReferenceStream {
    /// Test-only reference for the frozen draw protocol. The planner never hashes or stores a seed.
    func draw(_ request: DrawRequest) -> UInt64 {
        let floor = (UInt64.max % request.bound + 1) % request.bound
        var attempt: UInt64 = 0
        while true {
            var bytes = Data("Lingva|rng1|taxonomy.families|".utf8)
            [seed, source, variant, request.purpose, request.slot, attempt].forEach { field in
                withUnsafeBytes(of: field.bigEndian) { bytes.append(contentsOf: $0) }
            }
            let word = SHA256.hash(data: bytes).prefix(8).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
            if word >= floor { return word % request.bound }
            attempt += 1
        }
    }
}
