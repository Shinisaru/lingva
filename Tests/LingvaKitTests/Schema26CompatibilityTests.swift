import Foundation
import LingvaKit
import XCTest

final class Schema26CompatibilityTests: XCTestCase {
    func testCanonicalKeysAndDuplicateDiagnosticsKeepTheIndexedVariety() throws {
        let path = ["data", "1", "description", "readings", "0", "words", "0", "lexicalReference"]
        let first = try LanguageConfiguration.load(from: fixtureURL("phrase-v23", in: "LegacyConfiguration"))
        let second = try readEntry()
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("mixed.json")
            let bad = directory.appendingPathComponent("damaged.json")
            let bytes = try Schema26TestDocument.save(first.entries + [second], at: good, version: 26)
            let original = try Schema26TestDocument.object(from: bytes)

            try Schema26TestDocument.write(Schema26TestDocument.replacing(path + ["cellId"], with: "past", in: original), to: bad)
            Schema26TestDocument.assertInvalid(bad, owner: second.language.id, path: path + ["cellId"], reason: "unknown field")

            // Insert a second spelling of the same key before Foundation can collapse the duplicate.
            var raw = try String(decoding: JSONSerialization.data(withJSONObject: original, options: [.sortedKeys]), as: UTF8.self)
            let repeated = try XCTUnwrap(raw.range(of: #""cellID":"past""#))
            raw.replaceSubrange(repeated, with: #""cellID":"past","cell\u0049D":"past""#)
            try Data(raw.utf8).write(to: bad)
            Schema26TestDocument.assertInvalid(bad, owner: second.language.id, path: path + ["cellID"],
                                               reason: "duplicate configuration field")
            XCTAssertEqual(try Data(contentsOf: good), bytes)
            XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, first.entries + [second])
        }
    }

    func testMixedCollectionUsesVersion26AndSplitsAtEveryFrozenMinimum() throws {
        let fixtures = [
            (name: "phrase-v23", directory: "LegacyConfiguration", version: 23),
            (name: "grammar-v24", directory: "LegacyConfiguration", version: 24),
            (name: "feature-rule-v25", directory: "Schema25", version: 25)
        ]
        let frozen = try fixtures.map { fixture in
            let url = try fixtureURL(fixture.name, in: fixture.directory)
            return (entry: try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first),
                    bytes: try Data(contentsOf: url), version: fixture.version)
        }
        let morphology = try readEntry()
        try Schema26TestDocument.withDirectory { directory in
            let single = directory.appendingPathComponent("schema26.json")
            let morphologyBytes = try Schema26TestDocument.save([morphology], at: single, version: 26)
            let originals = frozen + [(entry: morphology, bytes: morphologyBytes, version: 26)]
            let mixedURL = directory.appendingPathComponent("collection.json")
            let mixedBytes = try Schema26TestDocument.save(originals.map(\.entry), at: mixedURL, version: 26)
            let reopened = try LanguageConfiguration.load(from: mixedURL)
            XCTAssertEqual(reopened.entries, originals.map(\.entry))
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: mixedURL, version: 26), mixedBytes)
            try zip(reopened.entries, originals).enumerated().forEach { index, pair in
                let split = directory.appendingPathComponent("split-\(index).json")
                XCTAssertEqual(try Schema26TestDocument.save([pair.0], at: split, version: pair.1.version), pair.1.bytes)
                let entry = try XCTUnwrap(LanguageConfiguration.load(from: split).entries.first)
                XCTAssertEqual(entry, pair.1.entry)
                if pair.1.version == 26 {
                    try verifyRead(entry)
                }
            }
        }
    }

    func testVersion26FieldsRequireTheirHeaderEvenWhenNull() throws {
        let morphology = try readEntry()
        let words = ["data", "description", "words"]
        let paradigm = words + ["entries", "0", "paradigm"]
        let reading = ["data", "description", "readings"]
        let reference = ["words", "0", "lexicalReference", "cellID"]
        let fields: [([String], Any)] = [
            (paradigm, [Schema26TestDocument.Object]()),
            (reading + ["0"] + reference, "past"),
            (words + ["realizationRules"], [Schema26TestDocument.Object]()),
            (words + ["realizationExceptions"], [Schema26TestDocument.Object]()),
            (words + ["derivations"], [Schema26TestDocument.Object]())
        ]
        try Schema26TestDocument.withDirectory { directory in
            let source = directory.appendingPathComponent("read.json")
            let target = directory.appendingPathComponent("header-tests.json")
            let valid = try Schema26TestDocument.save([morphology], at: source, version: 26)
            // Remove all actual M05 fields so every malformed file isolates one key.
            let previous = try [paradigm, reading + ["0"] + reference, reading + ["1"] + reference].reduce(
                Schema26TestDocument.object(from: valid)
            ) { object, field in
                try Schema26TestDocument.replacing(field, with: nil, in: object)
            }
            try [24, 25].forEach { version in
                var old = previous
                old["schemaVersion"] = version
                try Schema26TestDocument.write(old, to: target)
                XCTAssertEqual(try LanguageConfiguration.load(from: target).entries.first?.language.id, morphology.language.id)
                try fields.forEach { path, present in
                    try [NSNull(), present].forEach { value in
                        try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: value, in: old), to: target)
                        Schema26TestDocument.assertInvalid(target, owner: morphology.language.id, path: path,
                                                           reason: "requires configuration schema version 26")
                    }
                }
            }

            try fields.forEach { path, _ in
                try Schema26TestDocument.write(Schema26TestDocument.replacing(path, with: NSNull(), in: previous), to: target)
                Schema26TestDocument.assertInvalid(target, owner: morphology.language.id, path: path, reason: "cannot be null")
            }
        }
    }
}

private extension Schema26CompatibilityTests {
    func fixtureURL(_ name: String, in directory: String) throws -> URL {
        try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory), name)
    }

    func readEntry() throws -> LanguageConfiguration.Entry {
        // READ has distinct past and past participle uses with the same pronunciation.
        // As in the original fixture, segments carry placeholder phoneme features.
        let consonant = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let vowel = Vowel(initialQuality: .init(height: .closeMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        let phones = ["r", "d"].map {
            Phoneme(id: $0, kind: .consonant(consonant), phonation: .modal, nasality: .oral, quantity: .unmarked)
        } + [.init(id: "e", kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .unmarked)]
        let spoken = try PhonologicalForm(id: "red", syllables: [.init(coda: ["d"], nucleus: ["e"], onset: ["r"], stress: .primary)])
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phones.map { ($0.id, $0) }))
        let language = try Language(id: "read-schema-26", name: "READ schema 26 fixture",
                                    phonologicalForms: [spoken.id: spoken], phonology: phonology)
        let uses = ["past", "past-participle"]
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": Set(uses)], morphemes: [.init(id: "read")])
        let shape = WordForm(id: "past-shape", morphemes: [.init(id: "stem", morphemeID: "read")], phonologicalFormIDs: [spoken.id])
        let verb = WordEntry.withParadigm(
            id: "read", senses: [.init(id: "understand-text", gloss: "understand written text")], forms: [shape],
            cells: uses.map { .init(id: $0, values: ["verb-form": $0], formIDs: [shape.id]) }
        )
        let words = try WordStructure(grammar: grammar, entries: [verb])
        let readings = try uses.map { use in
            let phrase = try PhonologicalPhrase(id: "citation", forms: [spoken.id], boundaries: [])
            return PreparedGrammaticalReading(id: "use-\(use)", languageID: language.id, phrase: phrase, words: [
                .withLexicalReference(id: "verb", reference: .selectingCell(
                    entryID: verb.id, cellID: use, formID: shape.id, senseID: "understand-text"
                ))
            ], morphemes: [
                .init(id: "stem-token", morphemeID: "read", grammaticalWordID: "verb", spans: [.init(wordIndex: 0, segments: 0..<3)])
            ])
        }
        let system = WritingSystem(id: "latin", direction: .leftToRight,
                                   units: ["r", "ea", "d"].map { .init(id: $0, text: $0) },
                                   spellings: [.init(id: "read", text: "read", unitIDs: ["r", "ea", "d"])])
        let links = readings.map { reading in
            WritingDescription.Link(id: "link-\(reading.id)", systemID: system.id, spellingID: "read",
                                    spokenFormIDs: [spoken.id], grammaticalReadingID: reading.id)
        }
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
        let description = try LanguageDescription(language: language, words: words, readings: readings, writing: writing)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func verifyRead(_ entry: LanguageConfiguration.Entry) throws {
        let description = try XCTUnwrap(entry.description)
        let words = try XCTUnwrap(description.words)
        let writing = try XCTUnwrap(description.writing)
        XCTAssertEqual(writing.readings, description.readings)
        XCTAssertEqual(writing.links(toSpokenForms: ["red"]).map(\.grammaticalReadingID), ["use-past", "use-past-participle"])
        XCTAssertEqual(description.readings.count, 2)
        try zip(description.readings, ["past", "past-participle"]).forEach { reading, cell in
            let inspection = try words.inspectParadigm(on: "verb", in: reading)
            XCTAssertEqual(inspection.selectedCell?.id, cell)
            XCTAssertEqual(inspection.formID, "past-shape")
            XCTAssertEqual(inspection.evidence["verb-form"]?.value, .specified(cell))
            XCTAssertEqual(reading.words.first?.lexicalReference?.senseID, "understand-text")
            XCTAssertEqual(try words.project(reading, in: entry.language).analysis.phrase.forms, ["red"])
        }
    }
}

struct Schema26TestDocument {
    typealias Object = [String: Any]

    private struct Header: Decodable {
        let kind: String
        let schemaVersion: Int
    }

    static func assertInvalid(_ url: URL, owner: String, path: [String], reason: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try LanguageConfiguration.load(from: url), file: file, line: line) { error in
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

    static func object(from bytes: Data) throws -> Object {
        try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
    }

    static func replacing(_ path: [String], with replacement: Any?, in object: Object) throws -> Object {
        try XCTUnwrap(replacing(path[...], with: replacement, in: object as Any) as? Object)
    }

    static func save(
        _ entries: [LanguageConfiguration.Entry], at url: URL, version: Int, file: StaticString = #filePath, line: UInt = #line
    ) throws -> Data {
        try LanguageConfiguration(entries: entries).save(to: url)
        let bytes = try Data(contentsOf: url)
        let header = try JSONDecoder().decode(Header.self, from: bytes)
        XCTAssertEqual(header.schemaVersion, version, file: file, line: line)
        XCTAssertEqual(header.kind, entries.count == 1 ? "language" : "languages", file: file, line: line)
        return bytes
    }

    static func withDirectory(_ check: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try check(directory)
    }

    static func write(_ object: Object, to url: URL) throws {
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]).write(to: url)
    }

    private static func replacing(_ path: ArraySlice<String>, with replacement: Any?, in value: Any) throws -> Any? {
        guard let field = path.first else { return replacement }
        if var object = value as? Object {
            object[field] = try path.count == 1
                ? replacement : replacing(path.dropFirst(), with: replacement, in: XCTUnwrap(object[field], field))
            return object
        }
        var array = try XCTUnwrap(value as? [Any])
        let index = try XCTUnwrap(Int(field), field)
        if !array.indices.contains(index) { throw MutationPathError() }
        array[index] = try XCTUnwrap(replacing(path.dropFirst(), with: replacement, in: array[index]))
        return array
    }
}

private struct MutationPathError: Error {}
