import LingvaKit
import XCTest

final class ClauseCoverageBaselineTests: XCTestCase {
    func testAbsentContributionAllowsStructuralMembershipButRejectsOvertArguments() throws {
        let structure = try structure()
        let prepared = try preparedReading(subjectSpan: nil)
        try structure.words.validate(prepared)

        let structural = clauseReading(prepared, subject: .unknown, order: nil)
        try structure.validate(structural)
        XCTAssertEqual(structural.phrases.first?.members, [.word("subject")])
        XCTAssertEqual(structural.phrases.first?.headWordID, "subject")
        let overtArguments: [(ClauseReading.Member, String)] = [
            (.word("subject"), "unknown or unexpressed word"),
            (.phrase("subject-phrase"), "unknown phrase or phrase without overt words")
        ]
        overtArguments.forEach { member, reason in
            let reading = clauseReading(prepared, subject: .overt(member), order: nil)
            assertInvalid(["clauses", "0", "arguments", "0", "realization"], reason: reason) {
                try structure.validate(reading)
            }
        }
        let language = try language()
        assertProjectionFailure(prepared, segment: 0, in: language, words: structure.words)
    }

    func testCellSuppliesTheSameFeatureEvidenceAcrossCoverageLevels() throws {
        let words = try structure().words
        try [nil, 0..<1, 0..<2].forEach { span in
            let prepared = try preparedReading(subjectSpan: span)
            let result = try words.checkFeatures(.init(id: "singular-subject", require: "number", allowedValues: ["sg"]),
                                                 on: "subject", in: prepared)
            XCTAssertEqual(result.outcome, .fits)
            let evidence = result.requirement.evidence
            XCTAssertEqual(evidence.value, .specified("sg"))
            XCTAssertEqual(evidence.cell, .init(value: "sg", path: ["entries", "0", "paradigm", "0", "values", "number"]))
            XCTAssertNotNil(evidence.form)
            XCTAssertNil(evidence.form?.feature)
            XCTAssertNil(evidence.occurrence.feature)
        }
    }

    func testDetailedClauseValidatesAndProjectsFullCoverage() throws {
        let structure = try structure()
        let language = try language()
        let prepared = try preparedReading(subjectSpan: 0..<2)
        let reading = clauseReading(prepared, subject: .overt(.word("subject")), order: ["subject", "predicate"])
        try structure.validate(reading)
        XCTAssertEqual(try structure.checkAgreement(in: reading, clauseID: "clause"),
                       .init(outcome: .fits, source: .argument("subject-argument"), expected: ["number": "sg"]))

        let projection = try structure.words.project(prepared, in: language)
        XCTAssertEqual(projection.reading, prepared)
        XCTAssertEqual(projection.analysis.phrase.forms, ["she", "runs"])
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["pronoun", "verb-stem", "verb-ending"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.grammaticalWordID), ["subject", "predicate", "predicate"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.spans), [
            [.init(wordIndex: 0, segments: 0..<2)],
            [.init(wordIndex: 1, segments: 0..<3)],
            [.init(wordIndex: 1, segments: 3..<4)]
        ])
        let description = try LanguageDescription(language: language, clauses: structure,
                                                  readings: [prepared], clauseReadings: [reading])
        XCTAssertEqual(description.clauseReadings, [reading])
    }

    func testPartialContributionSupportsOvertArgumentsAndAgreementBeforeProjectionFails() throws {
        let structure = try structure()
        let language = try language()
        let prepared = try preparedReading(subjectSpan: 0..<1)
        let order = ["subject", "predicate"]
        let direct = clauseReading(prepared, subject: .overt(.word("subject")), order: order)
        let phrasal = clauseReading(prepared, subject: .overt(.phrase("subject-phrase")), order: order)
        try structure.validate(direct)
        try structure.validate(phrasal)
        XCTAssertEqual(try structure.checkAgreement(in: direct, clauseID: "clause"),
                       .init(outcome: .fits, source: .argument("subject-argument"), expected: ["number": "sg"]))

        assertProjectionFailure(prepared, segment: 1, in: language, words: structure.words)
        XCTAssertThrowsError(try LanguageDescription(language: language, clauses: structure,
                                                     readings: [prepared], clauseReadings: [direct])) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                languageID: language.id, path: ["description", "readings", "0", "phrase", "forms", "0"],
                reason: "input segment 1 has no morpheme owner"
            ))
        }
    }

    func testWordOrderUsesTheExtentsOfContributingWords() throws {
        let structure = try structure()
        try [0..<1, 0..<2].forEach { span in
            let prepared = try preparedReading(subjectSpan: span)
            try structure.validate(clauseReading(prepared, subject: .unknown, order: ["subject", "predicate"]))
            assertInvalid(["wordOrder", "1"], reason: "word order contradicts the supplied segment order") {
                try structure.validate(clauseReading(prepared, subject: .unknown, order: ["predicate", "subject"]))
            }
            assertInvalid(["wordOrder"], reason: "order does not account for all overt words") {
                try structure.validate(clauseReading(prepared, subject: .unknown, order: ["predicate"]))
            }
        }

        let absent = try preparedReading(subjectSpan: nil)
        try structure.words.validate(absent)
        try structure.validate(clauseReading(absent, subject: .unknown, order: ["predicate"]))
        assertInvalid(["wordOrder", "0"], reason: "order requires an overt word occurrence") {
            try structure.validate(clauseReading(absent, subject: .unknown, order: ["subject", "predicate"]))
        }
    }
}

private extension ClauseCoverageBaselineTests {
    func assertInvalid(
        _ path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Void
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    func assertProjectionFailure(
        _ prepared: PreparedGrammaticalReading, segment: Int, in language: Language, words: WordStructure,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try words.project(prepared, in: language), file: file, line: line) { error in
            XCTAssertEqual(error as? AnalyzedPhonologicalPhrase.ValidationError,
                           .init(path: ["forms", "0", "segments", String(segment)], reason: "input segment has no morpheme owner"),
                           file: file, line: line)
        }
    }

    func clauseReading(
        _ prepared: PreparedGrammaticalReading, subject: ClauseReading.Argument.Realization, order: [String]?
    ) -> ClauseReading {
        .init(grammarReading: prepared, clauses: [
            .init(id: "clause", predicateWordID: "predicate", phraseID: "sentence", constructionID: "agreement", arguments: [
                .init(id: "subject-argument", relationID: "subject", realization: subject)
            ], argumentsComplete: true)
        ], phrases: [
            .init(id: "subject-phrase", members: [.word("subject")], headWordID: "subject"),
            .init(id: "sentence", members: [.phrase("subject-phrase"), .word("predicate")], headWordID: "predicate")
        ], wordOrder: order)
    }

    func language() throws -> Language {
        // IDs denote the example segments. PhonemeFixture supplies placeholder features.
        let phonemes = ["ʃ", "ɹ", "n", "z"].map(PhonemeFixture.consonant(id:)) + ["iː", "ʌ"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let she = try PhonologicalForm(id: "she", syllables: [.init(nucleus: ["iː"], onset: ["ʃ"], stress: .unannotated)])
        let runs = try PhonologicalForm(id: "runs", syllables: [
            .init(coda: ["n", "z"], nucleus: ["ʌ"], onset: ["ɹ"], stress: .primary)
        ])
        return try Language(id: "clause-coverage", name: "English clause controls",
                            phonologicalForms: [she.id: she, runs.id: runs], phonology: phonology)
    }

    func preparedReading(subjectSpan: Range<Int>?) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "she-runs", forms: ["she", "runs"], boundaries: [.word])
        let words: [PreparedGrammaticalReading.Word] = [
            .withLexicalReference(id: "subject", reference: .selectingCell(entryID: "she", cellID: "singular", formID: "she")),
            .withFeatures(id: "predicate", features: ["number": .init(value: .specified("sg"))])
        ]
        let predicate: [PreparedGrammaticalReading.MorphemeOccurrence] = [
            .init(id: "verb-stem", morphemeID: "run", grammaticalWordID: "predicate", spans: [.init(wordIndex: 1, segments: 0..<3)]),
            .init(id: "verb-ending", morphemeID: "present-s", grammaticalWordID: "predicate",
                  spans: [.init(wordIndex: 1, segments: 3..<4)])
        ]
        let morphemes = subjectSpan.map { span in
            [.init(id: "pronoun", morphemeID: "she", grammaticalWordID: "subject", spans: [.init(wordIndex: 0, segments: span)])]
                + predicate
        } ?? predicate
        return .init(id: "she-runs-reading", languageID: "clause-coverage", phrase: phrase, words: words, morphemes: morphemes)
    }

    func structure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "clause-coverage", categories: ["number": ["sg", "pl"]], morphemes: [
            .init(id: "she"), .init(id: "run"), .init(id: "present-s")
        ])
        // Omitted membership and spoken references let coverage vary without a lexical mismatch.
        let subject = WordEntry.withParadigm(id: "she", senses: [], forms: [.init(id: "she")], cells: [
            .init(id: "singular", values: ["number": "sg"], formIDs: ["she"])
        ])
        let words = try WordStructure(grammar: grammar, entries: [subject])
        return try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [], constructions: [
            .init(id: "agreement", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
        ])
    }
}
