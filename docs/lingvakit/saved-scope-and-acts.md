# Save scope and primary speech acts

Use `ClauseReading.withScopeAndActs` to attach scope bindings and primary speech acts to an interpretation. Each scope binding names a saved event with a predicate binding. Each primary act names a clause in that interpretation. The interpretation retains its grammatical form, event meanings and participant roles. [Saved meanings](saved-meanings.md) · [Mixed scope](mixed-scope.md) · [Primary speech acts](speech-acts.md)

## Save the interpretation

```swift
let scoped = interpretation.withScopeAndActs(
    scopeBindings: [.init(eventID: "event", scope: .analyses([analysis]))],
    speechActs: [.init(clauseID: "main", primary: .request)]
)
let description = try LanguageDescription.withWholeFormCoverage(
    language: language, clauses: clauses, readings: [scoped.grammarReading],
    clauseReadings: [scoped], wholeFormsByReadingID: coverage
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: destination)
```

The `scopeBindings` and `speechActs` fields belong to each record in `description.clauseReadings`. The bound events and clauses supply their local IDs. Whole-form claims stay with the registered prepared reading, where multiple interpretations can share them. Construction and loading validate these references before the selections can be inspected. [Saved whole-form readings](saved-whole-forms.md)

## Inspect the saved selections

```swift
let reopened = try LanguageConfiguration.load(from: destination)
if let entry = reopened.entries.first, let description = entry.description {
    let selections = try description.clauseReadings.map { interpretation in
        let scopes = try description.resolveSavedScopes(in: interpretation, language: entry.language)
        let acts = try description.resolveSavedSpeechActs(in: interpretation, language: entry.language)
        return (scopes, acts)
    }
}
```

Scope results follow event binding order. An analysis rooted directly at the event records a bare event. Analyses remain in their supplied order, and each operator refers to its operand within that analysis. Explicit `.unspecified` and omitted scope both resolve as unspecified. The interpretation's `scopeBindings` records which evidence was supplied.

Speech act results follow clause order. The `primary` value is optional. The construction selection supplies the clause's `form`, and `SpeechAct.Kind(rawValue:)` accepts caller-defined labels.

In *you must not leave*, obligation scopes over negation and leaving is prohibited. In *you don't have to leave*, negation scopes over obligation and the stated requirement to leave is absent. Whether the event happened remains open in both examples. The second sample also stores a bare event to show how the file preserves the order of alternatives.

Interpretations of *Could you give it up?* share one mixed reading, its GIVE UP predicate and its interrogative construction. The question, request, omitted intent and caller-defined clarification retain their own scopes and acts after reordering.

## Configuration versions

Saved scope bindings, primary acts and language aliases require schema 31. Entries without them use the earliest version that supports their other records. A version 30 reader rejects a version 31 file. The loader rejects the new fields under an earlier header, even when supplied as JSON null.

`Language.alias` is optional descriptive text. The example saves both US English and UK English with the alias *English*. Each keeps its own language ID and family membership.

## Run the example

Set `example=SavedScopeAndActs` in the [example build commands](README.md#run-the-examples). The example uses a temporary file by default. Pass an output path inside the workspace to keep the saved JSON in its original interpretation order. [SavedScopeAndActs.swift](examples/SavedScopeAndActs.swift)

```sh
.build/guide-examples/SavedScopeAndActs .build/saved-scope-and-acts.json
```
