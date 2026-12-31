import GeneratorFixtures
import LingvaGenerator
import XCTest

final class G00CatalogueTests: XCTestCase {
    func testCatalogueAndInputs() throws {
        XCTAssertEqual(try GenerationStep(path: "1").id, "taxonomy.families")
        XCTAssertEqual(try FamilyExamples.sources().map(\.name), ["Humans", "Elves", nil])
        try [("6.1.10", "futureStep"), ("6.1.6", "deferredStep"), ("6.1.0", "unknownStep")].forEach { path, code in
            XCTAssertThrowsError(try GenerationStep(path: path)) {
                XCTAssertEqual(($0 as? GenerationError)?.code, code)
            }
        }
    }
}
