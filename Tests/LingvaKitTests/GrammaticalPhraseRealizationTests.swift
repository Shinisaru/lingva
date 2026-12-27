import LingvaKit
import XCTest

final class GrammaticalPhraseRealizationTests: XCTestCase {
    func testConflictingRulesReportBothChoicesAndLexicalExceptionWins() throws {
        let agreeing = GrammaticalPhoneRule(id: "also-soft", output: Phone("ɡ"), precedingMorphemeID: "his", target: .feature(.isConsonant))
        let conflict = GrammaticalPhoneRule(id: "conflict", output: Phone("x"), precedingMorphemeID: "his", target: .feature(.isConsonant))
        let reading = try analyzed(["ei", "cath"], identities: ["his", "cat"], lengths: [1, 3])
        let same = try language(rules: mutation + [agreeing])
        let sameTrace = try same.trace(analyzedPhrase: reading)
        XCTAssertEqual(sameTrace.phraseTrace.syllables[1][0].onset, [.realized(Phone("ɡ"))])
        XCTAssertEqual(sameTrace.applications.map(\.ruleID), ["soft", "also-soft"])

        let different = try language(rules: mutation + [conflict])
        let differentTrace = try different.trace(analyzedPhrase: reading)
        XCTAssertEqual(differentTrace.phraseTrace.syllables[1][0].onset, [.ambiguous([Phone("x"), Phone("ɡ")])])
        XCTAssertEqual(differentTrace.applications.map(\.ruleID), ["soft", "conflict"])

        let overridden = try language(rules: mutation + [conflict], lexicalOverride: Phone("kʰ"))
        let overrideTrace = try overridden.trace(analyzedPhrase: reading)
        XCTAssertEqual(overrideTrace.phraseTrace.syllables[1][0].onset, [.realized(Phone("kʰ"))])
        XCTAssertTrue(overrideTrace.applications.isEmpty)
    }

    func testExistingPhraseMethodReferencesKeepTheirInferredTypes() throws {
        let variety = try language(rules: mutation)
        let plain = try PhonologicalPhrase(id: "citation", forms: ["cath"], boundaries: [])
        let realize = variety.realize(phrase:openRight:)
        let trace = variety.trace(phrase:openRight:)
        XCTAssertEqual(try realize(plain, false), try trace(plain, false).syllables)
    }

    func testGrammaticalOutputIsAvailableToPhraseRulesAndRepeatsUseOccurrenceIndices() throws {
        let assimilation = PhrasePhonology.SegmentRule(target: Phone("i"), following: Phone("ɡ"), output: Phone("ĩ"))
        let variety = try language(rules: mutation, phrasePhonology: PhrasePhonology(segmentRules: [assimilation]))
        let reading = try analyzed(["ei", "cath", "ei", "cath"], identities: ["his", "cat", "her", "cat"], lengths: [1, 3, 1, 3])
        let result = try variety.trace(analyzedPhrase: reading)
        XCTAssertEqual(result.phraseTrace.syllables[0][0].nucleus, [.realized(Phone("ĩ"))])
        XCTAssertEqual(result.phraseTrace.syllables[2][0].nucleus, [.realized(Phone("i"))])
        XCTAssertEqual(result.phraseTrace.wordTraces[0].syllables[0].nucleus, [.realized(Phone("i"))])
        XCTAssertEqual(result.applications.map(\.targetOccurrence), [1, 3])
        XCTAssertEqual(result.applications.map(\.triggerOccurrence), [0, 2])
    }

    func testGrammaticalOutputSurvivesOnlyThroughCopiedInput() throws {
        let copy = SequenceRule.Output(material: .input(0), placement: .input(0), moras: .inherit(0))
        let replacement = SequenceRule.Output(material: .phone(Phone("p"), sources: [0]), placement: .input(0), moras: .inherit(0))
        let reading = try analyzed(["ei", "cath"], identities: ["his", "cat"], lengths: [1, 3])
        let copies = try SequenceRule(id: "copies", pattern: [.id("k")], atStart: true, output: [replacement, copy, copy])
        let mixed = try language(rules: mutation, sequenceRules: [copies]).trace(analyzedPhrase: reading)
        XCTAssertEqual(mixed.phraseTrace.syllables[1][0].onset, [.realized(Phone("p")), .realized(Phone("ɡ")), .realized(Phone("ɡ"))])
        XCTAssertEqual(mixed.phraseTrace.wordTraces[1].alignment.inputOutputs[0], [0, 1, 2])
        XCTAssertEqual(mixed.applications.first?.targetOutputs, [.init(wordIndex: 1, segmentIndex: 1), .init(wordIndex: 1, segmentIndex: 2)])

        let deletion = try SequenceRule(id: "delete", pattern: [.id("k")], atStart: true, output: [])
        let erased = try language(rules: mutation, sequenceRules: [deletion]).trace(analyzedPhrase: reading)
        XCTAssertTrue(erased.phraseTrace.syllables[1][0].onset.isEmpty)
        XCTAssertTrue(erased.applications.isEmpty)
    }

    func testGrammaticalTranscriptionKeepsFeatureStageEvidence() throws {
        let change = AllophonicRule.FeatureChange(conditions: [], operation: .set(.quantity(.long)))
        let profile = try SurfaceProfile(rules: [change])
        let variety = try language(rules: mutation, surfaceProfiles: ["k": profile])
        let reading = try analyzed(["ei", "cath"], identities: ["his", "cat"], lengths: [1, 3])
        let result = try variety.trace(analyzedPhrase: reading)
        XCTAssertEqual(result.phraseTrace.syllables[1][0].onset, [.realized(Phone("ɡ"))])
        XCTAssertEqual(result.phraseTrace.wordTraces[1].guaranteedChanges,
                       [.init(rule: change, targetIndex: 0, triggerIndex: nil, donorIndex: nil)])
        XCTAssertEqual(result.applications.map(\.ruleID), ["soft"])
    }

    func testMatcherUsesAdjacentMorphemesAndStopsAtABreak() throws {
        let variety = try language(rules: mutation)
        let intervening = try analyzed(["ei", "i", "cath"], identities: ["his", "unrelated", "cat"], lengths: [1, 1, 3])
        let acrossBreak = try analyzed(["ei", "cath"], identities: ["his", "cat"], lengths: [1, 3], boundaries: [.prosodicBreak])
        XCTAssertEqual(try variety.realize(analyzedPhrase: intervening)[2][0].onset, [.realized(Phone("k"))])
        XCTAssertEqual(try variety.realize(analyzedPhrase: acrossBreak)[1][0].onset, [.realized(Phone("k"))])
    }

    func testRepeatedMatchesUseTheirOwnAddressesAcrossAProsodicBreak() throws {
        let variety = try language(rules: mutation)
        let reading = try analyzed(["ei", "cath", "ei", "cath", "ei", "cath"],
                                   identities: ["his", "cat", "his", "cat", "his", "cat"], lengths: [1, 3, 1, 3, 1, 3],
                                   boundaries: [.word, .word, .prosodicBreak, .word, .word])
        let result = try variety.trace(analyzedPhrase: reading)
        XCTAssertEqual(result.phraseTrace.syllables[3][0].onset, [.realized(Phone("k"))])
        XCTAssertEqual(result.applications, [0, 4].map { source in
            .init(ruleID: "soft", targetInput: .init(wordIndex: source + 1, segmentIndex: 0),
                  targetOutputs: [.init(wordIndex: source + 1, segmentIndex: 0)], targetOccurrence: source + 1,
                  triggerInput: .init(wordIndex: source, segmentIndex: 0), triggerOccurrence: source)
        })
    }

    func testWelshCliticAndNounCanShareAnInputWord() throws {
        let variety = try language(rules: mutation)
        let phrase = try PhonologicalPhrase(id: "grouped", forms: ["ei+cath"], boundaries: [])
        let reading = try AnalyzedPhonologicalPhrase(phrase: phrase, morphemes: [
            .init(grammaticalWordID: "possessor", morphemeID: "her", prosodicHost: 0, spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(grammaticalWordID: "noun", morphemeID: "cat", prosodicHost: 0, spans: [.init(wordIndex: 0, segments: 1..<4)])
        ])
        let result = try variety.trace(analyzedPhrase: reading)
        XCTAssertEqual(result.phraseTrace.syllables[0][1].onset, [.realized(Phone("x"))])
        XCTAssertEqual(result.applications.first?.targetInput, .init(wordIndex: 0, segmentIndex: 1))
        XCTAssertEqual(result.applications.first?.triggerInput, .init(wordIndex: 0, segmentIndex: 0))
    }

    func testWelshHomophonesSelectDifferentMutationWithCitationAndUnaffectedControl() throws {
        let variety = try language(rules: mutation)
        let masculine = try analyzed(["ei", "cath"], identities: ["his", "cat"], lengths: [1, 3])
        let feminine = try analyzed(["ei", "cath"], identities: ["her", "cat"], lengths: [1, 3])
        let unaffected = try analyzed(["ei", "beic"], identities: ["her", "bike"], lengths: [1, 3])
        let masculineTrace = try variety.trace(analyzedPhrase: masculine)
        let feminineTrace = try variety.trace(analyzedPhrase: feminine)
        XCTAssertEqual(masculineTrace.phraseTrace.syllables[1][0].onset, [.realized(Phone("ɡ"))])
        XCTAssertEqual(feminineTrace.phraseTrace.syllables[1][0].onset, [.realized(Phone("x"))])
        XCTAssertEqual(try variety.realize(analyzedPhrase: feminine), feminineTrace.phraseTrace.syllables)
        XCTAssertEqual(feminineTrace.applications, [
            .init(ruleID: "aspirate", targetInput: .init(wordIndex: 1, segmentIndex: 0),
                  targetOutputs: [.init(wordIndex: 1, segmentIndex: 0)], targetOccurrence: 1,
                  triggerInput: .init(wordIndex: 0, segmentIndex: 0), triggerOccurrence: 0)
        ])
        let unaffectedTrace = try variety.trace(analyzedPhrase: unaffected)
        XCTAssertEqual(unaffectedTrace.phraseTrace.syllables[1][0].onset, [.realized(Phone("b"))])
        XCTAssertEqual(unaffectedTrace.phraseTrace.syllables[1][0].coda, [.realized(Phone("k"))])
        XCTAssertTrue(unaffectedTrace.applications.isEmpty)
        XCTAssertEqual(try variety.realize(phrase: masculine.phrase)[1][0].onset, [.realized(Phone("k"))])
        XCTAssertEqual(try variety.realize(formID: "cath")[0].onset, [.realized(Phone("k"))])
    }
}

private extension GrammaticalPhraseRealizationTests {
    var mutation: [GrammaticalPhoneRule] {
        [
            .init(id: "soft", output: Phone("ɡ"), precedingMorphemeID: "his", target: .id("k")),
            .init(id: "aspirate", output: Phone("x"), precedingMorphemeID: "her", target: .id("k"))
        ]
    }

    func analyzed(
        _ forms: [String], identities: [String], lengths: [Int], boundaries: [PhonologicalPhrase.Boundary]? = nil
    ) throws -> AnalyzedPhonologicalPhrase {
        let phrase = try PhonologicalPhrase(id: "reading", forms: forms,
                                            boundaries: boundaries ?? Array(repeating: .word, count: forms.count - 1))
        return try AnalyzedPhonologicalPhrase(phrase: phrase, morphemes: identities.enumerated().map { word, id in
            .init(grammaticalWordID: "word-\(word)", morphemeID: id, prosodicHost: word,
                  spans: [.init(wordIndex: word, segments: 0..<lengths[word])])
        })
    }

    func language(
        rules: [GrammaticalPhoneRule], phrasePhonology: PhrasePhonology? = nil, lexicalOverride: Phone? = nil,
        sequenceRules: [SequenceRule] = [], surfaceProfiles: [Phoneme.ID: SurfaceProfile] = [:]
    ) throws -> Language {
        // The small profile represents the mutation contrast. Split and joined readings
        // exercise different input coordinates without prescribing Welsh clitic grouping.
        let possessive = try Syllable(nucleus: ["i"], stress: .unstressed)
        let cat = try Syllable(coda: ["θ"], nucleus: ["a"], onset: ["k"], stress: .primary)
        let bicycle = try Syllable(coda: ["k"], nucleus: ["ei"], onset: ["b"], stress: .primary)
        let forms = try [
            PhonologicalForm(id: "ei", syllables: [possessive]),
            PhonologicalForm(id: "cath", syllables: [cat], phoneExceptions: lexicalOverride.map { [0: .init(phonemeID: "k", phone: $0)] } ?? [:]),
            PhonologicalForm(id: "beic", syllables: [bicycle]),
            PhonologicalForm(id: "i", syllables: [possessive]),
            PhonologicalForm(id: "ei+cath", syllables: [possessive, cat])
        ]
        let phonemes = ["i", "a", "ei"].map(PhonemeFixture.vowel(id:)) + ["k", "θ", "b"].map(PhonemeFixture.consonant(id:))
        let fixedIDs = ["i", "a", "ei", "k", "θ", "b"].filter { surfaceProfiles[$0] == nil }
        let phones = Dictionary(uniqueKeysWithValues: fixedIDs.map { id in
            (id, Set([AllophonicRule(conditions: [], output: Phone(id))]))
        })
        let system = try Phonology(phonemeRules: phones, phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }),
                                   surfaceProfiles: surfaceProfiles, sequenceRules: sequenceRules, phrasePhonology: phrasePhonology,
                                   grammaticalRules: rules)
        return try Language(id: "cy", name: "Welsh mutation fixture", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: system)
    }
}
