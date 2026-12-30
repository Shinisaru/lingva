import Foundation
import LingvaKit
import XCTest

final class LanguageFamilySplitTests: XCTestCase {
    func testCombiningOverlapsThatCouldCloseACycleRejectsTheConflictingParentList() throws {
        let left = try hierarchy(entries: [entry("left", label: "Left")], families: [
            .init(id: "a", name: "A"), .init(id: "b", name: "B", parentIDs: ["a"])
        ], groups: [.init(familyName: "Left", familyID: "b")])
        let right = try hierarchy(entries: [entry("right", label: "Right")], families: [
            .init(id: "a", name: "A", parentIDs: ["b"]), .init(id: "b", name: "B")
        ], groups: [.init(familyName: "Right", familyID: "a")])
        assertInvalid(["selections", "1", "families", "0", "parentIDs"], "conflicting parent list for family `a`") {
            try Hierarchy.reassembling([left, right])
        }
        XCTAssertEqual(left.ancestors(of: "b")?.map(\.id), ["a"])
        XCTAssertEqual(right.ancestors(of: "a")?.map(\.id), ["b"])
    }

    func testConflictingFamilyNamesAndOrderedParentListsAreRejectedWithoutChangingInputs() throws {
        let source = try diamond()
        let left = try source.selectingVarieties(["south"])
        let right = try source.selectingVarieties(["north"])
        let renamed = try right.renamingFamily("root", to: "Another name")
        let parentsReversed = right.families.map { family in
            family.id == "coast"
                ? Hierarchy.Family(id: family.id, name: family.name, parentIDs: Array(family.parentIDs.reversed())) : family
        }
        let reordered = try Hierarchy(configuration: right.configuration, families: parentsReversed, legacyGroups: right.legacyGroups)
        let rows: [(Hierarchy, [String], String)] = [
            (renamed, ["2", "name"], "conflicting name for family `root`"),
            (reordered, ["0", "parentIDs"], "conflicting parent list for family `coast`")
        ]
        rows.forEach { altered, field, reason in
            [[left, altered], [altered, left]].forEach { inputs in
                let originals = inputs.map { ($0.configuration.entries, $0.families, $0.legacyGroups) }
                assertInvalid(["selections", "1", "families"] + field, reason) {
                    try Hierarchy.reassembling(inputs)
                }
                zip(inputs, originals).forEach { input, original in
                    XCTAssertEqual(input.configuration.entries, original.0)
                    XCTAssertEqual(input.families, original.1)
                    XCTAssertEqual(input.legacyGroups, original.2)
                }
            }
        }
        XCTAssertEqual(left.family(id: "root")?.name, "Shared name")
        XCTAssertEqual(renamed.family(id: "root")?.name, "Another name")
        XCTAssertEqual(left.family(id: "coast")?.parentIDs, ["west", "east"])
        XCTAssertEqual(reordered.family(id: "coast")?.parentIDs, ["east", "west"])
    }

    func testConflictingLabelAssociationsAreRejectedInEitherOrder() throws {
        let families: [Hierarchy.Family] = [.init(id: "alpha", name: "Same"), .init(id: "beta", name: "Same")]
        let left = try hierarchy(entries: [entry("left", label: "Legacy")], families: families,
                                 groups: [.init(familyName: "Legacy", familyID: "alpha")]).selectingVarieties(["left"])
        let right = try hierarchy(entries: [entry("right", label: "Legacy")], families: families,
                                  groups: [.init(familyName: "Legacy", familyID: "beta")]).selectingVarieties(["right"])
        [[left, right], [right, left]].forEach { inputs in
            assertInvalid(["selections", "1", "legacyGroups", "0", "familyID"], "conflicting family ID for legacy label `Legacy`") {
                try Hierarchy.reassembling(inputs)
            }
        }
        XCTAssertEqual(left.directMembers(of: "alpha")?.map(\.language.id), ["left"])
        XCTAssertEqual(right.directMembers(of: "beta")?.map(\.language.id), ["right"])
    }

    func testDeepMultiSourceSplitAndReassemblyRetainEverySharedAncestorOnce() throws {
        let count = 30_000
        let families = (0..<count).map { offset in
            Hierarchy.Family(id: String(offset), name: "Family \(offset)",
                             parentIDs: offset + 1 == count ? [] : [String(offset + 1)])
        } + [
            .init(id: "leaf-a", name: "Leaf A", parentIDs: ["0"]),
            .init(id: "leaf-b", name: "Leaf B", parentIDs: ["0"]), .init(id: "unused", name: "Unused")
        ]
        let source = try hierarchy(entries: [entry("v-a", label: "A"), entry("v-b", label: "B")], families: families,
                                   groups: [.init(familyName: "A", familyID: "leaf-a"), .init(familyName: "B", familyID: "leaf-b")])
        let selection = try source.selectingVarieties(["v-b", "v-a"])
        let left = try selection.selectingVarieties(["v-a"])
        let right = try selection.selectingVarieties(["v-b"])
        let reassembled = try Hierarchy.reassembling([left, right])
        XCTAssertEqual(left.families.count, count + 1)
        XCTAssertEqual(selection.families.count, count + 2)
        XCTAssertEqual(selection.ancestors(of: "leaf-b")?.count, count)
        XCTAssertEqual(selection.members(of: String(count - 1))?.map(\.language.id), ["v-a", "v-b"])
        XCTAssertEqual(reassembled.families, selection.families)
        XCTAssertEqual(reassembled.configuration.entries, selection.configuration.entries)
        XCTAssertNil(reassembled.family(id: "unused"))
        XCTAssertNotNil(source.family(id: "unused"))
    }

    func testReassemblyCoalescesSharedGraphAndMappingsInBothOrders() throws {
        let source = try diamond()
        let first = try source.selectingVarieties(["western", "south"])
        let second = try source.selectingVarieties(["unassigned", "north"])
        let ordered = try Hierarchy.reassembling([first, second])
        let reversed = try Hierarchy.reassembling([second, first])
        XCTAssertEqual(ordered.configuration.entries.map(\.language.id), ["south", "western", "north", "unassigned"])
        XCTAssertEqual(reversed.configuration.entries.map(\.language.id), ["north", "unassigned", "south", "western"])
        XCTAssertEqual(ordered.families, reversed.families)
        XCTAssertEqual(ordered.legacyGroups, reversed.legacyGroups)
        XCTAssertEqual(ordered.legacyGroups.map(\.familyName), ["Legacy Coast", "Legacy West"])
        XCTAssertEqual(ordered.family(id: "coast")?.parentIDs, ["west", "east"])
        XCTAssertEqual(ordered.directMembers(of: "coast")?.map(\.language.id), ["south", "north"])
        XCTAssertEqual(reversed.directMembers(of: "coast")?.map(\.language.id), ["north", "south"])
        XCTAssertEqual(ordered.members(of: "root")?.map(\.language.id), ["south", "western", "north"])
        XCTAssertEqual(reversed.members(of: "root")?.map(\.language.id), ["north", "south", "western"])
        XCTAssertNil(ordered.members(of: "island"))
        XCTAssertNil(ordered.family(id: "unused"))
        XCTAssertNotNil(source.family(id: "unused"))
        XCTAssertTrue(source.legacyGroups.contains(.init(familyName: "Unused Label", familyID: "west")))
    }

    func testReassembledFlatFileMatchesOriginalBytesAndKeepsLocalDescriptionsAndRelations() throws {
        let south = try describedEntry(id: "south", acceptedNumber: "sg", relations: [.init(kind: .dialectOf, targetLanguageID: "north")])
        let north = try describedEntry(id: "north", acceptedNumber: "pl", relations: [.init(kind: .descendsFrom, targetLanguageID: "external")])
        let source = try hierarchy(entries: [south, north], families: [
            .init(id: "root", name: "Common"), .init(id: "coast", name: "Coast", parentIDs: ["root"])
        ], groups: [.init(familyName: "Legacy Coast", familyID: "coast")])
        try withDirectory { directory in
            let original = directory.appendingPathComponent("original.json")
            let destination = directory.appendingPathComponent("reassembled.json")
            try source.configuration.save(to: original)
            let reopened = try LanguageConfiguration.load(from: original)
            let hierarchy = try Hierarchy(configuration: reopened, families: source.families, legacyGroups: source.legacyGroups)
            let first = try hierarchy.selectingVarieties(["south"])
            let second = try hierarchy.selectingVarieties(["north"])
            XCTAssertEqual(first.configuration.entries, [south])
            XCTAssertEqual(second.configuration.entries, [north])
            XCTAssertEqual(first.configuration.languages.first?.relations.first?.targetLanguageID, "north")
            XCTAssertEqual(second.configuration.languages.first?.relations.first?.targetLanguageID, "external")

            let assembled = try Hierarchy.reassembling([first, second])
            try assembled.configuration.save(to: destination)
            XCTAssertEqual(try Data(contentsOf: destination), try Data(contentsOf: original))
            XCTAssertEqual(try LanguageConfiguration.load(from: destination).entries, [south, north])
            XCTAssertEqual(assembled.configuration.languages.map(\.alias), ["Shared alias", "Shared alias"])
            let local = try [first, second].map { split in
                let entry = try XCTUnwrap(split.directMembers(of: "coast")?.first)
                let description = try XCTUnwrap(entry.description)
                let words = try XCTUnwrap(description.words)
                let reading = try XCTUnwrap(description.readings.first)
                let rule = try XCTUnwrap(words.featureRules["number-rule"])
                XCTAssertEqual(words.grammar.languageID, entry.language.id)
                XCTAssertEqual(words.entries.first?.senses.first?.gloss, "\(entry.language.id) sense")
                XCTAssertEqual(words.entries.first?.forms.map(\.id), ["shared-form", "\(entry.language.id)-only"])
                return (words, reading, rule)
            }
            XCTAssertEqual(try local.map { try $0.0.checkFeatures($0.2, on: "token", in: $0.1).outcome }, [.conflicts, .fits])
            XCTAssertThrowsError(try local[1].0.checkFeatures(local[1].2, on: "token", in: local[0].1)) { error in
                XCTAssertEqual((error as? Grammar.ValidationError)?.path, ["languageID"])
            }
        }
    }

    func testSelectingDiamondRetainsEveryAncestorPathAndSourceEntryOrder() throws {
        let source = try diamond()
        let selected = try source.selectingVarieties(["north", "south"])
        XCTAssertEqual(selected.configuration.entries, [source.configuration.entries[0], source.configuration.entries[2]])
        XCTAssertEqual(selected.families.map(\.id), ["coast", "east", "root", "west"])
        XCTAssertEqual(selected.family(id: "coast")?.parentIDs, ["west", "east"])
        XCTAssertEqual(selected.ancestors(of: "coast")?.map(\.id), ["east", "root", "west"])
        XCTAssertEqual(selected.legacyGroups, [.init(familyName: "Legacy Coast", familyID: "coast")])
        XCTAssertEqual(selected.directMembers(of: "west"), [])
        XCTAssertEqual(selected.members(of: "west"), selected.configuration.entries)
        XCTAssertEqual(selected.members(of: "east"), selected.configuration.entries)
        XCTAssertEqual(selected.members(of: "root"), selected.configuration.entries)
        XCTAssertEqual(source.families.map(\.id), ["coast", "east", "island", "root", "unused", "west"])
        XCTAssertEqual(source.legacyGroups.count, 5)
    }

    func testSelectionErrorsAndDuplicateReassemblyKeepTheirIndexedDiagnostics() throws {
        let source = try diamond()
        assertInvalid(["languageIDs", "1"], "unknown variety `missing`") {
            try source.selectingVarieties(["south", "missing"])
        }
        assertInvalid(["languageIDs", "1"], "duplicate selected variety `south`") {
            try source.selectingVarieties(["south", "south"])
        }
        XCTAssertThrowsError(try source.selectingVarieties([])) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .emptyConfiguration)
        }
        XCTAssertThrowsError(try Hierarchy.reassembling([])) { error in
            XCTAssertEqual(error as? LanguageConfigurationError, .emptyConfiguration)
        }

        let first = try source.selectingVarieties(["south", "western"])
        let second = try source.selectingVarieties(["south"])
        XCTAssertThrowsError(try Hierarchy.reassembling([first, second])) { error in
            XCTAssertEqual(error as? LanguageConfigurationError,
                           .invalidField(languageID: "south", path: ["data", "2", "id"], reason: "duplicate language with id `south`"))
        }
        XCTAssertEqual(first.configuration.entries.map(\.language.id), ["south", "western"])
        XCTAssertEqual(second.configuration.entries.map(\.language.id), ["south"])
    }

    func testUnassignedVarietyRetainsItsEntryWithoutRetainingAnyFamily() throws {
        let source = try diamond()
        let split = try source.selectingVarieties(["unassigned"])
        let entry = try XCTUnwrap(split.configuration.entries.first)
        XCTAssertEqual(entry.familyName, "")
        XCTAssertEqual(entry.language.alias, "Shared alias")
        XCTAssertEqual(entry.language.relations, [.init(kind: .dialectOf, targetLanguageID: "north")])
        XCTAssertEqual(split.configuration.languages.map(\.id), ["unassigned"])
        XCTAssertEqual(split.families, [])
        XCTAssertEqual(split.legacyGroups, [])
        XCTAssertEqual(split.configuration.families, [])
        let assembled = try Hierarchy.reassembling([split])
        XCTAssertEqual(assembled.configuration.entries, [entry])
        XCTAssertEqual(assembled.families, [])
        XCTAssertEqual(assembled.legacyGroups, [])
    }
}

private extension LanguageFamilySplitTests {
    typealias Hierarchy = LanguageFamilyHierarchy

    func assertInvalid<Value>(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Value
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual(error as? Hierarchy.ValidationError, .init(path: path, reason: reason), file: file, line: line)
        }
    }

    func describedEntry(id: String, acceptedNumber: String, relations: [LanguageRelation]) throws -> LanguageConfiguration.Entry {
        let grammar = try Grammar(languageID: id, categories: ["number": ["sg", "pl"]], morphemes: [.init(id: "stem")])
        let common = WordForm(id: "shared-form", features: ["number": .init(value: .specified("pl"))])
        let vocabulary = WordEntry(id: "noun", senses: [.init(id: "common", gloss: "\(id) sense")],
                                   forms: [common, .init(id: "\(id)-only")])
        let rule = WordStructure.FeatureRule(id: "number-rule", require: "number", allowedValues: [acceptedNumber])
        let words = try WordStructure.withFeatureRules(grammar: grammar, entries: [vocabulary], featureRules: [rule])
        let form = try PhonologicalForm(id: "spoken", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
        var language = try Language(id: id, name: id, phonologicalForms: [form.id: form], phonology: phonology(), relations: relations)
        language.alias = "Shared alias"
        let speech = try PhonologicalPhrase(id: "phrase", forms: [form.id], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "reading", languageID: id, phrase: speech, words: [
            .withLexicalReference(id: "token", reference: .init(entryID: "noun", formID: common.id, senseID: "common"))
        ], morphemes: [
            .init(id: "stem-token", morphemeID: "stem", grammaticalWordID: "token", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        let description = try LanguageDescription(language: language, words: words, readings: [reading])
        return try .init(language: language, description: description, familyName: "Legacy Coast")
    }

    func diamond() throws -> Hierarchy {
        try hierarchy(entries: [
            entry("south", label: "Legacy Coast", relations: [.init(kind: .dialectOf, targetLanguageID: "north")]),
            entry("western", label: "Legacy West"), entry("north", label: "Legacy Coast"),
            entry("unassigned", relations: [.init(kind: .dialectOf, targetLanguageID: "north")]),
            entry("islander", label: "Legacy Island")
        ], families: [
            .init(id: "root", name: "Shared name"), .init(id: "west", name: "West", parentIDs: ["root"]),
            .init(id: "coast", name: "Coast", parentIDs: ["west", "east"]),
            .init(id: "island", name: "Shared name"), .init(id: "east", name: "East", parentIDs: ["root"]),
            .init(id: "unused", name: "Unused descendant", parentIDs: ["west"])
        ], groups: [
            .init(familyName: "Legacy West", familyID: "west"), .init(familyName: "Legacy Coast", familyID: "coast"),
            .init(familyName: "Legacy Island", familyID: "island"), .init(familyName: "Unused Label", familyID: "west"),
            .init(familyName: "Discarded Label", familyID: "unused")
        ])
    }

    func entry(_ id: String, label: String = "", relations: [LanguageRelation] = []) throws -> LanguageConfiguration.Entry {
        var language = try Language(id: id, name: id, phonology: phonology(), relations: relations)
        language.alias = "Shared alias"
        return .init(language: language, familyName: label)
    }

    func hierarchy(
        entries: [LanguageConfiguration.Entry], families: [Hierarchy.Family], groups: [Hierarchy.LegacyGroup]
    ) throws -> Hierarchy {
        try .init(configuration: LanguageConfiguration(entries: entries), families: families, legacyGroups: groups)
    }

    func phonology() throws -> Phonology {
        try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
    }

    func withDirectory(_ body: (URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory)
    }
}
