import Foundation
import LingvaKit
import XCTest

final class IntegratedBareCodingTests: XCTestCase {
    func testBareEntryPairedSnakeCasePreservesFixedReferencesAndLiteralCategoryIDs() throws {
        let entry = try integratedEntry()
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        let reopened = try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry))
        XCTAssertEqual(reopened, entry)
        let description = try XCTUnwrap(reopened.description)
        let reading = try XCTUnwrap(description.readings.first)
        XCTAssertEqual(reading.words.first?.features.mapValues(\.value),
                       ["a_b": .specified("one"), "aB": .specified("licensed"), "007": .specified("numeric")])
        XCTAssertEqual(description.writing?.links(for: "text", in: "latin").first?.grammaticalReadingID, reading.id)
        let clauses = try XCTUnwrap(description.clauses)
        let clauseReading = try XCTUnwrap(description.clauseReadings.first)
        XCTAssertEqual(try clauses.checkAgreement(in: clauseReading, clauseID: "clause").source, .argument("argument"))
    }

    func testBareEntryRejectsCanonicalAndConvertedSpellingsOfTheSameField() throws {
        let entry = try integratedEntry()
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(entry)) as? [String: Any])
        let duplicate = try addingSpellingAlias(to: original, replacing: false)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertThrowsError(try decoder.decode(LanguageConfiguration.Entry.self, from: JSONSerialization.data(withJSONObject: duplicate))) {
            error in
            switch error {
            case let DecodingError.dataCorrupted(context):
                XCTAssertEqual(context.codingPath.last?.stringValue, "spellingId")
                XCTAssertTrue(context.debugDescription.contains("both"))
            default:
                XCTFail("Expected a duplicate-field error, received \(error)")
            }
        }
    }

    func testBareRelationKeepsItsTargetInBaseAndIntegratedEntries() throws {
        let relation = LanguageRelation(kind: .dialectOf, targetLanguageID: "parent:007")
        let integrated = try integratedEntry(relations: [relation])
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        try [LanguageConfiguration.Entry(language: integrated.language), integrated].forEach { entry in
            let reopened = try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry))
            XCTAssertEqual(reopened, entry)
            XCTAssertEqual(reopened.language.relations, [relation])
        }
    }

    func testBareRelationRejectsBothTargetLanguageFieldSpellingsTogether() throws {
        let language = try syntheticLanguage(relations: [.init(kind: .dialectOf, targetLanguageID: "parent:007")])
        let original = try JSONEncoder().encode(LanguageConfiguration.Entry(language: language))
        let entry = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
        let duplicate = try addingRelationAlias(to: entry, replacing: false)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertThrowsError(try decoder.decode(LanguageConfiguration.Entry.self, from: JSONSerialization.data(withJSONObject: duplicate))) {
            error in
            switch error {
            case let DecodingError.dataCorrupted(context):
                XCTAssertEqual(context.codingPath.last?.stringValue, "targetLanguageId")
                XCTAssertTrue(context.debugDescription.contains("unexpected"))
            default:
                XCTFail("Expected a duplicate relation field error, received \(error)")
            }
        }
    }

    func testVersionedEntriesRejectConvertedSpellingWithOrWithoutCanonicalField() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try LanguageConfiguration(entries: [integratedEntry()]).save(to: url)
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let entry = try XCTUnwrap(original["data"] as? [String: Any])

        try [false, true].forEach { replacing in
            var file = original
            file["data"] = try addingSpellingAlias(to: entry, replacing: replacing)
            try JSONSerialization.data(withJSONObject: file).write(to: url)
            XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                switch error {
                case let LanguageConfigurationError.invalidField(_, path, reason):
                    XCTAssertEqual(path, ["data", "description", "writing", "links", "0", "spellingId"])
                    XCTAssertTrue(reason.contains("unknown"))
                default:
                    XCTFail("Expected a located versioned-field error, received \(error)")
                }
            }
        }
    }

    func testVersionedRelationsKeepCanonicalFieldAndRejectConvertedAlias() throws {
        let integrated = try integratedEntry(relations: [.init(kind: .descendsFrom, targetLanguageID: "ancestor:007")])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        try [LanguageConfiguration.Entry(language: integrated.language), integrated].forEach { entry in
            try LanguageConfiguration(entries: [entry]).save(to: url)
            XCTAssertEqual(try LanguageConfiguration.load(from: url).entries, [entry])
            let original = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            let encodedEntry = try XCTUnwrap(original["data"] as? [String: Any])
            let relations = try XCTUnwrap(encodedEntry["relations"] as? [[String: Any]])
            XCTAssertEqual(relations.first?["targetLanguageID"] as? String, "ancestor:007")
            XCTAssertNil(relations.first?["targetLanguageId"])

            try [false, true].forEach { replacing in
                var file = original
                file["data"] = try addingRelationAlias(to: encodedEntry, replacing: replacing)
                try JSONSerialization.data(withJSONObject: file).write(to: url)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                    switch error {
                    case let LanguageConfigurationError.invalidField(_, path, reason):
                        XCTAssertEqual(path, ["data", "relations", "0", "targetLanguageId"])
                        XCTAssertTrue(reason.contains("unexpected"))
                    default:
                        XCTFail("Expected a located versioned relation field error, received \(error)")
                    }
                }
            }
        }
    }
}

private extension IntegratedBareCodingTests {
    typealias Feature = PreparedGrammaticalReading.Feature

    func actorFeatures(stemID: String) -> [String: Feature] {
        ["a_b": .init(value: .specified("one"), realization: .morpheme(stemID)),
         "aB": .init(value: .specified("licensed"), realization: .zero),
         "007": .init(value: .specified("numeric"))]
    }

    func addingRelationAlias(to entry: [String: Any], replacing: Bool) throws -> [String: Any] {
        var result = entry
        var relations = try XCTUnwrap(entry["relations"] as? [[String: Any]])
        let index = try XCTUnwrap(relations.indices.first)
        relations[index]["targetLanguageId"] = try XCTUnwrap(relations[index]["targetLanguageID"])
        if replacing { relations[index]["targetLanguageID"] = nil }
        result["relations"] = relations
        return result
    }

    func addingSpellingAlias(to entry: [String: Any], replacing: Bool) throws -> [String: Any] {
        var result = entry
        var description = try XCTUnwrap(entry["description"] as? [String: Any])
        var writing = try XCTUnwrap(description["writing"] as? [String: Any])
        var links = try XCTUnwrap(writing["links"] as? [[String: Any]])
        let index = try XCTUnwrap(links.indices.first)
        links[index]["spellingId"] = try XCTUnwrap(links[index]["spellingID"])
        if replacing { links[index]["spellingID"] = nil }
        writing["links"] = links
        description["writing"] = writing
        result["description"] = description
        return result
    }

    func integratedEntry(relations: [LanguageRelation] = []) throws -> LanguageConfiguration.Entry {
        let language = try syntheticLanguage(relations: relations)
        let grammar = try Grammar(languageID: language.id, categories: ["a_b": ["one"], "aB": ["licensed"], "007": ["numeric"]],
                                  morphemes: [
                                      .withLicensedBundles(id: "stem", licensedBundles: [["a_b": "one"]]),
                                      .init(id: "suffix"), .init(id: "predicate")
                                  ])
        let form = WordForm(id: "actor-form", features: actorFeatures(stemID: "form-stem"), morphemes: [
            .init(id: "form-stem", morphemeID: "stem"), .init(id: "form-suffix", morphemeID: "suffix")
        ], order: ["form-stem", "form-suffix"], phonologicalFormIDs: ["ta"])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "actor", senses: [.init(id: "actor-sense", gloss: "Synthetic actor")], forms: [form])
        ], patterns: [
            .init(id: "stem-first", order: .before("stem", "suffix"), entryIDs: ["actor"], when: ["007": "numeric"])
        ], exceptions: [
            .init(id: "exception", entryID: "actor", formID: "actor-form", patternID: "stem-first", effect: .additional)
        ])
        let clauseStructure = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: ["agent"], constructions: [
            .init(id: "construction", agreement: .init(categories: ["a_b"], controllers: [
                .init(relationID: "subject", when: ["007": "numeric"])
            ], defaultValues: ["a_b": "one"]))
        ])
        let reading = try syntheticReading(languageID: language.id)
        let clauses = ClauseReading(grammarReading: reading, clauses: [
            .init(id: "clause", predicateWordID: "predicate", phraseID: "clause-phrase", constructionID: "construction", arguments: [
                .init(id: "argument", relationID: "subject", realization: .overt(.phrase("actor-phrase")),
                      features: ["a_b": .specified("one"), "007": .specified("numeric")])
            ], argumentsComplete: true)
        ], phrases: [
            .init(id: "actor-phrase", members: [.word("actor")], headWordID: "actor"),
            .init(id: "clause-phrase", members: [.phrase("actor-phrase"), .word("predicate")], headWordID: "predicate")
        ], events: [
            .init(id: "event", clauseID: "clause", roles: [.init(roleID: "agent", participantID: "participant", argumentID: "argument")])
        ], participants: [.init(id: "participant", label: "Actor")], wordOrder: ["actor", "predicate"])
        let writing = try WritingDescription(language: language, words: words, systems: [
            .init(id: "latin", direction: .leftToRight, units: [.init(id: "text-unit", text: "ta a")],
                  spellings: [.init(id: "text", text: "ta a", unitIDs: ["text-unit"])])
        ], readings: [reading], links: [
            .init(id: "written-link", systemID: "latin", spellingID: "text", spokenFormIDs: ["ta", "a"],
                  grammaticalReadingID: reading.id, context: "Synthetic")
        ])
        let description = try LanguageDescription(language: language, words: words, clauses: clauseStructure, readings: [reading],
                                                  clauseReadings: [clauses], writing: writing)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func syntheticLanguage(relations: [LanguageRelation] = []) throws -> Language {
        let ta = try PhonologicalForm(id: "ta", syllables: [.init(nucleus: ["a"], onset: ["t"], stress: .unannotated)])
        let a = try PhonologicalForm(id: "a", syllables: [.init(nucleus: ["a"], stress: .unannotated)])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a"), "t": PhonemeFixture.consonant(id: "t")])
        return try Language(id: "toy", name: "Synthetic coding fixture", phonologicalForms: [ta.id: ta, a.id: a],
                            phonology: phonology, relations: relations)
    }

    func syntheticReading(languageID: String) throws -> PreparedGrammaticalReading {
        let id = "reading"
        let phrase = try PhonologicalPhrase(id: "phrase", forms: ["ta", "a"], boundaries: [.word])
        return PreparedGrammaticalReading(id: id, languageID: languageID, phrase: phrase, words: [
            .withLexicalReference(id: "actor", reference: .init(entryID: "actor", formID: "actor-form", senseID: "actor-sense"),
                                  features: actorFeatures(stemID: "reading-stem")),
            .withFeatures(id: "predicate", features: ["a_b": .init(value: .specified("one"))])
        ], morphemes: [
            .init(id: "reading-stem", morphemeID: "stem", grammaticalWordID: "actor", spans: [.init(wordIndex: 0, segments: 0..<1)],
                  prosodicHost: .init(readingID: id, wordIndex: 0)),
            .init(id: "reading-suffix", morphemeID: "suffix", grammaticalWordID: "actor", spans: [.init(wordIndex: 0, segments: 1..<2)]),
            .init(id: "reading-predicate", morphemeID: "predicate", grammaticalWordID: "predicate",
                  spans: [.init(wordIndex: 1, segments: 0..<1)])
        ])
    }
}
