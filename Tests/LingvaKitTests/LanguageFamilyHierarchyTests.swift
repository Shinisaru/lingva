import Foundation
import LingvaKit
import XCTest

final class LanguageFamilyHierarchyTests: XCTestCase {
    func testDiamondKeepsBothParentsAndUniqueDirectAndInheritedMembers() throws {
        let configuration = try diamondConfiguration()
        let hierarchy = try LanguageFamilyHierarchy(configuration: configuration, families: diamondFamilies, legacyGroups: diamondGroups)
        XCTAssertEqual(configuration.families.map(\.id), ["Island Label", "Leaf Label", "West Label"])
        XCTAssertEqual(configuration.families.map { $0.members.map(\.id) }, [["islander"], ["south", "north"], ["west-variety"]])
        XCTAssertEqual(hierarchy.families.map(\.id), ["east", "island", "leaf", "root", "west"])
        XCTAssertEqual(hierarchy.family(id: "leaf")?.parentIDs, ["west", "east"])
        XCTAssertEqual(hierarchy.ancestors(of: "leaf")?.map(\.id), ["east", "root", "west"])
        XCTAssertEqual(hierarchy.descendants(of: "root")?.map(\.id), ["east", "leaf", "west"])
        XCTAssertEqual(hierarchy.directMembers(of: "leaf")?.map(\.language.id), ["south", "north"])
        XCTAssertEqual(hierarchy.directMembers(of: "west")?.map(\.language.id), ["west-variety"])
        XCTAssertEqual(hierarchy.directMembers(of: "root"), [])
        XCTAssertEqual(hierarchy.members(of: "root")?.map(\.language.id), ["south", "west-variety", "north"])
        XCTAssertEqual(hierarchy.members(of: "east")?.map(\.language.id), ["south", "north"])
        XCTAssertEqual(hierarchy.members(of: "island")?.map(\.language.id), ["islander"])
        XCTAssertEqual(hierarchy.ancestors(of: "island"), [])
        XCTAssertNil(hierarchy.family(id: "Leaf Label"))
        XCTAssertNil(hierarchy.ancestors(of: "missing"))
        XCTAssertNil(hierarchy.descendants(of: "missing"))
        XCTAssertNil(hierarchy.directMembers(of: "missing"))
        XCTAssertNil(hierarchy.members(of: "missing"))
    }

    func testFlatConfigurationRoundTripKeepsSiblingVocabularyGrammarAndRelationsLocal() throws {
        let configuration = try LanguageConfiguration(entries: [
            describedEntry(id: "south", acceptedNumber: "sg", relations: [.init(kind: .dialectOf, targetLanguageID: "north")]),
            plainEntry(id: "islander", familyName: "Island Label", relations: [.init(kind: .descendsFrom, targetLanguageID: "south")]),
            describedEntry(id: "north", acceptedNumber: "pl", relations: [.init(kind: .descendsFrom, targetLanguageID: "external")])
        ])
        try withDirectory { directory in
            let url = directory.appendingPathComponent("siblings.json")
            try configuration.save(to: url)
            let original = try Data(contentsOf: url)
            let reopened = try LanguageConfiguration.load(from: url)
            let hierarchy = try LanguageFamilyHierarchy(configuration: reopened, families: diamondFamilies, legacyGroups: diamondGroups)
            let members = try XCTUnwrap(hierarchy.members(of: "root"))
            XCTAssertEqual(members, [configuration.entries[0], configuration.entries[2]])
            XCTAssertEqual(hierarchy.members(of: "island"), [configuration.entries[1]])
            let renamed = try hierarchy.renamingFamily("leaf", to: "Reclassified title")
            XCTAssertEqual(renamed.directMembers(of: "leaf"), members)
            XCTAssertEqual(members.map(\.language.relations), [
                [.init(kind: .dialectOf, targetLanguageID: "north")],
                [.init(kind: .descendsFrom, targetLanguageID: "external")]
            ])
            let local = try members.map { member in
                let description = try XCTUnwrap(member.description)
                let words = try XCTUnwrap(description.words)
                let reading = try XCTUnwrap(description.readings.first)
                let rule = try XCTUnwrap(words.featureRules["number-rule"])
                XCTAssertEqual(words.grammar.languageID, member.language.id)
                XCTAssertEqual(words.entries.first?.id, "noun")
                XCTAssertEqual(words.entries.first?.senses.first?.gloss, "\(member.language.id) sense")
                XCTAssertEqual(words.entries.first?.forms.map(\.id), ["shared-form", "\(member.language.id)-only"])
                XCTAssertEqual(reading.words.first?.lexicalReference?.formID, "shared-form")
                return (words, reading, rule)
            }
            XCTAssertEqual(try local.map { try $0.0.checkFeatures($0.2, on: "token", in: $0.1).outcome }, [.conflicts, .fits])
            XCTAssertThrowsError(try local[1].0.checkFeatures(local[1].2, on: "token", in: local[0].1)) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["languageID"])
            }
            try reopened.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), original)
        }
    }

    func testFrozenFlatConfigurationsWithoutLabelsRemainUnassignedAndByteIdentical() throws {
        try withDirectory { directory in
            try ["phrase-v23", "grammar-v24", "mixed-v24"].forEach { name in
                let source = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "LegacyConfiguration"))
                let configuration = try LanguageConfiguration.load(from: source)
                XCTAssertTrue(configuration.families.isEmpty)
                let hierarchy = try LanguageFamilyHierarchy(configuration: configuration, families: [.init(id: "root", name: "Root")],
                                                            legacyGroups: [])
                XCTAssertEqual(hierarchy.members(of: "root"), [])
                let destination = directory.appendingPathComponent(name + ".json")
                try configuration.save(to: destination)
                XCTAssertEqual(try Data(contentsOf: destination), try Data(contentsOf: source))
            }
        }
    }

    func testGraphDiagnosticsIdentifyTheAuthoredParentOrID() throws {
        let configuration = try LanguageConfiguration(entries: [plainEntry(id: "none")])
        let first = Family(id: "first", name: "Same")
        let rows: [([Family], [String], String)] = [
            ([.init(id: "", name: "Blank")], ["families", "0", "id"], "empty family ID"),
            ([first, .init(id: "first", name: "Other")], ["families", "1", "id"], "duplicate family ID `first`"),
            ([first, .init(id: "child", name: "Child", parentIDs: ["first", "missing"])],
             ["families", "1", "parentIDs", "1"], "unknown parent family `missing`"),
            ([first, .init(id: "child", name: "Child", parentIDs: ["first", "first"])],
             ["families", "1", "parentIDs", "1"], "duplicate parent family `first`"),
            ([first, .init(id: "child", name: "Child", parentIDs: ["first", "child"])],
             ["families", "1", "parentIDs", "1"], "family cannot be its own parent"),
            ([.init(id: "a", name: "A", parentIDs: ["first", "b"]), first,
              .init(id: "b", name: "B", parentIDs: ["first", "c"]), .init(id: "c", name: "C", parentIDs: ["a"])],
             ["families", "3", "parentIDs", "0"], "parent link closes a family cycle")
        ]
        rows.forEach { families, path, reason in
            assertInvalid(path, reason) {
                try LanguageFamilyHierarchy(configuration: configuration, families: families, legacyGroups: [])
            }
        }
    }

    func testIterativeTraversalAndCycleDetectionHandleADeepParentChain() throws {
        let count = 30_000
        let configuration = try LanguageConfiguration(entries: [plainEntry(id: "leaf-variety", familyName: "Leaf Label")])
        let groups = [Group(familyName: "Leaf Label", familyID: "0")]
        let chain = (0..<count).map { index in
            Family(id: String(index), name: "Family \(index)", parentIDs: index + 1 == count ? [] : [String(index + 1)])
        }
        let hierarchy = try LanguageFamilyHierarchy(configuration: configuration, families: chain, legacyGroups: groups)
        let root = String(count - 1)
        XCTAssertEqual(hierarchy.ancestors(of: "0")?.count, count - 1)
        XCTAssertEqual(hierarchy.descendants(of: root)?.count, count - 1)
        XCTAssertEqual(hierarchy.members(of: root)?.map(\.language.id), ["leaf-variety"])

        var cyclic = chain + [.init(id: "complete", name: "Detached branch")]
        cyclic[count - 1] = .init(id: root, name: "Former root", parentIDs: ["complete", "1"])
        assertInvalid(["families", root, "parentIDs", "1"], "parent link closes a family cycle") {
            try LanguageFamilyHierarchy(configuration: configuration, families: cyclic, legacyGroups: groups)
        }
    }

    func testLegacyAssociationsUseExactLabelsAndCanBeReusedAcrossSplitConfigurations() throws {
        let north = try plainEntry(id: "north", familyName: "Historic North")
        let south = try plainEntry(id: "south", familyName: "Historic South")
        let unnamed = try plainEntry(id: "unassigned")
        let groups: [Group] = [
            .init(familyName: "Historic North", familyID: "leaf"), .init(familyName: "Historic South", familyID: "leaf")
        ]
        let families = [Family(id: "leaf", name: "Shared")]
        let collection = try LanguageConfiguration(entries: [south, unnamed, north])
        let joined = try LanguageFamilyHierarchy(configuration: collection, families: families, legacyGroups: groups)
        XCTAssertEqual(joined.directMembers(of: "leaf"), [south, north])

        let split = try LanguageConfiguration(entries: [north])
        let northOnly = try LanguageFamilyHierarchy(configuration: split, families: families, legacyGroups: groups)
        XCTAssertEqual(northOnly.legacyGroups, groups)
        XCTAssertEqual(northOnly.directMembers(of: "leaf"), [north])
        XCTAssertEqual(try LanguageFamilyHierarchy(configuration: LanguageConfiguration(entries: [unnamed]), families: [], legacyGroups: []).families, [])
    }

    func testLegacyDiagnosticsLocateUnknownFamiliesDuplicateLabelsAndUnmappedEntries() throws {
        let configuration = try LanguageConfiguration(entries: [
            plainEntry(id: "unassigned"), plainEntry(id: "member", familyName: "Legacy Label")
        ])
        let families = [Family(id: "stable", name: "Legacy Label")]
        let valid = Group(familyName: "Legacy Label", familyID: "stable")
        let rows: [([Group], [String], String)] = [
            ([], ["entries", "1", "familyName"], "no family ID associated with legacy label `Legacy Label`"),
            ([.init(familyName: "legacy label", familyID: "stable")],
             ["entries", "1", "familyName"], "no family ID associated with legacy label `Legacy Label`"),
            ([valid, valid], ["legacyGroups", "1", "familyName"], "duplicate legacy family label `Legacy Label`"),
            ([valid, .init(familyName: "Unused", familyID: "missing")],
             ["legacyGroups", "1", "familyID"], "unknown family `missing`"),
            ([.init(familyName: "", familyID: "stable")], ["legacyGroups", "0", "familyName"], "empty legacy family label")
        ]
        rows.forEach { groups, path, reason in
            assertInvalid(path, reason) {
                try LanguageFamilyHierarchy(configuration: configuration, families: families, legacyGroups: groups)
            }
        }
    }

    func testQueriesRemainDeterministicAcrossDeclarationAndConfigurationOrders() throws {
        let config = try diamondConfiguration()
        let hierarchy = try LanguageFamilyHierarchy(configuration: config, families: diamondFamilies, legacyGroups: diamondGroups)
        let reordered = try LanguageFamilyHierarchy(configuration: config, families: Array(diamondFamilies.reversed()),
                                                    legacyGroups: Array(diamondGroups.reversed()))
        XCTAssertEqual(reordered.families, hierarchy.families)
        hierarchy.families.map(\.id).forEach { id in
            XCTAssertEqual(reordered.ancestors(of: id), hierarchy.ancestors(of: id))
            XCTAssertEqual(reordered.descendants(of: id), hierarchy.descendants(of: id))
            XCTAssertEqual(reordered.directMembers(of: id), hierarchy.directMembers(of: id))
            XCTAssertEqual(reordered.members(of: id), hierarchy.members(of: id))
        }

        let reversed = try LanguageConfiguration(entries: Array(config.entries.reversed()))
        let reversedHierarchy = try LanguageFamilyHierarchy(configuration: reversed, families: diamondFamilies, legacyGroups: diamondGroups)
        let expected = try XCTUnwrap(hierarchy.members(of: "root"))
        XCTAssertEqual(reversedHierarchy.members(of: "root"), Array(expected.reversed()))
    }

    func testRenamingChangesOnlyTheDisplayName() throws {
        let configuration = try diamondConfiguration()
        let hierarchy = try LanguageFamilyHierarchy(configuration: configuration, families: diamondFamilies, legacyGroups: diamondGroups)
        let changed = try hierarchy.renamingFamily("leaf", to: "Shared display name")
        XCTAssertEqual(hierarchy.family(id: "leaf")?.name, "Leaf display name")
        XCTAssertEqual(changed.families.filter { $0.name == "Shared display name" }.map(\.id), ["island", "leaf", "root"])
        XCTAssertEqual(changed.family(id: "leaf")?.parentIDs, ["west", "east"])
        XCTAssertEqual(changed.legacyGroups, hierarchy.legacyGroups)
        XCTAssertEqual(changed.ancestors(of: "leaf"), hierarchy.ancestors(of: "leaf"))
        XCTAssertEqual(changed.directMembers(of: "leaf"), hierarchy.directMembers(of: "leaf"))
        XCTAssertEqual(changed.members(of: "root"), hierarchy.members(of: "root"))
        assertInvalid(["familyID"], "unknown family `missing`") {
            try hierarchy.renamingFamily("missing", to: "New name")
        }
    }
}

private extension LanguageFamilyHierarchyTests {
    typealias Family = LanguageFamilyHierarchy.Family
    typealias Group = LanguageFamilyHierarchy.LegacyGroup

    func assertInvalid<Value>(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? LanguageFamilyHierarchy.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    func describedEntry(id: String, acceptedNumber: String, relations: [LanguageRelation]) throws -> LanguageConfiguration.Entry {
        let grammar = try Grammar(languageID: id, categories: ["number": ["sg", "pl"]], morphemes: [.init(id: "stem")])
        let common = WordForm(id: "shared-form", features: ["number": .init(value: .specified("pl"))])
        let entry = WordEntry(id: "noun", senses: [.init(id: "common", gloss: "\(id) sense")],
                              forms: [common, .init(id: "\(id)-only")])
        let rule = WordStructure.FeatureRule(id: "number-rule", require: "number", allowedValues: [acceptedNumber])
        let words = try WordStructure.withFeatureRules(grammar: grammar, entries: [entry], featureRules: [rule])
        let form = try PhonologicalForm(id: "spoken", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        let language = try Language(id: id, name: id, phonologicalForms: [form.id: form], phonology: phonology(), relations: relations)
        let speech = try PhonologicalPhrase(id: "phrase", forms: [form.id], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "reading", languageID: id, phrase: speech, words: [
            .withLexicalReference(id: "token", reference: .init(entryID: "noun", formID: common.id, senseID: "common"))
        ], morphemes: [
            .init(id: "stem-token", morphemeID: "stem", grammaticalWordID: "token", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        return try .init(language: language, description: description, familyName: "Leaf Label")
    }

    func diamondConfiguration() throws -> LanguageConfiguration {
        try .init(entries: [
            plainEntry(id: "south", familyName: "Leaf Label", relations: [.init(kind: .dialectOf, targetLanguageID: "north")]),
            plainEntry(id: "islander", familyName: "Island Label", relations: [.init(kind: .descendsFrom, targetLanguageID: "south")]),
            plainEntry(id: "west-variety", familyName: "West Label"),
            plainEntry(id: "north", familyName: "Leaf Label"),
            plainEntry(id: "unassigned", relations: [.init(kind: .dialectOf, targetLanguageID: "north")])
        ])
    }

    var diamondFamilies: [Family] {
        [
            .init(id: "root", name: "Shared display name"), .init(id: "west", name: "West", parentIDs: ["root"]),
            .init(id: "leaf", name: "Leaf display name", parentIDs: ["west", "east"]),
            .init(id: "island", name: "Shared display name"), .init(id: "east", name: "East", parentIDs: ["root"])
        ]
    }

    var diamondGroups: [Group] {
        [
            .init(familyName: "West Label", familyID: "west"), .init(familyName: "Leaf Label", familyID: "leaf"),
            .init(familyName: "Island Label", familyID: "island")
        ]
    }

    func phonology() throws -> Phonology {
        try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
    }

    func plainEntry(id: String, familyName: String = "", relations: [LanguageRelation] = []) throws -> LanguageConfiguration.Entry {
        let language = try Language(id: id, name: id, phonology: phonology(), relations: relations)
        return .init(language: language, familyName: familyName)
    }

    func withDirectory(_ body: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        try body(directory)
    }
}
