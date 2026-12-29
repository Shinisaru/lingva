import Foundation
import LingvaKit
import XCTest

final class MixedExpressionTests: XCTestCase {
    func testCoverageMustValidateBeforeDeclarationsOrUses() throws {
        let fixture = try Fixture()
        let sample = try fixture.sample()
        let claimPath = ["wholeForms", "0", "spokenPositions", "0"]
        let cases: [([Claim], [String], String)] = [
            ([claim("gave", readingID: "other-reading", at: 1)], claimPath + ["readingID"], "spoken position belongs to another reading"),
            ([claim("gave", at: Int.max)], claimPath + ["wordIndex"], "spoken position is outside the phrase"),
            ([claim("gave", at: 2)], claimPath, "spoken position overlaps a morpheme span"),
            ([claim("gave", at: 1), claim("neighbor", at: 1)], ["wholeForms", "1", "spokenPositions", "0"],
             "spoken position already has a whole-form owner")
        ]
        let foreign = Use(id: "selection", clauseID: "unknown", expressionID: "unknown", senseID: "unknown", components: [])
        let invalidDeclaration = Expression(id: "invalid", senses: [], components: [])
        cases.forEach { claims, path, reason in
            assertGrammarError(path, reason: reason) {
                try fixture.resolve([foreign], declarations: [invalidDeclaration], sample, claims: claims)
            }
        }

        let gap = try fixture.sample(objectSpan: nil, theme: .unknown)
        assertAnalysisError(["forms", "2", "segments", "0"], reason: "input segment has no morpheme owner") {
            try fixture.resolve([], gap)
        }
        let malformed = try fixture.sample(objectSpan: 0..<2)
        assertAnalysisError(["morphemes", "1", "spans", "0", "segments"], reason: "span extends past the input segments of word 2") {
            try fixture.resolve([foreign], malformed)
        }
        let foreignLanguage = try Language(id: "another-variety", name: "Another variety", phonologicalForms: fixture.language.phonologicalForms,
                                           phonology: fixture.language.phonology)
        assertGrammarError(["languageID"], reason: "phonology belongs to another variety") {
            try fixture.clauses.resolveExpressionUsesWithCoverage(
                [use()], declarations: [giveUp], in: sample.reading, language: foreignLanguage, wholeForms: sample.claims
            )
        }
    }

    func testDetailedAndMixedResolutionPreserveTheSameSelection() throws {
        let fixture = try Fixture()
        let detailed = try fixture.sample(wholeWords: [])
        let legacy = try fixture.clauses.resolveExpressionUses([use()], declarations: [giveUp], in: detailed.reading)
        XCTAssertEqual(try fixture.resolve([use()], detailed), legacy)

        let mixed = try fixture.sample()
        let resolved = try XCTUnwrap(fixture.resolve([use()], mixed).first)
        XCTAssertEqual([resolved], legacy)
        XCTAssertEqual(resolved.sense, .init(id: "abandon", gloss: "abandon an effort"))
        XCTAssertEqual(resolved.components.map(\.component.id), ["verb", "particle"])
        XCTAssertEqual(resolved.components.map(\.word.id), ["gave", "particle"])
        XCTAssertEqual(resolved.components.first?.word.lexicalReference?.entryID, "give")
        XCTAssertEqual(resolved.components.first?.word.lexicalReference?.formID, "gave")
        XCTAssertEqual(resolved.components.first?.word.lexicalReference?.cellID, "past")
        let entry = try XCTUnwrap(fixture.clauses.words.entries.first { $0.id == "give" })
        XCTAssertEqual(entry.paradigm?.first?.values["tense"], "past")
        XCTAssertEqual(resolved.arguments.first?.argument.id, "theme")
        XCTAssertEqual(resolved.arguments.first?.argument.realization, .overt(.word("it")))
        XCTAssertTrue(try fixture.resolve([], mixed).isEmpty)
        assertGrammarError(["words", "1", "lexicalReference", "formID"], reason: "phonological forms conflict with the selected form") {
            try fixture.clauses.resolveExpressionUses([use()], declarations: [giveUp], in: mixed.reading)
        }
    }

    func testForeignSelectionAndNestedClauseMembershipHaveIndexedErrors() throws {
        let fixture = try Fixture()
        let sample = try fixture.sample()
        let other = Expression(id: "other", senses: [.init(id: "foreign-sense", gloss: "another expression sense")], components: giveUp.components)
        let rows: [(Use, [String], String)] = [
            (use(particle: "neighbor"), ["components", "0", "wordID"], "word is outside selected clause"),
            (use(particle: "unspoken"), ["components", "0", "wordID"], "component requires an overt word occurrence"),
            (use(particle: "it"), ["components", "0", "wordID"], "word does not select the component's lexical entry"),
            (use(senseID: "foreign-sense"), ["senseID"], "sense does not belong to selected expression"),
            (use(argumentID: "outside-argument"), ["arguments", "0", "argumentID"], "argument does not belong to selected clause")
        ]
        rows.forEach { selection, path, reason in
            assertGrammarError(["uses", "0"] + path, reason: reason) {
                try fixture.resolve([selection], declarations: [giveUp, other], sample)
            }
        }
        let argumentPhrase = try fixture.sample(theme: .overt(.phrase("argument-scope")), usesClausePhrase: false)
        XCTAssertEqual(try fixture.resolve([use()], argumentPhrase).first?.arguments.first?.argument.realization,
                       .overt(.phrase("argument-scope")))
    }

    func testOrderAndAgreementRemainSeparateFromExpressionSelection() throws {
        let fixture = try Fixture()
        let sample = try fixture.sample()
        let assignment = ClauseStructure.ConstructionAssignment(clauseID: "main", slots: [
            .init(slotID: "subject", occurrences: [.argument("actor")]),
            .init(slotID: "verb", occurrences: [.member(.word("gave"))]),
            .init(slotID: "object", occurrences: [.argument("theme")]),
            .init(slotID: "particle", occurrences: [.member(.word("particle"))])
        ])
        let before = try fixture.resolve([use()], sample)
        let fit = try fixture.clauses.checkConstructionWithCoverage(
            pattern(), assignment: assignment, in: sample.reading, language: fixture.language, wholeForms: sample.claims
        )
        let conflict = try fixture.clauses.checkConstructionWithCoverage(
            pattern(particleFirst: true), assignment: assignment, in: sample.reading, language: fixture.language, wholeForms: sample.claims
        )
        let agreement = try fixture.clauses.checkAgreementWithCoverage(
            in: sample.reading, clauseID: "main", language: fixture.language, wholeForms: sample.claims
        )
        XCTAssertEqual(fit.outcome, .fits)
        XCTAssertEqual(conflict.clause.orderAlternatives.first?.outcome, .conflicts)
        XCTAssertEqual(conflict.clause.orderAlternatives.first?.findings.first?.occurrences, [.member(.word("particle")), .argument("theme")])
        XCTAssertEqual(agreement.outcome, .notApplicable)
        XCTAssertEqual(try fixture.resolve([use()], sample), before)
        XCTAssertTrue(try fixture.resolve([], sample).isEmpty)
    }

    func testRepeatedFormsUseDistinctOccurrencesRatherThanFormIDs() throws {
        let fixture = try Fixture()
        let mixed = try fixture.sample(wholeWords: ["gave", "neighbor"], includesNeighbor: true)
        XCTAssertEqual(Array(mixed.reading.grammarReading.phrase.forms.suffix(2)), ["up", "up"])
        let echo = Expression(id: "echo", senses: [.init(id: "repeat", gloss: "repetition in this test")], components: [
            .init(id: "first", entryID: "up"), .init(id: "second", entryID: "up")
        ])
        let select = Use(id: "echo", clauseID: "main", expressionID: echo.id, senseID: "repeat", components: [
            .init(componentID: "first", wordID: "particle"), .init(componentID: "second", wordID: "neighbor")
        ])
        let repeated = try XCTUnwrap(fixture.resolve([select], declarations: [echo], mixed).first)
        XCTAssertEqual(repeated.components.map(\.word.id), ["particle", "neighbor"])
        XCTAssertEqual(repeated.components.map(\.word.lexicalReference?.formID), ["up", "up"])

        let duplicate = Use(id: select.id, clauseID: select.clauseID, expressionID: select.expressionID, senseID: select.senseID, components: [
            .init(componentID: "first", wordID: "neighbor"), .init(componentID: "second", wordID: "neighbor")
        ])
        assertGrammarError(["uses", "0", "components", "1", "wordID"], reason: "word occurrence is already bound in this use") {
            try fixture.resolve([duplicate], declarations: [echo], mixed)
        }
    }

    func testSchema27ReopenKeepsCoverageAndInterpretationsWhileUsesRemainExplicit() throws {
        let fixture = try Fixture()
        let first = try fixture.sample()
        let second = try fixture.sample(theme: .overt(.phrase("object-phrase")))
        XCTAssertEqual(first.reading.grammarReading, second.reading.grammarReading)
        XCTAssertEqual(first.claims, second.claims)
        let prepared = first.reading.grammarReading

        try Schema26TestDocument.withDirectory { directory in
            try [[first.reading, second.reading], [second.reading, first.reading]].enumerated().forEach { index, readings in
                let description = try LanguageDescription.withWholeFormCoverage(
                    language: fixture.language, clauses: fixture.clauses, readings: [prepared], clauseReadings: readings,
                    wholeFormsByReadingID: [prepared.id: first.claims]
                )
                let entry = try LanguageConfiguration.Entry(language: fixture.language, description: description)
                let file = directory.appendingPathComponent("mixed-expression-\(index).json")
                let bytes = try Schema26TestDocument.save([entry], at: file, version: 27)
                let reopened = try LanguageConfiguration.load(from: file)
                let loadedEntry = try XCTUnwrap(reopened.entries.first)
                let loaded = try XCTUnwrap(loadedEntry.description)
                let clauses = try XCTUnwrap(loaded.clauses)
                XCTAssertEqual(loaded.clauseReadings, readings)
                let claims = try XCTUnwrap(loaded.wholeFormsByReadingID[prepared.id])
                XCTAssertEqual(claims, first.claims)
                try loaded.clauseReadings.forEach { reading in
                    let theme = try XCTUnwrap(reading.clauses.first?.arguments.first { $0.id == "theme" })
                    let sense = theme.realization == .overt(.word("it")) ? "abandon" : "relinquish"
                    let resolved = try XCTUnwrap(clauses.resolveExpressionUsesWithCoverage(
                        [use(senseID: sense)], declarations: [giveUp], in: reading, language: loadedEntry.language, wholeForms: claims
                    ).first)
                    XCTAssertEqual(resolved.use.id, "select")
                    XCTAssertEqual(resolved.clause.id, "main")
                    XCTAssertEqual(resolved.sense.id, sense)
                    XCTAssertEqual(resolved.arguments.first?.argument, theme)
                    XCTAssertTrue(try clauses.resolveExpressionUsesWithCoverage(
                        [], declarations: [giveUp], in: reading, language: loadedEntry.language, wholeForms: claims
                    ).isEmpty)
                }
                XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: file, version: 27), bytes)
            }
        }
    }
}

private typealias Claim = WordStructure.WholeFormCoverage
private typealias Expression = MultiwordExpression
private typealias Reading = PreparedGrammaticalReading
private typealias Use = MultiwordExpression.Use

private struct Sample {
    let claims: [Claim]
    let reading: ClauseReading
}

private struct Fixture {
    let clauses: ClauseStructure
    let language: Language

    init() throws {
        let phonology = try Phonology(phonemes: ["placeholder": PhonemeFixture.vowel(id: "placeholder")])
        let forms: [PhonologicalForm] = try ["she", "gave", "it", "up"].map {
            try .init(id: $0, syllables: [.init(nucleus: ["placeholder"], stress: .unannotated)])
        }
        let language = try Language(id: "expression-coverage", name: "English expression controls",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past"]], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: [
            .withParadigm(id: "give", senses: [.init(id: "transfer", gloss: "transfer possession")], forms: [
                .init(id: "gave", phonologicalFormIDs: ["gave"])
            ], cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["gave"])]),
            .init(id: "up", senses: [], forms: [.init(id: "up", phonologicalFormIDs: ["up"])])
        ])
        clauses = try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: [], constructions: [.init(id: "past")])
        self.language = language
    }
}

private extension Fixture {
    func resolve(
        _ uses: [Use], declarations: [Expression] = [giveUp], _ sample: Sample, claims: [Claim]? = nil
    ) throws -> [Expression.ResolvedUse] {
        try clauses.resolveExpressionUsesWithCoverage(uses, declarations: declarations, in: sample.reading,
                                                      language: language, wholeForms: claims ?? sample.claims)
    }

    func sample(
        wholeWords: Set<String> = ["gave"], objectSpan: Range<Int>? = 0..<1,
        theme: ClauseReading.Argument.Realization = .overt(.word("it")),
        includesNeighbor: Bool = false, usesClausePhrase: Bool = true
    ) throws -> Sample {
        let order = ["she", "gave", "it", "particle", "neighbor"]
        let phrase = try PhonologicalPhrase(id: "spoken", forms: ["she", "gave", "it", "up", "up"], boundaries: [.word, .word, .word, .word])
        let morphemes: [Reading.MorphemeOccurrence] = order.enumerated().compactMap { index, id in
            if wholeWords.contains(id) { return nil }
            let segments = id == "it" ? objectSpan : 0..<1
            return segments.map {
                .init(id: "token-\(id)", morphemeID: "token", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: $0)])
            }
        }
        let reading = Reading(id: "prepared", languageID: language.id, phrase: phrase, words: [
            .init(id: "she"), .withLexicalReference(id: "gave", reference: .selectingCell(entryID: "give", cellID: "past", formID: "gave")),
            .init(id: "it"), .withLexicalReference(id: "particle", reference: .init(entryID: "up", formID: "up")),
            .withLexicalReference(id: "neighbor", reference: .init(entryID: "up", formID: "up")),
            .withLexicalReference(id: "unspoken", reference: .init(entryID: "up"))
        ], morphemes: morphemes)
        let members: [ClauseReading.Member] = [.word("she"), .phrase("predicate-group")] + (includesNeighbor ? [.word("neighbor")] : [])
        let clause = ClauseReading(grammarReading: reading, clauses: [
            .init(id: "main", predicateWordID: "gave", phraseID: usesClausePhrase ? "sentence" : nil,
                  constructionID: "past", arguments: [
                      .init(id: "actor", relationID: "subject", realization: .overt(.word("she"))),
                      .init(id: "theme", relationID: "object", realization: theme)
                  ], argumentsComplete: true),
            .init(id: "another", predicateWordID: "neighbor", arguments: [
                .init(id: "outside-argument", relationID: "object", realization: .unknown)
            ])
        ], phrases: [
            .init(id: "sentence", members: members),
            .init(id: "predicate-group", members: [.word("gave"), .phrase("argument-scope"), .word("unspoken")]),
            .init(id: "argument-scope", members: [.phrase("object-phrase"), .word("particle")]),
            .init(id: "object-phrase", members: [.word("it")])
        ], wordOrder: objectSpan == nil ? order.filter { $0 != "it" } : order)
        let claims = order.enumerated().compactMap { index, id in wholeWords.contains(id) ? claim(id, at: index) : nil }
        return .init(claims: claims, reading: clause)
    }
}

private var giveUp: Expression {
    .init(id: "give-up", senses: [.init(id: "abandon", gloss: "abandon an effort"), .init(id: "relinquish", gloss: "give up possession")],
          components: [.init(id: "verb", entryID: "give"), .init(id: "particle", entryID: "up")],
          argumentPositions: [.init(id: "object", relationID: "object")])
}

private func assertAnalysisError<T>(
    _ path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
) {
    XCTAssertThrowsError(try operation(), file: file, line: line) {
        XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, .init(path: path, reason: reason), file: file, line: line)
    }
}

private func assertGrammarError<T>(
    _ path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
) {
    XCTAssertThrowsError(try operation(), file: file, line: line) {
        XCTAssertEqual($0 as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
    }
}

private func claim(_ id: String, readingID: String = "prepared", at index: Int) -> Claim {
    .init(grammaticalWordID: id, spokenPositions: [.init(readingID: readingID, wordIndex: index)])
}

private func pattern(particleFirst: Bool = false) -> ClauseStructure.ClausePattern {
    .init(id: "particle-order", agreementConstructionID: "past", slots: [
        .init(id: "subject", allowedFillers: [.word], relationID: "subject"),
        .init(id: "verb", allowedFillers: [.lexicalEntry("give")]),
        .init(id: "object", allowedFillers: [.word], relationID: "object"),
        .init(id: "particle", allowedFillers: [.lexicalEntry("up")])
    ], orderAlternatives: [.init(id: "relative-order", constraints: [
        .init(earlierSlotID: "subject", laterSlotID: "verb"),
        .init(earlierSlotID: "verb", laterSlotID: "object"),
        .init(earlierSlotID: particleFirst ? "particle" : "object", laterSlotID: particleFirst ? "object" : "particle")
    ])])
}

private func use(senseID: String = "abandon", particle: String = "particle", argumentID: String = "theme") -> Use {
    .init(id: "select", clauseID: "main", expressionID: "give-up", senseID: senseID, components: [
        .init(componentID: "particle", wordID: particle), .init(componentID: "verb", wordID: "gave")
    ], arguments: [.init(positionID: "object", argumentID: argumentID)])
}
