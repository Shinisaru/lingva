import GeneratorFixtures
@testable import LingvaGenerator
import XCTest

final class G00ContractTests: XCTestCase {
    func testInvalidSourceReportsItsArrayIndexAndField() throws {
        let cases = [
            (#"{"name":" "}"#, ["1", "name"]),
            (#"{"counts":{"automatic":{"breadth":-1}}}"#, ["1", "counts", "automatic", "breadth"]),
            (#"{"counts":{"exact":{"families":0,"isolates":0}}}"#, ["1", "counts", "exact"])
        ]
        try cases.forEach { input, path in
            let bytes = Data("[{},\(input)]".utf8)
            XCTAssertThrowsError(try GeneratorJSON.decode([SourceSpec].self, from: bytes)) {
                XCTAssertEqual(($0 as? GenerationError)?.path, path)
            }
        }
    }

    func testLimitsAndChecks() throws {
        XCTAssertEqual(FamilyExamples.vectors.count, 9)
        XCTAssertNoThrow(try SourceSpec(counts: .exact(families: 0, isolates: 1)))
        XCTAssertNoThrow(try SourceSpec(counts: .exact(families: 256, isolates: 0)))
        XCTAssertThrowsError(try SourceSpec(counts: .exact(families: 0, isolates: 0)))
        XCTAssertThrowsError(try SourceSpec(counts: .exact(families: .max, isolates: .max)))
        XCTAssertThrowsError(try SourceSpec(counts: .automatic(breadth: 101)))
        XCTAssertThrowsError(try SourceSpec(name: " \n"))
        XCTAssertThrowsError(try SourceID(rawValue: "a/b"))
        XCTAssertThrowsError(try JSONDecoder().decode(SourceSpec.self, from: Data(#"{"name":" "}"#.utf8)))
    }

    func testMaximumSourceTableFits() throws {
        let label = String(repeating: "x", count: GenerationLimits.labelBytes)
        let sources = try (1...GenerationLimits.sources).map { ordinal in
            let id = try SourceID(rawValue: "source-\(ordinal)")
            let roots = try (1...GenerationLimits.lineagesPerSource).map { number in
                try Lineage(
                    hasManualEdits: false, id: LineageID(rawValue: "\(ordinal)-\(number)"),
                    isProtected: false, kind: .family, label: label, origin: .generated,
                    slot: UInt64(number), source: id
                )
            }
            return try SourceSnapshot(
                creationOrdinal: UInt64(ordinal), id: id, lineages: roots,
                specification: SourceSpec(name: label, counts: .exact(families: roots.count, isolates: 0)), variant: 0
            )
        }
        let bytes = try JSONEncoder().encode(sources)
        XCTAssertLessThan(bytes.count, GenerationLimits.payloadBytes)
        XCTAssertEqual(try JSONDecoder().decode([SourceSnapshot].self, from: bytes), sources)
    }
}
