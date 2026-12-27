import LingvaKit
import XCTest

final class ScopedPhrasePhoneTests: XCTestCase {
    func testJunKoreanTensingDistinguishesAccentualAndIntonationalPhrasing() throws {
        // Jun (1998), figure 5 and example (15). A hard break is a separate negative control.
        let left = try PhonologicalForm(id: "tolmijək", syllables: [
            syllable("o", onset: ["t"], coda: ["l"]), syllable("i", onset: ["m"]), syllable("ə", onset: ["j"], coda: ["k"])
        ])
        let right = try PhonologicalForm(id: "pəliranik’a", syllables: [
            syllable("ə", onset: ["p"]), syllable("i", onset: ["l"]), syllable("a", onset: ["ɾ"]),
            syllable("i", onset: ["n"]), syllable("a", onset: ["k͈"])
        ])
        let rule = PhrasePhonology.ScopedSegmentRule(level: "AP", target: Phone("p"), preceding: Phone("k"), output: Phone("p͈"))
        let language = try variety([left, right], phrasePhonology: PhrasePhonology(scopedSegmentRules: [rule]))

        let cases: [([PhonologicalPhrase.ProsodicTier], PhonologicalPhrase.Boundary, PhoneRealization)] = [
            ([.init(id: "AP", breaks: []), .init(id: "IP", breaks: [])], .word, .realized(Phone("p͈"))),
            ([.init(id: "AP", breaks: [1]), .init(id: "IP", breaks: [])], .word, .realized(Phone("p"))),
            ([.init(id: "IP", breaks: [])], .word, .undetermined),
            ([.init(id: "AP", breaks: []), .init(id: "IP", breaks: [])], .prosodicBreak, .realized(Phone("p")))
        ]

        try cases.forEach { tiers, boundary, expected in
            let reading = try PhonologicalPhrase(id: "reading", forms: [left.id, right.id], boundaries: [boundary], phrasing: tiers)
            let trace = try language.trace(phrase: reading)
            XCTAssertEqual(trace.syllables[1][0].onset, [expected])
            XCTAssertEqual(trace.wordTraces[1].syllables[0].onset, [.realized(Phone("p"))])
            XCTAssertEqual(try language.realize(phrase: reading), trace.syllables)
        }
    }

    func testManyOmittedLevelsPreserveAnInvariantPhoneAndRecognizeAnOptionalWrite() throws {
        let left = try PhonologicalForm(id: "left", syllables: [syllable("a", coda: ["k"])])
        let right = try PhonologicalForm(id: "right", syllables: [syllable("a", onset: ["p"])])
        let reading = try PhonologicalPhrase(id: "test", forms: [left.id, right.id], boundaries: [.word])
        let identities = (0..<64).map {
            PhrasePhonology.ScopedSegmentRule(level: "omitted-\($0)", target: Phone("p"), preceding: Phone("k"), output: Phone("p"))
        }
        let stable = try variety([left, right], phrasePhonology: PhrasePhonology(scopedSegmentRules: identities))
        XCTAssertEqual(try stable.realize(phrase: reading)[1][0].onset, [.realized(Phone("p"))])
        let optional = PhrasePhonology.ScopedSegmentRule(level: "optional", target: Phone("p"), preceding: Phone("k"), output: Phone("p͈"))
        let variable = try variety([left, right], phrasePhonology: PhrasePhonology(scopedSegmentRules: identities + [optional]))
        XCTAssertEqual(try variable.realize(phrase: reading)[1][0].onset, [.undetermined])
    }

    func testOpposingDirectionsReadOneSnapshot() throws {
        let voicing = try PhrasePhonology.VoicingAssimilation(
            pairs: [.init(voiced: Phone("ɡ"), voiceless: Phone("k"))], voicedDonors: [Phone("b")], voicelessDonors: [Phone("p")]
        )
        let progressive = PhrasePhonology.ScopedSegmentRule(level: "AP", target: Phone("p"), preceding: Phone("k"), output: Phone("b"))
        let voiceless = try PhonologicalForm(id: "voiceless", syllables: [syllable("a", coda: ["k"])])
        let voiced = try PhonologicalForm(id: "voiced", syllables: [syllable("a", coda: ["ɡ"])])
        let onset = try PhonologicalForm(id: "onset", syllables: [syllable("a", onset: ["p"])])
        let language = try variety([voiceless, voiced, onset], phrasePhonology: PhrasePhonology(
            scopedSegmentRules: [progressive], voicingAssimilation: voicing
        ))

        let cases = [(voiceless.id, "k", "b"), (voiced.id, "k", "p")]
        try cases.forEach { form, coda, first in
            let reading = try PhonologicalPhrase(id: "test", forms: [form, onset.id], boundaries: [.word],
                                                phrasing: [.init(id: "AP", breaks: [])])
            let result = try language.realize(phrase: reading)
            XCTAssertEqual(result[0][0].coda, [.realized(Phone(coda))])
            XCTAssertEqual(result[1][0].onset, [.realized(Phone(first))])
        }
    }

    func testSameSlotConflictingWritesAreAmbiguousIndependentOfDirection() throws {
        let left = try PhonologicalForm(id: "left", syllables: [syllable("a", coda: ["k"])])
        let singleton = try PhonologicalForm(id: "singleton", syllables: [syllable("p")])
        let right = try PhonologicalForm(id: "right", syllables: [syllable("a", onset: ["d"])])
        let regressive = PhrasePhonology.SegmentRule(target: Phone("p"), following: Phone("d"), output: Phone("b"))
        let progressive = PhrasePhonology.ScopedSegmentRule(level: "AP", target: Phone("p"), preceding: Phone("k"), output: Phone("p͈"))
        let language = try variety([left, singleton, right], phrasePhonology: PhrasePhonology(
            segmentRules: [regressive], scopedSegmentRules: [progressive]
        ))
        let reading = try PhonologicalPhrase(id: "test", forms: [left.id, singleton.id, right.id], boundaries: [.word, .word],
                                            phrasing: [.init(id: "AP", breaks: [])])
        let trace = try language.trace(phrase: reading)
        XCTAssertEqual(trace.wordTraces[1].syllables[0].nucleus, [.realized(Phone("p"))])
        XCTAssertEqual(trace.syllables[1][0].nucleus, [.ambiguous([Phone("b"), Phone("p͈")])])
    }

    func testSameSlotIdentityInAConflictRemainsAnAlternativeWhenTheOtherDirectionIsInactive() throws {
        let left = try PhonologicalForm(id: "left", syllables: [syllable("a", coda: ["k"])])
        let singleton = try PhonologicalForm(id: "singleton", syllables: [syllable("p")])
        let right = try PhonologicalForm(id: "right", syllables: [syllable("a", onset: ["d"])])
        let manualNoOp = PhrasePhonology.SegmentRule(target: Phone("p"), following: Phone("d"), output: Phone("p"))
        let scoped = [
            PhrasePhonology.ScopedSegmentRule(level: "AP", target: Phone("p"), preceding: Phone("k"), output: Phone("p͈")),
            PhrasePhonology.ScopedSegmentRule(level: "IP", target: Phone("p"), preceding: Phone("k"), output: Phone("p"))
        ]
        let language = try variety([left, singleton, right], phrasePhonology: PhrasePhonology(
            segmentRules: [manualNoOp], scopedSegmentRules: scoped
        ))
        let reading = try PhonologicalPhrase(id: "test", forms: [left.id, singleton.id, right.id], boundaries: [.word, .word],
                                            phrasing: [.init(id: "AP", breaks: []), .init(id: "IP", breaks: [])])
        XCTAssertEqual(try language.realize(phrase: reading)[1][0].nucleus, [.ambiguous([Phone("p"), Phone("p͈")])])
    }
}

private extension ScopedPhrasePhoneTests {
    func syllable(_ nucleus: Phoneme.ID, onset: [Phoneme.ID] = [], coda: [Phoneme.ID] = []) throws -> Syllable {
        try Syllable(coda: coda, nucleus: [nucleus], onset: onset, stress: .unstressed)
    }

    func variety(_ forms: [PhonologicalForm], phrasePhonology: PhrasePhonology) throws -> Language {
        let syllables = forms.flatMap(\.syllables)
        let nuclei = Set(syllables.flatMap(\.nucleus))
        let inventory = nuclei.union(syllables.flatMap { $0.onset + $0.coda })
        let phonemes = Dictionary(uniqueKeysWithValues: inventory.map { id in
            (id, nuclei.contains(id) ? PhonemeFixture.vowel(id: id) : PhonemeFixture.consonant(id: id))
        })
        let rules = Dictionary(uniqueKeysWithValues: inventory.map { id in
            (id, Set([AllophonicRule(conditions: [], output: Phone(id))]))
        })
        let phonology = try Phonology(phonemeRules: rules, phonemes: phonemes, phrasePhonology: phrasePhonology)
        return try Language(id: "scope", name: "Scoped phrase tests", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }
}
