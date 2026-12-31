import Foundation
import LingvaKit

@main
struct K02Baseline {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else {
            throw Failure(message: "Usage: K02Baseline <output-directory>")
        }
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent("schema33.json")
        let original = try makeConfiguration()
        try original.save(to: destination)
        let initialBytes = try Data(contentsOf: destination)
        let saved = try LanguageConfiguration.load(from: destination)
        try checkRoundTrip(saved, against: original, bytes: initialBytes, in: directory)

        let north = try checkEntry(saved.entries[0], baseID: "weave", agentGloss: "a person who weaves")
        let south = try checkEntry(saved.entries[1], baseID: "dye", agentGloss: "a person who dyes")
        try check(north.entries.contains { $0.id == "north-only" }, "North's local-only base candidate is absent")
        try check(!south.entries.contains { $0.id == "north-only" }, "North's local-only entry leaked into South")
        print("North records weave → agent → guild. South records dye → agent → guild.")
        print("GUILD and HATBOX each have local singular and plural forms with unrecorded internal analysis.")

        try checkRejections(south, bytes: initialBytes, in: directory)
        try check(Data(contentsOf: destination) == initialBytes, "The good snapshot changed after negative replays")
        try check(LanguageConfiguration.load(from: destination).entries == saved.entries, "The good snapshot no longer reopens")
        print("Schema 33 reopens with the same bytes and local evidence.")
    }
}

private extension K02Baseline {
    struct Failure: Error {
        let message: String
    }

    struct Rejection {
        let field: String
        let index: Int
        let label: String
        let links: [Link]
        let reason: String
    }

    typealias Link = WordStructure.Derivation

    static func check(_ condition: Bool, _ message: String) throws {
        if !condition { throw Failure(message: message) }
    }

    static func checkEntry(
        _ entry: LanguageConfiguration.Entry, baseID: String, agentGloss: String
    ) throws -> WordStructure {
        guard let description = entry.description, let words = description.words,
            let agent = description.inspectDictionaryEntry("agent"),
            let guild = description.inspectDictionaryEntry("guild"),
            let hatbox = description.inspectDictionaryEntry("hatbox"),
            let hat = description.inspectDictionaryEntry("hat"),
            let box = description.inspectDictionaryEntry("box")
        else { throw Failure(message: "The saved dictionary is incomplete") }

        try check(agent.languageID == entry.language.id && agent.entry.senses.map(\.gloss) == [agentGloss],
                  "Dictionary evidence resolved to a different variety or sense")
        try check(words.derivations == [
            .init(baseEntryID: baseID, derivedEntryID: "agent"), .init(baseEntryID: "agent", derivedEntryID: "guild")
        ], "The direct links did not retain their authored endpoints and documented lookup order")
        try check(words.directBase(of: "guild") == agent.entry, "GUILD must resolve to its direct AGENT base")
        try check(words.directBase(of: "agent")?.id == baseID, "AGENT must resolve to its own variety's verb")
        try check(words.directDerivatives(of: baseID) == [agent.entry], "Only a direct AGENT link should be returned")
        try check(words.directDerivatives(of: "agent") == [guild.entry], "AGENT must have GUILD as its direct derivative")
        try check(guild.directBase == agent.entry && agent.directBase?.id == baseID && agent.directDerivatives == [guild.entry],
                  "Dictionary inspection disagrees with derivation lookup")

        try check(hatbox.entry.senses.map(\.gloss) == ["a box intended to hold hats"], "The stored lexical sense changed")
        try check(words.directBase(of: "hatbox") == nil && hatbox.directBase == nil, "HATBOX has no authored direct base")
        try check(hat.directDerivatives.isEmpty && box.directDerivatives.isEmpty, "HAT and BOX have no authored dependents")
        try check(hatbox.expressions.isEmpty, "The stored lexical result has no expression analysis")
        try checkForms(guild.entry, in: description)
        try checkForms(hatbox.entry, in: description)
        try check(agent.entry.formState(for: ["number": "plural"]) == .unrecorded, "GUILD's paradigm leaked into its base")
        return words
    }

    static func checkForms(_ entry: WordEntry, in description: LanguageDescription) throws {
        try ["singular", "plural"].forEach { number in
            let spokenID = "\(entry.id)-\(number)"
            let matches = description.lookupDictionarySpeech([spokenID]).forms
            guard let match = matches.first, matches.count == 1 else {
                throw Failure(message: "Missing unique whole spoken form for \(spokenID)")
            }
            try check(entry.formState(for: ["number": number]) == .knownForms([number]), "The recorded cell changed")
            try check(match.entryID == entry.id && match.form.id == number
                        && match.candidateCells?.map(\.id) == [number],
                      "The complete form or its local number cell changed")
            try check(match.form.morphemes == nil && match.form.order == nil,
                      "Unrecorded internal form membership or order became explicit")
        }
    }

    static func checkRejections(_ words: WordStructure, bytes: Data, in directory: URL) throws {
        let existing = words.derivations
        let hat = Link(baseEntryID: "hat", derivedEntryID: "hatbox")
        let box = Link(baseEntryID: "box", derivedEntryID: "hatbox")
        let cases: [Rejection] = [
            .init(field: "baseEntryID", index: 1, label: "foreign base",
                  links: [existing[0], .init(baseEntryID: "north-only", derivedEntryID: "guild")],
                  reason: "unknown base entry `north-only`"),
            .init(field: "derivedEntryID", index: 2, label: "duplicate link", links: existing + [existing[0]],
                  reason: "duplicate derivation link"),
            .init(field: "baseEntryID", index: 2, label: "second base",
                  links: existing + [.init(baseEntryID: "weave", derivedEntryID: "agent")],
                  reason: "the derived entry already has a direct base"),
            .init(field: "baseEntryID", index: 2, label: "cycle",
                  links: existing + [.init(baseEntryID: "guild", derivedEntryID: "dye")],
                  reason: "the derivation link closes a cycle"),
            .init(field: "baseEntryID", index: 3, label: "box then hat",
                  links: existing + [box, hat], reason: "the derived entry already has a direct base"),
            .init(field: "baseEntryID", index: 3, label: "hat then box",
                  links: existing + [hat, box], reason: "the derived entry already has a direct base")
        ]
        let destination = directory.appendingPathComponent("rejected.json")
        try cases.forEach { test in
            let derivationPath = ["derivations", String(test.index), test.field]
            do {
                _ = try words.replacingDerivations(test.links)
                throw Failure(message: "Accepted invalid derivation links for \(test.label)")
            } catch let error as Grammar.ValidationError {
                try check(error.path == derivationPath && error.reason == test.reason, "Unexpected direct diagnostic for \(test.label)")
            }
            try damagedFile(bytes, replacingSouthDerivations: test.links).write(to: destination)
            do {
                _ = try LanguageConfiguration.load(from: destination)
                throw Failure(message: "Loaded invalid derivation links for \(test.label)")
            } catch LanguageConfigurationError.invalidField(let owner, let path, let reason) {
                try check(owner == "k02-south" && path == ["data", "1", "description", "words"] + derivationPath && reason == test.reason,
                          "Unexpected saved diagnostic for \(test.label)")
                print("\(test.label) rejected in k02-south at \(path.joined(separator: "/")).")
            }
        }
        try check(words.derivations == existing && words.directBase(of: "hatbox") == nil,
                  "A rejected derivation changed the original structure")
    }

    static func checkRoundTrip(
        _ saved: LanguageConfiguration, against original: LanguageConfiguration, bytes: Data, in directory: URL
    ) throws {
        guard let object = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
            let hierarchy = saved.familyHierarchy
        else { throw Failure(message: "Expected a versioned configuration with family ancestry") }
        try check(object["schemaVersion"] as? Int == 33, "Expected schema 33")
        try check(saved.entries == original.entries && saved.languages.map(\.id) == ["k02-north", "k02-south"],
                  "The loaded varieties or entries changed")
        try check(hierarchy.families == original.familyHierarchy?.families
                    && hierarchy.legacyGroups == original.familyHierarchy?.legacyGroups,
                  "The saved ancestry and label associations changed")
        try check(hierarchy.members(of: "family")?.map(\.language.id) == ["k02-north", "k02-south"]
                    && hierarchy.directMembers(of: "north-group")?.map(\.language.id) == ["k02-north"]
                    && hierarchy.directMembers(of: "south-group")?.map(\.language.id) == ["k02-south"],
                  "The saved local and ancestor membership changed")
        let resaved = directory.appendingPathComponent("resaved.json")
        try saved.save(to: resaved)
        try check(Data(contentsOf: resaved) == bytes, "Loading and resaving changed schema 33 bytes")
    }

    static func damagedFile(_ bytes: Data, replacingSouthDerivations links: [Link]) throws -> Data {
        guard var root = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
            var entries = root["data"] as? [[String: Any]], entries.count == 2,
            entries[1]["id"] as? String == "k02-south", var description = entries[1]["description"] as? [String: Any],
            var words = description["words"] as? [String: Any]
        else { throw Failure(message: "Expected the two-variety schema 33 fixture") }
        words["derivations"] = links.map { ["baseEntryID": $0.baseEntryID, "derivedEntryID": $0.derivedEntryID] }
        description["words"] = words
        entries[1]["description"] = description
        root["data"] = entries
        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    static func makeConfiguration() throws -> LanguageConfiguration {
        let flat = try LanguageConfiguration(entries: [makeVariety(north: true), makeVariety(north: false)])
        return try flat.withFamilyHierarchy(families: [
            .init(id: "family", name: "Synthetic family"),
            .init(id: "north-group", name: "Northern group", parentIDs: ["family"]),
            .init(id: "south-group", name: "Southern group", parentIDs: ["family"])
        ], legacyGroups: [
            .init(familyName: "North", familyID: "north-group"),
            .init(familyName: "South", familyID: "south-group")
        ])
    }

    static func makeVariety(north: Bool) throws -> LanguageConfiguration.Entry {
        let name = north ? "North" : "South"
        let phonemes = [
            vowel("a", height: .open), vowel("i", height: .close)
        ]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let sequences = [
            ("guild-singular", ["a"]), ("guild-plural", ["i"]),
            ("hatbox-singular", ["a", "i"]), ("hatbox-plural", ["i", "a"])
        ]
        let spoken = try sequences.map { id, vowels in
            let syllables = try vowels.enumerated().map { index, vowel in
                try Syllable(nucleus: [vowel], stress: index == 0 ? .primary : .unstressed)
            }
            return try PhonologicalForm(id: id, syllables: syllables)
        }
        let language = try Language(
            id: north ? "k02-north" : "k02-south", name: name,
            phonologicalForms: Dictionary(uniqueKeysWithValues: spoken.map { ($0.id, $0) }), phonology: phonology
        )
        let grammar = try Grammar(languageID: language.id, categories: ["number": ["singular", "plural"]], morphemes: [])
        var entries = [
            plainEntry("weave", gloss: "make cloth by weaving"), plainEntry("dye", gloss: "colour cloth"),
            plainEntry("agent", gloss: north ? "a person who weaves" : "a person who dyes"),
            numberedEntry("guild", gloss: north ? "an association of weavers" : "an association of dyers"),
            plainEntry("hat", gloss: "a head covering"), plainEntry("box", gloss: "a rigid container"),
            numberedEntry("hatbox", gloss: "a box intended to hold hats")
        ]
        if north {
            entries.append(plainEntry("north-only", gloss: "a spindle"))
        }
        let words = try WordStructure(grammar: grammar, entries: entries).replacingDerivations([
            .init(baseEntryID: "agent", derivedEntryID: "guild"),
            .init(baseEntryID: north ? "weave" : "dye", derivedEntryID: "agent")
        ])
        return try .init(language: language, description: LanguageDescription(language: language, words: words), familyName: name)
    }

    static func numberedEntry(_ id: String, gloss: String) -> WordEntry {
        let numbers = ["singular", "plural"]
        return .withParadigm(
            id: id, senses: [.init(id: "main", gloss: gloss)],
            forms: numbers.map { .init(id: $0, phonologicalFormIDs: ["\(id)-\($0)"]) },
            cells: numbers.map { .init(id: $0, values: ["number": $0], formIDs: [$0]) }
        )
    }

    static func plainEntry(_ id: String, gloss: String) -> WordEntry {
        .init(id: id, senses: [.init(id: "main", gloss: gloss)], forms: [])
    }

    static func vowel(_ id: String, height: Vowel.Height) -> Phoneme {
        let quality = Vowel.Quality(height: height, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        return .init(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .unmarked)
    }
}
