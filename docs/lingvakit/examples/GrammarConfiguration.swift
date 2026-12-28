import Foundation
import LingvaKit

@main
struct GrammarConfigurationExample {
    static func main() throws {
        // The forms and rules in this example belong to a small invented variety.
        let language = try makeLanguage()
        let words = try makeWordStructure(languageID: language.id)
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: ["theme"], constructions: [
            .init(id: "plural-agreement", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
        ])
        let reading = try makeReading(languageID: language.id)
        let clauseReading = makeClauseReading(reading)
        let writing = try WritingDescription(language: language, words: words, systems: [
            .init(id: "latin", direction: .leftToRight, spellings: [.init(id: "sta-ma", text: "sta ma")])
        ], readings: [reading], links: [
            .init(id: "write-cats-arrive", systemID: "latin", spellingID: "sta-ma",
                  spokenFormIDs: ["sta", "ma"], grammaticalReadingID: reading.id)
        ])
        let description = try LanguageDescription(language: language, words: words, clauses: clauses,
                                                  readings: [reading], clauseReadings: [clauseReading], writing: writing)
        let configuration = try LanguageConfiguration(entries: [.init(language: language, description: description)])

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lingvakit-grammar-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try configuration.save(to: url)
        let reopened = try LanguageConfiguration.load(from: url)
        precondition(reopened.entries == configuration.entries)
        guard let restored = reopened.entries.first?.description else {
            preconditionFailure("Expected a grammar description after reopening")
        }
        try inspect(restored)
    }
}

private func makeWordStructure(languageID: String) throws -> WordStructure {
    let grammar = try Grammar(languageID: languageID, categories: ["number": ["plural"]], morphemes: [
        .init(id: "cat-stem"),
        .withLicensedBundles(id: "plural-affix", licensedBundles: [["number": "plural"]]),
        .init(id: "arrive-stem")
    ])
    let parts: [WordForm.Morpheme] = [
        .init(id: "stem-part", morphemeID: "cat-stem"),
        .init(id: "plural-part", morphemeID: "plural-affix")
    ]
    let nounFeatures: [String: PreparedGrammaticalReading.Feature] = [
        "number": .init(value: .specified("plural"), realization: .morpheme("plural-part"))
    ]
    let cat = WordEntry(id: "cat", senses: [.init(id: "cat-animal", gloss: "cat")], forms: [
        .init(id: "regular-plural", features: nounFeatures, morphemes: parts,
              order: ["stem-part", "plural-part"], phonologicalFormIDs: ["tas"]),
        .init(id: "exceptional-plural", features: nounFeatures, morphemes: parts,
              order: ["plural-part", "stem-part"], phonologicalFormIDs: ["sta"]),
        .init(id: "unrecorded", features: ["number": .init(value: .unknown)])
    ])
    let arrive = WordEntry(id: "arrive", senses: [.init(id: "arrive-motion", gloss: "arrive")], forms: [
        // In this variety this predicate expresses plural without a segmental exponent.
        .init(id: "arrive-plural", features: ["number": .init(value: .specified("plural"), realization: .zero)],
              morphemes: [.init(id: "stem-part", morphemeID: "arrive-stem")], phonologicalFormIDs: ["ma"])
    ])
    return try WordStructure(grammar: grammar, entries: [cat, arrive], patterns: [
        .init(id: "plural-order", order: .before("cat-stem", "plural-affix"), entryIDs: ["cat"], when: ["number": "plural"])
    ], exceptions: [
        .init(id: "replace-plural", entryID: "cat", formID: "exceptional-plural", patternID: "plural-order", effect: .replacement)
    ])
}

private func makeReading(languageID: String) throws -> PreparedGrammaticalReading {
    // Choose the stored forms and supply the analysis for the example sentence.
    let phrase = try PhonologicalPhrase(id: "sta-ma", forms: ["sta", "ma"], boundaries: [.word])
    return PreparedGrammaticalReading(id: "cats-arrive", languageID: languageID, phrase: phrase, words: [
        .withLexicalReference(id: "cats", reference: .init(entryID: "cat", formID: "exceptional-plural", senseID: "cat-animal"),
                              features: ["number": .init(value: .specified("plural"), realization: .morpheme("cats-plural"))]),
        .withLexicalReference(id: "arrive", reference: .init(entryID: "arrive", formID: "arrive-plural", senseID: "arrive-motion"),
                              features: ["number": .init(value: .specified("plural"), realization: .zero)])
    ], morphemes: [
        // Offsets are relative to the stored phonological word. In sta, s comes before t a.
        .init(id: "cats-plural", morphemeID: "plural-affix", grammaticalWordID: "cats", spans: [.init(wordIndex: 0, segments: 0..<1)]),
        .init(id: "cats-stem", morphemeID: "cat-stem", grammaticalWordID: "cats", spans: [.init(wordIndex: 0, segments: 1..<3)]),
        .init(id: "arrive-stem", morphemeID: "arrive-stem", grammaticalWordID: "arrive", spans: [.init(wordIndex: 1, segments: 0..<2)])
    ])
}

private func makeClauseReading(_ reading: PreparedGrammaticalReading) -> ClauseReading {
    ClauseReading(grammarReading: reading, clauses: [
        .init(id: "arrival-clause", predicateWordID: "arrive", phraseID: "sentence", constructionID: "plural-agreement", arguments: [
            .init(id: "subject-argument", relationID: "subject", realization: .overt(.word("cats")))
        ], argumentsComplete: true)
    ], phrases: [
        .init(id: "subject-phrase", members: [.word("cats")], headWordID: "cats"),
        .init(id: "sentence", members: [.phrase("subject-phrase"), .word("arrive")], headWordID: "arrive")
    ], events: [
        .init(id: "arrival", clauseID: "arrival-clause", roles: [
            .init(roleID: "theme", participantID: "cat-group", argumentID: "subject-argument")
        ])
    ], participants: [.init(id: "cat-group", label: "the cats")], wordOrder: ["cats", "arrive"])
}

private func inspect(_ description: LanguageDescription) throws {
    guard let words = description.words, let clauses = description.clauses, let writing = description.writing,
          let reading = description.clauseReadings.first,
          let noun = reading.grammarReading.words.first(where: { $0.id == "cats" }),
          let selected = noun.lexicalReference?.formID else {
        preconditionFailure("Expected the selected noun form and its clause and writing descriptions")
    }
    let regular = try words.check(entryID: "cat", formID: "regular-plural", patternID: "plural-order")
    let exceptional = try words.check(entryID: "cat", formID: selected, patternID: "plural-order")
    let unrecorded = try words.check(entryID: "cat", formID: "unrecorded", patternID: "plural-order")
    precondition(regular.patternOutcome == .fits && regular.outcome == .conflicts && regular.exceptionIDs == ["replace-plural"])
    precondition(selected == "exceptional-plural" && exceptional.outcome == .licensedByException)
    precondition(unrecorded.outcome == .insufficientInformation)
    print("tas fits plural-order and is blocked by replace-plural.")
    print("sta is the selected form and is licensed by replace-plural.")
    print("The unrecorded form has insufficient information.")

    let agreement = try clauses.checkAgreement(in: reading, clauseID: "arrival-clause")
    precondition(agreement.outcome == .fits && agreement.source == .argument("subject-argument") && agreement.expected == ["number": "plural"])
    precondition(reading.grammarReading.words.first { $0.id == "arrive" }?.features["number"]?.realization == .zero)
    print("The subject supplies plural agreement, which the predicate expresses with zero.")

    let spellings = writing.spellings(matching: "sta ma", in: "latin")
    let links = writing.links(for: "sta-ma", in: "latin")
    precondition(spellings.map(\.id) == ["sta-ma"])
    precondition(links.count == 1 && links.first?.grammaticalReadingID == reading.grammarReading.id
                 && links.first?.spokenFormIDs == reading.grammarReading.phrase.forms)
    print("The spelling “sta ma” links to cats-arrive and the spoken forms sta and ma.")

    guard let event = reading.events.first, let role = event.roles.first,
          let participant = reading.participants.first(where: { $0.id == role.participantID }) else {
        preconditionFailure("Expected an arrival event with its participant")
    }
    precondition(event.id == "arrival" && role.roleID == "theme" && role.argumentID == "subject-argument")
    print("The arrival event has the participant \(participant.id), linked to the subject argument.")
}

private func makeLanguage() throws -> Language {
    let vowel = Phoneme(id: "a", kind: .vowel(.init(initialQuality: .init(
        height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
    ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
    let fricative = Consonant(manner: .fricative, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
    let alveolarStop = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
    let bilabialStop = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unaspirated)
    let inventory = [
        vowel,
        Phoneme(id: "s", kind: .consonant(fricative), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
        Phoneme(id: "t", kind: .consonant(alveolarStop), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
        Phoneme(id: "m", kind: .consonant(bilabialStop), phonation: .modal, nasality: .nasal, quantity: .unmarked)
    ]
    let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    let tas = try PhonologicalForm(id: "tas", syllables: [.init(coda: ["s"], nucleus: ["a"], onset: ["t"], stress: .unannotated)])
    let sta = try PhonologicalForm(id: "sta", syllables: [.init(nucleus: ["a"], onset: ["s", "t"], stress: .unannotated)])
    let ma = try PhonologicalForm(id: "ma", syllables: [.init(nucleus: ["a"], onset: ["m"], stress: .unannotated)])
    return try Language(id: "example-grammar", name: "Synthetic grammar example", phonologicalForms: [tas.id: tas, sta.id: sta, ma.id: ma],
                        phonology: phonology)
}
