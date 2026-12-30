import Foundation
import LingvaKit

@main
struct SavedFamilies {
    private typealias Hierarchy = LanguageFamilyHierarchy

    static func main() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        let destination = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0) }
            ?? directory.appendingPathComponent("families.json")
        let configuration = try makeConfiguration()
        let reopened = try saveAndReopen(configuration, at: destination)
        try checkFullSave(reopened, original: configuration, savedAt: destination, in: directory)
        try checkSplits(reopened, in: directory)
    }

    private static func checkConflict(north: Hierarchy, south: Hierarchy, in directory: URL) throws {
        let renamed = try south.renamingFamily("root", to: "Revised common family")
        let reopened = try saveAndReopen(renamed.configuration, at: directory.appendingPathComponent("renamed.json"))
        precondition(reopened.family(id: "root")?.name == "Revised common family")
        precondition(reopened.members(of: "root") == south.members(of: "root"))
        do {
            _ = try Hierarchy.reassembling([north, reopened])
            preconditionFailure("Expected inconsistent definitions to conflict")
        } catch let error as Hierarchy.ValidationError {
            precondition(error.path == ["selections", "1", "families", "2", "name"])
            print("A conflicting family name identifies \(error.path.joined(separator: "/")).")
        }
        precondition(north.family(id: "root")?.name == "Common family")
        precondition(south.family(id: "root")?.name == "Common family")
        precondition(reopened.family(id: "root")?.name == "Revised common family")
    }

    private static func checkFullSave(
        _ hierarchy: Hierarchy, original: LanguageConfiguration, savedAt destination: URL, in directory: URL
    ) throws {
        let reopened = hierarchy.configuration
        precondition(reopened.entries == original.entries)
        precondition(hierarchy.families == original.familyHierarchy?.families)
        precondition(hierarchy.legacyGroups == original.familyHierarchy?.legacyGroups)
        precondition(hierarchy.family(id: "unused") != nil)
        precondition(hierarchy.legacyGroups.contains(.init(familyName: "Unused label", familyID: "unused")))
        precondition(hierarchy.members(of: "root")?.map(\.language.id) == ["north", "south"])
        precondition(hierarchy.directMembers(of: "west")?.map(\.language.id) == ["north"])
        precondition(hierarchy.directMembers(of: "coast")?.map(\.language.id) == ["south"])

        let siblings = reopened.entries.prefix(2)
        precondition(siblings.map(\.language.alias) == ["Coastal", "Coastal"])
        precondition(siblings.map { $0.description?.words?.entries.first?.id } == ["shared", "shared"])
        precondition(siblings.map { $0.description?.words?.entries.first?.senses.first?.gloss } == ["bay", "inlet"])
        precondition(reopened.entries.first(where: { $0.language.id == "unassigned" })?.familyName == "")

        let repeated = directory.appendingPathComponent("repeated.json")
        try reopened.save(to: repeated)
        let bytes = try Data(contentsOf: destination)
        let repeatedBytes = try Data(contentsOf: repeated)
        precondition(bytes == repeatedBytes)
        print("The full save retains unused associations and both varieties' separate records.")
    }

    private static func checkSplits(_ original: Hierarchy, in directory: URL) throws {
        let selections = try ["north", "south", "islander", "unassigned"].map { id in
            let selection = try original.selectingVarieties([id])
            return try saveAndReopen(selection.configuration, at: directory.appendingPathComponent("\(id).json"))
        }
        let north = selections[0]
        let south = selections[1]
        let island = selections[2]
        let unassigned = selections[3]
        precondition(south.families.map(\.id) == ["coast", "east", "root", "west"])
        precondition(south.family(id: "coast")?.parentIDs == ["west", "east"])
        precondition(south.ancestors(of: "coast")?.map(\.id) == ["east", "root", "west"])
        precondition(south.legacyGroups == [.init(familyName: "Southern label", familyID: "coast")])
        precondition(south.configuration.languages.map(\.id) == ["south"])
        precondition(south.configuration.languages.first?.relations.first?.targetLanguageID == "north")
        precondition(island.families.map(\.id) == ["island"])
        precondition(unassigned.configuration.languages.map(\.id) == ["unassigned"])
        precondition(unassigned.families.isEmpty && unassigned.legacyGroups.isEmpty)
        print("The reopened southern split keeps both parent paths, one shared ancestor and its relation to north.")

        let combined = try Hierarchy.reassembling(selections)
        let reopened = try saveAndReopen(combined.configuration, at: directory.appendingPathComponent("combined.json"))
        precondition(reopened.configuration.entries == original.configuration.entries)
        precondition(reopened.families.map(\.id) == ["coast", "east", "island", "root", "west"])
        precondition(reopened.members(of: "root")?.map(\.language.id) == ["north", "south"])
        precondition(reopened.legacyGroups.count == 3)
        print("Reassembly keeps the families carried by the reopened splits.")

        try checkConflict(north: north, south: south, in: directory)
    }

    private static func lexicalEntry(
        _ language: Language, familyName: String, gloss: String
    ) throws -> LanguageConfiguration.Entry {
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "shared", senses: [.init(id: "sense", gloss: gloss)], forms: [])
        ])
        let description = try LanguageDescription(language: language, words: words)
        return try .init(language: language, description: description, familyName: familyName)
    }

    private static func makeConfiguration() throws -> LanguageConfiguration {
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "a", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        var north = Language(id: "north", name: "Northern Coastal", phonology: phonology)
        var south = Language(id: "south", name: "Southern Coastal", phonology: phonology,
                             relations: [.init(kind: .dialectOf, targetLanguageID: "north")])
        north.alias = "Coastal"
        south.alias = "Coastal"
        let island = Language(id: "islander", name: "Islander", phonology: phonology)
        let unassigned = Language(id: "unassigned", name: "Unassigned", phonology: phonology)
        let flat = try LanguageConfiguration(entries: [
            lexicalEntry(north, familyName: "Northern label", gloss: "bay"),
            lexicalEntry(south, familyName: "Southern label", gloss: "inlet"),
            .init(language: island, familyName: "Island label"),
            .init(language: unassigned)
        ])
        return try flat.withFamilyHierarchy(families: [
            .init(id: "root", name: "Common family"),
            .init(id: "east", name: "Eastern group", parentIDs: ["root"]),
            .init(id: "west", name: "Western group", parentIDs: ["root"]),
            .init(id: "coast", name: "Coastal group", parentIDs: ["west", "east"]),
            .init(id: "island", name: "Independent group"),
            .init(id: "unused", name: "Unused group")
        ], legacyGroups: [
            .init(familyName: "Northern label", familyID: "west"),
            .init(familyName: "Southern label", familyID: "coast"),
            .init(familyName: "Island label", familyID: "island"),
            .init(familyName: "Unused label", familyID: "unused")
        ])
    }

    private static func saveAndReopen(_ configuration: LanguageConfiguration, at url: URL) throws -> Hierarchy {
        try configuration.save(to: url)
        let reopened = try LanguageConfiguration.load(from: url)
        guard let hierarchy = reopened.familyHierarchy else {
            preconditionFailure("Expected saved family metadata")
        }
        return hierarchy
    }
}
