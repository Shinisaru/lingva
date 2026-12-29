import LingvaKit
import XCTest

final class WholeFormReadingsTests: XCTestCase {
    func testCoverageErrorsReachClauseAndWritingBeforeUse() throws {
        let fixture = try Fixture()
        let valid = try fixture.mixed()
        let whole = claim("predicate", in: valid, at: [1])
        let repeated = try fixture.repeated()
        let tests: [(reading: Reading, claims: [Claim], failure: Failure)] = [
            (try fixture.mixed(subjectSpan: 0..<1), [whole], .init(
                path: ["forms", "0", "segments", "1"], reason: "input segment has no morpheme owner"
            )),
            (try fixture.mixed(subjectSpan: 0..<3), [whole], .init(
                path: ["morphemes", "0", "spans", "0", "segments"], reason: "span extends past the input segments of word 0"
            )),
            (valid, [claim("predicate", in: valid, at: [0])], .init(
                path: ["wholeForms", "0", "spokenPositions", "0"], reason: "spoken position overlaps a morpheme span"
            )),
            (valid, [claim("predicate", in: valid, at: [Int.max])], .init(
                path: ["wholeForms", "0", "spokenPositions", "0", "wordIndex"], reason: "spoken position is outside the phrase"
            )),
            (valid, [.init(grammaticalWordID: "predicate", spokenPositions: [.init(readingID: "foreign", wordIndex: 1)])], .init(
                path: ["wholeForms", "0", "spokenPositions", "0", "readingID"], reason: "spoken position belongs to another reading"
            )),
            (repeated, [claim("subject", in: repeated, at: [0]), claim("predicate", in: repeated, at: [0])], .init(
                path: ["wholeForms", "1", "spokenPositions", "0"], reason: "spoken position already has a whole-form owner"
            ))
        ]
        try tests.forEach { reading, claims, failure in
            let clause = clauseReading(reading, order: ["unknown-word"])
            XCTAssertThrowsError(try fixture.clauses.validateCoverage(of: clause, in: fixture.language, wholeForms: claims)) {
                if let error = $0 as? Grammar.ValidationError {
                    XCTAssertEqual(Failure(path: error.path, reason: error.reason), failure)
                } else {
                    let error = $0 as? AnalyzedPhonologicalPhrase.ValidationError
                    XCTAssertEqual(error.map { Failure(path: $0.path, reason: $0.reason) }, failure)
                }
            }
            assertWritingError(["readings", "0"] + failure.path, reading, fixture, claims, [link(readingID: "wrong-link")],
                               reason: failure.reason)
        }
    }

    func testDetailedReadingStillPassesBothOriginalRoutes() throws {
        let fixture = try Fixture()
        let reading = try fixture.detailed()
        let clause = clauseReading(reading)
        let links = [link(readingID: reading.id, forms: reading.phrase.forms)]
        try fixture.clauses.validate(clause)
        try fixture.clauses.validateCoverage(of: clause, in: fixture.language, wholeForms: [])
        let writing = try WritingDescription(language: fixture.language, words: fixture.words, systems: fixture.systems,
                                             readings: [reading], links: links)
        XCTAssertEqual(writing.links(toReadingID: reading.id), links)
        try validateLinks(links, reading, fixture, [])
    }

    func testInterleavedWholeFormUsesItsFullSpokenExtent() throws {
        let fixture = try Fixture()
        let phrase = try PhonologicalPhrase(id: "interleaved", forms: ["go", "she", "go", "go"],
                                            boundaries: [.word, .word, .word])
        let reading = Reading(id: "interleaved-use", languageID: fixture.language.id, phrase: phrase, words: [
            .withLexicalReference(id: "subject", reference: .init(entryID: "she", formID: "she")),
            .withLexicalReference(id: "predicate", reference: .init(entryID: "go", formID: "go-pair")),
            .withLexicalReference(id: "last", reference: .init(entryID: "go", formID: "go"))
        ], morphemes: [
            .init(id: "middle-use", morphemeID: "she-stem", grammaticalWordID: "subject",
                  spans: [.init(wordIndex: 1, segments: 0..<2)])
        ])
        let whole = [claim("predicate", in: reading, at: [0, 2]), claim("last", in: reading, at: [3])]
        // Overlapping extents allow either order for the two interleaved words.
        try [["predicate", "subject", "last"], ["subject", "predicate", "last"]].forEach { order in
            try fixture.clauses.validateCoverage(of: clauseReading(reading, order: order), in: fixture.language, wholeForms: whole)
        }
        assertClauseError(["wordOrder", "1"], clauseReading(reading, order: ["last", "predicate", "subject"]), fixture, whole)
    }

    func testMixedSheWentValidatesClauseAndReadingLinksWithStrictProjection() throws {
        let fixture = try Fixture()
        let reading = try fixture.mixed()
        let clause = clauseReading(reading)
        let claims = [claim("predicate", in: reading, at: [1])]
        try fixture.clauses.validateCoverage(of: clause, in: fixture.language, wholeForms: claims)
        try validateLinks([
            link(readingID: reading.id, forms: ["she", "went"]),
            link(id: "reading-only", readingID: reading.id)
        ], reading, fixture, claims)

        XCTAssertThrowsError(try fixture.words.projectDetailed(reading, in: fixture.language, wholeForms: claims)) {
            XCTAssertEqual(($0 as? AnalyzedPhonologicalPhrase.ValidationError)?.path, ["forms", "1"])
        }
        let links = [link(readingID: reading.id)]
        XCTAssertThrowsError(try WritingDescription(language: fixture.language, words: fixture.words, systems: fixture.systems,
                                                     readings: [reading], links: links)) {
            XCTAssertEqual(($0 as? WritingDescription.ValidationError)?.path, ["readings", "0", "forms", "1", "segments", "0"])
        }
        XCTAssertThrowsError(try fixture.clauses.validate(clause)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
        }
    }

    func testRepeatedSpeechIDsKeepDistinctPositionsAndAuthoredOrder() throws {
        let fixture = try Fixture()
        let reading = try fixture.repeated()
        let claims = [claim("predicate", in: reading, at: [1]), claim("subject", in: reading, at: [0])]
        try fixture.clauses.validateCoverage(of: clauseReading(reading), in: fixture.language, wholeForms: claims)
        try validateLinks([link(readingID: reading.id, forms: ["go", "go"])], reading, fixture, claims)
        assertWritingError(["links", "0", "spokenFormIDs"], reading, fixture, claims, [link(readingID: reading.id, forms: ["go"])])
        assertClauseError(["wordOrder", "1"], clauseReading(reading, order: ["predicate", "subject"]), fixture, claims)
        assertClauseError(["wordOrder"], clauseReading(reading, order: ["subject"]), fixture, claims)
        assertClauseError(["wordOrder", "1"], clauseReading(reading, order: ["subject", "subject"]), fixture, claims)
        try fixture.clauses.validateCoverage(of: clauseReading(reading, order: nil), in: fixture.language, wholeForms: claims)
    }

    func testWholeSubjectSupportsWordAndNestedPhraseMembership() throws {
        let fixture = try Fixture()
        let reading = try fixture.mixed(wholeSubject: true)
        let whole = [claim("subject", in: reading, at: [0])]
        let argumentPath = ["clauses", "0", "arguments", "0"]
        let direct = clauseReading(reading, argument: .word("subject"), features: ["number": .specified("sg")])
        try fixture.clauses.validateCoverage(of: direct, in: fixture.language, wholeForms: whole)
        try fixture.clauses.validateCoverage(of: clauseReading(reading, argument: .phrase("np")), in: fixture.language,
                                            wholeForms: whole)
        try validateLinks([link(readingID: reading.id)], reading, fixture, whole)
        assertClauseError(argumentPath + ["features", "number"],
                          clauseReading(reading, argument: .word("subject"), features: ["number": .specified("pl")]), fixture, whole)
        assertClauseError(["wordOrder", "1"], clauseReading(reading, order: ["predicate", "subject"]), fixture, whole)

        let outside = [
            ClauseReading.Phrase(id: "root", members: [.word("predicate")]),
            .init(id: "np", members: [.word("subject")], headWordID: "subject")
        ]
        assertClauseError(argumentPath + ["realization"], clauseReading(reading, phrases: outside), fixture, whole,
                          reason: "argument is outside the clause phrase")
        let unexpressed = [
            ClauseReading.Phrase(id: "root", members: [.word("predicate"), .phrase("np")]),
            .init(id: "np", members: [.word("silent")], headWordID: "silent")
        ]
        assertClauseError(argumentPath + ["realization"], clauseReading(reading, phrases: unexpressed), fixture, whole,
                          reason: "unknown phrase or phrase without overt words")
        assertClauseError(argumentPath + ["realization"], clauseReading(reading, argument: .word("silent")), fixture, whole,
                          reason: "unknown or unexpressed word")
    }

    func testWritingRejectsWrongReadingLinkSpokenSequenceAndSpelling() throws {
        let fixture = try Fixture()
        let reading = try fixture.mixed()
        let whole = [claim("predicate", in: reading, at: [1])]
        let checks: [(WritingDescription.Link, String)] = [
            (link(readingID: "other", forms: ["she", "went"]), "grammaticalReadingID"),
            (link(readingID: nil, forms: ["she", "went"]), "grammaticalReadingID"),
            (link(readingID: reading.id, forms: ["went", "she"]), "spokenFormIDs"),
            (link(readingID: reading.id, forms: []), "spokenFormIDs"),
            (link(readingID: reading.id, spelling: "missing"), "spellingID"),
            (link(readingID: reading.id, system: "missing"), "systemID")
        ]
        checks.forEach { candidate, field in
            assertWritingError(["links", "0", field], reading, fixture, whole, [candidate])
        }
        assertWritingError(["links", "0", "spokenFormIDs", "1"], reading, fixture, whole, [
            link(readingID: reading.id, forms: ["she", "missing"])
        ])
        let first = link(readingID: reading.id)
        assertWritingError(["links", "1", "id"], reading, fixture, whole, [first, first])
        let foreign = try Language(id: "foreign", name: "Foreign", phonologicalForms: fixture.language.phonologicalForms,
                                   phonology: fixture.language.phonology)
        XCTAssertThrowsError(try WritingDescription.validateReadingLinks(
            [first], to: reading, in: foreign, words: fixture.words, systems: fixture.systems, wholeForms: whole
        )) {
            XCTAssertEqual(($0 as? WritingDescription.ValidationError)?.path, ["words", "languageID"])
        }
    }
}

private extension WholeFormReadingsTests {
    typealias Claim = WordStructure.WholeFormCoverage

    struct Failure: Equatable {
        let path: [String]
        let reason: String
    }

    struct Fixture {
        let clauses: ClauseStructure
        let language: Language
        let systems: [WritingSystem]
        let words: WordStructure

        init() throws {
            // PhonemeFixture supplies placeholder features for these segment IDs.
            let sounds = ["w", "n", "t", "ʃ", "ɡ"].map(PhonemeFixture.consonant(id:)) +
                ["ɛ", "i", "oʊ"].map(PhonemeFixture.vowel(id:))
            let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: sounds.map { ($0.id, $0) }))
            let forms: [PhonologicalForm] = try [
                .init(id: "go", syllables: [.init(nucleus: ["oʊ"], onset: ["ɡ"], stress: .primary)]),
                .init(id: "she", syllables: [.init(nucleus: ["i"], onset: ["ʃ"], stress: .unannotated)]),
                .init(id: "went", syllables: [.init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)])
            ]
            let variety = try Language(id: "clause-coverage", name: "English coverage",
                                       phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                                       phonology: phonology)
            let grammar = try Grammar(languageID: variety.id, categories: ["number": ["sg", "pl"], "tense": ["past"]],
                                      morphemes: [.init(id: "she-stem"), .init(id: "went-stem")])
            let past = Reading.Feature(value: .specified("past"))
            let lexicon = try WordStructure(grammar: grammar, entries: [
                .init(id: "go", senses: [], forms: [
                    .init(id: "go", phonologicalFormIDs: ["go"]),
                    .init(id: "go-pair", phonologicalFormIDs: ["go", "go"]),
                    .init(id: "went", features: ["tense": past], phonologicalFormIDs: ["went"]),
                    .init(id: "went-detail", features: ["tense": past], morphemes: [.init(id: "stem", morphemeID: "went-stem")],
                          phonologicalFormIDs: ["went"])
                ]),
                .withParadigm(id: "she", senses: [], forms: [
                    .init(id: "she", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"]),
                    .init(id: "she-whole", phonologicalFormIDs: ["she"])
                ], cells: [.init(id: "singular", values: ["number": "sg"], formIDs: ["she", "she-whole"])])
            ])
            clauses = try ClauseStructure(words: lexicon, relationIDs: ["subject"], roleIDs: [])
            language = variety
            systems = [.init(id: "latin", spellings: [.init(id: "words", text: "Supplied spelling")])]
            words = lexicon
        }
    }

    typealias Reading = PreparedGrammaticalReading

    func assertClauseError(
        _ path: [String], _ reading: ClauseReading, _ fixture: Fixture, _ claims: [Claim], reason: String? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try fixture.clauses.validateCoverage(of: reading, in: fixture.language, wholeForms: claims),
                             file: file, line: line) { error in
            let failure = error as? Grammar.ValidationError
            XCTAssertEqual(failure?.path, path, file: file, line: line)
            if let reason { XCTAssertEqual(failure?.reason, reason, file: file, line: line) }
        }
    }

    func assertWritingError(
        _ path: [String], _ reading: Reading, _ fixture: Fixture, _ claims: [Claim], _ links: [WritingDescription.Link],
        reason: String? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try validateLinks(links, reading, fixture, claims), file: file, line: line) { error in
            let failure = error as? WritingDescription.ValidationError
            XCTAssertEqual(failure?.path, path, file: file, line: line)
            if let reason { XCTAssertEqual(failure?.reason, reason, file: file, line: line) }
        }
    }

    func claim(_ wordID: String, in reading: Reading, at indices: [Int]) -> Claim {
        .init(grammaticalWordID: wordID, spokenPositions: indices.map { .init(readingID: reading.id, wordIndex: $0) })
    }

    func clauseReading(
        _ reading: Reading, argument: ClauseReading.Member = .phrase("np"),
        features: [String: Reading.Feature.Value] = [:], order: [String]? = ["subject", "predicate"],
        phrases: [ClauseReading.Phrase] = [
            .init(id: "root", members: [.word("predicate"), .phrase("np")]),
            .init(id: "np", members: [.phrase("inner")], headWordID: "subject"),
            .init(id: "inner", members: [.word("subject")], headWordID: "subject")
        ]
    ) -> ClauseReading {
        .init(grammarReading: reading, clauses: [
            .init(id: "clause", predicateWordID: "predicate", phraseID: "root", arguments: [
                .init(id: "subject-argument", relationID: "subject", realization: .overt(argument), features: features)
            ])
        ], phrases: phrases, wordOrder: order)
    }

    func link(
        id: String = "spelling-link", readingID: String?, forms: [String]? = nil, spelling: String = "words", system: String = "latin"
    ) -> WritingDescription.Link {
        .init(id: id, systemID: system, spellingID: spelling, spokenFormIDs: forms, grammaticalReadingID: readingID)
    }

    func validateLinks(_ links: [WritingDescription.Link], _ reading: Reading, _ fixture: Fixture, _ claims: [Claim]) throws {
        try WritingDescription.validateReadingLinks(links, to: reading, in: fixture.language, words: fixture.words,
                                                    systems: fixture.systems, wholeForms: claims)
    }
}

private extension WholeFormReadingsTests.Fixture {
    typealias Reading = WholeFormReadingsTests.Reading

    func detailed() throws -> Reading {
        try sheWent(subjectIsWhole: false, predicateIsWhole: false, subjectSpan: 0..<2)
    }

    func mixed(wholeSubject: Bool = false, subjectSpan: Range<Int> = 0..<2) throws -> Reading {
        try sheWent(subjectIsWhole: wholeSubject, predicateIsWhole: !wholeSubject, subjectSpan: subjectSpan)
    }

    func repeated() throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "repeat", forms: ["go", "go"], boundaries: [.word])
        return .init(id: "repeat-use", languageID: language.id, phrase: phrase, words: ["predicate", "subject"].map {
            .withLexicalReference(id: $0, reference: .init(entryID: "go", formID: "go"))
        }, morphemes: [])
    }

    func sheWent(subjectIsWhole: Bool, predicateIsWhole: Bool, subjectSpan: Range<Int>) throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "she-went", forms: ["she", "went"], boundaries: [.word])
        let predicate = Reading.Word.withLexicalReference(
            id: "predicate", reference: .init(entryID: "go", formID: predicateIsWhole ? "went" : "went-detail")
        )
        let subject = Reading.Word.withLexicalReference(id: "subject", reference: .selectingCell(
            entryID: "she", cellID: "singular", formID: subjectIsWhole ? "she-whole" : "she"
        ))
        var spans: [Reading.MorphemeOccurrence] = []
        if !subjectIsWhole {
            spans.append(.init(id: "subject-use", morphemeID: "she-stem", grammaticalWordID: "subject",
                               spans: [.init(wordIndex: 0, segments: subjectSpan)]))
        }
        if !predicateIsWhole {
            spans.append(.init(id: "predicate-use", morphemeID: "went-stem", grammaticalWordID: "predicate",
                               spans: [.init(wordIndex: 1, segments: 0..<4)]))
        }
        return .init(id: "she-went-use", languageID: language.id, phrase: phrase, words: [predicate, subject, .init(id: "silent")],
                     morphemes: spans)
    }
}
