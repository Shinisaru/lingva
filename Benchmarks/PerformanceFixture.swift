import LingvaKit

struct PerformanceFixture {
    let configuration: LanguageConfiguration

    static func make(size: Int) throws -> Self {
        if size < 1 { throw InvalidFixtureSize(size: size) }
        let entries = try [
            makeVariety(id: "benchmark-a", acceptedRegister: "formal", size: size),
            makeVariety(id: "benchmark-b", acceptedRegister: "casual", size: size)
        ]
        return Self(configuration: try LanguageConfiguration(entries: entries))
    }
}

private extension PerformanceFixture {
    static func makeVariety(id: String, acceptedRegister: String, size: Int) throws -> LanguageConfiguration.Entry {
        let indices = 0..<size
        let phoneme = Phoneme(id: "a", kind: .vowel(.init(initialQuality: .init(
            height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let phonology = try Phonology(phonemes: [phoneme.id: phoneme])
        let spoken = try indices.map { index in
            try PhonologicalForm(id: "speech-\(index)", syllables: [.init(nucleus: [phoneme.id], stress: .unannotated)])
        }
        let language = try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: spoken.map { ($0.id, $0) }),
                                    phonology: phonology)
        let grammar = try Grammar(languageID: id, categories: [:], morphemes: [.init(id: "unit")])
        let entries = indices.map { index in
            WordEntry(id: "entry-\(index)", senses: [.init(id: "sense", gloss: "\(id) sense \(index)")],
                      forms: [.init(id: "form", phonologicalFormIDs: ["speech-\(index)"])])
        }
        let words = try WordStructure(grammar: grammar, entries: entries)
        let restrictions = indices.map { index in
            UsageRestriction(id: "rule-\(index)", languageID: id, requirements: [
                .init(.register, allowedValues: [acceptedRegister])
            ])
        }
        let restrictionLinks = indices.flatMap { index in
            [
                UsageRestriction.Link(languageID: id, restrictionID: "rule-\(index)", entryID: "entry-\(index)", formID: "form"),
                UsageRestriction.Link(languageID: id, restrictionID: "rule-\(index)", entryID: "entry-\(index)")
            ]
        }
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
            .withUsageRestrictions(restrictions, links: restrictionLinks)

        let tail = size - 1
        let phrase = try PhonologicalPhrase(id: "sample-speech", forms: ["speech-\(tail)"], boundaries: [])
        let reading = PreparedGrammaticalReading(id: "sample", languageID: id, phrase: phrase, words: [
            .withLexicalReference(id: "word", reference: .init(entryID: "entry-\(tail)", formID: "form", senseID: "sense"))
        ], morphemes: [
            .init(id: "unit-use", morphemeID: "unit", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        let interpretation = ClauseReading(grammarReading: reading, clauses: [.init(id: "clause", predicateWordID: "word")])
            .withUsageSelections([.init(restrictionID: "rule-\(tail)", wordID: "word", context: .init(register: "formal"))])

        let system = WritingSystem(id: "writing", spellings: indices.map {
            .init(id: "spelling-\($0)", text: "text-\($0)")
        })
        let spellingLinks = indices.map { index in
            WritingDescription.Link(id: "link-\(index)", systemID: system.id, spellingID: "spelling-\(index)",
                                    spokenFormIDs: ["speech-\(index)"], grammaticalReadingID: index == tail ? reading.id : nil)
        }
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: [reading],
                                             links: spellingLinks)
        let description = try LanguageDescription(language: language, clauses: clauses, readings: [reading],
                                                  clauseReadings: [interpretation], writing: writing)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }
}

private struct InvalidFixtureSize: Error {
    let size: Int
}
