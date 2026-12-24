import XCTest
import LingvaKit

final class LingvaKitTests: XCTestCase {
    func testPhonemeEqualityUsesID() {
        let consonant = PhonemeFixture.consonant(id: "first")
        let vowel = PhonemeFixture.vowel(id: "first")
        XCTAssertEqual(consonant, vowel)
        XCTAssertEqual(Set([consonant, vowel]).count, 1)
        XCTAssertNotEqual(consonant, PhonemeFixture.consonant(id: "second"))
    }
}
