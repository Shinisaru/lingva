import Foundation
import LingvaKit
import XCTest

final class PhoneTests: XCTestCase {
    func testInvalidAuthoredTranscriptionsIdentifyThePhoneIDField() throws {
        let invalid: [(String, Phone.ValidationError)] = [
            ("", .emptyTranscription), ("[p]", .transcriptionDelimiter), ("/p/", .transcriptionDelimiter),
            ("p]", .transcriptionDelimiter), ("a b", .whitespace), ("\n", .whitespace)
        ]
        try invalid.forEach { transcription, error in
            XCTAssertThrowsError(try Phone(validating: transcription)) {
                XCTAssertEqual($0 as? Phone.ValidationError, error)
            }
            let data = try JSONEncoder().encode(["id": transcription])
            XCTAssertThrowsError(try JSONDecoder().decode(Phone.self, from: data)) {
                switch $0 {
                case let DecodingError.dataCorrupted(context):
                    XCTAssertEqual(context.codingPath.map(\.stringValue), ["id"])
                    XCTAssertEqual(context.debugDescription, error.localizedDescription)
                default: XCTFail("Expected a transcription error, got \($0)")
                }
            }
        }
    }

    func testMultiScalarPhonesPreserveTheirAuthoredTranscription() throws {
        try ["pʰ", "k͡p", "n̩", "ã", "ǀ"].forEach { transcription in
            let phone = try Phone(validating: transcription)
            let decoded = try JSONDecoder().decode(Phone.self, from: JSONEncoder().encode(phone))
            XCTAssertEqual(Array(decoded.id.unicodeScalars), Array(transcription.unicodeScalars))
            XCTAssertEqual(phone, Phone(transcription))
        }
    }
}
