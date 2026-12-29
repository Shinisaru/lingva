import Foundation
import LingvaKit

@main
struct SavedFeatureRulesExample {
    static func main() throws {
        let authored = try makeEntry()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lingvakit-rules-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try LanguageConfiguration(entries: [authored]).save(to: url)

        let configuration = try LanguageConfiguration.load(from: url)
        guard let description = configuration.entries.first?.description,
              let words = description.words, let reading = description.readings.first,
              let rule = words.featureRules["dog-number"],
              let owners = words.grammar.catalogUsage?.selections["possessor-number"] else {
            preconditionFailure("Expected the saved rule, reading and catalog selection")
        }
        precondition(owners.role == "possessor" && owners.values.first?.refinement == "More than one owner.")
        let result = try words.checkFeatures(rule, on: "dog", in: reading)
        precondition(result.outcome == .fits && result.requirement.evidence.value == .specified("sg"))
        print("Reopened dog-number and the possessor-number selection. The dog is singular.")

        let left = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
        let right = WordStructure.FeatureEndpoint(wordID: "cat", category: "possessor-number")
        let unknown = try words.checkFeatures(rule, on: "dog", in: reading,
                                              comparison: .init(left: left, right: right, relationship: .unknown))
        let sameGroup = try words.checkFeatures(rule, on: "dog", in: reading,
                                                comparison: .init(left: left, right: right, relationship: .sameGroup))
        precondition(unknown.outcome == .insufficientInformation && sameGroup.outcome == .fits)
        print("The two plural owner features fit once this check supplies a shared group.")
    }
}

private func makeEntry() throws -> LanguageConfiguration.Entry {
    // The local analysis models Hungarian possessed and possessor number on the same form.
    let number = GrammaticalCatalog.CategoryKey.builtIn("number")
    let grammar = try Grammar.withCatalog(
        languageID: "hu-example", categories: ["possessed-number": ["sg"], "possessor-number": ["pl"]],
        morphemes: [.init(id: "stem")], catalog: .builtIn, selections: [
            .init(localID: "possessed-number", shared: number, role: "possessed", scope: "possession",
                  values: [.init(localID: "sg", shared: number.builtInValue("singular"))]),
            .init(localID: "possessor-number", shared: number, role: "possessor", scope: "possession",
                  values: [.init(localID: "pl", shared: number.builtInValue("plural"), refinement: "More than one owner.")])
        ]
    )
    let features: [String: PreparedGrammaticalReading.Feature] = [
        "possessed-number": .init(value: .specified("sg")), "possessor-number": .init(value: .specified("pl"))
    ]
    let entries = [
        WordEntry(id: "dog", senses: [], forms: [.init(id: "kutyájuk", features: features)]),
        WordEntry(id: "cat", senses: [], forms: [.init(id: "their-cat", features: features)])
    ]
    let words = try WordStructure.withFeatureRules(
        grammar: grammar, entries: entries, featureRules: [.init(id: "dog-number", require: "possessed-number", allowedValues: ["sg"])]
    )
    // These spoken forms and morpheme spans are placeholders for the supplied reading.
    let vowel = Phoneme(id: "a", kind: .vowel(.init(initialQuality: .init(
        height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked
    ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
    let phonology = try Phonology(phonemes: ["a": vowel])
    let form = try PhonologicalForm(id: "spoken", syllables: [.init(nucleus: ["a"], stress: .unstressed)])
    let language = try Language(id: grammar.languageID, name: "Hungarian possession example",
                                phonologicalForms: [form.id: form], phonology: phonology)
    let phrase = try PhonologicalPhrase(id: "dog-cat", forms: [form.id, form.id], boundaries: [.word])
    let reading = PreparedGrammaticalReading(id: "possession", languageID: language.id, phrase: phrase, words: [
        .withLexicalReference(id: "dog", reference: .init(entryID: "dog", formID: "kutyájuk")),
        .withLexicalReference(id: "cat", reference: .init(entryID: "cat", formID: "their-cat"))
    ], morphemes: [
        .init(id: "dog-token", morphemeID: "stem", grammaticalWordID: "dog", spans: [.init(wordIndex: 0, segments: 0..<1)]),
        .init(id: "cat-token", morphemeID: "stem", grammaticalWordID: "cat", spans: [.init(wordIndex: 1, segments: 0..<1)])
    ])
    let description = try LanguageDescription(language: language, words: words, readings: [reading])
    return try .init(language: language, description: description)
}
