import Foundation
import LingvaKit
import XCTest

final class FamilyCompatibilityBaselineTests: XCTestCase {
    func testSplitReassemblyAndReorderingKeepDirectFamiliesAndLocalRules() throws {
        let cases = specimens
        let entries = try cases.map(makeEntry)
        try withDirectory { directory in
            let together = try roundTrip(entries, as: "together", in: directory, version: 25)
            XCTAssertEqual(together.configuration.families.map(\.id), ["Control Family", "Sibling Family"])
            XCTAssertEqual(together.configuration.families.map(\.name), ["Control Family", "Sibling Family"])
            XCTAssertEqual(together.configuration.families.map { $0.members.map(\.id) }, [["control"], ["south", "north"]])
            try assertLocalBehavior(of: together.configuration, specimens: cases)

            let splits = try zip(together.configuration.entries, cases).map { entry, specimen in
                let split = try roundTrip([entry], as: "split-" + specimen.id, in: directory, version: specimen.version)
                XCTAssertEqual(split.configuration.families.map(\.id), [specimen.familyName])
                XCTAssertEqual(split.configuration.families.map { $0.members.map(\.id) }, [[specimen.id]])
                try assertLocalBehavior(of: split.configuration, specimens: [specimen])
                return try XCTUnwrap(split.configuration.entries.first)
            }

            let reassembled = try roundTrip(splits, as: "reassembled", in: directory, version: 25)
            XCTAssertEqual(reassembled.configuration.families, together.configuration.families)
            XCTAssertEqual(reassembled.bytes, together.bytes)
            try assertLocalBehavior(of: reassembled.configuration, specimens: cases)

            let reversed = try roundTrip(Array(splits.reversed()), as: "reordered", in: directory, version: 25)
            XCTAssertEqual(reversed.configuration.families.map(\.id), ["Control Family", "Sibling Family"])
            XCTAssertEqual(reversed.configuration.families.map { $0.members.map(\.id) }, [["control"], ["north", "south"]])
            XCTAssertNotEqual(reversed.bytes, together.bytes)
            try assertLocalBehavior(of: reversed.configuration, specimens: Array(cases.reversed()))
        }
    }

    func testSiblingRelationshipDoesNotAuthorizeAForeignReadingOrSupplyRules() throws {
        try withDirectory { directory in
            let cases = specimens
            let saved = try roundTrip(cases.map(makeEntry), as: "scope", in: directory, version: 25)
            let entries = saved.configuration.entries
            let north = try XCTUnwrap(entries.first { $0.language.id == "north" }?.description)
            let south = try XCTUnwrap(entries.first { $0.language.id == "south" }?.description)
            let northWords = try XCTUnwrap(north.words)
            let southWords = try XCTUnwrap(south.words)
            let southReading = try XCTUnwrap(south.readings.first)
            let northRule = try XCTUnwrap(northWords.featureRules["number-rule"])
            let southRule = try XCTUnwrap(southWords.featureRules["number-rule"])

            XCTAssertThrowsError(try northWords.checkFeatures(northRule, on: "token", in: southReading)) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["languageID"])
            }
            let foreignForm = PreparedGrammaticalReading(
                id: southReading.id, languageID: southReading.languageID, phrase: southReading.phrase,
                words: [.withLexicalReference(id: "token", reference: .init(entryID: "noun", formID: "north-only"))],
                morphemes: southReading.morphemes
            )
            XCTAssertThrowsError(try southWords.validate(foreignForm)) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["words", "0", "lexicalReference", "formID"])
            }
            XCTAssertNil(southWords.featureRules["north-only-rule"])
            XCTAssertEqual(try southWords.checkFeatures(southRule, on: "token", in: southReading).outcome, .conflicts)

            // A caller can explicitly pass an ad hoc rule. This leaves the stored rule unchanged.
            XCTAssertEqual(try southWords.checkFeatures(northRule, on: "token", in: southReading).outcome, .fits)
            XCTAssertEqual(southWords.featureRules["number-rule"], southRule)
        }
    }
}

private extension FamilyCompatibilityBaselineTests {
    struct Specimen {
        let allowedValues: Set<String>?
        let familyName: String
        let id: String
        let outcome: WordStructure.FeatureCheck.Outcome?
        let relations: [LanguageRelation]
        let version: Int
    }

    typealias Object = [String: Any]

    func assertFileShape(_ data: Data, entries: [LanguageConfiguration.Entry], version: Int) throws {
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? Object)
        XCTAssertEqual(Set(root.keys), ["schemaVersion", "kind", "data"])
        XCTAssertEqual(root["schemaVersion"] as? Int, version)
        let payloads: [Object]
        if entries.count == 1 {
            XCTAssertEqual(root["kind"] as? String, "language")
            payloads = [try XCTUnwrap(root["data"] as? Object)]
        } else {
            XCTAssertEqual(root["kind"] as? String, "languages")
            payloads = try XCTUnwrap(root["data"] as? [Object])
        }
        XCTAssertEqual(payloads.count, entries.count)
        try zip(payloads, entries).forEach { payload, entry in
            XCTAssertEqual(payload["id"] as? String, entry.language.id)
            XCTAssertEqual(payload["familyName"] as? String, entry.familyName)
            XCTAssertNil(payload["familyID"])
            let relations = try XCTUnwrap(payload["relations"] as? [[String: String]])
            let expected = entry.language.relations.map { ["kind": $0.kind.rawValue, "targetLanguageID": $0.targetLanguageID] }
            XCTAssertEqual(relations, expected)
        }
    }

    func assertLocalBehavior(of configuration: LanguageConfiguration, specimens: [Specimen]) throws {
        XCTAssertEqual(configuration.languages.map(\.id), specimens.map(\.id))
        try zip(configuration.entries, specimens).forEach { entry, specimen in
            XCTAssertEqual(entry.familyName, specimen.familyName)
            XCTAssertEqual(entry.language.relations, specimen.relations)
            let description = try XCTUnwrap(entry.description)
            let words = try XCTUnwrap(description.words)
            let reading = try XCTUnwrap(description.readings.first)
            XCTAssertEqual(words.grammar.languageID, specimen.id)
            XCTAssertEqual(reading.languageID, specimen.id)
            XCTAssertEqual(words.entries.map(\.id), ["noun"])
            XCTAssertEqual(words.entries.first?.forms.map(\.id), ["shared-form", "\(specimen.id)-only"])
            var expectedRules: Set<String> = specimen.allowedValues == nil ? [] : ["number-rule"]
            if specimen.id == "north" {
                expectedRules.insert("north-only-rule")
            }
            XCTAssertEqual(Set(words.featureRules.keys), expectedRules)
            if let outcome = specimen.outcome {
                let rule = try XCTUnwrap(words.featureRules["number-rule"])
                XCTAssertEqual(rule.allowedValues, specimen.allowedValues)
                let result = try words.checkFeatures(rule, on: "token", in: reading)
                XCTAssertEqual(result.outcome, outcome)
                XCTAssertEqual(result.requirement.evidence.form?.feature?.value, .specified("pl"))
            } else {
                try words.validate(reading)
            }
        }
    }

    func makeEntry(_ specimen: Specimen) throws -> LanguageConfiguration.Entry {
        let grammar = try Grammar(languageID: specimen.id, categories: ["number": ["sg", "pl"]], morphemes: [.init(id: "stem")])
        let plural = WordForm(id: "shared-form", features: ["number": .init(value: .specified("pl"))])
        let local = WordForm(id: "\(specimen.id)-only", features: ["number": .init(value: .specified("sg"))])
        let entries: [WordEntry] = [.init(id: "noun", senses: [], forms: [plural, local])]
        var rules = specimen.allowedValues.map { values in
            [WordStructure.FeatureRule(id: "number-rule", require: "number", allowedValues: values)]
        } ?? []
        if specimen.id == "north" {
            rules.append(.init(id: "north-only-rule", require: "number"))
        }
        let words = try WordStructure.withFeatureRules(grammar: grammar, entries: entries, featureRules: rules)
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let form = try PhonologicalForm(id: "spoken", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let language = try Language(id: specimen.id, name: "Synthetic " + specimen.id, phonologicalForms: [form.id: form],
                                    phonology: phonology, relations: specimen.relations)
        let phrase = try PhonologicalPhrase(id: "phrase", forms: [form.id], boundaries: [])
        let reading = PreparedGrammaticalReading(
            id: "reading", languageID: specimen.id, phrase: phrase,
            words: [.withLexicalReference(id: "token", reference: .init(entryID: "noun", formID: "shared-form"))],
            morphemes: [.init(id: "stem-token", morphemeID: "stem", grammaticalWordID: "token", spans: [.init(wordIndex: 0, segments: 0..<1)])]
        )
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        return try .init(language: language, description: description, familyName: specimen.familyName)
    }

    func roundTrip(
        _ entries: [LanguageConfiguration.Entry], as name: String, in directory: URL, version: Int
    ) throws -> (configuration: LanguageConfiguration, bytes: Data) {
        let url = directory.appendingPathComponent(name + ".json")
        try LanguageConfiguration(entries: entries).save(to: url)
        let bytes = try Data(contentsOf: url)
        try assertFileShape(bytes, entries: entries, version: version)
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.entries, entries, name)
        try reopened.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes, name)
        return (reopened, bytes)
    }

    var specimens: [Specimen] {
        [
            .init(allowedValues: ["sg"], familyName: "Sibling Family", id: "south", outcome: .conflicts,
                  relations: [.init(kind: .dialectOf, targetLanguageID: "north")], version: 25),
            .init(allowedValues: nil, familyName: "Control Family", id: "control", outcome: nil,
                  relations: [.init(kind: .descendsFrom, targetLanguageID: "north")], version: 24),
            .init(allowedValues: ["pl"], familyName: "Sibling Family", id: "north", outcome: .fits,
                  relations: [.init(kind: .descendsFrom, targetLanguageID: "unloaded-ancestor")], version: 25)
        ]
    }

    func withDirectory(_ check: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try check(directory)
    }
}
