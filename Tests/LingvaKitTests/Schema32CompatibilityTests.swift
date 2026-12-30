import Foundation
import LingvaKit
import XCTest

final class Schema32CompatibilityTests: XCTestCase {
    func testBareEntryCodingPreservesUsageAndEarlierSelections() throws {
        let entry = try usageEntry()
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        try [false, true].forEach { snakeCase in
            encoder.keyEncodingStrategy = snakeCase ? .convertToSnakeCase : .useDefaultKeys
            decoder.keyDecodingStrategy = snakeCase ? .convertFromSnakeCase : .useDefaultKeys
            let bare = try decoder.decode(LanguageConfiguration.Entry.self, from: encoder.encode(entry))
            XCTAssertEqual(bare, entry)
            let description = try XCTUnwrap(bare.description)
            let reading = try XCTUnwrap(description.clauseReadings.last)
            let checks = try description.checkSavedUsage(in: reading, language: bare.language)
            XCTAssertEqual(checks.map(\.check.outcome), [.insufficientInformation, .unconstrained])
            XCTAssertEqual(checks[0].links.map(\.formID), ["gave", nil])
            XCTAssertEqual(checks[0].check.participants.mapValues(\.id), [.addressee: "woman", .referent: "woman", .speaker: "effort"])
            XCTAssertEqual(reading.speechActs.first?.primary, .request)
            XCTAssertEqual(reading.scopeBindings.first?.scope, .unspecified)
            XCTAssertEqual(reading.eventBindings.first?.eventID, "giving-up")
            XCTAssertEqual(reading.constructionSelections.first?.patternID, "giving")
        }
    }

    func testChecksReturnAuthoredLinkSpellingForEquivalentUnicodeReferences() throws {
        let fixture = try SavedMeaningFixture()
        let reading = try fixture.givingUp().reading
        let definitionID = "caf\u{00E9}"
        let authoredID = "cafe\u{0301}"
        XCTAssertEqual(definitionID, authoredID)
        XCTAssertNotEqual(Array(definitionID.utf8), Array(authoredID.utf8))
        let rule = UsageRestriction(id: definitionID, languageID: fixture.language.id, requirements: [])
        let link = UsageRestriction.Link(languageID: fixture.language.id, restrictionID: authoredID, entryID: "give", formID: "gave")
        let detail = try fixture.clauses.checkUsageRestriction(definitionID, restrictions: [rule], links: [link],
                                                               for: "gave", context: .init(), in: reading)
        XCTAssertEqual(detail.links.map { Array($0.restrictionID.utf8) }, [Array(authoredID.utf8)])
        let local = try fixture.clauses.withUsageRestrictions([rule], links: [link])
        let interpretation = reading.withUsageSelections([.init(restrictionID: definitionID, wordID: "gave", context: .init())])
        let entry = try fixture.makeEntry([interpretation], clauses: local)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("unicode-link.json")
            _ = try Schema26TestDocument.save([entry], at: url, version: 32)
            let reopened = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first)
            let saved = try XCTUnwrap(reopened.description)
            let selected = try XCTUnwrap(saved.clauseReadings.first)
            let checks = try saved.checkSavedUsage(in: selected, language: reopened.language)
            XCTAssertEqual(checks.first?.links.map { Array($0.restrictionID.utf8) }, [Array(authoredID.utf8)])
        }
    }

    func testMalformedRecordsReportIndexedFieldsForSingleAndMixedOwners() throws {
        let legacy = try legacyEntry("phrase-v23", directory: "LegacyConfiguration")
        let entry = try usageEntry()
        let description = ["description"]
        let rule = description + ["clauses", "usageRestrictions", "0"]
        let link = description + ["clauses", "usageRestrictionLinks", "0"]
        let selection = description + ["clauseReadings", "1", "usageSelections", "0"]
        let dimension = rule + ["requirements", "0", "dimension"]
        let damage: [([String], Any?, String)] = [
            (dimension + ["role"], "observer", "unknown usage role"),
            (dimension + ["role"], nil, "role"),
            (dimension + ["kind"], "register", "only politeness specifies a role"),
            (rule + ["requirements", "0", "allowedValues"], ["honorific", "honorific"], "duplicate"),
            (rule + ["requirements", "0", "allowedValues"], [String](), "supply at least one"),
            (link + ["formID"], "up", "unknown form on the linked entry"),
            (link + ["formID"], NSNull(), "cannot be null"),
            (link + ["entryID"], "up", "unknown form on the linked entry"),
            (link + ["restrictionID"], "other-variety", "unknown usage restriction"),
            (selection + ["wordID"], "missing", "unknown word occurrence"),
            (selection + ["wordID"], "up", "restriction is not linked"),
            (selection + ["restrictionID"], "missing", "unknown usage restriction"),
            (selection + ["context", "participants", "referent"], "neighbor", "unknown participant in this reading"),
            (selection + ["context", "politeness", "speaker"], "", "empty politeness value"),
            (selection + ["context", "politeness", "observer"], "respectful", "unknown field"),
            (selection + ["context", "register"], NSNull(), "cannot be null"),
            (selection + ["context"], nil, "context"),
            (selection + ["outcome"], "fits", "unknown field"),
            (selection + ["word_id"], "gave", "unknown field")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let good = directory.appendingPathComponent("last-good.json")
            let damaged = directory.appendingPathComponent("damaged.json")
            try [[entry], [legacy.entry, entry]].forEach { entries in
                let prefix = entries.count == 1 ? ["data"] : ["data", "1"]
                let bytes = try Schema26TestDocument.save(entries, at: good, version: 32)
                let object = try Schema26TestDocument.object(from: bytes)
                try damage.forEach { path, value, reason in
                    let mutated = try Schema26TestDocument.replacing(prefix + path, with: value, in: object)
                    try Schema26TestDocument.write(mutated, to: damaged)
                    let field: [String]
                    switch reason {
                    case "restriction is not linked": field = selection + ["restrictionID"]
                    case "only politeness specifies a role": field = dimension + ["role"]
                    case "unknown form on the linked entry": field = link + ["formID"]
                    case "duplicate": field = path + ["1"]
                    default: field = path
                    }
                    Schema26TestDocument.assertInvalid(damaged, owner: entry.language.id, path: prefix + field, reason: reason)
                }
                let duplicate = prefix + selection + ["context", "participants", "referent"]
                try writeDuplicate(at: duplicate, in: object, to: damaged)
                Schema26TestDocument.assertInvalid(damaged, owner: entry.language.id, path: duplicate, reason: "duplicate configuration field")
                XCTAssertThrowsError(try LanguageConfiguration.load(from: damaged).save(to: good))
                XCTAssertEqual(try Data(contentsOf: good), bytes)
                XCTAssertEqual(try LanguageConfiguration.load(from: good).entries, entries)
            }
        }
    }

    func testMixedSplitAndRemovalPreserveEarlierMinimaAndBytes() throws {
        let fixture = try legacyEntry("grammar-v24", directory: "LegacyConfiguration")
        let older = try usageEntry("prior-variety", storesRules: false)
        let rulesOnly = try usageEntry("rules-only", storesExamples: false)
        let newer = try usageEntry("with-usage")
        let entries = [fixture.entry, older, rulesOnly, newer]
        try Schema26TestDocument.withDirectory { directory in
            let split = directory.appendingPathComponent("split.json")
            let mixed = directory.appendingPathComponent("mixed.json")
            let versions = [24, 31, 32, 32]
            let previous = try zip(entries, versions).map { try Schema26TestDocument.save([$0.0], at: split, version: $0.1) }
            XCTAssertEqual(previous[0], fixture.bytes)
            let bytes = try Schema26TestDocument.save(entries, at: mixed, version: 32)
            let reopened = try LanguageConfiguration.load(from: mixed)
            XCTAssertEqual(reopened.entries, entries)
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: mixed, version: 32), bytes)
            try zip(zip(reopened.entries, versions), previous).forEach { pair in
                XCTAssertEqual(try Schema26TestDocument.save([pair.0.0], at: split, version: pair.0.1), pair.1)
            }
            let control = try usageEntry("with-usage", storesRules: false)
            let object = try Schema26TestDocument.object(from: previous[3])
            let owner = ["data", "description"]
            let removedFields = usageFields(interpretation: "1").map { owner + $0 }
            let withoutContent = try removedFields.reduce(object) { result, path in
                try Schema26TestDocument.replacing(path, with: [Any](), in: result)
            }
            try Schema26TestDocument.write(withoutContent, to: split)
            let normalized = try LanguageConfiguration.load(from: split)
            XCTAssertEqual(normalized.entries, [control])
            let expected = try Schema26TestDocument.save([control], at: mixed, version: 31)
            XCTAssertEqual(try Schema26TestDocument.save(normalized.entries, at: split, version: 31), expected)
        }
    }

    func testOlderHeadersRejectNewFieldsEvenWhenEmptyOrNull() throws {
        let fixture = try legacyEntry("grammar-v24", directory: "LegacyConfiguration")
        let object = try Schema26TestDocument.object(from: fixture.bytes)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("older.json")
            let owner = ["data", "description"]
            try (24...32).forEach { version in
                var document = object
                document["schemaVersion"] = version
                try usageFields(interpretation: "0").map { owner + $0 }.forEach { path in
                    let null = try Schema26TestDocument.replacing(path, with: NSNull(), in: document)
                    try Schema26TestDocument.write(null, to: url)
                    Schema26TestDocument.assertInvalid(url, owner: fixture.entry.language.id, path: path,
                                                       reason: version == 32 ? "cannot be null" : "requires configuration schema version 32")
                    if version < 32 {
                        let empty = try Schema26TestDocument.replacing(path, with: [Any](), in: document)
                        try Schema26TestDocument.write(empty, to: url)
                        Schema26TestDocument.assertInvalid(url, owner: fixture.entry.language.id, path: path,
                                                           reason: "requires configuration schema version 32")
                    }
                }
            }
        }
    }
}

private extension Schema32CompatibilityTests {
    func usageFields(interpretation: String) -> [[String]] {
        [
            ["clauses", "usageRestrictions"], ["clauses", "usageRestrictionLinks"],
            ["clauseReadings", interpretation, "usageSelections"]
        ]
    }

    func legacyEntry(_ name: String, directory: String) throws -> (entry: LanguageConfiguration.Entry, bytes: Data) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory))
        return (try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first), try Data(contentsOf: url))
    }

    func usageEntry(
        _ id: String = "en-usage-schema", storesRules: Bool = true, storesExamples: Bool = true
    ) throws -> LanguageConfiguration.Entry {
        let fixture = try SavedMeaningFixture(languageID: id)
        let sample = try fixture.givingUp(mixed: true)
        let first = sample.reading.withScopeAndActs(scopeBindings: [.init(eventID: "giving-up", scope: .unspecified)])
        let second = first.withScopeAndActs(scopeBindings: first.scopeBindings, speechActs: [.init(clauseID: "main", primary: .request)])
        let coverage = [sample.reading.grammarReading.id: sample.claims]
        guard storesRules else { return try fixture.makeEntry([first, second], wholeForms: coverage) }
        let restrictions: [UsageRestriction] = [
            .init(id: "social", languageID: id, requirements: [
                .init(.politeness(.referent), allowedValues: ["respectful", "尊敬"]),
                .init(.addresseeCount, allowedValues: ["one"]),
                .init(.register, allowedValues: ["example"])
            ]),
            .init(id: "empty", languageID: id, requirements: [])
        ]
        let links: [UsageRestriction.Link] = [
            .init(languageID: id, restrictionID: "social", entryID: "give", formID: "gave"),
            .init(languageID: id, restrictionID: "empty", entryID: "give"),
            .init(languageID: id, restrictionID: "social", entryID: "give")
        ]
        let context = UsageContext(register: "example", participants: [.addressee: "woman", .referent: "woman", .speaker: "effort"],
                                   politeness: [.referent: "尊敬"])
        let supported = try fixture.clauses.withUsageRestrictions(restrictions, links: links)
        let selections: [UsageRestriction.Selection] = [
            .init(restrictionID: "social", wordID: "gave", context: context),
            .init(restrictionID: "empty", wordID: "gave", context: .init())
        ]
        return try fixture.makeEntry([first, second.withUsageSelections(storesExamples ? selections : [])],
                                     wholeForms: coverage, clauses: supported)
    }

    func writeDuplicate(at path: [String], in object: Schema26TestDocument.Object, to url: URL) throws {
        let marked = try Schema26TestDocument.replacing(path, with: "__SCHEMA32_MARKER__", in: object)
        let json = try String(decoding: JSONSerialization.data(withJSONObject: marked, options: [.sortedKeys]), as: UTF8.self)
        let range = try XCTUnwrap(json.range(of: #""__SCHEMA32_MARKER__""#))
        try Data(json.replacingCharacters(in: range, with: #""woman","ref\u0065rent":"woman""#).utf8).write(to: url)
    }
}
