import Foundation
import LingvaKit

@main
struct SavedDictionaryUsageExample {
    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first
        let destination = path.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("saved-dictionary-usage-\(UUID().uuidString).json")
        defer {
            if path == nil { try? FileManager.default.removeItem(at: destination) }
        }

        let entries = try [german(), japanese()]
        try LanguageConfiguration(entries: entries).save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        let german = try inspect(reopened.entries[0], form: "Sie")
        let japanese = try inspect(reopened.entries[1], form: "召し上がります")
        let originalGerman = try inspect(entries[0], form: "Sie")
        let originalJapanese = try inspect(entries[1], form: "召し上がります")
        precondition(german == originalGerman && japanese == originalJapanese)
        precondition(german.map(\.link.formID) == ["Sie", nil])
        precondition(japanese.flatMap(\.restriction.requirements).map(\.dimension) == [
            .politeness(.addressee), .politeness(.referent)
        ])
        let germanChecks = try check(reopened.entries[0])
        let japaneseChecks = try check(reopened.entries[1])
        precondition(germanChecks.first?.check.outcome == .fits && germanChecks.first?.check.context.addresseeCount == nil)
        precondition(japaneseChecks.map(\.check.outcome) == [.fits, .insufficientInformation])

        print("Ordinary lookup finds both saved link scopes for Sie and separate listener and referent cues for 召し上がります.")
        print("The explicit check for Sie fits with the addressee count still open.")
        print("The Japanese explicit checks find listener politeness and leave the referent requirement unresolved.")
    }
}

private extension SavedDictionaryUsageExample {
    static func check(_ entry: LanguageConfiguration.Entry) throws -> [UsageRestrictionCheck] {
        guard let description = entry.description, let interpretation = description.clauseReadings.first else {
            preconditionFailure("Expected a saved interpretation")
        }
        return try description.checkSavedUsage(in: interpretation, language: entry.language)
    }

    static func german() throws -> LanguageConfiguration.Entry {
        let id = "de-saved-dictionary-usage"
        let polite = UsageRestriction(id: "polite", languageID: id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["polite"])
        ])
        return try makeEntry(id: id, form: "Sie", sense: nil, rules: [polite], links: [
            .init(languageID: id, restrictionID: polite.id, entryID: "entry", formID: "Sie"),
            .init(languageID: id, restrictionID: polite.id, entryID: "entry")
        ])
    }

    static func inspect(_ entry: LanguageConfiguration.Entry, form: String) throws -> [LanguageDescription.DictionaryUsageLink] {
        guard let description = entry.description, let clauses = description.clauses,
              let lexical = description.inspectDictionaryEntry("entry"),
              let reading = description.inspectDictionaryReading("reading"),
              let links = reading.uses.first?.usageLinks else {
            preconditionFailure("Expected stored lexical evidence")
        }
        let spelling = description.lookupDictionarySpelling(form, in: "writing")
        let speech = description.lookupDictionarySpeech([form])
        let explicit = try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
        precondition(lexical == explicit.inspectDictionaryEntry("entry"))
        precondition(reading == explicit.inspectDictionaryReading("reading"))
        precondition(spelling == explicit.lookupDictionarySpelling(form, in: "writing"))
        precondition(speech == explicit.lookupDictionarySpeech([form]))
        precondition(lexical.usageLinks(forFormID: form) == links && speech.forms.first?.usageLinks == links)
        precondition(spelling.first?.links.first?.reading == reading)
        let empty = try description.dictionaryWithUsageRestrictions([], links: [])
        precondition(empty.inspectDictionaryEntry("entry")?.usageLinks.isEmpty == true)
        return links
    }

    static func japanese() throws -> LanguageConfiguration.Entry {
        let id = "ja-saved-dictionary-usage"
        let listener = UsageRestriction(id: "listener", languageID: id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["polite"])
        ])
        let referent = UsageRestriction(id: "referent", languageID: id, requirements: [
            .init(.politeness(.referent), allowedValues: ["honorific"])
        ])
        return try makeEntry(id: id, form: "召し上がります", sense: .init(id: "eat", gloss: "eat"), rules: [listener, referent], links: [
            .init(languageID: id, restrictionID: listener.id, entryID: "entry", formID: "召し上がります"),
            .init(languageID: id, restrictionID: referent.id, entryID: "entry")
        ])
    }

    static func makeEntry(
        id: String, form: String, sense: WordEntry.Sense?, rules: [UsageRestriction], links: [UsageRestriction.Link]
    ) throws -> LanguageConfiguration.Entry {
        let token = Phoneme(id: "token", kind: .vowel(.init(initialQuality: .init(
            height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let spoken = try PhonologicalForm(id: form, syllables: [.init(nucleus: [token.id], stress: .unannotated)])
        let language = try Language(id: id, name: id, phonologicalForms: [spoken.id: spoken], phonology: .init(phonemes: [token.id: token]))
        let lexical = WordEntry(id: "entry", senses: [sense].compactMap { $0 },
                                forms: [.init(id: form, phonologicalFormIDs: [spoken.id])])
        let grammar = try Grammar(languageID: id, categories: [:], morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: [lexical])
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: []).withUsageRestrictions(rules, links: links)
        let phrase = try PhonologicalPhrase(id: "phrase", forms: [spoken.id], boundaries: [])
        let word = PreparedGrammaticalReading.Word.withLexicalReference(
            id: "word", reference: .init(entryID: lexical.id, formID: form, senseID: sense?.id)
        )
        let reading = PreparedGrammaticalReading(id: "reading", languageID: id, phrase: phrase, words: [word], morphemes: [
            .init(id: "use", morphemeID: "unit", grammaticalWordID: word.id, spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        let context = UsageContext(politeness: [.addressee: "polite"])
        let interpretation = ClauseReading(grammarReading: reading, clauses: [.init(id: "clause", predicateWordID: word.id)])
            .withUsageSelections(rules.map { .init(restrictionID: $0.id, wordID: word.id, context: context) })
        let system = WritingSystem(id: "writing", spellings: [.init(id: "spelling", text: form)])
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: [reading], links: [
            .init(id: "link", systemID: system.id, spellingID: "spelling", grammaticalReadingID: reading.id)
        ])
        return try .init(language: language, description: .init(language: language, clauses: clauses, readings: [reading],
                                                                clauseReadings: [interpretation], writing: writing))
    }
}
