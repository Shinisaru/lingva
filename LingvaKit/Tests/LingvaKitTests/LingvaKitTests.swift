import XCTest
import LingvaKit

final class LingvaKitTests: XCTestCase {
    func testPhonemeEqualityUsesID() {
        XCTAssertEqual(Phoneme(id: "first"), Phoneme(id: "first"))
        XCTAssertNotEqual(Phoneme(id: "first"), Phoneme(id: "second"))
    }

    func testOrthographyRuleInitializerSupportsReverseLookup() {
        let spelling = Orthography.Form("sh")
        let rules = [
            Orthography.Rule(phonemeID: "first", position: .initial, spellings: [spelling]),
            Orthography.Rule(phonemeID: "second", position: .initial, spellings: [spelling]),
            Orthography.Rule(phonemeID: "third", position: .final, spellings: [spelling])
        ]
        let index = Orthography.Index(rules: rules)

        XCTAssertEqual(index.phonemes(for: "sh", position: .initial), ["first", "second"])
        XCTAssertEqual(index.phonemes(for: "sh", position: .final), ["third"])
        XCTAssertEqual(index.phonemes(for: "sh", position: .medial), [])
        XCTAssertEqual(index.phonemes(for: "s", position: .initial), [])
    }
}
