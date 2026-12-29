import Foundation
import LingvaKit
import XCTest

final class Schema27CompatibilityTests: XCTestCase {
    func testCanonicalKeysAndDuplicateDiagnosticsKeepTheIndexedVariety() throws {
        let earlier = try fixture("phrase-v23", in: "LegacyConfiguration")
        let covered = try entry(id: "coverage", wholePositions: [1])
        let reading = ["data", "1", "description", "readings", "0"]
        let address = reading + ["wholeForms", "0", "spokenPositions", "0"]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("mixed.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            let bytes = try Schema26TestDocument.save([earlier.entry, covered], at: good, version: 27)
            let object = try Schema26TestDocument.object(from: bytes)
            let aliases: [([String], Any)] = [
                (reading + ["whole_forms"], [] as [Any]),
                (address + ["word_index"], 1)
            ]
            try aliases.forEach { path, value in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: value, in: object), to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: covered.language.id, path: path, reason: "unknown field")
            }

            let compact = try String(decoding: JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
            let duplicates = [
                (key: #""wholeForms":["#, replacement: #""wholeForms":[],"whole\u0046orms":["#, path: reading + ["wholeForms"]),
                (key: #""wordIndex":1"#, replacement: #""wordIndex":1,"word\u0049ndex":1"#, path: address + ["wordIndex"])
            ]
            try duplicates.forEach { row in
                var text = compact
                let range = try XCTUnwrap(text.range(of: row.key))
                text.replaceSubrange(range, with: row.replacement)
                try Data(text.utf8).write(to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: covered.language.id, path: row.path,
                                                   reason: "duplicate configuration field")
            }
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, [earlier.entry, covered])
        }
    }

    func testMixedCollectionUsesVersion27AndSplitsAtEveryMinimum() throws {
        let specifications = [
            (name: "phrase-v23", directory: "LegacyConfiguration", version: 23),
            (name: "grammar-v24", directory: "LegacyConfiguration", version: 24),
            (name: "feature-rule-v25", directory: "Schema25", version: 25)
        ]
        let earlier = try specifications.map { spec in
            let frozen = try fixture(spec.name, in: spec.directory)
            return (entry: frozen.entry, bytes: frozen.bytes, version: spec.version)
        }
        let morphology = try entry(id: "detailed-morphology")
        let bothWhole = try entry(id: "both-whole", wholePositions: [0, 1])
        let mixedReading = try entry(id: "mixed-reading", wholePositions: [1])

        try Schema26TestDocument.withDirectory { directory in
            let authored = [(morphology, 26), (bothWhole, 27), (mixedReading, 27)]
            let controls = try authored.enumerated().map { index, row in
                let single = directory.appendingPathComponent("control-\(index).json")
                return (entry: row.0, bytes: try Schema26TestDocument.save([row.0], at: single, version: row.1), version: row.1)
            }
            let originals = earlier + controls
            let collection = directory.appendingPathComponent("collection.json")
            let mixedBytes = try Schema26TestDocument.save(originals.map(\.entry), at: collection, version: 27)
            let reopened = try LanguageConfiguration.load(from: collection)
            XCTAssertEqual(reopened.entries, originals.map(\.entry))
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: collection, version: 27), mixedBytes)

            try zip(reopened.entries, originals).enumerated().forEach { index, pair in
                let split = directory.appendingPathComponent("split-\(index).json")
                XCTAssertEqual(try Schema26TestDocument.save([pair.0], at: split, version: pair.1.version), pair.1.bytes)
                XCTAssertEqual(try LanguageConfiguration.load(from: split).entries, [pair.1.entry])
            }

            let family = try XCTUnwrap(reopened.families.first(where: { $0.id == "coverage-family" }))
            XCTAssertEqual(family.members.map(\.id), [morphology.language.id, bothWhole.language.id, mixedReading.language.id])
            let coveragePositions: [[Int]] = [[], [0, 1], [1]]
            try zip(reopened.entries.suffix(3), coveragePositions).forEach { member, positions in
                let description = try XCTUnwrap(member.description)
                let reading = try XCTUnwrap(description.readings.first)
                XCTAssertEqual(reading.id, "citation")
                XCTAssertEqual(reading.languageID, member.language.id)
                XCTAssertEqual(reading.words.map(\.id), ["first", "second"])
                XCTAssertEqual(reading.phrase.forms, ["go", "go"])
                XCTAssertEqual(description.wholeFormsByReadingID["citation"] ?? [], claims(at: positions))
                let words = try XCTUnwrap(description.words)
                try words.validateCoverage(of: reading, in: member.language, wholeForms: claims(at: positions))
            }
        }
    }

    func testWholeFormPositionRequiresAnExactIntegerToken() throws {
        let earlier = try fixture("phrase-v23", in: "LegacyConfiguration")
        let covered = try entry(id: "coverage", wholePositions: [1])
        let originalAddress = #""spokenPositions":[{"readingID":"citation","wordIndex":1"#
        let malformed = [
            ("1.00000000000000000000001", "must be an integer token"),
            ("1.25", "must be an integer token"),
            ("1e0", "must be an integer token"),
            ("1e400", "must be an integer token"),
            ("9223372036854775808", "outside the integer range"),
            ("-9223372036854775809", "outside the integer range"),
            ("-1", "outside the phrase")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("control.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            try [false, true].forEach { mixed in
                let entries = mixed ? [earlier.entry, covered] : [covered]
                let bytes = try Schema26TestDocument.save(entries, at: good, version: 27)
                let object = try Schema26TestDocument.object(from: bytes)
                let compact = try String(decoding: JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
                let range = try XCTUnwrap(compact.range(of: originalAddress))
                let reading = (mixed ? ["data", "1"] : ["data"]) + ["description", "readings", "0"]
                let path = reading + ["wholeForms", "0", "spokenPositions", "0", "wordIndex"]
                try malformed.forEach { token, reason in
                    var changed = compact
                    changed.replaceSubrange(range, with: String(originalAddress.dropLast()) + token)
                    try Data(changed.utf8).write(to: damaged)
                    Schema26TestDocument.assertInvalid(damaged, owner: covered.language.id, path: path, reason: reason)
                }

                var duplicate = compact
                duplicate.replaceSubrange(range, with: String(originalAddress.dropLast()) + #"1.00000000000000000000001,"word\u0049ndex":1"#)
                try Data(duplicate.utf8).write(to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: covered.language.id, path: path, reason: "duplicate configuration field")

                var old = compact
                old.replaceSubrange(range, with: String(originalAddress.dropLast()) + "1.00000000000000000000001")
                old = old.replacingOccurrences(of: #""schemaVersion":27"#, with: #""schemaVersion":26"#)
                try Data(old.utf8).write(to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: covered.language.id, path: reading + ["wholeForms"],
                                                   reason: "requires configuration schema version 27")
                XCTAssertEqual(try Data(contentsOf: good), bytes)
                XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, entries)
            }
        }
    }

    func testWholeFormsRequiresVersion27EvenWhenNull() throws {
        let detailed = try entry(id: "detailed", morphology: false)
        let field = ["data", "description", "readings", "0", "wholeForms"]
        let present: [Schema26TestDocument.Object] = [
            ["grammaticalWordID": "second", "spokenPositions": [["readingID": "citation", "wordIndex": 1]]]
        ]
        let versionGatedValues: [Any] = [NSNull(), [] as [Any], present]
        try Schema26TestDocument.withDirectory { directory in
            let source = directory.appendingPathComponent("original.json")
            let target = directory.appendingPathComponent("target.json")
            let original = try Schema26TestDocument.save([detailed], at: source, version: 24)
            let object = try Schema26TestDocument.object(from: original)
            try [24, 25, 26].forEach { version in
                var old = object
                old["schemaVersion"] = version
                try Schema26TestDocument.write(old, to: target)
                XCTAssertEqual(try LanguageConfiguration.load(from: target).entries, [detailed])
                try versionGatedValues.forEach { value in
                    try Schema26TestDocument.write(Schema26TestDocument.replacing(field, with: value, in: old), to: target)
                    Schema26TestDocument.assertInvalid(target, owner: detailed.language.id, path: field,
                                                       reason: "requires configuration schema version 27")
                }
            }

            var new = object
            new["schemaVersion"] = 27
            try Schema26TestDocument.write(Schema26TestDocument.replacing(field, with: NSNull(), in: new), to: target)
            Schema26TestDocument.assertInvalid(target, owner: detailed.language.id, path: field, reason: "cannot be null")

            try Schema26TestDocument.write(Schema26TestDocument.replacing(field, with: [] as [Any], in: new), to: target)
            let reopened = try LanguageConfiguration.load(from: target)
            XCTAssertEqual(reopened.entries, [detailed])
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: target, version: 24), original)
        }
    }
}

private extension Schema27CompatibilityTests {
    func claims(at positions: [Int]) -> [WordStructure.WholeFormCoverage] {
        positions.map {
            .init(grammaticalWordID: $0 == 0 ? "first" : "second", spokenPositions: [.init(readingID: "citation", wordIndex: $0)])
        }
    }

    func entry(id: String, morphology: Bool = true, wholePositions: [Int] = []) throws -> LanguageConfiguration.Entry {
        let quality = Vowel.Quality(height: .closeMid, backness: .back, rounding: .rounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "o", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        let consonant = Phoneme(id: "g", kind: .consonant(.init(
            manner: .stop, primaryPlace: .velar, airstream: .pulmonicEgressive, aspiration: .unaspirated
        )), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let spoken = try PhonologicalForm(id: "go", syllables: [.init(nucleus: ["o"], onset: ["g"], stress: .primary)])
        let phonology = try Phonology(phonemes: [consonant.id: consonant, vowel.id: vowel])
        let language = try Language(id: id, name: id, phonologicalForms: [spoken.id: spoken], phonology: phonology)
        let forms: [WordForm] = [
            .init(id: "whole", phonologicalFormIDs: [spoken.id]),
            .init(id: "detailed", morphemes: [.init(id: "stem", morphemeID: "go")], phonologicalFormIDs: [spoken.id])
        ]
        let verb: WordEntry = morphology
            ? .withParadigm(id: "go", senses: [], forms: forms, cells: [.init(id: "base", values: ["form": "base"], formIDs: forms.map(\.id))])
            : .init(id: "go", senses: [], forms: forms)
        let grammar = try Grammar(languageID: language.id, categories: ["form": ["base"]], morphemes: [.init(id: "go")])
        let words = try WordStructure(grammar: grammar, entries: [verb])
        let phrase = try PhonologicalPhrase(id: "citation", forms: [spoken.id, spoken.id], boundaries: [.word])
        let wordIDs = ["first", "second"]
        let readingWords = wordIDs.enumerated().map { index, wordID in
            let formID = wholePositions.contains(index) ? "whole" : "detailed"
            return PreparedGrammaticalReading.Word.withLexicalReference(id: wordID, reference: .init(entryID: verb.id, formID: formID))
        }
        let occurrences = wordIDs.enumerated().compactMap { index, wordID -> PreparedGrammaticalReading.MorphemeOccurrence? in
            if wholePositions.contains(index) { return nil }
            return .init(id: "stem-\(index)", morphemeID: "go", grammaticalWordID: wordID,
                         spans: [.init(wordIndex: index, segments: 0..<2)])
        }
        let reading = PreparedGrammaticalReading(id: "citation", languageID: language.id, phrase: phrase,
                                                words: readingWords, morphemes: occurrences)
        let description: LanguageDescription
        if wholePositions.isEmpty {
            description = try LanguageDescription(language: language, words: words, readings: [reading])
        } else {
            description = try .withWholeFormCoverage(language: language, words: words, readings: [reading],
                                                     wholeFormsByReadingID: [reading.id: claims(at: wholePositions)])
        }
        return try .init(language: language, description: description, familyName: "coverage-family")
    }

    func fixture(_ name: String, in directory: String) throws -> (entry: LanguageConfiguration.Entry, bytes: Data) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory), name)
        return (try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first), try Data(contentsOf: url))
    }
}
