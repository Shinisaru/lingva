# Saved sentence patterns

Declare reusable phrase and clause patterns with `ClauseStructure.withPatterns`. Each declaration belongs to one variety. Attach a pattern ID and its slot assignment to the clause interpretation with `ClauseReading.withConstructionSelections`. Register the prepared reading once. Two interpretations can share that reading and reuse clause and argument IDs while carrying different selections. [Pattern declarations](construction-declarations.md) · [Slot assignments](construction-checks.md)

```swift
let interpretation = ClauseReading.withConstructionSelections(
    grammarReading: reading, clauses: authoredClauses, phrases: authoredPhrases,
    wordOrder: surfaceOrder,
    constructionSelections: [.init(patternID: pattern.id, assignment: assignment)]
)
let description = try LanguageDescription.withWholeFormCoverage(
    language: language, clauses: clauses, readings: [reading],
    clauseReadings: [interpretation], wholeFormsByReadingID: coverage
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: destination)
```

In the file, `phrasePatterns` and `clausePatterns` appear in `description.clauses`. Each `constructionSelections` list appears in its own record in `description.clauseReadings`. Nested phrase assignments stay inside the selection’s assignment. Whole-form claims stay on the shared prepared reading. [Saved whole-form readings](saved-whole-forms.md)

## Recheck a saved interpretation

After reopening, pass the saved interpretation and its variety to `checkSavedConstructions(in:language:)`. Each result includes the original selection, its syntax check and a separate agreement check. The interpretation supplies the clause’s agreement selection. The result also reports the pattern’s agreement reference and sets `hasAgreementDiscrepancy` if that reference is present and differs from the clause’s selection. [Mixed order and agreement checks](mixed-agreement.md)

```swift
let reopened = try LanguageConfiguration.load(from: destination)
if let saved = reopened.entries.first, let description = saved.description {
    let checks = try description.clauseReadings.map { interpretation in
        try description.checkSavedConstructions(in: interpretation, language: saved.language)
    }
}
```

The runnable example saves two interpretations of *she run* with whole-form coverage for *run*. The second interpretation tests a predicate-first pattern that references a plural default. Both clauses select subject-number agreement. A fully detailed reading of *she runs* supplies a fitting agreement control. The agreement profile applies to these illustrative third-person present-tense examples.

| Interpretation | Order | Agreement | Pattern reference | Clause selection |
| --- | --- | --- | --- | --- |
| *She run*, subject-first | Fits | Conflicts | Subject number | Subject number |
| *She run*, predicate-first | Conflicts | Conflicts | Plural default | Subject number |
| *She runs*, subject-first | Fits | Fits | Subject number | Subject number |

Constructing or loading the language description validates its references. Structurally valid order or agreement conflicts remain available for inspection. The example reverses the interpretation list, saves it again and verifies the same selections and results in the new order.

## Configuration versions

Saved pattern declarations and selections require schema 28. Entries without them use the earliest version that holds their other records. A collection uses the highest minimum among its entries. A version 27 reader rejects a version 28 file, and the loader rejects the new fields under an earlier header, even when supplied as JSON null.

## Run the example

Set `example=SavedConstructions` in the [example build commands](README.md#run-the-examples). The example uses a temporary file by default. Pass an output path inside the workspace to keep the saved JSON. [SavedConstructions.swift](examples/SavedConstructions.swift)

```sh
.build/guide-examples/SavedConstructions .build/saved-constructions.json
```
