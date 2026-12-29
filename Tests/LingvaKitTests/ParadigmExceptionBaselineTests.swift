import LingvaKit
import XCTest

final class ParadigmExceptionBaselineTests: XCTestCase {
    func testAdditionalAndReplacementChecksOnAFormSharedByTwoCells() throws {
        try [WordStructure.Exception.Effect.additional, .replacement].forEach { effect in
            let words = try structure(effect: effect)
            let rule = try XCTUnwrap(words.featureRules["series-a-number"])
            let expected: Check = effect == .additional
                ? .init(outcome: .fits, patternOutcome: .fits)
                : .init(outcome: .conflicts, patternOutcome: .fits, exceptionIDs: ["alternate-exception"])

            let unselected = try reading(.init(entryID: "entry", formID: "ordinary"))
            let inspection = try words.inspectParadigm(on: "word", in: unselected)
            XCTAssertNil(inspection.selectedCell)
            XCTAssertEqual(inspection.candidates.map(\.id), ["cell-a", "cell-b"])
            XCTAssertEqual(try orderCheck(words, "ordinary"), expected)

            try [("cell-a", "a", WordStructure.FeatureCheck.Outcome.fits), ("cell-b", "b", .notApplicable)]
                .forEach { cellID, series, featureOutcome in
                    let sample = try reading(.selectingCell(entryID: "entry", cellID: cellID, formID: "ordinary"))
                    let selected = try words.inspectParadigm(on: "word", in: sample)
                    XCTAssertEqual(selected.selectedCell?.id, cellID)
                    XCTAssertEqual(selected.selectedCell?.formIDs, series == "a" ? ["ordinary", "alternate"] : ["ordinary"])

                    let features = try words.checkFeatures(rule, on: "word", in: sample)
                    let evidence = try XCTUnwrap(features.conditions.first?.evidence)
                    XCTAssertEqual(features.outcome, featureOutcome, cellID)
                    XCTAssertEqual(evidence.value, .specified(series), cellID)
                    XCTAssertEqual(evidence.cell?.value, series, cellID)
                    XCTAssertNil(evidence.form?.feature, cellID)
                    XCTAssertNil(evidence.occurrence.feature, cellID)
                    XCTAssertEqual(try orderCheck(words, "ordinary"), expected, cellID)
                    XCTAssertEqual(
                        try words.check(entryID: "entry", formID: "ordinary", patternID: "series-a-order"),
                        .init(outcome: .insufficientInformation, patternOutcome: .insufficientInformation), cellID
                    )
                }

            let alternate = try reading(.selectingCell(entryID: "entry", cellID: "cell-a", formID: "alternate"), reversed: true)
            XCTAssertEqual(try words.inspectParadigm(on: "word", in: alternate).selectedCell?.id, "cell-a")
            XCTAssertEqual(try orderCheck(words, "alternate"),
                           .init(outcome: .licensedByException, patternOutcome: .conflicts, exceptionIDs: ["alternate-exception"]))

            let unlinked = try reading(.selectingCell(entryID: "entry", cellID: "cell-b", formID: "alternate"), reversed: true)
            XCTAssertThrowsError(try words.inspectParadigm(on: "word", in: unlinked)) {
                XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
            }
        }
    }

    func testReplacementDoesNotCrossEntriesReusingCellAndFormIDs() throws {
        let words = try structure(effect: .replacement)
        let rule = try XCTUnwrap(words.featureRules["series-a-number"])

        try [("ordinary", false, Check(outcome: .fits, patternOutcome: .fits)),
             ("alternate", true, Check(outcome: .conflicts, patternOutcome: .conflicts))].forEach { formID, reversed, expected in
            let sample = try reading(.selectingCell(entryID: "other", cellID: "cell-a", formID: formID), reversed: reversed)
            let inspection = try words.inspectParadigm(on: "word", in: sample)
            XCTAssertEqual(inspection.entry?.id, "other")
            XCTAssertEqual(inspection.selectedCell?.id, "cell-a")
            let features = try words.checkFeatures(rule, on: "word", in: sample)
            XCTAssertEqual(features.conditions.first?.evidence.cell?.path,
                           ["entries", "1", "paradigm", "0", "values", "series"])
            XCTAssertEqual(try orderCheck(words, formID, entryID: "other"), expected)
        }
    }

    func testReplacementOrderCanBeUnknownWhileItsStoredValueScopeIsResolved() throws {
        let words = try structure(effect: .replacement, alternateOrder: nil)
        let sample = try reading(.selectingCell(entryID: "entry", cellID: "cell-a", formID: "alternate"), reversed: true)

        XCTAssertEqual(try words.inspectParadigm(on: "word", in: sample).selectedCell?.id, "cell-a")
        XCTAssertEqual(try orderCheck(words, "alternate"),
                       .init(outcome: .licensedByException, patternOutcome: .insufficientInformation,
                             exceptionIDs: ["alternate-exception"]))
        XCTAssertEqual(try orderCheck(words, "ordinary"),
                       .init(outcome: .conflicts, patternOutcome: .fits, exceptionIDs: ["alternate-exception"]))
    }

    func testSelectedCellAndOvertReadingCannotCompleteStoredReplacementEvidence() throws {
        let words = try structure(effect: .replacement, alternateRealization: .unasserted)
        let rule = try XCTUnwrap(words.featureRules["series-a-number"])
        let sample = try reading(.selectingCell(entryID: "entry", cellID: "cell-a", formID: "alternate"), reversed: true)

        let features = try words.checkFeatures(rule, on: "word", in: sample)
        XCTAssertEqual(features.outcome, .fits)
        XCTAssertEqual(features.conditions.first?.evidence.cell?.value, "a")
        XCTAssertEqual(features.requirement.evidence.form?.feature?.realization, .unasserted)
        XCTAssertEqual(features.requirement.evidence.occurrence.feature?.realization, .morpheme("read-marker"))
        XCTAssertEqual(try orderCheck(words, "alternate"),
                       .init(outcome: .insufficientInformation, patternOutcome: .conflicts, exceptionIDs: ["alternate-exception"]))
        XCTAssertEqual(try orderCheck(words, "ordinary"), .init(outcome: .fits, patternOutcome: .fits))
    }
}

private extension ParadigmExceptionBaselineTests {
    typealias Check = WordStructure.Check
    typealias Reading = PreparedGrammaticalReading
    typealias Reference = Reading.Word.LexicalReference

    func orderCheck(_ words: WordStructure, _ formID: String, entryID: String = "entry") throws -> Check {
        try words.check(entryID: entryID, formID: formID, patternID: "base-before-marker")
    }

    func reading(_ reference: Reference, reversed: Bool = false) throws -> Reading {
        let word = Reading.Word.withLexicalReference(id: "word", reference: reference, features: [
            "number": .init(value: .specified("pl"), realization: .morpheme("read-marker"))
        ])
        let contributions = reversed ? ["marker", "base"] : ["base", "marker"]
        let occurrences = contributions.enumerated().map { index, morpheme in
            Reading.MorphemeOccurrence(id: "read-\(morpheme)", morphemeID: morpheme,
                                       grammaticalWordID: word.id, spans: [.init(wordIndex: 0, segments: index..<(index + 1))])
        }
        let phrase = try PhonologicalPhrase(id: "phrase", forms: ["spoken"], boundaries: [])
        return Reading(id: "read-\(reference.entryID)-\(reference.formID ?? "no-form")-\(reference.cellID ?? "no-cell")",
                       languageID: "synthetic", phrase: phrase, words: [word], morphemes: occurrences)
    }

    func structure(
        effect: WordStructure.Exception.Effect, alternateOrder: [String]? = ["ending", "stem"],
        alternateRealization: Reading.Feature.Realization = .morpheme("ending")
    ) throws -> WordStructure {
        let grammar = try Grammar(languageID: "synthetic", categories: ["number": ["pl"], "series": ["a", "b"]], morphemes: [
            .init(id: "base"), .withLicensedBundles(id: "marker", licensedBundles: [["number": "pl"]])
        ])
        let morphemes: [WordForm.Morpheme] = [.init(id: "stem", morphemeID: "base"), .init(id: "ending", morphemeID: "marker")]
        let ordinary = WordForm(id: "ordinary", features: [
            "number": .init(value: .specified("pl"), realization: .morpheme("ending"))
        ], morphemes: morphemes, order: ["stem", "ending"])
        let alternate = WordForm(id: "alternate", features: [
            "number": .init(value: .specified("pl"), realization: alternateRealization)
        ], morphemes: morphemes, order: alternateOrder)
        let entries = ["entry", "other"].map { id in
            WordEntry.withParadigm(id: id, senses: [], forms: [ordinary, alternate], cells: [
                .init(id: "cell-a", values: ["number": "pl", "series": "a"], formIDs: ["ordinary", "alternate"]),
                .init(id: "cell-b", values: ["number": "pl", "series": "b"], formIDs: ["ordinary"])
            ])
        }
        return try WordStructure.withFeatureRules(grammar: grammar, entries: entries, patterns: [
            .init(id: "base-before-marker", order: .before("base", "marker"), when: ["number": "pl"]),
            .init(id: "series-a-order", order: .before("base", "marker"), when: ["series": "a"])
        ], exceptions: [
            .init(id: "alternate-exception", entryID: "entry", formID: "alternate", patternID: "base-before-marker", effect: effect)
        ], featureRules: [
            .init(id: "series-a-number", when: ["series": ["a"]], require: "number", allowedValues: ["pl"])
        ])
    }
}
