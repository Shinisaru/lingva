import LingvaKit
import XCTest

final class WholeFormCoverageTests: XCTestCase {
    func testAddressIdentityAndOrderAreCheckedInTheSuppliedClaim() throws {
        let fixture = try Fixture()
        let reading = try fixture.reading(forms: ["go", "go"], words: [word("echo", entry: "go", form: "echo")])
        try fixture.words.validateCoverage(of: reading, in: fixture.language, wholeForms: [claim("echo", [0, 1])])

        let prefix = ["wholeForms", "0", "spokenPositions"]
        let cases: [(Claim, [String])] = [
            (claim("echo", []), prefix),
            (claim("missing", [0, 1]), ["wholeForms", "0", "grammaticalWordID"]),
            (claim("echo", [0, 1], readingID: "different-use"), prefix + ["0", "readingID"]),
            (claim("echo", [-1, 1]), prefix + ["0", "wordIndex"]),
            (claim("echo", [0, 2]), prefix + ["1", "wordIndex"]),
            (claim("echo", [0, 0]), prefix + ["1"]),
            (claim("echo", [1, 0]), prefix + ["1"])
        ]
        cases.forEach { claim, path in assertGrammarPath(path, reading, fixture, [claim]) }
    }

    func testCoverageRejectsUncoveredSegmentsAndInvalidSpansBeforeProjection() throws {
        let fixture = try Fixture()
        let words = [word("subject", entry: "she", form: "she"), word("predicate", entry: "go", form: "went")]
        let whole = [claim("predicate", [1])]
        let segmentField = ["morphemes", "0", "spans", "0", "segments"]
        let cases: [(Range<Int>, [String], String)] = [
            (0..<1, ["forms", "0", "segments", "1"], "input segment has no morpheme owner"),
            (0..<3, segmentField, "span extends past the input segments of word 0")
        ]
        try cases.forEach { span, path, reason in
            let reading = try fixture.reading(forms: ["she", "went"], words: words, morphemes: [subject(span)])
            let failure = AnalyzedPhonologicalPhrase.ValidationError(path: path, reason: reason)
            XCTAssertThrowsError(try fixture.words.validateCoverage(of: reading, in: fixture.language, wholeForms: whole)) {
                XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, failure)
            }
            XCTAssertThrowsError(try fixture.words.projectDetailed(reading, in: fixture.language, wholeForms: whole)) {
                XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, failure)
            }
        }

        let empty = try fixture.reading(forms: ["she", "went"], words: words, morphemes: [subject(0..<0)])
        assertGrammarPath(segmentField, empty, fixture, whole)
        let outside = try fixture.reading(forms: ["she", "went"], words: words, morphemes: [subject(0..<1, wordIndex: 2)])
        assertGrammarPath(["morphemes", "0", "spans", "0", "wordIndex"], outside, fixture, whole)
        let overlapping = try fixture.reading(forms: ["she", "went"], words: words, morphemes: [
            subject(0..<2), subject(1..<2, id: "second-subject-use")
        ])
        XCTAssertThrowsError(try fixture.words.validateCoverage(of: overlapping, in: fixture.language, wholeForms: whole)) {
            XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, .init(
                path: ["morphemes", "1", "spans", "0", "segments"], reason: "word 0 segment 1 already has an owner"
            ))
        }

        let unclaimed = try fixture.reading(forms: ["go", "go"], words: [word("first", entry: "go", form: "go")])
        XCTAssertThrowsError(try fixture.words.validateCoverage(
            of: unclaimed, in: fixture.language, wholeForms: [claim("first", [0])]
        )) {
            XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, .init(
                path: ["forms", "1", "segments", "0"], reason: "input segment has no morpheme owner"
            ))
        }
    }

    func testDetailedAndWholeClaimsCannotOverlapOrShareOneGrammaticalWord() throws {
        let fixture = try Fixture()
        let words = [word("subject", entry: "she", form: "she"), word("predicate", entry: "go", form: "went")]
        let reading = try fixture.reading(forms: ["she", "went"], words: words, morphemes: [subject(0..<1)])
        XCTAssertThrowsError(try fixture.words.validateCoverage(
            of: reading, in: fixture.language, wholeForms: [claim("predicate", [0])]
        )) {
            XCTAssertEqual($0 as? Grammar.ValidationError, .init(path: ["wholeForms", "0", "spokenPositions", "0"],
                                                                 reason: "spoken position overlaps a morpheme span"))
        }
        let sameWord = try fixture.reading(forms: ["she", "went"], words: [words[1]], morphemes: [
            .init(id: "m", morphemeID: "she-stem", grammaticalWordID: "predicate", spans: [.init(wordIndex: 0, segments: 0..<2)])
        ])
        assertGrammarPath(["words", "0", "lexicalReference", "formID"], sameWord, fixture, [claim("predicate", [1])],
                          reason: "a whole-form word cannot also supply morpheme spans")
    }

    func testFullyDetailedProjectionStillUsesTheExistingOverlay() throws {
        let fixture = try Fixture()
        let reading = try fixture.reading(forms: ["she"], words: [word("subject", entry: "she", form: "she")],
                                          morphemes: [subject(0..<2)])
        try fixture.words.validateCoverage(of: reading, in: fixture.language, wholeForms: [])
        XCTAssertEqual(
            try fixture.words.projectDetailed(reading, in: fixture.language, wholeForms: []),
            try fixture.words.project(reading, in: fixture.language)
        )
    }

    func testRepeatedIDsAtDistinctPositionsAndReversedWordArray() throws {
        let fixture = try Fixture()
        let reading = try fixture.reading(forms: ["go", "go"], words: [
            word("second", entry: "go", form: "go"), word("first", entry: "go", form: "go")
        ])
        let valid = [claim("second", [1]), claim("first", [0])]
        try fixture.words.validateCoverage(of: reading, in: fixture.language, wholeForms: valid)
        assertProjectionNeedsSegments(index: 0, reading, fixture, valid)
        assertGrammarPath(["wholeForms", "1", "spokenPositions", "0"], reading, fixture, [
            claim("first", [0]), claim("second", [0])
        ], reason: "spoken position already has a whole-form owner")
        assertGrammarPath(["wholeForms", "1", "grammaticalWordID"], reading, fixture, [
            claim("first", [0]), claim("first", [1])
        ])
    }

    func testSelectedCellAndFormCheckOccurrenceFeatures() throws {
        let fixture = try Fixture()
        let selection = Reading.Word.LexicalReference.selectingCell(entryID: "sheep", cellID: "plural", formID: "base")
        let path = ["words", "0", "features", "number", "value"]
        try [nil, .specified("pl"), .unknown, .specified("sg"), .inapplicable].forEach { (value: Reading.Feature.Value?) in
            let features = value.map { ["number": Reading.Feature(value: $0)] } ?? [:]
            let sheep = Reading.Word.withLexicalReference(id: "animal", reference: selection, features: features)
            let reading = try fixture.reading(forms: ["sheep"], words: [sheep])
            let whole = [claim("animal", [0])]
            if value == .specified("sg") || value == .inapplicable {
                assertGrammarPath(path, reading, fixture, whole, reason: "value conflicts with the selected paradigm cell")
            } else {
                try fixture.words.validateCoverage(of: reading, in: fixture.language, wholeForms: whole)
                XCTAssertEqual(reading.words[0].features, features)
            }
        }
        let unlinked = Reading.Word.withLexicalReference(
            id: "animal", reference: .selectingCell(entryID: "sheep", cellID: "plural", formID: "singular-only")
        )
        let unlinkedReading = try fixture.reading(forms: ["sheep"], words: [unlinked])
        assertGrammarPath(["words", "0", "lexicalReference", "formID"], unlinkedReading, fixture, [claim("animal", [0])],
                          reason: "the selected cell does not link this form")
        let contradictory = word("verbal", entry: "go", form: "went", features: ["tense": .init(value: .specified("present"))])
        let went = try fixture.reading(forms: ["went"], words: [contradictory])
        assertGrammarPath(["words", "0", "features", "tense", "value"], went, fixture, [claim("verbal", [0])],
                          reason: "value conflicts with the selected form")
        let syntheticSuffix = word("verbal", entry: "go", form: "went", features: [
            "tense": .init(value: .specified("past"), realization: .morpheme("unprovided-suffix"))
        ])
        let missingMorpheme = try fixture.reading(forms: ["went"], words: [syntheticSuffix])
        assertGrammarPath(["words", "0", "features", "tense", "realization"], missingMorpheme, fixture, [claim("verbal", [0])])
    }

    func testSingleWentAndMixedSheWentKeepDetailedProjectionStrict() throws {
        let fixture = try Fixture()
        let wentWord = word("predicate", entry: "go", form: "went")
        let single = try fixture.reading(forms: ["went"], words: [wentWord])
        try fixture.words.validateCoverage(of: single, in: fixture.language, wholeForms: [claim("predicate", [0])])
        assertProjectionNeedsSegments(index: 0, single, fixture, [claim("predicate", [0])])
        XCTAssertThrowsError(try fixture.words.project(single, in: fixture.language)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["morphemes"])
        }

        let mixed = try fixture.reading(forms: ["she", "went"], words: [
            word("subject", entry: "she", form: "she"), wentWord
        ], morphemes: [subject(0..<2)])
        try fixture.words.validateCoverage(of: mixed, in: fixture.language, wholeForms: [claim("predicate", [1])])
        assertProjectionNeedsSegments(index: 1, mixed, fixture, [claim("predicate", [1])])
        XCTAssertThrowsError(try fixture.words.project(mixed, in: fixture.language)) {
            XCTAssertEqual(($0 as? AnalyzedPhonologicalPhrase.ValidationError)?.path, ["forms", "1", "segments", "0"])
        }
    }

    func testWholeFormRequiresKnownSpeechAndOmittedMembership() throws {
        let fixture = try Fixture()
        let cases: [(String, String)] = [
            ("empty-membership", "whole-form coverage requires omitted morpheme membership"),
            ("unknown-speech", "whole-form coverage requires declared phonological form IDs"),
            ("none-spoken", "phonological forms conflict with the selected form"),
            ("wrong-speech", "phonological forms conflict with the selected form"),
            ("foreign-form", "form does not belong to the selected entry")
        ]
        let path = ["words", "0", "lexicalReference"]
        try cases.forEach { form, reason in
            let reading = try fixture.reading(forms: ["went"], words: [word("predicate", entry: "go", form: form)])
            assertGrammarPath(path + ["formID"], reading, fixture, [claim("predicate", [0])], reason: reason)
        }

        let noReference = try fixture.reading(forms: ["went"], words: [.init(id: "predicate")])
        assertGrammarPath(path, noReference, fixture, [claim("predicate", [0])])
        let noForm = try fixture.reading(forms: ["went"], words: [word("predicate", entry: "go", form: nil)])
        assertGrammarPath(path + ["formID"], noForm, fixture, [claim("predicate", [0])])
        let noSense = Reading.Word.withLexicalReference(id: "predicate", reference: .init(entryID: "go", formID: "went", senseID: "missing"))
        let badSense = try fixture.reading(forms: ["went"], words: [noSense])
        assertGrammarPath(path + ["senseID"], badSense, fixture, [claim("predicate", [0])])
        let wrongEntry = try fixture.reading(forms: ["went"], words: [word("predicate", entry: "wrong", form: "went")])
        assertGrammarPath(path + ["entryID"], wrongEntry, fixture, [claim("predicate", [0])])
    }

    func testWholePositionsMatchTheFullLexicalSequenceAndLanguage() throws {
        let fixture = try Fixture()
        let echo = word("echo", entry: "go", form: "echo")
        let partial = try fixture.reading(forms: ["go"], words: [echo])
        assertGrammarPath(["words", "0", "lexicalReference", "formID"], partial, fixture, [claim("echo", [0])])
        let interleaved = try fixture.reading(forms: ["go", "she", "go"], words: [
            echo, word("subject", entry: "she", form: "she")
        ], morphemes: [subject(0..<2, wordIndex: 1)])
        try fixture.words.validateCoverage(of: interleaved, in: fixture.language, wholeForms: [claim("echo", [0, 2])])
        let ordered = word("pair", entry: "go", form: "ordered-pair")
        let wrongOrder = try fixture.reading(forms: ["went", "go"], words: [ordered])
        assertGrammarPath(["words", "0", "lexicalReference", "formID"], wrongOrder, fixture, [claim("pair", [0, 1])])
        let repeatedIdentity = try fixture.reading(forms: ["go", "go"], words: [echo, echo])
        assertGrammarPath(["words", "1", "id"], repeatedIdentity, fixture, [claim("echo", [0, 1])])
        let foreign = try fixture.reading(forms: ["go"], words: [echo], languageID: "other")
        assertGrammarPath(["languageID"], foreign, fixture, [claim("echo", [0])])
        let otherLanguage = try Language(id: "other", name: "Other", phonologicalForms: fixture.language.phonologicalForms,
                                         phonology: fixture.language.phonology)
        XCTAssertThrowsError(try fixture.words.validateCoverage(of: interleaved, in: otherLanguage, wholeForms: [claim("echo", [0, 2])])) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["languageID"])
        }

        let unknownSpeech = try fixture.reading(forms: ["unrecorded"], words: [echo])
        XCTAssertThrowsError(try fixture.words.validateCoverage(of: unknownSpeech, in: fixture.language, wholeForms: [claim("echo", [0])])) {
            XCTAssertEqual($0 as? LanguageConfigurationError, .invalidField(
                languageID: nil, path: ["forms", "0"], reason: "unknown phonological form with id `unrecorded`"
            ))
        }
    }
}

private extension WholeFormCoverageTests {
    typealias Claim = WordStructure.WholeFormCoverage
    typealias Reading = PreparedGrammaticalReading

    struct Fixture {
        let language: Language
        let words: WordStructure

        init() throws {
            // The IDs suggest the English segments. PhonemeFixture supplies placeholder features.
            let consonants = ["w", "n", "t", "ʃ", "ɡ", "p"].map(PhonemeFixture.consonant(id:))
            let vowels = ["ɛ", "iː", "oʊ"].map(PhonemeFixture.vowel(id:))
            let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: (consonants + vowels).map { ($0.id, $0) }))
            let forms: [PhonologicalForm] = try [
                .init(id: "go", syllables: [.init(nucleus: ["oʊ"], onset: ["ɡ"], stress: .primary)]),
                .init(id: "she", syllables: [.init(nucleus: ["iː"], onset: ["ʃ"], stress: .unannotated)]),
                .init(id: "sheep", syllables: [.init(coda: ["p"], nucleus: ["iː"], onset: ["ʃ"], stress: .primary)]),
                .init(id: "went", syllables: [.init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)])
            ]
            language = try Language(id: "en-coverage", name: "English coverage fixture",
                                    phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }), phonology: phonology)
            let grammar = try Grammar(languageID: language.id, categories: ["tense": ["past", "present"], "number": ["sg", "pl"]],
                                      morphemes: [.init(id: "she-stem")])
            words = try WordStructure(grammar: grammar, entries: [
                .init(id: "go", senses: [], forms: [
                    .init(id: "go", phonologicalFormIDs: ["go"]),
                    .init(id: "went", features: ["tense": .init(value: .specified("past"))], phonologicalFormIDs: ["went"]),
                    .init(id: "echo", phonologicalFormIDs: ["go", "go"]),
                    .init(id: "ordered-pair", phonologicalFormIDs: ["go", "went"]),
                    .init(id: "empty-membership", morphemes: []),
                    .init(id: "unknown-speech"),
                    .init(id: "none-spoken", phonologicalFormIDs: []),
                    .init(id: "wrong-speech", phonologicalFormIDs: ["she"])
                ]),
                .init(id: "she", senses: [], forms: [
                    .init(id: "she", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"])
                ]),
                .withParadigm(id: "sheep", senses: [], forms: [
                    .init(id: "base", phonologicalFormIDs: ["sheep"]),
                    .init(id: "singular-only", phonologicalFormIDs: ["sheep"])
                ], cells: [
                    .init(id: "singular", values: ["number": "sg"], formIDs: ["base", "singular-only"]),
                    .init(id: "plural", values: ["number": "pl"], formIDs: ["base"])
                ])
            ])
        }
    }

    func assertGrammarPath(
        _ path: [String], _ reading: Reading, _ fixture: Fixture, _ whole: [Claim], reason: String? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try fixture.words.validateCoverage(of: reading, in: fixture.language, wholeForms: whole),
                             file: file, line: line) { error in
            let failure = error as? Grammar.ValidationError
            XCTAssertEqual(failure?.path, path, file: file, line: line)
            if let reason { XCTAssertEqual(failure?.reason, reason, file: file, line: line) }
        }
    }

    func assertProjectionNeedsSegments(
        index: Int, _ reading: Reading, _ fixture: Fixture, _ whole: [Claim],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try fixture.words.projectDetailed(reading, in: fixture.language, wholeForms: whole),
                             file: file, line: line) { error in
            XCTAssertEqual(error as? AnalyzedPhonologicalPhrase.ValidationError, .init(
                path: ["forms", String(index)], reason: "whole-form coverage supplies no morpheme segmentation"
            ), file: file, line: line)
        }
    }

    func claim(_ wordID: String, _ indices: [Int], readingID: String = "use") -> Claim {
        .init(grammaticalWordID: wordID, spokenPositions: indices.map { .init(readingID: readingID, wordIndex: $0) })
    }

    func subject(_ span: Range<Int>, wordIndex: Int = 0, id: String = "she-use") -> Reading.MorphemeOccurrence {
        .init(id: id, morphemeID: "she-stem", grammaticalWordID: "subject", spans: [.init(wordIndex: wordIndex, segments: span)])
    }

    func word(_ id: String, entry: String, form: String?, features: [String: Reading.Feature] = [:]) -> Reading.Word {
        .withLexicalReference(id: id, reference: .init(entryID: entry, formID: form), features: features)
    }
}

private extension WholeFormCoverageTests.Fixture {
    func reading(
        forms: [String], words: [WholeFormCoverageTests.Reading.Word],
        morphemes: [WholeFormCoverageTests.Reading.MorphemeOccurrence] = [], languageID: String? = nil
    ) throws -> WholeFormCoverageTests.Reading {
        let phrase = try PhonologicalPhrase(id: "phrase", forms: forms, boundaries: Array(repeating: .word, count: forms.count - 1))
        return .init(id: "use", languageID: languageID ?? language.id, phrase: phrase, words: words, morphemes: morphemes)
    }
}
