import Foundation
import LingvaKit
import XCTest

final class RealizationExceptionSaveProtectionTests: XCTestCase {
    func testDirectEntryRoundTripsAnUnusedException() throws {
        let original = try mouseEntry(effect: .additional)
        let words = try XCTUnwrap(original.description?.words)
        let description = try LanguageDescription(language: original.language, words: words)
        let entry = try LanguageConfiguration.Entry(language: original.language, description: description)
        let encoded = try JSONEncoder().encode(entry)
        let reopened = try JSONDecoder().decode(LanguageConfiguration.Entry.self, from: encoded)

        XCTAssertEqual(reopened, entry)
        XCTAssertEqual(reopened.description?.words?.realizationExceptions["mouse-plural"]?.effect, .additional)
        XCTAssertEqual(reopened.description?.readings, [])
    }

    func testEmptyExceptionCollectionPreservesVersion25Bytes() throws {
        let baseline = try version25Entry(id: "version-25")
        let words = try XCTUnwrap(baseline.description?.words)
        let compatibleWords = try WordStructure.withRealizationExceptions(
            grammar: words.grammar, entries: words.entries, featureRules: Array(words.featureRules.values),
            realizationRules: [], realizationExceptions: []
        )
        let description = try LanguageDescription(language: baseline.language, words: compatibleWords)
        let compatible = try LanguageConfiguration.Entry(language: baseline.language, description: description)

        try withDirectory { directory in
            let baselineBytes = try save([baseline], version: 25, to: directory.appendingPathComponent("baseline.json"))
            let compatibleURL = directory.appendingPathComponent("compatible.json")
            XCTAssertEqual(try save([compatible], version: 25, to: compatibleURL), baselineBytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: compatibleURL).entries, [baseline])
        }
    }

    func testMixedFileRoundTripsClauseSuppliedExceptionsAndReportsBadReferences() throws {
        let first = try version25Entry(id: "first-variety")
        let authored = try mouseEntry()
        let description = try XCTUnwrap(authored.description)
        let words = try XCTUnwrap(description.words)
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let savedDescription = try LanguageDescription(language: authored.language, clauses: clauses, readings: description.readings)
        let second = try LanguageConfiguration.Entry(language: authored.language, description: savedDescription)

        try withDirectory { directory in
            let destination = directory.appendingPathComponent("mixed.json")
            let bytes = try save([first, second], version: 26, to: destination)
            let reopened = try LanguageConfiguration.load(from: destination)
            XCTAssertEqual(reopened.entries, [first, second])
            XCTAssertEqual(reopened.entries[1].description?.clauses?.words.realizationExceptions, words.realizationExceptions)

            try ["cellID", "formID", "ruleID"].forEach { field in
                var root = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
                var entries = try XCTUnwrap(root["data"] as? [[String: Any]])
                var description = try XCTUnwrap(entries[1]["description"] as? [String: Any])
                var words = try XCTUnwrap(description["words"] as? [String: Any])
                var exceptions = try XCTUnwrap(words["realizationExceptions"] as? [[String: Any]])
                guard exceptions.indices.contains(1) else {
                    XCTFail("Expected both authored exceptions")
                    return
                }
                XCTAssertEqual(exceptions[1]["id"] as? String, "mouse-plural")
                exceptions[1][field] = "absent"
                words["realizationExceptions"] = exceptions
                description["words"] = words
                entries[1]["description"] = description
                root["data"] = entries
                let malformed = directory.appendingPathComponent("malformed-\(field).json")
                try JSONSerialization.data(withJSONObject: root).write(to: malformed)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: malformed)) { error in
                    switch error {
                    case let LanguageConfigurationError.invalidField(languageID, path, _):
                        XCTAssertEqual(languageID, authored.language.id)
                        XCTAssertEqual(path, ["data", "1", "description", "words", "realizationExceptions", "1", field])
                    default:
                        XCTFail("Expected an indexed invalidField for \(field), got \(error)")
                    }
                }
            }

            XCTAssertEqual(try Data(contentsOf: destination), bytes)
            XCTAssertEqual(try save(reopened.entries, version: 26, to: destination), bytes)
        }
    }

    func testReopenedMouseExceptionStillBlocksRegularizedCandidate() throws {
        let entry = try mouseEntry()

        try withDirectory { directory in
            let destination = directory.appendingPathComponent("morphology.json")
            let bytes = try save([entry], version: 26, to: destination)
            let configuration = try LanguageConfiguration.load(from: destination)
            let reopened = try XCTUnwrap(configuration.entries.first)
            let description = try XCTUnwrap(reopened.description)
            let words = try XCTUnwrap(description.words)
            let mice = try XCTUnwrap(description.readings.first { $0.id == "mice" })
            let competitor = try XCTUnwrap(description.readings.first { $0.id == "mouses-test" })

            XCTAssertEqual(reopened, entry)
            XCTAssertEqual(mice.words.first?.lexicalReference?.cellID, "plural")
            let miceRegular = try words.checkRealization(ruleID: "regular-plural", on: "noun", in: mice, using: reopened.language)
            let competitorRegular = try words.checkRealization(ruleID: "regular-plural", on: "noun", in: competitor, using: reopened.language)
            let miceWithException = try words.checkRealizationWithExceptions(
                ruleID: "regular-plural", on: "noun", in: mice, using: reopened.language
            )
            let competitorWithException = try words.checkRealizationWithExceptions(
                ruleID: "regular-plural", on: "noun", in: competitor, using: reopened.language
            )
            let zeroWithAddition = try words.checkRealizationWithExceptions(
                ruleID: "zero-plural", on: "noun", in: mice, using: reopened.language
            )
            XCTAssertEqual(miceRegular.outcome, .insufficientInformation)
            XCTAssertEqual(miceWithException.regular, miceRegular)
            XCTAssertEqual(miceWithException.outcome, .licensedByException)
            XCTAssertEqual(miceWithException.exceptionIDs, ["mouse-plural"])
            XCTAssertEqual(competitorRegular.outcome, .fits)
            XCTAssertEqual(competitorWithException.regular, competitorRegular)
            XCTAssertEqual(competitorWithException.outcome, .conflicts)
            XCTAssertEqual(competitorWithException.reason, .replacementBlocks)
            XCTAssertEqual(competitorWithException.exceptionIDs, ["mouse-plural"])
            let order = try words.check(entryID: "mouse", formID: "mouses-test", patternID: "ending-first")
            XCTAssertEqual(order.patternOutcome, .conflicts)
            XCTAssertEqual(order.outcome, .licensedByException)
            XCTAssertEqual(order.exceptionIDs, ["allow-stem-first"])
            XCTAssertEqual(zeroWithAddition.regular.expected, .zero)
            XCTAssertEqual(zeroWithAddition.outcome, .licensedByException)
            XCTAssertEqual(zeroWithAddition.exceptionIDs, ["additional-zero-rule"])
            XCTAssertEqual(try save(configuration.entries, version: 26, to: destination), bytes)
        }
    }
}

private extension RealizationExceptionSaveProtectionTests {
    struct Header: Decodable {
        let schemaVersion: Int
    }

    func consonant(
        _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
        phonation: Phoneme.Phonation, nasality: Phoneme.Nasality = .oral
    ) -> Phoneme {
        .init(id: id, kind: .consonant(.init(
            manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated
        )), phonation: phonation, nasality: nasality, quantity: .unmarked)
    }

    func mouseEntry(
        effect: WordStructure.RealizationException.Effect = .replacement
    ) throws -> LanguageConfiguration.Entry {
        let open = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let nearFront = Vowel.Quality(height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked)
        let nearBack = Vowel.Quality(height: .nearClose, backness: .nearBack, rounding: .rounded, tongueRoot: .unmarked)
        let phonemes = [
            consonant("m", manner: .stop, place: .bilabial, phonation: .modal, nasality: .nasal),
            consonant("s", manner: .fricative, place: .alveolar, phonation: .voiceless),
            consonant("z", manner: .fricative, place: .alveolar, phonation: .modal),
            vowel("aɪ", initial: open, offglide: [nearFront]),
            vowel("aʊ", initial: open, offglide: [nearBack]),
            vowel("ɪ", initial: nearFront)
        ]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let mice = try PhonologicalForm(id: "mice", syllables: [.init(coda: ["s"], nucleus: ["aɪ"], onset: ["m"], stress: .primary)])
        let competitor = try PhonologicalForm(id: "mouses-test", syllables: [
            .init(coda: ["s"], nucleus: ["aʊ"], onset: ["m"], stress: .primary),
            .init(coda: ["z"], nucleus: ["ɪ"], stress: .unstressed)
        ])
        let language = try Language(id: "mouse-variety", name: "Mouse variety",
                                    phonologicalForms: [mice.id: mice, competitor.id: competitor], phonology: phonology)
        let readings = try [mouseReading(mice.id, languageID: language.id), mouseReading(competitor.id, languageID: language.id, suffix: 3..<5)]
        let description = try LanguageDescription(language: language, words: mouseWords(in: language, effect: effect), readings: readings)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func mouseReading(_ form: String, languageID: Language.ID, suffix: Range<Int>? = nil) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: form, forms: [form], boundaries: [])
        let reference = PreparedGrammaticalReading.Word.LexicalReference.selectingCell(entryID: "mouse", cellID: "plural", formID: form)
        var occurrences: [PreparedGrammaticalReading.MorphemeOccurrence] = [
            .init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "noun", spans: [.init(wordIndex: 0, segments: 0..<3)])
        ]
        var features: [String: PreparedGrammaticalReading.Feature] = [:]
        if let suffix {
            occurrences.append(.init(id: "suffix-use", morphemeID: "plural-suffix", grammaticalWordID: "noun",
                                     spans: [.init(wordIndex: 0, segments: suffix)]))
            features["number"] = .init(value: .specified("pl"), realization: .morpheme("suffix-use"))
        }
        let word = PreparedGrammaticalReading.Word.withLexicalReference(id: "noun", reference: reference, features: features)
        return .init(id: form, languageID: languageID, phrase: phrase, words: [word], morphemes: occurrences)
    }

    func mouseWords(in language: Language, effect: WordStructure.RealizationException.Effect) throws -> WordStructure {
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["pl"]], morphemes: [
            .init(id: "stem"), .withLicensedBundles(id: "plural-suffix", licensedBundles: [["number": "pl"]])
        ])
        let mouse = WordEntry.withParadigm(id: "mouse", senses: [], forms: [
            .init(id: "mice", phonologicalFormIDs: ["mice"]),
            .init(id: "mouses-test", features: ["number": .init(value: .specified("pl"), realization: .morpheme("ending"))],
                  morphemes: [.init(id: "root", morphemeID: "stem"), .init(id: "ending", morphemeID: "plural-suffix")],
                  order: ["root", "ending"], phonologicalFormIDs: ["mouses-test"])
        ], cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["mice", "mouses-test"])])
        return try WordStructure.withRealizationExceptions(
            grammar: grammar, entries: [mouse],
            patterns: [.init(id: "ending-first", order: .before("plural-suffix", "stem"), when: ["number": "pl"])],
            exceptions: [.init(id: "allow-stem-first", entryID: mouse.id, formID: "mouses-test", patternID: "ending-first", effect: .additional)],
            realizationRules: [
                .init(id: "regular-plural", category: "number", value: "pl",
                      expected: .overt(phonemeIDs: ["ɪ", "z"], morphemeID: "plural-suffix")),
                .init(id: "zero-plural", category: "number", value: "pl", expected: .zero)
            ],
            realizationExceptions: [
                .init(id: "mouse-plural", entryID: mouse.id, cellID: "plural", formID: "mice", ruleID: "regular-plural", effect: effect),
                .init(id: "additional-zero-rule", entryID: mouse.id, cellID: "plural", formID: "mice",
                      ruleID: "zero-plural", effect: .additional)
            ]
        )
    }

    func save(_ entries: [LanguageConfiguration.Entry], version: Int, to destination: URL) throws -> Data {
        try LanguageConfiguration(entries: entries).save(to: destination)
        let bytes = try Data(contentsOf: destination)
        XCTAssertEqual(try JSONDecoder().decode(Header.self, from: bytes).schemaVersion, version)
        return bytes
    }

    func version25Entry(id: String) throws -> LanguageConfiguration.Entry {
        let phoneme = vowel("i", initial: .init(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        let language = try Language(id: id, name: id, phonology: Phonology(phonemes: [phoneme.id: phoneme]))
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let grammar = try Grammar.withCatalog(
            languageID: id, categories: ["number": ["pl"]], morphemes: [], catalog: .builtIn,
            selections: [.init(localID: "number", shared: number, values: [.init(localID: "pl", shared: number.builtInValue("plural"))])]
        )
        let words = try WordStructure.withFeatureRules(
            grammar: grammar, entries: [], featureRules: [.init(id: "plural-use", require: "number", allowedValues: ["pl"])]
        )
        let description = try LanguageDescription(language: language, words: words)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func vowel(_ id: String, initial: Vowel.Quality, offglide: [Vowel.Quality] = []) -> Phoneme {
        .init(id: id, kind: .vowel(.init(initialQuality: initial, subsequentQualities: offglide)),
              phonation: .modal, nasality: .oral, quantity: .unmarked)
    }

    func withDirectory(_ body: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try body(directory)
    }
}
