import LingvaKit

@main
struct ParadigmCellsExample {
    static func main() throws {
        let sheep = WordEntry.withParadigm(
            id: "sheep", senses: [], forms: [WordForm(id: "base")],
            cells: [
                .init(id: "singular", values: ["number": "sg"], formIDs: ["base"]),
                .init(id: "plural", values: ["number": "pl"], formIDs: ["base"])
            ]
        )
        let reference = PreparedGrammaticalReading.Word.LexicalReference.selectingCell(
            entryID: sheep.id, cellID: "plural", formID: "base"
        )
        let learn = WordEntry.withParadigm(
            id: "learn", senses: [], forms: [WordForm(id: "learned"), WordForm(id: "learnt")],
            cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["learned", "learnt"])]
        )
        let grammar = try Grammar(languageID: "en-example", categories: ["number": ["sg", "pl"], "tense": ["past"]],
                                  morphemes: [.init(id: "stem")])
        let words = try WordStructure.withFeatureRules(
            grammar: grammar, entries: [sheep, learn],
            featureRules: [.init(id: "plural-number", require: "number", allowedValues: ["pl"])]
        )
        guard let rule = words.featureRules["plural-number"] else {
            preconditionFailure("Expected the named number rule")
        }

        let bare = try makeReading(id: "bare-sheep", languageID: grammar.languageID,
                                   reference: .init(entryID: sheep.id, formID: "base"))
        let unresolved = try words.inspectParadigm(on: "word", in: bare)
        precondition(unresolved.selectedCell == nil && unresolved.formID == "base")
        precondition(Set(unresolved.candidates.map(\.id)) == ["singular", "plural"])
        print("The bare sheep form fits two candidate cells. The reading leaves the cell open.")

        let context = try makeReading(id: "two-sheep", languageID: grammar.languageID,
                                      reference: .init(entryID: sheep.id, formID: "base"),
                                      features: ["number": .init(value: .specified("pl"))])
        let narrowed = try words.inspectParadigm(on: "word", in: context)
        precondition(narrowed.selectedCell == nil && narrowed.candidates.map(\.id) == ["plural"])

        let selected = try makeReading(id: "plural-sheep", languageID: grammar.languageID, reference: reference)
        let selection = try words.inspectParadigm(on: "word", in: selected)
        precondition(selection.selectedCell?.id == "plural" && selection.formID == "base")
        let check = try words.checkFeatures(rule, on: "word", in: selected)
        let evidence = check.requirement.evidence
        precondition(check.outcome == .fits && evidence.value == .specified("pl") && evidence.cell?.value == "pl")
        precondition(evidence.form?.feature == nil && evidence.occurrence.feature == nil)
        print("The selected plural cell supplies number. The form and word leave number unasserted.")

        let past = try makeReading(id: "past-learn", languageID: grammar.languageID,
                                   reference: .selectingCell(entryID: learn.id, cellID: "past"))
        let variants = try words.inspectParadigm(on: "word", in: past)
        precondition(variants.selectedCell?.id == "past" && variants.formID == nil)
        precondition(Set(variants.selectedCell?.formIDs ?? []) == ["learned", "learnt"])
        print("The past cell for learn lists learned and learnt. The reading leaves the form open.")
    }
}

private func makeReading(
    id: String, languageID: String, reference: PreparedGrammaticalReading.Word.LexicalReference,
    features: [String: PreparedGrammaticalReading.Feature] = [:]
) throws -> PreparedGrammaticalReading {
    // The spoken form and stem span are placeholders in this grammatical example.
    let phrase = try PhonologicalPhrase(id: "word-phrase", forms: ["spoken"], boundaries: [])
    let word = PreparedGrammaticalReading.Word.withLexicalReference(id: "word", reference: reference, features: features)
    return .init(id: id, languageID: languageID, phrase: phrase, words: [word], morphemes: [
        .init(id: "stem-use", morphemeID: "stem", grammaticalWordID: word.id, spans: [.init(wordIndex: 0, segments: 0..<1)])
    ])
}
