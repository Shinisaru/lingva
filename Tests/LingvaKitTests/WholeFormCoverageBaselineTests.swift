import LingvaKit
import XCTest

final class WholeFormCoverageBaselineTests: XCTestCase {
    func testEmptyMembershipDiffersFromOmittedMembershipInTheMixedReading() throws {
        let language = try language()
        let reading = try mixedReading(in: language, wentSegments: 0..<4)
        let omitted = WordForm(id: "went", features: ["tense": .init(value: .specified("past"))])
        let empty = WordForm(id: "went", features: omitted.features, morphemes: [])
        let omittedWords = try words(in: language, went: omitted)
        let emptyWords = try words(in: language, went: empty)

        XCTAssertNil(omitted.morphemes)
        XCTAssertEqual(empty.morphemes, [])
        try omittedWords.validate(reading)
        _ = try omittedWords.project(reading, in: language)

        let conflict = Grammar.ValidationError(path: ["words", "1", "lexicalReference", "formID"],
                                               reason: "morpheme membership conflicts with the selected form")
        assertThrows(conflict) { try emptyWords.validate(reading) }
        assertThrows(conflict) { try emptyWords.project(reading, in: language) }

        let emptyWithSpeech = WordForm(id: "went", features: omitted.features, morphemes: [], phonologicalFormIDs: ["went"])
        assertThrows(Grammar.ValidationError(
            path: ["entries", "1", "forms", "1", "phonologicalFormIDs"],
            reason: "overt morphemes and phonological forms disagree about whether the form has overt material"
        )) {
            try words(in: language, went: emptyWithSpeech)
        }
    }

    func testFullCoveragePreservesWordOwnershipInTheMixedReading() throws {
        let language = try language()
        // The entire realization of GO owns these segments. This fixture asserts no separate past exponent.
        let went = WordForm(id: "went", features: ["tense": .init(value: .specified("past"))],
                            morphemes: [.init(id: "stem", morphemeID: "go-stem")], phonologicalFormIDs: ["went"])
        let words = try words(in: language, went: went)
        let reading = try mixedReading(in: language, wentSegments: 0..<4)

        try words.validate(reading)
        let projection = try words.project(reading, in: language)
        XCTAssertEqual(projection.reading, reading)
        XCTAssertEqual(projection.analysis.phrase.forms, ["she", "went"])
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["she-material", "went-material"])
        XCTAssertEqual(projection.analysis.morphemes, [
            .init(grammaticalWordID: "subject", morphemeID: "she-stem", spans: [.init(wordIndex: 0, segments: 0..<2)]),
            .init(grammaticalWordID: "predicate", morphemeID: "go-stem", spans: [.init(wordIndex: 1, segments: 0..<4)])
        ])
        XCTAssertEqual(went.features["tense"]?.realization, .unasserted)

        let writing = try writing(in: language, words: words, reading: reading)
        let description = try LanguageDescription(language: language, words: words, readings: [reading], writing: writing)
        XCTAssertEqual(description.writing?.links(for: "she-went", in: "latin").map(\.grammaticalReadingID), [reading.id])
    }

    func testMissingCoverageInTheMixedReadingFailsAtDifferentLayers() throws {
        let language = try language()
        let words = try words(in: language, went: unanalyzedWent())
        let reading = try mixedReading(in: language, wentSegments: nil)
        XCTAssertEqual(reading.words.map(\.id), ["subject", "predicate"])
        XCTAssertEqual(reading.morphemes.map(\.grammaticalWordID), ["subject"])

        try words.grammar.validate(reading)
        assertThrows(Grammar.ValidationError(path: ["words", "1", "lexicalReference", "formID"],
                                            reason: "phonological forms conflict with the selected form")) {
            try words.validate(reading)
        }
        let unowned = AnalyzedPhonologicalPhrase.ValidationError(path: ["forms", "1", "segments", "0"],
                                                                 reason: "input segment has no morpheme owner")
        assertThrows(unowned) { try words.grammar.project(reading, in: language) }
        assertThrows(unowned) { try words.project(reading, in: language) }
        assertThrows(WritingDescription.ValidationError(path: ["readings", "0"] + unowned.path, reason: unowned.reason)) {
            try writing(in: language, words: words, reading: reading)
        }
        assertThrows(LanguageConfigurationError.invalidField(
            languageID: language.id, path: ["description", "readings", "0", "phrase", "forms", "1"],
            reason: "input segment 0 has no morpheme owner"
        )) {
            try LanguageDescription(language: language, words: words, readings: [reading])
        }
    }

    func testPartialCoverageCanSatisfyLexicalValidationWithoutSatisfyingProjection() throws {
        let language = try language()
        let words = try words(in: language, went: unanalyzedWent())
        let reading = try mixedReading(in: language, wentSegments: 0..<2)

        try words.validate(reading)
        assertThrows(AnalyzedPhonologicalPhrase.ValidationError(path: ["forms", "1", "segments", "2"],
                                                                reason: "input segment has no morpheme owner")) {
            try words.project(reading, in: language)
        }
    }

    func testRepeatedFormIDDoesNotMakeADoubleClaimValidCoverage() throws {
        let language = try language()
        let words = try words(in: language, went: unanalyzedWent())
        let reading = try repeatedGoReading(in: language, secondWordIndex: 0)

        try words.validate(reading)
        assertThrows(AnalyzedPhonologicalPhrase.ValidationError(path: ["morphemes", "1", "spans", "0", "segments"],
                                                                reason: "word 0 segment 0 already has an owner")) {
            try words.project(reading, in: language)
        }
    }

    func testRepeatedFormIDKeepsTwoOccurrencesInPhraseOrder() throws {
        let language = try language()
        let words = try words(in: language, went: unanalyzedWent())
        let reading = try repeatedGoReading(in: language, secondWordIndex: 1)

        try words.validate(reading)
        let projection = try words.project(reading, in: language)
        XCTAssertEqual(projection.reading.words.map(\.id), ["second", "first"])
        XCTAssertEqual(projection.reading.morphemes.map(\.id), ["second-material", "first-material"])
        XCTAssertEqual(projection.analysis.phrase.forms, ["go", "go"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.grammaticalWordID), ["first", "second"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.spans), [
            [.init(wordIndex: 0, segments: 0..<2)], [.init(wordIndex: 1, segments: 0..<2)]
        ])
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["first-material", "second-material"])
        XCTAssertEqual(projection.overlayIndex(for: "first-material"), 0)
        XCTAssertEqual(projection.overlayIndex(for: "second-material"), 1)
    }
}

private extension WholeFormCoverageBaselineTests {
    func assertThrows<T, Failure: Error & Equatable>(
        _ expected: Failure, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? Failure, expected, file: file, line: line)
        }
    }

    func language() throws -> Language {
        // IDs denote the example segments. PhonemeFixture supplies placeholder features.
        let phonemes = ["ʃ", "w", "n", "t", "ɡ"].map(PhonemeFixture.consonant(id:)) +
            ["iː", "ɛ", "oʊ"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let go = try PhonologicalForm(id: "go", syllables: [.init(nucleus: ["oʊ"], onset: ["ɡ"], stress: .primary)])
        let she = try PhonologicalForm(id: "she", syllables: [.init(nucleus: ["iː"], onset: ["ʃ"], stress: .unannotated)])
        let went = try PhonologicalForm(id: "went", syllables: [
            .init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)
        ])
        return try Language(id: "whole-form-controls", name: "English whole-form controls",
                            phonologicalForms: [go.id: go, she.id: she, went.id: went], phonology: phonology)
    }

    func mixedReading(in language: Language, wentSegments: Range<Int>?) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "she-went", forms: ["she", "went"], boundaries: [.word])
        let words: [PreparedGrammaticalReading.Word] = [
            .withLexicalReference(id: "subject", reference: .init(entryID: "she", formID: "she")),
            .withLexicalReference(id: "predicate", reference: .init(entryID: "go", formID: "went"))
        ]
        let she = PreparedGrammaticalReading.MorphemeOccurrence(
            id: "she-material", morphemeID: "she-stem", grammaticalWordID: "subject", spans: [.init(wordIndex: 0, segments: 0..<2)]
        )
        let went = wentSegments.map { span in
            PreparedGrammaticalReading.MorphemeOccurrence(
                id: "went-material", morphemeID: "go-stem", grammaticalWordID: "predicate", spans: [.init(wordIndex: 1, segments: span)]
            )
        }
        let morphemes = went.map { [she, $0] } ?? [she]
        return .init(id: "use-she-went", languageID: language.id, phrase: phrase, words: words, morphemes: morphemes)
    }

    func repeatedGoReading(in language: Language, secondWordIndex: Int) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "go-go", forms: ["go", "go"], boundaries: [.word])
        let words = ["second", "first"].map { id in
            PreparedGrammaticalReading.Word.withLexicalReference(id: id, reference: .init(entryID: "go", formID: "go"))
        }
        let morphemes = [(id: "second", wordIndex: secondWordIndex), (id: "first", wordIndex: 0)].map { use in
            PreparedGrammaticalReading.MorphemeOccurrence(id: "\(use.id)-material", morphemeID: "go-stem",
                                                          grammaticalWordID: use.id, spans: [.init(wordIndex: use.wordIndex, segments: 0..<2)])
        }
        return .init(id: "use-go-go", languageID: language.id, phrase: phrase, words: words, morphemes: morphemes)
    }

    func unanalyzedWent() -> WordForm {
        .init(id: "went", features: ["tense": .init(value: .specified("past"))], phonologicalFormIDs: ["went"])
    }

    func words(in language: Language, went: WordForm) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]],
                                  morphemes: [.init(id: "she-stem"), .init(id: "go-stem")])
        let she = WordForm(id: "she", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"])
        let go = WordForm(id: "go", morphemes: [.init(id: "stem", morphemeID: "go-stem")], phonologicalFormIDs: ["go"])
        return try WordStructure(grammar: grammar, entries: [
            .init(id: "she", senses: [], forms: [she]),
            .init(id: "go", senses: [], forms: [go, went])
        ])
    }

    func writing(in language: Language, words: WordStructure, reading: PreparedGrammaticalReading) throws -> WritingDescription {
        let system = WritingSystem(id: "latin", spellings: [.init(id: "she-went", text: "she went")])
        return try WritingDescription(language: language, words: words, systems: [system], readings: [reading], links: [
            .init(id: "she-went-link", systemID: system.id, spellingID: "she-went", spokenFormIDs: reading.phrase.forms,
                  grammaticalReadingID: reading.id)
        ])
    }
}
