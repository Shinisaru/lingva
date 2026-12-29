import LingvaKit

@main
struct FeatureChecksExample {
    static func main() throws {
        try checkListenerInclusion()
        try comparePossessors()
    }
}

private func checkListenerInclusion() throws {
    // A small description of the selected Lavukaleve pronoun contrast.
    let grammar = try Grammar(languageID: "lavukaleve-example", categories: [
        "person": ["first"], "pronoun-number": ["two", "many"], "listener-inclusion": ["included", "excluded"]
    ], morphemes: [.init(id: "stem")])
    let mel = WordForm(id: "mel", features: [
        "person": .init(value: .specified("first")),
        "pronoun-number": .init(value: .specified("two")),
        "listener-inclusion": .init(value: .specified("included"))
    ])
    let words = try WordStructure(grammar: grammar, entries: [.init(id: "pronoun", senses: [], forms: [mel])])
    let pronoun = PreparedGrammaticalReading.Word.withLexicalReference(
        id: "pronoun", reference: .init(entryID: "pronoun", formID: "mel")
    )
    let reading = try makeReading(languageID: grammar.languageID, words: [pronoun])
    let rule = WordStructure.FeatureRule(
        id: "first-person-group",
        when: ["person": ["first"], "pronoun-number": ["two", "many"]],
        require: "listener-inclusion"
    )
    let result = try words.checkFeatures(rule, on: "pronoun", in: reading)
    let evidence = result.requirement.evidence
    precondition(result.outcome == .fits && evidence.value == .specified("included"))
    precondition(evidence.occurrence.feature == nil && evidence.form?.feature?.value == .specified("included"))
    print("Lavukaleve mel fits. The selected form supplies listener inclusion.")
}

private func comparePossessors() throws {
    // The dog's number is singular, and its possessor role carries plural.
    // The reading leaves open whether the cat shares the dog's owners.
    let grammar = try Grammar(languageID: "hungarian-example", categories: [
        "possessed-number": ["sg", "pl"], "possessor-number": ["sg", "pl"]
    ], morphemes: [.init(id: "stem")])
    let words = try WordStructure(grammar: grammar, entries: [])
    let dog = PreparedGrammaticalReading.Word.withFeatures(id: "dog", features: [
        "possessed-number": .init(value: .specified("sg")), "possessor-number": .init(value: .specified("pl"))
    ])
    let cat = PreparedGrammaticalReading.Word.withFeatures(id: "cat", features: [
        "possessed-number": .init(value: .specified("sg")), "possessor-number": .init(value: .specified("pl"))
    ])
    let reading = try makeReading(languageID: grammar.languageID, words: [dog, cat])
    let rule = WordStructure.FeatureRule(id: "dog-number", require: "possessed-number", allowedValues: ["sg"])
    let left = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
    let right = WordStructure.FeatureEndpoint(wordID: "cat", category: "possessor-number")
    let dogOnly = try words.checkFeatures(rule, on: "dog", in: reading)
    let unresolved = try words.checkFeatures(rule, on: "dog", in: reading,
                                             comparison: .init(left: left, right: right, relationship: .unknown))
    let shared = try words.checkFeatures(rule, on: "dog", in: reading,
                                         comparison: .init(left: left, right: right, relationship: .sameGroup))
    precondition(dogOnly.outcome == .fits && unresolved.outcome == .insufficientInformation && shared.outcome == .fits)
    print("The dog's singular fits. Its owners' plural can be compared with the cat's once the reading binds them to the same group.")
}

private func makeReading(languageID: String, words: [PreparedGrammaticalReading.Word]) throws -> PreparedGrammaticalReading {
    // Placeholder spoken form IDs and spans make this a prepared grammatical reading.
    let phrase = try PhonologicalPhrase(id: "phrase", forms: words.map { _ in "spoken" }, boundaries: words.dropFirst().map { _ in .word })
    let morphemes = words.enumerated().map { index, word in
        PreparedGrammaticalReading.MorphemeOccurrence(id: word.id, morphemeID: "stem",
                                                      grammaticalWordID: word.id, spans: [.init(wordIndex: index, segments: 0..<1)])
    }
    return .init(id: "reading", languageID: languageID, phrase: phrase, words: words, morphemes: morphemes)
}
