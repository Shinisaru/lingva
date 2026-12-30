import Foundation
import LingvaKit

@main
struct FamilySplitsExample {
    static func main() throws {
        let source = try makeHierarchy()
        let north = try source.selectingVarieties(["north"])
        let south = try source.selectingVarieties(["south"])
        let island = try source.selectingVarieties(["islander"])
        let unassigned = try source.selectingVarieties(["unassigned"])

        precondition(south.families.map(\.id) == ["coast", "east", "root", "west"])
        precondition(south.family(id: "coast")?.parentIDs == ["west", "east"])
        precondition(south.directMembers(of: "coast")?.map(\.language.id) == ["south"])
        precondition(south.members(of: "root")?.map(\.language.id) == ["south"])
        precondition(south.configuration.languages.first?.relations.first?.targetLanguageID == "north")
        precondition(unassigned.families.isEmpty && unassigned.legacyGroups.isEmpty)
        print("The southern slice keeps both parent paths, one shared ancestor and its relation to north.")

        let partial = try LanguageFamilyHierarchy.reassembling([south, north, unassigned])
        precondition(partial.configuration.languages.map(\.id) == ["south", "north", "unassigned"])
        precondition(partial.family(id: "island") == nil && partial.family(id: "unused") == nil)
        print("Reassembly can keep just the chosen varieties and their families.")

        let assembled = try LanguageFamilyHierarchy.reassembling([north, south, unassigned, island])
        precondition(assembled.configuration.entries == source.configuration.entries)
        precondition(assembled.family(id: "unused") == nil)
        try compareFlatFiles(source.configuration, assembled.configuration)
        print("Reassembling in original entry order reproduces the saved flat bytes.")

        let changed = try south.renamingFamily("root", to: "Another common family name")
        do {
            _ = try LanguageFamilyHierarchy.reassembling([north, changed])
            preconditionFailure("Expected inconsistent definitions to conflict")
        } catch let error as LanguageFamilyHierarchy.ValidationError {
            precondition(error.path == ["selections", "1", "families", "2", "name"])
            print("A shared family name conflict identifies \(error.path.joined(separator: "/")).")
        }
        precondition(source.family(id: "root")?.name == "Common family")
        precondition(changed.family(id: "root")?.name == "Another common family name")
    }

    private static func compareFlatFiles(_ original: LanguageConfiguration, _ assembled: LanguageConfiguration) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        let originalURL = directory.appendingPathComponent("original.json")
        let assembledURL = directory.appendingPathComponent("assembled.json")
        try original.save(to: originalURL)
        try assembled.save(to: assembledURL)
        let originalBytes = try Data(contentsOf: originalURL)
        let assembledBytes = try Data(contentsOf: assembledURL)
        precondition(originalBytes == assembledBytes)
        let reopened = try LanguageConfiguration.load(from: assembledURL)
        precondition(reopened.entries == original.entries)
        precondition(reopened.families.map(\.id) == ["Legacy Coast", "Legacy Island"])
    }

    private static func makeHierarchy() throws -> LanguageFamilyHierarchy {
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "a", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        var north = Language(id: "north", name: "Northern Coastal", phonology: phonology)
        var south = Language(id: "south", name: "Southern Coastal", phonology: phonology,
                             relations: [.init(kind: .dialectOf, targetLanguageID: "north")])
        north.alias = "Coastal"
        south.alias = "Coastal"
        let unassigned = Language(id: "unassigned", name: "Unassigned", phonology: phonology)
        let island = Language(id: "islander", name: "Islander", phonology: phonology)
        let configuration = try LanguageConfiguration(entries: [
            .init(language: north, familyName: "Legacy Coast"), .init(language: south, familyName: "Legacy Coast"),
            .init(language: unassigned), .init(language: island, familyName: "Legacy Island")
        ])
        return try LanguageFamilyHierarchy(configuration: configuration, families: [
            .init(id: "root", name: "Common family"), .init(id: "east", name: "Eastern group", parentIDs: ["root"]),
            .init(id: "west", name: "Western group", parentIDs: ["root"]),
            .init(id: "coast", name: "Coastal group", parentIDs: ["west", "east"]),
            .init(id: "island", name: "Independent group"), .init(id: "unused", name: "Unused")
        ], legacyGroups: [
            .init(familyName: "Legacy Coast", familyID: "coast"),
            .init(familyName: "Legacy Island", familyID: "island"),
            .init(familyName: "Unused label", familyID: "unused")
        ])
    }
}
