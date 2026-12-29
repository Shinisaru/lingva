import Foundation
import LingvaKit
import XCTest

final class LexemeFormBaselineTests: XCTestCase {
    func testDistinctReadUsesCanShareOneStoredForm() throws {
        let form = WordForm(id: "read-red", phonologicalFormIDs: ["red"])
        let entry = WordEntry(id: "read", senses: [], forms: [form])
        let words = try structure(categories: ["verb-form": ["past", "past-participle"]], entries: [entry])
        let reference = Reference(entryID: entry.id, formID: form.id)
        let past = try reading("I read it yesterday", reference: reference, spoken: "red",
                               features: ["verb-form": .init(value: .specified("past"))])
        let participle = try reading("I have read it", reference: reference, spoken: "red",
                                     features: ["verb-form": .init(value: .specified("past-participle"))])
        let undecided = try reading("read, context missing", reference: reference, spoken: "red")
        let pastOnly = WordStructure.FeatureRule(id: "past-use", require: "verb-form", allowedValues: ["past"])
        let cases: [(PreparedGrammaticalReading, Feature.Value?, WordStructure.FeatureCheck.Outcome)] = [
            (past, .specified("past"), .fits),
            (participle, .specified("past-participle"), .conflicts),
            (undecided, nil, .insufficientInformation)
        ]
        XCTAssertNotEqual(past.id, participle.id)
        XCTAssertEqual(past.phrase.forms, participle.phrase.forms)
        XCTAssertEqual(words.entries.first?.forms, [form])
        try cases.forEach { sample, expected, outcome in
            XCTAssertEqual(sample.words.first?.lexicalReference, reference)
            let result = try words.checkFeatures(pastOnly, on: "word", in: sample)
            XCTAssertEqual(result.outcome, outcome)
            XCTAssertEqual(result.requirement.evidence.occurrence.feature?.value, expected)
            let stored = try XCTUnwrap(result.requirement.evidence.form)
            XCTAssertNil(stored.feature)
        }
    }

    func testForeignFormAndContradictoryValueHaveDistinctPaths() throws {
        let words = try mouseStructure()
        let foreign = try reading("foreign", reference: .init(entryID: "rat", formID: "mice"), spoken: "mice")
        let contradictory = try reading("contradictory", reference: .init(entryID: "mouse", formID: "mice"), spoken: "mice",
                                        features: ["number": .init(value: .specified("singular"))])

        XCTAssertThrowsError(try words.validate(foreign)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
        }
        XCTAssertThrowsError(try words.checkFeatures(.init(id: "number", require: "number"), on: "word", in: contradictory)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "features", "number", "value"])
        }
    }

    func testIrregularMouseFormsKeepOneEntryAndLocalFormIDs() throws {
        let words = try mouseStructure()
        let mouse = try XCTUnwrap(words.entries.first { $0.id == "mouse" })
        let rat = try XCTUnwrap(words.entries.first { $0.id == "rat" })
        XCTAssertEqual(mouse.forms.map(\.id), ["base", "mice"])
        XCTAssertEqual(rat.forms.map(\.id), ["base"])
        let cases = [
            ("mouse", "base", "mouse", "singular", "0", "0"),
            ("mouse", "mice", "mice", "plural", "0", "1"),
            ("rat", "base", "rat", "singular", "1", "0")
        ]
        let rule = WordStructure.FeatureRule(id: "number", require: "number")
        try cases.forEach { entryID, formID, spoken, value, entryIndex, formIndex in
            let sample = try reading(spoken, reference: .init(entryID: entryID, formID: formID), spoken: spoken)
            let result = try words.checkFeatures(rule, on: "word", in: sample)
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.requirement.evidence.value, .specified(value))
            XCTAssertEqual(result.requirement.evidence.form?.path, ["entries", entryIndex, "forms", formIndex, "features", "number"])
            XCTAssertNil(result.requirement.evidence.occurrence.feature)
        }
    }

    func testPastVariantsRemainSeparateSelectableForms() throws {
        let forms = ["learned", "learnt"].map { id in
            WordForm(id: id, features: ["tense": .init(value: .specified("past"))], phonologicalFormIDs: [id])
        }
        let entry = WordEntry(id: "learn", senses: [], forms: forms)
        let words = try structure(categories: ["tense": ["past"]], entries: [entry])
        let rule = WordStructure.FeatureRule(id: "past", require: "tense", allowedValues: ["past"])
        XCTAssertEqual(words.entries.first?.forms.map(\.id), ["learned", "learnt"])
        try forms.enumerated().forEach { index, form in
            let sample = try reading(form.id, reference: .init(entryID: entry.id, formID: form.id), spoken: form.id)
            let result = try words.checkFeatures(rule, on: "word", in: sample)
            XCTAssertEqual(sample.words.first?.lexicalReference?.formID, form.id)
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.requirement.evidence.form?.path, ["entries", "0", "forms", String(index), "features", "tense"])
        }

        let entryOnly = try reading("entry-only", reference: .init(entryID: entry.id), spoken: "learnt")
        let undecided = try words.checkFeatures(rule, on: "word", in: entryOnly)
        XCTAssertEqual(undecided.outcome, .insufficientInformation)
        XCTAssertNil(undecided.requirement.evidence.form)
        XCTAssertNil(entryOnly.words.first?.lexicalReference?.formID)
    }

    func testSheepKeepsOneFormAcrossSingularAndPluralContexts() throws {
        let form = WordForm(id: "sheep", phonologicalFormIDs: ["sheep"])
        let entry = WordEntry(id: "sheep", senses: [], forms: [form])
        let words = try structure(categories: ["number": ["singular", "plural"]], entries: [entry])
        let reference = Reference(entryID: entry.id, formID: form.id)
        let rule = WordStructure.FeatureRule(id: "number", require: "number")
        let contexts: [(String, Feature.Value?, WordStructure.FeatureCheck.Outcome)] = [
            ("one sheep", .specified("singular"), .fits),
            ("two sheep", .specified("plural"), .fits),
            ("sheep without context", nil, .insufficientInformation),
            ("sheep with uncertain count", .unknown, .insufficientInformation)
        ]
        try contexts.forEach { context, value, outcome in
            // The context labels describe authored analyses. The phrase contains only the target noun.
            let supplied = value.map { ["number": Feature(value: $0)] } ?? [:]
            let sample = try reading(context, reference: reference, spoken: "sheep", features: supplied)
            let result = try words.checkFeatures(rule, on: "word", in: sample)
            XCTAssertEqual(result.outcome, outcome)
            XCTAssertEqual(result.requirement.evidence.value, value)
            XCTAssertEqual(result.requirement.evidence.occurrence.feature?.value, value)
            XCTAssertEqual(sample.words.first?.lexicalReference, reference)
            let stored = try XCTUnwrap(result.requirement.evidence.form)
            XCTAssertNil(stored.feature)
        }
        XCTAssertEqual(words.entries.first?.forms, [form])
    }

    func testWentCanBeStoredWithoutAnAnalysisAndProjectionStillNeedsCoverage() throws {
        let go = WordForm(id: "go", phonologicalFormIDs: ["go"])
        let went = WordForm(id: "went", features: ["tense": .init(value: .specified("past"))], phonologicalFormIDs: ["went"])
        let entry = WordEntry(id: "go", senses: [], forms: [go, went])
        let words = try structure(categories: ["tense": ["past"]], entries: [entry])
        let language = try projectionLanguage()
        let description = try LanguageDescription(language: language, words: words)
        let stored = try LanguageConfiguration.Entry(language: language, description: description)
        let reopened = try JSONDecoder().decode(LanguageConfiguration.Entry.self, from: JSONEncoder().encode(stored))
        let lexicon = try XCTUnwrap(reopened.description?.words)
        XCTAssertEqual(lexicon.entries, [entry])
        let storedWent = try XCTUnwrap(lexicon.entries.first?.forms.last)
        XCTAssertEqual(storedWent.phonologicalFormIDs, ["went"])
        XCTAssertNil(storedWent.morphemes)
        XCTAssertEqual(storedWent.features["tense"]?.realization, .unasserted)

        let reference = Reference(entryID: entry.id, formID: went.id)
        let unsegmented = try reading("unsegmented", reference: reference, spoken: "went", coverage: nil)
        XCTAssertThrowsError(try lexicon.validate(unsegmented)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["morphemes"])
        }
        XCTAssertThrowsError(try lexicon.project(unsegmented, in: reopened.language)) { error in
            XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["morphemes"])
        }

        let partial = try reading("partial", reference: reference, spoken: "went")
        try lexicon.validate(partial)
        XCTAssertThrowsError(try lexicon.project(partial, in: reopened.language)) { error in
            XCTAssertEqual((error as? AnalyzedPhonologicalPhrase.ValidationError)?.path, ["forms", "0", "segments", "1"])
        }

        // A caller can supply a whole-stem contribution in this reading without asserting a past exponent.
        let covered = try reading("covered", reference: reference, spoken: "went", coverage: 0..<4)
        let projection = try lexicon.project(covered, in: reopened.language)
        XCTAssertEqual(projection.analysis.phrase.forms, ["went"])
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["stem-use"])
        XCTAssertEqual(projection.analysis.morphemes.first?.spans, [.init(wordIndex: 0, segments: 0..<4)])
        let past = try lexicon.checkFeatures(.init(id: "past", require: "tense"), on: "word", in: covered)
        XCTAssertEqual(past.outcome, .fits)
        XCTAssertEqual(past.requirement.evidence.form?.feature, .init(value: .specified("past"), realization: .unasserted))
        XCTAssertNil(past.requirement.evidence.occurrence.feature)
    }
}

private extension LexemeFormBaselineTests {
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Reference = PreparedGrammaticalReading.Word.LexicalReference

    func mouseStructure() throws -> WordStructure {
        try structure(categories: ["number": ["singular", "plural"]], entries: [
            .init(id: "mouse", senses: [], forms: [
                .init(id: "base", features: ["number": .init(value: .specified("singular"))], phonologicalFormIDs: ["mouse"]),
                .init(id: "mice", features: ["number": .init(value: .specified("plural"))], phonologicalFormIDs: ["mice"])
            ]),
            .init(id: "rat", senses: [], forms: [
                .init(id: "base", features: ["number": .init(value: .specified("singular"))], phonologicalFormIDs: ["rat"])
            ])
        ])
    }

    func projectionLanguage() throws -> Language {
        // Segment identities are illustrative. PhonemeFixture supplies placeholder features.
        let phonemes = ["ɡ", "w", "n", "t"].map(PhonemeFixture.consonant(id:)) + ["oʊ", "ɛ"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let go = try PhonologicalForm(id: "go", syllables: [.init(nucleus: ["oʊ"], onset: ["ɡ"], stress: .primary)])
        let went = try PhonologicalForm(
            id: "went", syllables: [.init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)]
        )
        return try Language(id: "lexeme-baseline", name: "English examples", phonologicalForms: [go.id: go, went.id: went],
                            phonology: phonology)
    }

    func reading(
        _ id: String, reference: Reference, spoken: String, features: [String: Feature] = [:], coverage: Range<Int>? = 0..<1
    ) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "word-phrase", forms: [spoken], boundaries: [])
        let word = PreparedGrammaticalReading.Word.withLexicalReference(id: "word", reference: reference, features: features)
        let occurrences = coverage.map { span in
            [PreparedGrammaticalReading.MorphemeOccurrence(
                id: "stem-use", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: span)]
            )]
        } ?? []
        return .init(id: id, languageID: "lexeme-baseline", phrase: phrase, words: [word], morphemes: occurrences)
    }

    func structure(categories: [String: Set<String>], entries: [WordEntry]) throws -> WordStructure {
        let grammar = try Grammar(languageID: "lexeme-baseline", categories: categories, morphemes: [.init(id: "stem")])
        return try WordStructure(grammar: grammar, entries: entries)
    }
}
