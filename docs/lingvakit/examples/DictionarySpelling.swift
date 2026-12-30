import Foundation
import LingvaKit

@main
struct DictionarySpellingExample {
    static func main() throws {
        let entry = try makeEntry()
        let original = try inspect(entry)
        let path = CommandLine.arguments.dropFirst().first
        let destination = path.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("dictionary-spelling-\(UUID().uuidString).json")
        defer {
            if path == nil { try? FileManager.default.removeItem(at: destination) }
        }

        try LanguageConfiguration(entries: [entry]).save(to: destination)
        let reopened = try LanguageConfiguration.load(from: destination)
        guard let loaded = reopened.entries.first else { preconditionFailure("Expected the saved variety") }
        let current = try inspect(loaded)
        precondition(current == original)
        print("Spelling, entry and spoken lookup agree on the evidence after reload.")
        print("On the joint knee link, position 0 is silent for the reading. The direct alignment leaves it unspecified.")
        print("The last e aligns at position 3. Position 2 has no group for this word.")
    }
}

private extension DictionarySpellingExample {
    static func inspect(_ entry: LanguageConfiguration.Entry) throws -> LanguageDescription.DictionarySpellingLink {
        guard let description = entry.description, let writing = description.writing,
              let spelling = description.lookupDictionarySpelling("knee", in: "latin").first,
              let link = spelling.links.first else { preconditionFailure("Expected knee and its spelling link") }
        precondition(description.inspectDictionaryEntry("knee")?.spellings == [spelling])
        precondition(description.lookupDictionarySpeech(["niː"]).spellings == [spelling])
        precondition(link.alignments == writing.alignments.filter { $0.alignment.linkID == link.link.id })
        let reading = link.alignment(for: .reading(readingID: "reading-knee", grammaticalWordID: "noun"))
        precondition(reading?.groups.map(\.unitPositions) == [[0], [3]])
        precondition(reading?.groups.first?.target == .silent)
        precondition(link.alignment(for: .direct)?.groups.map(\.unitPositions) == [[3]])
        precondition(link.conventions.first?.alternatives == [.init(unitTexts: ["k"], target: .silent)])
        let checked = try description.checkStoredReadingSpellingConvention(
            "knee-k", on: link.link.id, grammaticalWordID: "noun", unitPositions: [0], in: entry.language
        )
        precondition(checked.check.observed == .silent && checked.check.outcome == .fits)
        return link
    }

    static func makeEntry() throws -> LanguageConfiguration.Entry {
        let language = try makeLanguage()
        let entry = WordEntry(id: "knee", senses: [.init(id: "joint", gloss: "joint in the leg")],
                              forms: [.init(id: "noun", phonologicalFormIDs: ["niː"])])
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [entry])
        let phrase = try PhonologicalPhrase(id: "phrase-knee", forms: ["niː"], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "reading-knee", languageID: language.id, phrase: phrase, words: [
            .withLexicalReference(id: "noun", reference: .init(entryID: entry.id, formID: "noun", senseID: "joint"))
        ], morphemes: [
            .init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "noun", spans: [.init(wordIndex: 0, segments: 0..<2)])
        ])
        let system = WritingSystem(id: "latin", units: ["k", "n", "e"].map { .init(id: $0, text: $0) }, spellings: [
            .init(id: "knee", text: "knee", unitIDs: ["k", "n", "e", "e"])
        ])
        let link = WritingDescription.Link(id: "joint", systemID: system.id, spellingID: "knee",
                                           spokenFormIDs: ["niː"], grammaticalReadingID: reading.id)
        let convention = WritingDescription.SpellingConvention(id: "knee-k", languageID: language.id, systemID: system.id,
                                                               entryIDs: [entry.id], alternatives: [.init(unitTexts: ["k"], target: .silent)])
        let vowel = WritingDescription.SpellingAlignment.Group(unitPositions: [3], target: .segments([
            .init(linkID: link.id, formIndex: 0, segments: 1..<2)
        ]))
        let writing = try WritingDescription.withSpellingEvidence(
            language: language, words: words, systems: [system], readings: [reading], links: [link], conventions: [convention],
            alignments: [
                .init(alignment: .init(languageID: language.id, linkID: link.id, groups: [vowel]), target: .direct),
                .init(alignment: .init(languageID: language.id, linkID: link.id,
                                       groups: [.init(unitPositions: [0], target: .silent), vowel]),
                      target: .reading(readingID: reading.id, grammaticalWordID: "noun"))
            ]
        )
        return try .init(language: language, description: .init(language: language, words: words, readings: [reading], writing: writing))
    }

    static func makeLanguage() throws -> Language {
        let nasal = Phoneme(id: "n", kind: .consonant(.init(
            manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unspecified
        )), phonation: .modal, nasality: .nasal, quantity: .unmarked)
        let vowel = Phoneme(id: "iː", kind: .vowel(.init(initialQuality: .init(
            height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .long)
        let phonology = try Phonology(phonemes: [nasal.id: nasal, vowel.id: vowel])
        let form = try PhonologicalForm(id: "niː", syllables: [.init(nucleus: [vowel.id], onset: [nasal.id], stress: .primary)])
        return try .init(id: "en-dictionary-spelling", name: "English knee example", phonologicalForms: [form.id: form], phonology: phonology)
    }
}
