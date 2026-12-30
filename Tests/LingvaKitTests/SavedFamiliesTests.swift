import Foundation
import LingvaKit
import XCTest

final class SavedFamiliesTests: XCTestCase {
    func testDeepSavedGraphReopensAndSplitsEveryAncestor() throws {
        let count = 8_192
        let families = (0..<count).map { index in
            Family(id: "f\(index)", name: "Family \(index)",
                   parentIDs: index + 1 == count ? [] : ["f\(index + 1)"])
        } + [.init(id: "unused", name: "Unused")]
        let flat = try LanguageConfiguration(entries: [plainEntry("leaf", label: "Leaf")])
        let configured = try flat.withFamilyHierarchy(families: families, legacyGroups: [
            .init(familyName: "Leaf", familyID: "f0"), .init(familyName: "Unused label", familyID: "unused")
        ])
        try Schema26TestDocument.withDirectory { directory in
            let reopened = try reopen(configured, at: directory.appendingPathComponent("chain.json"))
            XCTAssertEqual(reopened.families.count, count + 1)
            let root = "f\(count - 1)"
            XCTAssertEqual(reopened.ancestors(of: "f0")?.count, count - 1)
            XCTAssertEqual(reopened.descendants(of: root)?.count, count - 1)
            let split = try reopened.selectingVarieties(["leaf"])
            let exported = try reopen(split.configuration, at: directory.appendingPathComponent("leaf.json"))
            XCTAssertEqual(exported.families.count, count)
            XCTAssertEqual(exported.members(of: root)?.map(\.language.id), ["leaf"])
            XCTAssertEqual(exported.legacyGroups, [.init(familyName: "Leaf", familyID: "f0")])
            XCTAssertNil(exported.family(id: "unused"))
        }
    }

    func testFullSaveEmbedsOneHierarchyAndRetainsUnusedDeclarations() throws {
        let flat = try configuration()
        let configured = try flat.withFamilyHierarchy(families: families, legacyGroups: groups)
        XCTAssertNil(flat.familyHierarchy)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("full.json")
            let reopened = try reopen(configured, at: url)
            XCTAssertEqual(reopened.families, families.sorted { $0.id < $1.id })
            XCTAssertEqual(reopened.legacyGroups, groups)
            XCTAssertEqual(reopened.configuration.families, flat.families)
            XCTAssertEqual(reopened.family(id: "coast")?.parentIDs, ["west", "east"])
            XCTAssertEqual(reopened.ancestors(of: "coast")?.map(\.id), ["east", "root", "west"])
            XCTAssertEqual(reopened.directMembers(of: "coast")?.map(\.language.id), ["south", "north"])
            XCTAssertEqual(reopened.directMembers(of: "island")?.map(\.language.id), ["islander"])
            XCTAssertEqual(reopened.members(of: "root")?.map(\.language.id), ["south", "western", "north"])
            XCTAssertEqual(reopened.members(of: "unused"), [])

            let document = try Schema26TestDocument.object(from: Data(contentsOf: url))
            XCTAssertEqual(Set(document.keys), ["schemaVersion", "kind", "data", "familyHierarchy"])
            let entries = try XCTUnwrap(document["data"] as? [Schema26TestDocument.Object])
            XCTAssertTrue(entries.allSatisfy { $0["familyHierarchy"] == nil })
        }
    }

    func testReassemblyRejectsConflictingReopenedMetadataAndPreservesInputs() throws {
        let configured = try configuration().withFamilyHierarchy(families: families, legacyGroups: groups)
        let hierarchy = try XCTUnwrap(configured.familyHierarchy)
        let left = try hierarchy.selectingVarieties(["south"])
        let right = try hierarchy.selectingVarieties(["north"])
        let renamed = try right.renamingFamily("root", to: "Another name")
        let reorderedFamilies = right.families.map { family in
            family.id == "coast"
                ? Family(id: family.id, name: family.name, parentIDs: Array(family.parentIDs.reversed())) : family
        }
        let reordered = try right.configuration.withFamilyHierarchy(families: reorderedFamilies, legacyGroups: right.legacyGroups)
        let remapped = try right.configuration.withFamilyHierarchy(families: right.families, legacyGroups: [
            .init(familyName: "Legacy Coast", familyID: "east")
        ])
        let variants: [(LanguageConfiguration, [String], String)] = [
            (renamed.configuration, ["families", "2", "name"], "conflicting name for family `root`"),
            (reordered, ["families", "0", "parentIDs"], "conflicting parent list for family `coast`"),
            (remapped, ["legacyGroups", "0", "familyID"], "conflicting family ID for legacy label `Legacy Coast`")
        ]
        try Schema26TestDocument.withDirectory { directory in
            let leftURL = directory.appendingPathComponent("left.json")
            let reopenedLeft = try reopen(left.configuration, at: leftURL)
            let leftBytes = try Data(contentsOf: leftURL)
            try variants.forEach { variant, field, reason in
                let rightURL = directory.appendingPathComponent("right.json")
                let reopenedRight = try reopen(variant, at: rightURL)
                let rightBytes = try Data(contentsOf: rightURL)
                try [[reopenedLeft, reopenedRight], [reopenedRight, reopenedLeft]].forEach { inputs in
                    XCTAssertThrowsError(try Hierarchy.reassembling(inputs)) { error in
                        XCTAssertEqual(error as? Hierarchy.ValidationError, .init(path: ["selections", "1"] + field, reason: reason))
                    }
                }
                XCTAssertEqual(try Data(contentsOf: leftURL), leftBytes)
                XCTAssertEqual(try Data(contentsOf: rightURL), rightBytes)
                XCTAssertEqual(reopenedLeft.configuration.entries, left.configuration.entries)
                XCTAssertEqual(reopenedRight.configuration.entries, variant.entries)
                XCTAssertEqual(reopenedLeft.family(id: "root")?.name, "Common name")
            }
        }
    }

    func testRenamedSingleVarietyAndUnassignedSelectionKeepAnExplicitHierarchy() throws {
        let configured = try configuration().withFamilyHierarchy(families: families, legacyGroups: groups)
        let hierarchy = try XCTUnwrap(configured.familyHierarchy)
        let south = try hierarchy.selectingVarieties(["south"])
        let renamed = try south.renamingFamily("coast", to: "New display name")
        let unassigned = try hierarchy.selectingVarieties(["unassigned"])
        try Schema26TestDocument.withDirectory { directory in
            let single = try reopen(renamed.configuration, at: directory.appendingPathComponent("single.json"))
            XCTAssertEqual(single.family(id: "coast")?.name, "New display name")
            XCTAssertEqual(single.family(id: "coast")?.parentIDs, ["west", "east"])
            XCTAssertEqual(single.directMembers(of: "coast")?.map(\.familyName), ["Legacy Coast"])
            XCTAssertEqual(single.members(of: "root")?.map(\.language.id), ["south"])
            XCTAssertEqual(south.family(id: "coast")?.name, "Coast")

            let empty = try reopen(unassigned.configuration, at: directory.appendingPathComponent("unassigned.json"))
            XCTAssertEqual(empty.families, [])
            XCTAssertEqual(empty.legacyGroups, [])
            XCTAssertEqual(empty.configuration.entries.map(\.familyName), [""])
            XCTAssertEqual(empty.configuration.languages.first?.relations.first?.targetLanguageID, "north")
            let reassembled = try Hierarchy.reassembling([empty])
            XCTAssertNotNil(reassembled.configuration.familyHierarchy)
            XCTAssertEqual(reassembled.configuration.entries, empty.configuration.entries)
        }
    }

    func testReopenedSplitsReassembleWithoutResupplyingMetadata() throws {
        let configured = try configuration().withFamilyHierarchy(families: families, legacyGroups: groups)
        let hierarchy = try XCTUnwrap(configured.familyHierarchy)
        let selections = try [["western", "south"], ["unassigned", "north"], ["islander"]].map {
            try hierarchy.selectingVarieties($0)
        }
        try Schema26TestDocument.withDirectory { directory in
            let reopened = try selections.enumerated().map { index, selected in
                try reopen(selected.configuration, at: directory.appendingPathComponent("split-\(index).json"))
            }
            XCTAssertEqual(reopened[0].families.map(\.id), ["coast", "east", "root", "west"])
            XCTAssertEqual(reopened[0].legacyGroups.map(\.familyName).sorted(), ["Legacy Coast", "Legacy West"])
            XCTAssertEqual(reopened[1].legacyGroups, [.init(familyName: "Legacy Coast", familyID: "coast")])
            XCTAssertEqual(reopened[2].families.map(\.id), ["island"])
            XCTAssertEqual(reopened[0].configuration.languages.first?.relations.first?.targetLanguageID, "north")
            XCTAssertEqual(reopened[1].configuration.languages.first?.relations.first?.targetLanguageID, "outside")

            let forward = try Hierarchy.reassembling(reopened)
            let reverse = try Hierarchy.reassembling(Array(reopened.reversed()))
            XCTAssertEqual(forward.configuration.entries, configured.entries)
            XCTAssertEqual(forward.families, reverse.families)
            XCTAssertEqual(forward.legacyGroups, reverse.legacyGroups)
            XCTAssertEqual(forward.members(of: "root")?.map(\.language.id), ["south", "western", "north"])
            XCTAssertEqual(reverse.members(of: "root")?.map(\.language.id), ["north", "south", "western"])
            XCTAssertEqual(forward.family(id: "coast")?.parentIDs, ["west", "east"])
            XCTAssertEqual(forward.ancestors(of: "coast")?.map(\.id), ["east", "root", "west"])
            XCTAssertEqual(forward.members(of: "island")?.map(\.language.id), ["islander"])
            XCTAssertNil(forward.family(id: "unused"))
            XCTAssertFalse(forward.legacyGroups.contains { $0.familyName == "Unused label" })

            let assembled = try reopen(forward.configuration, at: directory.appendingPathComponent("assembled.json"))
            let coast = try XCTUnwrap(assembled.directMembers(of: "coast"))
            XCTAssertEqual(coast.map(\.language.alias), ["Shared alias", "Shared alias"])
            XCTAssertEqual(coast.map { $0.description?.words?.entries.first?.id }, ["noun", "noun"])
            XCTAssertEqual(coast.map { $0.description?.words?.entries.first?.forms.first?.id }, ["shared-form", "shared-form"])
            XCTAssertEqual(coast.map { $0.description?.words?.entries.first?.senses.first?.gloss }, ["south sense", "north sense"])
            XCTAssertEqual(coast.map { $0.description?.words?.grammar.languageID }, ["south", "north"])
        }
    }
}

private extension SavedFamiliesTests {
    typealias Family = LanguageFamilyHierarchy.Family
    typealias Group = LanguageFamilyHierarchy.LegacyGroup
    typealias Hierarchy = LanguageFamilyHierarchy

    var families: [Family] {
        [
            .init(id: "west", name: "West", parentIDs: ["root"]),
            .init(id: "coast", name: "Coast", parentIDs: ["west", "east"]),
            .init(id: "root", name: "Common name"),
            .init(id: "unused", name: "Unused", parentIDs: ["west"]),
            .init(id: "island", name: "Common name"),
            .init(id: "east", name: "East", parentIDs: ["root"])
        ]
    }

    var groups: [Group] {
        [
            .init(familyName: "Legacy West", familyID: "west"),
            .init(familyName: "Legacy Coast", familyID: "coast"),
            .init(familyName: "Legacy Island", familyID: "island"),
            .init(familyName: "Unused label", familyID: "unused")
        ]
    }

    func configuration() throws -> LanguageConfiguration {
        try .init(entries: [
            describedEntry("south", relations: [.init(kind: .dialectOf, targetLanguageID: "north")]),
            plainEntry("western", label: "Legacy West"),
            describedEntry("north", relations: [.init(kind: .descendsFrom, targetLanguageID: "outside")]),
            plainEntry("unassigned", relations: [.init(kind: .dialectOf, targetLanguageID: "north")]),
            plainEntry("islander", label: "Legacy Island")
        ])
    }

    func describedEntry(_ id: String, relations: [LanguageRelation]) throws -> LanguageConfiguration.Entry {
        let entry = try plainEntry(id, label: "Legacy Coast", relations: relations)
        let grammar = try Grammar(languageID: id, categories: [:], morphemes: [])
        let word = WordEntry(id: "noun", senses: [.init(id: "shared", gloss: "\(id) sense")], forms: [.init(id: "shared-form")])
        let words = try WordStructure(grammar: grammar, entries: [word])
        let description = try LanguageDescription(language: entry.language, words: words)
        return try .init(language: entry.language, description: description, familyName: entry.familyName)
    }

    func plainEntry(_ id: String, label: String = "", relations: [LanguageRelation] = []) throws -> LanguageConfiguration.Entry {
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        var language = Language(id: id, name: id, phonology: phonology, relations: relations)
        language.alias = "Shared alias"
        return .init(language: language, familyName: label)
    }

    func reopen(
        _ configuration: LanguageConfiguration, at url: URL, file: StaticString = #filePath, line: UInt = #line
    ) throws -> Hierarchy {
        try configuration.save(to: url)
        let bytes = try Data(contentsOf: url)
        let document = try Schema26TestDocument.object(from: bytes)
        XCTAssertEqual(document["schemaVersion"] as? Int, 33, file: file, line: line)
        XCTAssertEqual(document["kind"] as? String, configuration.entries.count == 1 ? "language" : "languages", file: file, line: line)
        let reopened = try LanguageConfiguration.load(from: url)
        XCTAssertEqual(reopened.entries, configuration.entries, file: file, line: line)
        try reopened.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes, file: file, line: line)
        return try XCTUnwrap(reopened.familyHierarchy, file: file, line: line)
    }
}
