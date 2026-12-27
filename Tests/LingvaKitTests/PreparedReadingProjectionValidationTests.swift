import LingvaKit
import XCTest

final class PreparedReadingProjectionValidationTests: XCTestCase {
    func testProjectionRejectsAnotherVarietysPhonology() throws {
        let grammar = try grammar()
        let reading = try reading(forms: ["tak"], morphemes: [
            occurrence("stem-instance", morpheme: "stem", spans: [.init(wordIndex: 0, segments: 0..<3)])
        ])
        let otherLanguage = try language(id: "other-variety")
        try grammar.validate(reading)

        XCTAssertThrowsError(try grammar.project(reading, in: otherLanguage)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["languageID"])
        }
    }

    func testProjectionRejectsCoincidentStartsAtTheAuthoredIndexes() throws {
        let reading = try reading(forms: ["tak", "a"], morphemes: [
            occurrence("particle-instance", morpheme: "particle", spans: [.init(wordIndex: 1, segments: 0..<1)]),
            occurrence("stem-instance", morpheme: "stem", spans: [.init(wordIndex: 0, segments: 0..<2)]),
            occurrence("tail-instance", morpheme: "tail", spans: [
                .init(wordIndex: 0, segments: 2..<3), .init(wordIndex: 0, segments: 0..<1)
            ])
        ])
        try assertOwnershipFailure(reading, path: ["morphemes", "2", "spans", "1", "segments"], reasonContains: "already has an owner")
    }

    func testProjectionRejectsIncompleteOwnershipWithOrWithoutPhoneRules() throws {
        let reading = try reading(forms: ["tak", "a"], morphemes: [
            occurrence("stem-instance", morpheme: "stem", spans: [.init(wordIndex: 0, segments: 0..<2)]),
            occurrence("particle-instance", morpheme: "particle", spans: [.init(wordIndex: 1, segments: 0..<1)])
        ])
        try assertOwnershipFailure(reading, path: ["forms", "0", "segments", "2"], reasonContains: "no morpheme owner")
    }

    func testProjectionRejectsOutOfBoundsSpansAtTheAuthoredIndexes() throws {
        let reading = try reading(forms: ["tak", "a", "tak"], morphemes: [
            occurrence("particle-instance", morpheme: "particle", spans: [.init(wordIndex: 1, segments: 0..<1)]),
            occurrence("stem-instance", morpheme: "stem", spans: [
                .init(wordIndex: 2, segments: 1..<4), .init(wordIndex: 0, segments: 0..<1)
            ]),
            occurrence("tail-instance", morpheme: "tail", spans: [
                .init(wordIndex: 0, segments: 1..<3), .init(wordIndex: 2, segments: 0..<1)
            ])
        ])
        try assertOwnershipFailure(reading, path: ["morphemes", "1", "spans", "0", "segments"], reasonContains: "extends past")
    }

    func testProjectionRejectsUnknownFormAtItsOccurrence() throws {
        let grammar = try grammar()
        let reading = try reading(forms: ["tak", "missing", "tak"], morphemes: [
            occurrence("stem-instance", morpheme: "stem", spans: [
                .init(wordIndex: 0, segments: 0..<3), .init(wordIndex: 2, segments: 0..<3)
            ]),
            occurrence("particle-instance", morpheme: "particle", spans: [.init(wordIndex: 1, segments: 0..<1)])
        ])
        let language = try language()
        try grammar.validate(reading)

        XCTAssertThrowsError(try grammar.project(reading, in: language)) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(_, path, reason):
                XCTAssertEqual(path, ["forms", "1"])
                XCTAssertTrue(reason.contains("missing"))
            default:
                XCTFail("Expected a located form resolution error, received \(error)")
            }
        }
    }

    func testProjectionRejectsUnusedUnresolvedRuleIdentityWhileStandalonePhonologyStillWorks() throws {
        let grammar = try grammar()
        let reading = try reading(forms: ["tak"], morphemes: [
            occurrence("stem-instance", morpheme: "stem", spans: [.init(wordIndex: 0, segments: 0..<2)]),
            occurrence("tail-instance", morpheme: "tail", spans: [.init(wordIndex: 0, segments: 2..<3)])
        ])
        let orphan = GrammaticalPhoneRule(id: "orphan", output: Phone("x"), precedingMorphemeID: "unknown", target: .id("k"))
        let language = try language(rules: [voicing, orphan])
        try grammar.validate(reading)

        XCTAssertThrowsError(try grammar.project(reading, in: language)) { error in
            let validation = error as? Grammar.ValidationError
            XCTAssertEqual(validation?.path, ["grammaticalRules", "1", "precedingMorphemeID"])
            XCTAssertEqual(validation?.reason.contains("unknown"), true)
        }

        let analysis = try AnalyzedPhonologicalPhrase(phrase: reading.phrase, morphemes: [
            .init(grammaticalWordID: "word", morphemeID: "stem", spans: [.init(wordIndex: 0, segments: 0..<2)]),
            .init(grammaticalWordID: "word", morphemeID: "tail", spans: [.init(wordIndex: 0, segments: 2..<3)])
        ])
        let analyzed = try language.trace(analyzedPhrase: analysis)
        XCTAssertEqual(analyzed.applications.map(\.ruleID), ["voice"])
        XCTAssertEqual(analyzed.phraseTrace.syllables[0][0].coda, [.realized(Phone("ɡ"))])
        let plain = try language.trace(phrase: reading.phrase)
        XCTAssertEqual(plain.syllables[0][0].coda, [.realized(Phone("k"))])
    }
}

private extension PreparedReadingProjectionValidationTests {
    typealias Reading = PreparedGrammaticalReading

    var voicing: GrammaticalPhoneRule {
        .init(id: "voice", output: Phone("ɡ"), precedingMorphemeID: "stem", target: .id("k"))
    }

    func assertOwnershipFailure(
        _ reading: Reading, path: [String], reasonContains: String, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let grammar = try grammar()
        try grammar.validate(reading)
        try [[], [voicing]].forEach { rules in
            let language = try language(rules: rules)
            XCTAssertThrowsError(try grammar.project(reading, in: language), file: file, line: line) { error in
                let validation = error as? AnalyzedPhonologicalPhrase.ValidationError
                XCTAssertEqual(validation?.path, path, file: file, line: line)
                XCTAssertEqual(validation?.reason.contains(reasonContains), true, file: file, line: line)
            }
        }
    }

    func grammar() throws -> Grammar {
        try Grammar(languageID: "test-variety", categories: [:], morphemes: [
            .init(id: "particle"), .init(id: "stem"), .init(id: "tail")
        ])
    }

    func language(id: String = "test-variety", rules: [GrammaticalPhoneRule] = []) throws -> Language {
        let tak = try PhonologicalForm(id: "tak", syllables: [.init(coda: ["k"], nucleus: ["a"], onset: ["t"], stress: .primary)])
        let a = try PhonologicalForm(id: "a", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let phonemes = [
            "a": PhonemeFixture.vowel(id: "a"),
            "k": PhonemeFixture.consonant(id: "k"),
            "t": PhonemeFixture.consonant(id: "t")
        ]
        let phones = phonemes.mapValues { Set([AllophonicRule(conditions: [], output: Phone($0.id))]) }
        let phonology = try Phonology(phonemeRules: phones, phonemes: phonemes, grammaticalRules: rules)
        return try Language(id: id, name: "Projection fixture", phonologicalForms: [tak.id: tak, a.id: a], phonology: phonology)
    }

    func occurrence(_ id: String, morpheme: String, spans: [Reading.Span]) -> Reading.MorphemeOccurrence {
        .init(id: id, morphemeID: morpheme, grammaticalWordID: "word", spans: spans)
    }

    func reading(forms: [PhonologicalForm.ID], morphemes: [Reading.MorphemeOccurrence]) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "projection-phrase", forms: forms, boundaries: Array(repeating: .word, count: forms.count - 1))
        return Reading(id: "projection-reading", languageID: "test-variety", phrase: phrase, words: [.init(id: "word")], morphemes: morphemes)
    }
}
