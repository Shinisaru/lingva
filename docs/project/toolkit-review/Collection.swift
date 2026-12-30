import Foundation
import LingvaKit

/// The input is the revised collection from IntegratedSavedUsage.swift.
/// Run in the empty output directory created by replay.sh.
@main
struct CollectionReplay {
    static func main() throws {
        let flat = try LanguageConfiguration.load(from: URL(fileURLWithPath: "usage.json"))
        let collection = try flat.withFamilyHierarchy(families: [
            .init(id: "east", name: "Eastern", parentIDs: ["root"]),
            .init(id: "english", name: "English examples", parentIDs: ["west", "east"]),
            .init(id: "root", name: "Common"),
            .init(id: "west", name: "Western", parentIDs: ["root"])
        ], legacyGroups: [.init(familyName: "English examples", familyID: "english")])
        let output = URL(fileURLWithPath: "english-varieties.json")
        try collection.save(to: output)
        let reopened = try LanguageConfiguration.load(from: output)
        precondition(reopened.entries == flat.entries)
        let hierarchy = require(reopened.familyHierarchy)
        let ids = ["en-us-i01", "en-gb-i01"]
        precondition(reopened.languages.map(\.id) == ids)
        precondition(reopened.languages.map(\.alias) == ["English", "English"])
        let exports = try ids.map { id in
            let part = try hierarchy.selectingVarieties([id])
            let url = URL(fileURLWithPath: id + ".json")
            try part.configuration.save(to: url)
            let restored = try LanguageConfiguration.load(from: url)
            let tree = require(restored.familyHierarchy)
            precondition(tree.family(id: "english")?.parentIDs == ["west", "east"])
            precondition(tree.members(of: "root")?.map(\.language.id) == [id])
            return tree
        }
        let edited = try exports[1].renamingFamily("root", to: "Another name")
        do {
            _ = try LanguageFamilyHierarchy.reassembling([exports[0], edited])
            preconditionFailure("Accepted a conflicting family name")
        } catch let error as LanguageFamilyHierarchy.ValidationError {
            precondition(error.path == ["selections", "1", "families", "2", "name"])
        }
        let combined = try LanguageFamilyHierarchy.reassembling(exports).configuration
        let destination = URL(fileURLWithPath: "reassembled.json")
        try combined.save(to: destination)
        let original = try Data(contentsOf: output)
        let revised = try Data(contentsOf: destination)
        precondition(original == revised)
        try inspect(combined.entries[0], expected: [.conflicts, .fits, .insufficientInformation])
        try inspect(combined.entries[1], expected: [.fits])
        print("PASS Reassembled both varieties with their own dictionary links, usage judgments and ancestry.")
    }
}

private extension CollectionReplay {
    static func inspect(_ entry: LanguageConfiguration.Entry, expected: [UsageCheck.Outcome]) throws {
        let description = require(entry.description)
        let clauses = require(description.clauses)
        let dictionary = try description.dictionaryWithUsageRestrictions(
            clauses.usageRestrictions, links: clauses.usageRestrictionLinks
        )
        let give = require(description.inspectDictionaryEntry("give"))
        precondition(give.languageID == entry.language.id)
        precondition(give == dictionary.inspectDictionaryEntry("give"))
        let outcomes = try description.clauseReadings.map { interpretation in
            let checks = try description.checkSavedUsage(in: interpretation, language: entry.language)
            return require(checks.first).check.outcome
        }
        precondition(outcomes == expected)
    }

    static func require<T>(_ value: T?) -> T {
        guard let value else { preconditionFailure("Missing evidence in the example") }
        return value
    }
}
