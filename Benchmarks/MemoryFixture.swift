import LingvaKit

struct MemoryFixture {
    static func make(entries: Int, readings: Int, selections: Int) throws -> LanguageConfiguration {
        if entries < 1 { throw InvalidMemoryFixture(reason: "entries must be positive") }
        if readings < 1 { throw InvalidMemoryFixture(reason: "readings must be positive") }
        if !(1...4).contains(selections) { throw InvalidMemoryFixture(reason: "selections must be in 1...4") }

        let varieties = try [
            makeVariety(id: "memory-a", acceptedRegister: "formal", entries: entries, readings: readings, selections: selections),
            makeVariety(id: "memory-b", acceptedRegister: "casual", entries: entries, readings: readings, selections: selections)
        ]
        return try LanguageConfiguration(entries: varieties).withFamilyHierarchy(families: [
            .init(id: "root", name: "Synthetic root"),
            .init(id: "siblings", name: "Synthetic siblings", parentIDs: ["root"])
        ], legacyGroups: [.init(familyName: "Synthetic group", familyID: "siblings")])
    }
}

private extension MemoryFixture {
    static func makeReadings(languageID: String, entries: Int, readings: Int) throws -> [PreparedGrammaticalReading] {
        try (0..<readings).map { index in
            let entry = index % entries
            let phrase = try PhonologicalPhrase(id: "phrase-\(index)", forms: ["speech-\(entry)"], boundaries: [])
            return PreparedGrammaticalReading(id: "reading-\(index)", languageID: languageID, phrase: phrase, words: [
                .withLexicalReference(id: "word", reference: .init(entryID: "entry-\(entry)", formID: "form", senseID: "sense"))
            ], morphemes: [
                .init(id: "unit-use", morphemeID: "unit", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])
            ])
        }
    }

    static func makeVariety(id: String, acceptedRegister: String, entries: Int, readings: Int,
                            selections: Int) throws -> LanguageConfiguration.Entry {
        let indices = 0..<entries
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
        let words = try WordStructure(grammar: grammar, entries: indices.map { index in
            .init(id: "entry-\(index)", senses: [.init(id: "sense", gloss: "\(id) sense \(index)")],
                  forms: [.init(id: "form", phonologicalFormIDs: ["speech-\(index)"])])
        })
        let restrictions = (0..<4).map { index in
            UsageRestriction(id: "rule-\(index)", languageID: id, requirements: [
                .init(.register, allowedValues: [acceptedRegister])
            ])
        }
        let restrictionLinks = words.entries.flatMap { entry in
            restrictions.flatMap { rule in
                [
                    UsageRestriction.Link(languageID: id, restrictionID: rule.id, entryID: entry.id, formID: "form"),
                    UsageRestriction.Link(languageID: id, restrictionID: rule.id, entryID: entry.id)
                ]
            }
        }
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
            .withUsageRestrictions(restrictions, links: restrictionLinks)

        let prepared = try makeReadings(languageID: id, entries: entries, readings: readings)
        let selected = restrictions.prefix(selections).map {
            UsageRestriction.Selection(restrictionID: $0.id, wordID: "word", context: .init(register: "formal"))
        }
        let interpretations = prepared.map { reading in
            ClauseReading(grammarReading: reading, clauses: [.init(id: "clause", predicateWordID: "word")])
                .withUsageSelections(selected)
        }
        let system = WritingSystem(id: "writing", spellings: indices.map {
            .init(id: "spelling-\($0)", text: "text-\($0)")
        })
        let spellingLinks = indices.map { index in
            WritingDescription.Link(id: "link-\(index)", systemID: system.id, spellingID: "spelling-\(index)",
                                    spokenFormIDs: ["speech-\(index)"], grammaticalReadingID: index == 0 ? "reading-0" : nil)
        }
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: prepared,
                                             links: spellingLinks)
        let description = try LanguageDescription(language: language, clauses: clauses, readings: prepared,
                                                  clauseReadings: interpretations, writing: writing)
        return try .init(language: language, description: description, familyName: "Synthetic group")
    }
}

private struct InvalidMemoryFixture: Error {
    let reason: String
}
