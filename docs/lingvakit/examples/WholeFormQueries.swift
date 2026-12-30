import LingvaKit

@main
struct WholeFormQueriesExample {
    static func main() throws {
        let language = try makeLanguage()
        let grammar = try Grammar(languageID: language.id, categories: ["case": ["a", "b"], "number": ["sg", "pl"]], morphemes: [])
        let entry = WordEntry.withParadigm(
            id: "noun", senses: [], forms: [.init(id: "shared", phonologicalFormIDs: ["surface"])],
            cells: [
                .init(id: "singular-a", values: ["number": "sg", "case": "a"], formIDs: ["shared"]),
                .init(id: "plural-b", values: ["number": "pl", "case": "b"], formIDs: ["shared"])
            ]
        )
        let words = try WordStructure(grammar: grammar, entries: [entry])
        let phrase = try PhonologicalPhrase(id: "phrase", forms: ["surface"], boundaries: [])
        let reference = PreparedGrammaticalReading.Word.LexicalReference(entryID: entry.id, formID: "shared")
        let claims: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: "word", spokenPositions: [.init(readingID: "reading", wordIndex: 0)])
        ]
        let assertions: [(String, PreparedGrammaticalReading.Feature.Value?)] = [
            ("Omitted", nil), ("Explicitly unknown", .unknown), ("Plural", .specified("pl"))
        ]

        try assertions.forEach { label, number in
            let word = PreparedGrammaticalReading.Word.withLexicalReference(
                id: "word", reference: reference, features: number.map { ["number": .init(value: $0)] } ?? [:]
            )
            let reading = PreparedGrammaticalReading(id: "reading", languageID: language.id, phrase: phrase,
                                                    words: [word], morphemes: [])
            let inspection = try words.inspectParadigmWithCoverage(on: word.id, in: reading, language: language, wholeForms: claims)
            let numberCheck = try words.checkFeaturesWithCoverage(
                .init(id: "has-number", require: "number"), on: word.id, in: reading, language: language, wholeForms: claims
            )
            let caseCheck = try words.checkFeaturesWithCoverage(
                .init(id: "has-case", require: "case"), on: word.id, in: reading, language: language, wholeForms: claims
            )
            let hasPlural = number == .specified("pl")
            let candidates = inspection.candidates.map(\.id)
            precondition(candidates == (hasPlural ? ["plural-b"] : ["singular-a", "plural-b"]))
            precondition(inspection.selectedCell == nil && numberCheck.requirement.evidence.value == number)
            precondition(numberCheck.outcome == (hasPlural ? .fits : .insufficientInformation))
            precondition(caseCheck.outcome == .insufficientInformation && caseCheck.requirement.evidence.value == nil)
            print("\(label): \(candidates.joined(separator: ", ")); number \(numberCheck.outcome); case \(caseCheck.outcome).")
        }
    }
}

private func makeLanguage() throws -> Language {
    let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let vowel = Phoneme(id: "a", kind: .vowel(.init(initialQuality: quality, subsequentQualities: [])),
                       phonation: .modal, nasality: .oral, quantity: .unmarked)
    let phonology = try Phonology(phonemes: [vowel.id: vowel])
    let form = try PhonologicalForm(id: "surface", syllables: [.init(nucleus: [vowel.id], stress: .unannotated)])
    return try Language(id: "whole-form-query-example", name: "Synthetic query example",
                        phonologicalForms: [form.id: form], phonology: phonology)
}
