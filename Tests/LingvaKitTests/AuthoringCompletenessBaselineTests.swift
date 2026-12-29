import Foundation
import LingvaKit
import XCTest

final class AuthoringCompletenessBaselineTests: XCTestCase {
    func testDraftCanBeSavedWhileValidatedParadigmAndRuleEvidenceCannot() throws {
        let language = try language()
        let unresolved = try words(in: language, entry: entry(), includesRule: false)
        XCTAssertEqual(unresolved.entries.first?.formState(for: ["number": "pl"]), .unrecorded)
        let draft = try configuration(in: language, words: unresolved)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appendingPathComponent("draft.json")
        try draft.save(to: destination)
        let original = try Data(contentsOf: destination)
        XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, draft.entries)

        let ruleOnly = try configuration(in: language, words: words(in: language, entry: entry()))
        let recognized = try configuration(in: language, words: words(in: language, entry: entry(cell: pluralCell())))
        let supplied = try words(in: language, entry: entry(cell: pluralCell(formIDs: ["plural"]), forms: [wholeForm()]))
        let linked = try reading(in: language, reference: .selectingCell(entryID: "tak", cellID: "plural", formID: "plural"),
                                 number: .init(value: .specified("pl"), realization: .morpheme("ending-use")), analyzed: true)
        XCTAssertEqual(try check(supplied, reading: linked, in: language).outcome, .fits)
        let completedEvidence = try configuration(in: language, words: supplied, readings: [linked])

        let paradigmLimit = "the current configuration format cannot save paradigms or cell selections"
        let attempts = [
            (ruleOnly, ["words", "realizationRules"], "the current configuration format cannot save realization rules"),
            (recognized, ["words", "entries", "0", "paradigm"], paradigmLimit),
            (completedEvidence, ["readings", "0", "words", "0", "lexicalReference", "cellID"], paradigmLimit)
        ]
        try attempts.forEach { candidate, path, reason in
            XCTAssertThrowsError(try candidate.save(to: destination)) {
                XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                    languageID: language.id, path: ["data", "description"] + path, reason: reason
                ))
            }
            XCTAssertEqual(try Data(contentsOf: destination), original)
        }
    }

    func testDraftDistinguishesOpenUnknownAndUnavailablePluralBeforeCheckingItsMarker() throws {
        let language = try language()
        let open = entry()
        let openWords = try words(in: language, entry: open)
        let bare = try reading(in: language, reference: .init(entryID: "tak"))
        let unresolved = try check(openWords, reading: bare, in: language)
        XCTAssertEqual(open.formState(for: ["number": "pl"]), .unrecorded)
        XCTAssertEqual(unresolved.outcome, .insufficientInformation)
        XCTAssertEqual(unresolved.reason, .unresolvedScope)
        XCTAssertNil(unresolved.observed)

        let singular = try reading(in: language, reference: .init(entryID: "tak"), number: .init(value: .specified("sg")))
        let outOfScope = try check(openWords, reading: singular, in: language)
        XCTAssertEqual(outOfScope.outcome, .notApplicable)
        XCTAssertEqual(outOfScope.reason, .conditionMismatch)

        let selected = try reading(in: language, reference: .selectingCell(entryID: "tak", cellID: "plural"))
        let recognized = entry(cell: pluralCell())
        let recognizedWords = try words(in: language, entry: recognized)
        let inspection = try recognizedWords.inspectParadigm(on: "noun", in: selected)
        let unresolvedMarker = try check(recognizedWords, reading: selected, in: language)
        XCTAssertEqual(recognized.formState(for: ["number": "pl"]), .unknownForm)
        XCTAssertEqual(inspection.selectedCell?.id, "plural")
        XCTAssertNil(inspection.formID)
        XCTAssertEqual(unresolvedMarker.outcome, .insufficientInformation)
        XCTAssertEqual(unresolvedMarker.reason, .unresolvedExpression)
        XCTAssertEqual(unresolvedMarker.target.value, .specified("pl"))
        XCTAssertEqual(unresolvedMarker.observed, .unresolved)

        let unavailable = entry(cell: .init(id: "plural", values: ["number": "pl"], availability: .unavailable))
        let unavailableWords = try words(in: language, entry: unavailable)
        XCTAssertEqual(unavailable.formState(for: ["number": "pl"]), .unavailable)
        XCTAssertThrowsError(try check(unavailableWords, reading: selected, in: language)) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(
                path: ["words", "0", "lexicalReference", "cellID"], reason: "the selected paradigm cell is unavailable"
            ))
        }
    }

    func testSuppliedWholeFormNeedsCoverageAndTheMandatoryMarkerLinkForARegularMatch() throws {
        let language = try language()
        let form = wholeForm()
        let supplied = entry(cell: pluralCell(formIDs: [form.id]), forms: [form])
        let words = try words(in: language, entry: supplied)
        XCTAssertEqual(supplied.formState(for: ["number": "pl"]), .knownForms([form.id]))
        XCTAssertNil(form.morphemes)
        let reference = Reading.Word.LexicalReference.selectingCell(entryID: "tak", cellID: "plural", formID: form.id)

        let unanalyzed = try reading(in: language, reference: reference)
        XCTAssertThrowsError(try check(words, reading: unanalyzed, in: language)) {
            XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, .init(
                path: ["forms", "1", "segments", "0"], reason: "input segment has no morpheme owner"
            ))
        }

        let specified = Reading.Feature.Value.specified("pl")
        let unlinked = try reading(in: language, reference: reference, number: .init(value: specified), analyzed: true)
        XCTAssertThrowsError(try check(words, reading: unlinked, in: language)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", "realization"])
            XCTAssertTrue(($0 as? Grammar.ValidationError)?.reason.contains("incomplete bundle") == true)
        }

        let linked = try reading(in: language, reference: reference,
                                 number: .init(value: specified, realization: .morpheme("ending-use")), analyzed: true)
        let result = try check(words, reading: linked, in: language)
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.reason, .matches)
        XCTAssertEqual(result.cellID, "plural")
        XCTAssertEqual(result.formID, form.id)
        XCTAssertEqual(result.observed, .overt(.init(
            occurrenceID: "ending-use", morphemeID: "plural-s", path: ["morphemes", "2"], phonemeIDs: ["s"],
            spans: [.init(wordIndex: 1, segments: 3..<4)]
        )))
    }
}

private extension AuthoringCompletenessBaselineTests {
    typealias Reading = PreparedGrammaticalReading

    func check(_ words: WordStructure, reading: Reading, in language: Language) throws -> WordStructure.RealizationCheck {
        try words.checkRealization(ruleID: "regular-plural", on: "noun", in: reading, using: language)
    }

    func configuration(in language: Language, words: WordStructure, readings: [Reading] = []) throws -> LanguageConfiguration {
        let description = try LanguageDescription(language: language, words: words, readings: readings)
        return try LanguageConfiguration(entries: [.init(language: language, description: description)])
    }

    func entry(cell: WordEntry.ParadigmCell? = nil, forms: [WordForm] = []) -> WordEntry {
        if let cell {
            return .withParadigm(id: "tak", senses: [], forms: forms, cells: [cell])
        }
        return .init(id: "tak", senses: [], forms: forms)
    }

    func language() throws -> Language {
        // This is an invented variety. The shared fixtures supply placeholder phoneme features.
        let phonemes = ["t", "k", "s"].map(PhonemeFixture.consonant(id:)) + [PhonemeFixture.vowel(id: "a")]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let anchor = try PhonologicalForm(id: "anchor", syllables: [.init(nucleus: ["a"], stress: .unannotated)])
        let plural = try PhonologicalForm(id: "taks", syllables: [
            .init(coda: ["k", "s"], nucleus: ["a"], onset: ["t"], stress: .primary)
        ])
        return try Language(id: "authoring-example", name: "Authoring example",
                            phonologicalForms: [anchor.id: anchor, plural.id: plural], phonology: phonology)
    }

    func pluralCell(formIDs: [String] = []) -> WordEntry.ParadigmCell {
        .init(id: "plural", values: ["number": "pl"], formIDs: formIDs)
    }

    func reading(
        in language: Language, reference: Reading.Word.LexicalReference, number: Reading.Feature? = nil, analyzed: Bool = false
    ) throws -> Reading {
        // The anchor fully covers its own spoken word even when the draft has no spoken noun.
        let forms = reference.formID == nil ? ["anchor"] : ["anchor", "taks"]
        let phrase = try PhonologicalPhrase(id: "sample", forms: forms, boundaries: forms.count == 1 ? [] : [.word])
        let features = number.map { ["number": $0] } ?? [:]
        let words: [Reading.Word] = [.withLexicalReference(id: "noun", reference: reference, features: features), .init(id: "anchor")]
        let anchor = Reading.MorphemeOccurrence(id: "anchor-use", morphemeID: "anchor", grammaticalWordID: "anchor",
                                                spans: [.init(wordIndex: 0, segments: 0..<1)])
        let noun: [Reading.MorphemeOccurrence] = analyzed ? [
            .init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "noun", spans: [.init(wordIndex: 1, segments: 0..<3)]),
            .init(id: "ending-use", morphemeID: "plural-s", grammaticalWordID: "noun", spans: [.init(wordIndex: 1, segments: 3..<4)])
        ] : []
        return .init(id: "draft-reading", languageID: language.id, phrase: phrase, words: words, morphemes: [anchor] + noun)
    }

    func wholeForm() -> WordForm {
        .init(id: "plural", phonologicalFormIDs: ["taks"])
    }

    func words(in language: Language, entry: WordEntry, includesRule: Bool = true) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["sg", "pl"]], morphemes: [
            .init(id: "anchor"), .init(id: "stem"), .withLicensedBundles(id: "plural-s", licensedBundles: [["number": "pl"]])
        ])
        let rule = WordStructure.RealizationRule(id: "regular-plural", category: "number", value: "pl", entryIDs: [entry.id],
                                                 expected: .overt(phonemeIDs: ["s"], morphemeID: "plural-s"))
        return try .withRealizationRules(grammar: grammar, entries: [entry], realizationRules: includesRule ? [rule] : [])
    }
}
