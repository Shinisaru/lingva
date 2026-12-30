import LingvaKit

@main
struct FamilyHierarchyExample {
    static func main() throws {
        let configuration = try makeConfiguration()
        let hierarchy = try LanguageFamilyHierarchy(configuration: configuration, families: [
            .init(id: "root", name: "Common family"),
            .init(id: "east", name: "Eastern group", parentIDs: ["root"]),
            .init(id: "west", name: "Western group", parentIDs: ["root"]),
            .init(id: "coast", name: "Coastal group", parentIDs: ["west", "east"]),
            .init(id: "island", name: "Independent group")
        ], legacyGroups: [
            .init(familyName: "Legacy Coast", familyID: "coast"),
            .init(familyName: "Legacy West", familyID: "west"),
            .init(familyName: "Legacy Island", familyID: "island")
        ])
        guard let coast = hierarchy.family(id: "coast"),
              let ancestors = hierarchy.ancestors(of: coast.id),
              let direct = hierarchy.directMembers(of: coast.id),
              let rootMembers = hierarchy.members(of: "root") else {
            preconditionFailure("Expected the authored families")
        }
        precondition(coast.parentIDs == ["west", "east"])
        precondition(ancestors.map(\.id) == ["east", "root", "west"])
        precondition(direct.map(\.language.id) == ["north", "south"])
        precondition(rootMembers.map(\.language.id) == ["north", "western", "south"])
        print("\(coast.name) has two direct parents, \(coast.parentIDs.joined(separator: " and ")).")
        print("Reachable ancestors are \(ancestors.map(\.id).joined(separator: ", ")).")
        print("Direct coastal members are \(direct.map(\.language.id).joined(separator: ", ")).")
        print("Common family members are \(rootMembers.map(\.language.id).joined(separator: ", ")).")

        let renamed = try hierarchy.renamingFamily("coast", to: "Coastal family")
        precondition(renamed.family(id: "coast")?.name == "Coastal family")
        precondition(renamed.directMembers(of: "coast") == direct)
        precondition(renamed.members(of: "root") == rootMembers)
        precondition(configuration.entries.first?.familyName == "Legacy Coast")
        precondition(direct.last?.language.relations == [.init(kind: .dialectOf, targetLanguageID: "north")])
        precondition(hierarchy.members(of: "island")?.map(\.language.id) == ["islander"])
        print("Renaming coast to Coastal family preserves its ID, membership and typed variety relations.")
    }

    private static func makeConfiguration() throws -> LanguageConfiguration {
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowel = Phoneme(id: "a", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                            quantity: .unmarked)
        let phonology = try Phonology(phonemes: [vowel.id: vowel])
        let north = Language(id: "north", name: "Northern Coastal", phonology: phonology)
        let south = Language(id: "south", name: "Southern Coastal", phonology: phonology,
                             relations: [.init(kind: .dialectOf, targetLanguageID: "north")])
        let western = Language(id: "western", name: "Western", phonology: phonology)
        let island = Language(id: "islander", name: "Islander", phonology: phonology,
                              relations: [.init(kind: .descendsFrom, targetLanguageID: "south")])
        return try LanguageConfiguration(entries: [
            .init(language: north, familyName: "Legacy Coast"), .init(language: western, familyName: "Legacy West"),
            .init(language: south, familyName: "Legacy Coast"), .init(language: island, familyName: "Legacy Island")
        ])
    }
}
