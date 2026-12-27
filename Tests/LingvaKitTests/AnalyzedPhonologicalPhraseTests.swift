@testable import LingvaKit
import XCTest

final class AnalyzedPhonologicalPhraseTests: XCTestCase {
    func testChintangHostCanChangeIndependentlyOfGrammaticalMembershipAndSurfaceOrder() throws {
        // Bickel et al. (2007), §6.1, examples (50a–b) and (50′a–b).
        // Segment IDs here index the cited regions without asserting a phonetic transcription.
        let kha = try form("kha", [Syllable(nucleus: ["a"], onset: ["kh"], stress: .unannotated)])
        let u = try form("u", [Syllable(nucleus: ["u"], stress: .unannotated)])
        let ya = try form("ya", [Syllable(nucleus: ["a"], onset: ["y"], stress: .unannotated)])
        let cepte = try form("cepte", [
            Syllable(coda: ["p"], nucleus: ["e"], onset: ["c"], stress: .unannotated),
            Syllable(nucleus: ["e"], onset: ["t"], stress: .unannotated)
        ])
        let first = try analyze([kha, u, ya, cepte], morphemes: [
            occurrence("kha", host: 1, spans: [.init(wordIndex: 0, segments: 0..<2)]),
            occurrence("u", host: 2, spans: [.init(wordIndex: 1, segments: 0..<1)]),
            occurrence("stem", spans: [.init(wordIndex: 2, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)]),
            occurrence("e", spans: [.init(wordIndex: 3, segments: 4..<5)])
        ])
        let second = try analyze([ya, kha, u, cepte], morphemes: [
            occurrence("stem", spans: [.init(wordIndex: 0, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)]),
            occurrence("kha", host: 2, spans: [.init(wordIndex: 1, segments: 0..<2)]),
            occurrence("u", host: 3, spans: [.init(wordIndex: 2, segments: 0..<1)]),
            occurrence("e", spans: [.init(wordIndex: 3, segments: 4..<5)])
        ])

        let vocabulary = ["a", "e", "u"].map(PhonemeFixture.vowel(id:)) + ["c", "kh", "p", "t", "y"].map(PhonemeFixture.consonant(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: vocabulary.map { ($0.id, $0) }))
        let language = try Language(id: "ctn", name: "Chintang",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: [kha, u, ya, cepte].map { ($0.id, $0) }),
                                    phonology: phonology)
        let firstTrace = try language.trace(analyzedPhrase: first).analysis
        let secondTrace = try language.trace(analyzedPhrase: second).analysis
        XCTAssertEqual(firstTrace.morphemes.map(\.morphemeID), ["kha", "u", "stem", "e"])
        XCTAssertEqual(secondTrace.morphemes.map(\.morphemeID), ["stem", "kha", "u", "e"])
        XCTAssertEqual(firstTrace.morphemes.map(\.prosodicHost), [1, 2, nil, nil])
        XCTAssertEqual(secondTrace.morphemes.map(\.prosodicHost), [nil, 2, 3, nil])
        XCTAssertEqual(firstTrace.morphemes.compactMap { $0.prosodicHost.map { firstTrace.phrase.forms[$0] } }, ["u", "ya"])
        XCTAssertEqual(secondTrace.morphemes.compactMap { $0.prosodicHost.map { secondTrace.phrase.forms[$0] } }, ["u", "cepte"])
        XCTAssertEqual(firstTrace.morphemes[2].spans, [.init(wordIndex: 2, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)])
        XCTAssertEqual(secondTrace.morphemes[0].spans, [.init(wordIndex: 0, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)])
        XCTAssertEqual(Set((firstTrace.morphemes + secondTrace.morphemes).map(\.grammaticalWordID)), ["verb"])
        XCTAssertEqual(try first.segmentOwners(in: [kha, u, ya, cepte]), [[0, 0], [1], [2, 2], [2, 2, 2, 2, 3]])
        XCTAssertEqual(try second.segmentOwners(in: [ya, kha, u, cepte]), [[0, 0], [1, 1], [2], [0, 0, 0, 0, 3]])
    }

    func testOverlayRejectsInvalidHostEmptySpanAndUnsortedOccurrences() throws {
        let token = try form("form", [Syllable(nucleus: ["a", "i"], stress: .unannotated)])
        let first = occurrence("first", host: 0, spans: [.init(wordIndex: 0, segments: 0..<1)])
        let second = occurrence("second", host: 0, spans: [.init(wordIndex: 0, segments: 1..<2)])
        let cases: [([AnalyzedPhonologicalPhrase.MorphemeOccurrence], [String])] = [
            ([occurrence("first", host: 1, spans: first.spans)], ["morphemes", "0", "prosodicHost"]),
            ([occurrence("first", host: 0, spans: [.init(wordIndex: 0, segments: 0..<0)])], ["morphemes", "0", "spans", "0", "segments"]),
            ([second, first], ["morphemes", "1", "spans", "0"]),
            ([occurrence("backwards", host: 0, spans: second.spans + first.spans)], ["morphemes", "0", "spans", "1"])
        ]
        try cases.forEach { morphemes, path in
            XCTAssertThrowsError(try analyze([token], morphemes: morphemes)) { error in
                XCTAssertEqual((error as? AnalyzedPhonologicalPhrase.ValidationError)?.path, path)
            }
        }
    }

    func testRepeatedFormAndMorphemeIDsKeepDistinctOwners() throws {
        let token = try form("same-form", [Syllable(nucleus: ["a"], stress: .unannotated)])
        let morphemes = [
            occurrence("same-morpheme", host: 0, spans: [.init(wordIndex: 0, segments: 0..<1)]),
            occurrence("same-morpheme", host: 1, spans: [.init(wordIndex: 1, segments: 0..<1)])
        ]
        let analyzed = try analyze([token, token], morphemes: morphemes)
        XCTAssertEqual(try analyzed.segmentOwners(in: [token, token]), [[0], [1]])
    }

    func testResolvedWordsRequireTotalNonoverlappingCoverage() throws {
        let token = try form("form", [Syllable(coda: ["t"], nucleus: ["a"], onset: ["p"], stress: .unannotated)])
        let cases: [([AnalyzedPhonologicalPhrase.MorphemeOccurrence], [String])] = [
            ([occurrence("overrun", host: 0, spans: [.init(wordIndex: 0, segments: 0..<4)])], ["morphemes", "0", "spans", "0", "segments"]),
            ([
                occurrence("first", host: 0, spans: [.init(wordIndex: 0, segments: 0..<2)]),
                occurrence("overlap", host: 0, spans: [.init(wordIndex: 0, segments: 1..<3)])
            ], ["morphemes", "1", "spans", "0", "segments"]),
            ([occurrence("partial", host: 0, spans: [.init(wordIndex: 0, segments: 0..<2)])], ["forms", "0", "segments", "2"])
        ]
        try cases.forEach { morphemes, path in
            let analyzed = try analyze([token], morphemes: morphemes)
            XCTAssertThrowsError(try analyzed.segmentOwners(in: [token])) { error in
                XCTAssertEqual((error as? AnalyzedPhonologicalPhrase.ValidationError)?.path, path)
            }
        }
    }
}

private extension AnalyzedPhonologicalPhraseTests {
    func analyze(_ forms: [PhonologicalForm], morphemes: [AnalyzedPhonologicalPhrase.MorphemeOccurrence]) throws -> AnalyzedPhonologicalPhrase {
        let phrase = try PhonologicalPhrase(id: "test", forms: forms.map(\.id), boundaries: Array(repeating: .word, count: forms.count - 1))
        return try AnalyzedPhonologicalPhrase(phrase: phrase, morphemes: morphemes)
    }

    func form(_ id: String, _ syllables: PhonologicalWord) throws -> PhonologicalForm {
        try PhonologicalForm(id: id, syllables: syllables)
    }

    func occurrence(
        _ morphemeID: String, host: Int? = nil, spans: [AnalyzedPhonologicalPhrase.Span]
    ) -> AnalyzedPhonologicalPhrase.MorphemeOccurrence {
        .init(grammaticalWordID: "verb", morphemeID: morphemeID, prosodicHost: host, spans: spans)
    }
}
