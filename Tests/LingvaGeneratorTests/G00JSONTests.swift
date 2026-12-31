import Foundation
import LingvaGenerator
import XCTest

final class G00JSONTests: XCTestCase {
    func testCheckedCountsAndOptionalDefaults() throws {
        let data = Data(#"[{},{"name":"Elves","counts":{"exact":{"families":0,"isolates":1}}}]"#.utf8)
        let sources = try GeneratorJSON.decode([SourceSpec].self, from: data)
        XCTAssertEqual(sources, [try SourceSpec(), try SourceSpec(name: "Elves", counts: .exact(families: 0, isolates: 1))])
        assertInvalid(#"[{"name":null}]"#, path: ["0", "name"], code: "nullValue")
        assertInvalid(#"[{},{"counts":{"automatic":{"breadth":10,"unused":1}}}]"#,
                      path: ["1", "counts", "automatic", "unused"], code: "unknownKey")
        assertInvalid(#"[{"unused":[] }]"#, path: ["0", "unused"], code: "unknownKey")
        assertInvalid(#"[{"name":3}]"#, path: ["0", "name"], code: "invalidJSON")
        assertInvalid(#"[{"counts":{"exact":{"families":3}}}]"#,
                      path: ["0", "counts", "exact", "isolates"], code: "invalidJSON")
    }

    func testDepthAndByteLimitsAreInclusive() throws {
        let limit = GenerationLimits.jsonDepth
        let valid = String(repeating: "[", count: limit) + "0" + String(repeating: "]", count: limit)
        try GeneratorJSON.validate(Data(valid.utf8))
        assertInvalid("[" + valid + "]", path: Array(repeating: "0", count: limit), code: "depthLimit")
        var data = Data(repeating: 32, count: GenerationLimits.payloadBytes - 1)
        data.append(48)
        try GeneratorJSON.validate(data)
        data.append(32)
        XCTAssertThrowsError(try GeneratorJSON.validate(data)) { error in
            XCTAssertEqual((error as? GenerationError)?.code, "payloadLimit")
        }
    }

    func testDuplicateDecodedKeysInOneScope() throws {
        try GeneratorJSON.validate(Data(#"[{"a":1},{"a":2},{"a":{"a":3}}]"#.utf8))
        assertInvalid(#"[{},{"name":"first","\u006eame":"second"}]"#, path: ["1", "name"], code: "duplicateKey")
        assertInvalid(#"{"é":true,"e\u0301":false}"#, path: ["é"], code: "duplicateKey")
        assertInvalid(#"{"😀":[],"\ud83d\ude00":[]}"#, path: ["😀"], code: "duplicateKey")
    }

    func testIntegersAreCheckedBeforeRounding() throws {
        XCTAssertEqual(try GeneratorJSON.decode(UInt64.self, from: Data(String(UInt64.max).utf8)), .max)
        XCTAssertEqual(try GeneratorJSON.decode(Int64.self, from: Data(String(Int64.min).utf8)), .min)
        try ["1.0", "1e0", "1E+0", "2.99999999999999999999999", "18446744073709551616", "-9223372036854775809"].forEach {
            assertInvalid("[{}, {\"n\":\($0)}]", path: ["1", "n"], code: "invalidInteger")
            try GeneratorJSON.validate(Data("\"\($0)\"".utf8))
        }
        XCTAssertThrowsError(try GeneratorJSON.decode(UInt64.self, from: Data("-1".utf8)))
    }

    func testStringsAndSyntax() throws {
        let valid = Data(#" [ "a\\b\"c", "\u0000", "\uD83C\uDF0E", true, false, null, -1, 0 ] "#.utf8)
        try GeneratorJSON.validate(valid.dropFirst())
        XCTAssertThrowsError(try GeneratorJSON.validate(Data([34, 192, 175, 34])))
        try ["", "false true", "tru", "00", "01", "+1", "--1", "-", "[1,]", "[,0]", "[null null]", "{\"a\":2,}",
         "{\"a\":}", "{\"a\" 1}", #""\uD800""#, #""\uDC00""#, #""\a""#, "\"\n\"", "\"abc\\"].forEach { text in
            XCTAssertThrowsError(try GeneratorJSON.validate(Data(text.utf8)), text)
        }
    }

    private func assertInvalid(_ text: String, path: [String], code: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try GeneratorJSON.decode([SourceSpec].self, from: Data(text.utf8)), file: file, line: line) { error in
            XCTAssertEqual((error as? GenerationError)?.path, path, text, file: file, line: line)
            XCTAssertEqual((error as? GenerationError)?.code, code, text, file: file, line: line)
        }
    }
}
