import Foundation
import LingvaKit
import XCTest

final class CoverageStorageTests: XCTestCase {
    func testBareEntryPreservesWholeSubjectAndDetailedProjectionRemainsStrict() throws {
        let fixture = try Fixture()
        let reading = try fixture.mixed(wholeSubject: true)
        let claims = [claim("subject", in: reading, at: 0)]
        let entry = try fixture.entry(reading, claims: claims)
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let reopened = try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry))
        let description = try XCTUnwrap(reopened.description)
        let clause = try XCTUnwrap(description.clauseReadings.first)
        let clauses = try XCTUnwrap(description.clauses)
        let words = try XCTUnwrap(description.words)
        XCTAssertEqual(reopened, entry)
        XCTAssertEqual(description.wholeFormsByReadingID, [reading.id: claims])
        XCTAssertEqual(clause.clauses.first?.arguments.first?.realization, .overt(.phrase("subject-phrase")))
        try clauses.validateCoverage(of: clause, in: reopened.language, wholeForms: claims)
        assertDetailedFails(words, reading, reopened.language, claims, at: 0)
    }

    func testConstructionRejectsForeignCoverageAndStaleSharedReadings() throws {
        let fixture = try Fixture()
        let reading = try fixture.mixed()
        let claims = [claim("predicate", in: reading, at: 1)]
        let coverage = [reading.id: claims]
        assertInvalid(fixture.language.id, ["description", "wholeFormsByReadingID", "foreign"], reason: "unknown prepared reading") {
            try LanguageDescription.withWholeFormCoverage(language: fixture.language, words: fixture.words, readings: [reading],
                                                           wholeFormsByReadingID: [reading.id: claims, "foreign": []])
        }

        assertInvalid(fixture.language.id, ["description", "readings", "0", "phrase", "forms", "1"], reason: "no morpheme owner") {
            try LanguageDescription.withWholeFormCoverage(language: fixture.language, words: fixture.words, readings: [reading],
                                                           wholeFormsByReadingID: [reading.id: []])
        }

        // A second reading can independently validate while disagreeing with a registered reading of the same ID.
        let stale = try fixture.mixed(phraseID: "different-phrase")
        let writing = try fixture.writing(stale, claims: claims)
        assertInvalid(fixture.language.id, ["description", "writing", "readingIDs", "0"], reason: "disagrees with prepared reading") {
            try LanguageDescription.withWholeFormCoverage(language: fixture.language, words: fixture.words, readings: [reading],
                                                           writing: writing, wholeFormsByReadingID: coverage)
        }
        assertInvalid(fixture.language.id, ["description", "clauseReadings", "0", "readingID"], reason: "disagrees with prepared reading") {
            try LanguageDescription.withWholeFormCoverage(language: fixture.language, clauses: fixture.clauses, readings: [reading],
                                                           clauseReadings: [fixture.clause(stale)], wholeFormsByReadingID: coverage)
        }
    }

    func testDecodedDamageReportsAuthoredPathsAndPreservesTheLastGoodFile() throws {
        let first = try Fixture(id: "first-variety")
        let fixture = try Fixture(id: "checked-variety")
        let firstReading = try first.mixed(wholeSubject: true)
        let reading = try fixture.mixed()
        let entries = try [
            first.entry(firstReading, claims: [claim("subject", in: firstReading, at: 0)]),
            fixture.entry(reading, claims: [claim("predicate", in: reading, at: 1)])
        ]
        let description = ["data", "1", "description"]
        let storedReading = description + ["readings", "0"]
        let whole = storedReading + ["wholeForms"]
        let position = whole + ["0", "spokenPositions", "0"]
        let span = storedReading + ["morphemes", "0", "spans", "0", "segments"]
        let form = storedReading + ["words", "1", "lexicalReference", "formID"]
        let clauseLink = description + ["clauseReadings", "0", "readingID"]
        let wordOrder = description + ["clauseReadings", "0", "wordOrder"]
        let writingLink = description + ["writing", "links", "0", "spokenFormIDs"]
        let claimRecord: Object = [
            "grammaticalWordID": "predicate", "spokenPositions": [["readingID": reading.id, "wordIndex": 1]]
        ]
        let damages: [(field: [String], value: Any?, path: [String], reason: String)] = [
            (whole, nil, storedReading + ["phrase", "forms", "1"], "no morpheme owner"),
            (whole, [claimRecord, claimRecord], whole + ["1", "grammaticalWordID"], "duplicate whole-form claim"),
            (position + ["readingID"], "foreign", position + ["readingID"], "belongs to another reading"),
            (position + ["wordIndex"], 0, position, "overlaps a morpheme span"),
            (position + ["wordIndex"], 2, position + ["wordIndex"], "outside the phrase"),
            (form, "go", form, "phonological forms conflict with the selected form"),
            (span, [0, 3], span, "span extends past"),
            (clauseLink, "missing-reading", clauseLink, "unknown prepared reading"),
            (wordOrder, ["predicate", "subject"], wordOrder + ["1"], "contradicts the supplied segment order"),
            (writingLink, ["went", "she"], writingLink, "disagrees with the linked reading")
        ]
        try withDirectory { directory in
            let good = directory.appendingPathComponent("good.json")
            let bad = directory.appendingPathComponent("bad.json")
            let original = try save(entries, to: good)
            let source = try object(original)
            try damages.forEach { damage in
                let changed = try XCTUnwrap(replacing(damage.field[...], with: damage.value, in: source) as? Object)
                try JSONSerialization.data(withJSONObject: changed).write(to: bad)
                assertInvalid(fixture.language.id, damage.path, reason: damage.reason) {
                    try LanguageConfiguration.load(from: bad).save(to: good)
                }
                XCTAssertEqual(try Data(contentsOf: good), original)
            }
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, entries)
        }
    }

    func testRepeatedSpokenFormsStayDistinctAtTheirSavedPositions() throws {
        let fixture = try Fixture()
        let reading = try fixture.repeated()
        let claims = [claim("predicate", in: reading, at: 1), claim("subject", in: reading, at: 0)]
        let entry = try fixture.entry(reading, claims: claims)
        try withDirectory { directory in
            let url = directory.appendingPathComponent("repeated.json")
            _ = try save([entry], to: url)
            let reopened = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first)
            let description = try XCTUnwrap(reopened.description)
            let storedReading = try XCTUnwrap(description.readings.first)
            let storedClaims = try XCTUnwrap(description.wholeFormsByReadingID[storedReading.id])
            let words = try XCTUnwrap(description.words)
            let writing = try XCTUnwrap(description.writing)
            XCTAssertEqual(reopened, entry)
            XCTAssertEqual(storedReading.phrase.forms, ["go", "go"])
            XCTAssertEqual(storedClaims, claims)
            XCTAssertEqual(writing.links.first?.spokenFormIDs, ["go", "go"])
            assertDetailedFails(words, storedReading, reopened.language, storedClaims, at: 0)

            let duplicate = [claim("predicate", in: reading, at: 0), claim("subject", in: reading, at: 0)]
            assertInvalid(fixture.language.id, ["description", "readings", "0", "wholeForms", "1", "spokenPositions", "0"],
                          reason: "already has a whole-form owner") {
                try LanguageDescription.withWholeFormCoverage(language: fixture.language, words: words, readings: [reading],
                                                               wholeFormsByReadingID: [reading.id: duplicate])
            }
        }
    }

    func testSharedCoverageIsSavedOnceAndRoundTripsByteForByte() throws {
        let fixture = try Fixture()
        let reading = try fixture.mixed()
        let claims = [claim("predicate", in: reading, at: 1)]
        let entry = try fixture.entry(reading, claims: claims, twoInterpretations: true)
        try withDirectory { directory in
            let url = directory.appendingPathComponent("mixed-reading.json")
            let bytes = try save([entry], to: url)
            let data = try XCTUnwrap(object(bytes)["data"] as? Object)
            let saved = try XCTUnwrap(data["description"] as? Object)
            let records = try XCTUnwrap(saved["readings"] as? [Object])
            let storedClaims = try XCTUnwrap(records.first?["wholeForms"] as? [Object])
            let clauseRecords = try XCTUnwrap(saved["clauseReadings"] as? [Object])
            let writingRecord = try XCTUnwrap(saved["writing"] as? Object)
            XCTAssertEqual(records.count, 1)
            XCTAssertEqual(storedClaims.count, 1)
            XCTAssertEqual(storedClaims.first?["grammaticalWordID"] as? String, "predicate")
            XCTAssertEqual(clauseRecords.map { $0["readingID"] as? String }, [reading.id, reading.id])
            XCTAssertTrue(clauseRecords.allSatisfy { $0["wholeForms"] == nil })
            XCTAssertEqual(writingRecord["readingIDs"] as? [String], [reading.id])
            XCTAssertNil(writingRecord["wholeForms"])
            XCTAssertNil(writingRecord["readings"])

            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, [entry])
            let stored = try XCTUnwrap(reopened.entries.first?.description)
            let words = try XCTUnwrap(stored.words)
            XCTAssertEqual(stored.clauseReadings.map(\.grammarReading), [reading, reading])
            XCTAssertEqual(stored.writing?.readings, [reading])
            XCTAssertEqual(stored.writing?.links(toReadingID: reading.id).count, 2)
            XCTAssertEqual(stored.wholeFormsByReadingID, [reading.id: claims])
            assertDetailedFails(words, reading, fixture.language, claims, at: 1)
            XCTAssertEqual(try save(reopened.entries, to: url), bytes)
        }
    }
}

private extension CoverageStorageTests {
    typealias Claim = WordStructure.WholeFormCoverage
    typealias Object = [String: Any]
    typealias Reading = PreparedGrammaticalReading

    struct Fixture {
        let clauses: ClauseStructure
        let language: Language
        let systems: [WritingSystem]
        let words: WordStructure

        init(id: String = "english-coverage") throws {
            // These phoneme features are placeholders for the supplied segment IDs.
            let consonant = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
            let vowel = Vowel(initialQuality: .init(height: .closeMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
            let sounds = ["w", "n", "t", "ʃ", "ɡ"].map {
                Phoneme(id: $0, kind: .consonant(consonant), phonation: .modal, nasality: .oral, quantity: .unmarked)
            } + ["ɛ", "i", "oʊ"].map {
                Phoneme(id: $0, kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .unmarked)
            }
            let spoken: [PhonologicalForm] = try [
                .init(id: "go", syllables: [.init(nucleus: ["oʊ"], onset: ["ɡ"], stress: .primary)]),
                .init(id: "she", syllables: [.init(nucleus: ["i"], onset: ["ʃ"], stress: .unannotated)]),
                .init(id: "went", syllables: [.init(coda: ["n", "t"], nucleus: ["ɛ"], onset: ["w"], stress: .primary)])
            ]
            let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: sounds.map { ($0.id, $0) }))
            self.language = try Language(id: id, name: "English coverage",
                                         phonologicalForms: Dictionary(uniqueKeysWithValues: spoken.map { ($0.id, $0) }),
                                         phonology: phonology)
            let grammar = try Grammar(languageID: id, categories: ["tense": ["past"]],
                                      morphemes: [.init(id: "she-stem"), .init(id: "went-stem")])
            let past = Reading.Feature(value: .specified("past"))
            let words = try WordStructure(grammar: grammar, entries: [
                .init(id: "go", senses: [], forms: [
                    .init(id: "go", phonologicalFormIDs: ["go"]),
                    .init(id: "went", features: ["tense": past], phonologicalFormIDs: ["went"]),
                    .init(id: "went-detail", features: ["tense": past], morphemes: [.init(id: "stem", morphemeID: "went-stem")],
                          phonologicalFormIDs: ["went"])
                ]),
                .init(id: "she", senses: [], forms: [
                    .init(id: "she", phonologicalFormIDs: ["she"]),
                    .init(id: "she-detail", morphemes: [.init(id: "stem", morphemeID: "she-stem")], phonologicalFormIDs: ["she"])
                ])
            ])
            self.systems = [.init(id: "latin", spellings: [.init(id: "she-went", text: "She went"), .init(id: "repeat", text: "Go, go")])]
            self.words = words
            self.clauses = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [])
        }
    }

    struct Header: Decodable {
        let schemaVersion: Int
    }

    func assertDetailedFails(
        _ words: WordStructure, _ reading: Reading, _ language: Language, _ claims: [Claim], at position: Int,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try words.projectDetailed(reading, in: language, wholeForms: claims), file: file, line: line) { error in
            let failure = error as? AnalyzedPhonologicalPhrase.ValidationError
            XCTAssertEqual(failure?.path, ["forms", String(position)], file: file, line: line)
            XCTAssertTrue(failure?.reason.contains("no morpheme segmentation") == true, file: file, line: line)
        }
    }

    func assertInvalid<Value>(
        _ owner: String, _ path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line,
        _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            switch error {
            case let LanguageConfigurationError.invalidField(languageID, actualPath, actualReason):
                XCTAssertEqual(languageID, owner, file: file, line: line)
                XCTAssertEqual(actualPath, path, file: file, line: line)
                XCTAssertTrue(actualReason.contains(reason), actualReason, file: file, line: line)
            default:
                XCTFail("Expected invalidField at \(path), got \(error)", file: file, line: line)
            }
        }
    }

    func claim(_ wordID: String, in reading: Reading, at position: Int) -> Claim {
        .init(grammaticalWordID: wordID, spokenPositions: [.init(readingID: reading.id, wordIndex: position)])
    }

    func object(_ bytes: Data) throws -> Object {
        try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
    }

    func replacing(_ path: ArraySlice<String>, with replacement: Any?, in value: Any) throws -> Any? {
        guard let field = path.first else { return replacement }
        if var object = value as? Object {
            object[field] = try path.count == 1
                ? replacement : replacing(path.dropFirst(), with: replacement, in: XCTUnwrap(object[field], field))
            return object
        }
        var array = try XCTUnwrap(value as? [Any])
        let index = try XCTUnwrap(Int(field), field)
        let element = try XCTUnwrap(array.indices.contains(index) ? array[index] : nil, field)
        array[index] = try XCTUnwrap(replacing(path.dropFirst(), with: replacement, in: element))
        return array
    }

    func save(_ entries: [LanguageConfiguration.Entry], to url: URL) throws -> Data {
        try LanguageConfiguration(entries: entries).save(to: url)
        let bytes = try Data(contentsOf: url)
        XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, 27)
        return bytes
    }

    func withDirectory(_ operation: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try operation(directory)
    }
}

private extension CoverageStorageTests.Fixture {
    typealias Claim = CoverageStorageTests.Claim
    typealias Reading = CoverageStorageTests.Reading

    func clause(_ reading: Reading, argument: ClauseReading.Member = .phrase("subject-phrase")) -> ClauseReading {
        .init(grammarReading: reading, clauses: [
            .init(id: "clause", predicateWordID: "predicate", phraseID: "sentence", arguments: [
                .init(id: "subject-argument", relationID: "subject", realization: .overt(argument))
            ])
        ], phrases: [
            .init(id: "sentence", members: [.phrase("subject-phrase"), .word("predicate")]),
            .init(id: "subject-phrase", members: [.phrase("inner-subject")], headWordID: "subject"),
            .init(id: "inner-subject", members: [.word("subject")], headWordID: "subject")
        ], wordOrder: ["subject", "predicate"])
    }

    func entry(_ reading: Reading, claims: [Claim], twoInterpretations: Bool = false) throws -> LanguageConfiguration.Entry {
        let clauseReadings = twoInterpretations ? [clause(reading), clause(reading, argument: .word("subject"))] : [clause(reading)]
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: [reading], clauseReadings: clauseReadings,
            writing: writing(reading, claims: claims), wholeFormsByReadingID: [reading.id: claims]
        )
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func mixed(wholeSubject: Bool = false, phraseID: String = "she-went") throws -> Reading {
        let phrase = try PhonologicalPhrase(id: phraseID, forms: ["she", "went"], boundaries: [.word])
        let subject = Reading.Word.withLexicalReference(
            id: "subject", reference: .init(entryID: "she", formID: wholeSubject ? "she" : "she-detail")
        )
        let predicate = Reading.Word.withLexicalReference(
            id: "predicate", reference: .init(entryID: "go", formID: wholeSubject ? "went-detail" : "went")
        )
        let detailed: Reading.MorphemeOccurrence = wholeSubject
            ? .init(id: "went-use", morphemeID: "went-stem", grammaticalWordID: "predicate",
                    spans: [.init(wordIndex: 1, segments: 0..<4)])
            : .init(id: "she-use", morphemeID: "she-stem", grammaticalWordID: "subject",
                    spans: [.init(wordIndex: 0, segments: 0..<2)])
        return .init(id: "utterance", languageID: language.id, phrase: phrase, words: [subject, predicate], morphemes: [detailed])
    }

    func repeated() throws -> Reading {
        let phrase = try PhonologicalPhrase(id: "go-go", forms: ["go", "go"], boundaries: [.word])
        return .init(id: "utterance", languageID: language.id, phrase: phrase, words: ["subject", "predicate"].map {
            .withLexicalReference(id: $0, reference: .init(entryID: "go", formID: "go"))
        }, morphemes: [])
    }

    func writing(_ reading: Reading, claims: [Claim]) throws -> WritingDescription {
        let spelling = reading.phrase.forms == ["go", "go"] ? "repeat" : "she-went"
        let links: [WritingDescription.Link] = [
            .init(id: "spoken-and-reading", systemID: "latin", spellingID: spelling, spokenFormIDs: reading.phrase.forms,
                  grammaticalReadingID: reading.id),
            .init(id: "reading-only", systemID: "latin", spellingID: spelling, grammaticalReadingID: reading.id)
        ]
        return try WritingDescription.withWholeFormCoverage(
            language: language, words: words, systems: systems, readings: [reading], links: links,
            wholeFormsByReadingID: [reading.id: claims]
        )
    }
}
