import Foundation
import LingvaKit

@main
struct K05Baseline {
    private struct Sample {
        let id: String
        let nameGloss: String
        let nameSpeechID: String
        let register: String?
        let spelling: String?

        var nameEntryID: String { spelling == nil ? "river-name" : "name" }
    }

    private typealias Entry = LanguageConfiguration.Entry
    private typealias Hierarchy = LanguageFamilyHierarchy

    private static let samples = [
        Sample(id: "north", nameGloss: "Na (personal name)", nameSpeechID: "name-speech", register: "formal", spelling: "ma"),
        Sample(id: "coast", nameGloss: "Ni (personal name)", nameSpeechID: "name-speech", register: "familiar", spelling: "mah"),
        Sample(id: "river", nameGloss: "Ne (personal name)", nameSpeechID: "river-name-speech", register: nil, spelling: nil)
    ]

    static func main() throws {
        guard CommandLine.arguments.count == 2 else { fatalError("Supply a replay output directory.") }
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let full = try makeConfiguration()
        try checkEntries(full.entries)
        let bytes = try compareSave(full, named: "schema33", in: directory)
        let reopened = try LanguageConfiguration.load(from: directory.appendingPathComponent("schema33.json"))
        try checkEntries(reopened.entries)

        let hierarchy = require(reopened.familyHierarchy)
        let combined = try checkSplits(hierarchy, in: directory)
        let rebuiltBytes = try compareSave(combined, named: "reassembled", in: directory)
        precondition(rebuiltBytes == bytes)
        try checkEntries(combined.entries)
        try checkDamage(in: bytes, entryIndex: 1, directory: directory)
        let single = try Data(contentsOf: directory.appendingPathComponent("coast.json"))
        try checkDamage(in: single, entryIndex: nil, directory: directory)
        print("Schema 33 saves, split resaves and the reassembly matched their byte controls.")
    }

    private static func checkDamage(in bytes: Data, entryIndex: Int?, directory: URL) throws {
        let root = try JSONSerialization.jsonObject(with: bytes)
        let dataPath = ["data"] + (entryIndex.map { [String($0)] } ?? [])
        let descriptionPath = dataPath + ["description"]
        let cases = [
            (["readings", "0", "words", "0", "lexicalReference", "entryID"],
             "river-name", "unknown entry `river-name`"),
            (["words", "entries", "1", "forms", "0", "phonologicalFormIDs", "0"],
             "river-name-speech", "unknown phonological form `river-name-speech`"),
            (["writing", "links", "0", "grammaticalReadingID"],
             "unknown-reading", "unknown grammatical reading"),
            (["clauses", "usageRestrictionLinks", "0", "formID"],
             "missing-form", "unknown form on the linked entry")
        ]
        let kind = entryIndex == nil ? "single" : "mixed"
        try cases.enumerated().forEach { index, sample in
            let field = descriptionPath + sample.0
            let damaged = replacing(root, at: field[...], with: sample.1)
            let file = directory.appendingPathComponent("damaged-\(kind)-\(index).json")
            try JSONSerialization.data(withJSONObject: damaged, options: [.sortedKeys]).write(to: file)
            do {
                _ = try LanguageConfiguration.load(from: file)
                preconditionFailure("Accepted damaged \(kind) field \(field)")
            } catch let error as LanguageConfigurationError {
                let expected = LanguageConfigurationError.invalidField(languageID: "coast", path: field, reason: sample.2)
                precondition(error == expected, "Expected \(expected), got \(error)")
                print("\(kind) coast: \(field.joined(separator: "/")) — \(sample.2)")
            }
        }
    }

    private static func checkEntries(_ entries: [Entry]) throws {
        try entries.forEach { entry in
            let sample = require(samples.first { $0.id == entry.language.id })
            let description = require(entry.description)
            let lexical = require(description.inspectDictionaryEntry("greet"))
            let reading = require(description.inspectDictionaryReading("reading"))
            let sense = WordEntry.Sense(id: "sense", gloss: "greet")
            let use = require(reading.uses.first)
            precondition(lexical.languageID == sample.id && use.entryID == "greet")
            precondition(use.senses == .selected(sense) && use.form?.id == "citation")
            precondition(lexical.entry.senses == [sense] && lexical.uses == [use])

            let spoken = description.lookupDictionarySpeech(["greeting-speech"])
            let speechSyllable = require(entry.language.phonologicalForms["greeting-speech"]?.syllables.first)
            precondition(spoken.languageID == sample.id && spoken.forms.map(\.entryID) == ["greet"])
            precondition(spoken.readings == [reading] && spoken.forms.first?.candidateSenses == [sense])
            precondition(speechSyllable.onset == ["m"] && speechSyllable.nucleus == ["a"])

            let name = require(description.inspectDictionaryEntry(sample.nameEntryID))
            precondition(name.languageID == sample.id && name.entry.senses.first?.gloss == sample.nameGloss)
            precondition(name.entry.forms.first?.id == "citation" && name.entry.forms.first?.phonologicalFormIDs == [sample.nameSpeechID])
            precondition(description.lookupDictionarySpeech([sample.nameSpeechID]).forms.map(\.entryID) == [sample.nameEntryID])
            precondition(name.spellings.isEmpty && name.uses.isEmpty && name.usageLinks.isEmpty)
            let foreignNameID = sample.id == "river" ? "name" : "river-name"
            precondition(description.inspectDictionaryEntry(foreignNameID) == nil)

            let checks = try description.clauseReadings.flatMap { try description.checkSavedUsage(in: $0, language: entry.language) }
            if let spelling = sample.spelling, let register = sample.register {
                let storedLinks = lexical.usageLinks
                precondition(storedLinks.count == 1 && use.usageLinks == storedLinks && spoken.forms.first?.usageLinks == storedLinks)
                precondition(storedLinks.first?.restriction.id == "register" && storedLinks.first?.restriction.languageID == sample.id)
                precondition(storedLinks.first?.restriction.requirements.first?.allowedValues == [register])
                precondition(checks.map(\.check.outcome) == [register == "formal" ? .fits : .conflicts, .insufficientInformation])
                precondition(checks.map(\.check.context.register) == ["formal", nil])
                try checkWriting(entry, description: description, lexical: lexical, spoken: spoken, spelling: spelling)
            } else {
                precondition(description.writing == nil && lexical.spellings.isEmpty && spoken.spellings.isEmpty)
                precondition(description.lookupDictionarySpelling("ma", in: "script").isEmpty)
                precondition(lexical.usageLinks.isEmpty && use.usageLinks.isEmpty && checks.isEmpty)
            }
        }
    }

    private static func checkSplits(_ original: Hierarchy, in directory: URL) throws -> LanguageConfiguration {
        let groups = [("north", ["north"]), ("coast", ["coast"]), ("dialects", ["north", "coast"]), ("river", ["river"])]
        let reopened = try groups.map { name, ids in
            let expected = try original.selectingVarieties(ids)
            _ = try compareSave(expected.configuration, named: name, in: directory)
            let split = try LanguageConfiguration.load(from: directory.appendingPathComponent("\(name).json"))
            precondition(split.entries.map(\.language.id) == ids)
            try checkEntries(split.entries)
            return require(split.familyHierarchy)
        }
        let dialects = reopened[2].configuration
        precondition(dialects.entries[0].language.relations == [.init(kind: .descendsFrom, targetLanguageID: "river")])
        precondition(!dialects.languages.contains(where: { $0.id == "river" }))
        precondition(dialects.entries[1].language.relations == [.init(kind: .dialectOf, targetLanguageID: "north")])
        precondition(reopened[1].configuration.languages.map(\.id) == ["coast"])
        precondition(reopened[1].configuration.entries[0].language.relations.first?.targetLanguageID == "north")
        precondition(reopened[2].ancestors(of: "dialects")?.map(\.id) == ["root"])
        let combined = try Hierarchy.reassembling([reopened[2], reopened[3]])
        let each = try Hierarchy.reassembling([reopened[0], reopened[1], reopened[3]])
        precondition(combined.configuration.entries == original.configuration.entries)
        precondition(each.configuration.entries == combined.configuration.entries)
        precondition(each.families == combined.families && each.legacyGroups == combined.legacyGroups)
        let eachBytes = try compareSave(each.configuration, named: "reassembled-singletons", in: directory)
        let groupedBytes = try compareSave(combined.configuration, named: "reassembled-groups", in: directory)
        precondition(eachBytes == groupedBytes)
        print("Both dialects retain distinct local spellings and usage checks. River retains spoken and lexical evidence without writing.")
        print("The dialect split retains the absent river variety ID and does not resolve any river lexical fields.")
        return combined.configuration
    }

    private static func checkWriting(
        _ entry: Entry, description: LanguageDescription, lexical: LanguageDescription.DictionaryEntryInspection,
        spoken: LanguageDescription.DictionarySpokenLookup, spelling: String
    ) throws {
        let spellingMatch = require(description.lookupDictionarySpelling(spelling, in: "script").first)
        precondition(spellingMatch.languageID == entry.language.id && spellingMatch.direction == .leftToRight)
        precondition(spoken.spellings == [spellingMatch])
        precondition(spellingMatch.links.map(\.scope) == [.reading, .speechOnly])
        let selected = spellingMatch.links[0]
        precondition(selected.reading?.uses == lexical.uses && spellingMatch.links[1].reading == nil)
        precondition(lexical.spellings.first?.links.map(\.link.id) == ["linked"])
        precondition(selected.conventions.map(\.id) == ["vowel"] && selected.alignments.count == 2)
        let vowel = try description.checkStoredReadingSpellingConvention(
            "vowel", on: "linked", grammaticalWordID: "word", unitPositions: [1], in: entry.language
        )
        precondition(vowel.check.observed == .segments(["a"]) && vowel.check.outcome == .fits)
        let otherSpelling = spelling == "ma" ? "mah" : "ma"
        precondition(description.lookupDictionarySpelling(otherSpelling, in: "script").isEmpty)
        let groups = selected.alignments.flatMap(\.alignment.groups)
        precondition(groups.contains { $0.unitPositions == [2] && $0.target == .silent } == (spelling == "mah"))
    }

    private static func compareSave(_ configuration: LanguageConfiguration, named name: String, in directory: URL) throws -> Data {
        let url = directory.appendingPathComponent("\(name).json")
        let resaved = directory.appendingPathComponent("\(name)-resaved.json")
        try configuration.save(to: url)
        let reopened = try LanguageConfiguration.load(from: url)
        precondition(reopened.entries == configuration.entries)
        try reopened.save(to: resaved)
        let bytes = try Data(contentsOf: url)
        let again = try Data(contentsOf: resaved)
        precondition(again == bytes)
        return bytes
    }

    private static func makeConfiguration() throws -> LanguageConfiguration {
        try LanguageConfiguration(entries: samples.map(makeEntry)).withFamilyHierarchy(families: [
            .init(id: "dialects", name: "Synthetic daughter language", parentIDs: ["root"]),
            .init(id: "root", name: "Synthetic family")
        ], legacyGroups: [
            .init(familyName: "Daughter", familyID: "dialects"),
            .init(familyName: "River stage", familyID: "root")
        ])
    }

    private static func makeEntry(_ sample: Sample) throws -> Entry {
        let language = try makeLanguage(sample)
        let greeting = WordEntry(id: "greet", senses: [.init(id: "sense", gloss: "greet")],
                                 forms: [.init(id: "citation", phonologicalFormIDs: ["greeting-speech"])])
        let name = WordEntry(id: sample.nameEntryID, senses: [.init(id: "sense", gloss: sample.nameGloss)],
                             forms: [.init(id: "citation", phonologicalFormIDs: [sample.nameSpeechID])])
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [greeting, name])
        let rule = sample.register.map {
            UsageRestriction(id: "register", languageID: language.id, requirements: [.init(.register, allowedValues: [$0])])
        }
        let links = rule.map {
            [UsageRestriction.Link(languageID: language.id, restrictionID: $0.id, entryID: greeting.id, formID: "citation")]
        } ?? []
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
            .withUsageRestrictions([rule].compactMap { $0 }, links: links)
        let phrase = try PhonologicalPhrase(id: "phrase", forms: ["greeting-speech"], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "reading", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: greeting.id, formID: "citation", senseID: "sense"))
        ], morphemes: [
            .init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<2)])
        ])
        let interpretation = ClauseReading(grammarReading: reading, clauses: [.init(id: "clause", predicateWordID: "word")])
        let interpretations = rule.map { current in
            ["formal", nil].map { register in
                interpretation.withUsageSelections([
                    .init(restrictionID: current.id, wordID: "word", context: .init(register: register))
                ])
            }
        } ?? [interpretation]
        let writing = try sample.spelling.map { try makeWriting($0, language: language, words: words, reading: reading) }
        let description = try LanguageDescription(language: language, clauses: clauses, readings: [reading],
                                                  clauseReadings: interpretations, writing: writing)
        return try Entry(language: language, description: description, familyName: sample.spelling == nil ? "River stage" : "Daughter")
    }

    private static func makeLanguage(_ sample: Sample) throws -> Language {
        let consonants = [("m", Consonant.PlaceOfArticulation.bilabial), ("n", .alveolar)].map { id, place in
            Phoneme(id: id, kind: .consonant(.init(manner: .stop, primaryPlace: place, airstream: .pulmonicEgressive,
                                                  aspiration: .unspecified)),
                    phonation: .modal, nasality: .nasal, quantity: .unmarked)
        }
        let vowels = [("a", Vowel.Height.open), ("i", .close), ("e", .closeMid)].map { id, height in
            Phoneme(id: id, kind: .vowel(.init(initialQuality: .init(height: height, backness: .front, rounding: .unrounded,
                                                                   tongueRoot: .unmarked))),
                    phonation: .modal, nasality: .oral, quantity: .unmarked)
        }
        let greeting = try PhonologicalForm(id: "greeting-speech", syllables: [.init(nucleus: ["a"], onset: ["m"], stress: .unannotated)])
        let nameVowel = sample.id == "north" ? "a" : sample.id == "coast" ? "i" : "e"
        let name = try PhonologicalForm(id: sample.nameSpeechID, syllables: [.init(nucleus: [nameVowel], onset: ["n"], stress: .unannotated)])
        let relations: [LanguageRelation]
        switch sample.id {
        case "north": relations = [.init(kind: .descendsFrom, targetLanguageID: "river")]
        case "coast": relations = [.init(kind: .dialectOf, targetLanguageID: "north")]
        default: relations = []
        }
        return try Language(id: sample.id, name: sample.id.capitalized,
                            phonologicalForms: [greeting.id: greeting, name.id: name],
                            phonology: .init(phonemes: Dictionary(uniqueKeysWithValues: (consonants + vowels).map { ($0.id, $0) })),
                            relations: relations)
    }

    private static func makeWriting(
        _ spelling: String, language: Language, words: WordStructure, reading: PreparedGrammaticalReading
    ) throws -> WritingDescription {
        let units = spelling.map(String.init)
        let system = WritingSystem(id: "script", direction: .leftToRight, units: units.map { .init(id: $0, text: $0) },
                                   spellings: [.init(id: "token", text: spelling, unitIDs: units)])
        let rule = WritingDescription.SpellingConvention(id: "vowel", languageID: language.id, systemID: system.id,
                                                         alternatives: [.init(unitTexts: ["a"], target: .segments(["a"]))])
        let spoken = ["greeting-speech"]
        let links: [WritingDescription.Link] = [
            .init(id: "linked", systemID: system.id, spellingID: "token", spokenFormIDs: spoken, grammaticalReadingID: reading.id),
            .init(id: "speech-only", systemID: system.id, spellingID: "token", spokenFormIDs: spoken)
        ]
        let consonant = WritingDescription.StoredAlignment(alignment: .init(languageID: language.id, linkID: "linked", groups: [
            .init(unitPositions: [0], target: .segments([.init(linkID: "linked", formIndex: 0, segments: 0..<1)]))
        ]), target: .direct)
        let vowel = WritingDescription.StoredAlignment(alignment: .init(languageID: language.id, linkID: "linked", groups: [
            .init(unitPositions: [1], target: .segments([.init(linkID: "linked", formIndex: 0, segments: 1..<2)]))
        ] + (spelling == "mah" ? [.init(unitPositions: [2], target: .silent)] : [])),
        target: .reading(readingID: reading.id, grammaticalWordID: "word"))
        return try WritingDescription.withSpellingEvidence(language: language, words: words, systems: [system], readings: [reading],
                                                          links: links, conventions: [rule], alignments: [consonant, vowel])
    }

    private static func replacing(_ node: Any, at path: ArraySlice<String>, with replacement: String) -> Any {
        guard let key = path.first else { return replacement }
        if var object = node as? [String: Any] {
            object[key] = replacing(require(object[key]), at: path.dropFirst(), with: replacement)
            return object
        }
        guard var array = node as? [Any], let index = Int(key), array.indices.contains(index) else {
            preconditionFailure("Missing fixture field: \(path)")
        }
        array[index] = replacing(array[index], at: path.dropFirst(), with: replacement)
        return array
    }

    private static func require<T>(_ value: T?, file: StaticString = #fileID, line: UInt = #line) -> T {
        guard let value else { preconditionFailure("Missing fixture evidence", file: file, line: line) }
        return value
    }
}
