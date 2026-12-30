# Save shared usage restrictions and examples

A variety can store named usage restrictions and their ordered links to lexical entries or exact forms. An interpretation can explicitly select several linked restrictions for a word occurrence. Each selection retains its supplied context, including participant IDs local to that interpretation. [Shared usage restrictions](shared-usage-restrictions.md)

The clause structure indexes saved restrictions and links during construction and reload. Each check still evaluates the selected word in its own interpretation and context. Only the authored data goes into the file.

## Save the definitions and selections

```swift
let restriction = UsageRestriction(
    id: "polite", languageID: language.id,
    requirements: [.init(.politeness(.addressee), allowedValues: ["polite"])]
)
let savedClauses = try clauses.withUsageRestrictions([restriction], links: [
    .init(languageID: language.id, restrictionID: restriction.id, entryID: "Sie", formID: "Sie")
])
let selected = interpretation.withUsageSelections([
    .init(restrictionID: restriction.id, wordID: "target",
          context: .init(participants: [.addressee: "guest"], politeness: [.addressee: "polite"]))
])
let description = try LanguageDescription(
    language: language, clauses: savedClauses, readings: [selected.grammarReading],
    clauseReadings: [selected]
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: destination)
```

The example assumes the interpretation declares participant `guest` and occurrence `target` selects the exact *Sie* form on the `Sie` entry. Use `LanguageDescription.withWholeFormCoverage` to register shared coverage for a mixed reading. [Saved whole-form readings](saved-whole-forms.md)

## Recheck a saved interpretation

```swift
let reopened = try LanguageConfiguration.load(from: destination)
if let entry = reopened.entries.first, let description = entry.description {
    let checksByInterpretation = try description.clauseReadings.map { interpretation in
        try description.checkSavedUsage(in: interpretation, language: entry.language)
    }
}
```

Checks follow selection order and include the shared definition, applicable links and evidence for each requirement. The file stores the inputs and the call recomputes the outcomes. A disallowed supplied value can conflict, a missing cue leaves the relevant requirement unresolved, and an empty requirement list is unconstrained. An interpretation with no selections returns an empty list. The original ad hoc calls still accept caller-supplied definitions, links and context.

*Du* and *ihr* share one familiar-address definition. The example changes its accepted local label, saves the revision and reopens it. Both familiar-address checks now conflict with their recorded cues. The separate polite-address check for *Sie* still fits, and the number addressed remains open.

Two interpretations share a mixed reading of an illustrative Japanese example with *召し上がります*. One supplies listener politeness and leaves referent honorific evidence open. The other supplies both. The roles retain separate cues even though they name the same participant. The example uses placeholder segments to isolate these usage distinctions. [German and Japanese controls](register-politeness.md)

## Configuration versions

Schema 32 stores rules and links under `description.clauses` and selections inside each record in `description.clauseReadings`. The loader checks definitions and links even when no example selects them. It also checks each selection against its own word, form and participants. Entries without usage records retain the minimum schema version their other fields require. A version 31 reader rejects a version 32 file.

## Run the example

Set `example=SavedUsage` in the [example build commands](README.md#run-the-examples). The example saves and reopens a two-variety collection, checks single-variety splits, and compares a repeated save byte for byte. Pass an output path to keep the original collection. [SavedUsage.swift](examples/SavedUsage.swift)

```sh
.build/guide-examples/SavedUsage .build/saved-usage.json
```
