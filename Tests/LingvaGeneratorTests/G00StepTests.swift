import LingvaGenerator
import XCTest

final class G00StepTests: XCTestCase {
    func testAllSourcesAndSelectedSource() throws {
        let elves = try SourceID(rawValue: "elves")
        try check("{}", .families(), .current)
        try check(#"{"variant":"1"}"#, .families(), .alternative(1))
        try check(#"{"sourceID":"elves"}"#, .families(for: elves), .current)
        try check(
            #"{"sourceID":"elves","counts":{"automatic":{"breadth":50}}}"#,
            .families(for: elves, counts: .automatic(breadth: 50)), .current
        )
        try check(
            #"{"sourceID":"elves","variant":"18446744073709551615","counts":{"exact":{"families":0,"isolates":1}}}"#,
            .families(for: elves, counts: .exact(families: 0, isolates: 1)), .alternative(.max)
        )
    }

    func testCountsAreCheckedAtSwiftAndDecodingBoundaries() throws {
        let source = try SourceID(rawValue: "s")
        let valid = try GenerationRequest(sourceID: source, counts: .automatic(breadth: 100))
        XCTAssertEqual(valid, .families(for: source, counts: .automatic(breadth: 100)))
        XCTAssertThrowsError(try GenerationRequest(sourceID: nil, counts: .automatic(breadth: 0)))
        try [
            RootCounts.automatic(breadth: -1), .automatic(breadth: 101),
            .exact(families: 0, isolates: 0), .exact(families: .max, isolates: .max)
        ].forEach { counts in
            let request = GenerationRequest.families(for: source, counts: counts)
            XCTAssertThrowsError(try request.validate())
            let data = try JSONEncoder().encode(request)
            XCTAssertThrowsError(try JSONDecoder().decode(GenerationRequest.self, from: data))
        }
        XCTAssertThrowsError(try Variation.alternative(0).validate())
    }

    func testInputFieldPaths() throws {
        let step = try GenerationStep(path: "1")
        let invalid: [(String, [String])] = [
            (#"{"sourceID":""}"#, ["sourceID"]),
            (#"{"counts":{"automatic":{"breadth":10}}}"#, ["sourceID"]),
            (#"{"sourceID":"s","counts":{"automatic":{"breadth":101}}}"#, ["counts", "automatic", "breadth"]),
            (#"{"sourceID":"s","counts":{"exact":{"families":0,"isolates":0}}}"#, ["counts", "exact"])
        ]
        try invalid.forEach { input, path in
            XCTAssertThrowsError(try StepOperation(step: step, input: Data(input.utf8))) { error in
                XCTAssertEqual((error as? GenerationError)?.path, path, input)
            }
        }
    }

    func testMalformedAndAmbiguousRequestRejections() throws {
        let step = try GenerationStep(path: "1")
        try [
            #"{"variant":"0"}"#, #"{"variant":"+1"}"#, #"{"variant":"-1"}"#,
            #"{"variant":" 1"}"#, #"{"variant":""}"#, #"{"variant":"18446744073709551616"}"#,
            #"{"variant":1}"#, #"{"variant":null}"#, #"{"variant":"1","variant":"2"}"#,
            #"{"sourceID":"s","sourceId":"s"}"#, #"{"unknown":true}"#,
            #"{"sourceID":"s","counts":{"automatic":{"breadth":50,"other":2}}}"#,
            #"{"sourceID":"s","counts":{"automatic":{"breadth":1.5}}}"#,
            #"{"sourceID":"s","counts":{"automatic":{"breadth":1},"exact":{"families":1,"isolates":1}}}"#
        ].forEach { input in
            XCTAssertThrowsError(try StepOperation(step: step, input: Data(input.utf8)), input)
        }
    }

    private func check(_ input: String, _ expected: GenerationRequest, _ variation: Variation) throws {
        let step = try GenerationStep(path: "1")
        switch try StepOperation(step: step, input: Data(input.utf8)) {
        case .run(let actual, let selected):
            XCTAssertEqual(actual, expected)
            XCTAssertEqual(selected, variation)
        case .save:
            XCTFail("Step 1 must produce a run request.")
        }
    }
}
