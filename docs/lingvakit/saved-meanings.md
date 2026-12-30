# Save expression and event meanings

Set the variety's reusable declaration list with `ClauseStructure.withExpressionDeclarations`. Use `ClauseReading.withMeaningSelections` to make an interpretation with its own expression uses and event predicate bindings. A use selects an expression sense and identifies its component words and separate arguments. An event binding selects an expression use in the event's clause or names the clause's predicate word and a sense from its lexical entry. [Multiword expressions](multiword-expressions.md) · [Event meaning](event-meaning.md)

## Save an interpretation

```swift
let declared = try clauses.withExpressionDeclarations([giveUp])
let selected = interpretation.withMeaningSelections(
    expressionUses: [use],
    eventBindings: [.init(eventID: "event", predicate: .expression(useID: use.id))]
)
let description = try LanguageDescription.withWholeFormCoverage(
    language: language, clauses: declared, readings: [selected.grammarReading],
    clauseReadings: [selected], wholeFormsByReadingID: coverage
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: destination)
```

In the file, `description.clauses.expressions` holds the declarations once per variety. Each record in `description.clauseReadings` holds its own `expressionUses` and `eventBindings`. Event roles and construction selections stay with that interpretation. Whole-form claims stay with the registered prepared reading, where multiple interpretations can share them. Construction and loading validate every declaration and use, including a use with an omitted event binding. [Saved constructions](saved-constructions.md) · [Saved whole-form readings](saved-whole-forms.md)

## Inspect reopened meanings

```swift
let reopened = try LanguageConfiguration.load(from: destination)
if let saved = reopened.entries.first, let description = saved.description {
    let meanings = try description.clauseReadings.map { interpretation in
        try description.resolveSavedMeanings(in: interpretation, language: saved.language)
    }
}
```

The resolver recomputes expression uses and event meanings from the reopened interpretation. Each event meaning exposes the selected predicate and the event's participant roles, with argument links where supplied. Event meanings require explicit bindings. An expression use can resolve independently. [Mixed event meaning](mixed-events.md)

The runnable example saves *she gave it up* with both detailed segmentation and whole-form coverage for *gave*. GIVE UP has two supplied senses, ‘abandon an effort’ and ‘give up possession’. The mixed interpretations share one prepared reading and reuse clause, use and event IDs. Reversing their order preserves each sense, participant and binding. *Gave* keeps its selected past cell of GIVE, *it* supplies the separate object, and the saved construction still checks the order independently.

## Configuration versions

Files containing saved expression declarations, uses or event bindings require schema 30. Entries without them use the earliest schema that supports their other records. A version 29 reader rejects a version 30 file. The loader rejects the new fields under an earlier header, even when supplied as JSON null.

## Run the example

Set `example=SavedMeanings` in the [example build commands](README.md#run-the-examples). The example uses a temporary file by default. Pass an output path inside the workspace to keep the saved JSON in its original interpretation order. [SavedMeanings.swift](examples/SavedMeanings.swift)

```sh
.build/guide-examples/SavedMeanings .build/saved-meanings.json
```
