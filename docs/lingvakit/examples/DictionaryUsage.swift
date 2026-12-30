import Foundation
import LingvaKit

@main
struct DictionaryUsageExample {
    static func main() throws {
        let german = try german()
        let japanese = try japanese()
        let path = CommandLine.arguments.dropFirst().first
        let destination = path.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("dictionary-usage-\(UUID().uuidString).json")
        defer {
            if path == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let examples = [german, japanese]
        try LanguageConfiguration(entries: examples.map(\.entry)).save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        precondition(reopened.entries == examples.map(\.entry))
        let germanView = try german.dictionary(in: reopened.entries[0])
        let japaneseView = try japanese.dictionary(in: reopened.entries[1])
        try showGermanAddress(germanView, comparison: german.dictionary(in: german.entry))
        try showJapaneseRoles(japaneseView, comparison: japanese.dictionary(in: japanese.entry))
    }
}

private extension DictionaryUsageExample {
    static func german() throws -> UsageExample {
        let id = "de-dictionary-usage"
        let entries = ["du", "ihr"].map { pronoun in
            WordEntry(id: pronoun, senses: [], forms: [.init(id: pronoun, phonologicalFormIDs: [pronoun])])
        }
        let familiar = UsageRestriction(id: "familiar", languageID: id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["familiar"])
        ])
        return try makeExample(id: id, alias: "German", entries: entries, restrictions: [familiar], links: [
            .init(languageID: id, restrictionID: familiar.id, entryID: "du"),
            .init(languageID: id, restrictionID: familiar.id, entryID: "ihr", formID: "ihr"),
            .init(languageID: id, restrictionID: familiar.id, entryID: "ihr")
        ])
    }

    static func japanese() throws -> UsageExample {
        let id = "ja-dictionary-usage"
        let entries = [
            WordEntry(id: "eat", senses: [.init(id: "eat", gloss: "eat")], forms: ["食べる", "食べます"].map {
                .init(id: $0, phonologicalFormIDs: [$0])
            }),
            WordEntry(id: "honorific-eat", senses: [.init(id: "eat", gloss: "eat")], forms: ["召し上がる", "召し上がります"].map {
                .init(id: $0, phonologicalFormIDs: [$0])
            })
        ]
        let listener = UsageRestriction(id: "listener-polite", languageID: id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["polite"])
        ])
        let referent = UsageRestriction(id: "referent-honorific", languageID: id, requirements: [
            .init(.politeness(.referent), allowedValues: ["honorific"])
        ])
        return try makeExample(id: id, alias: "Japanese", entries: entries, restrictions: [listener, referent], links: [
            .init(languageID: id, restrictionID: listener.id, entryID: "eat", formID: "食べます"),
            .init(languageID: id, restrictionID: listener.id, entryID: "honorific-eat", formID: "召し上がります"),
            .init(languageID: id, restrictionID: referent.id, entryID: "honorific-eat")
        ])
    }

    static func makeExample(
        id: String, alias: String, entries: [WordEntry], restrictions: [UsageRestriction], links: [UsageRestriction.Link]
    ) throws -> UsageExample {
        let phoneme = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: .init(
            height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let forms = try entries.flatMap(\.forms).map { form in
            (form.id, try PhonologicalForm(id: form.id, syllables: [.init(nucleus: [phoneme.id], stress: .unannotated)]))
        }
        var language = try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms),
                                    phonology: .init(phonemes: [phoneme.id: phoneme]))
        language.alias = alias
        let grammar = try Grammar(languageID: id, categories: [:], morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        let readings = try entries.flatMap { entry in
            try entry.forms.map { form in
                let phrase = try PhonologicalPhrase(id: "speech-\(form.id)", forms: [form.id], boundaries: [])
                return PreparedGrammaticalReading(id: form.id, languageID: id, phrase: phrase, words: [
                    .withLexicalReference(id: "word", reference: .init(entryID: entry.id, formID: form.id, senseID: entry.senses.first?.id))
                ], morphemes: [.init(id: "unit-use", morphemeID: "unit", grammaticalWordID: "word",
                                     spans: [.init(wordIndex: 0, segments: 0..<1)])])
            }
        }
        let system = WritingSystem(id: "writing", spellings: readings.map { .init(id: $0.id, text: $0.id) })
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: readings.map {
            .init(id: $0.id, systemID: system.id, spellingID: $0.id, grammaticalReadingID: $0.id)
        })
        let description = try LanguageDescription(language: language, words: words, readings: readings, writing: writing)
        return try .init(entry: .init(language: language, description: description), links: links, restrictions: restrictions)
    }

    static func showGermanAddress(
        _ view: LanguageDescription.DictionaryUsage, comparison: LanguageDescription.DictionaryUsage
    ) {
        let du = view.inspectDictionaryEntry("du")
        let ihr = view.inspectDictionaryReading("ihr")
        precondition(du == comparison.inspectDictionaryEntry("du") && ihr == comparison.inspectDictionaryReading("ihr"))
        guard let shared = du?.usageLinks.first?.restriction, let links = ihr?.uses.first?.usageLinks else {
            preconditionFailure("Expected the shared familiar restriction")
        }
        precondition(links.map(\.restriction) == [shared, shared])
        precondition(links.map(\.link.formID) == ["ihr", nil])
        print("Du and ihr share the familiar-address definition. Ihr retains its exact-form and entry-wide links in supplied order.")
    }

    static func showJapaneseRoles(
        _ view: LanguageDescription.DictionaryUsage, comparison: LanguageDescription.DictionaryUsage
    ) {
        let marked = "召し上がります"
        let spelling = view.lookupDictionarySpelling(marked, in: "writing")
        let speech = view.lookupDictionarySpeech([marked])
        precondition(spelling == comparison.lookupDictionarySpelling(marked, in: "writing"))
        precondition(speech == comparison.lookupDictionarySpeech([marked]))
        let links = spelling.first?.links.first?.reading?.uses.first?.usageLinks
        precondition(links?.map(\.restriction.id) == ["listener-polite", "referent-honorific"])
        precondition(links?.flatMap(\.restriction.requirements).map(\.dimension) == [.politeness(.addressee), .politeness(.referent)])
        precondition(speech.forms.first?.usageLinks == links)
        precondition(view.inspectDictionaryReading("召し上がる")?.uses.first?.usageLinks.map(\.restriction.id) == ["referent-honorific"])
        print("召し上がります retains separate listener and referent restrictions. 召し上がる retains the referent restriction.")
        print("Resupplying the declarations after schema 31 reload preserves the evidence without a context check.")
    }
}

private struct UsageExample {
    let entry: LanguageConfiguration.Entry
    let links: [UsageRestriction.Link]
    let restrictions: [UsageRestriction]

    func dictionary(in supplied: LanguageConfiguration.Entry) throws -> LanguageDescription.DictionaryUsage {
        guard let description = supplied.description else { preconditionFailure("Expected the variety's description") }
        return try description.dictionaryWithUsageRestrictions(restrictions, links: links)
    }
}
